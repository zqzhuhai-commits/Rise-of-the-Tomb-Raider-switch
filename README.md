# Rise of the Tomb Raider — Switch 移植研究

<p align=center>
  <a href="README.md"><img src="https://img.shields.io/badge/中文-brightgreen?style=for-the-badge" alt="中文版"></a>
  <a href="README.en.md"><img src="https://img.shields.io/badge/English-lightgrey?style=for-the-badge" alt="English version"></a>
</p>

---

## 2026-12-25：原生渲染器——UI 全链路出图、着色器 100% 识别；3D 世界层仍黑

<p align=center>
  <img src="docs/screenshots/2026-12-25-native-title-120s.png" width="32%" alt="标题：LOGO 与按下提示正确，背景灰黑带竖向黑条纹">
  <img src="docs/screenshots/2026-12-25-native-menu-241s.png" width="32%" alt="繁中主菜单 8 项 + 存档信息全对，面板透视斜切、背景纯色">
  <img src="docs/screenshots/2026-12-25-native-gameplay-845s.png" width="32%" alt="游戏内：任务条正确叠加，3D 世界纯黑">
</p>

<p align=center><sub><b>左</b>：120 s 标题——LOGO 与「按下」提示正确，书房背景缺失、带竖向黑条纹　<b>中</b>：241 s 主菜单——8 项繁中 + 存档信息「山頂 0% 完成」+ Y/X 提示全对，但面板整体透视斜切、背景纯灰褐　<b>右</b>：845 s 游戏内——任务条「攀升／前往山頂」正确，3D 世界纯黑（非零像素仅 1.95% = 只有 HUD）</sub></p>

**本轮达成**（原生渲染器路径，PC 调试环）：矩形展开支持 0 属性 / `SV_VertexID` 驱动的顶点着色器后，标题、繁中主菜单、自动存档提示、任务目标条全部正确合成；resolved 目标按「交换基址 + 尺寸 + 基格式」分桶、非对齐 partial resolve 改真实裁剪拷贝；第二轮着色器发现把库补到 **1094 个（309 VS / 785 PS），翻译 0 失败**，识别率 **100%**（`0 not`、`0 draws without shaders`）。完整记录见 [docs/PROGRESS-2026-12-25-native-zh-en.md](docs/PROGRESS-2026-12-25-native-zh-en.md)。

**剩余问题（已定位到的证据）**：

1. **游戏内 3D 世界纯黑**：主场景色目标 `1E2B0000`（1280×720，每帧 ~25 次绘制）10 组回读转储**全部全零**；而 `1D9A0000`（每帧 ~14 次绘制）回读是法线/深度编码样图像，山体轮廓与 Lara 人形清晰可见——几何在画、部分 G-buffer 有内容，场景色输出恒零；
2. `1E1C0000`（640×360，每帧 ~161 次绘制）回读为纯红底 + 稀疏亮碎屑（均值 R128.4 G4.5 B18.7），内容异常；
3. 主菜单面板透视斜切、标题/菜单背景纯色、标题竖向黑条纹——疑似与世界层同根因；
4. 绘制拒绝 code 12「顶点流超出 guest 内存」~14 次/帧（16,146 / 3,581,457 = 0.45%）；`resolved crop contract failure 2`（pitch 640 / backing 1280×720 / guest 格式 6↔26）345 次/30 分钟；copy/clear failures 3,646/82,650（4.4%）；
5. 软件光栅 ~1 fps，帧率不作实机结论；整体偏暗为已确认的正常表现。

<p align=center>
  <img src="docs/screenshots/2026-12-25-native-target-normals-1D9A0000.png" width="32%" alt="1D9A0000 回读：法线/深度样彩虹图，山体与 Lara 可见">
  <img src="docs/screenshots/2026-12-25-native-target-red-1E1C0000.png" width="32%" alt="1E1C0000 回读：纯红底 + 品红碎屑">
  <img src="docs/screenshots/2026-12-25-native-front-hudonly-1BF61000.png" width="32%" alt="前缓冲回读：黑底只有 HUD 文字">
</p>

<p align=center><sub>目标回读转储（Present 提交内回读 resolved 目标）：<b>左</b> `1D9A0000`——山体 + Lara 的法线/深度样图像　<b>中</b> `1E1C0000`——纯红底 + 碎屑（异常）　<b>右</b> 前缓冲 `1BF61000`——只有 HUD。问题与提问已贴到 [issue #1](https://github.com/zqzhuhai-commits/Rise-of-the-Tomb-Raider-switch/issues/1)。</sub></p>

Switch 包 / 配置 / Release 本轮不动，仍停在 2026-12-24 模拟路径第 13 版（该版的实机记录见 [docs/PROGRESS-2026-12-24-v13-zh-en.md](docs/PROGRESS-2026-12-24-v13-zh-en.md)）。

---

《古墓丽影：崛起》Xbox 360 基础版面向 Switch / Atmosphère 的静态重编译研究。采用 ReXGlue 将 PowerPC 程序转换为 C++，再交叉编译至 ARM64；当前图形路径为 SDK 的 Xenos / Vulkan。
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
**截至 2026-12-23：PC 调试环已能正常渲染 3D 场景。** Bink CG、四段厂商 LOGO、字形 blit、2D 合成正常；3D 画面原先的"整屏灰白 + 大椭圆辉光"已定位到**一条 pass**（`ps=6552BFF0A8D3AC16`，基于深度的大气/雾叠加）并修好——当它采样的半分辨率大气遮罩 `1F6B0000`（640×360 `16_16_16_16`）为空时，着色器走常量分支输出 `rgb = 16.0`、`alpha ≈ 0.031`，混合又正好是 `src×ONE + dst×SRC_ALPHA`，于是把整面 HDR 合成乘没再叠上 16。修复为内容驱动的守卫 `vulkan_rottr_skip_empty_fog_pass`（默认开）。取证与数值见 `docs/RENDER-STATUS-2026-12-23-zh-en.md`，完整实验笔记见 `docs/rottr-lab-notes.md` §24。
**截至 2026-12-24：已上 Switch 实机跑通。** 冷启动 → 标题 → 繁中主菜单 → 载入 → 序章雪山全流程可走；帧率 2–3 fps，加载阶段数十秒到数分钟。已量化的帧率项、已排除的开关和仍未解决的画面问题汇总在 `docs/PROGRESS-2026-12-24-v13-zh-en.md`。
**截至 2026-12-25：原生渲染器路径 UI 全链路出图、着色器 100% 识别（1094 个库），3D 世界层仍黑。** 主场景色目标回读恒零而法线/深度样目标有山体与 Lara——几何在画、场景色输出为零。证据、剩余问题清单与向 issue #1 的提问见 `docs/PROGRESS-2026-12-25-native-zh-en.md`。Switch 包仍停在 12-24 模拟路径第 13 版。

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
| Switch 实机启动 / 画面 / 报文 / 存档 | **已启动，画面与菜单正常（繁中），帧率 2–3 fps** |
| Switch 实机声音 / 操作 / 性能达标 | 操作正常；声音与帧率尚未达标 |

## 仓库内容
- `src/`、`CMakeLists.txt`、`cmake/`：应用入口与交叉编译配置。`CMakeLists.txt` 同时支持 Switch 交叉编译（默认）与 **native 宿主（PC）调试环** 两种配置。
- `tools/`、`build_guest.sh`、`build_runtime.sh`：资源准备、翻译修正、编译与验证工具。
- `tools/find_gaps.py`、`tools/analyze_traps.py`、`huecos.toml`、`tools/huecos_excluir.toml`：函数/缺口补全工具链——发现无函数归属的代码空隙、定位 607 个越界 switch trap，并把空隙声明为函数（详见 `docs/PORTING-GAP-ANALYSIS-zh.md` 第 0 步）。
- `build_pc.sh`：构建并运行 PC 调试环（见下），用 SDK 的 Xenos/Vulkan 在宿主机跑通重编译游戏，作为实机前的调试手段。
- `dependencies.lock.json`：依赖提交、工具链镜像及补丁哈希。
- `*-result.json`：各构建阶段留存的检查结果。它们记录历史检查点，未由本仓库 CI 重新执行；早期阶段中的 `switch_compiled: false` 或 `runtime_linked: false` 只描述该阶段。
- `docs/BUILD.md`：重建步骤及环境限制（含 PC 调试环对宿主工具链的要求：**Clang 18+ 或 GCC 13+**）。
- `docs/PORTING-GAP-ANALYSIS-zh.md`：与已验证可玩的参考移植（StevensND/nfsmw-nx）逐项对照的差距分析与推进路线图。
- `docs/REAL-DATA-ANALYSIS-zh.md`：拿到匹配 XEX 后在真实生成数据上跑通全部工具链的完整记录（2026-10-22）。
- `TESTING-zh.md`：首次实机验证方法。
- `docs/GAME-FILES-zh-en.md`：游戏版本指纹 + 下载形态（GOD 容器）、解包布局、`game_root` / `movies` / `update` / DLC 的**逐文件说明与字节数**。
- `docs/PROGRESS-2026-12-24-v13-zh-en.md`：**帧率与画面问题的量化总账**（PC 侧逐项 A/B 数据、已排除的开关、斜纹问题的取证进度、内存分配失败次数）。
- `docs/PROGRESS-2026-12-25-native-zh-en.md`：**原生渲染器两阶段进展**（发现机制建库 539→772→1094、识别率 0→96%→100%、UI 全链路修复、目标回读转储证据、剩余问题清单）。
- `docs/RENDER-STATUS-2026-12-22-zh.md`：渲染链路现状、已推翻的结论、已排除的改法、1 fps 约束、cvar 清单。
- `docs/RENDER-STATUS-2026-12-23-zh-en.md`：**3D 画面修复的中英双语记录**（罪魁 pass、常量实测、遮罩实测、守卫实现、修复前后对照）。
- `docs/REPO-STRUCTURE-2026-12-22-zh.md`：工作树结构与构建顺序（含 `librexgpu-xenos.so` 必须手动同步这个坑）。
- `docs/SCREENSHOTS-zh-en.md`：测试截图索引（含整图均值与色数），可直接看图对照。
- `docs/SCENE-PATTERN-2026-12-24-zh-en.md`：雪山场景取证——gamma 参数 A/B 对照（含实测均值表）、斜纹噪点归属判定、纹理普查清单与复现命令。
- `docs/rottr-lab-notes.md`：§1–§24 完整实验笔记（§24 = 2026-12-23 的 3D 修复）。
- `patches/`：`2026-12-22-vulkan-rottr.patch`（渲染修复完整 diff）、`2026-12-23-fog-guard.diff`（雾 pass 守卫）、需手工插入的两段带注释原文、改动文件的 SHA-256。
- `sdk/`：本移植改动过的**全部 16 份 SDK 源码完整副本**，逐文件说明见下表。
- `tools/pc-harness/`：PC 调试环的构建脚本、运行脚本、截图与统计工具。

### `sdk/` 逐文件说明

| 文件 | 作用 |
|---|---|
| `sdk/src/graphics/vulkan/command_processor.cpp` | 绘制/拷贝命令处理器：resolve 写回标记（`resolve_marks_textures`）、雾 pass 空遮罩守卫（`skip_empty_fog_pass`），以及本轮全部 `[ROTTR …]` 诊断 cvar。**改动最大的一份。** |
| `sdk/src/graphics/vulkan/render_target_cache.cpp` | EDRAM 渲染目标缓存：`[ROTTR rt created]` / `[ROTTR hdr stats]` 探针，按槽位读回 HDR 面原始浮点，用于定位"第 27 条把整面压成 16"的元凶。 |
| `sdk/src/graphics/vulkan/texture_cache.cpp` | 纹理加载：`[ROTTR fog mask]`（untile 后统计 640×360 `16_16_16_16` 遮罩）与 `[ROTTR fog depth]`（深度缓冲健康度）探针。 |
| `sdk/src/graphics/vulkan/pipeline_cache.cpp` | Vulkan 管线缓存与诊断开关（着色器哈希、管线复用）。 |
| `sdk/src/graphics/command_processor.cpp` | 通用绘制命令处理器（非 Vulkan 路径）的 ROTTR 修正。 |
| `sdk/src/graphics/util/draw.cpp` | 绘制辅助函数，ROTTR 顶点/索引步进修正。 |
| `sdk/src/graphics/pipeline/texture/cache.cpp` | `MarkRangeAsResolved` 的实现：让"被 resolve 写过"的地址段作废缓存副本。 |
| `sdk/src/graphics/pipeline/render_target/cache.cpp` | 渲染目标抽象层（EDRAM 槽位、格式、pitch）的 ROTTR 修正。 |
| `sdk/src/graphics/pipeline/shader/spirv_translator.cpp` | Xenos 微码 → SPIR-V 翻译器主体（顶点/像素 fetch、常量、输出打包）。 |
| `sdk/src/graphics/pipeline/shader/spirv_translator_alu.cpp` | ALU 指令翻译（`mad` / `max` / `cndgt` / `rcp` 等），雾 pass 的 `oC0 = mask*0.5+16` 就是这里生成的。 |
| `sdk/src/graphics/pipeline/shader/spirv_translator_fetch.cpp` | 纹理 fetch（`tfetch2D` / `tf1`）与格式映射，含 `k_24_8_FLOAT` 深度采样路径。 |
| `sdk/src/graphics/pipeline/shader/spirv_translator_rb.cpp` | 寄存器/分支/导出（`exece`、`oC0` 写回）翻译。 |
| `sdk/src/ui/rex_app.cpp` | 应用入口与 cvar 配置加载路径（ROTTR 的 cvar 文件在此接入）。 |
| `sdk/src/kernel/xboxkrnl/xboxkrnl_memory.cpp` | 客户机物理内存分配（`MmAllocatePhysicalMemoryEx` 等）的 ROTTR 修正。 |
| `sdk/include/rex/graphics/vulkan/render_target_cache.h` | Vulkan 渲染目标缓存接口（诊断槽位数组 8→12）。 |
| `sdk/include/rex/graphics/pipeline/render_target/cache.h` | 渲染目标抽象层接口（ROTTR 扩展字段）。 |

这 16 份是**整份文件**，直接覆盖到同版本的 rexglue-sdk 检出即可编译；若要对比差异，用 `patches/` 下的两个 diff。

游戏资源、原始 XEX、生成的游戏代码、编译对象、NRO / NSP 和控制台密钥不放入本公开仓库。需要从自己的匹配游戏版本在本地准备。可运行的 Switch 包在 [Releases](https://github.com/zqzhuhai-commits/Rise-of-the-Tomb-Raider-switch/releases) 里。
## 当前修正
- 补充 `0x82C21240` 函数识别提示，解决首次代码生成的未识别跳转。
- 修正 GCC 对生成函数弱别名属性的处理，并检查编译后的符号表。
- 将两处 `dcbz` 翻译的清零与对齐大小从 32 修正为 128 字节。
- 固定 SDK、Mesa、参考端口及 devkitPro 版本。
- 启用 SDK 已提供的 Horizon FFmpeg 配置。
- 转发器适配当前 libnx 的 `noreturn` 声明，修改方式见构建说明。
- **2026-12-22 渲染修复**：resolve 读回写回后调用 `MarkRangeAsResolved`，让纹理缓存不再供旧副本（cvar `vulkan_rottr_resolve_marks_textures`，默认开）。改法与实测见 `patches/FIX-2026-12-22-zh.md`。
- **2026-12-23 3D 修复**：深度雾 pass `6552BFF0A8D3AC16` 在其 640×360 大气遮罩为空时会用 `rgb=16.0 / alpha≈0.031` 抹平整面 HDR 合成；新增内容驱动的守卫 `vulkan_rottr_skip_empty_fog_pass`（默认开，`[ROTTR fog guard]` 日志）。修复后游戏内 3D 场景正常，详见 `docs/RENDER-STATUS-2026-12-23-zh-en.md`。
- **2026-12-24 实机修复链**：`banjo_renderer="emulated"` + `gpu_plugin="xenos"` 走 NVK（原先被 deko3d 抢走渲染器导致黑屏）；`user_language=17` 得到繁体中文；`render_target_path_vulkan="fbo"` 把逐像素 interlock 的软混合换成固定管线；管线创建真正异步化（`vulkan_pipeline_creation_threads=3`）。
## 下一阶段
1. **帧率**：已量化的项见 `docs/PROGRESS-2026-12-24-v13-zh-en.md`。当前唯一有效的是整体降输出（`video_mode 640×480`，+36%）与关各向异性（+6%）；要实现"3D 低分辨率 + HUD 清晰"必须在 Vulkan 渲染目标层自己做缩放，配置层面没有这个开关。
2. **画面**：斜纹已锁定到纹理空间（粗糙表面材质的采样）；下一步按格式正确解码 tf0/tf1 贴图、dump 阴影视图 `1E1A0000`，见 `docs/SCENE-PATTERN-2026-12-24-zh-en.md`。
3. **加载**：`MmAllocatePhysicalMemoryEx` / `BaseHeap::Alloc` 每轮固定 55/54 次连续分配失败，512 MB guest 堆吃满，对应长加载，尚未处理。
4. 内存稳定后再评估独立 TU 与 DLC 接入。
## 许可及来源
本仓库移植配置与工具以 GPL-3.0 发布，见 [LICENSE](LICENSE)。第三方组件遵循各自许可证，来源见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。游戏名称、代码与资源的权利归其原权利人；本仓库的许可证不授予游戏内容使用权。
