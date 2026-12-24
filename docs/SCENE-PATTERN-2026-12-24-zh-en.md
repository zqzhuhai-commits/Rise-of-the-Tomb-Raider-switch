# 雪山场景取证（2026-12-24）：gamma 参数排除 + 斜纹噪点定位到纹理空间

# Snow scene forensics (2026-12-24): gamma flag ruled out, hatch pattern traced into texture space

本文记录按 issue #1 作者 ramonDias07 的建议做的对照实验，以及"山体/积雪大片斜纹噪点"的定位进展。

This document records the A/B test requested by ramonDias07 (issue #1) and the progress on the "large diagonal hatch over terrain and snow" defect.

---

## 1. 建议与做法 / The suggestion and how it was tested

他在 issue #1 里指出：启动参数 `--gamma_render_target_as_unorm16=false` 是画面过亮、偏黄的来源，应该删掉；他在 TU6（`0.0.0.6.3`）上用默认参数测过，菜单、新游戏、第一关都正常。

He reported that `--gamma_render_target_as_unorm16=false` is what makes the image too bright and yellow, and that with the default (no such flag) the menu, a new game and the first level all render fine on TU6 (`0.0.0.6.3`).

因此做了一次严格对照：除该参数外，两次运行的命令行、脚本注入、抓帧策略完全相同。

A strict A/B test was run: identical command line, identical scripted button injection, identical frame capture policy, only the gamma flag differs.

| 运行 / Run | 目录 / Folder | `--gamma_render_target_as_unorm16=false` | 抓帧 / Captures |
|---|---|---|---|
| A（带该参数）/ with flag | `out/pc_runs/snow/` | 有 yes | 每 5 s，最多 80 张 / every 5 s, max 80 |
| B（默认）/ default | `out/pc_runs/gammadef/` | 无 no | 每 5 s，最多 80 张 / every 5 s, max 80 |

两次运行都跑 380 s，按键脚本一致：30/40/50 s 各一次 START（3000 ms），205/240/275/310/345 s 各一次 A（3000 ms），即"标题 → 主菜单 → 载入 → 序章雪山"。

Both runs last 380 s with the same input script: START at 30/40/50 s (3000 ms each), A at 205/240/275/310/345 s (3000 ms each) — title → main menu → load → prologue snow.

---

## 2. 对照结果 / Result

同一时刻（约 374～376 s，序章雪山攀爬段）的末帧测量（2×2 抽样均值 / 2×2-subsampled mean）：

| 图像 / Image | 平均 R | 平均 G | 平均 B | 近白像素占比 / near-white |
|---|---|---|---|---|
| A `snow/captura_069_0376s.png` | 125.4 | 132.1 | 136.7 | 32.0 % |
| B `gammadef/captura_069_0374s.png` | 125.8 | 132.4 | 137.0 | 32.2 % |

差异 ≤ 0.4/255，属于测量噪声级别；两张截图逐块比对也看不出色阶差别，**斜纹噪点、纯白天空两项缺陷完全一致**。

The difference is ≤ 0.4/255, i.e. measurement noise; a block-by-block comparison shows no visible tonal shift, and **both the hatch pattern and the blown-out white sky are exactly the same**.

结论 / Conclusion：

1. 该参数在本移植当前的 Vulkan/软件后端上**不会**造成过亮或偏黄——他观察到的现象出现在他的后端/显卡组合上，与我们的输出无因果；
2. 因此启动命令已改为**默认不带**该参数（与上游默认一致），但删掉它并不能修雪山画面的过曝与斜纹，需要另找病因。

1. On this port's current Vulkan/software backend that flag does **not** cause over-brightness or a yellow cast — the effect he saw belongs to his backend/GPU combination and has no causal link to our output;
2. The launch line therefore now runs **without** the flag (matching upstream defaults), but removing it does not fix the snow-scene exposure or the hatch — the cause is elsewhere.

---

## 3. 斜纹到底长在哪一层 / Which layer the hatch lives in

把雪山近景区域按 4× 最近邻放大（原图坐标 `(120,560)`–`(320,700)`）：

A 4× nearest-neighbour crop of the near terrain (source rect `(120,560)`–`(320,700)`):

- 条纹在**同一多边形面片内平行等距**（原生分辨率下周期约 2 px），面片一换朝向、条纹方向随之改变，面片交界处不连续；
- 屏幕坐标系里没有固定相位：画面移动时条纹跟着地表一起动。

- Inside one polygon the stripes are parallel and evenly spaced (~2 px period at native resolution); the orientation changes from facet to facet and breaks at facet borders;
- There is no fixed phase in screen space: the stripes travel with the surface when the camera moves.

第二点尤其关键——它排除了"上屏/后处理/抖动"类成因，把问题锁在**纹理空间**（贴图内容、解码布局或采样参数），也就是每一张贴图本身可能就是花屏。

The second point matters: it rules out presentation/post-processing/dither causes and pins the defect to **texture space** — the texture content itself, its decode layout, or the sampler constants.

---

## 4. 纹理普查 / Texture census

为了拿到"场景到底采样了哪些贴图"，在 `VulkanTextureCache::RequestTextures(used_texture_mask)` 里挂了一份无过滤普查（此前挂在 `GetActiveBindingOrNullImageView` 上一条都不出，因为场景 draw 不走那个函数）。

To learn which textures the scene actually samples, an unfiltered census was hooked into `VulkanTextureCache::RequestTextures(used_texture_mask)` (an earlier hook in `GetActiveBindingOrNullImageView` produced nothing, since scene draws do not go through that function).

一次 380 s 运行的统计 / One 380 s run:

| 项 / Item | 数值 / Value |
|---|---|
| 采样事件 / sampling events | 1852 |
| 大贴图快照 / large-texture snapshots | 32 |
| 出现的格式 / formats seen | `k_8_8_8_8`(6)、`k_DXT1`(18)、`k_DXT4_5`(20)、64 bpp 浮点(49) 等 / etc. |
| 多数贴图带 mip 链 / most carry a mip chain | 是 yes（`mips=7`、`mips=8` 等） |

快照保存在 `out/pc_runs/snowtex/`，命名 `snow_<页号>_<格式>_<宽>x<高>_raw.ppm`。

Snapshots live in `out/pc_runs/snowtex/`, named `snow_<page>_<format>_<width>x<height>_raw.ppm`.

**这些快照目前不能直接判读**：它们是 guest 内存的原始字节线性视图，而 DXT1/BC3（0.5～1 B/texel）与 16/64 bpp 格式按字节铺开必然是噪点状。要判断"某张贴图是不是花的"，必须先按格式正确解码。

**These snapshots cannot be judged as-is**: they are raw linear views of guest memory, and DXT1/BC3 (0.5–1 byte per texel) or 16/64 bpp formats will inevitably look like noise when spread out byte-wise. Telling whether a given texture is corrupted requires a correct per-format decode first.

一条工程教训 / One engineering lesson：早期版本直接调用 `texture_conversion::Untile` 写进 `width*height*4` 的缓冲区，对压缩格式会越界写，进程在 15 s 时以 `malloc(): corrupted top size` 崩溃。现版本只做只读原始视图 + 全程 clamp，不再触碰 `Untile`。

An earlier version called `texture_conversion::Untile` into a `width*height*4` buffer, which writes out of bounds for compressed formats and crashed the process at 15 s with `malloc(): corrupted top size`. The current version only writes read-only raw views with full clamping and never calls `Untile`.

---

## 5. 下一步 / Next steps

1. 按格式正确解码：用 `FormatInfo` 的 `block_width`/`block_height`/`bytes_per_block` 计算输出尺寸（不假设 4 B/texel），对 DXT1/BC3 走 `texture_conversion` 的块解码，输出 PNG 后与地形像素逐一比对，找出被污染的那张（地形 albedo / normal / detail）；
2. dump 阴影视图：`1E1A0000`（3072×1024 depth，源 `000`）——若阴影贴图本身带重复条纹，EVSM/PCF 链会把图案投到整个地形上；
3. 若贴图内容本身正常，再查场景 PS 的 fetch 常量（swizzle、exponent bias、filter），特别是有重复采样的 detail 贴图。

1. Decode per format: compute output sizes from `FormatInfo`'s `block_width`/`block_height`/`bytes_per_block` (no 4-byte assumption), run block decode for DXT1/BC3, write PNGs and compare against terrain pixels to find the polluted albedo/normal/detail map;
2. Dump the shadow view `1E1A0000` (3072×1024 depth, source `000`) — a repeating pattern already baked into the shadow map would be projected across all terrain by the EVSM/PCF chain;
3. If the texture content is clean, examine the scene pixel shader's fetch constants (swizzle, exponent bias, filter), especially for repeatedly sampled detail maps.

---

## 6. 复现 / Reproduce

```bash
# 目录 / folders
#   out/pc_runs/snow/      带 --gamma_render_target_as_unorm16=false 的旧跑 / old run with the flag
#   out/pc_runs/gammadef/  默认参数跑 / default-parameter run
#   out/pc_runs/census/    带纹理普查的跑 / run with the texture census
#   out/pc_runs/snowtex/   32 张原始贴图快照 / 32 raw texture snapshots
#   out/pc_runs/snowtex_sheet.png  快照拼图 / contact sheet of the snapshots

# 重跑雪山段（默认参数 + 普查）/ re-run the snow segment (default flags + census)
bash out/pc_runs/run_snow2.sh <tag> 380

# 跑前必须同步 GPU 库，否则改动不生效 / sync the GPU library first, otherwise changes are ignored
bash out/pc_runs/sync_so.sh

# 原始贴图转 PNG / convert a raw snapshot to PNG
python3 out/pc_runs/ppm2png_pure.py single out/pc_runs/snowtex/<file>.ppm <out>.png

# 亮度统计 / brightness statistics
pwsh -File out/pc_runs/img_mean.ps1 -Paths out/pc_runs/snow/captura_069_0376s.png,out/pc_runs/gammadef/captura_069_0374s.png
```

`sync_so.sh` 存在的原因：`renut` 的 `RUNPATH=$ORIGIN` 会让它优先加载 `app/out/pc-linux/librexgpu-xenos.so`，构建产物若没同步过去，所有新探针都不会生效（本轮曾因此连续两次"探针不打印"）。

Why `sync_so.sh` exists: `renut` has `RUNPATH=$ORIGIN`, so it prefers `app/out/pc-linux/librexgpu-xenos.so`; if the freshly built library is not copied there, none of the new probes take effect (this cost two "probe prints nothing" runs today).
