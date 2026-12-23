# 菜单阶段进展 / Menu-phase progress — 2026-12-24

## 中文

### 今天确认的事实

1. **标题画面已经完全正常**：LOGO、「RISE OF THE TOMB RAIDER」、繁中「按下 ▶」、右侧转圈图标全部出图
   （见 `screenshots/2026-12-24-title-with-spinner.png`）。这是标题态 UI 第一次连转圈都完整。
2. **START 能推过标题**：因为 `XamInputGetState` 注入现在每次都递增 `dwPacketNumber`，guest 不会再把按键当重复包丢掉。
3. **过了标题之后是书房场景（正对书桌/笔记本的那一机位），但 2D UI 层整个消失**：
   - 上屏合成面 `0x388` 在同一时刻抓帧里只有 3D，没有任何 UI（`screenshots/2026-12-24-388-no-ui.png`）；
   - 抓 `0x2D0`（EDRAM 里名为 0x2D0 的面）在这个阶段拿到的是**法线图（G-buffer）**，不是 UI 前缓冲
     （`screenshots/2026-12-24-2d0-gbuffer.png`）——说明 0x2D0 这个 EDRAM 基址在本阶段被 3D 复用了。
4. **对整个运行期间做按 base 统计的绘制日志**（`[ROTTR draw base]`，18k 行）：
   - 0x388 收到 10496 笔、0x2D0 收到 7140 笔；
   - 但在书房阶段，**没有任何一笔**属于 UI 的像素着色器（LOGO/文字 `85CB342F…`、纯色面板 `9C1E08B0…`、图标 `1C655FDB…`）；
   - 这些 UI 着色器在一个运行里只出现 11~33 笔，全部集中在标题态。
   ⇒ 结论：**不是合成把 UI 丢了，而是 guest 在书房（主菜单背景）阶段根本没有把 UI 发出来。**
5. 加了 A 键/A 键连点脚本（`kScript` + 每 6 秒一次的 A/下方向脉冲）跑 250 秒，书房场景光照在动、3D 持续渲染，
   但依旧没有任何 UI 绘制、画面也没有菜单 —— 排除"只是没按键"。

### 现场留下的探针（本包内代码）

- `[ROTTR draw base]`：40 s 之后按 base 记录每笔绘制的 ps/vs/顶点数/视口（上限 2 万行）。
- `[ROTTR 2D0 wall]` + `CaptureAllTargetsForBase(0x2D0 …)`：把 0x2D0 名下**所有**同名面按 key 分别 dump。
- `[ROTTR pair dump]`：每 20 秒一次，同时抓 `0x388`（上屏）和 `0x2D0`，用于和截图对齐时刻。
- `[ROTTR ui any]` / `[ROTTR ui draw]` / `[ROTTR ui capture]`：命中 UI 三个着色器时打印绘制状态，
  并在该笔之后立刻把 `0x388` 复制出来（画后快照，用于判断"画了但被后续pass覆盖"）。
- `[ROTTR ui canary]`：每 2000 笔 0x388 绘制打一行，用来验证探针作用域确实在执行。

### 下一步（按优先级）

1. UI 的绘制可能不走主 `IssueDraw` 主体（矩形列表/点精灵那条路径有单独的早退分支），
   需要把上面三个探针搬到该分支里再确认一次。
2. 如果确认 guest 真的不发 UI：重点查前台状态机依赖的异步调用（存档/用户档案/内容枚举），
   对照参考视频里"标题→主菜单"之间 guest 应该等什么。
3. 保留 `patches/` 里 issue #1 的七个修复（已全部移植），这些是标题能出图的前提。

---

## English

### What was confirmed today

1. **The title screen is fully correct now** — logo, “RISE OF THE TOMB RAIDER”, the Chinese
   “按下 ▶” prompt and the spinning controller icon all render
   (`screenshots/2026-12-24-title-with-spinner.png`). First time the title UI is complete, spinner included.
2. **START advances past the title**: the `XamInputGetState` injection now bumps `dwPacketNumber`
   on every press, so the guest no longer drops the pad state as a duplicate packet.
3. **After the title the study-room front-end background plays, but the whole 2D UI layer is gone**:
   - a `0x388` (composed screen) capture at the same moment contains only 3D, no UI
     (`screenshots/2026-12-24-388-no-ui.png`);
   - a `0x2D0` capture in this phase returns **a G-buffer normal image**, not the UI front buffer
     (`screenshots/2026-12-24-2d0-gbuffer.png`) — the 0x2D0 EDRAM base is reused by 3D here.
4. **Per-base draw census for the whole run** (`[ROTTR draw base]`, ~18k lines):
   - 0x388 receives 10496 draws, 0x2D0 receives 7140;
   - in the study-room phase **not a single draw** uses a front-end UI pixel shader
     (logo/text `85CB342F…`, flat panel `9C1E08B0…`, icon `1C655FDB…`);
   - those UI shaders appear only 11–33 times per run, all of them on the title screen.
   ⇒ **The composite is not dropping the UI — the guest never submits it in the menu phase.**
5. A 250-second run with an A-button script (`kScript` plus an A/d-pad pulse every 6 s) keeps the room
   animating and 3D rendering, still with zero UI draws and no menu on screen — so “we just did not press anything” is ruled out.

### Probes left in this bundle

- `[ROTTR draw base]` — per-base draw log after 40 s (ps/vs/vertex count/viewport, 20k line cap).
- `[ROTTR 2D0 wall]` + `CaptureAllTargetsForBase(0x2D0 …)` — dumps every surface that answers to base 0x2D0.
- `[ROTTR pair dump]` — every 20 s, captures `0x388` and `0x2D0` together so they can be matched to a screenshot.
- `[ROTTR ui any]` / `[ROTTR ui draw]` / `[ROTTR ui capture]` — logs the draw state whenever one of the three
  UI shaders is seen, then copies `0x388` right after that draw (post-draw snapshot).
- `[ROTTR ui canary]` — one line per 2000 draws to 0x388, proving the probe scope really executes.

### Next steps

1. The UI may not travel through the main `IssueDraw` body (rectangle-list / point-sprite paths have their
   own early-exit branches); move the probes there and re-check.
2. If the guest really submits no UI: focus on the async calls the front end waits for
   (save storage / user profile / content enumeration) and compare against the reference video’s
   title → main-menu transition.
3. Keep the seven issue-#1 fixes already ported — they are the prerequisite for the title screen rendering at all.
