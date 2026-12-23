# Build environment report / 构建环境报告

Rise of the Tomb Raider (Xbox 360, TU4) — static recompilation port, xenia-derived Vulkan backend (`rexglue-sdk` + `renut_nx_ultimate_base`).

Issue being reported: the game boots, 3D scene renders, but **the whole 2D UI layer never appears** — publisher logo, title card, menu, start button, spinner, text. A flat black rectangle appears where the save/device prompt should be.

---

## 1. Toolchain versions / 工具链版本

| Item | Version |
|---|---|
| OS | Ubuntu 26.04 (WSL2 on Windows 11) |
| Compiler | Ubuntu clang 21.1.8 (6ubuntu1), target x86_64-pc-linux-gnu |
| CMake | 4.2.3 |
| Ninja | 1.13.2 |
| Vulkan loader | libvulkan1 1.4.341.0-1 |
| Vulkan driver | mesa-vulkan-drivers 26.2.4-1ubuntu1~26.04.1 (**llvmpipe, LLVM 22.1.2** — software rasterizer, no GPU in this VM) |
| Vulkan instance API reported by the port | 1.4.341 |

Note: the port runs on **llvmpipe** here, so bugs that depend on driver-specific behaviour (BC3 linear filtering fallback, R8 UNORM swizzle views, EDRAM resolve paths) must be considered.

## 2. Build commands / 构建命令

```bash
# 1) GPU plugin (Vulkan backend, produces sdk/out/linux-amd64/librexgpu-xenos.so)
cd sdk/out/linux-amd64        # cmake preset dir, Ninja generator
ninja -j 12

# 2) App (produces app/out/pc-linux/renut)
cd app/out/pc-linux           # actually drives both; the .so target is part of this build graph
ninja -j 12

# 3) The plugin must be copied next to the app binary after every build
cp sdk/out/linux-amd64/librexgpu-xenos.so app/out/pc-linux/librexgpu-xenos.so
```

CMake configure (preset) used: `app/CMakePresets.json` → `pc-linux`, Unix Makefiles/Ninja, `CMAKE_BUILD_TYPE=RelWithDebInfo`, `CMAKE_C_COMPILER=clang`, `CMAKE_CXX_COMPILER=clang++`.

## 3. Exact run command / 实际运行命令

```bash
cd app/out/pc-linux
export SDL_AUDIODRIVER=dummy
export LD_LIBRARY_PATH=/mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64

./renut \
  --game_data_root="/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-game_root" \
  --update_data_root="/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-update" \
  --user_data_root=/mnt/d/Codex/rottr-nx-port/out/pc_user_owner_20261219 \
  --audio_mute=true \
  --fullscreen=false \
  --gpu_plugin=xenos \
  --async_shader_compilation=false \
  --readback_resolve=full \
  --gamma_render_target_as_unorm16=false
```

Screenshot capture used during debugging:

```
--nfsmw_captura_cada_s=7 --nfsmw_captura_max=8
```

## 4. Game data / 游戏数据

| Item | Value |
|---|---|
| Title ID | `53510823` |
| Media ID | `0A657B25` |
| Version | `0.0.0.3` |
| Build | `491.10_2015-09-22_08-45@UTR-BUILD08` |
| `default.xex` SHA-256 | `47E6476F6D393D86612E7AF938979E9C706B54DC526D8422413711999D41E585` |
| `default.xexp` SHA-256 | `622FA9155DB4672D9D11467A1E03B1E2EA8FBF4035A1701D30229AC3DCF13A82` |
| TU | `000B0000\tu00000003_00000000` (656,900,096 B) |
| Release | GOD, region RF, CHT/CHS + Incl TU4 + ALL DLC |

## 5. What is in this bundle / 压缩包里有什么

| File | Contents |
|---|---|
| `app-src.tar.gz` | Complete `app/` tree **except** `out/` (7.5 GB build dir), `thirdparty/` (87 MB, upstream), `generated/` (229 MB, generated sources), `assets/` (18 MB binary assets). Includes `app/config/`, all `*.toml` (e.g. `rottr_config.toml`, `renut_config.toml`, `renut_manifest.toml`, `overrides.toml`), `CMakeLists.txt`, `CMakePresets.json`, `cmake/`, `src/`, `icon/`. |
| `app-config.tar.gz` | The complete `app/config/` folder on its own (as requested). |
| `sdk-src.tar.gz` | Complete `sdk/` tree **except** `out/` (93 MB build dir) and `thirdparty/` (381 MB upstream deps). Includes `include/`, `src/` (Vulkan backend + Xenos command processor), `cmake/`, `resources/`, `tests/`. |
| `BUILD-ENV.md` | This file. |

If you need the excluded directories (`thirdparty/`, `generated/`, `assets/`) or the built `librexgpu-xenos.so` / `renut` binaries, say so and they will be attached separately — they are excluded only because of size.

## 6. Symptom detail / 现象细节

- 3D scene (the study room behind the menu) renders normally, including depth fog, HDR composite to EDRAM base `0x388`, and the final resolve to `0x2D0`.
- Every 2D UI draw into base `0x2D0` is submitted with sane state but produces nothing visible.
- Two representative UI draws, captured from `[ROTTR draw frame]` logging:

```
# panel background (this one DOES appear as a flat black rectangle)
ps=9C1E08B0A3E866BC  idx=6  cm=000F  blend=...  tf0=17ACA000 (1x1 zero dummy)

# logo / text (never appears)
ps=85CB342FE25698B9  vs=B008EFE0988DD525  idx=6  cm=000F  psnull=0  kill=0  prim=4
blend=01060106  depth=00700270  mask=000F
tf0=17D64000  k_8 (8bpp)  256x64  tiled=1  endian=0  swz=0x16D (RGB <- A, A <- ZERO)
```

- The 8bpp page at `0x17D64000` is intact: de-tiled with the port's own `GetTiledOffset2D()` it reads **"eidos MONTREAL"** (16,384 bytes, max offset 16383). Guest data and the port's untiling are both correct.
- Raster state of that draw is normal: `vp=(0,0 1280x720)`, `sc=(0,0 1280x720)`, `ndc_scale=(1,-1,1)`, `ndc_offset≈(0,0,0)`.
- Forcing that pixel shader to opaque blending (`src=One, dst=Zero`) and depth test off (`--vulkan_rottr_force_opaque_ps=85CB342FE25698B9`) changes nothing → blending and depth are **not** the cause.
- Working hypothesis under test: the draw rasterizes correctly but writes black — either the 8bpp (`k_8`, `R8_UNORM` + `RRRR` swizzle) fetch path returns 0, or the shader's colour constant is zero.

## 7. Driver note

`llvmpipe` was chosen because this machine has no GPU passthrough. `vkGetDeviceProcAddr` layer warnings from `libVkLayer_MESA_*` appear in the log but are harmless.
