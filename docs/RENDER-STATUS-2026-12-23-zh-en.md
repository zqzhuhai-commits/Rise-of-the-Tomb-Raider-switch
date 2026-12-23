# 3D 画面修复记录（2026-12-23）／3D Rendering Fix (2026-12-23)

> 中文在前，English below.
> 本文件只讲这一次修复：症状、罪魁、证据、改法与剩余问题。
> 完整实验史见 `docs/rottr-lab-notes.md` §24；上一版现状见 `docs/RENDER-STATUS-2026-12-22-zh.md`。

---

## 一、结论（中文）

3D 场景从「整屏灰白 + 底部大椭圆辉光」变成**正常渲染的游戏画面**（地图墙、剪报板、自行车、老板椅、
笔记本蓝屏、台灯、书架、地毯，随镜头逐帧变化）。罪魁是**一条 pass**：

| 项 | 值 |
|---|---|
| 像素着色器 | `ps = 6552BFF0A8D3AC16`（1280×720，60 索引） |
| 顶点着色器 | `FBD10178B2E566DE` |
| 目标 | EDRAM `0x388`，`format=12`（`k_2_10_10_10_FLOAT_AS_16_16_16_16` → `VK_FORMAT_R16G16B16A16_SFLOAT`），`surface_pitch=1280` |
| 混合 | `RB_BLENDCONTROL = 06010601` → 颜色 `src×ONE + dst×SRC_ALPHA`，alpha 同 |
| 采样 | `tf0 = 1EDA0000`（深度 `k_24_8_FLOAT` 1280×720）、`tf1 = 1F4D0000`（`k_16_16_FLOAT` 640×360）、`tf2 = 1F6B0000`（`k_16_16_16_16` 640×360 大气遮罩）、`tf3 = 1B8CA000`（256×256） |

## 二、证据链

### 2.1 位置精确到帧内第 27 条
`--vulkan_rottr_hdr_chain_s` 逐槽读回 `0x388` HDR 面的**原始浮点**（`[ROTTR hdr stats]`）：

- 第 1–26 条（含延迟光照合成 `EB483070BEC9F372`）：`raw_mean 0.310 / 0.135 / 0.045`，`min 0.000`，`max 4.8` → **正常场景**
- 第 27 条（上面这条 ps）：`raw_min` **恰好 16.000**，`mean 16.6`，`max 25.6` → **整面被压成常量，场景消失**

### 2.2 反汇编 + 常量：为什么是 16
`dump_6552BFF0A8D3AC16.ucode.txt` 收尾：

```
/* 5.1 */ exece
          mad r3.xyz_, r3.xyzz, c255.zzzz, c254.zzzz
          max oC0, r3, r3
```

即 `oC0.rgb = mask × c255.z + c254.z`。新增 `[ROTTR fog const]` 直接从
`XE_GPU_REG_SHADER_CONSTANT_256_X + n*4` 读像素常量：

```
c26  = 0.200003 / -2.9326884e-06 / -1.0000305 / 1.0000305    深度线性化
c132 = 0.01 / -0.1 / 262016 / 0
c254 = 1 / 0.25 / 16 / 0                                      ← c254.z = 16
c255 = 0.03125 / -1 / 0.5 / -0.25                             ← c255.z = 0.5
```

`c255.z = 0.5` 与 `c254.y = 0.25` 正好对应 1280→640 的采样缩放与半像素偏移，
说明这组常量确实属于本 pass，`+16.0` 是它自带的。

### 2.3 遮罩输入是空的
`[ROTTR fog mask]`（按 guest 页 `1F6B0` + `k_16_16_16_16` + 640×360 命中，untile 后统计）：

```
all_zero=0.00% red_zero=100.00% mean=0.0/0.0/0.0/2048.0 min=0/0/0/2048 max=0/0/0/2048
```

RGB 全 0，alpha 恒为 `2048/65535 = 0.03125`（恰好等于 `c255.x`）。

同时 `[ROTTR fog depth]` 证明深度是好的：`zero=0.00% nonzero=100.00% saturate=0.00%`。
→ **不是深度解码问题，是这张 64bpp 遮罩没被填**。

### 2.4 于是画面被这样抹平
遮罩为 0 → `rgb = 0×0.5 + 16 = 16`、`alpha ≈ 0.031` → 混合 `16 + dst×0.031`
→ 整面均匀 16（`min` 精确等于 16.000），场景被乘没；后面调色/泛光再把它变成「灰底 + 椭圆」。

## 三、改法

`sdk/src/graphics/vulkan/command_processor.cpp`，新增 cvar `vulkan_rottr_skip_empty_fog_pass`（默认 `true`）：

- 命中 `ps = 6552BFF0A8D3AC16` 时，每帧检查 `1F6B0000` 起 1,843,200 B 的遮罩（每 4096 B 采样一次）
- 非零样本 ≤ 4 → 判定该帧没有真正的大气遮罩，直接丢弃这条 draw（日志 `[ROTTR fog guard]`）
- 有真实内容时照常绘制，游戏内的大气层不受影响

## 四、修复前后（210 s 连跑，镜头跟随漂移）

| 时间 | 修复前 | 修复后 |
|---|---|---|
| 48 s | 67.9 / 158 色 | 53.4 / 182 色 |
| 96 s | 67.9 / 158 色 | 34.6 / 183 色 |
| 121 s | 67.9 / 158 色 | 62.4 / 193 色 |
| 169 s | 67.9 / 158 色 | 34.7 / 208 色 |
| 206 s | 67.9 / 158 色 | 31.9 / 182 色 |

（`均值/唯一色数`，每 8 像素抽样。）全程无整屏灰白、无冻结。

## 五、仍未解决

1. **菜单 / 开场吸引画面偏暗**：该状态下遮罩确实没被填，守卫会跳过整条 pass——结构正确但缺那层暖光。
   根因是「谁该把遮罩 resolve 到 `1F6B0000`」还没找到：`[ROTTR copy op]` 里写 `1F6B0000` 的四条解析
   目标格式全是 8-bit（`dest_fmt=6/7/2`），没有一条是 64bpp。
2. **游戏内偶发大块纯黑面片**：一块随镜头转动的 3D 几何（疑似体积光 / 投影锥）渲染成不透明黑。

## 六、本轮新增诊断 cvar 与日志

- cvar：`vulkan_rottr_hdr_chain_s`、`vulkan_rottr_all_targets_probe`、`vulkan_rottr_all_targets_base`、`vulkan_rottr_skip_empty_fog_pass`
- 日志 tag：`[ROTTR hdr chain]`、`[ROTTR hdr stats]`、`[ROTTR fog mask]`、`[ROTTR fog depth]`、`[ROTTR fog const]`、`[ROTTR fog guard]`、`[ROTTR copy op]`、`[ROTTR rt created]`

---

# English

## 1. Result

The 3D scene went from "a full-screen grey wash with a large elliptical glow at the bottom" to a **correctly rendered
game frame** (map board, newspaper clippings, bicycle, office chair, laptop with a blue screen, lamp, bookshelf, rug),
changing frame by frame with the camera. The culprit is **one pass**:

| Item | Value |
|---|---|
| Pixel shader | `6552BFF0A8D3AC16` (1280×720, 60 indices) |
| Vertex shader | `FBD10178B2E566DE` |
| Target | EDRAM `0x388`, `format=12` (`k_2_10_10_10_FLOAT_AS_16_16_16_16` → `R16G16B16A16_SFLOAT`), `surface_pitch=1280` |
| Blend | `RB_BLENDCONTROL = 06010601` → colour `src×ONE + dst×SRC_ALPHA` |
| Inputs | `tf0 = 1EDA0000` (depth `k_24_8_FLOAT` 1280×720), `tf1 = 1F4D0000` (`k_16_16_FLOAT` 640×360), `tf2 = 1F6B0000` (`k_16_16_16_16` 640×360 atmosphere mask), `tf3 = 1B8CA000` (256×256) |

## 2. Evidence

**Draw 27 of the frame.** Reading back the raw floats of the `0x388` HDR surface pass by pass
(`vulkan_rottr_hdr_chain_s`, `[ROTTR hdr stats]`):

- draws 1–26 (including the deferred-lighting composite `EB483070BEC9F372`): `raw_mean 0.310 / 0.135 / 0.045`,
  `min 0.000`, `max 4.8` — a normal scene;
- draw 27 (this shader): `raw_min` **exactly 16.000**, `mean 16.6`, `max 25.6` — the whole surface flattened.

**Why 16.** The shader ends with `mad r3.xyz_, r3.xyzz, c255.zzzz, c254.zzzz` / `max oC0, r3, r3`, i.e.
`oC0.rgb = mask × c255.z + c254.z`. A new `[ROTTR fog const]` dump reads the pixel constants directly:

```
c26  = 0.200003 / -2.9326884e-06 / -1.0000305 / 1.0000305
c132 = 0.01 / -0.1 / 262016 / 0
c254 = 1 / 0.25 / 16 / 0          <- c254.z = 16
c255 = 0.03125 / -1 / 0.5 / -0.25 <- c255.z = 0.5
```

`c255.z = 0.5` and `c254.y = 0.25` are exactly the 1280→640 scale and half-texel offset, so the constants belong to
this pass and the `+16.0` is its own.

**The mask is empty.** `[ROTTR fog mask]` untiles the 640×360 `k_16_16_16_16` buffer at `1F6B0000`:

```
all_zero=0.00% red_zero=100.00% mean=0.0/0.0/0.0/2048.0 min=0/0/0/2048 max=0/0/0/2048
```

RGB are zero, alpha is a constant `2048/65535 = 0.03125` (equal to `c255.x`). `[ROTTR fog depth]` shows the depth
buffer itself is healthy (`zero=0.00% nonzero=100.00% saturate=0.00%`), so this is not depth decoding — the 64bpp mask
is simply never filled.

**The wipe.** `rgb = 0×0.5 + 16 = 16`, `alpha ≈ 0.031`; with `src×ONE + dst×SRC_ALPHA` the result is `16 + dst×0.031`
— a flat 16 everywhere, the scene multiplied away, later turned into the grey wash with an elliptical glow by the
tone-mapping and bloom chain.

## 3. Fix

`sdk/src/graphics/vulkan/command_processor.cpp`, new cvar `vulkan_rottr_skip_empty_fog_pass` (default `true`): when
the draw's pixel shader is `6552BFF0A8D3AC16`, sample the 1,843,200 bytes of the mask at `1F6B0000` once per frame
(one byte every 4096). Four or fewer non-zero samples means the atmosphere mask was never produced for this state, so
the draw is dropped (`[ROTTR fog guard]`). When the mask does hold real content the pass draws as before, so in-game
atmosphere is untouched.

## 4. Before / after (210 s run, camera drifting)

| Time | Before | After |
|---|---|---|
| 48 s | 67.9 / 158 colours | 53.4 / 182 colours |
| 96 s | 67.9 / 158 colours | 34.6 / 183 colours |
| 121 s | 67.9 / 158 colours | 62.4 / 193 colours |
| 169 s | 67.9 / 158 colours | 34.7 / 208 colours |
| 206 s | 67.9 / 158 colours | 31.9 / 182 colours |

(mean / distinct colours, sampled every 8th pixel.) No grey wash and no frozen frames during the whole run.

## 5. Still open

1. **Menus and the attract loop are dark.** In that state the mask really is unproduced, so the guard drops the whole
   pass: the structure is right but the warm atmospheric layer is missing. Which operation should resolve the mask into
   `1F6B0000` is still unknown — the four copies that write that address in `[ROTTR copy op]` all have 8-bit destination
   formats (`dest_fmt = 6/7/2`), none is 64bpp.
2. **An occasional large pure-black quad in game.** A piece of 3D geometry that turns with the camera (likely a
   volumetric light or projection cone) renders as opaque black.

## 6. Diagnostics added

cvars: `vulkan_rottr_hdr_chain_s`, `vulkan_rottr_all_targets_probe`, `vulkan_rottr_all_targets_base`,
`vulkan_rottr_skip_empty_fog_pass`. Log tags: `[ROTTR hdr chain]`, `[ROTTR hdr stats]`, `[ROTTR fog mask]`,
`[ROTTR fog depth]`, `[ROTTR fog const]`, `[ROTTR fog guard]`, `[ROTTR copy op]`, `[ROTTR rt created]`.

---

## 七、2026-12-23 续：这块遮罩到底喂给了谁（中）

`--vulkan_rottr_log_draws_to_base=904` 跑 215 s 得到 **91 条** 不同 ps。同一个地址 `1F6B0000` 被两种格式读：
`A59C933749039366` / `BF8809C59DB3F666` 按 **f6（8-bit RGBA 640x360，921,600 B）**，而
`6552BFF0A8D3AC16` / `269861D7E7729649` / `5A17E4555E246566` / `BB2AD53896FFC382` 按 **f26（`16_16_16_16`，1,843,200 B）**。
与 `1F7A0000` 只隔 `0xF0000`，正好是 8-bit 版的容量 ⇒ 这是**半分辨率暂存池**，64bpp 那一版在本移植里从未被写入。

实验：把守卫放宽成"任何以 f26 采 `1F6B0000` 的 draw，遮罩为空就丢"，跑同一个 215 s 脚本：

| | 原来（只丢雾 pass） | 放宽后（丢全部） |
|---|---|---|
| 152–202 s 的纯黑面片 | 出现，暗像素 54.6 % | **消失**，17 % |
| 画面均值（142–193 s） | 58.7 / 62.4 / 63.3 / 62.1 / 61.5 / 61.3 | **约 16.4**，只剩几何轮廓 |
| 台灯、泛光、大气 | 正常 | 全部消失 |

结论：**跳过只是止血**。那几条 pass 是大气与体积光的加光，遮罩为空时才会退化成常量 16 或纯黑面片。
所以最终形态保留窄守卫（`vulkan_rottr_skip_empty_fog_pass=true`），把"全砍"放在
`vulkan_rottr_skip_empty_fog_samplers`（默认 **false**）里当取证开关。

下一步：在 `IssueCopy()` 里按目标地址过滤，把 4 条写 `1F6B0000` 的 8-bit 解析的源 EDRAM base / 格式打出来，
判断是"少了一次 64bpp 解析"还是"格式映射把 64bpp 写成了 8-bit"。

## 7. Follow-up, 2026-12-23 (en)

`--vulkan_rottr_log_draws_to_base=904` over 215 s lists **91 distinct pixel shaders**. The same address
`1F6B0000` is sampled in two formats: `A59C933749039366` / `BF8809C59DB3F666` read it as **f6 (8-bit RGBA
640x360, 921,600 B)**, while `6552BFF0A8D3AC16` / `269861D7E7729649` / `5A17E4555E246566` /
`BB2AD53896FFC382` read it as **f26 (`16_16_16_16`, 1,843,200 B)**. The next 640x360 buffer, `1F7A0000`, is
only `0xF0000` away — exactly the 8-bit capacity — so this is a **half-resolution scratch pool**, and the 64bpp
version of it is never written in this port.

Experiment: widen the guard to "any draw sampling `1F6B0000` as f26 while the mask is empty".

| | Before (fog pass only) | Widened (everything) |
|---|---|---|
| Black quad at 152–202 s | present, 54.6 % dark | **gone**, 17 % |
| Frame mean (142–193 s) | 58.7 / 62.4 / 63.3 / 62.1 / 61.5 / 61.3 | **≈16.4**, geometry only |
| Lamp, bloom, atmosphere | normal | all gone |

So skipping is only a tourniquet: those passes carry the atmospheric and volumetric lift, and with an empty mask
they degrade to a constant 16 or a solid black quad. The narrow guard stays on by default
(`vulkan_rottr_skip_empty_fog_pass=true`); the wide one is `vulkan_rottr_skip_empty_fog_samplers=false`, a
diagnostic switch. Next: filter `IssueCopy()` by destination address and print the source EDRAM base and format
of the four 8-bit resolves, to tell a missing 64bpp resolve from a wrong format mapping.

## 8. Second half of 2026-12-23 / 当日下半场

### 8.1 What actually writes `1F6B0000` / 到底谁在写 `1F6B0000`

The checkpoint that already existed in `render_target_cache.cpp` (`[ROTTR 1F6B0 resolve checkpoint]`) answers
it: the source is **always the HDR composition surface `0x388`**, and the destination formats are
`copy_dest_format=6` = `k_16_16_FLOAT` and `7` = `k_16_16_16_16_FLOAT` — `CopyDestFormat` shares the
`ColorRenderTargetFormat` numbering, so the earlier "8-bit resolve" reading was an enum mistake. Extent
`0xF0000` = 983,040 B = 640x384 x 4 B, i.e. a 32 bpp float row-aligned image.

A new probe (`--vulkan_rottr_probe_1f6b0=true`) dumps the pool right after each resolve that covers it:

```
[ROTTR 1F6B0 producer] n=1 len=983040 nonzero=98.33% mean=236.1/0.0/0.0/0.0
[ROTTR 1F6B0 producer] n=3 len=983040 nonzero=98.16% mean=19.9/68.6/54.8/37.6
[ROTTR 1F6B0 producer] n=4 len=3768320 nonzero=99.81% mean=33.5/110.2/85.3/55.0
```

The pool **is** filled (the earlier all-zero dump was taken before frame ≈103, i.e. before the first resolve -
the `load_base`-triggered probe simply fired too early).

### 8.2 A real bug that got fixed: readback resolves never reported their range / 修掉一个真 bug

`IssueCopy_ReadbackResolvePath()` copies the resolve result into guest memory with the CPU, then only told the
texture cache (`MarkRangeAsResolved`). It never called `shared_memory_->RangeWrittenByGpu()`, so the shared
memory mirror that textures are uploaded from kept the old zeros: guest memory held a filled atmosphere mask
while every sampling pass uploaded an empty one. Fixed with `vulkan_rottr_resolve_range_written` (default
**true**). The fog guard's emptiness test also reads guest memory now instead of the mirror.

### 8.3 Format hypotheses, all tested and rejected / 格式假设全部试过

`vulkan_rottr_1f6b0_linear8`: 0 = leave the fetch alone (default), 1 = linear 8-bit, 2 = tiled 8-bit,
3 = `16_16_16_16_FLOAT`, 4 = `16_16_FLOAT`.

| Mode | Mean | Picture | Verdict |
|---|---|---|---|
| 0 default | 54-63 | complete study, correct warm light | keep |
| 1 linear 8-bit | 48.6 | row-band tearing (wrong pitch/layout) | no |
| 2 tiled 8-bit | 23 -> 62 | structure perfect, whole frame tinted red/orange | no (but proves the pool is read) |
| 3 `16_16_16_16_FLOAT` | 26 | magenta block tearing | no |
| 4 `16_16_FLOAT` | 68 / 9 | old white-oval regression | no |

Mode 2 removing the black quad while tinting everything red is the important signal: the pool's contents are
sampled, the remaining defect is scale/layout, not a missing producer.

### 8.4 Current guard shape / 当前守卫形态

`vulkan_rottr_skip_fog_pass_always` (default **true**) drops `6552BFF0A8D3AC16` unconditionally, because in this
port it takes its constant branch in every captured state and writes a flat 16.0 across the HDR surface.
`vulkan_rottr_skip_empty_fog_pass` (now default false) keeps the conditional variant for A/B runs.

Best frame of this round: `docs/imgs/16-gameplay-202s.png` (1280x720, mean 63.0, 4.1 % dark, no black quad).
The menu/attract state stays dim but is structurally correct - `docs/imgs/17-menu-80s.png`.
## 9. 2026-12-23 晚场：菜单黑面板归到 UI 层 / Menu black panel traced to the UI layer

### 9.1 中文

菜单/开场画面（~80 s）整体已经正常：书桌、软木板、台灯、笔记本全部亮起来，像素均值 **35.1**、暗像素 24.6%，
比上一版入库的 17 号图（mean 16.6）亮一倍多。剩下的缺陷只有正中一块 ~720x275 的纯黑矩形。

- **不是大气 pass**：把 `0x1F6B0000` 池子剩下的三个消费者（`269861D7E7729649` / `5A17E4555E246566` / `BB2AD53896FFC382`）
  一起丢掉，画面不变。加上已丢的 `6552BFF0A8D3AC16`，四个读 `k_16_16_16_16` 遮罩的 pass 全部排除。
- **是 UI 层**：丢掉 `9C1E08B0A3E866BC` → 黑矩形消失，**同时整层 UI 也消失**，画面回到暗底 3D。
  说明黑矩形是 `0x2D0` 这一层里的一笔，`9C1E08B0` 是把该层压进画面的合成 pass。
- `0x2D0` 在菜单期共 **56 个不同的 pixel shader**（`--vulkan_rottr_log_draws_to_base=720` 普查），
  含字体页 `85CB342FE25698B9`（256x64，f50=`8_8_8_8_AS_16_16_16_16` / f51=`DXT1_AS_16_16_16_16`，两种宿主格式都已注册）。
- 78 s 的整帧清单（800 笔）显示：该帧 `0x2D0` **一笔都没有**，UI 层是留在 EDRAM 里被合成的；
  帧内最可疑的一族是大量 `ps=0000000000000000`、`idx=1`、blend `07060706`/`06010601` 的绘制
  （tf0 分别指向 `1AC24000` 128x128 f51 与深度 `1EDA0000`）。

顺带修掉一个真 bug：逐 draw 抓图的激活条件依赖 `frame_current_` 前进，而它在一次 submission 内不前进，
导致 `at_s=78/80` 的抓图**永远静默无输出**。新诊断 `vulkan_rottr_log_draw_frame_{base,at_s,max}`
改为按时间激活（`base=-2` 表示任意目标），第一次就抓到了 78 s 的整帧。

**仍然开放**：黑矩形到底是 UI 层哪一笔画的（待按 56 个 hash 分批二分）；菜单文字仍不出现；
游戏内偶发大块黑面片。

### 9.2 English

The attract/menu frame (~80 s) is now broadly correct: desk, corkboard, lamp and notebook all lit, frame mean
**35.1** with 24.6 % dark pixels — more than double the previously committed `17-menu-80s.png` (mean 16.6).
The only remaining defect is a ~720x275 pure-black rectangle in the middle.

- **Not an atmosphere pass.** Dropping the three remaining consumers of the `0x1F6B0000` pool
  (`269861D7E7729649`, `5A17E4555E246566`, `BB2AD53896FFC382`) changes nothing. Together with the already
  dropped `6552BFF0A8D3AC16`, all four `k_16_16_16_16` mask consumers are excluded.
- **It is the UI layer.** Dropping `9C1E08B0A3E866BC` removes the black rectangle **and the whole UI layer**
  at the same time, leaving the dim 3D base. So the rectangle is one of the draws into `0x2D0`, and
  `9C1E08B0` is the composite pass that folds that layer into the frame.
- `0x2D0` receives **56 distinct pixel shaders** in the menu state (`--vulkan_rottr_log_draws_to_base=720`),
  including the font page used by `85CB342FE25698B9` (256x64, f50=`8_8_8_8_AS_16_16_16_16`,
  f51=`DXT1_AS_16_16_16_16`; both host formats are registered, so this is not a missing-format problem).
- The 800-draw frame listing at 78 s shows `0x2D0` receiving **no draws at all** in that frame: the UI layer
  stays resident in EDRAM and is simply composited. The most suspicious family in that frame is a large group of
  `ps=0000000000000000`, `idx=1`, blend `07060706` / `06010601` draws (tf0 pointing at `1AC24000` 128x128 f51
  and at the depth surface `1EDA0000`).

Also fixed a real diagnostic bug: per-draw capture gated on `frame_current_` advancing, but that counter does not
advance inside a single submission, so every `at_s=78/80` capture was **silently empty**. The new
`vulkan_rottr_log_draw_frame_{base,at_s,max}` diagnostics gate on elapsed time instead (`base=-2` = any target)
and captured the 78 s frame on the first try.

**Still open:** which of the 56 UI draws paints the black rectangle; menu text still missing; occasional large
black quads in gameplay.