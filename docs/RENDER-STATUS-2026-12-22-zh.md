# Rise of the Tomb Raider (Xbox 360) → PC/Switch 移植 · Vulkan 渲染现状

更新日期：2026-12-22
工程：`rottr-nx-port`（`renut_nx_ultimate_base` + `rexglue-sdk` 裸拷贝调试环，PC 宿主 / Vulkan / llvmpipe）
配套：`patches/FIX-2026-12-22-zh.md`（本次唯一实质修复）

---

## 1. 一句话结论

呈现链路（resolve → 前台缓冲 → presenter → 2D 合成）**已经验证是对的**；Bink CG、Square Enix / Eidos / Crystal Dynamics / Nixxes 标志、字形 blit 都正常。
不正常的是 3D 场景：整屏呈一团横跨全屏的柔和椭圆辉光，并随时间把亮度从约 66 推到 236，最后卡死整屏平白；菜单文字始终不出现。

根因已定位到**泛光/曝光链的输入饱和**，不是钳制能解决的问题：

- 亮部提取那一级的输入 `1D6D2000` 里全是 `FFFFFFFF`，即 (1,1,1) 满值；
- 于是整条金字塔每一级都是满值，输出恒为一团满值辉光；
- 对它做钳制 / 填常数只能把辉光压平（甚至压暗整屏），恢复不出场景结构。

所以修法不在"读回那一步怎么处理"，而在"HDR 写入侧写进去的是什么"。

---

## 2. 本次落地的代码修复

### 2.1 `MarkRangeAsResolved`（默认开启，详见 patches/FIX-2026-12-22-zh.md）

`IssueCopy_ReadbackResolvePath` 把一个 EDRAM render target resolve 进客户机内存之后，**没有通知纹理缓存这段内存已经变更**。本 fork 的 Vulkan 纹理缓存完全没有 Xenia 的 `RequestCopyOfDirtyRenderTarget` / dirty render target 机制（`grep -r` 命中 0 处），因此任何后续把这块客户机内存当纹理采样的 draw，拿到的都是**旧副本**。

修复：memcpy 写回之后调用 `texture_cache_->MarkRangeAsResolved(written_address, written_length)`（`sdk/src/graphics/pipeline/texture/cache.cpp` 的 `MarkRangeAsResolved`，321 行）。

对应 cvar：`vulkan_rottr_resolve_marks_textures`（BOOL，默认 `true`）。这与参考移植针对 SSASR 的修法（port 394）是同一类问题。

### 2.2 更正：曾被写错的结论

早期实验笔记里曾写"曝光/泛光小缓冲的内容不驱动画面亮度"。**这条是错的**，那批实验（`const=0.18`、清零）跑在 `MarkRangeAsResolved` 之前。

修复默认开启后重跑同样的 cvar，对照如下（同一启动脚本、同一时间点截图，均带修复）：

| 配置 | 60 s 均值 | 120 s 均值 | 180 s 均值 | 120 s 唯一色数 |
|---|---|---|---|---|
| 基线（不干预） | 66.6 | 88.8 | 190.0 | 145 |
| `--vulkan_rottr_small_resolve_const_mode=1 --vulkan_rottr_small_resolve_const=0.18` | 60.2 | 137.6 | 192.4 | **420** |
| `--vulkan_rottr_small_resolve_override=1 --vulkan_rottr_small_resolve_limit=1.0`（钳 ±1） | 66.2 | 101.6 | 189.6 | **632** |

唯一色数从 145 涨到 420–632，120 s 帧里开始出现可辨认的块状结构（浅青矩形、斑点区、右上亮方块）。结论：小缓冲内容**确实**驱动画面亮度，之前"无效"是缓存失效问题造成的假象。

---

## 3. 画面链路结构（已实测确认）

```
guest 3D 绘制 ─┬→ EDRAM 0x2D0 (8_8_8_8_GAMMA, pitch16=1280, 另有 pitch8/msaa2 640x1024 变体)
               │      f0 = 一张完全正确的房间 G-buffer/法线图（墙、书桌、显示器、书架、台灯）
               │      f1 p16 = 全 0
               ├→ EDRAM 0x388 (合成目标，1280 与 640 双视图)
               │      f1 1280 = 屏幕上看到的内容（白辉光 + 黑面板）
               │      f2 640  = 同帧半宽重解释，反而是正常的紫蓝房间 + 右上黄光斑
               ├→ EDRAM 0x658 (曝光/泛光链，7 种格式共用，16_16_16_16 / 32_32_FLOAT)
               └→ 深度 0x000/sel4 3072x1024 与 1280x720

resolve 落点：
  0x2D0 → 1C301000 / 1BF61000（前台缓冲，交替，各 0x398000，tiled）
  0x388 → 1F6B0000（640x360 合成）+ 1D5A0000（8_8_8_8，pitch 40，1280x720，仅被深度解析写入）
  0x658 → 1D6CC000 / 1F7A0000 / 1E648000 / 1E1A0000 … 小链（32x32、32x12、32x16、160x368）
  0x688/0x689/0x68B/0x68C/0x68D → 1CBF1000/1CBF4000/1CBF7000/1CC13000/1FA48000

2D 层：
  9C1E08B0A3E866BC  菜单/HUD 合成，从 UI 图集 1B3C0000（1024x1024 线性 8bit）取样，写 0x2D0
  85CB342FE25698B9  字形 blit + 256x2 LUT
最终上屏：
  BFB0155E0F96EC1E  采样 1D5A0000（tf0，8_8_8_8 tiled），实测字节范围 ≈ 221–235 浅灰
                      → 屏幕那一笔只是把浅灰搬进 0x388，白在更上游
```

前台缓冲（presenter 真正显示的客户机内存）逐帧 R 均值为 109→125→143→160→176→191→202→210→214→217→218→218→218→189，这是**游戏自己写入的淡入/淡出曲线**，不是 resolve/copy 写歪。

一帧 resolve 全表（82 条）：

```
658/0→1CC13000 fmt32 64x1 (14)        000/4(深度)→1E1A0000 fmt23 3072x1024 (13)
658/0→1FA48000 fmt6 32x32 (14)         388/0→1F6B0000 fmt6 640x360 (13)
688/0→1D6CC000 fmt17 96x48 (13)       000/4→1D5A0000 fmt23 1280x720 (4)
2D0/0→1C301000 (4)                    2D0/0→1D938000 (4)
2D0/0→1BF61000 (3)
```

## 4. 一帧绘制清单（census）

```
0x2D0 f1/1280 = 6527       0x388 f1/1280 = 1626      0x658 f5/640 = 925
0x388 f0/1280 = 150        0x689/0x68C/0x68D f3/80 各 150（视口 8x4 / 20x12 / 320x180）
0x658 f15/7/6/14/1/0 pitch80 分别 56/150/50/50/50/6
```

## 5. 已实测排除的方向（勿重复）

- `--readback_resolve=none`：更差（90 s 前全黑，180 s 才 179 灰）；
- 跳过泛光 `140CA5D1128FE5BC`：135 s 从 101.9 降到 70.2，形态不变，白源不在泛光本身；
- `--vulkan_9c1e_c136_zero_diagnostic=true`：与基线同一状态序列，只是相位偏移；
- `--direct_host_resolve=false`、`--snorm16_render_target_full_range=false`、`--gamma_render_target_as_unorm16=false`；
- 跳过 `BFB0155E` / `A8A5B1A4` / `CF707A5B` / `C2F0EA19` 等收尾 shader；
- `--vulkan_rottr_skip_draw_base=720 --vulkan_rottr_skip_draw_after=3000`（丢掉 6527 次场景绘制）；
- `--physical_alloc_widen_fallback=true`（会冻结）；
- per-draw capture（deferred command buffer 导致所有捕获帧内容相同）；
- `0x2D0` 的 front buffer 写法、EDRAM 别名、presenter 路径：均正确，无 bug。

## 6. 性能实测（重要约束）

唯一可用 Vulkan 设备是 `llvmpipe (LLVM 22.1.2, 256 bits)`（软件光栅化），客户机实际帧率 **1.0–1.5 fps**：

| 配置 | fps |
|---|---|
| `readback_resolve=full` | 1.0 |
| `readback_resolve=none` | 1.2 |
| `--vsync=false` | 0.96 |
| `--async_shader_compilation=true` | 1.0 |
| `LP_NUM_THREADS=12` | 1.0 |
| 丢掉 `0x2D0` 的 6527 次场景绘制 | 1.5 |

进程 584% CPU / 4.3 GB RSS / 72 线程。430 s 长跑只推进约 600 个客户机帧。
注意：日志里"presenter 50 fps / 17999 of 18000"是**误判**——那是 presenter 重复呈现同一帧，不代表游戏在跑。

## 7. 新增诊断 cvar

```
vulkan_rottr_resolve_marks_textures          BOOL   true    # 本次修复开关
vulkan_rottr_small_resolve_override          INT32  0       # 0 关 1 钳制 2 清零
vulkan_rottr_small_resolve_limit             DOUBLE 1.0
vulkan_rottr_small_resolve_const_mode        INT32  0
vulkan_rottr_small_resolve_const             DOUBLE 0.18
vulkan_rottr_small_resolve_log               BOOL
vulkan_rottr_small_resolve_max_size          INT32  0x40000
vulkan_rottr_all_targets_probe               BOOL
vulkan_rottr_all_targets_base                INT32  -1
vulkan_rottr_skip_ps_hash                    STRING          # 逗号分隔的 shader hash
vulkan_rottr_skip_draw_base / _after         INT32
vulkan_rottr_alias_trace_base                INT32
vulkan_rottr_dump_guest_frames               BOOL
vulkan_rottr_guest_dump_s                    DOUBLE
vulkan_rottr_chain_probe_s                   DOUBLE
vulkan_rottr_probe_ps_hash                   STRING
vulkan_rottr_final_target_census_s           DOUBLE
vulkan_rottr_capture_draw_base/_indices/_frame/_at_s
vulkan_rottr_resolve_content_probe_s
vulkan_rottr_big_resolve_probe_s
vulkan_9c1e_c136_zero_diagnostic             BOOL
vulkan_9c1e_raster_bypass_diagnostic         BOOL
vulkan_85cb_fetch0_passthrough_diagnostic    BOOL
vulkan_85cb_bypass_mad_diagnostic            BOOL
```

## 8. 下一步（按优先级）

1. **菜单优先**：在菜单期切断泛光链（`140CA5D1…` 与 `0x658` 的 mip 金字塔），只留 `9C1E08B0…` 的 UI 合成，单独确认 UI 合成本身是对的、还是缺字/缺图集。这能把"菜单不显示"和"3D 过曝"两个问题彻底分开。
2. **回查 `1D6D2000` 的写入侧**：亮部提取输入全 `FF`，要么是 HDR 值本来就超出 [0,1] 被当 unorm 写，要么是格式/视图解释错（`0x658` 上 16_16_16_16 与 32_32_FLOAT 共用是可疑点）。需要 dump 该 base 的写入方 shader 与格式。
3. 结构性修法候选（参照 `renut_nx_ultimate_base/docs/ultimate-fixes.md`，注意那些都是 deko3d 引擎修法，Vulkan 路径需重写）：
   - port 394 `ssasr_resolve_readback_small`（≈ 本次已修好的那一类）
   - port 626/627/628 亮度金字塔 / 解析目标自带 mip
   - port 297 `asura_renut_view_sync_32bpp`（32bpp 别名视图同步）
   - port 155 `blur_renut_target_bias_rgb`、26 `halo3_renut_target_gamma_bias`、106 `dishonored_renut_clamp_7e3`
4. 环境升级：装 Mesa dzn（WSL 内 `/dev/dxg` 存在但 mesa 26.2.4 未打包 dzn），或 Windows 侧 MSVC + Vulkan SDK 走 `app/CMakeLists.txt` 的 WIN32/D3D12 分支；也可用 `app/out/renut_switch` / `app/out/switch-deko3d-rottr` 上 Switch 真机验证。llvmpipe 1 fps 使每轮实验成本极高（一轮 300–430 s 只走 600 帧）。

## 9. 未决事实（诚实记录）

- 启动期 `MmAllocatePhysicalMemoryEx failed`（16 条，size 0x10000）与 `BaseHeap::Alloc failed to find contiguous range`（54 条）集中在启动后数秒内，成因与影响未确认；
- 有一次跑出现 glibc heap 崩（`malloc(): unaligned tcache chunk detected`，退出码 134），未复现；
- 早期笔记里"front buffer comes from 0x2D0"与后续实测描述存在措辞差异，未回改。

## 10. 附件说明

本仓库本次只收文本成果（本文件 + 修复说明 + 实验脚本）。完整实验笔记（约 190 KB，含 23 轮逐次数据）、228 KB 的完整 unified diff、以及 8 张证据截图（基线辉光 / 钳制后出现结构 / 房间 G-buffer / 上屏内容 / 前台缓冲 / 卡死白屏等）体积较大，未随本次提交上传。

游戏资源、原始 XEX、生成的游戏代码、NRO/NSP 与控制台密钥不放入本仓库。
