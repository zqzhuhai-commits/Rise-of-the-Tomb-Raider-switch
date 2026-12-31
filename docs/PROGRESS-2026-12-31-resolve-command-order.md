# 2026-12-31 关卡帧解析命令全表：第 5 步确实存在，但它的源视图没有绘制

对象：《Rise of the Tomb Raider》Xbox 360（TU4）→ PC/Switch 原生渲染器移植（renut + rexglue-sdk）。

## 一、关卡帧（420 秒后）的解析目标全表（节选，按发生顺序）

```
1E2B0000 fmt 26 host 92 pitch 640  rect 640x360   draws before 254
1E1C0000 fmt 7  host 64 pitch 640  rect 640x360   draws before 6
1D5A0000 fmt 7  host 64 pitch 1280 rect 1280x720  draws before 0      <- 第 5 步
1D5A0000 fmt 6  host 37 pitch 640  rect 640x360   draws before 10     <- 同址复用
1C301000 fmt 6  host 37 pitch 1280 rect 1280x720  draws before 16
1D5A0000 fmt 6  host 37 pitch 1280 rect 1280x720  draws before 0
1D5A0000 fmt 32 host 97 pitch 128  rect 128x64    draws before 32     <- 同址再次复用
1DD38000 fmt 6  host 37 pitch 1280 rect 1280x720  draws before 0
1E1C0000 fmt 6  host 37 pitch 640  rect 640x360   draws before 1
1E2B0000 fmt 6  host 37 pitch 640  rect 640x360   draws before 41
```

两点结论：

1. **第 5 步的解析确实发出了**（`1D5A0000`、1280×720、guest 格式 7、1280 的 pitch），上一轮“该地址在关卡帧根本没走这条分支”的说法只对“带偏移解析”那一条分支成立；这一条走的是别的分支。
2. 同一个地址在一帧内被复用到 640×360、1280×720、128×64 三种尺寸。事后回读“1D5A0000 全零”，读到的几乎肯定是被复用后的另一张纹理，因此前两轮“1D5A0000 全零 ⇒ 第 5 步为空”的推论都不成立。

## 二、真正的线索：`draws before 0`

第 5 步那条解析报出的“自上次解析以来的绘制数”是 **0**：它读的那张视图在这段时间里一次绘制都没有。上游给的规则是“EDRAM 存原始位，解析应读到该区域最后写入的内容，不管通过哪个视图写”。我们的实现是每个 guest 视图各有一张图，内容是写在 16 位浮点视图里的（1280×1280 那张一帧 14 万次绘制），而这条解析按自己的视图去取，就取到了空图。

## 三、按这条线索做的修复尝试

新增 `BorrowFromDrawnView`：当解析用的视图自身没有绘制、同一显存基址上存在**同宿主格式、同纹素字节**且有绘制的兄弟视图时，把兄弟视图的同一矩形原始字拷进目标视图，再让原来的解析继续跑。

实测（关卡前段）：

```
borrowed 1F7A0000 guest format 2 640x360 at 0,0 from the host 97 view (640x720) with 8 draws
borrowed 1F6B0000 guest format 0 640x360 at 0,0 from the host 37 view (1280x1280) with 17 draws
borrowed 1F5C0000 guest format 2 640x360 at 0,0 from the host 97 view (1280x1280) with 683 draws
borrowed 1D5A0000 guest format 2 640x360 at 0,0 from the host 97 view (1280x1280) with 3 draws
borrowed 1D5A0000 guest format 0 640x360 at 0,0 from the host 37 view (1280x1280) with 1 draws
```

机制成立，但关卡画面仍然是纯黑加 HUD，因为**第 5 步那条 1280×720 的解析没有同格式的兄弟视图可借**——该基址的绘制全落在 16 位浮点视图里。

副作用也说明了问题：`1E1C0000` 由“彩色场景（均值 124/192/144）”变成 **100% 纯白 255**。借来的 16 位浮点原始字被直接当成 16 位整型写进目标，数值超出 0..1，曝光被顶满。所以跨格式借用必须配一次真正的格式转换，只搬字不行。

## 四、现状

- 画面：关卡内 3D 场景仍纯黑，只剩 HUD。
- 回读：`1E1C0000` 640×360 = 100% 纯白 255；`1D5A0000` 1280×720 = 0.0%；前台 `1BF61000` 0.7%（只有任务条文字）。
- 代码：`BorrowFromDrawnView` 已接入解析路径（`banjo_native_resolve_from_tile_view` 开关控制），`ResolveFromRawView` 保留，`ME_PROBE_SCENE` 探针保留（命令层 + 解析层两处，各有限条数）。

## 五、下一步

第 5 步要的是“把 16 位浮点视图的内容按 guest 格式 7 转成 1280×720 的 16 位纹理”。两条路：

1. 在借用里加一次格式转换（16 位浮点 → 目标 16 位整型，按 guest 格式决定缩放与钳位），不再只搬字；顺带修掉 `1E1C0000` 变纯白的副作用。
2. 让同一显存基址的所有视图共用一份原始存储，解析按 guest 视图描述寻址取料，从结构上消掉“内容在 A 视图、解析读 B 视图”的分裂。

第 1 条改动小、可立刻验证；第 2 条是根治，但要动视图分配。
