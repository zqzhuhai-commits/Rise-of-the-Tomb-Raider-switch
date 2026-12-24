# 已进入游戏：序章雪山实机 / Gameplay Reached: Prologue Mountain Climb

> 2026-12-24 · Rise of the Tomb Raider (Xbox 360 CHT/CHS GOD TU4) → PC/Switch 静态重编译移植
> 结果：从标题 → 主菜单 → 载入 → **实机序章（攀升／前往山頂）** 全线跑通。

## 1. 中文

### 1.1 怎么进去的
输入脚本 `sdk/src/kernel/xam/xam_input.cpp` 的 `kScript` 改为两段式：

| 时间 | 按键 | 作用 |
| --- | --- | --- |
| 30 / 40 / 50 s | START ×3 | 离开标题进入主菜单 |
| 205 s 起每 35 s | A | 主菜单「繼續」→ 载入存档 → 实机 |

前一轮的教训：菜单淡入在低帧率下要几十秒才完整，所以 A 不能太早按；也不能像最早那样每 16 s 一次（会在菜单与读盘之间反复跳）。

### 1.2 运行参数（这次用的）

```
--readback_resolve=none --async_shader_compilation=true --gpu_plugin=xenos
--gamma_render_target_as_unorm16=false --xam_input_auto_start=true
```

对比：`--readback_resolve=full` + `async=false` 时上屏约 **1 fps**；改成 `none` + `true` 后约 **2.4 fps**（352 s 里 present 689 次）。显卡较弱，帧率不是本阶段目标。

### 1.3 实机画面

- `2026-12-24-gameplay-230s.png`：雪山攀爬，顶部任务条「攀升／前往山頂」完整出字
- `2026-12-24-gameplay-347s.png`：同一段落推进，角色沿冰壁下行

UI 层（任务条、图标、文字）在实机场景里也正常合成，说明此前把 UI 归因为“上屏链路”的修复方向是对的。

### 1.4 目前画面问题（下一步）

1. 山体/积雪上大面积的斜纹与抖动噪点（像阴影图或后处理采样不足/抖动图案未消），属于实机渲染质量问题，不是 UI 问题。
2. 天空过曝光成纯白。
3. 帧率 2.4 fps，操作反馈很迟钝（弱显卡 + 静态重编译现状）。

## 2. English

### 2.1 How it was reached
The input script (`sdk/src/kernel/xam/xam_input.cpp`, `kScript`) is now two-stage:

| Time | Key | Effect |
| --- | --- | --- |
| 30 / 40 / 50 s | START ×3 | leave the title screen, reach the main menu |
| from 205 s, every 35 s | A | menu "Continue" → load save → gameplay |

The lesson from the previous round: at low frame rate the menu fade needs tens of seconds to settle, so A must not be pressed too early — and definitely not every 16 s (that bounced between the menu and the loading screen).

### 2.2 Launch flags used

```
--readback_resolve=none --async_shader_compilation=true --gpu_plugin=xenos
--gamma_render_target_as_unorm16=false --xam_input_auto_start=true
```

`--readback_resolve=full` + `async=false` presented at about **1 fps**; with `none` + `true` it is about **2.4 fps** (689 presents in 352 s). The GPU here is weak, so frame rate is not the goal of this stage.

### 2.3 In-game screens

- `2026-12-24-gameplay-230s.png`: mountain climb, objective banner "攀升／前往山頂" fully rendered
- `2026-12-24-gameplay-347s.png`: same sequence advancing, Lara moving down the ice wall

The UI layer (objective banner, icons, text) composites correctly over the 3D scene too, confirming the earlier UI diagnosis was on the right track.

### 2.4 Remaining visual issues (next)

1. Large diagonal hatching / dither noise across terrain and snow (looks like under-sampled shadow maps or a leftover dither pattern) — a gameplay rendering issue, not UI.
2. Sky over-exposes to pure white.
3. 2.4 fps means very sluggish input response (weak GPU plus the current static recompilation state).
