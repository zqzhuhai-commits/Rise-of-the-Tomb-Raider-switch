# 游戏版本与文件清单 / Game Version & File Manifest

本移植只针对**这一份** Xbox 360 数据开发与验证。换成别的版本（零售 ISO、其他区域 TU、20 Year Celebration、GOD 重打包含不同 TU 等）地址、大小、哈希都会变，需要重新核对。
This port was developed against **one specific dump** only. Any other release (retail ISO, another region's TU, 20 Year Celebration, a GOD re-rip with a different TU) will have different addresses, sizes and hashes, and must be re-verified.

---

## 1. 版本指纹 / Version fingerprint

| 项 / Item | 值 / Value |
|---|---|
| 游戏 / Game | Rise of the Tomb Raider（Xbox 360，2015 基础版 + 标题更新） / Xbox 360, 2015 base game + Title Update |
| 发布名 / Release name | `Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC` |
| Title ID | `53510823`（hex） |
| Media ID | `0A657B25` |
| XEX 版本 / XEX version | `0.0.0.3` |
| 构建标识 / Build stamp | `491.10_2015-09-22_08-45@UTR-BUILD08`（从 `tr2.arg` 读出 / read from `tr2.arg`） |
| 区域 / Region | RF（region free，全区域） |
| 发行形态 / Distribution | GOD（Games on Demand）容器 / GOD container |
| 语言资源 / Languages shipped | 14 种，含繁体（`CHINESE`）与简体（`SIMPLCHINESE`） / 14, incl. Traditional and Simplified Chinese |
| 标题更新 / Title update | GOD 槽位 `000B0000\tu00000003_00000000`，1 个文件，656,900,096 B（发布名标注 TU4 / release name says TU4） |
| DLC | `00000002` 下 15 个包 / 15 packages under `00000002` |
| `default.xex` SHA-256 | `47E6476F6D393D86612E7AF938979E9C706B54DC526D8422413711999D41E585`（16,531,456 B） |
| `default.xexp` SHA-256 | `622FA9155DB4672D9D11467A1E03B1E2EA8FBF4035A1701D30229AC3DCF13A82`（2,258,944 B；基础版与 TU 内两份完全相同 / identical in both roots） |
| 解包后总量 / Unpacked size | game_root 83 个文件 6,550,450,639 B；update 41 个文件 1,125,118,563 B；DLC 15 个文件 1,358,168,064 B |

---

## 2. 原始下载形态（GOD 容器）/ As shipped (GOD container)

```
Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC\
├── 53510823\                          <- Title ID，GOD 内容目录 / Title ID content dir
│   ├── 00007000\                      <- 主游戏 / base game
│   │   ├── B042D486EF6035B2FD98       45,056 B   STFS/GOD 头（含内容清单与哈希）/ STFS header
│   │   └── B042D486EF6035B2FD98.data\            分片数据目录 / split data dir
│   │       ├── Data0000 … Data0037    各 170,459,136 B
│   │       └── Data0038               103,698,432 B
│   ├── 00000002\                      <- DLC 包 / DLC packages（15 个 GID 文件）
│   └── 000B0000\                      <- 标题更新槽 / title-update slot
│       └── tu00000003_00000000        656,900,096 B
├── extracted\                         解包中间产物（`dlc/`、`movies/`、`tu4/`、两份 manifest）
├── port-build\                        本移植实际使用的解包结果 / what the port reads
├── Switch-test-0.0.2 / 0.0.3\         早期 NRO/NSP 试验产物，与本仓库无关
└── xbox360安装说明.txt                 第三方打包者的 FSD 安装说明
```

`00007000` 共 40 个文件、6,581,190,656 B：39 个 `Data00xx` 分片（38×170,459,136 + 1×103,698,432 = 6,581,145,600 B）+ 45,056 B 头。
Built as 39 `Data00xx` slices plus a 45,056 B header.

---

## 3. 解包后布局 / Extracted layout

- `port-build\rottr-ultimate-game_root\` → 传给 `--game_data_root`
- `port-build\rottr-ultimate-update\` → 传给 `--update_data_root`

两个目录在宿主上是**并列**的，移植不会自己去 GOD 容器里找东西，必须先把它们解出来。
The two directories sit side by side on the host; the port never reads the GOD container itself.

---

## 4. `rottr-ultimate-game_root\`（83 文件 / 6,550,450,639 B）

| 文件 / File | 字节 / Bytes | 作用 / Purpose |
|---|---:|---|
| `default.xex` | 16,531,456 | 主程序（PowerPC XEX），重编译的输入 / main executable, input to the static recompiler |
| `default.xexp` | 2,258,944 | TU 附带的展开式 XEX（补丁头 + 差异体），运行时叠加在 `default.xex` 上 / expanded patch XEX applied over `default.xex` |
| `tr2.arg` | 197 | 启动参数文件，游戏自身的命令行；含构建标识 `491.10_2015-09-22_08-45@UTR-BUILD08` / the game's own command line |
| `bigfile.000.tiger` | 2,147,459,120 | 主资源包（≈2 GiB，Crystal 引擎 `.tiger` 归档）：关卡、模型、贴图、音频 / main asset archive |
| `bigfile.001.tiger` | 130,651,255 | 主资源包续片（编号连续、需与 `.000` 同时存在）/ continuation slice, must stay beside `.000` |
| `bigfile_ENGLISH.000.tiger` | 855,229,584 | 英语语音与文本包 / English voice + text |
| `bigfile_CHINESE.000.tiger` | 746,954,528 | 繁体中文语音与文本包 / Traditional Chinese voice + text |
| `bigfile_SIMPLCHINESE.000.tiger` | 738,208,592 | 简体中文语音与文本包 / Simplified Chinese voice + text |
| `BIGFILE_DEFAULT.000.tiger` | 0 | 0 字节占位，正常现象（表示"默认语言包不在此主机"）/ zero-byte placeholder, normal |
| `bigfile.000.nfo` | 191 | 资源包描述：`game bap 1563257619 package 1 chunk 2 version 1 required 1 bigfile 1 dlcindex 1 mount 0 unmount 1 …`，声明 chunk/license 归属 / archive descriptor |
| `NxeArt` | 1,843,200 | 主机界面图标与背景图（360 系统用）/ dashboard art, unused by the port |
| `movies\` | 1,911,313,572（72 文件） | Bink 过场动画，见 §5 / all Bink cinematics |

> `.tiger` 是 Crystal Dynamics 的自定义归档，不是压缩包，不要解压或改名；移植按游戏原始读取顺序直读。
> `.tiger` is a proprietary archive, not an archive you unpack; the port reads it the way the game does.

---

## 5. `movies\`（72 个 `.bik`，1,911,313,572 B）

全部是 **Bink Video 1**（RAD Game Tools），由 SDK 的原生视频扩展解码——这条路径是本移植里**最先正常起来**的部分（CG 一直正常）。
All Bink Video 1, decoded by the SDK's native video extension; this is the path that has worked from the start.

命名规律 / naming:

| 前缀 / Prefix | 含义 / Meaning |
|---|---|
| `NN_name_cine.bik`（01、03、04 … 60） | 编号主线过场，数字与关卡顺序对应 / numbered story cinematics |
| `NNx_/NNy_` | 同一关内的分支过场 / lettered branches inside one chapter |
| `igc_*.bik` | In-Game Cinematic，即时演算过场（预渲染的低码率版）/ in-game (low-bitrate) cinematics |
| `LevelLoad_*.bik` | 关卡载入过场 / level-load movies |
| `Scene_*.bik` | 场景过渡 / scene transitions |
| `avalanche_*.bik`、`GI_Demo_Avalanche_Tumbling.bik` | 雪崩演示 / avalanche bits |
| `*_ksa.bik` | 沙特/中东版独占片段，随 TU 提供（`Scene_3b_Good_Times_ksa.bik` 14,566,312 B 在 update 目录）/ KSA-region extra, ships with the TU |

清单 / list:

```
01_rockbottom_cine.bik                     23_aconnection_cine.bik
03_carcrash_cine_03_part01.bik             25_captured_cine.bik
04_thisistheplace_cine.bik                 26_ana_cine.bik
08_emptytomb_cine.bik                      27_jacob_cine.bik
10_revelations_cine.bik                    27b_trustissues_cine.bik
11_suppression_cine.bik                    27c_waithere_cine.bik
14_expedtion_a_cine.bik                    28_atlas_cine.bik
15_almostthere_cine.bik                    28b_getoutofdodge_cine.bik
20_alive_cine.bik                          29_theplunge_cine.bik
21_whispersinthedark_cine.bik              30_thedrowning_cine_a.bik
22a_TheEnemy_cine.bik                      31a_aloneagain_cine.bik
22b_sofia_cine.bik                         31b_findingjacob_cine.bik
35_inthroughtheoutdoor_cine.bik            47d_achoice_cine.bik
36_meettheremnant_cine.bik                 48_confrontations_cine.bik
39_shotgun_cine.bik                        48a_locatingthesource_cine.bik
39b_setback_cine.bik                       50_AnOldFriend_cine.bik
40_tothetower_cine.bik                     50b_JonahsDemise_cine.bik
40b_courtyardincursion_cine.bik            51_TehRace_cine.bik
40c_remnantresistance_cine.bik             56_theconstanceofkonstantin_cine.bik
40d_planofaction_cine.bik                  57_thereckoning_cine.bik
41_retreat_cine.bik                        57b_execution_cine.bik
44_cathedralambush_cine.bik                59_anewbeginning_cine.bik
45_trapped_cine.bik                        60_aftermath_cine.bik
46_thedeathlessones_cine.bik               avalanche_01.bik · avalanche_02.bik · avalanche_spire.bik
47b_reunion_cine.bik                       GI_Demo_Avalanche_Tumbling.bik
47c_revealingthepath_cine.bik              IGC_48b_Confrontations_Jonah_Torture.bik
```

（其余 `igc_*`、`LevelLoad_*`、`Scene_*` 见目录；文件名即语义，无编号冲突。/ The remaining `igc_`, `LevelLoad_`, `Scene_` files follow the same pattern.）

---

## 6. `rottr-ultimate-update\`（41 文件 / 1,125,118,563 B）

两代更新叠在一起（TU1 = `bigfile.update*`，TU2 = `bigfile.update2*`），游戏按 `.nfo` 里的包序依次挂载。
Two update generations coexist (TU1 `bigfile.update*`, TU2 `bigfile.update2*`); the game mounts them in `.nfo` order.

| 文件 / File | 字节 / Bytes | 作用 / Purpose |
|---|---:|---|
| `bigfile.update.000.tiger` | 324,319,952 | TU1 主资源包 / TU1 payload |
| `TITLEUPDATE.000.tiger` | 324,319,952 | 同上，**字节完全相同**（别名副本）/ byte-identical alias |
| `bigfile.update2.000.tiger` | 147,888,331 | TU2 主资源包 / TU2 payload |
| `TITLEUPDATE2.000.tiger` | 147,888,331 | 同上，字节完全相同 / byte-identical alias |
| `bigfile.update.000.nfo` / `bigfile.update2.000.nfo` | 216 / 217 | 包描述（chunk、license、mount 顺序）/ descriptors |
| `TITLEUPDATE_CHINESE.000.tiger` / `TITLEUPDATE_ENGLISH.000.tiger` | 0 / 0 | 0 字节占位（与 `BIGFILE_DEFAULT.000.tiger` 同理）/ zero-byte placeholders |
| `TITLEUPDATE2_CHINESE.000.tiger` / `TITLEUPDATE2_ENGLISH.000.tiger` | 0 / 0 | 同上 / same |
| `default.xexp` | 2,258,944 | 与 game_root 内同名文件**完全相同**（`622FA915…`）/ identical to the game_root copy |
| `Scene_3b_Good_Times_ksa.bik` | 14,566,312 | KSA 区域独占过场 / KSA-only cinematic |
| `bigfile.update_<LANG>.000.tiger` | 见下表 / see below | TU1 语言增量 / TU1 language deltas |
| `bigfile.update2_<LANG>.000.tiger` | 见下表 / see below | TU2 语言增量 / TU2 language deltas |

| 语言 / Language | TU1 `update_*` | TU2 `update2_*` |
|---|---:|---:|
| `CHINESE` | 1,714,096 | 1,715,168 |
| `SIMPLCHINESE` | 1,829,312 | 1,830,384 |
| `ENGLISH` | 1,407,904 | 370,418 |
| `DUTCH` | 417,255 | 418,603 |
| `FRENCH` | 1,709,968 | 1,711,360 |
| `GERMAN` | 2,117,728 | 2,119,152 |
| `IBERSPANISH` | 2,214,976 | 2,216,432 |
| `LATAMSPANISH` | 1,831,696 | 1,833,152 |
| `ITALIAN` | 1,742,256 | 1,837,168 |
| `JAPANESE` | 2,218,848 | 2,220,688 |
| `KOREAN` | 2,033,888 | 2,035,312 |
| `POLISH` | 1,771,776 | 1,773,008 |
| `PORTUGUESE` | 1,931,392 | 1,932,720 |
| `RUSSIAN` | 1,924,256 | 1,926,240 |
| `KSA_ENGLISH` | —（TU1 无）/ none | 115,071,152 |

---

## 7. DLC（`53510823\00000002\`，15 个包 / 1,358,168,064 B）

目录名是 20 字节 GID（`STFS` 内容 ID，最后两字节 `53` 是媒体类型标记）。包内 `.nfo` 给出内部代号，代号即文件名主体。
Each directory name is the package GID; the `.nfo` inside gives the internal code name used for its asset files.

| GID | 代号 / Code | 包内内容 / Contents | 字节 / Bytes |
|---|---|---|---:|
| `1E5C6D50…653C1D53` | `porre` | 仅 `bigfile.dlc.porre.000.nfo`（284 B）/ descriptor only | 57,344 |
| `1F9D179C…C65802253` | `tclsv` | 仅 nfo（298 B） | 57,344 |
| `26EBE0AF…EB76A3653` | `hobas` | 仅 nfo（284 B） | 57,344 |
| `4A16B615…0C875432753` | — | `tras_marketplacebanner.png`（82,190 B）/ 卖场横幅 | 139,264 |
| `5248C078…9C8D4290C8B53` | — | `Banner_Wild_360.png`（59,289 B） | 114,688 |
| `55E1CE3D…C66C287FBC53` | `sphk` | 仅 nfo（281 B） | 57,344 |
| `5B22CDE9…1FC1BE910FE53` | `seasp` | 仅 nfo（162 B） | 57,344 |
| `606F4D4C…C4D75FF2337B53` | — | `tras_marketplacebanner.png`（与上面同一张图，同哈希）/ same banner | 139,264 |
| `6DF37437…2E5B85FACAEFD53` | `apgsi` | 仅 nfo（340 B） | 57,344 |
| `7D08AF0D…A73A2188C9953` | `moend` | `bigfile.dlc.moend.000.tiger` 71,858,176 + 13 个语言包（各 ≈25 MB）+ `spa.bin` 1,096,447 | 426,573,824 |
| `A4D1945C…C6054C68F543F53` | `psibr` | 仅 nfo（292 B） | 139,264 |
| `B795EB6A…D0391B5A90DD5253` | `stbby` | `bigfile.dlc.stbby.000.tiger` 200,479,900 + 14 个语言包（各 ≈50 MB）+ `spa.bin` 1,284,503 | 930,545,664 |
| `D41A33B1…862450B6AD4776BD53` | `pprol` | 仅 nfo（288 B） | 57,344 |
| `E0E90F3B…CA65A84AD75E73F0F53` | `pancv` | 仅 nfo（302 B） | 57,344 |
| `FA85E6C9…162254C62E9683B4453` | — | `tras_marketplacebanner.png`（同哈希）/ same banner | 57,344 |

- 只有 `moend`、`stbby` 两个包带真实资源（合计 1.29 GiB）；其余是**解锁凭据型** DLC（`nfo` + 卖场图），资源本来就在基础 `bigfile.*.tiger` 里。
- Only `moend` and `stbby` carry real payload (1.29 GiB together); the rest are entitlement-only packages whose assets already live in the base archives.
- 代号是发行方内部名，官方中英文商品名未逐项核实，本仓库不做对应猜测。
- Code names are publisher-internal; official product names are not asserted here.
- **移植当前既不读 DLC，也不挂载 DLC**，这些目录只影响"完整性"判断。
- **The port currently reads and mounts no DLC**; these directories only matter for inventory completeness.

---

## 8. 移植实际读取哪些文件 / What the port actually reads

| 读取 / Reads | 不读 / Never reads |
|---|---|
| `game_root\default.xex`（重编译期与运行期）/ at rebuild and run time | `NxeArt` |
| `game_root\default.xexp`、`update\default.xexp`（补丁叠加）/ patch overlay | `*.nfo`（除包序判断）/ except archive order |
| `game_root\bigfile.*.tiger` 全部 / all base archives | `tras_marketplacebanner.png`、`Banner_Wild_360.png` |
| `update\bigfile.update*.tiger`、`TITLEUPDATE*.tiger` | `TITLEUPDATE*_CHINESE/ENGLISH.000.tiger`（0 字节）/ zero-byte ones |
| `movies\*.bik`（Bink 原生解码）/ native Bink decode | 重复别名（`TITLEUPDATE.000.tiger` 等，游戏只按一个路径打开）/ duplicate aliases |
| `tr2.arg`（启动参数）/ boot arguments | DLC 目录（未挂载）/ DLC dirs |

语言包的处理：只加载与当前语言设置匹配的 `bigfile_<LANG>.000.tiger` 与对应 update 语言增量；其余留在盘上不影响运行。
Only the archive matching the configured language is loaded; the rest just sit on disk.

---

## 9. 校验清单 / Verification

解包后至少核这三项，能确认拿到的是同一个版本：

```powershell
# Windows
Get-FileHash -Algorithm SHA256 `
  '...\rottr-ultimate-game_root\default.xex', `
  '...\rottr-ultimate-game_root\default.xexp', `
  '...\rottr-ultimate-update\bigfile.update.000.tiger'
```

```bash
# Linux / WSL
sha256sum default.xex default.xexp bigfile.update.000.tiger
```

期望值 / expected：

| 文件 / File | SHA-256 |
|---|---|
| `default.xex` | `47E6476F6D393D86612E7AF938979E9C706B54DC526D8422413711999D41E585` |
| `default.xexp` | `622FA9155DB4672D9D11467A1E03B1E2EA8FBF4035A1701D30229AC3DCF13A82` |
| `bigfile.update.000.tiger` | `641A67E59EDBFADBC840063B13CC4ECA238D0009401864BCE125AF7DE9CAF16E` |
| `bigfile.update2.000.tiger` | `8153CF70BD1773875F22EFDE74B79F3EA0720E41C0CFB1CE56D7DE726016E786` |

`default.xex` 哈希不一致 = 版本不对，直接停手，不要套用本仓库的任何地址表（`huecos.toml`、`analysis_overrides.toml`）。
A mismatching `default.xex` hash means a different build: stop and do not apply this repo's address tables.
