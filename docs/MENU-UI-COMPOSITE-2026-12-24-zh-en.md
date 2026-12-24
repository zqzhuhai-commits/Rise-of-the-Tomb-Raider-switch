# Menu UI: the 1280x720 "final resolve" is the background movie, not the UI composite
# 主菜单 UI：每帧那次 1280x720 “最终 resolve” 是背景影片，不是 UI 合成面

状态 / Status: 2026-12-24，诊断阶段（尚未修复）/ diagnostic stage, not yet fixed.

## 1. `src_fmt=12` 是 YUV 影片格式 / `src_fmt=12` is a YUV video format

`xenos::TextureFormat` 的取值（`sdk/include/rex/graphics/xenos.h`）/
Enum values from `sdk/include/rex/graphics/xenos.h`:

| 值 value | 名称 name | 说明 note |
| --- | --- | --- |
| 0 | `k_1_REVERSE` | packed 1-bit |
| 2 | `k_8` | 单通道 / single channel |
| 3 | `k_1_5_5_5` | 16-bit packed |
| 6 | `k_8_8_8_8` | RGBA8 |
| 12 | `k_Y1_Cr_Y0_Cb_REP` | **YUV 4:2:2，影片解码用 / used for video** |

之前观察到的 `[ROTTR final resolve src] dest=1D5A0000 src_base=388 src_fmt=12 1280x720`
（每帧 2.7 次）对应的其实是**主菜单背景影片**（ROTTR 主菜单的书房镜头是预制影片），
所以“在这张面上找不到菜单”是正常的：它本来就不该有 UI。
The per-frame 1280x720 resolve we had been tracking (`dest=1D5A0000`, `src_fmt=12`) is the
**menu background movie** decoder output (ROTTR's study-room menu background is a pre-rendered
movie), so "no menu in that surface" is expected — the UI was never meant to be there.

## 2. UI 文字其实每帧都在画 / the UI text is drawn every frame

对 base `0x388` 的绘制普查（`out/pc_runs/census/draws.csv`，41248 行，t=12–245 s）/
Census of draws landing on base `0x388` (41248 rows, t=12–245 s):

| PS | idx | blend | zen/zwr | 次数 count | 说明 note |
| --- | --- | --- | --- | --- | --- |
| `54F3D34D6CA6E309` | 42 | `00010001` | 1/1 | 8470 | 每帧多次的全屏 pass / full-screen pass, several per frame |
| `85CB342FE25698B9` | 6 | `01060106` | 1/0 | 1194 | **菜单 LOGO/文字四边形 / menu text quad ≈ 每帧一次 per frame** |
| `06D3AE19A218B4E2` | 6 / 45 | `00010001` | 1/1 | 435 / 290 | 单四边形合成 pass / single-quad composite pass |
| `1438B44864DC1640` | 24 | `00010001` | 1/1 | 290 | 24 索引面板 / 24-index panel |
| `9C1E08B0A3E866BC` | 15 | - | - | - | 纯色面板，已在更早的普查里 / flat panel, seen earlier |

1194 次 / 244 s ≈ **每次上屏一帧画一次**，说明“UI 只在脏帧才画”的旧结论是错的：
UI 一直在画，只是画完之后被同一帧里的全屏 pass 覆盖掉了。
1194 draws over 244 s ≈ **once per presented frame**, so the earlier "UI is only drawn on dirty
frames" conclusion is wrong: the UI is drawn continuously and then overwritten by a full-screen
pass within the same frame.

## 3. 菜单真正显示的瞬间没有文字绘制 / the frame where the menu is visible has no text draw

窗口截图里菜单确实完整显示的那一帧（t≈166 s）在 base 388 上只有 /
In the one frame where the window capture really shows the full menu (t≈166 s) base 388 only has:

```
54F3D34D6CA6E309 x20  (idx=42, 全屏 pass)
06D3AE19A218B4E2      (idx=6, 单四边形)
1438B44864DC1640      (idx=24)
A4A965C189287B99      (idx=1)
```

`85CB342FE25698B9`（文字）在该窗口内 **一次都没有**。
说明屏上看到的菜单来自 `06D3AE19A218B4E2` 这条**从纹理取样的合成 pass**，
而不是直接画到 EDRAM 的文字四边形。
`85CB342FE25698B9` does **not** appear at all in that window, so the visible menu comes from the
`06D3AE19A218B4E2` composite pass that **samples a texture**, not from the text quads drawn
straight into EDRAM.

## 4. 本轮新增探针 / new probe in this revision

`sdk/src/graphics/vulkan/texture_cache.cpp` 新增 `[ROTTR uicomp fetch]`：
在 `06D3AE19A218B4E2` / `1438B44864DC1640` 的每个取样点上打印 fetch 序号、base_page、
格式、尺寸、pitch、tiled、字节数、image_view 是否有效、纹理 usage（最多 48 行）。
该探针用来回答：这条合成 pass 取样的那张面，是不是 UI 真正画进去的那张。
`sdk/src/graphics/vulkan/texture_cache.cpp` adds `[ROTTR uicomp fetch]`, printing — for every
fetch of `06D3AE19A218B4E2` / `1438B44864DC1640` (max 48 lines) — the fetch index, base page,
format, size, pitch, tiling, byte count, whether the image view is valid, and the texture usage
state. It answers whether the composite pass samples the same surface the UI was drawn into.

## 5. 复现 / reproduce

```bash
cd D:/Codex/rottr-nx-port/app/out/pc-linux && ninja -j 12
cp sdk/out/linux-amd64/librexgpu-xenos.so sdk/out/linux-amd64/librexruntime.so app/out/pc-linux/
cd out/pc_runs && ./run_present_sweep.sh      # 205 s，每 2 s 截图，155 s 起抓面
grep -E "ROTTR uicomp fetch|ROTTR ui late" out/pc_runs/present_sweep/run.log
```

抓到的面写在 `out/pc_runs/` 根目录（`rottr_cap_s*_<base>_<w>x<h>_f<fmt>.ppm`），
不在运行子目录里。
Captured surfaces land in `out/pc_runs/` root, not in the run subdirectory.
