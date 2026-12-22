# Rise of the Tomb Raider — Switch 移植研究

<p align=center>
  <a href="README.md"><img src="https://img.shields.io/badge/中文-brightgreen?style=for-the-badge" alt="中文版"></a>
  <a href="README.en.md"><img src="https://img.shields.io/badge/English-lightgrey?style=for-the-badge" alt="English version"></a>
</p>

<p align=center>
  <img src="docs/imgs/13-scene-draw12.png" width="32%" alt="3D 场景单 draw 重放">
  <img src="docs/imgs/07-cg-ok-40s.png" width="32%" alt="Bink CG 正常播放">
  <img src="docs/imgs/04-edram2d0-gbuffer.png" width="32%" alt="EDRAM 0x2D0 G-buffer">
</p>

<p align=center><sub><b>左</b>：3D 场景单 draw 重放——几何、贴图、深度都正确（亮度偏高、天空未着色）　<b>中</b>：Bink CG 正常播放　<b>右</b>：EDRAM <code>0x2D0</code> 的房间 G-buffer（墙、书桌、显示器、书架都在）<br>
整帧合成仍不正常，现状与证据见下文。</sub></p>

《古墓丽影：崛起》Xbox 360 基础版面向 Switch / Atmosphère 的静态重编译研究。采用 ReXGlue 将 PowerPC 程序转换为 C++，再交叉编译至 ARM64；当前图形路径为 SDK 的 Xenos / Vulkan FSI 后端。
游戏版本指纹与逐文件清单见 [docs/GAME-FILES-zh-en.md](docs/GAME-FILES-zh-en.md)。

## 游戏版本（本仓库唯一匹配的目标）

| 项 | 值 |
|---|---|
| 游戏 | Rise of the Tomb Raider，Xbox 360，2015 基础版 + 标题更新 |
| 发布名 | `Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC` |
| Title ID / Media ID | `53510823` / `0A657B25` |
| XEX 版本 | `0.0.0.3`（构建标识 `491.10_2015-09-22_08-45@UTR-BUILD08`） |
| 发行形态 | GOD（Games on Demand）容器，RF 全区，14 种语言含繁体 / 简体中文 |
| 标题更新 | GOD 槽位 `000B0000\tu00000003_00000000`，656,900,096 字节（发布名标注 TU4） |
| DLC | `00000002` 下 15 个包（真实资源包 2 个：`moend` 426 MB、`stbby` 930 MB） |
| `default.xex` SHA-256 | `47E6476F6D393D86612E7AF938979E9C706B54DC526D8422413711999D41E585` |
| `default.xexp` SHA-256 | `622FA9155DB4672D9D11467A1E03B1E2EA8FBF4035A1701D30229AC3DCF13A82` |

**`default.xex` 哈希不一致就是换了版本，请立刻停手**——本仓库的 `huecos.toml`、`analysis_overrides.toml` 地址表只对上面这份数据成立。GOD 容器需自行解包为两个并列目录：`rottr-ultimate-game_root`（→ `--game_data_root`）与 `rottr-ultimate-update`（→ `--update_data_root`）。

**截至 2026-10-22：已在真实生成数据上跑通全部工具链（codegen 复现、607 trap 定位、631 条空隙声明经 codegen 验证、151,061 处直接调用改写）；已构建研究版 NRO 和入口 NSP，尚未进行 Switch 实机验证。此仓库处于首次启动验证阶段，不能认定游戏已可玩。**
**截至 2026-12-22：PC 调试环已能启动重编译后的游戏——Bink CG、四段厂商 LOGO、字形 blit 与 2D 合成均正常；3D 场景渲染异常（整屏椭圆辉光 + 黑色面板，亮度随时间爬升），菜单文字尚未出现。宿主只有 `llvmpipe` 软件 Vulkan，guest 实际 1.0–1.5 fps。取证、数值与已排除实验见 `docs/RENDER-STATUS-2026-12-22-zh.md`，完整实验笔记见 `docs/rottr-lab-notes.md`。**
## 已完成的验证
| 项目 | 结果 |
|---|---|
| GOD 文件系统解析 | 主游戏 81 个文件，包含简体、繁体资源 |
| 基础程序识别 | Title ID `53510823`，Media ID `0A657B25`，版本 `0.0.0.3` |
| 静态重编译（真实数据复现） | ReXGlue v0.10.0 复现通过，生成 207 个 C++ 文件、228.2 MB，607 个 trap 标记与历史检查点一致 |
| trap 定位 | 607 个越界 switch trap 全部定位：407 个函数、183 个文件、20 种 switch 表达式（详见 `docs/REAL-DATA-ANALYSIS-zh.md`） |
| 空隙声明 | `huecos.toml` **631 条经三轮 codegen 验证**的代码空隙声明（剔除 40 数据块 + 11 跳转表），消除"未注册函数间接调用"的候选修复集 |
| 直接调用改写 | **151,061 处** `sub_X → __imp__sub_X` 改写完成（207 文件，仅保留 1 处 hook），LTO 前置条件就绪 |
| 寄存器分析 | `lee_antes.py` 真实运行：0 候选（SDK 未打 share_registers 补丁时的预期结果） |
| CPU 交叉编译 | 209 个 ARM64 ELF64 对象文件生成成功 |
| 函数别名检查 | 44,867 个游戏函数弱别名存在，地址与实现匹配 |
| 图形驱动 | Mesa 26.2.3 / NVK 静态库实际构建成功 |
| Horizon NRO | 完整链接、打包及 NRO0 / ASET / NACP 结构检查通过 |
| 入口 NSP | PFS0、3 个 NCA 的哈希及解密头检查通过 |
| 资源提取工具 | 主程序提取与 SHA-256 核对通过；完整资源提取尚未执行 |
| Switch 实机启动、画面、声音、操作、存档、性能 | **待验证** |
## 仓库内容
- `src/`、`CMakeLists.txt`、`cmake/`：应用入口与交叉编译配置。`CMakeLists.txt` 同时支持 Switch 交叉编译（默认）与 **native 宿主（PC）调试环** 两种配置。
- `tools/`、`build_guest.sh`、`build_runtime.sh`：资源准备、翻译修正、编译与验证工具。
- `tools/find_gaps.py`、`tools/analyze_traps.py`、`huecos.toml`、`tools/huecos_excluir.txt`：函数/缺口补全工具链——发现无函数归属的代码空隙、定位 607 个越界 switch trap，并把空隙声明为函数（详见 `docs/PORTING-GAP-ANALYSIS-zh.md` 第 0 步）。
- `build_pc.sh`：构建并运行 PC 调试环（见下），用 SDK 的 Xenos/Vulkan 在宿主机跑通重编译游戏，作为实机前的调试手段。
- `dependencies.lock.json`：依赖提交、工具链镜像及补丁哈希。
- `*-result.json`：各构建阶段留存的检查结果。它们记录历史检查点，未由本仓库 CI 重新执行；早期阶段中的 `switch_compiled: false` 或 `runtime_linked: false` 只描述该阶段。
- `docs/BUILD.md`：重建步骤及环境限制（含 PC 调试环对宿主工具链的要求：**Clang 18+ 或 GCC 13+**）。
- `docs/PORTING-GAP-ANALYSIS-zh.md`：与已验证可玩的参考移植（StevensND/nfsmw-nx）逐项对照的差距分析与推进路线图。
- `docs/REAL-DATA-ANALYSIS-zh.md`：拿到匹配 XEX 后在真实生成数据上跑通全部工具链的完整记录（2026-10-22）。
- `TESTING-zh.md`：首次实机验证方法。
- `docs/GAME-FILES-zh-en.md`：游戏版本指纹 + 下载形态（GOD 容器）、解包布局、`game_root` / `movies` / `update` / DLC 的**逐文件说明与字节数**。
- `docs/RENDER-STATUS-2026-12-22-zh.md`：渲染链路现状、已推翻的结论、已排除的改法、1 fps 约束、cvar 清单。
- `docs/REPO-STRUCTURE-2026-12-22-zh.md`：工作树结构与构建顺序（含 `librexgpu-xenos.so` 必须手动同步这个坑）。
- `docs/SCREENSHOTS-zh-en.md`：测试截图索引（含整图均值与色数），可直接看图对照。
- `docs/rottr-lab-notes.md`：§1–§23 完整实验笔记。
- `patches/`：渲染修复的完整 diff、需手工插入的两段带注释原文、三份改动文件的 SHA-256。
- `sdk/`：本移植改动的三份 SDK 源码**完整**副本。
- `tools/pc-harness/`：PC 调试环的构建脚本、运行脚本、截图与统计工具。

游戏资源、原始 XEX、生成的游戏代码、编译对象、NRO / NSP 和控制台密钥不放入本公开仓库。需要从自己的匹配游戏版本在本地准备。仓库当前没有可下载的公开二进制发行版。
## 当前修正
- 补充 `0x82C21240` 函数识别提示，解决首次代码生成的未识别跳转。
- 修正 GCC 对生成函数弱别名属性的处理，并检查编译后的符号表。
- 将两处 `dcbz` 翻译的清零与对齐大小从 32 修正为 128 字节。
- 固定 SDK、Mesa、参考端口及 devkitPro 版本。
- 启用 SDK 已提供的 Horizon FFmpeg 配置。
- 转发器适配当前 libnx 的 `noreturn` 声明，修改方式见构建说明。
- **2026-12-22 渲染修复**：resolve 读回写回后调用 `MarkRangeAsResolved`，让纹理缓存不再供旧副本（cvar `vulkan_rottr_resolve_marks_textures`，默认开）。改法与实测见 `patches/FIX-2026-12-22-zh.md`。此项修复 3D 画面仍不完整，但已使小缓冲内容真正参与采样。
## 下一阶段
0. **PC 调试环**：在装有 **Clang 18+ / GCC 13+** 的宿主机构建（`sh build_pc.sh`），用 SDK 的 Xenos/Vulkan 跑通重编译游戏。这是参考移植验证过的第 1 步——翻译错误（未覆盖函数、跳转表、分片）在 PC 上远比实机易定位；也会让 607 个越界 switch trap 有明确去处。
1. 实机验证完整内存启动，收集 `/switch/rottr-switch/logs/` 日志。
2. 定位首个运行期故障，验证线程、动态调用及 Xenos 渲染。
3. 验证中文界面、声音、控制与存档，再测试游戏流程和性能。
4. 基础版稳定后，再评估独立 TU 更新、DLC 及游戏专用优化。
当前没有应用独立 TU4 更新或接入 DLC。配置中的中文语言值与存在的中文资源不能证明中文画面已经正确运行。代码生成结果中的 607 个越界 switch trap 标记也仍需要运行验证。
## 许可及来源
本仓库移植配置与工具以 GPL-3.0 发布，见 [LICENSE](LICENSE)。第三方组件遵循各自许可证，来源见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。游戏名称、代码与资源的权利归其原权利人；本仓库的许可证不授予游戏内容使用权。
