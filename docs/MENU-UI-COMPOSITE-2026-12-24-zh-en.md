# Menu UI: the 1280x720 resolve is an HDR composite (RGB10A2F as 16F), not a video
# 主菜单 UI：每帧那次 1280x720 resolve 是 HDR 合成面，不是影片

状态 / Status: 2026-12-24，诊断阶段（尚未修复）/ diagnostic stage, not yet fixed.

> **更正 / Correction（2026-12-24 晚）**：本文早前版本把 `fmt=12` 当成 YUV 影片格式，那是看错了枚举。
> resolve / EDRAM 用的是 `xenos::ColorRenderTargetFormat`，而 `[ROTTR front source] candidate` 一行里
> 的 fmt 是 `xenos::TextureFormat`，两套编号不同，不能直接比。更正后结论仍然成立：
> 那张 1280x720 面里确实没有菜单，但它不是影片，是 HDR 合成面。
> The earlier revision of this note read `fmt=12` as a YUV video format; that was an enum mix-up.
> Resolves/EDRAM use `xenos::ColorRenderTargetFormat` while the fmt column of
> `[ROTTR front source] candidate` is `xenos::TextureFormat`. The observation still stands — the
> 1280x720 surface really has no menu — but it is an HDR composite, not a movie.

## 1. 两套格式枚举 / two different format enums

`ColorRenderTargetFormat`（resolve 的 `color_edram_info.format`、`RB_COLOR_INFO.color_format`）/
`ColorRenderTargetFormat` (used by `color_edram_info.format` and `RB_COLOR_INFO.color_format`):

| 值 | 名称 | 说明 |
| --- | --- | --- |
| 0 | `k_8_8_8_8` | RGBA8 |
| 1 | `k_8_8_8_8_GAMMA` | sRGB |
| 2 | `k_2_10_10_10` | RGB10A2 |
| 3 | `k_2_10_10_10_FLOAT` | **7e3 HDR** |
| 12 | `k_2_10_10_10_FLOAT_AS_16_16_16_16` | **HDR，存为 16_16_16_16** |
| 14 | `k_32_FLOAT` | R32F |
| 15 | `k_32_32_FLOAT` | RG32F |

`TextureFormat`（`[ROTTR front source] candidate` 的 fmt 列）/
`TextureFormat` (the fmt column of `[ROTTR front source] candidate`):
0 = `k_1_REVERSE`、2 = `k_8`、3 = `k_1_5_5_5`、6 = `k_8_8_8_8`。

所以 `[ROTTR final resolve src] src_fmt=12` = `k_2_10_10_10_FLOAT_AS_16_16_16_16`，是 HDR 合成面；
“候选面里没有 fmt=12”是因为候选列表用的是另一套枚举，不代表缺失。
So `src_fmt=12` in `[ROTTR final resolve src]` means `k_2_10_10_10_FLOAT_AS_16_16_16_16`, an HDR
composite; “no fmt=12 among the candidates” only reflects the different enum, not a missing target.

## 2. UI 文字其实每帧都在画 / the UI text is drawn every frame

对 base `0x388` 的绘制普查（`out/pc_runs/census/draws.csv`，41248 行，t=12–245 s）/
Census of draws landing on base `0x388` (41248 rows, t=12–245 s):

| PS | idx | blend | zen/zwr | 次数 count | 说明 note |
| --- | --- | --- | --- | --- | --- |
| `54F3D34D6CA6E309` | 42 | `00010001` | 1/1 | 5643 | 每帧多次的全屏 pass / full-screen pass, several per frame |
| `85CB342FE25698B9` | 6 | `01060106` | 1/0 | 1194 | **菜单 LOGO/文字四边形 / menu text quad ≈ 每帧一次 per frame** |
| `5CA5E7630657E31C` | 42 | `00010001` | 1/0 | 2208 | 背景合成 / background composite |
| `06D3AE19A218B4E2` | 6 / 45 | `00010001` | 1/1 | 435 / 290 | 单四边形合成 pass |
| `1438B44864DC1640` | 24 | `00010001` | 1/1 | 290 | 24 索引面板 |

1194 次 / 244 s ≈ **每次上屏一帧画一次**，说明“UI 只在脏帧才画”的旧结论是错的。
1194 draws over 244 s ≈ **once per presented frame**, so the earlier "UI is only drawn on dirty
frames" conclusion is wrong.

## 3. 菜单真正显示的瞬间没有文字绘制 / the frame where the menu is visible has no text draw

窗口截图里菜单确实完整显示的那一帧（t≈166 s）在 base 388 上只有 /
In the one frame where the window capture really shows the full menu (t≈166 s) base 388 only has:

```
54F3D34D6CA6E309 x20  (idx=42, 全屏 pass)
06D3AE19A218B4E2      (idx=6, 单四边形)
1438B44864DC1640      (idx=24)
A4A965C189287B99      (idx=1)
```

`85CB342FE25698B9`（文字）在该窗口内 **一次都没有**，所以屏上那份菜单不是这些文字 quad 直接过来
的，而是某条从纹理取样的合成 pass 带来的。
`85CB342FE25698B9` does **not** appear in that window at all, so the menu on screen did not come
straight from those text quads but from a texture-sampling composite pass.

## 4. 新增探针 / probes added in this revision

- `[ROTTR uicomp fetch]`（`texture_cache.cpp`）：`06D3AE19A218B4E2` / `1438B44864DC1640` 取样点信息。
  实测这两条在 388 上的取样都是 256x256 / 128x128 纹理（page 1A4C8 / 1A4D8 / 1AC24 / 1AC1C），
  与 UI 层无关，已排除。
  Measured: those two composite passes sample 256x256 / 128x128 textures (pages 1A4C8 / 1A4D8 /
  1AC24 / 1AC1C), unrelated to the UI layer — ruled out.
- `[ROTTR ui rt key]`（`command_processor.cpp`）：UI 文字绘制实际写入的渲染目标 key。
- `[ROTTR ui front resolve check]`（`render_target_cache.cpp`）：前缓冲 resolve 读的源 key。

## 5. 复现 / reproduce

```bash
cd D:/Codex/rottr-nx-port/app/out/pc-linux && ninja -j 12
cp sdk/out/linux-amd64/librexgpu-xenos.so sdk/out/linux-amd64/librexruntime.so app/out/pc-linux/
cd out/pc_runs && ./run_present_sweep.sh      # 205 s，每 2 s 截图，155 s 起抓面
grep -E "ROTTR ui rt key|ROTTR ui front resolve check|ROTTR resolve dest hist|ROTTR swap hist" \
     out/pc_runs/present_sweep/run.log
```

抓到的面写在 `out/pc_runs/` 根目录（`rottr_cap_s*_<base>_<w>x<h>_f<fmt>.ppm`），不在运行子目录里。
Captured surfaces land in `out/pc_runs/` root, not in the run subdirectory.
