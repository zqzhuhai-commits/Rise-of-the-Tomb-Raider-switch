# 2026-12-25 · 原生渲染器第一阶段打通 / native renderer, first stage

## 中文

按 ramonDias07 的方案继续第 5/6 步。今天的关键变化：**原生渲染器第一次真正识别出本作的着色器并提交了带管线的绘制**。

1. **着色器库的来源换掉了**。此前用 `banjo_volcar_shaders_en_sitio` 从 D3D 对象内存抓容器，得 561 个（打包 539）。但它们与游戏实际绘制用的着色器**一个都不匹配**：日志里 1,428,588 次查询、0 次识别，`unresolved draw shader pairs` 的指纹（如 `VS=EFCCB8A32A1E80AF, PS=D40DC7FFE00E211A`）用三种 XXH3 口径（整容器 / 虚拟段 / 物理段）比对 561 个容器全部 miss。
2. **改用渲染器自带的发现机制**：`MASSEFFECT_SHADER_DISCOVERY=<目录>` 会把每个未识别的着色器原始微码按 `XXH3_64(microcode)` 落盘（`vs_/ps_<hash>.ucode`）。跑 110 s 抓到 **508 个**游戏真正在用的着色器。
3. **包成容器并入库**：`tools/wrap_discovered.py`（模板取 `out/shaderlib_20261224/in` 里那批已打包过的容器）→ 254 个容器（178 PS / 76 VS）→ `xenos_hlsl` 翻译 254/254 成功 → `dxc` + `spirv-val` 出 233 个 SPIR-V → `me_pack_shaders --replace` 增量并入原包：**库从 539 涨到 772 个着色器**（5.79 MB + 0.54 MB 索引）。
4. **实测（PC，1280×720，native 模式，140 s）**：`shaders 200848 identified / 8370 not`（识别率 ~96%，此前 0），并且 10 s 汇总里第一次出现真实管线：`GPU time by pass: [cat 3 VS344 PS585: 1925 ms] [cat 2 VS608 PS413: 1924 ms] [cat 2 VS156 PS70: 1581 ms]`。
5. **仍未出画面**：抓图 5 张（40/80/120/160/200 s）全黑且字节数完全一致；`targets` 汇总仍是 `0 with draws ... NOBODY READS IT`，即绘制写进了 EDRAM 目标，但送去显示的那张前缓冲没有被谁产生/读回。这是下一步（合成/前缓冲路径），不是着色器问题。
6. 另外两件事一并否掉：`DrawVertices/DrawIndexedVertices` 的真实写包函数已按包头常量定位（`sub_829FC1B0` / `sub_829FCA60` 等 4 个，含 `0xC0012201`+`0xC0006000` 分块包裹+事件 26/25），但它们在运行期一次都没被调用——绘制来自 D3D 的 HLE 提交路径，钩这些 guest 地址没有意义。

工具（本地 `out/pc_runs/`）：`scan_draw_header.py`（按包头常量定位写包函数）、`which_func.py`（地址→函数归属）、`scan_ring.py`（环 dump 的包统计）、`match_fingerprint.py`（指纹↔容器比对）、`ringdump_20261225.sh`（带环 dump 的一次跑测）、`wrap_discovered_20261225.sh`、`add_discovered_20261225.sh`（发现→容器→SPIR-V→增量打包）。

## English

Following ramonDias07's plan (steps 5-6). The change today: **the native renderer identified this game's shaders and submitted draws with real pipelines for the first time.**

- Harvesting the containers out of Direct3D's shader objects gave 561 containers (539 packed), and **none** of them matched what the game draws with: 1,428,588 lookups, 0 identified; the logged pair fingerprints miss all 561 containers under three XXH3 conventions (whole container / virtual span / physical span).
- Switched to the renderer's own discovery: `MASSEFFECT_SHADER_DISCOVERY=<dir>` writes every unidentified shader's raw microcode as `vs_/ps_<XXH3(microcode)>.ucode`. A 110 s run produced **508** of the shaders actually in use.
- `tools/wrap_discovered.py` (templates taken from the containers the packing chain already accepted) → 254 containers (178 PS / 76 VS) → `xenos_hlsl` 254/254 translated → `dxc` + `spirv-val` 233 SPIR-V → `me_pack_shaders --replace` merged them into the existing package: **539 → 772 shaders** (5.79 MB + 0.54 MB index).
- Measured (PC, 1280x720, native, 140 s): `shaders 200848 identified / 8370 not` (~96 %, previously 0), and real pipelines appear in the pass report: `[cat 3 VS344 PS585: 1925 ms] [cat 2 VS608 PS413: 1924 ms]`.
- **Still no picture**: the five captures (40/80/120/160/200 s) are black and byte-identical; `targets ... 0 with draws ... NOBODY READS IT`. Draws land in EDRAM targets but the front buffer that is presented is never produced/read. That composition/present path is the next step, not the shaders.
- Also ruled out: the real packet writers for DrawVertices / DrawIndexedVertices were located by their packet headers (`sub_829FC1B0`, `sub_829FCA60`, plus two smaller ones) but are never called at run time — the draws come from the Direct3D HLE submission path, so hooking those guest addresses has no effect.

---

## 第二阶段（同日晚些时候）：UI 全链路出图、着色器 100% 识别；3D 世界层仍黑

### 中文

**本轮修好的**：

1. **矩形展开支持 0 属性顶点着色器**：标题 / 菜单 / 提示条用的全屏矩形 pass 不带任何顶点属性，靠 `SV_VertexID` 在着色器里自己算坐标。展开器原先要求至少一个属性，这类 pass 全部被拒。修好后标题 LOGO、繁中主菜单 8 项、存档提示条、任务目标条、自动存档角标全部正确合成（见截图）。
2. **resolved 目标按「交换基址 + 尺寸 + 基格式」分桶**：同一 EDRAM 基址一帧内被五种形状互顶（1280×720 / 3072×2048 / 640×360，guest 格式 6/7/23 跳变），原先"每址一条、最近者胜"会拿错面。分桶后按 fetch 尺寸精确取桶。
3. **非对齐 partial resolve 改真实裁剪拷贝**：`resolve to 1E1A0000 … starts inside 1D5C0000 at 2048,992` 这类矩形不再整面拷贝，按矩形裁剪，右侧黑三角消失。
4. **第二轮着色器发现**：把游戏内场景阶段未识别的微码再抓一轮，两轮合并 322 个容器入库，**库 772 → 1094 个着色器（309 VS / 785 PS），翻译 0 失败、SPIR-V 0 失败**。翻译器顺带修了 4 处：空 dstSwizzle 跳过、VS 也声明 cubeMapData、缺失 loop 计数器默认 `int4(1,0,0,0)`、重写 pixel_exports 的 48-bit CF 双指令解码。
5. **识别率 100%**：30 分钟跑测 `shaders … identified / 0 not`、`0 draws without shaders`、unidentified loads 0。着色器识别问题清零。

**各界面现状**（PC，1280×720，原生路径，软件光栅）：

| 界面 | 状态 | 截图 |
|---|---|---|
| 标题（120 s） | LOGO 与「按下」提示正确；背景灰黑、带竖向黑条纹（书房场景缺失） | `2026-12-25-native-title-120s.png` |
| 自动存档提示（180 s） | TR 标志 + 繁中提示条正确；背景纯灰 | `2026-12-25-native-autosave-180s.png` |
| 主菜单（241 s） | 8 项繁中 + 存档信息「山頂 0% 完成」+ Y/X 提示全对；**面板整体透视斜切**，背景纯灰褐 | `2026-12-25-native-menu-241s.png` |
| 游戏内（423–845 s+） | 任务条「攀升／前往山頂」+ 自动存档角标正确；**3D 世界纯黑**，统计恒定（均值 0.7/255，非零像素 1.95% = 只有 HUD） | `2026-12-25-native-gameplay-423s.png`、`-845s.png` |

**目标回读转储**（Present 提交内 `vkCmdCopyImageToBuffer` 回读 resolved 目标，30 分钟 10 组）：

| 目标 | 尺寸 | 每帧绘制 | 回读内容 |
|---|---|---|---|
| `1BF61000` / `1C301000`（前缓冲，交替） | 1280×720 | — | 只有 HUD 文字：非零像素 1.95%，均值 0.7 |
| `1E2B0000`（主场景色） | 1280×720 | ~25.4 | **10 组全部全零** |
| `1E1C0000` | 640×360 | ~161.3 | 纯红底 + 稀疏亮碎屑：均值 R128.4 G4.5 B18.7，100% 非零（异常） |
| `1D9A0000` | 1280×720 | ~14 | 法线/深度编码样彩虹图，**山体轮廓与 Lara 人形可见**：均值 127.5/127.4/106.4，100% 非零 |

即：场景几何在画、部分 G-buffer 有内容，但主场景色缓冲输出恒零，前缓冲只剩 HUD。

**剩余问题清单**（30 分钟跑测，3,581,457 次绘制）：

1. 游戏内 3D 世界纯黑（上表）——核心问题。
2. 主菜单面板透视斜切、标题/菜单背景纯色（书房场景缺失）、标题竖向黑条纹——疑似与世界层同根因，待证。
3. 绘制拒绝 code 12「顶点流超出 guest 内存」：~14 次/帧，累计 16,146（0.45%）。
4. `resolved crop contract failure 2: pitch 640 backing 1280x720 guest formats 6/26 host 37`：345 次/30 分钟，当前按未证明的左上角裁剪兜底。
5. copy/clear failures 3,646 / 82,650（4.4%）。
6. 软件光栅 ~1 fps，帧率不作实机结论；画面整体偏暗为已确认的正常表现。
7. 无本体/DLC 选择菜单（历史遗留）。

Switch 包 / 配置 / Release 本轮不动，仍停在 12-24 模拟路径第 13 版。问题与提问已贴到 [issue #1](https://github.com/zqzhuhai-commits/Rise-of-the-Tomb-Raider-switch/issues/1)。

### English (stage 2)

**Fixed this round**: rectangle expansion now accepts 0-attribute / `SV_VertexID`-driven vertex shaders (title logo, full Traditional-Chinese main menu, autosave toast, objective banner all composite correctly); resolved targets are bucketed by swap base + size + base format (one EDRAM base was being re-created with five shapes per frame); non-aligned partial resolves are real cropped copies (the black right-side triangle is gone); a second discovery pass merged 322 containers → **1094 shaders (309 VS / 785 PS), 0 translation / SPIR-V failures**, with four translator fixes (empty dstSwizzle skip, cubeMapData declared for VS too, missing loop counters default to `int4(1,0,0,0)`, rewritten 48-bit CF pair decode for pixel exports). Identification is now **100 %** (`0 not`, `0 draws without shaders`).

**Where each screen stands**: title logo + prompt correct but the study background is flat grey with vertical black streaks; autosave toast correct on flat grey; main menu fully correct in content but the panel is perspective-sheared and the background flat; in game the objective banner + autosave icon are correct over a **pure-black world** (frame stats constant: mean 0.7/255, 1.95 % non-zero pixels = HUD only).

**Target readback dumps** (10 sets over 30 min, `vkCmdCopyImageToBuffer` inside the present submit): front buffers carry only HUD glyphs (1.95 % non-zero); the main scene colour target `1E2B0000` (1280×720, ~25 draws/frame) reads back **all zero in every set**; `1E1C0000` (640×360, ~161 draws/frame) is uniform red with sparse bright debris (mean 128.4/4.5/18.7); `1D9A0000` (1280×720, ~14 draws/frame) looks like a normals/depth encode where the mountain silhouette and Lara are clearly visible (mean 127.5/127.4/106.4). Geometry is being drawn and some G-buffers have content, but the scene colour output stays zero.

**Remaining**: scene black (core); menu shear / flat backgrounds / title streaks; draw rejection code 12 "vertices outside memory" ~14/frame (16,146 / 3,581,457 = 0.45 %); `resolved crop contract failure 2` (pitch 640, backing 1280×720, guest formats 6/26, host 37) 345×/30 min, currently served as an unproven top-left crop; copy/clear failures 3,646/82,650 (4.4 %); ~1 fps under software rasterisation (not a hardware claim); no base-game/DLC selection menu (older issue). The Switch package / config / Release are untouched this round (still the 2026-12-24 emulated-path build 13). Questions posted to issue #1.
