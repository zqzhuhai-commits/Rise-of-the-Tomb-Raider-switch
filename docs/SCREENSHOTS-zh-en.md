# 测试截图 / Test screenshots (2026-12-22)

全部为 PC 调试环（Linux x86_64 + `llvmpipe` 软件 Vulkan）直接截屏，1280×720。每张标注的是该帧整图的平均亮度（0–255）与不同颜色数量，"色数"越高表示画面里真正有结构的信息越多。
All captured from the PC debug ring (Linux x86_64, software Vulkan via `llvmpipe`) at 1280×720. Each caption gives the frame's mean luma (0–255) and the number of distinct colours; more colours means more real structure in the image.

## 输入被钳制后的对照 / After clamping the small-buffer input

### 1. 钳到 ±1.0，第 120 秒：mean 101.6，632 色 / clamped to ±1.0 at 120 s: 101.6, 632 colours

![clamp 1.0 at 120 s](imgs/09-clamp-1p0-120s.png)

辉光中开始出现可辨认的浅青色矩形与斑点区——这是 3D 场景的信息第一次穿过泛光链。基线同一时刻只有 145 色。
A pale cyan rectangle and speckled areas become visible inside the glow; this is the first time real 3D content reaches the frame. The unmodified baseline has 145 colours at the same moment.

### 2. 同一改法，第 60 秒：mean 66.2，418 色 / same change at 60 s: 66.2, 418 colours

![clamp 1.0 at 60 s](imgs/11-clamp-1p0-60s.png)

### 3. 小缓冲改填常数 0.18，第 120 秒：mean 137.6，420 色 / small buffers forced to 0.18 at 120 s: 137.6, 420 colours

![constant 0.18 at 120 s](imgs/10-const-0p18-120s.png)

三种改法都只在"泛光输入"这一级有效，形态仍是全屏椭圆、没有透视几何——说明白不是被钳制压出来的，而是更上游就已经饱和。
All three variants only act at the bloom-input stage; the shape stays a full-screen ellipse with no perspective geometry, so the white is produced further upstream, not by clamping.

### 4. 第 241 秒：白底 + 巨大透视黑面片 / at 241 s: white field plus a large perspective black quad

![white panel at 241 s](imgs/12-white-panel-241s.png)

这一帧里出现了一块带正确透视的黑面片和右缘的窗棂细线，是"几何其实在里面、只是被白盖住"的直接证据。
This frame shows a black quad with correct perspective and window-mullion lines at the right edge: direct evidence that the geometry is there and merely covered by white.

## 已入仓的更早证据 / Earlier evidence already in the repository

| 文件 / File | 内容 / What it shows |
|---|---|
| `imgs/01-baseline-glow-120s.png` | 基线 120 s，整屏椭圆辉光（88.8，145 色）/ baseline glow |
| `imgs/02-clamp-120s.png` | 早期钳制实验 / earlier clamp run |
| `imgs/03-const018-120s.png` | 早期常数实验 / earlier constant run |
| `imgs/04-edram2d0-gbuffer.png` | EDRAM `0x2D0` f0 @120 s：**正确的房间 G-buffer**（墙、书桌、显示器、书架、台灯）/ a correct room G-buffer |
| `imgs/05-edram388-oncamera.png` | EDRAM `0x388` f1 @120 s：屏幕上实际看到的东西 / what actually reaches the screen |
| `imgs/06-frontbuffer-raw.png` | 前台缓冲线性 dump（tiled 未解，横条纹）/ front buffer, raw |
| `imgs/07-cg-ok-40s.png` | Bink CG 40 s，正常 / Bink video, working |
| `imgs/08-stuck-white-321s.png` | 321 s 整屏平白卡住 / stuck white |

## 如何复现这些帧 / Reproducing these frames

```bash
./renut --game_data_root=<game_root> --update_data_root=<update_root> \
  --gpu_plugin=xenos --readback_resolve=full --async_shader_compilation=false \
  --nfsmw_captura_cada_s=60 --nfsmw_captura_max=3 \
  --vulkan_rottr_small_resolve_override=1 --vulkan_rottr_small_resolve_limit=1.0 \
  --input_script="95:START@1,101:START@1,140:A@0.5,180:A@0.5"
```

截图落在运行目录的 `capturas/`，文件名带秒数。宿主只有软件 Vulkan 时整机约 1.0–1.5 fps，所以"第 120 秒"对应的是游戏内很早的一段过场。
Screenshots land in `capturas/` with the elapsed seconds in the name. With software Vulkan the run is ~1.0–1.5 fps, so "120 s" is still a very early moment in the game.

## 2026-12-23：3D 画面修好之后 / After the 2026-12-23 3D fix

![gameplay at 121 s](imgs/14-gameplay-121s.png)

`imgs/14-gameplay-121s.png` — 210 秒游玩、第 121 秒：完整书房（地图墙 `RUSSIA / EASTERN EUROPE`、"DISGRACED!" 剪报板、自行车、老板椅、书桌、笔记本蓝屏、台灯、书架、纸箱、地毯）。整图均值 62.4、193 色；同一场景在修复前是 67.9 均值 / 158 色的"灰底 + 大椭圆"。
121 s of the 210 s run: the whole study (map boards, "DISGRACED!" clipping wall, bicycle, chair, desk, laptop with a blue screen, lamp, bookshelf, boxes, rug). Frame mean 62.4 with 193 distinct colours; the same scene before the fix was a flat grey wash with a large elliptical glow (mean 67.9, 158 colours).

复现 / Reproduce:

```bash
./renut --game_data_root=<game_root> --update_data_root=<update_root> \
  --gpu_plugin=xenos --readback_resolve=full --async_shader_compilation=false \
  --gamma_render_target_as_unorm16=false \
  --vulkan_submission_diagnostics=true \
  --nfsmw_captura_cada_s=12 --nfsmw_captura_max=18 \
  --input_script="20:START@0.3,28:A@0.3,40:A@0.3,100:START@0.3,104:A@0.3" --input_script_sticks=105
```

其余实拍帧（48 s / 96 s / 169 s / 206 s，均值 53.4 / 34.6 / 34.7 / 31.9）与逐帧数值见 `RENDER-STATUS-2026-12-23-zh-en.md`。
The other frames (48 / 96 / 169 / 206 s) and their numbers are in `RENDER-STATUS-2026-12-23-zh-en.md`.
