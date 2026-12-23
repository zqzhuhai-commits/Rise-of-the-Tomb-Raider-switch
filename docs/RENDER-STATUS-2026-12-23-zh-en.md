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
