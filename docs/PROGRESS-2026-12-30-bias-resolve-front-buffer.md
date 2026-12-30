# 2026-12-30 第二轮：3D 场景纯黑，定位到“前台缓冲的解析读了一块没人画过的显存区”

《古墓丽影：崛起》Xbox360（TU4）→ PC/Switch 原生渲染器移植（renut + rexglue-sdk）。
本文件记录本轮（上一轮补丁 `2026-12-30-native-resolve-tile-view.diff` 之后）的改动、实测数据与下一步。

## 一、本轮两处代码改动

（补丁文件另发，本文件给出改动位置与完整代码；两处都在 `app/src/me/masseffect/` 下。）

### 1. 矩形列表不再按深度裁剪（`masseffect_native_draws.cpp`）

新开关 `banjo_native_rectangle_list_no_depth_clip`，默认 true，仅初始化期生效。

原生路径此前只在 `PA_CL_CLIP_CNTL` 的“关闭裁剪”位（第 16 位）为真时才给光栅阶段加深度钳制，
而主机裁剪器本来就不对矩形列表做深度裁剪。游戏用 z/w = -9 的矩形列表逐层画 32×32×32 调色表，
按深度裁掉后整层不画，调色表保持显存里的旧值，画面因此发黑、界面还在。

改法：`type == 8`（矩形列表）且宿主支持深度钳制时，与已有规则一样加上 `kNativeDepthClamp`。
与模拟渲染器一侧早已有的 `rectangle_list_no_depth_clip` 同一规则。

实测：460 秒跑测，画面仍为纯黑只剩任务条，该改动单独不足以恢复画面，但属正确的平台行为修正，保留。

### 2. 带指数偏移的解析：同格式时改为直接拷贝（`masseffect_native_targets.cpp`）

新开关 `banjo_native_bias_resolve_copy`，默认 true。

游戏每帧有若干“带指数偏移（bias -5）的解析”，`ResolverWithBias` 只接受 `R16G16B16A16_SFLOAT` 源。
EDRAM 基址 658 的 16_16_16_16 视图（宿主格式 92）解析到 `1E2B0000` 与 `1F6B0000` 时源不是浮点，
函数返回 false，解析分支直接 `Reject(14)` 返回——而目标图刚被 `Prepare` 清过，于是目标恒为零。

指数偏移只对 float16 的指数有意义；源与目标同格式时不存在需要搬移的指数，直接拷贝即正确结果。
改法：`ResolverWithBias` 失败且源、目标格式相同，则按普通 `vkCmdCopyImage` 拷贝；
格式不同仍按原样 `Reject(14)`（拷贝无法转换格式）。

实测（同一跑测脚本）：`1E2B0000` 640×360 回读从
`nonzero 0/230400 (0.0%), mean 0.00 0.00 0.00 0.00` 变为
`nonzero 2734/230400 (1.2%), mean 0.12 0.12 0.12 253.46, max 50 50 50 255`；
日志出现 `biased resolve 1F6B0000 fmt 5 host 92: copied without the bias -5`。
画面仍为纯黑只剩任务条——`1E2B0000` 不是最终合成用的场景色。

## 二、本轮定位到的事实（带数据）

### 1. 3D 场景确实画出来了，也解析成了一张显存纹理

`1DD38000`（1280×720）回读：`nonzero 921600/921600 (100.0%), mean 235.73 251.11 198.49 254.70`。
转图可见劳拉在冰壁上攀爬、雪块与雾，说明 3D 几何、采样、光照在工作（偏亮属另一条线）。

### 2. 这张场景纹理没有任何绘制在取样它

在取样入口对地址 `0x1DD38000` 加探针（调试用，已移除），整套跑测一次都没命中：
2D 合成阶段并不采样这张纹理。“场景被合成成黑色”不是这张纹理取样失败导致的。

### 3. 前台缓冲的解析读的是一块从来没被画过的显存区

`banjo_native_target_trace` 打开后，前台缓冲（`1BF61000` / `1C301000`）的解析日志：

```
front resolve 1BF61000: view 1280x1280 host 37 base 2D0 pitch 1280 pending 0; views at that base:
```

- 解析读的是 EDRAM 基址 **0x2D0（720）** 的一张 1280×1280 视图；
- 该基址下**只有这一张视图**（“views at that base” 为空）；
- 这张视图自上次解析以来**绘制数为 0**（pending 0）。

同一前台纹理还有另一路解析（1280×720、宿主 6，来自别的基址，带几十次绘制）。
把前台显存整图回读（`F1BF6100`）：`nonzero 11958/1638400 (0.7%), mean 0.16 0.16 0.16 26.52`，
转图只有顶部任务条。也就是说最终送到屏幕的那块显存里只有界面元素，3D 画面从来没有进过这块区域。

### 4. 同一帧里一个地址被解析成多种形状/格式，每次都会重建并清空目标

`1E2B0000` 一帧内出现 640×360（格式 6、7、26）与 1280×720（格式 6）；
`tile view resolve: 1E2B0000 guest 26 resolve into a 640x360 host 92 guest 26 image, prepared 0`
说明目标图是新建的（`prepared 0`，随后清空），若解析被拒就保持空白。

## 三、下一步（按优先级）

1. **查“后台 → 前台”这一段怎么表达**：前台显存区（基址 720）没有任何绘制，屏幕上却有界面；
   说明界面经另一路解析进来，3D 画面本应也经同一路进来。需确认游戏是否用“显存到显存的拷贝”
   把后台区的画面搬到前台区；若是，我们的拷贝路径把源当成了前台视图本身（空），没有读后台视图。
2. **前台解析的多路顺序**：同一前台纹理每帧被解析多次（一次来自基址 720 的空视图，一次来自有绘制的那张），
   最后写入者决定屏幕内容。需确认哪一路应当最后写，以及基址 720 的那一路是否本应跳过。
3. **`1DD38000` 的用途**：它 100% 有内容却无人取样。确认它是过场/截图用的副本，还是本该被合成读取
   （若本该被读，则合成那一笔被整体丢掉了，需要查该笔绘制的拒绝原因）。
4. `Log2TexelBytes()` 仍缺 `VK_FORMAT_R16G16B16A16_SNORM`（宿主 92 按 4 字节算、实际 8 字节）。
   之前补上会导致启动约 50 秒处渲染线程静默，已回退；需先查清它与目的基址算术的耦合。

## 四、复现

```
wsl bash -lc "cd /mnt/d/Codex/rottr-nx-port/app/out/pc-linux && cmake --build . -j$(nproc)"
wsl bash -lc "cd /mnt/d/Codex/rottr-nx-port/out/pc_runs && bash native17_frontdiag_20261230.sh"
```

跑测关键参数：`--masseffect_renderer_native=true --banjo_renderer=native --readback_resolve=false
--banjo_native_target_trace=true --banjo_gpu_resolve_draw=true`，
`ME_DUMP_TARGETS` 指定要回读的地址，`ME_DUMP_AFTER=240 ME_DUMP_EVERY_S=20 ME_DUMP_SETS=8`。
