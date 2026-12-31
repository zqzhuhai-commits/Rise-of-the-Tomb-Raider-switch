# 2026-12-31 关卡帧解析命令全表：第 5 步确实存在，但它的目标格式与源不兼容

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
```

第 5 步的解析确实发出了。同一个地址在一帧内被 reshape 四次（`1280x720 guest 7` → `640x360 guest 6` → `1280x720 guest 6` → `128x64 guest 32`），`GetResolved` 以地址为键把旧形状搬进 `parked_resolved_` 再换新图，所以事后回读“1D5A0000 全零”读到的是被换掉的另一张纹理。

## 二、专项打印：源有内容，目标格式不兼容

```
at 381 s: source view 1280x1280 host 97 guest 2 pitch 1280 pending 0 prepared 1
        | dest fmt 7 1280x720 host 64 rect 1280x720 at 0,0 | draws before 0
```

- 源视图就是那张 `1280x1280 host 97`（`VK_FORMAT_R16G16B16A16_SFLOAT`，每像素 8 字节）——我们自己测到 56.2% 非零、装着场景的图。`pending 0` 只是绘制计数被上一次解析消费掉，不是空图。
- 目标是 `host 64` = `VK_FORMAT_A2B10G10R10_UNORM_PACK32`（每像素 4 字节）。`me_formats_color.h` 里 guest 7（`k_2_10_10_10`）的解析目标就是这个 4 字节包；上游同一步的 guest 格式是 17（16 位）。

这两个格式分量宽度不同，在 Vulkan 里不满足图像拷贝/位块传输的兼容条件：这一步在我们实现里退化成一次非法的格式转换拷贝，目标纹理拿不到内容；下游色调映射从空纹理取样，整帧刷黑，只剩 HUD。

## 三、“从兄弟视图借用”的尝试及其副作用

新增 `BorrowFromDrawnView`：解析用的视图自身没有绘制时，从同基址、同宿主格式、同纹素字节且有绘制的兄弟视图拷同一矩形原始字。

实测命中 5 处（含 `1D5A0000` 640×360），但第 5 步那条 1280×720 没有同格式兄弟可借；副作用是 `1E1C0000` 由彩色场景变成 100% 纯白 255（浮点原始字被当成 16 位整型直接搬，超出 0..1）。开关 `banjo_native_resolve_from_tile_view` 控制，默认开着前建议先关。

## 四、下一步

把“源 16 位浮点、目标 4 字节 UNORM 包”这类解析的目标分配成与源兼容的宿主格式（照 `k_10_11_11` 那几档统一升到 `R16G16B16A16_UNORM`，guest 仍按 4 字节算 tile 位移），让拷贝退化成原始字搬运或一次真正的着色器转换，而不是非法的位块传输；并避免这张目标图在同一帧被 park 掉。

同时保留的结构问题：同一显存基址的多个 guest 视图各自一张图，内容写在 A 视图、解析读 B 视图时就拿不到（上游规则是 EDRAM 存原始位）。根治要改成同基址共用一份原始存储。

## 五、当前状态

- 画面：关卡内 3D 场景仍纯黑，只剩 HUD。
- 代码：`BorrowFromDrawnView`、`ResolveFromRawView`、`ME_PROBE_SCENE`（命令层与解析层探针）、`ME_SCENE_DIAG`（第 5 步专项）、`DebugDumpEDRAMBases`（标签带宽度，避免同标签互相覆盖）。
