# 进度与结论（2026-12-24，第 13 版）

# Progress and findings (2026-12-24, build 13)

本文汇总到本版为止在 PC 侧量化到的每一项、已排除的开关，以及仍未解决的两件事。

This document collects every lever quantified on the PC side so far, the options ruled out, and the two open problems.

---

## 1. 瓶颈在哪 / Where the frame time goes

- 实机（Switch, NVK）：主菜单 2–3 fps，GPU 99% @ 1305.6 MHz —— 纯填充率 / 带宽瓶颈。
- PC（WSL, llvmpipe 软件光栅）：同场景 1.5–2.9 fps，CPU 侧绑定；这台机器只能用来验画面与做 A/B 相对比较，不能代表 Switch 的 GPU 负载。
- 用户 Windows 侧截图（真 GPU，RX 550X 10% / CPU 76% @3.78 GHz / 内存 28.8 of 31.7 GB）：同样是 CPU 忙、GPU 闲。

## 2. PC 侧 A/B（同场景、同按键脚本，取 t≈102 s 同一时刻）

| 配置 / Configuration | fps | 相对基线 / vs baseline |
|---|---|---|
| 基线（`anisotropic_override` 默认 3） / baseline | 2.16 | — |
| `anisotropic_override = 0` | 2.29 | +6% |
| 加 `rottr_clamp_extent_to_viewport = true` | 2.19 | 无收益 / no gain |
| `video_mode 640×480` | 2.94 | +36%，输出整体降分辨率 / whole output shrinks |
| 跳过 3 个全屏泛光 PS | 2.59 | +13~17%，但整帧被压暗，不可接受 / darkens the frame, rejected |

`Memexport full-path GPU sync` 实测约 2.4 次/帧；关掉 resolve 回读 + 走 memexport fast 后每帧降到约 1.1 次，总共只换来 +12%，因此这条同步不是主因。

## 3. 已排除的开关 / Options ruled out

- `renut_resolution`、`banjo_renut_render_height_*`：只在 `IsDeko3D()` 分支里实现，本移植走 NVK，完全不生效（工程里 `ResolutionScale()` 只被内存统计用到）。
- `draw_resolution_scale_x/y`、`resolution_scale`：只能向上超采样，范围 1–8，没有小于 1 的档。
- `rottr_clamp_extent_to_viewport`：PC 上无收益。
- 关雾、关 2x MSAA、异步管线创建、memexport 常驻回读缓冲：均已在第 6–11 版生效。

结论：Vulkan/NVK 这条路径目前**没有**“3D 低分辨率 + HUD 清晰”的开关；能降像素的只有把整个输出降下去（`video_mode 640×480`）。要实现分离式缩放，必须在 Vulkan 渲染目标这一层自己做，不是配置能完成的。

## 4. 画面：粗糙表面材质上的人字形斜纹 / The herringbone hatch

现象（PC 与实机一致）：

- 只出现在**岩石山体**和**办公室砖墙**这类粗糙表面；人物、积雪、木器、织物、地毯都干净。
- 同一面片内平行等距（原生分辨率约 2 px 周期），面片换朝向方向随之变，面片交界处不连续。
- 屏幕空间没有固定相位：画面移动时条纹跟着地表一起动 —— 排除上屏/后处理/抖动，锁定在纹理空间。
- 黑白高对比，黑色接近纯黑，像某个乘性项（遮罩/阴影/细节层）取到了 0 或错误值。

已做过的取证：`--gamma_render_target_as_unorm16=false` 的严格 A/B 无差别（见 `SCENE-PATTERN-2026-12-24-zh-en.md`）；纹理普查拿到 32 张快照但都是线性原始视图，压缩格式不能直接判读。

下一步（就绪，未执行完）：用 `vulkan_rottr_log_draws_to_base=388` 把画进场景目标的全屏 draw 按 PS 列出来，已经确认反复出现的是泛光/眩光叠加的那几个 PS（`E64577876F3671BB`、`C710E56E2C17AB6D`、`E679CD5DBFCC4A4E`），还需把画砖墙/岩石的那个 PS 抽出来，再对它 tf0/tf1 的贴图按格式正确解码比对。

## 5. 内存这条线 / Guest memory

PC 每轮日志固定出现 55 次 `PhysicalHeap::Alloc unable to alloc physical memory in parent heap` + 54 次 `BaseHeap::Alloc failed to find contiguous range`，两轮数字完全一致，说明是固定段位在申请大块内存、512 MB guest 堆交不出连续范围。ROTTR 会在这条路径上反复重试与回退，对应加载慢。尚未处理。

## 6. 本版配置 / This build's configuration

见 `rottr-switch.toml`：`video_mode 640×480`、`anisotropic_override = 0`、`render_target_path_vulkan = fbo`、`user_language = 17`（繁中）、`native_2x_msaa = false`、异步管线创建 3 线程、memexport 全路径回读（正确性优先）。
