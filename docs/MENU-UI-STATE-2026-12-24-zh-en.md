# 菜单 UI 现状实测（无输入干扰）/ Menu UI State With Input Churn Removed

> 2026-12-24 · Rise of the Tomb Raider (Xbox 360 CHT/CHS GOD TU4) → PC/Switch 静态重编译移植
> 关键变化：把自动按键脚本从"每 16 s 一次 A"改成"只在 30/40/50 s 各按一次 START"，UI 全部正常出图。

## 1. 中文

### 1.1 改了什么
`sdk/src/kernel/xam/xam_input.cpp` 里的 `kScript` 原本在 62 s 之后每 16 s 注入一次 A 键。A 键在主菜单上就是"继续/载入游戏"，于是模拟器一直在"主菜单 → 载入 → 黑屏读盘 → 主菜单"之间循环，窗口截到的大多是过渡画面，看起来就像"菜单不显示"。

现在只保留三次 START（30/40/50 s），之后不再注入任何按键。

### 1.2 无输入干扰下的实测画面

| 时间 | 画面 | 说明 |
| --- | --- | --- |
| 54 s | 标题画面 | `RISE OF THE TOMB RAIDER` LOGO 完整、有暗角压边、书房背景 |
| 80 s | 自动存档提示 | TR 圆形 LOGO + 繁中三行提示 |
| 195 s | 主菜单 | 8 项繁中菜单 + 存档信息 + Xbox Live 提示 + Y/X 按键提示 |

对应截图：`docs/screenshots/2026-12-24-noinput-title-54s.png`、`docs/screenshots/2026-12-24-noinput-autosave-80s.png`、`docs/screenshots/2026-12-24-noinput-menu-195s.png`。

### 1.3 逐帧亮度曲线说明的事
窗口 2 s 一帧连拍，末段近白像素数：

```
151s 0 → 155s 17 → 161s 54 → 167s 91 → 172s 98 → 191s 81 → 195s 294 → 199s 134
```

菜单是从 150 s 起**缓慢淡入**的，40 多秒才到位。本移植当前上屏速率约 **1 fps**（一轮 187 s 里 present 186 次），界面淡入/滑动这类动画是按帧推进的，所以在 1 fps 下要走几十秒才"显形"——这解释了为什么长时间看像是"UI 全丢"，其实是动画几乎定格。

### 1.4 前端 resolve 写入链路已闭环
新增 `[ROTTR front write result]`（`render_target_cache.cpp`，函数出口）实测：

```
[ROTTR front write result raw] n=1 dest=1C301000 copied=1 cleared=1 written=1C301000+00398000 extent=1C301000+00398000 scaled=0
[ROTTR front write result raw] n=2 dest=1BF61000 copied=1 cleared=1 written=1BF61000+00398000 extent=1BF61000+00398000 scaled=0
```

`copied=1 / cleared=1`、写入 `0x398000` 字节整帧、非 scaled 路径 —— 前缓冲 resolve 确实把整帧写进 guest 内存，且 `MarkRangeAsResolved` 会失效该范围纹理。

### 1.5 本轮还顺手修的
- D 盘被连拍目录写满（812 KB 可用）导致 `ninja` 报 `Error writing to build log: Input/output error`，已清理 `out/pc_runs` 下旧连拍/抓帧目录约 3 GB。
- `run_present_sweep.sh` 原来把 stderr 丢进 `/dev/null`，现在落到 `$OUT/stderr.log`（限 6 MB）。

### 1.6 下一步
1. 提帧率：`[ROTTR 2D0 wall]` 占全日志 89%（13651/15309 行），先关掉这类逐笔日志，再评估真正瓶颈。
2. 帧率上来后复测 150–200 s 段，确认菜单淡入恢复正常时长。
3. 在菜单满帧时刻抓前缓冲，与窗口画面对比。

## 2. English

### 2.1 What changed
The auto-input script in `sdk/src/kernel/xam/xam_input.cpp` used to inject an A press every 16 s after 62 s. On the main menu A means "Continue / Load Game", so the emulator kept cycling menu → loading → black read screen → menu, and window captures mostly landed on transition frames — which looked like "the menu never renders".

Only the three START presses (30/40/50 s) are kept now; nothing else is injected.

### 2.2 Screens captured with no input churn

| Time | Screen | Detail |
| --- | --- | --- |
| 54 s | Title | full `RISE OF THE TOMB RAIDER` logo, vignette, study background |
| 80 s | Auto-save notice | round TR logo + three Traditional Chinese lines about not powering off during auto-save |
| 195 s | Main menu | eight entries, save metadata, Xbox Live notice, Y/X prompts |

Screenshots: `docs/screenshots/2026-12-24-noinput-title-54s.png`, `docs/screenshots/2026-12-24-noinput-autosave-80s.png`, `docs/screenshots/2026-12-24-noinput-menu-195s.png`.

### 2.3 What the brightness curve says
Near-white pixel counts of the 2 s capture sweep, late segment:

```
151s 0 → 155s 17 → 161s 54 → 167s 91 → 172s 98 → 191s 81 → 195s 294 → 199s 134
```

The menu fades in slowly from 150 s and only settles after ~40 s. This port currently presents at about **1 fps** (186 presents in 187 s), and UI fade/slide animations advance per frame, so at 1 fps they need tens of seconds to become visible.

### 2.4 Front-buffer resolve write path is closed

```
[ROTTR front write result raw] n=1 dest=1C301000 copied=1 cleared=1 written=1C301000+00398000 extent=1C301000+00398000 scaled=0
[ROTTR front write result raw] n=2 dest=1BF61000 copied=1 cleared=1 written=1BF61000+00398000 extent=1BF61000+00398000 scaled=0
```

`copied=1 / cleared=1`, a full `0x398000`-byte frame, unscaled path — the front resolve really does write the whole frame into guest memory, and `MarkRangeAsResolved` invalidates that range.

### 2.5 Also fixed this round
- Drive D was full (812 KB free), making `ninja` fail with `Error writing to build log: Input/output error`; about 3 GB of old capture directories under `out/pc_runs` were removed.
- `run_present_sweep.sh` used to send stderr to `/dev/null`; it now writes `$OUT/stderr.log` (capped at 6 MB).

### 2.6 Next
1. Raise the frame rate: `[ROTTR 2D0 wall]` accounts for 89% of the log (13651/15309 lines); silence per-draw logging first, then measure the real bottleneck.
2. Re-measure the 150–200 s segment once fps is up.
3. Capture the front buffer at a fully faded-in menu frame and compare it with the presented window.
