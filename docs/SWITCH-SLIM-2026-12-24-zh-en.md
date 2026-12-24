# 第 4 版 NRO：92 MB 精简构建（2026-12-24）

> 与第 3 版（`…-nvk.nro`，290,877,732 B）功能相同，只去掉本作 **不需要** 的 198 MB deko3d 着色器包。
> 目的：把“黑屏是不是内存不够”这一侧彻底排除。

## 1. 做了什么

| 项 | 第 3 版 | 第 4 版 |
|---|---|---|
| NRO 大小 | 290,877,732 B | **92,098,852 B** |
| 宙主 text + rodata | ≈ 287 MB | **88.9 MB** |
| 内嵌 `deko3d_glsl.bin` | 198 MB（`.incbin`） | 不内嵌 |
| 配置开关 | — | 删掉 `app/out/renut_switch/deko3d_glsl_switch.cpp`（改名 `.bak198`）后重新 cmake |
| SHA-256 | `21c375fc…75fcd9` | `7708523fed11a41e18d6e1ed94b4db6155220a42fffe602d9c64175bc627ca2f` |

`app/cmake/banjo_renut_gpu.cmake` 里这段是**可选**的：

```cmake
if(EXISTS "${BANJO_DEKO3D_GLSL_CPP}")
    target_sources(banjo_renut_gpu PRIVATE "${BANJO_DEKO3D_GLSL_CPP}")
    target_compile_definitions(banjo_renut_gpu PRIVATE BANJO_DEKO3D_GLSL_EMBEDDED=1)
elseif(BANJO_RENUT_RELEASE_SHADERS)
    message(STATUS "banjo: no GLSL package in the NRO (BANJO_RENUT_RELEASE_SHADERS): deko3d_glsl.bin beside it")
else()
    message(WARNING "No ${BANJO_DEKO3D_GLSL_CPP}: renut_gpu_backend = deko3d will have no game shaders")
endif()
```

那个 198 MB 的包是 **Renut deko3d 渲染器** 翻好的游戏着色器（`tools/deko3d_shader_package.py`）。本作走
`banjo_renderer = "emulated"`（SDK 的 xenos 插件 → Vulkan/NVK），这条通路一个字节都用不到，但它作为
`.incbin` 进了 `.rodata`，于是：

- NRO 多 198 MB（每次从 SD 卡读进内存都要过一遍）；
- `switch_code_blocks.cpp` 的 2 MB 对齐优化再复制一份 text + rodata（日志
  `[code blocks] text 64680 KB and read-only data 201980 KB now on a copy`），**再吃 262 MB**；
- 合计白占 **≈ 460 MB**，正好压在 Switch 3.3 GB 预算的边缘——第一版日志里
  `MmAllocatePhysicalMemoryEx` 从 `0xBFFFFFFF` 全线失败，很可能就是被这块挤出去的。

## 2. 顺带修的一个坑

`sdk/src/ui/switch_code_blocks.cpp` 的 `TurnedOffInToml()` 只认 NRO 同目录的 **`katamari.toml`**（历史遗留名），
所以本仓库的 `rottr-switch.toml` 里写 `banjo_code_blocks = false` 完全无效。已改成按顺序尝试
`rottr-switch.toml` → `katamari.toml` → `rexglue.toml`：

```diff
-  const int n = snprintf(path, sizeof(path), "%s%.*skatamari.toml", ...);
-  FILE* f = fopen(path, "r");
+  static const char* const kNames[] = {"rottr-switch.toml", "katamari.toml", "rexglue.toml"};
+  FILE* f = nullptr;
+  for (const char* name : kNames) { ... if (f) break; }
```

于是现在可以按需在 `rottr-switch.toml` 里写 `banjo_code_blocks = false` 再省 ~90 MB（默认仍开着，
它是 2 MB 块对齐的提速优化）。

## 3. 安装

```
/switch/rottr-switch/
├── renut-ROTTR-TU4-2026-12-24-slim.nro
├── rottr-switch.toml        （banjo_renderer = "emulated" / gpu_plugin = "xenos"）
├── game/  update/  dlc/
```

## 4. 这一版要验证什么

1. `renut_005.log` 里还有没有成片的 `MmAllocatePhysicalMemoryEx failed` / `PhysicalHeap::Alloc unable to alloc physical memory`；
2. `Renderer:` 那行之后有没有 `no GPU emulation loaded (gpu_plugin not set)`（应该消失）；
3. 屏幕上有没有出 LOGO。

> 说明：第 3、4 版都还没有实机日志，本文件只记录构建侧的改变与预期，不代表已经修复。

---

**EN.** Build 4 removes the 198 MB `deko3d_glsl.bin` that `app/out/renut_switch/deko3d_glsl_switch.cpp` pulls into
`.rodata` via `.incbin`. That package holds Renut's deko3d-renderer game shaders and is dead weight on this title's
path (`banjo_renderer = "emulated"` → SDK xenos plugin → Vulkan/NVK). Dropping it takes the NRO from 290,877,732 B to
92,098,852 B and host text+rodata from ≈287 MB to 88.9 MB; together with the 2 MB-block copy in
`switch_code_blocks.cpp` (which duplicates text+rodata) it frees roughly 460 MB of the console's ~3.3 GB budget, the
same budget where the first build's `MmAllocatePhysicalMemoryEx` failed for every 64 KB page from 0xBFFFFFFF down.
The build also fixes `TurnedOffInToml()`, which only looked for `katamari.toml`, so `banjo_code_blocks = false` in
this port's `rottr-switch.toml` now takes effect (order: `rottr-switch.toml`, `katamari.toml`, `rexglue.toml`).
Nothing here is hardware-verified yet: builds 3 and 4 still have no on-device log.
