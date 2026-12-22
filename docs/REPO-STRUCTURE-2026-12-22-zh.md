# 仓库与本地工作树对应关系（2026-12-22）

本文件说明一套可编译的 ROTTR 移植在本地是什么结构、哪些目录进仓库、哪些永远不进，以及本轮的修复落在哪里。

## 1. 本地工作树（`rottr-nx-port/`）

```
rottr-nx-port/
├─ app/                      移植应用层（≈ 本仓库的 src/ + cmake/ + CMakeLists.txt + tools/）
│  ├─ CMakeLists.txt         PC(WIN32/POSIX) 与 Switch 两套配置入口
│  ├─ src/                   引擎胶水：renut_engine/（gpu backend、present、video、overlay）、cpu/（hot path、hot shards）、profiler/、me/
│  ├─ cmake/                 switch-devkitA64 / banjo_renut_gpu / build_stamp 等模块
│  ├─ config/                hot_edges / hot_functions / locals_optout / renut_funcs / renut_hooks / overrides
│  ├─ thirdparty/            plume(D3D12+deko3d)、uam(mesa nv50)、reblue-XenosRecomp
│  ├─ assets/                default.xex / default.xexp（私有，不上传）
│  ├─ generated/             代码生成产物（renut_funcs.*.h、codegen.*）——由 XEX 派生，私人使用，不上传
│  └─ out/                   构建目录：pc-linux/ 与 switch-*/
├─ sdk/                      rexglue SDK（上游：rexglue/rexglue-sdk；本工程基于 renut_nx_ultimate_base）
│  ├─ include/rex/**         公共头（graphics/vulkan/*.h 等）
│  ├─ src/**                 实现（graphics/vulkan/command_processor.cpp、render_target_cache.cpp …）
│  ├─ thirdparty/**          FFmpeg / glslang / libmspack 等
│  └─ out/linux-amd64/       构建产物：librexgpu-xenos.so 等
├─ docs/                     移植笔记（本仓库的 docs/ 对应这里）
├─ tools/                    代码生成与验证脚本
├─ out/pc_runs/              实验脚本、日志、截图（本轮证据都在这里）
└─ dist/                     发布打包中间产物
```

## 2. 构建顺序（PC 调试环）

```bash
# 1) SDK（改 sdk/src 或 sdk/include 后必须重编）
cmake --build app/out/pc-linux --target renut -j"$(nproc)"

# 2) 注意：SDK 产物不会自动拷到运行目录，必须手动同步，否则改的代码不生效
cp sdk/out/linux-amd64/librexgpu-xenos.so app/out/pc-linux/

# 3) 运行（WSL，llvmpipe 软渲，实测 1.0–1.5 fps）
cd app/out/pc-linux && ./renut --game_data_root=... --update_data_root=...
```

改 `sdk/include/**` 会打穿 PCH，重编 8–10 分钟；报 `stdint.h has been modified` 就 `find app/out/pc-linux -name '*.pch' -delete`。

## 3. 入仓 / 不入仓

| 入仓 | 不入仓 |
|---|---|
| `app/src`、`app/cmake`、`app/CMakeLists.txt`、`app/config` | `app/assets/default.xex(xexp)`（版权） |
| `sdk/include`、`sdk/src`、`sdk/CMakeLists.txt`、`sdk/cmake` | `app/generated/**`（由 XEX 派生，私人使用） |
| `tools/`、`docs/`、本轮的 `patches/`、`tools/pc-harness/` | `app/out/**`、`sdk/out/**`、`pgo*/**`、`out/**` |
| 构建与验证脚本 | NRO / NSP、prod.keys、游戏数据 |

## 4. 本轮的修改只落在 SDK 的 3 个文件

```
sdk/include/rex/graphics/vulkan/render_target_cache.h   诊断 slot 上限 8→12、新增 3 个 slot 数组
sdk/src/graphics/vulkan/render_target_cache.cpp         PPM dump 命名带 f/p/ms、base 过滤、额外探针
sdk/src/graphics/vulkan/command_processor.cpp           核心修复（MarkRangeAsResolved）+ 全部诊断 cvar 与探针
```

其中**唯一改变渲染行为**的只有 `command_processor.cpp` 里 `IssueCopy_ReadbackResolvePath` 中 `std::memcpy` 后的三行守卫，完整代码见 `patches/FIX-2026-12-22-zh.md`。其余全部是默认关闭的诊断通道。

## 5. 为什么给的是片段而不是完整文件

本地这三份文件合计约 910 KB（改完后分别是 494 / 391 / 45 KB），而它们相对 SDK 上游的差异约 219 KB——差额绝大部分是多轮排障加进去的探针代码。这段体积超出一次提交能携带的上限，所以：

- 修法用 **两段带注释的原文片段** 给出（`FIX-zh.md`），可对着你自己那个版本的 SDK 手工插入，不依赖基线完全一致；
- 诊断通道的清单与开关在 `docs/RENDER-STATUS-2026-12-22-zh.md` §7，需要时按表重建即可；
- 字节级完整 diff 与完整文件保留在本地仓库（`dist/gh-20261222`，commit `0744b92`，含笔记与 8 张证据图）。

注意：不要直接拿旧快照生成的 patch 硬套，不同 fork 的同名文件行号与上下文已不一致，手工插入两段片段更可靠。
