# Switch 实机：第一版 NRO 黑屏的诊断与第二版构建（2026-12-24）

> 状态：**第二版（NVK/Vulkan + 模拟 GPU）实机仍是黑屏，尚无日志。** 本文记录第一版实机日志的全部证据、已排除项、
> 已改的两处根因，以及还需要原作者确认的问题。
> Status: the second build (NVK/Vulkan, emulated GPU) **is still a black screen on hardware and we have no log for it
> yet**. This document records the evidence from the first build's on-device log, what has been ruled out, the two
> root causes changed, and the questions still open for the upstream author.

## 1. 交付物 / Build artifacts

| 文件 / File | 大小 / Size | SHA-256 | 说明 / Notes |
|---|---|---|---|
| `renut-ROTTR-TU4-2026-12-24.nro` | 275,869,988 B | — | 第一版：走 Renut deko3d 渲染器，实机黑屏 |
| `renut-ROTTR-TU4-2026-12-24-b.nro` | 275,878,180 B | — | 第二版：加了 SD 布局探测（同 deko3d 路径），实机黑屏 |
| `renut-ROTTR-TU4-2026-12-24-nvk.nro` | 290,877,732 B | `21c375fc0fc43a986d607d64eb7541e632692bc4d79a088958669cc0a075fcd9` | 第三版：`REXGLUE_SWITCH_NVK=ON` + `banjo_renderer="emulated"`，实机仍黑屏 |

三个 NRO 都在 100 MB 以上，GitHub 单文件上限 100 MB，**没有进仓库**；需要成品请从本地
`out/switch-test-2026-12-24/` 取，或按 `docs/BUILD.md` 与本文件第 5 节自行重编。

## 2. 实机日志时间线（第一版，`renut_005.log`）

```
16:45:31.313  Loaded config: /switch/rottr-switch/rottr-switch.toml
16:45:35.874  WindowSwitch: handheld 1280x720
16:45:35.994  Renderer: deko3d on deko3d (Tegra X1, Maxwell GM20B)
16:45:36.116  Swapchain: 3 images
16:45:36.312  guest window at 0x9E2A00000 (2 MB boundary)
16:45:36.312  [code blocks] text 64680 KB, read-only data 201980 KB on 2 MB blocks
16:45:36.312  Guest memory arena mapped: virtual 0x09E2A00000, physical 0x0AE2A00000
16:45:36.447  mounted '/switch/rottr-switch/game'   83 entries
16:45:36.461  mounted '/switch/rottr-switch/update' 41 entries
16:45:37.340  XEX patch applied: base 0.0.0.3 -> new 0.0.4.3   (TU4)
16:45:37.375  [build] Rise of the Tomb Raider switch build no-git
16:45:37.380  DLC: 15 packages installed (Remnant Resistance … Silver Package)
16:45:39.765  [enhancements] 150 of 158 active
16:45:39.790  instruction forms self-check: 45134 of 45134 as expected
16:45:39.865  BaseHeap::Alloc invalid requested range
16:45:39.880  PhysicalHeap::Alloc unable to alloc physical memory in parent heap
16:45:39.896  MmAllocatePhysicalMemoryEx failed: size 0x10000, range 0xbfffffff-0xbfffffff, alignment 0x10000
16:45:39.904  BaseHeap::Alloc failed to find contiguous range
16:45:39.917  MmAllocatePhysicalMemoryEx failed: size 0x10000, range 0xbfff0000-0xbfffffff, alignment 0x10000
              … 同样的 64 KB 分配从 0xBFFFFFFF 一路向下失败，记录了 1000+ 条
16:45:41.3   VdSetGraphicsInterruptCallback: no GPU emulation loaded (gpu_plugin not set); call ignored
              VdInitializeRingBuffer: no GPU emulation loaded (gpu_plugin not set); call ignored
              VdEnableRingBufferRPtrWriteBack: no GPU emulation loaded (gpu_plugin not set); call ignored
随后          rex_crash.log: memory access fault, esr 0x92000004 (EC 0x24), diagAbortWithResult(0xCD59)
```

`rex_crash.log` 的关键行：

```
pc 0x…3ea1834 = image+0x3ea1834   instruction 0xf9400013 (ldr x19,[x0])
x0 0xfffffff93507c2d4   far 0xfffffff93507c2d4   esr 0x92000004 (EC 0x24, data abort)
```

即解引用了一个全 `f` 开头的无效指针，随后 `diagAbortWithResult(0xCD59 = 2345-0102)`。

`rex_crash.log` 末尾的 stderr 还带一行更早一次运行的 `[ERROR] --game_data_root was not provided.`，与本次无关：
本次 `mounted` 两行已证明数据挂载成功。

## 3. 根因一：渲染器路径被编译期锁死（已改）

链条：

1. `app/cmake/banjo_renut_gpu.cmake:148` — `if(REXGLUE_PLATFORM_SWITCH AND NOT REXGLUE_SWITCH_NVK)` 定义
   `BANJO_SWITCH_NO_VULKAN=1`。第一版构建 `REXGLUE_SWITCH_NVK:BOOL=OFF`，所以宏被定义。
2. `app/src/renut_engine/gpu/banjo_renut_select.cpp:25` — `#if BANJO_SWITCH_NO_VULKAN` 分支**无条件**
   `return true`（只打一条 warn），`banjo::renut_gpu::Active()` 恒为真。
3. `app/src/renut_app.h` `OnPreSetup` — `Active()` 为真即 `renut::gpu::ConfigureRuntime(config)`，而
   `overlay/app_integration.cpp:85` 里 `config.graphics = nullptr; config.gpu_plugin.clear();`，然后 return。
4. `sdk/src/ui/rex_app.cpp:410` — 只有 `gpu_plugin` 非空且 `config.graphics` 为空才 `LoadGpuPlugin()`；
   被清空后不会加载 xenos 插件，`sdk/src/kernel/xboxkrnl/xboxkrnl_video.cpp` 的 `WarnNoGpuEmulation()`
   于是把 `Vd*` 全部丢弃。

结果：游戏的 GPU 环形缓冲一条命令都没执行，Renut 的 deko3d 渲染器又只接管 Direct3D 层调用（本作不走那条路），
所以从第一帧起就只有黑屏，连 LOGO 都没有。

**修改**：重新 cmake `-DREXGLUE_SWITCH_NVK=ON -DPLUME_SWITCH_NVK_LINK=ON`，并在 toml 里
`banjo_renderer = "emulated"`（`Active()` 返回 false → `renut_app` 加载 SDK 自带 `xenos` 插件 →
Xenos → Vulkan/NVK 真实光栅化）。构建通过：`[51/51] Linking CXX executable renut`，`EXIT=0`，
产物 290,877,732 B。

## 4. 根因二（未验证）：物理内存耗尽是黑屏之后的第二道墙

`MmAllocatePhysicalMemoryEx` 从 `0xBFFFFFFF`（≈3 GB 物理上界）开始按 64 KB 向下逐块失败，说明**不是碎片**，
而是整块物理内存已经不能被映射。按 Switch 侧预算粗算：

| 占用 / Consumer | 大小 / Size |
|---|---|
| 代码块 / text | 64,680 KB |
| 只读数据拷贝 / rodata copy | 201,980 KB |
| guest 内存 arena | 512 MB（物理基址 0x0AE2A00000 起） |
| Renut 贴图预留 / textures reserve | 384 MB（`banjo_renut_memory_policy` 默认 true 时） |
| Renut 流缓存 / stream cache | 128 MB |

即 1 GB 以上在 Vulkan 设备创建之前就被吃掉。第三版已把 `banjo_renut_memory_policy = false` 写进 toml，
但**实机仍未出图且没有日志**，所以这条没有得到证实。

## 5. 复现构建（Windows + devkitPro MSYS2）

```bash
cmake -G Ninja -DCMAKE_TOOLCHAIN_FILE=/d/Codex/rottr-nx-port/tools/switch/cmake/switch-devkitA64.cmake \
  -DREXSDK_DIR=/d/Codex/rottr-nx-port/sdk -DPYTHON_EXECUTABLE=/c/Windows/py \
  -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON -DCMAKE_BUILD_TYPE=Release \
  -DREXGLUE_SWITCH_NVK=ON -DPLUME_SWITCH_NVK_LINK=ON \
  -DREXGLUE_SWITCH_NVK_SDK=<nvk-sdk> /d/Codex/rottr-nx-port
bash out/pc_runs/switch_shaders_fix.sh      # WSL 生成 30 个 .inc + 33 个 .deko3d.h，再把 63 个自定义命令桩掉
sed -i -e 's|-Wl,--whole-archive,/e/|-Wl,--whole-archive,E:/|g' \
       -e 's|\.a,/e/rottr-switch-build|.a,E:/rottr-switch-build|g' \
       -e 's|-Wl,-Map=/e/|-Wl,-Map=E:/|g' build.ninja
ninja -j 6 renut                            # → renut.nro（post-build 自动生成）
```

要点：`out/glslang/StandAlone/glslangValidator.exe`、`tools/deko3d_host_shader.py` 依赖的 dxc / spirv-cross / uam
在本机都是 Linux ELF，必须在 WSL 里跑；ninja 每次都会因为 `command line not found in log` 重跑这些自定义命令，
所以最后要把 63 个 `CMakeFiles/*.inc-*.sh`、`*.deko3d.h-*.sh` 改成 `exit 0`。

## 6. SD 卡布局

```
/switch/rottr-switch/
├── renut-ROTTR-TU4-2026-12-24-nvk.nro
├── rottr-switch.toml
├── game/     ← 含 default.xex（GOD 解包的 83 个文件）
├── update/   ← TU4，含 TITLEUPDATE 的 .tiger（41 个文件）
└── dlc/      ← 可选，15 个 STFS 包
```

## 7. 待确认的问题（已提给 issue #1 的作者）

1. 这条 Switch 路径是否**本来就是** `banjo_renderer="emulated"` + NVK？Renut deko3d 是否也应该能跑本作？
2. 打开 NVK 后仍然黑屏，是否还缺编译期/运行时开关（`BANJO_RENUT_RENDERER`、`REX_GPU_*`）？
3. `MmAllocatePhysicalMemoryEx` 从 3 GB 起全部失败：guest arena 512 MB + rodata 拷贝 198 MB + Renut 预留 384 MB
   在 Switch 上是否必然超额？正确的预算 cvar 是哪几个？
4. 有没有实机（非 PC）验证过的 NRO 配置可以对照？

---

**Summary (EN).** The first on-device build never loaded the Xbox 360 GPU emulation: with `REXGLUE_SWITCH_NVK=OFF`
the build defines `BANJO_SWITCH_NO_VULKAN`, which makes `banjo::renut_gpu::Active()` unconditionally true;
`OnPreSetup` then clears `config.graphics` and `config.gpu_plugin`, so `rex_app` skips `LoadGpuPlugin()` and every
`Vd*` call is dropped ("no GPU emulation loaded"). A 290 MB rebuild with `-DREXGLUE_SWITCH_NVK=ON
-DPLUME_SWITCH_NVK_LINK=ON` and `banjo_renderer="emulated"` now goes through the SDK's xenos plugin on Vulkan/NVK,
but the console still shows a black screen and we have no log from that run. A second wall is visible in the first
log: every physical 64 KB allocation from 0xBFFFFFFF downwards fails (`MmAllocatePhysicalMemoryEx failed`), which is
whole-memory exhaustion rather than fragmentation, with roughly 64 MB text + 198 MB rodata copy + 512 MB guest
arena + 384 MB Renut texture reserve + 128 MB stream cache. The third build disables `banjo_renut_memory_policy`,
untested.
