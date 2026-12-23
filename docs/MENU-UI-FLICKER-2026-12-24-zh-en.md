# 主菜单 UI：已能完整渲染，剩下的是"闪现"（2026-12-24）

# Main menu UI: it renders completely now — what is left is a flicker (2026-12-24)

## 中文

### 一句话结论

**"LOGO / 菜单 / 转圈图标不显示"这个判断需要修正**：在 2026-12-24 这一版里，主菜单是**完整画出来的**（繁体中文 8 项菜单 + 存档信息 + Xbox Live 离线提示 + 按键提示），但只在约 **1/3 的帧**上出现，看起来像闪一下就没。真正要修的是"UI 层与呈现缓冲之间缺少每帧的合成"，不是"UI 不画"。

### 证据 1：完整主菜单上屏（1280x720）

`docs/screenshots/2026-12-24-menu-full-166s.png`，取自 PC 运行 t≈166 s 的窗口截图：

- 左列菜单：`繼續 / 載入遊戲 / 新遊戲 / 探險隊 / 排行榜 / 選項 / 市集 / 製作群`
- 右上存档信息：`12/21/2026 · 05:50`、`山頂`、`0% 完成`、`古墓奇兵`
- 左下：`User`、`1/1`、Xbox Live 离线提示、`www.tombraider.com`
- 右下：`Y 變更儲存裝置`、`B 退回`

也就是说：UI 的绘制指令、字库、贴图、混合、坐标变换在这一版里都是对的。

### 证据 2：UI 是"闪现"，不是常驻（44 帧连拍量化）

同一段菜单期做 44 帧连拍（每 240 ms 一帧），统计菜单文字区域（x 150–470, y 40–340）里近白像素的数量：

| 帧区间 | 近白像素（UI 文字量） | 结论 |
| --- | --- | --- |
| 00–10（t≈159–163 s） | 81 | 无菜单 |
| 11–13（t≈163–164 s） | **294** | **菜单出现** |
| 14–16 | 75 | 已消失 |
| 17–19 | 10 | 无 |
| 20–43（t≈167–176 s） | 0 | 无（已切到加载/进游戏） |

即菜单文字在这段里只亮起约 **0.7 s**，随后消失；同一批连拍里相机（背景 3D）一直在动，说明这不是"画面冻结"。

### 证据 3：present 源与前缓冲的证据链

- `[ROTTR swap src]`（本轮新增探针）显示 present 采样的纹理地址在 **`1C301000` 与 `1BF61000` 之间交替**（1280x720、fmt=6、tiled=1），即双前缓冲交替呈现。
- 整轮 205 s 内，日志里 **`dest=1BF61000` 的 resolve 计数为 0**，`dest=1C301000` 只有 **2 次**；而 `dest=1F6B0000` 有 448 次（场景/中间面）。也就是说：**UI 所在的 EDRAM base 0x388 几乎从不被 resolve 到当前呈现用的前缓冲**。
- `[ROTTR front source]`（present 时刻列出 base 0x388 的所有活体目标）只有三个 key：`4388 640x4096 fmt=0`、`00C08388 1280x2048 fmt=3`、`01804388 640x4096 fmt=6` —— 没有一个是 1280x720 RGBA8 的"合成面"，说明 present 时刻的 base 0x388 目标和 UI 绘制时命中的目标并不是同一个形态。

### 下一步（正在做）

1. 在 present 时抓取 base 0x388 的 host RT 图像，与同一帧的窗口图像逐帧对比，确认「UI 在 388 里但没有进前缓冲」还是「UI 被同 base 的场景 pass 覆盖」。
2. 让 UI 层（0x388）每帧随当前前缓冲一起 resolve/合成，而不是依赖偶发的 resolve。

### 复现参数

```
--readback_resolve=full --gamma_render_target_as_unorm16=false
--xam_input_auto_start=true --vulkan_submission_diagnostics=true
--nfsmw_captura_cada_s=159 --nfsmw_captura_max=1
--banjo_captura_rafaga=44 --banjo_captura_rafaga_ms=240
```

---

## English

### One-line status

The earlier note "the LOGO / menu / spinner do not show" needs a correction: in the 2026-12-24 build the main menu **does render completely** (all eight Traditional-Chinese entries, save-slot info, the Xbox Live offline notice and the button hints). It only appears on roughly **one third of the frames**, which reads as a short flash. The remaining defect is therefore **the missing per-frame composition between the UI layer and the presented buffer**, not a missing UI draw.

### Evidence 1: the full menu on screen (1280x720)

`docs/screenshots/2026-12-24-menu-full-166s.png`, a window capture taken at t≈166 s of the PC run:

- Left column: `繼續 / 載入遊戲 / 新遊戲 / 探險隊 / 排行榜 / 選項 / 市集 / 製作群`
- Top right: `12/21/2026 · 05:50`, `山頂`, `0% 完成`, `古墓奇兵`
- Bottom left: `User`, `1/1`, the Xbox Live offline notice, `www.tombraider.com`
- Bottom right: `Y 變更儲存裝置`, `B 退回`

So the draw calls, the glyph atlas, the textures, the blend state and the 2D transforms are all correct in this build.

### Evidence 2: the UI flashes instead of staying (44-frame burst)

A 44-frame burst (one capture every 240 ms) across the same menu phase, counting near-white pixels inside the menu text area (x 150–470, y 40–340):

| Frames | Near-white pixels | Reading |
| --- | --- | --- |
| 00–10 (t≈159–163 s) | 81 | no menu |
| 11–13 (t≈163–164 s) | **294** | **menu visible** |
| 14–16 | 75 | gone again |
| 17–19 | 10 | none |
| 20–43 (t≈167–176 s) | 0 | none (loading / in-game) |

The menu text is lit for about **0.7 s** and then disappears, while the 3D background keeps animating in the same burst — so this is not a frozen frame.

### Evidence 3: presentation source versus front buffer

- The new `[ROTTR swap src]` probe shows the presented texture alternating between **`1C301000` and `1BF61000`** (1280x720, fmt=6, tiled=1) — a classic double front buffer.
- Over the whole 205 s run, resolves with **`dest=1BF61000` are 0** and `dest=1C301000` only **2**, while `dest=1F6B0000` has 448 entries. The EDRAM base `0x388` that carries the UI is therefore almost never resolved into the buffer that is actually presented.
- `[ROTTR front source]` (all live targets answering to base 0x388 at present time) reports only `4388 640x4096 fmt=0`, `00C08388 1280x2048 fmt=3` and `01804388 640x4096 fmt=6` — none of them is a 1280x720 RGBA8 composite surface, so the target hit by the UI draws and the target present sees are not the same shape.

### Next steps

1. Capture the host render target of base 0x388 at present time and diff it against the window frame of the same frame, to decide between "UI is in 0x388 but never reaches the front buffer" and "the scene pass overwrites it afterwards".
2. Make the UI layer (0x388) resolve/composite together with the current front buffer every frame instead of relying on a rare resolve.

### Reproduction

```
--readback_resolve=full --gamma_render_target_as_unorm16=false
--xam_input_auto_start=true --vulkan_submission_diagnostics=true
--nfsmw_captura_cada_s=159 --nfsmw_captura_max=1
--banjo_captura_rafaga=44 --banjo_captura_rafaga_ms=240
```
