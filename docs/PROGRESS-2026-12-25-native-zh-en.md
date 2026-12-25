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
