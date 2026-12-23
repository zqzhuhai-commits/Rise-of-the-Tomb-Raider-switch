# Rise of the Tomb Raider port notes

## Input image

- Title ID: `53510823`.
- Main executable: `default.xex`, original PE name `IntermediateTR2.exe`.
- Main executable SHA-256: `47e6476f6d393d86612e7af938979e9c706b54dc526d8422413711999d41e585`.
- XDK libraries: `2.0.21256.0` (`D3D9LTCG`); this is not the base's Katamari XDK `2.0.5632`.
- TU4 supplies `default.xexp`, a delta patch targeting title version `0.0.0.3`; the runtime must see it beside `default.xex`.
- Do not commit or distribute game files, generated game code, shaders, or build outputs.

## First validation target

Use the ultimate base's ReXGlue and Renut stack. Establish code generation with the local XEX and TU4 patch first; then inspect the generated call graph, traps, imports, and D3D9LTCG hook signatures before enabling the renderer. No Switch build or real-device behavior has been verified yet.

## Code generation findings

- ReXGlue applied `default.xexp` successfully: base XEX version `0.0.3` -> TU4 version `0.0.4.3`.
- First validation stopped on `UnresolvedCall` at `0x82C39B14`, a tail branch to `0x82C382A0`. The latter is a separate leaf function after a backward-branching function ending at `0x82C3829C`; it is registered in `app/rottr_config.toml` based on the disassembly.
- The next generation pass emitted `sub_82175690` with a conditional branch to unregistered `0x82175688`; disassembly shows that target is a two-instruction return-zero block (`li r3,0; blr`) reached by the loop at `0x821756A0`. It is registered as a separate block for the next generation pass.
- The PC app's first Linux compile exposed two Windows-only path-wizard headers. Path config now uses ReXGlue's portable executable-folder helper; the folder picker remains Windows-only while the path fields stay editable on other hosts.
- The PC runtime reached an unregistered indirect-call target at `0x823E5CF0`, in a group of three adjacent vtable methods (`0x823E5CC8`, `0x823E5CF0`, `0x823E5D18`). Those entries and the 12 candidates from `tools/built_ptr_scan.py` are registered in `app/rottr_config.toml` for the next code generation.
- The first TU4 runtime pass requested `UPDATE:\TITLEUPDATE.000.tiger`, while the extracted update names its primary bundle `bigfile.update.000.tiger`; a hard-link alias is staged in the separate update root for the next run.
- With that update bundle mounted, the second PC run read TU4 data and stopped at unregistered vtable target `0x822838C0`. The disassembly is a one-instruction indirect tail-call thunk; it is registered for the next codegen.
- The third PC run advanced to the next title-update startup callback, an indirect vtable thunk at `0x82171828`; registered for the next codegen.
- The fourth PC run reached Xenos pipeline creation (graphics pipelines were being created) before stopping at helper entry `0x82B2AF18`; registered for the next codegen.
- The fifth PC run, after adding the TU4 English bundle aliases, passed the missing-update lookup and the previous helper, then stopped at `0x82B40B28`. Disassembly confirms it is a two-instruction vtable thunk immediately before a separate constructor at `0x82B40B40`; registered for the next codegen.
- The sixth run passed `0x82B40B28`, created Xenos pipelines, initialized the audio callback, and stopped at indirect target `0x82B25D78`. The target is a separate leaf callback/helper body that ends in `bctr`; registered for the next codegen.
- The seventh run passed `0x82B25D78`, read `bigfile.update2.000.tiger`, and stopped at `0x824D0808`. This is a separate short leaf callback with return paths; the generated map already has nearby starts at `0x824D0838` and `0x824D08E0`. Registered for the next codegen.
- The eighth run passed `0x824D0808`, continued reading base, TU4, and update2 bundles, then stopped at `0x823E4598`. The address follows an indirect tail-call thunk at `0x823E4594` and starts a separate table lookup helper; the generated map had only `0x823E4570` for that region. Registered for the next codegen.
- The ninth run passed `0x823E4598`, initialized the Xenos graphics path again, and stopped at `0x82B2AEF8`, an adjacent two-instruction thunk (`addi r3,r3,-4; b 0x82B2B068`). Registered for the next codegen.
- With the PC-only `r1` mirror optimization disabled, the next run passed `0x82B2AEF8`, read deeper base/TU4/update2 data and presented about 600 frames before stopping at `0x829EAA30`. It is a separate callback body after an indirect tail-call at `0x829EAA2C`; registered for the next codegen. The Switch configuration is unchanged by this PC diagnostic.
- The following run passed `0x829EAA30`, entered service polling (`NetDll_XHttpDoWork` stubs), and stopped at `0x82BFCF48`, a leaf getter after a vtable thunk at `0x82BFCF44`. Registered for the next codegen.
- After enabling the PC build's dummy SDL audio backend, the next run passed `0x82BFCF48`, continued the service polling and stopped at `0x82BFCE70`, a separate float getter after an indirect thunk at `0x82BFCE6C`. Registered for the next codegen.
- The following run passed `0x82BFCE70` and stopped at `0x82C8E8A8`, a short service callback/flag helper after the indirect thunk at `0x82C8E8A4`; the generated map starts the neighboring group at `0x82C8E8C8`. Registered for the next codegen.
- The next run passed `0x82C8E8A8`, continued service polling, and stopped at `0x82BBCBB8`, a separate network/service vtable thunk among the nearby slots beginning at `0x82BBCB88`. Registered for the next codegen.
- With `SDL_AUDIODRIVER=dummy`, the seventeenth run passed `0x82BBCBB8`, continued service polling, and stopped at another adjacent callback thunk, `0x82BE01A8`; the generated map already had neighboring starts at `0x82BE0190` and `0x82BE01C0`. Registered for the next codegen.
- The eighteenth run passed `0x82BE01A8`, continued reading update and update2 bundles while service polling, and stopped at `0x824EC320`, a one-instruction flag setter after the thunk at `0x824EC31C`; generated neighbors are `0x824EC308` and `0x824EC328`. Registered for the next codegen.
- The nineteenth run passed `0x824EC320`, continued online-service polling, and stopped at `0x82501428`, a two-instruction thunk (`addi r3,r3,-528; b 0x824EC328`) in a group whose generated neighbors include `0x82501420` and `0x82501430`. Registered for the next codegen.
- The twenty-first host-only run lasted 180 s: no fatal error, access violation, or new unregistered entry; `NetDll_XHttpDoWork` remained an XAM stub loop (10,241 calls). The SDK presenter reported 1,199/1,200 early acquisitions, graphics pipelines continued to be created, and SDL consumed audio frames. These are liveness observations only, not successful game presentation.
- The twenty-second diagnostic enabled the repository's presenter capture and wrote 14 x 1280x720 captures. Every sampled image was solid black while the pipeline/audio activity continued; the Xenos swap chain was therefore not evidence of correct guest draw submission.
- Offline structural scan of the local base archive `bigfile.000.tiger` found 22,937 candidate occurrences and 8,295 unique XDK `0x102A11xx` containers accepted by the full XenosRecomp header/size rules after deduplication: 8,045 pixel shaders and 250 vertex shaders (6,458,488 bytes). The other scanned Tiger files had no additional candidates. The private local manifest and containers are in ignored `out/rottr_shader_test/`; none are staged for version control.
- The offline Deko3D shader path has a host proof of concept. DXC 1.9.2609, Clang XenosRecomp, SPIRV-Cross and uam ran on D:. Two translator defects uncovered in 24 failures were fixed in `XenosRecomp/shader_recompiler.cpp`: texture fetches with no writable register lanes no longer emit invalid empty swizzles, and every shader gets the local cube-map state required by vertex shaders that use cube operations. All 9,521 base/TU4/update2 containers now emit SPIR-V; SPIRV-Cross converted all 9,521 and uam compiled all 9,521 to DKSH with no failures.
- The 20 batch cache tables were rebuilt where affected and merged into a full 9,521-entry layout-7 table (935 vertex inputs, 9,360 literals). `tools/renut_switch_shader_cache.py` validated and emitted the Switch table with no embedded SPIR-V; Clang syntax checking passed. A raw GLSL package for local testing was generated under ignored `out/rottr_deko3d/package/` (198,778,856 bytes). These files are game-derived and remain ignored.
- This is still offline shader evidence only. No ROTTR D3D9LTCG hooks or renderer mapping has been implemented; no Switch NRO or device test exists. Earlier PC captures remain solid black and do not demonstrate playability.
- ReXGlue exports XAM `D3DDevice_CreateVertexShader` / `D3DDevice_CreatePixelShader`, but these ROTTR hooks are statically linked XEX code (`sub_...` entries), not those imports. Renut's current shader/D3D wrappers use Katamari-specific addresses and must not be activated as ROTTR hooks. Existing PC and Switch renderer hook defaults were not changed.


## Deko3D offline shader progress (2026-11-26)

- Built SPIRV-Cross and uam for Linux on D:, and corrected `tools/deko3d_shaders.py` to use the actual `out/deko3d-tools` directory.
- Fixed two generic XenosRecomp shader-emission defects found in ROTTR data: texture fetches whose destination has no writable register lane now emit only any required constant lanes, and cube-map state is declared for vertex shaders as well as pixel shaders. The 24 previously failing shaders then compiled successfully.
- Confirmed all 9,521 containers produce SPIR-V, convert to deko3d GLSL, and compile to DKSH with 0 failures. Rebuilt and merged the batch metadata into a complete layout-7 table with 9,521 hashes, 935 vertex inputs and 9,360 literals.
- Generated a raw `deko3d_glsl.bin` package for local testing (9,521 entries, 198,778,856 bytes) and syntax-checked the generated Switch table with Clang. All generated/game-derived files are under ignored `out/`.
- D3D9LTCG hook mapping, renderer integration, Switch NRO build and device validation remain outstanding. The prior PC render captures are still black; no playable result is verified.
- Hook-mapping audit (2026-11-26): the included `BANJO_RENUT_HOOK` tables are Katamari/XDK 2.0.5632 mappings and remain disabled by `KATAMARI_RENUT_HOOKS=0`. ROTTR uses statically linked D3D9LTCG 2.0.21256; generated ROTTR code has no calls to the matching XAM D3D export stubs. This checkout contains no `renut_gpu_funcs.toml` or named reference image/generated tree for `tools/d3d_match.py`, so those signatures cannot be mapped automatically from the current files. Do not enable the existing addresses for ROTTR.


## ROTTR D3D entrypoint audit (2026-11-26)

- Static caller scan of the TU4 PPC image finds one guest caller of imported `VdSwap`: `sub_829FFE10`. Its two callers are `sub_824979B0` and `sub_82A05ED8` (the latter also calls `sub_829FF0D8` before it). The address range listing is kept in ignored `out/rottr_deko3d/present_candidate_disasm.txt`.
- `sub_829FFE10` is not a thin Present wrapper: it has a 480-byte frame, reads/writes the guest device at offsets including 11,024, 11,069-11,072, 13,992, 14,012, 16,968, 22,032-22,040, 23,760, and 24,388, emits GPU command-buffer words through `sub_829FF460` / `sub_829FF518`, then calls XAM `VdSwap` at `0x82A00190`. It continues fence/ring bookkeeping after the import. This is evidence for the swap/submit entry, not evidence its layout matches Renut's N&B device.
- The current Renut `D3DDevice_Swap_hook` is a three-argument wrapper which presents a front-buffer texture through a known D3D device layout. ROTTR reaches `VdSwap` with the XAM ten-argument ABI. Mapping `sub_829FFE10` directly to that three-argument handler would be ABI- and layout-incorrect. No ROTTR hook was enabled.
- Device-creation evidence: `sub_829FE610` is called by `sub_824AC0C8`, allocates `0x6100` bytes aligned to 128 bytes, writes device defaults, then calls `sub_82A0A5D0` with the new object and caller parameters. On success it stores the guest device pointer through the output argument. `sub_82A0A5D0` initializes synchronization, sets the Vd system graphics ring, calls `VdInitializeRingBuffer`, and reaches Vd engine initialization. This is a strong ROTTR device-construction/init chain and likely the internal counterpart of `Direct3D_CreateDevice`; `0x824AC0C8` is the caller-facing wrapper candidate. It does not supply compatible Renut offsets: ROTTR's device size is `0x6100`, while the existing renderer's layout was derived from another XDK.
- The wrapper chain is now traced one level higher: `sub_824ABFB0` calls `sub_824AC0C8`, which reads the video mode and calls `sub_829FE610`; the latter allocates `24832` bytes (`0x6100`) aligned to `128`, calls `sub_82A0A5D0`, and writes the created object through its output pointer. This is a strong `Direct3D_CreateDevice` path identification. Focused listings are in ignored `out/rottr_deko3d/device_create_outer.txt`, `device_create_wrapper.txt`, `device_create_internal.txt`, and `device_initialize.txt`.
- `sub_829F88D8` and `sub_82A0A5D0` show `VdInitializeRingBuffer` runs during that constructor and system GPU engine initialization is adjacent. These are kernel video bring-up steps, not standalone app D3D hooks.
- The public device prefix is cross-validated: `sub_829FE610` sets `+0x3C` to 1 as the reference count; `sub_829F88D8` allocates and initializes a ring object at device `+0x2B10`, then writes the ring cursor/base to `+0x30`, ring end to `+0x34`, and the reservation/guarantee boundary to `+0x38`. `sub_829FFE10` subsequently compares and advances these same ring fields. This matches the common D3D device prefix (`m_pRing`, `m_pRingLimit`, `m_pRingGuarantee`) in `d3d.h`. It confirms only the first 0x40 bytes; the ROTTR private tail is much larger and still title-specific. The helper listing is `out/rottr_deko3d/device_ring_init.txt`.
- The input contains no D3D 2.0.21256 reference symbol map or typed XDK layout. Shader creation, Set*Shader, resource creation, draw, resolve and command-buffer hook addresses still need disassembly plus runtime argument/layout validation before a renderer can use them.


## PC D3D probe run (2026-11-26)

- Added a PC-only passive probe at `sub_829FE610` and `sub_829FFE10` (`app/src/renut_engine/rottr_d3d_probe.cpp`). It logs a few device creations and the first three / every 600th submit, then calls each original unchanged.
- A 30-second local run succeeded without crash/fatal error. The device-create hook observed status 0, device `0xCD0C3C80`, reference count 1, ring object `0xD5000060`, ring `0xBC7001DC`, limit `0xBC714080`, guarantee `0xBC713FE0`. The submit hook was hit repeatedly with the same device; the first submits advanced the ring cursor from `0xBC701B4C` to `0xBC729DE8`. Logs: ignored `out/pc_runs/rottr_d3d_probe_final.log` and `.json`. The capture from this run is extremely dark and has no recognizable game scene/HUD. `tools/run_rottr_linux.py` now adds `sdk/out/linux-amd64` to `LD_LIBRARY_PATH` so the moved D: build runs without the old C: SDK path.
- The PC backend's `dump_shaders` cvar exported 208 runtime shader ucodes in a 30-second run: 67 VS and 141 PS. `tools/map_rottr_runtime_shaders.py` correlates them with the 9,521 base/TU4/update2 containers: 115/141 PS match exactly (111 have one candidate container; four share duplicate containers), and 19/67 VS match exactly outside the declared three-dword vertex-fetch instructions, which D3D rewrites from each active vertex declaration. Those shader hashes occur in 64 of the 188 distinct pipeline pairs logged in the run. The other 48 VS and 26 PS remain unmatched. The report and source containers stay in ignored `out/rottr_deko3d/`. The runtime dump stores host-order words while its filename hash reflects guest-order shader input; the mapper accounts for that endian conversion. These are shader identity results, not a rendering validation.
- Passing `--dump_guest_shaders=true` produced no guest container captures because the existing shader-creation dump hooks are not registered for ROTTR. I left those addresses untouched until the D3D 2.0.21256 entry points are verified.
- Replayed the old resolve suspicion on the PC Vulkan/Xenos path with `readback_resolve=full` versus `none`. The `full` run had no fatal error, but both 12 s and 24 s captures were entirely black (RGB mean 0, 100% of pixels at or below 8); the `none` run captured RGB means of 128.6/129.0/129.7 at 12 s and 61.4/62.2/63.2 at 24 s. The scenes/timing are not identical and this Vulkan CPU-readback switch is not the old custom Deko3D resolve implementation, so this is diagnostic evidence only; keep the default readback mode. Captures are preserved in ignored `out/rottr_deko3d/readback_{full,none}_{12s,24s}.png`.
- A second host comparison forced `direct_host_resolve=false` while keeping CPU readback off. Its ~25 s capture mean (61.3/62.2/63.2) and 95th percentiles (161/165/168) closely match the default-path ~24 s image (61.4/62.2/63.2; 161/165/168). This does not reproduce the older Switch renderer, but the SDK Vulkan host-copy branch alone does not materially change that dark frame. Images: ignored `out/rottr_deko3d/direct_host_resolve_off_{12s,25s}.png`.
- `tools/run_rottr_linux.py` now reports RGB mean/min/max/95th percentile, near-black fraction, and red-blue mean difference for captures created by each run. The helper passed `py_compile` and was checked against the black and dark captures above; it adds no render-thread readback.
- Captures still have no recognizable game scene or HUD (`app/out/pc-linux/capturas/captura_002_0024s.png`); pipeline creation and presenter liveness are not a rendered game. The PC diagnostic/smoke test is therefore available now, but visual/gameplay testing has no defensible date until ROTTR resource, shader-bind, draw/resolve and presentation handlers are mapped and implemented. The probe alone does not shorten those renderer tasks to a few days.

## Prior Deko3D hardware prototype review (2026-11-13)

- The user reports that the earlier custom Deko3D prototype reached the main menu on Switch, but colors were wrong and menu content was not visible. This is useful hardware evidence that game logic and sustained GPU work can run; it is not a successful visual test.
- In `work/device-logs-140/rottr-switch_001 (2).log`, the custom ring renderer reports about 20.3 FPS, 2,899 draws/frame and 399 live textures. Its sampled pixel trace at frame 540 reads scene color around 0.0003 per RGB channel before resolve, zero in the sampled resolve output, and zero in the sampled present source; the sampled upper/lower output is only 1–3/255. Similar zero-after-resolve samples appear at frames 121, 150 and 240. These probes cover selected pixels, not a full-frame readback, but they point to color/resolve/frontbuffer propagation as the first area to check. The same run logs UI-shader state (`VS 8247`, gamma 2.2), which suggests the UI draw path executes without proving that its result reaches the displayed image.
- The old renderer's gamma-ramp path was enabled, so a gamma-only fix did not resolve the reported menu/color failure. The current SDK Vulkan command processor already implements its own gamma-ramp path; the earlier `rottr::gpu::PonerRampaGamma` code belongs to a separate custom renderer and should not be transplanted without confirming the active output path.
- The reusable technique is its targeted per-frame color probe: sample the same target before resolve, after resolve, after post-processing, and at the swap frontbuffer, while tracing the associated draws. The old `work/rottr-switch/src/deko3d/rottr_gpu.cpp` and `work/rexglue-sdk-deko3d/src/x360/deko/destinos.cpp` form a separate local ring-reader/`RenderDk` stack, so their code and address assumptions are not drop-in compatible with this ultimate-base checkout. Reuse the diagnosis and probe design, not the renderer wholesale. The prior shader library also covered only 665 executable-embedded containers, while the current local pipeline has 9,521 base/TU4/update2 containers.
- For the current Deko3D-only Switch configuration, the custom Renut renderer would be selected, but its inherited CMake default registered Katamari's D3D hook addresses. Those addresses belong to a different XDK and title; `app/cmake/banjo_renut_gpu.cmake` now leaves `KATAMARI_RENUT_HOOKS` off by default. This prevents wrong-function interception but does not supply the still-unmapped ROTTR D3D hooks needed by that renderer.

## Switch Deko3D cross-build preparation (2026-11-26)

- The Switch toolchain configures with devkitPro under WSL when `DEVKITPRO=/opt/devkitpro`, `DEVKITA64=/opt/devkitpro/devkitA64`, and `CMAKE_MODULE_PATH=/mnt/c/devkitPro/cmake` are set. The first configure pass exposed an unnecessary host-only dependency check: GPU setup demanded Python `xxhash` when no raw shader dump directory existed, even though the Switch build consumes the prebuilt cache. `app/src/renut_engine/gpu/gpu.cmake` now skips that check for Switch; shader-dump generation remains host-only.
- Copied the existing 9,521-entry Switch shader cache and Deko3D GLSL package into ignored `app/out/renut_switch/`. No game-derived files were added to tracked source.
- The host devkitPro installation lacks `switch-libopus`; its configured package server returned HTTP 403. Built Opus 1.3.1 from the official source archive with devkitA64 and installed the static library/headers into the WSL devkitPro portlibs so CMake can advance. This is local toolchain setup only.
- The next configure blocker is missing host executables `out/deko3d_tools/spirv-cross-build/spirv-cross.exe` and `out/deko3d_tools/uam-build/uam.exe`; their source/build inputs are not present in this checkout/environment. The Deko3D Switch cross-build has therefore not compiled yet. Do not call it a successful NRO build or runtime test. Re-run `tools/deko3d_build_tools.sh` with its SPIRV-Cross source path available, then resume CMake/build.
- `git diff --check` and `python -m py_compile tools/run_rottr_linux.py` pass after these changes. The current renderer still has no ROTTR-specific D3D resource/draw/resolve/present hooks; even a successful compile is not evidence of correct game rendering.

## D-drive Switch Deko3D build attempt (2026-11-27)

- Confirmed the active checkout and all build outputs are on D: `D:\Codex\rottr-nx-port`; the CWD reported by WSL as `/d/Codex/rottr-nx-port` maps to that same checkout. No project relocation was needed.
- Built host SPIRV-Cross, uam and glslangValidator under ignored `out/` on D:, then configured the separate Switch build at `app/out/switch-deko3d-rottr` with devkitA64 and Deko3D only (NVK disabled). The build reached 1,177 targets, then 987, and now 451 remaining after successive fixes.
- Switch compatibility fixes made while building: skip the host-only xxhash dump check on Switch (`app/src/renut_engine/gpu/gpu.cmake`); expose Newlib POSIX/BSD declarations for the SDK (`sdk/CMakeLists.txt`, `sdk/thirdparty/CMakeLists.txt`); omit unavailable pthread thread-name calls in the POSIX threading shim (`sdk/src/core/threading_posix.cpp`); use `memalign` for Switch audio buffers (`sdk/src/audio/switch/switch_audio_system.cpp`). `tools/deko3d_host_shader.py` now accepts a multiword DXC launcher command, fixing Linux `env LD_LIBRARY_PATH=... dxc` invocation.
- Current blocker: Deko3D host shader generation fails compiling `rectangle_list_gs.hlsl` with bundled uam (`Error compiling program: -4` in `nv50_ir_generate_code`). DXC and SPIRV-Cross succeed and produce GLSL; uam fails on the generated geometry shader. Thus no NRO has been linked. The GLSL and intermediate test files are ignored in `out/deko3d_tools/`.
- Even after this compile issue is resolved, the current renderer still lacks ROTTR-specific D3D resource/draw/resolve/present adapters. A successful NRO build would remain compile-only and not a game-rendering or hardware validation.

## Deko3D Switch cross-build result (2026-11-27)

- The D-drive checkout `D:\Codex\rottr-nx-port` now configures and cross-compiles with devkitA64, Deko3D enabled and NVK disabled. The generated NRO is `app/out/switch-deko3d-rottr/renut.nro` (ignored build output, about 266 MiB); ELF and NACP are beside it. This confirms compile/link/package only; no console install or hardware runtime test was performed.
- Fixed the Deko3D geometry-shader uam register-allocation failure by supplying a compact GLSL version for `rectangle_list_gs` and keeping DXIL/SPIR-V generation on the original HLSL. `tools/deko3d_host_shader.py` supports both this explicit override and the multiword Linux DXC launcher.
- Completed Switch/Newlib build compatibility: the shader-dump-only xxhash check is skipped for Switch; SDK POSIX/BSD declarations are enabled; unavailable pthread naming is omitted on Switch; audio and small-allocation arenas use `memalign`; plume's include path is available to both the renderer object library and app sources.
- Removed duplicate source inclusion of `display_sync`, `frame_stats`, and Xenos interpreter/register/ucode implementations across app and whole-archived GPU plugin. Replaced unavailable Newlib `flockfile` calls in the Switch stderr handoff with a local atomic lock.
- Rebuilt local Opus 1.3.1 as PIC and installed it into the WSL devkitPro portlibs. The devkitPro binary package endpoint returned 403; the bundled replacement built successfully. This avoids read-only segment relocations from Opus SILK pointer tables.
- Marked the embedded GLSL package symbols hidden in the packager output and consumer declaration so the PIE link resolves them statically. Final ELF dynamic metadata has no `TEXTREL`; `readelf` shows 84,125 relative relocations and RX/R/RW load segments. The standard Switch text-relocation check passed; no `-z notext` override remains in the app CMake source.
- `git diff --check` and Python syntax checks for the shader scripts and Linux runner passed. All game-derived shader source, generated package, and NRO remain under ignored `out/` / `app/out/` paths.
- Renderer scope remains incomplete: ROTTR's D3D 2.0.21256 resource, draw, resolve, and present hooks still need to be mapped and implemented. The new NRO must not be described as showing a game scene or being playable until a separate visual/runtime validation succeeds.

## PC local test after Switch Deko3D build (2026-11-28)

- Rebuilt the Linux PC target from the current source. `app/CMakeLists.txt` now adds the Xenos CPU-only register/ucode/interpreter sources to the app only on non-Switch builds: the PC Xenos GPU plugin is shared and cannot satisfy the app's private references, while the Switch whole-archives that plugin and adding the sources again caused duplicate definitions.
- Ran the current PC binary under WSL for 70 seconds with the provided TU4 game/update data and software Vulkan (`llvmpipe`). It reached 1,200 presenter frames, continued creating graphics pipelines, and exited only via the requested timeout (exit 124); no fatal, access violation, unregistered-function or segmentation-fault matches. The bounded runner summary is ignored at `out/pc_runs/rottr_pc_runner_current_20261128.json` and logs at `.log` / `.console.log`.
- Five 1280x720 captures were produced. The first has mean RGB 164.8/165.4/165.6; later frames stabilize around 61.1/61.9/63.5, p95 160/165/170, with 0% near-black pixels. Visual inspection of the 61 s capture shows a mostly dark gray image with only faint shapes; no recognizable Lara, menu, or game scene. This is host CPU/software-renderer bring-up only and does not validate Switch Deko3D or visual correctness.
- The helper should be launched from WSL/Linux (`python3 tools/run_rottr_linux.py ...`); invoking it with Windows Python selects Windows' `timeout` command and fails at summary collection. The direct WSL invocation above succeeded.
- Added the opt-in `vulkan_submission_diagnostics` cvar to the Xenos Vulkan plugin. A second 70-second run with it enabled confirmed that guest PM4 produces draws and resolves: at swaps 1-3 the cumulative counts were 99/174/249 draws, 27/102/177 host draws, and 3/6/9 resolves, with zero draw or resolve failures. (The swap happens after the current frame's command processing, so each row's counters include the prior submitted work.) This rules out a completely idle guest GPU path; it does not prove the intended render target is selected or that the swap source contains the scene.
- The second run's captures remain nearly the same gray output (first mean RGB 61.6/62.4/63.4, then approximately 61/62/63), with no recognizable menu or scene. The Vulkan software device remains llvmpipe. A failed attempt to pass this diagnostic cvar before staging the rebuilt shared plugin was discarded; the valid measurement is from `rottr_submission_diag_active_20261128` after rebuilding and staging the current plugin. Do not treat either run as a visual fix or hardware test.
- Extended the opt-in diagnostics to log the Vulkan render-target path and correlate the previous resolve byte range against the next swap's front-buffer range. A 50-second confirmation run selected host render targets (not fragment interlock); the swap addresses alternated `0x1C301000` / `0x1BF61000`, each with a `0x398000`-byte resolve range beginning at the same address. All first 60 swaps matched their previous resolve range, with zero draw/resolve failures. Thus the presentation pointer/range handoff is consistent; the gray image points further upstream, into EDRAM contents/render-target writes, resolve pixel values, or format handling. Captures remain visually gray and this is not a fix. Run: `out/pc_runs/rottr_swap_pair_final_20261128`.
- Continued PC diagnosis on 2026-11-30. The passive resolve metadata probe shows the repeating main color resolve comes from EDRAM tile `0x2D0`, span `16x45` at pitch 16, using copy shader index 0 to format 6 at the alternating swap addresses; a separate format-6 resolve writes the same EDRAM span to `0x1D938000`, while depth resolves use tile `0x000` and destination format 23. The probe does not inspect pixel values and does not modify resolve behavior.
- Ran a 50-second software-Vulkan test with `--readback_resolve=full` as a diagnostic control. The run completed its bounded timeout without fatal/crash matches and retained 99.8% presenter acquisition without waits. Captures changed substantially: first mean RGB 104.6/104.8/105.1 (p95 138/139/140), second 67.6/67.6/67.6 (p95 180 each); the second image is monochrome gray with no recognizable menu or scene. The normal readback-disabled run remains around 61/62/63. Full readback synchronizes resolved GPU data back into guest RAM, so this visual change points to memory visibility/cache interaction as a relevant variable, but does not by itself establish the root cause or a fix. Do not leave this diagnostic mode enabled by default.
- Removed the earlier color-target-set diagnostic after confirming its frame-boundary sampling was unreliable. The remaining opt-in instrumentation logs the selected Vulkan RT path, a bounded number of resolve metadata records, draw/copy failure counts, and previous-resolve/swap range correlation. `git diff --check` passes after cleanup.
- Further 2026-11-30 checks narrow but do not yet solve the color issue. A guest-register trace confirms the title itself changes `RB_SURFACE_INFO` between `0x0A020280` (pitch 640, 4x MSAA) and `0x14000500` (pitch 1280, 1x) while working on EDRAM base tile `0x2D0`, then issues 32bpp resolves to the 1280x720 buffers. The first few swaps' ownership dump resolves from a depth render target at that tile; later, swap-phase-aligned samples (resolve counts 99 and 198) resolve from a color owner (`depth=0`, gamma format key) at the same tile. Therefore startup depth ownership is real but transient; it cannot explain the later gray frame by itself.
- The opt-in per-swap draw census found no color writes in the first three swaps, then 146 color draws by swap 30 and 710 more by swap 60; depth-only and zero-color-mask draws also continue. The guest does submit color output after startup, but screenshots remain gray. A diagnostic-only forced RGBA swap view changes the red/blue balance slightly (mean RGB at 24 s about 63.2/62.2/61.3 versus the normal channel order) and still shows no recognizable scene, so the guest `0xA0A` B/G/R/1 swizzle is not the sole cause.
- A full-readback pixel probe samples readback buffers only in `--readback_resolve=full` mode and only for bounded large ranges. Initial depth output samples are zero; an offscreen color resolve produced repeated sampled bytes `80 40 3F 40`, while the immediately following front-buffer resolve sampled zeros at the chosen tile coordinates. This is preliminary: the sampling uses selected tiled coordinates and the first buffers occur during startup, so it does not prove the later visible frame is black. A proper decoded per-pixel dump of the later color-owned swap buffer is still needed before changing resolve semantics.
- Swap-phase-aligned owner sampling corrected the earlier startup-only inference: resolve counts 99 and 198 (the front-buffer phase in the 3-resolve cadence) both read the color owner at tile `0x2D0` (base `0x2D0`, pitch 16, 1x, gamma format key), while early swaps temporarily read the depth owner. The guest emits color draws later in the same run, so a persistent depth-as-color ownership error is not established.
- A diagnostic-only swap swizzle override (`vulkan_swap_force_rgba_diagnostic`, default off) changed the channel balance but still left the image gray. A 55-second PC census saw color draws after startup (146 by swap 30, 710 by swap 60) and continuing zero-color/depth-only work; the image remained unrecognizable. These measurements rule out missing color draws and a simple red/blue swizzle as complete explanations, but no rendering fix is confirmed.
- Added guest RT register write tracing plus bounded per-swap counts of color, depth-only, and zero-color-mask draws. A full-readback pixel probe now also prints selected tiled samples for the first large resolve ranges; the initial main-buffer sample was all zero while an offscreen resolve sampled `80 40 3F 40`, but this is startup data and selected coordinates only. It still needs correlation with later color-owned front-buffer data before changing resolve behavior. Build and `git diff --check` pass; PC/software Vulkan only.
- Follow-up on 2026-11-30 corrected an important test condition: earlier automated captures launched the window minimized, so their gray radial background was not sufficient proof of the guest image. Foreground WSL tests (`--window_start_minimized=false`) produce the same game framebuffer and reveal faint scene/menu-like shapes beneath a radial gray/white overlay. The image stabilizes by roughly 37 seconds and remains visually unusable through 86 seconds; this is not merely a slow initial load. Swap diagnostics still match the preceding resolve address/range exactly, with fetch0 reading the 1280x720 tiled front buffer.
- Added default-off `vulkan_swap_identity_gamma_diagnostic`, which substitutes a linear 256-entry output LUT for 8-bit output. A 40-second foreground comparison changed the early capture but not the steady-state image (about 61/62/63 mean RGB at 25-37 seconds), so the presentation LUT is not the main cause. A separate run with `gamma_render_target_as_unorm16=false` changed the steady image substantially (about 37/41/44 mean RGB) and made the shapes clearer, but still did not produce a recognizable menu/scene; this makes gamma render-target storage/conversion a higher-priority diagnostic variable, not a confirmed fix. Keep both tests opt-in and defaults unchanged. Captures and logs are in ignored `out/pc_runs/rottr_{foreground_probe,identity_gamma_foreground,gamma_rt_unorm8_foreground,default_rt16_foreground,unorm8_foreground}_20261130*`.
- The full-readback probe's earlier “all zero” aggregate was not a valid image-wide conclusion: it sampled linear offsets every 64 bytes in tiled memory, while its selected pixels used live copy-destination registers that may have changed since the resolve. Do not use those zero statistics to infer empty front-buffer content. Readback address/range matching and presenter liveness are valid; accurate per-resolve format/endian and tiled-dimension decoding remains outstanding. All recent tests use WSL `llvmpipe`; none validate a hardware GPU or Switch Deko3D runtime.
- A staged rebuild fixed a test setup mistake: `cmake --build ... --target renut` relinked `sdk/out/linux-amd64/librexgpu-xenos.so`, but the runner loaded the older copy in `app/out/pc-linux/` until it was explicitly copied. The valid tiled-readback runs now show the complete 1280x720 main swap resolves at `0x1C301000` and `0x1BF61000` returning zero across repeated samples (counts 1-150); separate full-size color resolves can contain nonzero pixels (for example `0x1D938000` gives constant `80 40 3F 40` with endian 2, and a later offscreen destination `0x1F138000` has varied data). `diagnostic_previous_resolve_*` is now updated in the full-readback path too, restoring accurate resolve-to-swap matching in that mode.
- Added bounded `[color draw target diagnostics]` records. The first real color draws start around draw 1426 and target EDRAM base `0x2D0`, gamma format 1, 1280 pitch, 1x sampling, full 1280x720 scissor and mask `0x0F`; several pixel shader hashes are involved. The later count-99/198 swap resolves also source tile `0x2D0`, owned by the corresponding gamma color target, yet their full tiled destination reads remain zero. This narrows the unresolved defect to the host render-target color contents/EDRAM dump/resolve propagation for the active swap surface, rather than a bad swap pointer or simple output LUT. It does not yet distinguish whether color draws leave the host attachment empty or the dump/resolve path loses its pixels. No rendering behavior has been changed; the new probes are opt-in via `vulkan_submission_diagnostics` and `readback_resolve=full`.
- Refined the EDRAM probe to exclude an early depth/MSAA owner that temporarily occupied the same tile. It now samples only the gamma color owner at tile `0x2D0`, and also copies the host render-target image before the dump shader runs. Across eight later snapshots, both the 1280x2048 `R16G16B16A16_UNORM` host image and its dumped 16x45-tile EDRAM span are entirely zero, while matching draws have nonzero color masks and full scissor. Thus pixels are already absent at the host attachment before EDRAM dump or resolve.
- The same target draws report viewport `0,0 + 1280x720`, NDC scale `1,-1`, offset `0.00078125,0.0013888889`, and nonzero host vertex counts (6–300). Normalized depth was already disabled for these draws; an opt-in depth/stencil bypass made no change. An opt-in alpha-test/alpha-to-coverage bypass changed the captured background brightness but did not make the sampled gamma attachment or EDRAM span nonzero. These controls remain default-off and are diagnostic only; neither establishes a rendering fix. Next investigation should focus on the guest vertex/pixel shader execution and translated pipeline state that prevent fragments from writing this target. PC `llvmpipe` tests only; no Switch runtime validation.
- Additional fragment-coverage testing excludes common fixed-function causes. The guest screen scissor is `0,0-8192,8192`, the window and effective scissor are `0,0-1280,720`, cull-front/back are both zero, and the host viewport is `1280x720`. A dedicated Vulkan occlusion query around the first four color draws reports 111, 116, 0, and 179 samples, proving that at least three draws generate rasterized samples despite the zero attachment. The query is now behind its own default-off `vulkan_gamma_rt_occlusion_diagnostic` switch because it closes/reopens render passes.
- A default-off `vulkan_clear_gamma_rt_diagnostic` injects one red attachment clear after a target draw. Readback then sees nonzero host-image pixels (`FFFF0000` at the sampled host image) and the expected red bytes in EDRAM (`FF0000FF` under the guest's channel/endian byte ordering). This proves the color attachment view, EDRAM dump and diagnostic readback can carry values. With the switch off, game draws still leave the attachment zero. Pixel shader microcode dumps show the active `9C1E08B0A3E866BC` and `A4A965C189287B99` shaders contain color output instructions, so inspect their VS outputs, PS register/constants, pipeline blend state and translated fragment writes next. The injected clear and all bypass/query switches remain diagnostic only; no fix is established and the scene remains unusable.
- Follow-up on the gamma target confirmed Vulkan pipeline creation receives a full `0xF` color write mask. The PS `9C1E08B0A3E866BC` consumes `c134`, `c135`, and `c136`; all four runtime `c136` lanes are `0xFFC00000` (NaN), feeding its color-output `mad`. PM4 tracing confirms the guest supplies these bits: PS c136 is registers `0x4620–0x4623`, inside type-0 packet `0x01AF4610` (base `0x4610`, 432 dwords, elements 16–19); the data is byte-swapped before storage. Shader `85CB342FE25698B9` also texture-samples and consumes the same constants. Default-off experiments replacing c136 NaNs with zero were inconclusive: affecting both shaders made the capture much brighter and revealed faint menu text but left the screen unusable; restricting it to `9C1E...` left the 24-second image at the baseline gray levels (61/62/63), with only 0.06% nonzero attachment bytes versus 0% in the baseline; restricting it to `85CB...` produced a nearly black image (RGB mean about 2) and 0.51% nonzero attachment bytes. The broad override reached 2.25% nonzero EDRAM bytes, still far below a valid frame. Keep the source trace and overrides disabled by default. PC tests are WSL llvmpipe only.
- Follow-up texture binding trace (diagnostic only) corrected an earlier malformed log format and confirms PS `85CB342FE25698B9` gets real fetch-constant-0 image views: a 256x64 tiled RGBA8 base texture (64 KiB) and a 256x64 tiled DXT1 mip resource (16 KiB), both at valid guest addresses with valid Vulkan views. Their sampler keys are stable (`0x3880` and `0xF880`). This rules out a null descriptor as the immediate cause, but doesn't verify decoded pixel values. With full resolve readback enabled, the 24-second software-Vulkan capture had RGB mean 104.6/104.8/105.1, while the sampled gamma color attachment and EDRAM remained completely zero at the late diagnostic samples. The readback mode changes presentation and is diagnostic only. The log also confirms target VS c100 is 2.2, which matches its `log`/`exp` color transform; c132/c133 are unused by this VS and remain zero. Next focus: verify guest texture contents and the translated shader's sampled/fragment results. PC testing remains WSL llvmpipe only.
- Additional texture source-memory inspection (after `SharedMemory::RequestRange`) shows these guest resources are not entirely zero: the 64 KiB RGBA8 base resource has 16,384/16,384 nonzero dwords, while the 16 KiB DXT1 base/mip allocation has 924/4,096 nonzero dwords and its mip source range has 572/4,096 nonzero dwords. The initial base words repeat `00FFFFFF`; the initial DXT words are zero, consistent with compressed texture content rather than proving corruption. This excludes wholly missing guest memory as the cause but does not validate the Xenos tiled/compressed decode or the sampled texels. The full-readback host capture varied substantially between runs (means around 61, 104, 132, and 180), so treat its image statistics as timing/memory-visibility-sensitive. The gamma attachment samples were still all zero in the latest run. Next focus is validating the texture decode/sample values and the gamma attachment's fragment writes; no fix yet.
- A shader-specific c136=1 experiment on PS `85CB342FE25698B9` now logs the actual replacement (`0x3F800000`). It increases its gamma attachment to about 3.56% nonzero bytes, but the 24-second software-Vulkan capture remains gray and unreadable (RGB mean about 64), near the baseline. The c136=0 case for the same shader produced about 1.48% nonzero attachment bytes and a nearly black frame. Thus c136 changes sparse shader writes but is not a standalone rendering fix. Further work should examine texel sampling and the shader's coordinate/color inputs alongside remaining gamma draws.

## Fragment-output A/B follow-up (2026-12-01)

- Corrected the opt-in solid-magenta diagnostic so it replaces the completed `oC0` vector at the final guest color store, including partial guest writes. A PC `llvmpipe` run confirmed the override reaches the host gamma attachment, EDRAM dump, resolve and capture. The 24-second capture shows a large magenta rectangular scene region over the existing gray presenter background; the fixed-function output path is therefore capable of carrying visible color. This diagnostic is off by default and is not a rendering fix.
- Added an opt-in PS `85CB342FE25698B9` fetch0-result capture intended to override later `oC0` writes with the last executed fetch0 vector. All fetch0 capture variants that add a fragment-local variable caused Vulkan pipeline creation failures (`vkCreateGraphicsPipelines`, result -13), so they are invalid and have been removed. Do not use those runs to infer game behavior.
- PC build passed and the rebuilt shared plugin had to be staged into `app/out/pc-linux/`; the first test before moving the cvar declaration to global scope failed to load due to an unresolved symbol, then the corrected build/test loaded successfully. Tests ran on WSL Vulkan `llvmpipe` only. No Switch Deko3D runtime validation occurred. Keep both diagnostic switches disabled for normal runs.
- Follow-up confirmed the driver pipeline failure reproduced even after removing the fetch0 capture branch; all fragment-local sample-capture fields, cvars and stores have now been removed. The only remaining experiment is the previously validated final-store magenta override. A clean rebuild and bounded foreground PC run should confirm the production translator again creates the target PS pipeline without modifications from the failed sample probes.- On 2026-12-01, the experimental fetch0-to-oC0 probes were removed after they repeatedly caused Vulkan pipeline creation failures for VS `B008EFE0988DD525` + PS `85CB342FE25698B9` (`vkCreateGraphicsPipelines`, result -13). Only the validated final-store magenta diagnostic remains.
- A clean 30-second foreground rerun with the corrected plugin completed with timeout as intended and had no Vulkan pipeline-creation failure, draw failure, fatal or segmentation-fault matches. The captured frame remains a gray presenter background with a large magenta diagnostic rectangle; the scene is unusable. The capture belongs to `out/pc_runs/rottr_final_target_gamma_clean_20261201.json` and image `out/pc_runs/rottr_final_target_gamma_clean_24s_20261201.png`. This validates the diagnostic control path and that the failed probe code is gone, not a game-rendering fix.
- Build `out/pc_runs/build_clean_fetch_probe_20261201.log`, `git diff --check` and `python -m py_compile tools/run_rottr_linux.py` pass. The run uses WSL `llvmpipe`; no Switch Deko3D runtime test was performed.- Follow-up on 2026-12-01 corrected shader-constant logging: color draws of PS `964085680758211929` are the gamma conversion stage, while PS `85CB342FE25698B9` is a textured composite draw with valid RGBA8/DXT1 image views. The corresponding runtime constants for `964...` show c134=c135=(1,1,1,1), c136=NaN, and VS c100=2.2; the textured PS constants were not read at the PM4-write moment because those writes precede activation of that shader.
- A temporary c136 A/B added for PS `964...` produced no `[PS c136 diagnostic]` replacement records, so its image statistics are not causal evidence. The register writes occur before this shader is active; remove/ignore this experiment. The extra cvar code was reverted. The existing 9C1E/85CB experiments remain the only c136 evidence and neither is a confirmed fix.
- Cleaned the failed fragment-local texture capture path and verified a fresh build plus a 30-second foreground PC run. The current baseline still shows gray output; no pipeline creation/draw/fatal failures were found in the run. `git diff --check`, Python syntax check and plugin unresolved-symbol check pass. All runtime validation remains WSL Vulkan `llvmpipe`, not Switch Deko3D hardware.- Further c136 work established the PS hash display confusion: decimal `9640856807582111929` is hexadecimal `85CB342FE25698B9`, so it is the same textured PS, not another gamma shader. Added constant-buffer upload diagnostics at the actual Vulkan binding stage (the PM4-write probe can run before the PS is active). The uploaded constants are c76=(1,1,0,1), c134=(1,1,1,1), c135=(1,1,1,1), c136=(NaN,NaN,NaN,NaN).
- The c136 upload override forced a fresh pixel constant-buffer upload and verified the exact GPU-bound replacement (`mode=one value=1,1,1,1`). Both zero and one still leave the frame as a gray presenter field; EDRAM remains very sparse (about 1.5–3.6% nonzero bytes in the sampled late spans). The data confirms c136 affects some sparse output but is not a stand-alone visual fix. No pipeline/draw failures occurred in the one-run test. Upload trace logging is now gated by `vulkan_submission_diagnostics`; override cvars default off.
- Tests were foreground PC runs on WSL `llvmpipe`; no Switch/Deko3D hardware validation. Build, `git diff --check` and syntax checks should be repeated after the final diagnostics gating edit.- Follow-up texture-source probes on 2026-12-01 now tie fetch0 directly to individual PS `85CB342FE25698B9` color draws and capture all six guest fetch-constant dwords. The draw source alternates between RGBA8 format 50 at base page `1B7E0` (no mips) and DXT1 format 51 at `1B7F0` with mip page `1B7F4` (six levels). They are separate draw invocations, so logs that show both bindings near each other must not be interpreted as one descriptor containing both resources.
- The first DXT1 color draw source audit traversed all 1024 4x4 blocks using the Xenos tiled offset function. It found 1 alpha-mode block and 473 blocks with nonzero selector words, which rules out an entirely zero compressed texture. A follow-up experiment began decoding endpoint palettes, but its observed color draw selected RGBA8 instead; no DXT1 color histogram was captured in that run. Keep the probe diagnostic-only and do not infer DXT1 visual correctness from the block census.
- RGBA8 tiled sampling returned no decoded pixels when the probe requested the whole address range in one `RequestRange`; the texture source page itself is nonzero. The probe was changed to request 4 KiB pages individually, but the next color draw was DXT1, so no RGBA8 color histogram was captured either. This is a diagnostic range/residency limitation, not evidence that the game texture is empty.
- PC builds and short foreground WSL `llvmpipe` tests continue to complete without fatal, Vulkan pipeline creation or draw failures. Captures remain gray/unusable. No console/Deko3D runtime validation or visual fix was established.- Follow-up on 2026-12-01 decoded the format IDs correctly: raw fetch format 50 is `k_8_8_8_8_AS_16_16_16_16`, which the texture cache normalizes to RGBA8 (`key.format=6`). Raw format 51 is DXT1-as-16_16_16_16, normalized to DXT1 (`key.format=18`). Earlier logs that called raw format 50 “RGBA8” were referring to the alias; they were not DXT1. The tiled RGBA8 CPU probe initially matched only key format 6 and therefore ran zero times; it now includes format 50.
- A tiled RGBA8 histogram on a 85CB color draw sampled 16,384 texels and found 309 unique colors and 13,613 non-opaque alpha values. The texture is populated and has varied color data. This supports continuing with the shader-coordinate/output path instead of treating the RGBA8 source as blank.
- A verified c136 upload override to zero plus alpha-test/alpha-to-coverage bypass did not increase the target attachment: it remained around 0.85% nonzero bytes in late samples (roughly 1.48% with c136=0 alone). Alpha gating is not the direct limiter under that test. The capture remains unusable. This is an A/B diagnosis, not a fix.
- A DXT1 tiled-block pass on an observed DXT1 draw found 1 alpha-mode block and 473 nonzero selector words across 1024 blocks; the follow-up per-draw run landed on the RGBA8 alias, so its DXT1 decoded palette histogram remains unverified. No texture decoding behavior has been modified; all source probes are default-off / gated by `vulkan_submission_diagnostics`.
- PC builds pass after the diagnostic edits. Runtime tests are WSL Vulkan `llvmpipe`; no Switch or Deko3D device validation has occurred.- User-provided foreground capture (2026-12-01) shows faint laptop/books behind the bright radial spot and two red outlined rectangles. This is useful evidence that some real scene texels reach the displayed composition. The screenshot's red boxes/0 FPS overlay are not present in the automatic WSL captures, so they may belong to a different overlay/runtime state and are not assumed to be guest draw output.
- The current VS `B008EFE0988DD525` writes PS interpolator `o0.xy` using c132/c133. Runtime constants are zero. An opt-in diagnostic forcing c132=(1,0,0,0), c133=(0,1,0,0) removes all sampled gamma-RT attachment pixels and leaves only the radial presenter background (24-second mean RGB 67.55 gray). This is an invalid UV mapping and remains off; it shows arbitrary replacement breaks the scene but does not prove the original zero constants are wrong.
- The unorm8 gamma-target comparison (`gamma_render_target_as_unorm16=false`) likewise produces a darker, featureless radial background (steady RGB mean about 68 gray), while default gamma storage can retain the faint objects reported by the user. Keep the 16-bit default; the unorm8 path is diagnostic only and does not fix the title.
- Corrected RGBA8 alias handling now reports 309 unique tiled source colors. c136=0 plus alpha bypass remains sparse and nearly black; the visibility issue is still downstream/coordinate/output related. All these probes are default-off. No Switch/Deko3D runtime validation was performed.- User-provided image confirms faint scene content (computer/books) underneath the radial gray-white spotlight; current WSL captures with the failed UV override showed only the radial presenter background, so that override is rejected. The c132/c133 pair belongs to VS `B008EFE0988DD525` and computes `o0.xy`; runtime c132/c133 are zero for this pass. A diagnostic unit mapping (c132.x=1, c133.y=1) was uploaded to the correct vertex uniform, but the target gamma attachment then stayed 0% nonzero and the capture had no scene. This mapping is wrong and remains off; it establishes that arbitrarily injecting UVs destroys the faint scene.
- Default 16-bit gamma target was compared against opt-in unorm8. Unorm8 gave a nearly uniform gray/radial screen with 24-second RGB mean 68.35, so retain the default 16-bit path. The user screenshot shows more scene detail under the default path.
- Final PC target rebuild completed, shared plugin was staged, `ldd -r` reported no unresolved symbols, `git diff --check` and Python syntax checks pass. WSL `llvmpipe` only; no hardware/Switch Deko3D test.- User screenshots on 2026-12-01 show the Square Enix/Eidos/Crystal Dynamics/Nixxes startup logos on black followed by the ROTTR title over the faint room scene. The logo frames are crisp against black while the title/scene composition is dim with the radial spot, indicating that at least the startup video/logo layer can be presented and that the scene composition continues underneath. This is stronger boot-progress evidence than the earlier gray-only captures, but does not establish menu input or gameplay.
- A fresh 60-second default foreground PC run (`rottr_default_boot_progress_20261201`) remained alive to the bounded timeout with no fatal/draw/pipeline errors. Its automated captures at 36/49 seconds still show the radial background and very faint room objects; user-provided captures show the startup-logo/title transition. No new visual fix was applied by this run.- Additional default-gamma PC run without `readback_resolve=full` and with only the 85CB c136 upload override to zero remained visually near-black/gray (24-second capture mean RGB about 66/67/68, no fatal/pipeline/draw errors). This confirms the full-resolve diagnostic was not required for that dim output.
- The user's latest two screenshots show the startup studio logo sequence and ROTTR title card over the faint room image. This demonstrates startup media/title progression and a real scene behind the title overlay; the PC runner's later steady captures still show only the dim room scene, with no menu visible. Do not conflate the user-provided app capture with the separate WSL runner captures.- On 2026-12-01, added a default-off PS `85CB342FE25698B9` fetch0 passthrough diagnostic. It writes the fetch result directly to `oC0` with alpha forced to one and skips later guest ALU color stores, without adding a fragment-local variable or new SPIR-V control flow. On WSL `llvmpipe`, with normalized c132/c133 this exposes a large white RGBA8 mask/texture rectangle with cutouts over the radial gray background; this confirms the fetch result can reach the RT, but the tested resource is a mask-like surface rather than the final scene color.
- Combining normalized c132/c133 (1/1280, 1/720), PS c136=0 upload, and alpha-test/alpha-to-coverage bypass leaves the regular shader result dark (24-second mean RGB ~67 gray; late host attachment ~0.81% nonzero bytes and EDRAM span ~2.31%). This does not recover the scene. c136-only plus alpha bypass is similarly sparse. The remaining issue is after raw texture sampling, in the guest ALU/color/alpha interpretation or texture-coordinate semantics; the unit/normalized-coordinate overrides are diagnostic only and disabled by default.
- The user's provided logo/title captures establish startup-logo/title presentation and faint scene content underneath, but no menu has been observed. A separate 60-second default PC run reaches the bounded timeout with no fatal or Vulkan pipeline/draw failures; later automated captures remain the dim radial background. All tests remain PC WSL `llvmpipe`, with no Switch/Deko3D hardware validation.

## Render-target and fragment-coordinate follow-up (2026-12-10)

- The Dec. 10 `00A2`/`7ABD` shader probes confirm the live textures are populated: PS `7ABDFEFBCADB4BF9` binds a valid 1x1 white texture (`base=17AC8`, 4096 resident bytes). The `00A2` swap-source probe also reads a populated 1280x720 surface, but its RGB is almost uniform ~222/255 and alpha averages only ~27/255; after the first sample it is essentially flat gray. This narrows the current visible failure to the composition/render-target path rather than missing source data, but does not identify a correct conversion.
- The 15:22-15:28 WSL `llvmpipe` run used the host-render-target path (`render_target_path_vulkan` unset) and `readback_resolve=full`; it is not an FSI-vs-host A/B. Its captures/log are ignored under `out/`. Earlier Dec. 10 fragcoord/FSI experiments likewise left the game unusable. Keep all shader diagnostic cvars off for normal runs; no production fix or Switch-runtime validation is established.
- Next useful experiment: run matched, fresh-user-data captures with `render_target_path_vulkan=fsi` and the host path, both with identical input timing and swap-source sampling. Compare the same source's RGB/alpha and the guest render-target contents before changing shader math. The current recent-run scripts also contain a magenta shader override; do not reuse that override for baseline comparisons.

## Matched host-target / FSI comparison (2026-12-10)

- Completed two sequential 320-second WSL `llvmpipe` runs with identical ROTTR/TU4 roots, scripted input, shader diagnostics, full resolve and separate fresh user-data roots. The host run log is `out/pc_runs/rottr_00a2_pair_host_20261210.log`; FSI is `out/pc_runs/rottr_00a2_pair_fsi_20261210.log`. Startup logs confirm the requested paths were actually selected (`host render targets` and `fragment interlock`, with FSI supported). Both shut down cleanly at the bounded timeout, with no fatal, pipeline-creation or draw errors.
- The first four sampled 00A2 swap sources differ substantially: host RGB means were 221.9/222.7/223.5 through 222.2/224.1/226.0, while FSI was 123.0/123.0/123.0 through 124.1/125.9/128.3; alpha mean stayed 26.9 in both. This is a reproducible render-target-path effect, but neither result is a reference image and both remain unusable. The FSI end-of-run capture (`out/pc_runs/rottr_00a2_pair_fsi_final_20261210.png`, 1280x720) is still a dark radial presenter scene with only faint shapes (RGB mean 96.25/110.85/117.13). The host final capture was not preserved separately, so do not claim a same-frame final-image comparison.
- This identifies a large color/scale divergence between the inherited host-target and FSI implementations; it does not show which path matches Xbox 360 output, so neither should be made the ROTTR default on this evidence alone. Next, capture the same guest target before present on each path and compare against a known reference (or use draw-by-draw GPU dumps); prioritize the first pass whose output diverges. This project already inherits the Renut/ReXGlue 360 emulation base and accumulated port fixes—the remaining work is title-specific ROTTR D3D integration and validation, not rebuilding the general 360 port foundation.

## Next rendering diagnosis (2026-12-10)

- Reviewing the existing `00A2` capture code confirms it untile-reads the guest shared-memory address after the shader has created/bound a 1280x720 fetch texture. It does not directly read the active Vulkan attachment at the instant the `00A2` draw finishes. Thus the host/FSI mean shift proves the two paths leave different guest-visible bytes at that address, but cannot yet distinguish a target-write error from resolve/alias timing or a later sampling interpretation issue.
- The older `rottr_00a2_fbo_compare_20261210.log` contains raster-state records for `00A2`'s following presentation draws: 1280x720 viewport/scissor, color base `0x388`, format 0, color mask `0x7`, depth disabled. That rules out an obviously empty viewport or depth rejection for this pass. It does not validate the rasterized source pixels or the channel/gamma interpretation.
- Do not turn the path A/B into a shipped behavior change. The next code probe should snapshot the *actual active source attachment* immediately before the 00A2 sampling draw, for both path implementations, then compare it with the resolved guest-memory texture and a known reference. The prior source-address untile probe is useful as a second checkpoint, not as a framebuffer readback.

## Readback probe wiring (2026-12-10)

- Connected the existing host render-target/EDRAM readback diagnostic to `vulkan_submission_diagnostics`: the render-target cache now enables its probe after initialization and polls completed readbacks after submission completion. The PC Vulkan plugin builds successfully. This is diagnostic-only; the flag defaults off.
- The first staged run initially loaded a stale copy of `librexgpu-xenos.so` from `app/out/pc-linux`, so it did not exercise the new code. After explicitly staging the newly built plugin into that runtime folder, the probe ran and logged resolve ownership. At resolve dumps 90 and 93 it captured the 1280x720 gamma RT at EDRAM base `0x2D0` and its matching EDRAM span; both were all zero. This is a different target/checkpoint from the later `00A2` fetch at guest page `0x1D5A0` (RGB around 222), so the zero snapshot does not explain that fetch or establish a rendering fix.
- This run exposed a mismatch in the probe's hard-coded target selection: it samples base `0x2D0`, while the `00A2` raster trace reports a color base of `0x388`. Keep the diagnostic enabled only for investigation. Next, retarget its attachment selection to the actual `00A2` source producer (or add a focused EDRAM tile capture for `0x388`) and take the host/FSI snapshots at the same resolve point before interpreting either path.

## ROTTR quad-position A/B (2026-12-10)

- Added a default-off test override to force the `00A2` vertex shader `EFCF42CBC75FAAB8` position to a four-vertex clip-space quad, and exported its translated VS SPIR-V. A matched 320-second run enabled it, followed the same scripted input, and shut down without fatal or Vulkan pipeline-creation errors. The stable capture at 311 s was black; a snow-scene-looking frame appeared only in capture 32 at 323 s while the bounded run was shutting down/window-switching. Treat that frame as a transient and not proof of a fix. Repeated A/B therefore did not establish a stable improvement.
- The live state shows a four-vertex `QUAD_LIST` (`primitive=13`) at full 1280x720 viewport/scissor, vertex-index base 0, min 0, max `0xFFFFFF`, with one 8-word fetch stream. Thus the bad-looking CPU interpretation of fetch-memory words alone is insufficient to blame indices/vertex fetch; active memory may be updated around the frame, and the game shader applies its own transform.
- Removed the fullscreen-position override after the A/B because it did not improve a stable frame. Kept the diagnostic VS export and vertex-index-state log to support further diagnosis. Next correction should capture the actual render-target attachment after the `00A2` draw at a stable in-game frame, and relate its alpha/write coverage to the later `7ABD` composite. Do not alter default rendering from this transient screenshot.

## 7ABD varying probe follow-up (2026-12-11)

- Verified the live VS/PS pairing (`293D274AEC050690` / `7ABDFEFBCADB4BF9`) and the 7ABD c132 upload map: c132 is packed at float constant index 9 in a 10-register static map. The uploaded guest value is `(0, 2, 0, 0)`; no missing/shifted constant is indicated.
- The 7ABD draw is a four-index `QUAD_LIST`, with index offset, min vertex and base index all zero. The vertex fetch has stride 8 dwords and four records, so the draw's vertex IDs address those records without an evident base mismatch.
- Corrected the diagnostic's interpretation of endian-swapped RGBA8 input and added bounded per-vertex `r1`/expected-o1 logging. Guest vfetch destination swizzle and ALU source swizzle both apply: for vertex 0 the red byte is placed in internal `r1.z`, then `r1.zyxw` makes it `o1.x` (scaled by c132.y=2). The corresponding SPIR-V performs these same two shuffles.
- Added a separate default-off raw PS interpolator diagnostic. Its two initial store conditions were accidentally reversed, causing raw mode to select the legacy alpha-forced mode. Corrected the conditions and verified a fresh PC run logs `writing raw input interpolator 1 RGBA`. Paired 7ABD attachment sample 1 then had means RGB/A `17.86/18.25/18.32/222.21`, with RGB nonzero over 100% of pixels. Thus the PS input varying is present and colored; the earlier all-black passthrough result was invalid due to the branch mix-up.
- This diagnosis still does not establish a production fix. The raw mode bypasses the PS texture multiply and other output work. The outstanding discrepancy is inside the regular 7ABD PS path or its render-target behavior after the varying arrives; compare normal and raw outputs at the same draw before changing shader math. PC Vulkan `llvmpipe` only; no Switch/Deko3D validation.
- Added a keyed 7ABD PS diagnostic mode field to the SPIR-V modification and bumped its version to 13, so raw-varying, fetch0, and legacy passthrough variants cannot alias the same translation/pipeline cache key. A fresh keyed fetch0 run logged the expected marker and produced a full-white 7ABD attachment, confirming that the texture fetch result is white and can be written by the target path. A default-mode short run reached the 7ABD quad, but did not capture a matching `00A2` sample in the same run, so no normal-output attachment value was obtained. `ldd -r` reported no undefined symbols and `git diff --check` passed. The regular PS multiply/output remains unverified as the black-producing stage; do not claim a production rendering fix.
- Corrected the attachment probe gate so the 7ABD sample can be captured independently when submission diagnostics are enabled; the prior gate required a `00A2` attachment sample, which was not armed in the observed run even though a `00A2` guest-memory source probe appeared. A fresh 45-second default-mode run then captured normal 7ABD sample 1: RGB/A mean `18.67/19.22/19.43/220.55`, RGB nonzero 100%. This is close to the raw varying output (`17.86/18.25/18.32/222.21`), while fetch0 passthrough is full white. Therefore the regular guest `mul oC0, r0, r1` and RT write do not zero the interpolated color in this draw. Earlier all-black sample1 readings came from invalid/overridden/cache-aliased diagnostic runs and must not be used as evidence for a translator failure. The black/dim whole-frame cause remains unresolved elsewhere in the title's render/composite sequence; no production visual fix has been made.
- A corrected four-vertex input probe found the prior diagnostic also used the wrong color stride and applied an extra byte swap. Guest shared-memory dwords for the quad's color attribute are `0x0000006A` after host load, and the descriptor reports 8in32. The generic endian swap therefore puts `0x6A` in the high byte; `FMT_8_8_8_8` extraction plus the two `zyxw` swizzles leaves RGB zero and only alpha. A targeted A/B that skipped the swap for VS `293D274AEC050690`, RGBA8 offset 3, raised the normal 7ABD attachment RGB mean from about `19` to `130`; its same scripted-run screenshot exposed faint room contents beneath the radial overlay. Promoted this fix only for that exact shader/attribute fetch: retain the normal endian mode except map runtime 8in32 to no swap. A new default-mode run logged `[ROTTR 7ABD fix]`, reproduced attachment means `129.70/131.03/132.32/236.42`, and completed without shader/pipeline errors. The final presenter PNG remains dominated by the radial gray background with only faint scene details, so this is one confirmed intermediate-pass correction, not completion of the rendering repair. PC Vulkan `llvmpipe` only; no Switch/Deko3D validation.
- The gamma target at EDRAM base `0x2D0` has an early full-resolution writer PS `9C1E08B0A3E866BC` with all color channels enabled. Guest c136 is NaN on the draw; the shader adds c136 to RGB. Added a default-off upload override to zero this register for that PS, but after the first 16 full-screen writers the sampled 2D0 attachment remained essentially zero (0.03% RGB bytes nonzero). A separate forced-magenta PS A/B also touched only about 0.05% of attachment pixels. Thus NaN c136 is a real invalid input but not sufficient to explain the missing scene. Depth/cull bypass plus magenta gave the same sparse result. The current evidence points earlier in the VS position/vertex-index/raster coverage path or at the host representation of this gamma target; no more broad PS color changes are justified until writer coverage and actual clip positions are measured. The 7ABD RGBA8 fetch correction improves its overlay but does not restore the full frame.
- Further 9C1E input tracing shows the full-screen draw is indexed DMA (`primitive=QUAD_LIST` equivalent in the scene helper, 300 indices, guest base `0x1D0F02A0`, 16-bit indices, endian 8in16) with early indices `1/3/5/3/5/2/2/5/4/5/1/4/4/1/0/7`; fetch95 begins at `0x1D0F0080`, has size 136 dwords, stride 2, and the indices address in-range vertices. At writer 512, the 2D0 target was still entirely zero (writer was PS `1C655...`). This makes a simple out-of-range index explanation unlikely, but actual clip-space positions and later scene writers still need capture. The correct `vulkan_disable_gamma_rt_cull_diagnostic` was also tested with forced magenta; coverage stayed about 0.16%, so raster face culling alone is not the cause. A blend bypass pipeline was confirmed (`src=ONE,dst=ZERO`) but an early 2D0 sample remained zero. No new production fix is claimed from these tests.
- Added 9C1E indexed position input and VS constant-map probes. The static map is valid and compact (`c0..c3` at packed indices 0..3, `c11` at 4; total float count 7), so a cbuffer packing shift is not indicated. For the first indices, endian-decoded `FMT_16_16` inputs are approximately (-2143,-14950), (-7780,-16093), (-5096,-15838), while c0..c3 contain translations around 9.7k, -11.5k, 24.6k and c11=(0,0,0,1). Hand evaluation gives large homogeneous coordinates but ratios around x/w=0.4, y/w=-0.4, z/w≈1 for the first vertex, so the earlier “outside clip space” suspicion was incorrect. SPIR-V preserves the guest swizzles and MAD sequence. The low observed pixel coverage remains unexplained; no production position fix is justified.
- Exported the live 9C1E VS SPIR-V (`out/pc_runs/rottr_9c1e_vs_translated.spv`) and confirmed it matches the guest sequence structurally: signed 16-bit extraction, r0.yx fetch swizzle, c11 transform, c2/c3 then c1 and c0 MADs, and final xzyw position swizzle. No obvious translator operand-swizzle mismatch was found. A probe for full-resolution host draws to EDRAM base 0 found none before the capture point, despite repeated resolve diagnostics copying from base 0 to guest texture page 1D5A0. This suggests the next useful checkpoint is the EDRAM contents immediately before those resolve copies, plus actual host clip positions. It remains undetermined whether base 0 is intentionally clear/menu content or whether the render sequence misses the scene pass.
- Correction: `RB_COPY_CONTROL.copy_src_select=4` makes the resolve to guest `1D5A0000` a depth resolve, not the main scene color resolve. The EDRAM owner map points to depth target key base `2D0`, pitch 16, 2x MSAA, and a raw post-dump EDRAM snapshot of the requested base-0 span was all zero. Do not use the near-uniform `1D5A0` texture as evidence about scene color; follow color resolves (`copy_src_select=0`) and their actual owners instead.
- Fixed the Vulkan diagnostic owner probe to accept the live 1x color owner at base `0x2D0` (`resource_format=1`) and to skip the premature base-0 snapshot allocation. A foreground run then captured the actual gamma target twice (dumps 90 and 93): both the 1280x720 host image and matching EDRAM span were exactly zero, including the center pixel. The same run's 7ABD target at base `0x388` remained fully colored (RGB means about 129/131/132). This localizes the missing scene color to the 9C1E/full-scene writer coverage or earlier draw path, before resolve/present; no production shader change is justified yet.
- Added per-writer raw mode/color-control/blend logging for 2D0 and verified it in a fresh staged PC run. The full-scene 9C1E draws use `RB_DEPTHCONTROL=0x00700272`: Z test enabled with compare ALWAYS and Z writes disabled, so ordinary depth rejection is not a plausible cause. They have full color masks, 1280x720 viewport, alpha test disabled (`RB_COLORCONTROL=0x87000006`), and no face culling bits in `PA_SU_SC_MODE_CNTL=0x18000`. The depth-enabled earlier state `0x00700772` also uses ALWAYS with writes disabled. This rules out the suspected depth compare/cull/alpha-test state; vertex clip positions or rasterization/target synchronization remain to isolate. The build succeeded, plugin staged, and `git diff --check` passes; PC Vulkan `llvmpipe` only.
- Added a bounded read-only CPU clip-space estimate for the first 16 9C1E draws writing base `0x2D0`. Each processed draw has all indexed vertices finite and inside the D3D clip volume, but its bounds are tiny (for example writers 1-2 cover only x≈0.38–0.43, y≈-0.52–-0.42 in NDC; 138-index draws are narrower still). This corrects the assumption that these particular 9C1E batches should fill the whole target. The run's target remains zero, so the next step is to identify which draw/shader is supposed to populate the scene-sized region and trace that target's actual writer/owner, rather than alter 9C1E clip or depth state. Build and `git diff --check` pass; PC Vulkan `llvmpipe` only.
- Extended the bounded 2D0 writer census to 256 draws and logged scissor state. It reached 256 and showed only five shader pairs: 9C1E/6B575, 9C1E/2D259, A4A9/9745, 1C655/69CB, and 85CB/B008. Every draw has a full 1280x720 scissor, but this does not imply full vertex coverage. The 69CB/1C655 geometry uses 56-60 sequential vertices with a 3x32-bit float position at stride 6 dwords; evaluating the exact guest MAD/swizzle sequence for the first batch gives NDC x=-0.103..0.186, y=0.956..1.006, z≈1 (36/56 inside D3D clip). It is a narrow top-edge element, not the room background. The 2D0 gamma-format host image remains zero at dumps 90/93. Separately, 7ABD's fetch0 is a 1x1 repeated `0x32` texture and its corrected base-388 attachment shows the radial overlay plus faint room detail; this confirms 2D0 is not the scene-sized source to repair next. The target owner and downstream composite feeding 7ABD remain the active trace.
- Corrected the attachment capture collision and obtained a true same-draw-order pair on base `0x388`: sample 2 immediately before the first 7ABD draw and sample 1 immediately after it. Both captures report exactly the same aggregate means and center pixel (RGB/A `129.68/131.06/132.32/236.36`, center `70/71/73/EA`); a pixelwise comparison of the captures differs by at most 2 code values (quantization/order noise). The radial field and faint room detail are therefore already present before 7ABD runs. Its 1x1 fetch and vertex-color blend are not the stage introducing the visible radial overlay. Removed obsolete base-0/base-2D0 sample-2 captures so they cannot steal this paired slot. PC Vulkan `llvmpipe`; no Switch runtime validation.

## AE648 gamma/depth pass follow-up (2026-12-11)

- Exported the AE648 (`AE64850956DCD7B5`) guest ucode, translated SPIR-V, and readable guest disassembly to `out/pc_runs/rottr_ae648.{ucode.bin,ucode.txt}` and `rottr_ae648_translated.spv`. The guest program fetches `tf0` at `r0.yz`, uses the fetched `.x` value in a radial/depth transform, then samples the 256-entry `tf3` LUT once per output channel and writes RGB. The translated SPIR-V follows that flow and derives coordinates from `gl_FragCoord`; no obvious coordinate swizzle divergence is apparent from static inspection.
- Logged the live constants used by the shader: `c132=(0.03125,1,1,1)`, `c254=(1,0,0,0)`, and `c255=(0.299,0.587,0.114,0)`. These are plausible scale/offset and standard luminance weights, with no anomalous NaNs or zero reciprocal input.
- Added a nonzero-gated half-float untile probe at the actual AE648 `tf0` binding stage. In a fresh `pc_user_late_start` run, the depth resolve (`copy_src_select=4`) repeatedly copied from EDRAM base 0 into `1D5A0000`, and the texture binding still found the entire guest page zero (`base_nz=0`, `base_xor=0`); consequently the half-float grid correctly did not emit. This confirms that the current repro reaches AE648 with an empty depth source. Earlier captures with nonzero page data came from a different run/state and need to be reproduced before attributing their image to a stale texture-cache entry. The scene-color override experiment remains inconclusive as a repair and is not promoted.
- Added a default-off A/B that skips AE648 only while all dwords in its tf0 page are zero. It removed the radial LUT field and exposed the underlying room collage in the 20-second capture, but by 82 seconds the scene had faded almost to black. Thus skipping the pass is not a stable fix; the depth producer/source and the later dark fade still require diagnosis. The experiment remains opt-in.
- The diagnostic build completed and the PC run reached AE648. This does not establish a rendering fix; PC Vulkan/llvmpipe remains the only validation target.
- Captured AE648 `tf3`'s 256 one-byte LUT entries to `out/pc_runs/rottr_ae648_tf3_lut_20261214.txt`. Its four interleaved 64-entry curves are each monotonic and rise from 34/28/21/4 to 255/254/254/253, so the LUT is not a flat or zero table. It raises low input values and is unlikely to explain why the underlying room remains dark when AE648 is skipped. Keep tracing the upstream room color/exposure path; no LUT replacement is justified.
- Extended the draw census with raw `RB_DEPTH_INFO` and a bounded 1280x720 depth-base-0 Z-write probe. In the room repro, the full-screen color draws writing guest color base `0x2D0` use `RB_DEPTH_INFO=0x00010000` (depth base 0) but their depth-control values have Z writes disabled; the separate enabled-Z-write probe produced no records at viewport >=640x360. The resolve therefore samples a depth page with no observed scene Z producer in this repro. This narrows the issue to missing/incorrect depth production or the game's expectation for an unpopulated depth source, and does not establish that skipping AE648 is correct.
- Replaced fragile draw-number checkpoints with PS-hash checkpoints for AE648, A8A5B1A4BD84B33F, B147A4025BBF2033, and BFB0155E0F96EC1E. In a matched PC run the base-0x388 attachment mean changes from about `113/111/110` after AE648 to `191/190/188` after A8A5, remains there through B147, then falls to `68/69/71` after BFB0155E. This confirms BFB0155E is a strong dimming stage for that frame.
- A default-off BFB0155E skip A/B captures the attachment after `render_target_cache_->Update` and before the draw. It avoids the ~68-gray output and leaves the brighter intermediate room collage, but the final screen remains washed out. Skipping AE648 and BFB0155E together still produces a very dark 61-second screenshot, so neither pass is the only cause and neither skip is a complete fix.
- Initial BFB0155E constant log was from the wrong VS bank and is superseded below. The correct PS constant bank shows `c132.w=0.13`, `c133.w≈0.79`, `c134=(0,2.5,0.5,1)`, `c137=(0,25,1,1)`, `c138=(20,11.25,0.109375,0.59375)`, and `c255=(0.015625,0.5,0.96875,1)`; fetch mask is `0xD` (tf0/tf2/tf3). tf0 is the empty 1280x720 page `1D5A0`; tf2 is a populated 128x128 DXT1 texture; tf3 is a 32x32x32 RGBA8 3D LUT.
- Dumped the tf3 raw guest page and decoded it with the same `GetTiledOffset3D` address formula used by the generated Vulkan 32bpb texture-load compute shader. The decoder addresses all 32,768 voxels through byte offset `0x1FFFC`, but all 534 nonzero dwords in the 133,248-byte guest base range lie in the trailing padding after that offset (`0x20000..0x2087F`). Thus the effective 3D LUT texels are all zero in this run, despite nonzero padding bytes. This points to missing/misaddressed guest LUT contents; it does not prove a Vulkan 3D untile bug. Raw data is in `out/pc_runs/rottr_bfb0155e_tf3_3d_lut_raw_20261214.bin` and the zero decoded volume in `rottr_bfb0155e_tf3_3d_lut_20261214.rgba`.
- Correction: the 32³ LUT guest base changes between runs (`1D125` in one, `1CC75` in a later run). The first memory watcher was incorrectly pinned to `1D125`, so its lack of invalidation events says nothing about the later page or the general LUT lifecycle. It is now keyed on the 32³ RGBA8 3D texture description and logs the live page from each invalidation. The sparse LUT decoding result was confirmed in separate runs, but tracing its writer remains open. PC Vulkan/llvmpipe only.
- Dynamic LUT write and reload tracing confirms the initial sparse page is later rewritten. For example, page `1CC58` rose from 532 nonzero dwords / 0 effective voxels on its first BFB0155E load to 32,962 nonzero dwords / 32,418 effective voxels after a CPU invalidation; repeated later BFB0155E texture loads observe many populated 3D LUT pages. Thus the blank early LUT is a startup/content initialization phase, not permanent padding-only data or a Vulkan 3D untile failure.
- Added a default-off capture that waits for a nonzero effective texel in the live 3D LUT before capturing BFB0155E output, including draws after the original 2,048-writer log window. In a full, no-pass-skips run, same-frame base-0x388 samples were about `191.50/189.79/188.11` before BFB0155E and `69.05/70.07/71.14` after its first valid-LUT draw (page `1CC7E`, 9,206 effective voxels). The darkening therefore persists with populated LUT input. The LUT's startup emptiness is real but not the sole cause; next investigate BFB0155E's source tf0/depth values and ALU/constant semantics against a valid guest reference.
- Corrected the BFB0155E constant probe to read PS constants (register bank `c256+`), not VS constants. Live values include `c8=(0.000390625,0.00069444446,0.00078125,0.0013888889)`, `c132.w=0.13`, `c133.w≈0.79`, `c134=(0,2.5,0.5,1)`, `c137=(0,25,1,1)`, `c138=(20,11.25,0.109375,0.59375)`, and `c255=(0.015625,0.5,0.96875,1)`; no obvious uninitialized values are present.
- Added default-off BFB0155E tf0 scene-color override to test whether the shader expects color in place of its empty page. On this run page `1F6B0` was also empty, and the resulting attachment was nearly black (mean RGB about `10/11/10`), so this override is invalid and not a fix. The earlier AE648 override from a different run is not evidence about BFB0155E semantics.
- Corrected the BFB0155E register-probe experiment: the first r0 run also enabled the pass-skip diagnostic, so its readback was invalid for shader-stage analysis. Repeated with skipping off and the populated-LUT gate on. In the matched frame, r3 readback is bright (mean RGB `216.47/215.66/214.92`), r0 after `tfetch3D` is also bright (`232.42/237.12/242.07`), while the normal pass output remains about `69/70/71`. Probe outputs force alpha to 1, so these numbers localize the RGB change to the tail after `tfetch3D` but do not yet distinguish final guest ALU from output/blend behavior. r1/r2 probes read black and r4 reads `17/17/17`; the r1/r2 values are not yet reconciled with the disassembly. Next verify output-register capture timing and the translated semantics for guest instructions 21-24 before changing the shader translator. PC Vulkan/llvmpipe only.
- Further inspection corrected the stage localization: sample index 6 is queued immediately after the BFB0155E draw, and a diagnostic value of 5 (which intentionally leaves the guest output unchanged) still reads `67.87/69.51/71.02`. Therefore the low RGB is already the shader's final `oC0`; export conversion/blending is not introducing the drop. The existing r0/r3 overrides execute when guest color writes are stored and are not a reliable snapshot of each register after the program's full tail. The next useful probe must capture registers after instruction 24 or emit the intermediate final expression directly. An attempted temporary post-export register hook did not appear in logs and has been removed; no production behavior change was retained.
- Static tail-ALU expansion: instruction 22 computes `r1 = r2.y * r1 + c132`; with the logged constants `c132.rgb=c133.rgb=0` and `c132.w=0.13`, `c133.w≈0.79`, instruction 23 sets `r2.rgb = r1.rgb-r0.rgb`, and instruction 24 emits `oC0.rgb = r0.rgb + r2.rgb*r1.w`. Thus the final RGB is explicitly scaled by `1-r1.w` (for this constant set, `r1.w = r2.y*0.66 + 0.13`). This makes the dark final output consistent with the guest program's own last blend-like expression; it does not yet prove the register/texture values entering that expression are correct. Next compare these final intermediates and output against a known-good Xbox 360 capture/reference before adjusting semantics.
- Added a default-off diagnostic-only probe for the selected BFB0155E register's w component. It replicates that scalar to RGB, allowing the tail blend weight to be measured without interpreting the packed alpha channel. The probe is keyed in the shader modification cache and the translator version was incremented to 15; the normal path is unchanged.
- Ran the new register-w diagnostic. r1.w and r2.w probes both produced zero RGB in the captured target, but the diagnostic is attached to the guest color-store path whose write mask is RGB-only; the target's alpha remains from the preceding oC0.w write. This means the result cannot yet be treated as a trustworthy scalar snapshot of the tail weight. The probe remains default-off and no rendering behavior was changed.
- The w-component probe was attempted but the runtime cvar did not activate in the PC runner (the expected replication log was absent), so it was removed rather than retaining an unverified diagnostic path. Existing register probes and all production rendering behavior remain unchanged.
- The first enum-based r1.w run exposed a cache-key gate: pipeline_cache still converted values above 4 to disabled, so no final-r1.w log appeared. Extended that gate to accept diagnostic value 5; build and rerun are required before interpreting the probe.
- Corrected the enum probe gate in both pipeline-cache and translator paths so diagnostic value 5 can reach the final-r1.w branch. The first rerun used a CRLF-converted generated script and exited before a valid capture; no image result is being interpreted yet.
- After staging the rebuilt plugin into `app/out/pc-linux` (the runner had been loading a stale copy), the enum-5 probe finally executed. Final `r1.w` replicated to RGB reads mean `179.96/179.96/179.96`; normal output is `67.87/69.51/71.02`. This exactly matches the tail expression: LUT `r0` is about 232, `r1.rgb` is zero, and `r1.w≈0.706`, giving `r0*(1-r1.w)≈68`. The darkening is therefore mathematically produced by guest instruction 24 with the live constants; no Vulkan export bug is involved. A production change would require evidence that the live `c132/c133` or weight is wrong for this game state, so none was applied.
- The enum-5 probe is now validated after staging the rebuilt plugin: final r1.w is approximately 0.706 (RGB readback 179.96), and the normal output is approximately 68, exactly matching the guest tail formula. Updated build_rottr_diagnostic.sh to copy the rebuilt SDK plugin into app/out/pc-linux automatically, preventing stale-plugin diagnostic runs.
- A fresh constants-only run with the rebuilt plugin and BFB skip enabled confirms the live PS bank exactly: c132=(0,0,0,0.13), c133=(0,0,0,0.78999996), c134=(0,2.5,0.5,1), c137=(0,25,1,1), c138=(20,11.25,0.109375,0.59375), c255=(0.015625,0.5,0.96875,1). The fetch descriptors are valid tf0/tf2/tf3. This rules out the earlier VS-bank mix-up and makes the observed r1.w≈0.706 / final RGB≈68 reproducible from live guest state. No production override is justified.
- The latest constants-only run and staged-plugin r1.w probe make the remaining uncertainty explicit: the final weight is derived from tf0-driven ALU before the 3D LUT, while c132/c133 RGB are genuinely zero. A safe fix now requires a guest/reference frame showing that this fade weight should differ; forcing a brighter result would override the game's color-grading behavior. No further Vulkan-side change is justified without that reference.
- Compared same-run pixels across the normal BFB output, diagnostic r0 (3D LUT output), and diagnostic final r1.w. Reconstructing `r0 * (1-r1.w)` matches the normal attachment with mean absolute error 0.35 code values (sampling every other pixel); comparing r0 directly has MAE 167.8. This independently validates the tail ALU and shows its spatially varying mask is applied as guest code specifies.
- Added a one-shot, diagnostics-gated dump of BFB0155E tf0 page `1D5A0`. It is sourced by depth resolves (`copy_src_select=4`, EDRAM base 0, destination format `k_24_8_FLOAT`) and, when untiled as the fetch's RGBA8 format, is near-white (RGB mean about `244/244/245`, range `R 241-252, G 240-255, B 239-255`). Earlier draw census found no matching large Z-writing scene draws in this repro. This points upstream to the depth page/producer as the actionable investigation; BFB's darkening formula itself matches guest microcode. The source dump is gated by Vulkan submission diagnostics and writes once per process.
- Visual review also shows the base-0x388 attachment is already a washed-out room collage before BFB0155E; r0 alone is nearly white, and the final 7ABD stage adds the radial spotlight appearance. Thus fixing BFB's weight alone cannot restore the scene. Continue by tracing why the depth resolve at `1D5A0` contains only far-plane-like values and why the earlier color image is already washed out. PC Vulkan/llvmpipe only.
- The extended 130-second input-script run crossed the scripted START presses at 95 and 105 seconds and the subsequent A presses, yet continued to show the same 1D5A0 depth-resolve source and BFB0155E full-screen draws; the captured post-7ABD image remains a gray room with a radial spotlight. This is not limited to the first 40-second startup window. Still no safe production fix: the upstream color target is already washed out before BFB, while the depth input is near far-plane values and no corresponding Z-writing scene producer has been observed.
- Fixed the resolve diagnostic's source metadata selection: depth resolves were previously logged from the zero-initialized color-source struct, incorrectly showing color base/format/MSAA as zero. Rebuilt and reran; the corrected record for `1D5A0000` reports `src_select=4`, true depth source base `000`, tiles `000+16x45`, pitch 16, 1x samples, depth format 1 (`D24FS8`), and destination texture format 23 (`D24_8_FLOAT`). Thus the actual source is indeed depth EDRAM base 0; the prior base-0 conclusion is now independently confirmed by the corrected resolve record, not by the old mis-sourced fields.
- The latest trace shows repeated full-screen resolves from this same depth source and subsequent BFB tf0 reads. The page untiled as the BFB fetch format remains near-white. This is consistent with far-plane depth / missing Z writes; it is not evidence of an incorrect shader blend formula.
- Correction to the depth-source interpretation: the latest 130-second run logs 128 depth-base-0 draws at 1024x1024 with Z writes enabled and compare function `GREATER` (for example VS `3AC42E951A035F69`, PS `54F3D34D6CA6E309`). The earlier “no Z producer” statement was an artifact of a probe that only bounded a smaller/different viewport range. `GREATER` is consistent with reverse-Z, so a near-white RGBA visualization cannot be called far-plane without decoding D24FS8 correctly. The resolve output is D24FS8/D24_8_FLOAT bytes later sampled with a guest RGBA8 descriptor; its channel view alone is not a semantic depth visualization.
- Added a one-shot raw untiled tf0 byte dump plus representative 32-bit words, gated by Vulkan submission diagnostics, to decode the actual D24FS8 payload next. No production rendering behavior changed.
- Major correction after reading the guest D24FS8 encoding and the actual depth writers: `0x1D5A0` is not an RGBA scene-color page and its raw bytes cannot be judged by their RGB appearance. Decoding the low 24 bits as the Xenos 20e4 float depth yields a structured room-depth image (range about 0.388–1.183, mean 0.524), visually aligned with the room geometry. The run also confirms 1024x1024 Z-writing geometry passes with `GREATER` depth compare. Thus the source depth is meaningful, and the earlier near-white/far-plane and “no Z producer” hypotheses are rejected. The correct next issue is why the final scene color remains washed out despite plausible depth and why the title/menu flow does not progress beyond the radial room in this software runtime.
- Raw tf0 words now show low-24-bit D24FS8 depth values around `0xDFDEDE`, while the high byte is a separate stencil field. Decoding the low 24 bits with the translator's 20e4 conversion produces a structured depth preview matching the room layout, not a flat far plane. The main depth writer uses VS `3AC42E951A035F69` / PS `54F3D34D6CA6E309`, Z writes enabled and `GREATER`; live VS c0-c3/c11 and PS c100/c101 values are finite. This makes reverse-Z with meaningful room geometry plausible. Therefore there is no evidence of an empty or uninitialized depth source. The persistent visual defect is now localized upstream/downstream elsewhere in scene color composition; no BFB/depth rewrite is justified from this evidence.
- The targeted depth-writer shader export confirms the live pipeline is ordinary guest geometry, not a resolve-only clear: VS `3AC42E951A035F69` fetches 16-bit positions and packed normals, applies c11 and c0-c3 transforms, writes depth from the transformed position, and outputs UVs. PS `54F3D34D6CA6E309` samples tf0 and writes a scalar color; depth/stencil state is Z enabled, Z write enabled, `GREATER`, stencil disabled. Live transform constants are finite and nonzero, PS c100=(1,1,1,1), c101=(1,1,0,0), and tf0 points at a valid texture. The depth map's structured geometry and these guest writes confirm a real scene depth pass.
- Corrected earlier notes that attributed the pale scene solely to missing depth writes. The depth pass exists and its source is meaningful; the remaining visual mismatch is in the color/composite pipeline, while BFB0155E follows its guest depth-driven mask formula. Further work should compare color-source/output stages against a known-good title frame before introducing a brightness override.
- C710 shader export confirms PS `C710E56E2C17AB6D` samples its scene-color input from tf29/page `1F6B0`, plus two DXT lighting textures (tf1/tf2). Runtime constants include c75=(0.45,0.45,0.45,0.45), c100=(0,0,0,1), c101=(0,0,0,1), c102=(4,4,4,20), c103=(1,1,1,1), c104=(0,1,0,0), c255=(1,0,0.01,0.03); all relevant descriptors are valid.
- A default-off C710 c75=1 A/B was verified at the upload point. It changed the later base-0x388 sample after A8A5 from prior ~191/190/188 to ~194/191/188 (small), and the BFB output remained ~68/70/71. Thus the scalar c75 multiplier is not the main cause of the washed-out/dim composition and is not promoted. The override is off by default; build, plugin staging and diff check pass.
- The producer of C710's tf29 page is now identified: resolve diagnostics show `copy_src_select=0`, source EDRAM base `0x388`, and destination `1F6B0000` (`640x360`, destination format 6) immediately before C710 samples page `1F6B0`. This is a color resolve, separate from the D24FS8 depth resolve at `1D5A0`. The C710 source page's low RGB means (`~37/53/65` in the dark phase, later near-white transitional samples) therefore reflect the preceding 0x388 color target/resolve state. The next investigation should compare the 0x388 owner writes and resolve conversion before C710; BFB is downstream and its formula is already validated.
- Added live C710 shader/constant/fetch dumps and corrected the texture untile probe labels so `1F6B0` is no longer misreported as a 00A2 source. Diagnostics remain default-off; no production behavior changed.
- Began a focused C710 attachment checkpoint: C710's first 0x388 write now queues diagnostic sample slot 6 before later BFB writes, so the same run can compare the pre-BFB scene-lighting result with the usual post-BFB slot (the later BFB capture is suppressed by the readback mask). This is diagnostic-only and default-gated by `vulkan_submission_diagnostics`.
- The long checkpoint run reached the complete chain in one submission stream. The first C710 0x388 write is writer 38 and queues a readback; subsequent C710 writers occur before AE648 (writer 727), A8A5 (728), B147 (729), and BFB (730). Existing captures show the 0x388 mean stepping from roughly 11 at the early C710 result, to 113 after AE648, 191 after A8A5, unchanged after B147, then 68 after BFB. The BFB result matches its guest tail formula, so the darkening is not a Vulkan export or resolve artifact.
- Added a resolve checkpoint for destination page `1F6B0`. The live color path repeatedly resolves `src_select=0` from EDRAM base `0x388`, format `k_8_8_8_8`, into `1F6B0000` format 6 at 640x360. The same destination is also reused by separate format-2/base-`0x658` resolves for another target size; the C710 texture binding itself consistently sees the expected 1280x720 page from base `1F6B0`. This confirms the relevant C710 source is the 0x388 color resolve and keeps the remaining investigation on the earlier 0x388 producers/resolve ordering.
- A fresh C710-first A/B replaced `c75=(0.45,0.45,0.45,0.45)` with ones before the first C710 write. The same slot-6 attachment changed only from about `10.12/6.75/3.33` to `12.21/8.78/5.06`, confirming c75 is not the cause of the near-black first C710 result. The override remains diagnostic-only and disabled by default.
- Added a default-off C710 output-register diagnostic with a keyed translator variant. A first run for `r0` successfully produced the modified pipeline and read back the same near-black attachment (`10.02/6.66/3.25`), so the output-register hook is active. The remaining `r1`–`r5` runs are prepared to identify which C710 intermediate first becomes dark; no production behavior is changed.
- Completed the C710 register sweep. Same-stage readbacks were: `r0=10.02/6.66/3.25`, `r1=14.14/10.91/7.67`, `r2=10.41/6.97/3.45`, `r3=14.14/10.91/7.67`, `r4=14.14/10.91/7.67`, `r5=12.39/8.92/5.08`. All intermediates are already low, with no single tail ALU register collapsing a bright input. Combined with the valid `1F6B0` binding and the earlier resolve checkpoints, this localizes the first C710-stage dark state to the sampled scene/lighting data or its preceding 0x388 producer, rather than a final output-store or BFB issue. The diagnostic cvar remains off by default.
- Correction: those whole-attachment C710 register means are heavily diluted by black pixels that the first C710 draw does not cover, so they cannot establish that the sampled scene is uniformly dark. The `r3` diagnostic image shows the first draw writes a compact central Russia map; its low global mean reflects sparse geometry. Added a C710-fetch-keyed `tf29` snapshot at descriptor binding (rather than the earlier generic resident-load hook, which missed the cached texture). It captures the actual guest `1F6B0` input for C710: mean RGB `34.43/50.50/62.69`, center `21/33/47`, with a structured room image and valid texture binding (pitch 40, endian 2). This data is dark overall but nonzero and coherent. The next analysis must compare only the actual covered draw region or later composite stages; do not infer a C710 math defect from full-attachment means.
- Compared stage images in the same `r3` diagnostic coverage mask (75,646 pixels, bbox x=21..1256/y=11..534). Means in that mask are about `113/112/111` after AE648, `190/189/188` after A8A5, unchanged after B147, and `184/145/104` after the BFB writer checkpoint; full-target means vary strongly because these stage captures have different untouched/clear areas. The C710 r3 pixel image is exactly identical in paired c75=0.45 and c75=1 runs, so that register-only image is not a valid c75 A/B measurement; the earlier post-A8A5 whole-image A/B (small change) remains the usable c75 evidence. No color correction should be inferred from comparing unrelated full-frame means.
- Found and fixed a diagnostic slot collision: once C710 was assigned attachment slot 6, BFB still requested slot 6, so the BFB readback was silently skipped in those later combined runs. Expanded the diagnostic readback to eight slots and assigned BFB slot 7. A fresh run confirms both checkpoints are captured in one frame. Added BFB diagnostic mode 6, preserving the guest RGB output while writing final `r1.w` into alpha; the readback now saves a companion alpha grayscale image. The same-frame BFB result is RGB `67.87/69.51/71.02`, weight mean `179.96` (`r1.w=0.7057`), and the guest RGB attachment is fully covered. Same-frame depth input decodes to mean `0.5241`, range `0.3883..1.1831`; weight-depth Pearson correlation is only `0.1785`, consistent with the guest shader also mixing screen-space terms. Reconstructing the pre-weight RGB by dividing by `1-r1.w` gives `230.75/236.26/241.22`, matching the earlier bright LUT-stage observation. This confirms the BFB low output follows its guest blend formula with this live depth/mask input; it still does not establish whether that mask matches a known-good Xbox frame.
- The same-frame weight map is uniform at about `0.788` through the top 400 rows, then falls toward `0.45` near the bottom; its correlation with normalized screen Y is `-0.607` and with X is effectively zero. The decoded depth image retains detailed room geometry, while the BFB weight is a smooth vertical/spatial field. The shader's disassembly explicitly uses both interpolator coordinates and tf0 channels to build this weight. This looks consistent with the guest's screen-space spotlight/color-grade operation and does not point to a bad depth resolve or UV flip. Keep the cvar disabled and do not promote a brightness override without a known-good reference.
- Started a default-off BFB input-coordinate probe. The first register-enum variant was incorrectly encoded as an output register (7 is the disabled sentinel), then replaced with a dedicated boolean/cache-key bit and forced interpolator-0 declaration. Pipeline logs confirm that the diagnostic variant reaches BFB, but the fragment-store/FSI output override still does not execute: the companion marker at the color store/FSI epilogue is absent and captured RGB/alpha remain the normal BFB output. These runs are invalid for coordinate analysis and must not be treated as probe images. The extra diagnostic-only path is isolated behind its cvar; normal rendering remains unchanged. Next, hook the value at the FSI color export/EDRAM pack point (in `spirv_translator_rb.cpp`) rather than the ordinary guest color-store callback.
- Extended the probe into the FSI color export loop and forced interpolator 0 into the pixel interpolator mask. The cache-key marker confirms the variant is active, but neither the ordinary store marker nor the FSI export marker appears in the runtime log, and the slot-7 image remains the prior normal BFB capture. This indicates the current BFB draw path exits before the instrumented color export block (or uses a separate translated path); the coordinate probe remains invalid. No rendering behavior is changed because the entire path is guarded by the default-off cvar.
- Disassembled the translated BFB variant after forcing interpolator 0 into the mask. SPIR-V contains `xe_in_interpolator_0` at location 0 and multiple stores of it into `xe_out_fragment_data_0`, proving the variant is translated with the input and diagnostic stores. The runtime checkpoint still did not produce a fresh slot-7 image or the export marker, so the remaining issue is diagnostic readback/variant execution timing rather than absence of the input variable in translation. Keep this probe disabled and do not interpret its stale image.
- Correction: the current end-to-end diagnostic now runs at the FSI color export point and uses a FragCoord control before swapping to interpolator 0. The FragCoord control produced full-coverage normalized X/Y gradients in slot 7, proving FSI export and same-frame readback work. The interpolator measurement initially read all zero because the PS-only diagnostic forced input location 0 but did not force the matching VS output location. Updating the VS modification for the BFB pair to emit interpolator 0 resolved this. The actual same-frame interpolator map is now full-screen X/Y gradients (means `0.4996/0.4993`, center G≈`0.502`), with alpha carrying final BFB `r1.w` (mean `0.7057`). This confirms the guest coordinate input is correctly linked and normalized; the earlier zero image was an interface mismatch introduced by the diagnostic itself, not a production shader bug.
- Compared the same-frame BFB weight alpha with the guest interpolator Y channel: Pearson correlation is `-0.6073`, while correlation with X is effectively zero (`0.000004`). The weight remains `0.7882` through Y≈0.54, then decreases toward `0.445` at the bottom. This matches the BFB guest program's explicit use of `sqrt(abs(interpolator.y))` and depth samples in its radial/mask calculation. The screen coordinate orientation is not flipped, and the captured BFB weight is consistent with the guest equation. No production change is justified without a known-good Xbox 360 output demonstrating a different grade.
- Added a control-run check after the interpolator fix: the diagnostic screenshot at 81–91 seconds is the synthetic XY gradient by design and is not a game frame. A separate baseline run with the BFB diagnostic disabled produced the expected normal outputs: black startup at 10–20 seconds, the dark radial room screen around 81–101 seconds, and a gray scene with a centered black panel at 142 seconds. This confirms the user-visible gray/black sequence occurs with diagnostic overrides off; it still needs comparison against a known-good original-game capture before calling the BFB grade incorrect. The current valid same-frame weight data confirms the guest's vertical mask behavior; no safe color override has been identified.
- Correction: `RB_BLENDCONTROL=0x01010101` decodes as source=ONE, destination=ONE, operation=ADD for both color and alpha, so A8A5 is an additive pass; the previous “direct overwrite” interpretation was wrong. Its guest shader contributes `r0*c132.x`, with `c132.x=0.40577`, on top of the prior attachment. The pass's brightening is therefore partly required by guest blend state, and shader output alone cannot be compared to the final attachment value.
- Fixed the A8A5 tf0 snapshot gate to match the live binding (page `1D690`, 320x180, `k_11_11_10`, pitch 10, endian 2). Raw-page field interpretation alone did not account for the guest fetch swizzle or blend stage; see the same-bind Vulkan-image readback below.
- Logged the A8A5 tf0 host representation: `VK_FORMAT_R16G16B16A16_UNORM` with load shader `R10G11B11ToRGBA16` and host swizzle `RGBB`. A later actual image readback below confirms the converted texels agree with the endian-corrected guest-page values.
- The generated loader and texture binding use Xenos format 17 (`11_11_10`) with the dedicated R10G11B11-to-RGBA16 UNORM conversion. This analysis was superseded by the actual loaded-image capture below; the prior apparent disagreement came from comparing mixed blend stages and reads from different runs.
- Captured A8A5's actual SPIR-V and confirmed the guest path computes `r0*c132.x`. Although the guest target format enum is `k_8_8_8_8_GAMMA`, this runtime uses `gamma_render_target_as_unorm16`: the image is stored linearly in R16G16B16A16_UNORM and the PWL gamma export flag is clear (`sys_flags=0x00078400`). The diagnostic readback converts that linear storage directly to 8-bit values. The PS uniform upload matches guest c132=`0.40577/0/0/0`. Compare the shader contribution with the destination through the ONE+ONE blend before judging the attachment mean; diagnostic images from different runs are not a valid A/B when tf0 hashes differ.
- The generic `LinearToPWLGamma` transfer maps linear 0.5 to about 0.749, but it is not active for this A8A5 draw because `gamma_render_target_as_unorm16=true` and the gamma flag is clear. The A8A5 attachment stores linear UNORM16 and includes the guest additive destination term.
- A diagnostic c132=1 run and a normal c132=0.40577 run used different tf0 source hashes, so their attachment means are not a controlled multiplier A/B. The invalid direct-uniform display probe was removed. The same-bind host-image and source-only check below provides the valid comparison.
- Same-frame A8A5 blend checkpoint (PC Vulkan/llvmpipe, 2026-12-16): writer 727 mean was `113.00/111.61/110.30`; normal writer 728 mean was `191.54/189.82/188.12`. `RB_BLENDCONTROL=0x01010101` is ONE+ONE/ADD, so final attachment means include the previous destination. A blend-disabled source-only capture on the next controlled run was not compared against that separate run.
- Captured the actual loaded A8A5 tf0 Vulkan image in the same bind as a blend-disabled source-only draw. Host RGB means are `34.072/34.985/36.087` in 8-bit UNORM; guest fetch swizzle `0xA0A` selects B/G/R, and multiplying by c132.x=`0.40577` predicts output `14.67/14.21/13.83`. The blend-disabled attachment readback is `14.67/14.23/13.83`, matching within quantization. This validates the cached image load, endian conversion, BGR fetch swizzle and guest multiply on this frame. With normal blending, A8A5 adds this source contribution to the previous target as the guest ONE+ONE state requires. The texture readback is a one-shot diagnostic gated by `vulkan_a8a5_loaded_texture_readback_diagnostic`; the blend override is gated by `vulkan_a8a5_disable_blend_diagnostic`; both default off. No production rendering behavior was changed.
- Captured the loaded A8A5 tf0 image and shader source output in one run with a diagnostic-only blend override. The host image was R16G16B16A16_UNORM with means `34.072/34.985/36.087` (8-bit scale), matching direct endian-corrected `k_11_11_10` page data. Fetch swizzle `0xA0A` selects B/G/R; multiplying those values by c132.x=`0.40577` predicts `14.64/14.21/13.83`. With ONE+ONE blending disabled only for this diagnostic, same-frame A8A5 output was `14.67/14.23/13.83`, a per-channel match within readback quantization. This validates the loaded image, swizzle, c132 upload and guest multiply. The loaded-image readback is one-shot and default-off; the blend override is also default-off. No production rendering behavior changed.
- Added a default-off readback of the actual AE648 tf0 Vulkan image (`1D5A0`, 1280x720, guest format `k_2_10_10_10`) and a guest-register output probe. Same-frame host input RGB is near-white (`225.90/224.93/224.02` in 8-bit UNORM view), while r0 output is around `42/41/40` and final r1 LUT output around `112/111/110`. The repeated register run has the same depth-page XOR (`8EE66CEB`) and constants/LUT as the r0 run. Applying the captured four interleaved 64-entry LUT curves to r0 (identity channel order, 256-entry linear filtering) predicts r1 with mean absolute error about `1.60/1.53/1.66` code values per RGB channel. This strongly validates the AE648 depth decode, channel order, LUT lookup and translation; the gray result is explained by the live depth-derived input and LUT, not a converter mismatch. Depth-image readback and register output remain default-off.
- A clean PC baseline (all shader output probes, readbacks and blend overrides off) was captured with scripted early A/START presses and later confirmations. It shows black startup, a title logo/radial screen, then a blank radial/black-panel screen; the early A/START sequence does not advance it. An earlier file named `run_baseline_20261216.sh` accidentally retained `vulkan_ae648_output_register_diagnostic=1` and its 142-second capture is invalid as a baseline; the clean run is `rottr_baseline_clean_20261216.log` and snapshots are archived under `out/pc_runs/captures_baseline_clean_20261216`.
- That clean run made 8,646 `NetDll_XHttpDoWork` stub calls plus one each to XHttpStartup/Open. The DoWork stub previously emitted an identical warning every call; it now preserves its no-op return behavior and logs up to eight distinct guest return addresses. A short run identified caller LR `0x82CEB000`, returning from a service-poll wrapper at `0x82CEAFFC`; the caller immediately samples the clock and ignores the DoWork result. This confirms a service polling loop but does not yet prove it blocks the menu, so no speculative HTTP success values were added.
- Extended the one-shot XHttpOpen diagnostic to read its guest agent string without changing return registers. The captured call is `caller_lr=0x82A5BC8C`, `r3=1`, `r4=0xD5C9E92C`, agent `OS/5.1.8/xbox360/official`; Startup is `caller_lr=0x822E9270`, `r3=1`, `r4=0`, and DoWork is `caller_lr=0x82CEB000`, `r3=1`. A fresh 30-second run with the earlier A-at-1s input still terminates normally with no XHTTP-related fault. This establishes that Open is initializing an Xbox 360 official-client session and that the polling continues, but it does not show any HTTP request/response calls or prove the service is gating the title flow. Keep all XHTTP return behavior unchanged; the earlier zero-return experiment produced the null-vtable crash at `0x82A3DBC4`.
- Controlled a confusing all-black short capture with a no-input cold/warm-cache comparison using a separate user-data root. The first run with an empty shader cache remained black at 10 and 20 seconds; after that run populated the cache, a 90-second no-input rerun was black at 10 seconds, showed the familiar gray radial screen by 20 seconds, and still showed it at 80 seconds. The repeat therefore does not support an XHTTP or early-button cause for the persistent radial screen. This PC/llvmpipe result indicates startup black is transient while the radial scene remains the reproducible stuck state; screenshots are archived in `out/pc_runs/captures_xhttp_noinput_20261216`.
- Replayed the prior 2026-12-05 long A-button schedule through 232 s (A holds at ~6.6, 20, 35, ... 230 s) with a separate user-data root. Script logs confirm presses were injected, but the 151–232 s captures remain on the gray radial/black-panel image. A short run with `input_diag_users=true` confirmed user 0 polling and observed input-bearing reads during an A press. Correction: earlier notes conflated the 2026-12-03 Chinese menu screenshot, a 2026-12-05 cinematic screenshot from a different run, and the 2026-12-05 repeated-A run; the latter cannot be cited as reaching either menu or gameplay from the evidence saved here.
- Compared the old repeated-A run's storage state against a controlled replay. At ~95 s, the 2026-12-05 run had only `profileData.dat` in the signed-in user directory; the current saved-profile replay also had `savegame01.dat`, so that version could take a different Continue path. A clean replay with only the original `profileData.dat` reproduces the profile-only path. At ~105 s it previously stopped on an unregistered guest entry `0x82C82E70` from caller `0x82B8AE7C`. Disassembly shows a standalone key lookup (`lwz r11,0(r5); compare r3; return 0 on mismatch; otherwise forward to 0x82C82DB8`). Added it to `app/rottr_config.toml`, rebuilt `renut` successfully, and verified regenerated registration at `app/generated/renut_init.cpp`. The profile-only replay now passes the former fatal and remains alive through 323 s without another fatal. Its captures transition from the gray radial/black-panel image to a larger black panel around 233 s, but remain there through 323 s; no character/menu frame appears. The mapping fixes a real new-game flow blocker, while the visual scene/menu issue remains. Screenshots and logs are in `out/pc_runs/captures_profile_only_long_20261216` and `rottr_profile_only_long_20261216.log`.
- Replayed the profile-only branch on 2026-12-17 from a fresh user root containing only `profileData.dat`, with the same START/A schedule. It again reaches the broad black rectangle by 232 s and that rectangle persists through 272 s; the fresh run's captures 232/242/252/262/272 s are archived at `out/pc_runs/captures_profile_envdiag_20261217`. Save enumeration at runtime confirms the profile-only state, and no fatal, unregistered guest entry, access violation, or segmentation fault appears. Tried to enable `blur_renut_diag_stage_census`, `banjo_renut_diag_gpu_shaders`, and `renut_gpu_profile` through command-line, `REX_*` environment, then `renut.toml`. The config-file run logged that the file loaded, but still emitted no expected census/profile lines; thus these captures confirm reproducibility only and do not identify a draw/shader producer. Next trace should verify the cvar values/registration at runtime or instrument the existing resolve/draw trace path; do not change shader math from this evidence.

## Post-movie white frame trace (2026-12-17)

- Followed the profile-only branch beyond the broad black panel. A fresh 440-second run shows the Bink2 file `movies/LevelLoad_14Expedition.bik` is read while the screen is black, then the movie plays normally by 270 seconds (the 270/300/330/360 second captures show the snow-camp sequence). After the movie, the output becomes all white by about 391 seconds and stays white through 441 seconds, even with A presses at 391/410/431 seconds. This is a later failure than the previously observed black panel.
- Identified the first suspicious post-movie draw pair `VS 78BF8CF5FFAA14F8 / PS B2CD382D749DC1ED`, a 3-index draw to RT388. It samples tf0 from page `1D5A0`, tf1 from `1CC1D`, then uses tf3 as a 3D LUT. The ucode is saved at `out/pc_runs/rottr_postmovie_B2CD.ucode.txt`; live state and constants are in `rottr_profile_fullb2cd_20261217.log`.
- Added a default-off `vulkan_rottr_large_draw_diagnostic` bounded sampler, a one-shot B2CD draw-state/shader dump, and a forced readback of RT388 immediately before and after that draw. Both snapshots are pure white (`255/255/255/255` mean, 100% RGB coverage). Therefore B2CD does not introduce the white frame; RT388 is already white before it runs. Do not patch B2CD sampling/LUT math from this evidence.
- The default-off readback path requires the diagnostic cvar at initialization, and the targeted sampler sets it only when explicitly enabled. PC Vulkan/llvmpipe builds compile successfully. The remaining trace must find the earlier draw/clear or final composition step that first turns RT388 white; the Bink2 movie itself renders correctly during this run.

## 2026-12-18: the post-movie picture is a loading screen, and the base has fixes this port never took

New diagnostics (all default off): `vulkan_rottr_final_target_census_s` in
`sdk/src/graphics/vulkan/command_processor.cpp` (a per-frame summary of every draw into 0x2D0 and
into 0x388 with at most 32 indices, plus a 40-entry submission-ordered tail of the frame's
colour-writing passes), `vulkan_rottr_skip_ps` and `vulkan_rottr_skip_ps_after_s` (drop one pixel
shader after a given uptime, so a suspect pass can be removed in one build), and a
`[ROTTR final target clear]` line in `render_target_cache.cpp` for colour clears into 0x2D0 / 0x388.

What the census shows (`out/pc_runs/rottr_final_census4_20261218.log`, 330-424 s):

- The screen is not stuck. Between 270 and 342 s the guest streams `movies\LevelLoad_14Expedition.bik`
  in 512 KB reads, then keeps rendering: distinct draws per frame into 0x2D0 / 0x388 go 75 -> 105 ->
  119, XMA keeps decoding, and the frame time falls from about 2.5 fps to 0.6 fps as the level grows.
  The game moved past the movie into the next level; it did not hang and it is not waiting on input.
- No colour clear lands in 0x2D0 or 0x388 after 365 s (0 lines), so the white frame is not a clear.
- The composition tail of every frame is the expected chain, all full-screen into 0x388:
  A8A5B1A4BD84B33F -> B2CD382D749DC1ED -> 00A2A7E16D084285 -> 85CB342FE25698B9, with AE64850956DCD7B5,
  1C655FDBDDB1E69D and the rest ahead of it. The scene passes run; the presented value is still 255.
- The 24 trailing draws of every frame with mask=0000, sc=16x16, vp=8192x8192, idx=1 on 0x388 are
  depth-only / tile-copy draws, not the composite, so they hid the tail in the first two census runs.
- A save is written (`backupGame01.dat`, 2 MB) and `profileData.dat` is opened read-write at 342 s.
  A white frame with a live renderer, live XMA and a live save system is a loading screen whose 2D
  layer never draws - the same thing the title screen does when it shows no menu.

Borrowable from the base this tree was cut from (it is a detached copy of renut_nx_ultimate_base:
`docs/ultimate-sync.md` is missing, and against today's base it is behind by 12 sdk/src, 54
sdk/include, 99 app/src and all 148 natives files):

1. `nier_resolve_level_readback` (ultimate-fixes row 626). NieR's auto exposure read its luminance
   pyramid through small colour resolves on the CPU, got zeros, and "the exposure opened all the way
   and the town was white". This port has no resolve readback at any size. First thing to take.
2. Row 299 (asura): a colour-grading LUT copied out of a colour resolve's tiled 2D slices as a 2D
   array. This port already special-cases a 33^3 LUT ("[ROTTR 3D LUT memory invalidation]").
3. Rows 26 and 28: gamma-encoded targets with the exponent bias on alpha, and 16-bit fixed-point
   targets as FP16 with a clamped resolve. Candidates for the washed-out grey scene.
4. The host-side composite / UI framework the base grew since: `render/composite_rule.h`,
   `render/composite_after_rule.h`, `banjo_renut_composite_after_ps`, `banjo_renut_ui_follow_ps`,
   `rectangle_list_noclip_gs.hlsl`, `point_sprite_noclip_gs.hlsl`, the `ui_upscale_mako_*` passes.
   Katamari's frame is the reference: the scene, two blurs, the depth-of-field composite, then the
   same copy shader once into the scene target before the HUD and once into the front buffer after
   it - that copy shader is also every 2D menu's final copy.
5. `docs/syncing-a-port-prompt.md` and the 2026-12-18 `tools/ult_port_sync.py` (it takes every commit
   in the range) to pull all of the above in as a base sync instead of hand-picking it.

## 2026-12-18 (later): the white frame is already white before the composite chain reaches it

New diagnostic cvars in `sdk/src/graphics/vulkan/command_processor.cpp`:

- `vulkan_rottr_chain_probe_s` — in the first frame after this uptime, read the 0x388/0x2D0 colour
  target back after each full-screen colour pass (sample slots 0..7), printing `mean` and the
  centre pixel. PPM writing is suppressed while it is on.
- `vulkan_rottr_drop_tile_copy_388_s` — drops EDRAM tile-copy draws (`no pixel shader`,
  `index_count == 1`, colour base 0x388) after this uptime, to test whether they paint the white.

Evidence, run `out/pc_runs/rottr_chain_probe2_20261218.log`:

- The probe fired at t=480.0 on the same four full-screen passes the census tail had identified,
  and every one of them reads `mean=255.00/255.00/255.00/255.00 center=FF/FF/FF/FF`:
  - slot 0 `ps=A8A5B1A4BD84B33F` / `vs=78BF8CF5FFAA14F8`, idx 3, vp 1280x720, blend 01010101
  - slot 1 `ps=B2CD382D749DC1ED` / same vs, idx 3, blend 00010001
  - slot 2 `ps=00A2A7E16D084285` / `vs=EFCF42CBC75FAAB8`, idx 4
  - slot 3..7 are the next frame's smaller passes (`ps=CD8E7FDBEA13D9D3`,
    `ps=C2F0EA19AE6FA2A7`, `ps=A4A965C189287B99`, the last at 640x360 / 8192x8192 viewports)
- So the composition target is **already fully white when the first composite pass is sampled**.
  The white is therefore not produced by the composite shaders (they are given white input), it is
  either inherited from the previous frame or written by something that is not a colour draw into
  0x388 at all.
- Per-frame census (widened from 0x2D0/0x388 to every colour target with `index_count <= 32`,
  and now printing the swap pointer) at t=534:
  `frontbuffer=1BF61000 1280x720`, `draws=234`, and the targets in use are 0x000, 0x006, 0x00C,
  0x010, 0x2D0, 0x388, 0x440, 0x658. Notably `388=x144/ps=0/vs=B6C9863F710683EC/idx=1` — 144
  EDRAM tile copies per frame into the composition target, and a separate cluster of small draws
  into 0x658 (`ps=5857652CAD067791`, idx 4..32) that looks like the loading-screen UI.
- Consequence: the earlier census (0x2D0/0x388 only) was blind to the real UI target. The white
  phase keeps submitting a full scene (234 distinct draw keys) and clearly renders UI somewhere,
  but nothing composites that UI into the buffer that reaches the swap.

Run `rottr_drop_tilecopy_20261218.log` (tile copies dropped from t=470) confirms the tile-copy
filter is exact — `[ROTTR drop tile copy] ... vs=B6C9863F710683EC` accumulates ~1000 drops in 7 s —
but its screenshot budget (`--nfsmw_captura_max=80` at a 5 s cadence) stopped at 406 s, i.e. before
the drop window, so the visual effect of dropping them still needs one more run.

### The tile copies are the thing that paints the white

`out/pc_runs/rottr_drop_tilecopy2_20261218.log` + `app/out/pc-linux/capturas/captura_09x..10x`
(drops from t=470, screenshots every 5 s, budget 120):

- Baseline, same phase: every pixel 255/255/255, one unique colour.
- With the 144 tile copies per frame into 0x388 dropped
  (`[ROTTR drop tile copy] ... vs=B6C9863F710683EC`, ~7500 drops over 80 s), the frame is no longer
  uniform: `mean=216.1`, exactly **two** colours, and the picture is a white background with a
  black rectangle spanning roughly x 380..890, y 0..278.
- The run does not crash or stall without them, so the copies are duplicated content, not the
  presenter's only path.

Reading of the evidence so far: the loading screen really is drawn (black panel over a white
background — flat fills only, no sampled texture), then the EDRAM tile copies stamp white over it
and the frame reaches the swap as pure white. Two defects stack, and the tile copy is the first one
that can be isolated and dropped without breaking the frame.

Next: find why the tile copy source resolves to white instead of the drawn content — that is the
same class of bug as the base's `nier_resolve_level_readback` entry (the host side reads back the
level/EDRAM resolve and gets 0, "exposure opened all the way and the town was white"), except here
the equivalent path in the Xenos plugin (`sdk/src/graphics/vulkan`, EDRAM tile copy / resolve copy
shader) is what needs the fix.

## 2026-12-18 (third round): the front buffer comes from 0x2D0, not from the composition target

Corrections first. The earlier note that the EDRAM tile copies paint the frame white is wrong: every
`ps=0 / idx=1` draw into 0x388 carries `RB_COLOR_MASK = 0000`, so none of them writes colour (the trap
counted 7500 of them and dropped none). The "resolves stop after 420.9 s" line was a measurement
artefact too: `vulkan_rottr_resolve_content_probe_s` caps at 3000 lines and the log holds exactly 3000,
the last at t=420.9.

What the new probes show (`vulkan_rottr_big_resolve_probe_s`, added in `command_processor.cpp`, plus the
`[ROTTR resolve source]` block in `render_target_cache.cpp`):

1. **The front buffer is resolved from EDRAM base 0x2D0.** Every `dest=1C301000` / `dest=1BF61000`
   resolve reads `source_base=2D0`, `src_fmt=0` (8_8_8_8), 1280x720, no clear bit. 0x388, which the
   earlier rounds watched, feeds the post chain instead (`dest=1D9A0000`, `1DD38000`, `1E2B0000`), and
   those resolves carry real images (means 45-190 across the channels).
2. The 0x2D0 resolve writes mean 249.5/249.5/249.5 with centre FF, i.e. the white the presenter then
   shows; `[ROTTR front buffer]` reads the same white straight out of guest memory, so the presentation
   path is faithful and the white is in the guest buffer.
3. One frame at t=425 s resolves: `1D9A0000` 45.5/72.3/126.5, `1DD38000` 128.7/165.5/194.0,
   `1E2B0000` 25.4/79.9/84.3 - a real frame - while `1C301000` is 249.5 white. So the frame does have
   content; only the buffer that is presented does not.
4. Draws do reach 0x2D0, with `color_format=0`, `msaa=0`, `color_mask=000F` (a 2x MSAA, mask FFFF,
   idx=3 draw into the same base is the last one seen), so a colour-format mismatch between the draws
   and the resolve is ruled out.
5. Neither of two blind mutations changes the white: dropping the full-screen `ps=A4A965C189287B99` copy
   into 0x2D0 (those carry mask 0000 as well, so they never wrote colour), and turning the depth test
   and depth write off for every 0x2D0 draw after t=420 s.
6. The game is alive while it shows white: XMA still decodes (2850 frames per 15 s), about 3 reads of
   0.3 MB per 15 s, no crash; A presses at 465, 490, 515, 540, 565 s change nothing.
7. Startup walks 54 `MmAllocatePhysicalMemoryEx` 64 KB allocations down from 0xBFFFFFFF and every one
   fails (`BaseHeap::Alloc failed to find contiguous range`). The base has a key for exactly this shape,
   port 543's `physical_alloc_widen_fallback` (a ranged allocation with no free run in its window is
   retried below the window, then anywhere). Not yet shown to matter for the white frame.

Blocked: `CaptureDiagnosticColorAttachment(0x2D0, ...)` does not queue at resolve time because 0x2D0 is
not in `last_update_accumulated_render_targets()` then, so the target's own image has not been looked at
yet. Next: snapshot 0x2D0 right after its last draw in a frame (or capture it from the draw path with a
pending flag), to tell "0x2D0 is white in the host image" from "the resolve of 0x2D0 turns white".

## Round 4 (2026-12-19): the white is not the geometry, and it is not the depth clear

**The presenter's front buffer is 0x1C301000 — confirmed, not inferred.** The new `[ROTTR guest dump]`
line prints `frontbuffer=<ptr>` beside the resolved memory: `frame=1 frontbuffer=1C301000`, and the
first guest dump's `1c301000@1C301000` column is byte-identical to the `frontbuffer@1C301000` column
in every sample. So the address the front buffer resolve writes and the address the presenter samples
through `RequestSwapTexture` are the same block of guest memory.

**The guest textures the composite samples, read straight out of guest memory** (`vulkan_rottr_dump_guest_frames`,
the swap-time dump of 1280x720 RGBA8 at the composite's own fetch addresses, sampled every third row
and column):

| frame | front buffer | 1D5A0000 | 1D9A0000 | 1DD38000 |
|---|---|---|---|---|
| 241 (menu) | 189/189/189 | 255/219/219 | 137/76/79 | 179/98/101 |
| 481 | 2/2/2 | 2/1/1 | 128/66/66 | 143/88/89 |
| 961 (movie) | 184/172/144 | 2/1/1 | 128/66/66 | 143/88/89 |
| 1441 (movie) | 142/129/101 | 2/1/1 | 128/66/66 | 143/88/89 |
| 433.9 s (post-movie) | 249.5 (white) | 252.5 | 68.8/96.4/141.0 | 130.7/137.8/204.3 |

Three things follow.

1. **1D5A0000 is not a fixed white buffer.** At movie frames it holds `2/1/1` (black) while the picture
   on screen is a normal movie frame; at the menu it holds `255/219/219`; after the movie it holds
   `252.5` flat white. Whatever writes it is computing something, and the value tracks the phase of the
   game, not a constant.
2. **The post-movie composite samples that white.** `[ROTTR large draw sample]` prints the post-movie
   full-screen pass (`vs=78BF8CF5FFAA14F8 ps=B2CD382D749DC1ED`, `idx=3`, `vp=1280x720`) with
   `tf0=8A024802/1D5A0086/0059E4FF`, i.e. its first fetch is 1D5A0000. The other passes of the same
   frame fetch `1D9A0097` and `1DD38086`, both of which hold real (if tiled) content.
3. **1D9A0000 and 1DD38000 read as scanline noise in a linear dump** — `guest_1d9a_436.png` and
   `guest_1dd3_436.png` are horizontal bands roughly 14 px apart, which is what a **tiled** EDRAM
   resolve looks like when read as a linear image. Their means (68-141, 130-204) are therefore only
   useful as a "not flat" signal; the picture cannot be judged from a linear dump.

**The 0x2D0 image is a normal G-buffer and the front buffer does not show it.** `rt2d0_t432.png` is
Lara at the cliff edge in normal-map colours (mean 73.16/74.63/71.42, alpha 128.60), captured on the
host side after the frame's draws into 0x2D0. The front buffer resolve is logged as coming from 0x2D0
(`[ROTTR resolve source] dest=1C301000 source_base=2D0 src_fmt=0 ...`), yet the front buffer is white —
so either the source/base reported by `color_edram_info` is not the base the resolve actually samples,
or the resolve of 0x2D0 to the front buffer is where the image is lost. This is the one contradiction
left in the chain and the next thing to settle.

**Menu, movie and post-movie all present a *flat* value where a picture belongs** (189 gray at the
menu, 2/2/2 black at 481, white after the movie), while the 3D targets behind them hold real geometry.
That points at the composite/present path as a whole rather than at any one pass.

**port 543 (physical_alloc_widen_fallback) ported from the base — and it is not ROTTR's blocker.**
Our `MmAllocatePhysicalMemoryEx_entry` failed the way the base used to: the game asks for 64 KB at
`0xbfff0000` and walks 54 windows down, every one of them full (`BaseHeap::Alloc failed to find
contiguous range`). Implemented the base's port 543 rule (retry below the asked window, then anywhere
in the heap; new cvar `physical_alloc_widen_fallback`, `sdk/src/kernel/xboxkrnl/xboxkrnl_memory.cpp`).
With it on, every one of those allocations succeeds
(`physical_alloc_widen_fallback: 0x10000 bytes (align 0x10000) outside the asked window 1FFFFFFF-1FFFFFFF:
got BFC90000 (physical 1FC90000)`), and the result is **worse**: the intro movie never plays, the
frame rate jumps to ~300 fps and the screen sits on one static gray image with a blurred white blob
(`captura_050_0503s.png`, `mean=179.2/180.9/181.4`, `uniq~318`, identical for 480 s) — a
non-rendering state, not a fixed one. Left **off by default** (the rule stays in the tree, the key
turns it on). So the 54 failed allocations at boot are a real deviation from the base's behaviour but
not what keeps the picture white.

**Two diagnostics that produced nothing, recorded so they are not retried:**

- `vulkan_rottr_trace_388_s` (capture 0x388 after every draw into it) never produced a readback:
  `CaptureDiagnosticColorAttachment` returned early for every draw into 0x388 even though the draws
  set `color_mask=000F` and the target is 1280x720. The 0x388 host image is reachable through the
  older `ps`-matched capture at `IssueDraw` (which does return white), so the per-draw path is
  missing some precondition the matched path satisfies.
- `vulkan_rottr_skip_ps` (drop every draw of one pixel shader) gated on wall time never fired for
  `B2CD382D749DC1ED`: the game's progress and wall time drift apart by ~2x between runs (one run
  reached the loading movie at 243 s of guest time in 470 s of wall time), so wall-clock gates are
  unreliable — the gate is now also `vulkan_rottr_skip_ps_after_frames`.


## Round 5 (2026-12-19): the front buffer is resolved out of EDRAM tiles owned by a depth surface

New probe: `g_rottr_log_dump_owners` (`render_target_cache.cpp`), set around the front buffer's own
`DumpRenderTargets` call, so the existing `[resolve owner diagnostics]` line names the render targets
that own the EDRAM span the front buffer reads. Also added `[ROTTR empty dump]` for a dump that finds
no owner at all (reads stale EDRAM).

Result, every front buffer resolve in the run (240 logged, from the first frame to the last):

```
[resolve owner diagnostics] count=13662 span=000+16x45 pitch=16 rectangles=1
  sources=key=003082D0,base=2D0,pitch=16,msaa=2,depth=1,fmt=0,r=0:45
```

- The span is `000+16x45`, pitch 16 tiles, and it has exactly **one** owner: a **depth** surface at
  base `0x2D0`, **2x MSAA**, `msaa=2, depth=1`.
- **No color surface owns any part of that span.** The front buffer is a color resolve
  (`src_fmt=0`, `dest_fmt=6`), so `DumpRenderTargets` reconstructs its source by dumping the depth
  surface's pixels into the EDRAM buffer, and the resolve copy shader reads those bytes as color.
- `[ROTTR empty dump]` never fired (0 in the whole run), so the EDRAM buffer is not simply stale —
  it is being filled, from the wrong surface.
- The same probe also confirms a 1x color owner exists at the same base:
  `[ROTTR gamma owner readback] dump=90 key=004082D0 base=2D0 pitch=16 msaa=0 depth=0
  resource_format=1 color_format=1` — that is the normal G-buffer image captured as
  `rt2d0_t432.png`. It simply is not the surface whose tiles the front buffer's span resolves.

That explains the flat-colour symptom across every phase (menu 189 gray, movie-black 2/2/2, post-movie
249.5 white) while the 3D targets behind it hold real geometry: the front buffer is built from a depth
surface every frame, not from the composed colour image.

The next question is why the colour surface that should own tiles `000..` is absent from the ownership
map at that moment — whether the game really composes into base 0x000 (then our ownership map/eviction
drops it), or whether the front buffer's EDRAM span is being computed from the wrong registers.


## Round 6: 0x2D0 holds the normal G-buffer, and it is what the front buffer copy resolves from

Probe `[ROTTR resolve pitch]` (new cvar `resolve_pitch_probe`) shows the copy registers are
self-consistent, so the earlier "pitch too small" idea is wrong:

```
raw_pitch=1280 msaa=0 width=1280 pitch_tiles=16 needed_tiles=16 coord=1280x720
dest=1C301000 / 1BF61000 / 1D5A0000 / 1D938000
```

1280 px at 32bpp 1x is exactly 16 tiles of 80 samples, 45 rows = 720 tiles, so a 1280x720 32bpp
surface is 720 tiles and base 0x2D0 (720) covers exactly tiles 720..1439.

`[ROTTR resolve source]` per frame, every frame:

```
dest=1D5A0000 source_base=000 select=4 dest_fmt=23     <- depth resolve (select >= 4)
dest=1C301000 source_base=2D0 select=0 src_fmt=0        <- front buffer color resolve
dest=1BF61000 source_base=2D0 select=0 src_fmt=0        <- the other front buffer
```

New capture `--vulkan_rottr_capture_2d0_s=45` (the color host target at base 0x2D0, 1280x720,
`rt2d0_menu45.png`, mean 11.2/129.3/130.3, 48116 unique values) is a **normal map of the room
the menu stands in** - desk, monitor, kettle, all in G-buffer normal colours. So 0x2D0 is the
scene normal target, and that is the surface the front buffer copy resolves from.

Combined with round 5 (the only owner of the front buffer's EDRAM span is the 2x MSAA depth at
base 0x2D0, pitch 16, 45 rows - a 640x360 2x depth footprint that exactly aliases the same 720
tiles), the chain is:

1. the copy reads EDRAM tiles 720..1439 expecting the composed colour,
2. ownership for those tiles says the 2x MSAA depth surface wrote them last, so the dump
   reconstructs them from the depth image,
3. the copy shader then reads those bytes as 8_8_8_8 colour,
4. the result - a flat colour - is what the presenter samples at 1C301000 / 1BF61000.

`TryResolveCopyDirectly` is not a way out as it stands: it computes the dispatches, requires the
dump/direct pipelines, and then ends with `return DumpRenderTargets(...)` - a comment in the code
says the source-image direct shaders are not written yet, so `direct_host_resolve` (on by default)
cannot bypass the EDRAM dump.

So the next question is which colour pass is supposed to own those 720 tiles at copy time, and why
our ownership still points at the depth surface - either the colour writes to 0x2D0 are claimed
under a different base, or the composite that should land there never writes EDRAM at all.


## Round 7: a depth-only pass claims all 2048 EDRAM tiles right before the front buffer copy

New probe `rottr_owner_trace` (in `RenderTargetCache::ChangeOwnership`) logs every ownership change whose
absolute tile range overlaps the front buffer span (tiles 720..1439) together with who owns tile 720
afterwards. 40 s run, `--rottr_owner_trace=true --vulkan_rottr_big_resolve_probe_s=0
--vulkan_rottr_large_draw_diagnostic=true`, log `rottr_ownertrace2_20261219.log`.

Only three shapes exist in the trace:

```
#1  dest=00708000 base=000 pitch=16 msaa=2 depth=1 fmt=1 rel=0 len=2048 abs=0+2048    span_owner=00708000+2048
#2  dest=003082D0 base=2D0 pitch=16 msaa=2 depth=1 fmt=0 rel=0 len=2048 abs=720+2048  span_owner=003082D0+2048
    (x415) dest=004082D0 base=2D0 pitch=16 msaa=0 depth=0 fmt=1 rel=0 len=720 abs=720+720 span_owner=004082D0+1440
```

- `len=2048` means the pass claims the **entire EDRAM** (`rt_lengths_tiles` for a single bound render
  target is capped only by `xenos::kEdramTileCount`, so `length_used_tiles_at_32bpp` is at least 2048,
  i.e. the draw extent estimator reported a height of 1024 px or more at 2x MSAA for a 640 px wide,
  pitch-16 surface).
- The only *correct* claim is the colour one: `004082D0` (1x colour, pitch 16) claims exactly its
  footprint, 720 tiles, tiles 720..1439.

Ordering at the start of a frame (timestamps from the log):

```
02:21:01.677  owner trace #1  depth base=000   claims 0..2047
02:21:01.678  owner trace #2  depth base=2D0   claims 720..2047 (and wraps to 719)
02:21:01.681  [ROTTR base0 source attachment probe]  -> depth resolve to 1D5A0000 (select=4)
02:21:01.681  [resolve owner diagnostics] count=1 span=000  owner key=003082D0 depth=1 msaa=2
02:21:01.739  [resolve owner diagnostics] count=2 span=2D0  owner key=003082D0 depth=1 msaa=2
              [ROTTR big resolve] dest=1D938000 mean=125.2/62.6/61.6/62.6 center=80/40/3F/40
02:21:01.758  owner trace #3  depth base=2D0   claims 720..2047 again
02:21:01.758  [ROTTR frontbuffer source snapshot] 1 dest=1C301000 base=2D0
02:21:01.758  [ROTTR resolve source] dest=1C301000 source_base=2D0 select=0 rt0=2D0 depth=000
02:21:01.758  [resolve owner diagnostics] count=3 span=2D0  owner key=003082D0 depth=1 msaa=2
              [ROTTR big resolve] dest=1C301000 mean=0.0/0.0/0.0/0.0
```

`mean=125.2/62.6/61.6` for the resolve to `1D938000` is the normal G-buffer (`center=80/40/3F/40`), so at
that instant base 0x2D0 really does hold normals, and the front buffer copy reads the same span a moment
later - after a depth pass has taken the tiles over.

So the chain is now: a fullscreen 2x MSAA depth-only pass that claims all of EDRAM runs immediately before
the front buffer copy, takes ownership of tiles 720..1439 away from the colour target, and the copy then
dumps the depth image. The next thing to look at is that depth pass itself - its viewport/scissor and the
estimator height that makes `length_used_tiles` reach 2048 - because a 640x1024 2x MSAA depth surface
(16 tiles x 128 rows) is the only geometry that fills EDRAM exactly, and a 1024 px tall draw in a 720 px
frame is the anomaly to clamp.


## Round 8: the front buffer becomes the visible G-buffer once the EDRAM claim is clamped

Added `rottr_clamp_extent_to_viewport` (in `RenderTargetCache::Update`, fed from the current
`draw_util::ViewportInfo` bottom by `VulkanCommandProcessor::IssueDraw` via `SetDrawExtentLimitY`) plus
`rottr_draw_extent_probe`.

Why the clamp: `[ROTTR draw extent]` showed every one of these depth draws reporting

```
estimated_y=8192 limit=1024 pitch=16 msaa=2 depth_base=2D0 scissor=0,0-8192,8192 window_off=0,0
```

- the extent estimator cannot bound the primitive and returns the full 8192 px,
- the EDRAM height limit for pitch 16 at 2x MSAA is 1024 px,
- so `length_used_tiles` saturates at 2048 tiles and the depth pass claims the entire EDRAM.

With the clamp on (`--rottr_clamp_extent_to_viewport=true`), the base-000 depth claim drops from
2048 to 1440 tiles (720 px viewport), but the base-2D0 depth claim still reaches 2048 and still
takes the tiles away from the colour surface right before the copy:

```
420 x  dest=004082D0 base=2D0 msaa=0 depth=0 len=720  abs=720+720   <- colour, correct
 88 x  dest=003082D0 base=2D0 msaa=2 depth=1 len=2048 abs=720+2048  <- depth, still everything
 48 x  dest=00708000 base=000 msaa=2 depth=1 len=1440 abs=0+1440    <- clamped now
 44 x  dest=00708000 base=000 msaa=2 depth=1 len=2048 abs=0+2048    <- not clamped (taller viewport)
```

The visual result is the important part: the frame is no longer a flat colour. `captura_006_0060s.png`
shows the menu room rendered in **G-buffer normal colours** (green/blue/purple walls, desk, monitor,
kettle) with a dark band across the upper part of the screen, i.e. the presenter is now sampling the
normal buffer at 1:1 instead of a flat grey/white wash.

That closes the diagnosis: the "white loading screen" is the front buffer copy resolving base 0x2D0 -
the normal G-buffer - to 0x1C301000 / 0x1BF61000 and presenting it. Nothing is wrong with the 3D
scene, the composite or the swapchain.

What is still unresolved is where ROTTR's composed colour frame actually lives at copy time. The next
step is to dump every live host colour render target at the moment of the front buffer copy, find the
one holding a photo-real composed frame, and compare its EDRAM base with the `rt0=2D0` the copy uses.

## Round 9 — the front buffer is not being resolved from the wrong target, the frame itself is frozen

Goal: find which live EDRAM base actually carries the composed frame at the moment the front buffer copy
(`dest=1C301000` / `dest=1BF61000`) runs, instead of guessing between `0x2D0` and `0x388`.

Probe added: `--vulkan_rottr_all_targets_probe=true`.

- `VulkanRenderTargetCache::CaptureAllLiveColorTargets()` walks **every** live render target in the cache
  (`RenderTargetCache::all_render_targets()`, new accessor) instead of only the targets bound by the last
  draw, and queues up to 8 of them into the existing diagnostic readback (the 8 slot machine in
  `CaptureDiagnosticColorAttachment`, reached through the new `diagnostic_capture_target_override_` so the
  private nested `VulkanRenderTarget` type stays out of the public signature).
- It is sampled at t = 5, 60, 120, 240, 360, 480 s, each sweep writing `out/pc_runs/rottr_all_s<N>_<base>.ppm`
  and one `[ROTTR all targets] t=.. sweep=.. slots=.. map=..` line with the base picked for each slot.

### What the sweeps show

```
[ROTTR all targets] t=5.0   sweep=0 slots=1 map=0:2D0
[ROTTR all targets] t=60.2  sweep=1 slots=5 map=0:2D0,1:2D0,2:388,3:388,4:388
[ROTTR all targets] t=120.6 sweep=2 slots=5 map=0:2D0,1:2D0,2:388,3:388,4:388
[ROTTR all targets] t=240.3 sweep=3 slots=5 map=0:2D0,1:2D0,2:388,3:388,4:388
[ROTTR all targets] t=360.3 sweep=4 slots=5 map=0:2D0,1:2D0,2:388,3:388,4:388
```

- `0x2D0` colour (pitch 16, msaa 0, 1280x2048): **mean 0.00, one unique value** at every sweep — flat black.
- `0x388` colour (1280x2048): mean 75.04, 169 unique values — the smooth grey radial gradient that is
  actually on screen (`captura_002_0080s.png`, `all_388.png` are the same image).
- `md5sum` of the four `0x388` dumps is **identical** for t = 60, 120, 240, 360 (700f3e07…), and the four
  `0x2D0` dumps are identical too (5ae1b906…).

That is the important part: over five minutes the composed target is **bit-for-bit unchanged** while the
guest keeps issuing full-screen draws (`[ROTTR large draw sample] n=890000 … color=2D0/0 pitch=1280
mask=000F viewport=(0,0 1280x720)` still appears at t=466). So the GPU is fed the same frame over and over
and the game never advances past this screen.

The presentation chain is healthy: `[ROTTR front buffer] ptr=1C301000 mean=72.6/72.6/72.6/252.1
center=35/35/35/FF` — guest memory holds exactly the `0x388` gradient, i.e. the resolve writes what the
composite holds and the presenter shows it.

### Consequences

- The white screen is **not** a resolve/ownership/EDRAM-claim defect, and clamping the EDRAM claim
  (`rottr_clamp_extent_to_viewport`) only replaced the frozen gradient with the frozen normal buffer.
- `--vulkan_rottr_drop_tile_copy_388_s=60` is a no-op on this build: only depth-only tile copies into
  `0x388` exist (`depth_only_seen=2501`, no `colour_dropped`), so nothing paints the composite white via
  tile copy.
- The remaining defect is upstream of presentation: the frame after the cutscene never becomes a new frame
  (fade/loading screen stuck), so the next question is whether the guest eventually leaves this state, and
  if not, which pass keeps writing an identical `0x388`.

## Round 10 — the game loop is alive, the GPU path is innocent, and the title sits on a frozen composite

### 25-minute run (`rottr_long1500_20261219.log`)

```
[presenter] early acquisition: 114599 of 114600 frames without waiting (100.0 %)   ← 76 fps presented
[audio] SDL in 10 s: 3728 frames with data and 0 of silence                       ← stable every 10 s
[io] 15 s: 0 opens (0 failed) … 1 reads 0.1 MB in 1.1 ms                          ← nothing being streamed
[ROTTR front buffer] t=10.5 mean=186.8/186.1/185.5   →  dims → 72.6/72.6/72.6/252.1 at t≥30 and stays
```

Only three failed opens, all at boot (`d:\LAYER1.000`, `d:\LAYER1.DAT`, `d:\PATCH1.000.tiger`, 0xC000000F);
no repeated failures, no network stubs after boot. Audio keeps being fed, frames keep being presented,
and the picture never changes: `captura_001_0120s.png` and `captura_002_0240s.png` are byte-identical,
and the `0x388` dumps at t = 60/120/240/360 s share one md5.

### Which surface the front buffer actually comes from

The frame-end resolve sequence in the log tail is explicit:

```
src_select=0 source_base=388 source_tiles=388+16x45 pitch=16 msaa=0 coord=1280x720 → dest 1C301000
src_select=0 source_base=2D0 source_tiles=2D0+16x45 pitch=16 msaa=0 coord=1280x720 → dest 1F138000
```

So the front buffer is resolved from `0x388` (the composite), and the `0x2D0` copy goes to a different guest
destination (`0x1F138000`). The earlier "front buffer comes from 0x2D0" reading was this second copy, seen in
a different phase of the frame — there is no ownership/target mix-up in the presentation path.

### New probe capability

`CaptureDiagnosticColorAttachment` now copies `min(target, 1280x720)` and records per-slot width/height, so
targets far below the frame resolution can be dumped too. Sweep output for the reduction chain at t=60 s:

```
0:68B/80x8192 mean=1.06/1.64/1.35   1:658/80x8192 mean=0.03/0.01/0.02   2:65A/80x8192 mean=0.40/7.04/0.39
3:440/160x8192 mean=12.85/13.42/13.19   4:658/320x8192 mean=63.75/64.28/64.02
5:004/80x8192 mean=73.44/0.00/73.11  6:000/80x8192 mean=72.91/0.00/73.13  7:688/80x8192 mean=17.00/17.00/17.00
```

Note the `80x8192` shape: the key reports pitch 1 tile, so the width/height derived from the key cannot be the
real target extent — these dumps are only valid as "is there any non-zero content", not as pictures.

### Where this leaves the investigation

The white/grey screen is not produced by the resolve, the EDRAM claim, or the swapchain: the game runs at
76 fps, feeds audio, and presents a composite that is byte-identical for minutes with no disk traffic.
Either the guest is spinning in a state that re-renders the same frame, or a transition is waiting on a
signal that never arrives. The GPU-side probes have nothing left to explain it, so the next instrument has to
be on the guest/kernel side: sample the waiting object of the blocked threads (KeWaitForSingleObject /
KeSetEvent / semaphore paths) during the stall, plus a periodic main-thread PC sample, to tell a load-thread
deadlock from an idle render loop.

## 11. The present path and the 3D renderer are both innocent — the composition itself is white

Resolve census (`--vulkan_rottr_resolve_census_s=430`, 400 lines = ~25 frames, `out/pc_runs/rottr_rcensus_20261221.log`):
every frame resolves `src=388 fmt=0 (8_8_8_8) 1280x720 -> 1C301000` / `-> 1BF61000`, i.e. the front buffer is a
straight copy of EDRAM tile 0x388, and the same frame also resolves 0x388 at 640x360 into several intermediate
format planes (fmt 0/2/6), plus `src=2D0 fmt=0 1280x720 -> 1DD38000` and a handful of tiny 8x8/32x32 targets
(`1CBF1000`, `1E648000`) — the luminance/exposure chain.

Ownership trace over the 0x388 span (`--rottr_owner_trace=true`, span moved to 0x388+720 in
`pipeline/render_target/cache.cpp`) shows, per frame, the G-buffer planes at pitch 8 claiming 184 tiles and then
`dest=00408388 base=388 pitch=16 msaa=0 depth=0 fmt=1 rel=0 len=720 span_owner=00408388+1624` — a 1280-wide
`k_8_8_8_8_GAMMA` colour surface claims exactly the 720 tiles the front buffer reads. So the composition pass does
run and does own that span; the earlier "0x388 receives almost no draws" reading was an artifact of the census
filter (`census_color_base == 0x2D0 || index_count <= 32`), not a missing pass.

The front-buffer resolve dumps exactly one rectangle: `key=00408388 base=388 pitch=16 msaa=0 depth=0 fmt=1 r=0:45`
(`[resolve owner diagnostics] ... dest=1C301000`), so there is no aliasing conflict at resolve time either.

Dumping that very target (`CaptureAllTargetsForBase`, all eight aliases at base 0x388 at once, t≈300):

| slot | key | pitch | msaa | fmt | size | mean RGB |
|---|---|---|---|---|---|---|
| 0 | 00004388 | 8 | 1x | 0 8_8_8_8 | 640x4096 | 13.0 |
| 1 | 00C08388 | 16 | 1x | 3 2_10_10_10_FLOAT | 1280x2048 | **254.9 (flat white)** |
| 2 | 01804388 | 8 | 1x | 6 16_16_FLOAT | 640x4096 | 63.5/47.4/64.3 |
| 3 | 00804388 | 8 | 1x | 2 2_10_10_10 | 640x4096 | 50.7/63.6/51.5 |
| 4 | 00404388 | 8 | 1x | 1 8_8_8_8_GAMMA | 640x4096 | 37.6/28.7/20.1 |
| 5 | 00504388 | 8 | 4x | 1 | 320x2048 | 0.5/1.2/1.1 |
| 6 | 00904388 | 8 | 4x | 2 | 320x2048 | 0.7/1.3/1.3 |
| 7 | **00408388** | 16 | 1x | 1 8_8_8_8_GAMMA | 1280x2048 | 124.0 (49.7 % of pixels non-black) |

Slot 7 is the surface the front buffer is copied from, and `out/pc_runs/fsrc_388_p16.png` (its top 1280x720) is
pixel-for-pixel what the screen shows: a white field with one huge black, flat, perspective-skewed quad. Slot 0
(`out/pc_runs/fsrc_388.png`, the 640-wide 8_8_8_8 plane) instead holds a recognisable, correctly perspective-
projected room (bookshelf, desk, chair) — the geometry pass is healthy.

Conclusion: resolve, EDRAM ownership, the front buffer and the presenter are all doing the right thing; the frame
that reaches them is already white. What is broken is the shading/lighting that fills the composition target, not
the copy chain. The next probe has to name the passes that write 00408388 (1280x720, 8_8_8_8_GAMMA) — the ROTTR
final-pass shaders already catalogued here (BFB0155E color grading, AE648 gamma, 9C1E gamma copy, 00A2, 85CB) —
and the exposure chain's tiny 32_32_FLOAT targets, whose guest bytes currently read as denormals/zeros
(`[ROTTR tiny probe]`, `--vulkan_rottr_tiny_probe_frames`).

Diagnostics added this round: `vulkan_rottr_resolve_census_s`, `vulkan_rottr_front_source_capture_s`,
`vulkan_rottr_tiny_probe_frames`, `CaptureResolveSourceTarget`, `CaptureAllTargetsForBase`, and the
`dest=` field plus time window on `[resolve owner diagnostics]`.

## 12. The frame is the game's own scene, overexposed — bloom then washes it out

Composition target instrumented draw by draw. `vulkan_rottr_comp_chain_s` samples the surface the front
buffer is resolved from (base 0x388, 1280-wide, `k_8_8_8_8_GAMMA`) after selected draws of a single frame
(`CaptureDiagnosticColorAttachment(0x388, slot, true, true)`, slots reset on the frame's first draw):

| draw | pixel shader | indices | mean R/G/B/A after the draw |
|---|---|---|---|
| 0 | B7BFA150E102B3C3 | 24 | 0.00 (surface is cleared to black — clear is correct) |
| 1 | 1C9D4108B3B0EB1C | 24 | 1.31 / 1.25 / 1.14 |
| 2 | CF707A5B88F35BFC | 24 | 2.48 / 2.39 / 2.23 |
| 3 | CF707A5B88F35BFC | 24 | 4.52 / 4.38 / 4.08 |
| 5 | CF707A5B88F35BFC | 24 | 11.89 / 11.21 / 10.07 |
| 8 | CF707A5B88F35BFC | 24 | 40.06 / 34.55 / 26.31 |
| 12 | CF707A5B88F35BFC | 24 | 51.87 / 47.88 / 42.03 |
| 16 | **140CA5D1128FE5BC** | 60 | **181.22 / 181.20 / 181.13** |

`comp_draw12.png` is the state after draw 12: Lara and Jonah standing on the snow mountain — geometry,
texturing, depth and resolve are all correct — but lit roughly eight stops too hot, with the sky pure black.
`comp_draw16.png` is the state after draw 16: PS `140CA5D1128FE5BC` adds a tiled white glare (bloom) that
veils the whole frame and is what turns the picture into the flat white field seen on screen. Later draws
in the same frame paint the black quads on top, which is why the presented frame is white plus black panels.

So two defects, in order: (1) the scene lighting/exposure is saturated, (2) the bloom pass then spreads that
saturation over everything. The resolve, the EDRAM aliasing, the front buffer and the presenter are all
correct, and the target is cleared to black before the frame starts, so no stale content accumulates.

This is the same shape as the base port's NieR fix (ports 626/627/628): the auto-exposure luminance pyramid
lives in tiny 8x8/32x32 `32_32_FLOAT` targets whose guest bytes read back as zeros/denormals
(`[ROTTR tiny probe]`), so exposure is driven to its maximum. The next probe has to read those tiny targets
at frame end (not mid-frame, where they are recycled) and, if they are still zero, make the small-rect
resolves land in a texture that owns its own mip levels.

Diagnostics added: `vulkan_rottr_comp_chain_s` (per-draw composition readback), census keys now carry
`format`/`pitch` and the census covers the 0x388 `8_8_8_8_GAMMA` plane regardless of index count, and the
tail line prints `f<format> p<pitch>`.

## 13. Two frame shapes, and the pass that paints the dark plane

The composition readback (`vulkan_rottr_comp_chain_s`) sampled at draw ordinals 12/14/16/18/20/22/24/26 of a
frame at t=395 caught the other frame shape: the surface is already final at draw 12
(`mean=124.02/124.02/124.03`, alpha 254.93, `rgb_nonzero=49.68%`, centre black) and stays byte-identical
through draw 26, whose passes are `85CB342FE25698B9` (idx 6, blend 01060106) and `9C1E08B0A3E866BC`
(idx 6/18, blend 07060706). `comp2_draw12.png` is that image: a white field with one huge black quad in
perspective — the frame the user sees.

So there are two composited shapes: the snow-mountain scene (`comp_draw12.png`, mean 0.20 linear, sky black)
and this white-with-black-plane frame, and both are assembled by the same full-screen chain.

A/B with the new `vulkan_rottr_skip_ps_hash` cvar (drop a pass by pixel shader hash, no rebuild needed):

| run | t≈382-402 screen |
|---|---|
| baseline | mean 237.6, 99% non-black |
| `--vulkan_rottr_skip_ps_hash=140CA5D1128FE5BC` (bloom/glare) | mean 237.6, unchanged |
| `--vulkan_rottr_skip_ps_hash=9C1E08B0A3E866BC` (gamma copy) | **mean 255.0, perfectly flat white** |

Skipping the gamma-copy pass removes the dark plane and leaves pure white, so `9C1E08B0` is the pass that
writes the dark content into the composition — it is a full-screen copy of an HDR source into the
`8_8_8_8_GAMMA` target, and the region it copies is black while the rest of the frame is white. The next step
is therefore to name `9C1E08B0`'s source texture and sampler (dump its ucode/SPIR-V and its fetch constants)
and to read that source back at the same instant, rather than to keep looking at the composition.

## 14. `9C1E08B0` is the 2D UI compositor, not the 3D copy

`vulkan_rottr_probe_ps_hash` logs a pass's destination and its texture fetch constants plus a coarse read
of fetch slot 0's guest bytes. For `9C1E08B0A3E866BC`:

- destination `0x2D0`, `k_8_8_8_8_GAMMA`, pitch 1280, index counts 258 / 300 / 138 / 2736 — real UI geometry;
- fetch slot 0 at steady state: `type=texture addr=1B3C0000 fmt=6 (8_8_8_8) tiled=0 pitch=32 size=1024x1024
  mag=linear mip=linear`, guest bytes `zero=162/256 min=00 max=FF mean=57` — a linear 1024x1024 8-bit atlas
  with content in it (a glyph/UI atlas), slots 1-3 point at the dummy `17ACA000` 1x1 fetch.

So `9C1E08B0` draws the menu/HUD layer from a UI atlas, and skipping it leaves a flat white frame: the white
field is what lies *under* the UI, and the dark quadrilateral is one of its panels. Both end-of-frame shaders
still need naming this way; `85CB342FE25698B9` (full-screen, idx 6, blend 01060106) is the next one, and it is
the pass that paints the white base.

## 15. Both end-of-frame shaders are 2D layers, and the exposure chain reads garbage

`vulkan_rottr_probe_ps_hash` on `85CB342FE25698B9`: destination `0x388`, `8_8_8_8_GAMMA`, pitch 1280, six
indices (one quad), and the texture that varies per draw: at steady state `tf0` is a small font/atlas tile,
`tf1` a linear `256x2 8_8_8_8` LUT strip, `tf2` a `128x128` format-18 tile and `tf3` a `6176x7688 8_8_8_8`
tiled atlas. So `85CB342F` is the glyph/2D blit with a colour LUT, and `9C1E08B0` (section 14) is the panel
compositor. Neither is the 3D composite: together they are the menu/HUD layer drawn last into the frame, which
is why dropping them leaves the flat white base and why the "black quadrilateral" is one of their panels.

The base under both is the 3D output, and its brightness is set by the engine's own reduction chain. The tiny
probe (`vulkan_rottr_tiny_probe_frames`) over 420 s reads `1CBF1000`, `1CBF4000`, `1CBF7000`, `1E648000`,
`1D5A2000`, `1CC13000`: all 64 sampled words are exactly zero for frames 1-81 (before the first real frame),
and after that the words decode as garbage floats (`1CBF4000` stuck at `3.573e-43`, `1E648000` at `1.14e-38`,
`1CC13000` reaching `-inf`), i.e. the tiny HDR reduction targets hold bit patterns, not the luminance values the
engine samples next frame. This is the same failure class as the reference base's port 394
(`ssasr_resolve_readback_small`: "a resolve into a small 2D 8_8_8_8 texture (16x16 or less, 1x, not 1x1) read
back and written to the texture's guest memory in the guest's layout... its auto exposure read zeros: Icicle
Valley white"). That port lives in the deko3d engine; the Vulkan path in `sdk/src/graphics/vulkan` has no small
resolve readback at all, and the resolve census shows ROTTR resolving into them every frame (`rect=8x8
dest=1CBF1000 dest_fmt=37`, `rect=32x32 dest=1E648000 dest_fmt=6`, `rect=8x8 dest=1D5A2000 dest_fmt=32`).

A/B on the host GAMMA format (`gamma_render_target_as_unorm16=false`, hosted as `R8G8B8A8_SRGB` instead of
`R16G16B16A16_UNORM` plus an encode at resolve) moves the stuck frame from mean 123.9 to 120.1 and changes
nothing else, so double gamma is not the cause of the white.

One more fact from that run: the same bad frame is presented unchanged for 150 s (captures at 226, 251, 276,
301, 327, 352 and 377 s are mean 120.1, 49.1 % non-black, byte-identical statistics) while the emulator reports
18,596 presented frames of 18,600, so the game is not stalled: it is rendering a scene whose tone map is pinned
at one value and whose 2D layer sits on top.

### 15.1 What the defect looks like, frame by frame

`out/pc_runs/state_200s.png`: the 3D scene (the window panes at the right edge are the give-away) under a
full-screen soft white radial glow that saturates everything inside it. `out/pc_runs/stuck_frame_250s.png`:
the same composition thirty seconds later, the glow now masked by a large dark panel, presented unchanged for
the rest of the run. Geometrically the scene is right; what is wrong is the amount of light the post chain adds.

That is the shape of the reference base's ports 626-628 (`nier_resolve_level_readback`,
`nier_resolve_dest_levels`): NieR's brightness pyramid drew its small levels from level 0 of the full image, so
the exposure jumped and the picture went white; the fix gives the resolve destination texture its own mip
levels. Here the same chain is visibly broken on the guest side (section 15), so the next step is to port 628's
shape into `sdk/src/graphics/vulkan`: a resolve into a target that the game reads at a small level must land in
a host texture that carries the level, instead of the level-0 view.

## 16. Where every draw of a frame goes, and the cut tool

The frame census with formats (`vulkan_rottr_final_target_census_s`) counts a gameplay frame's draws by
target, format and pitch:

| target | format / pitch | draws |
| --- | --- | --- |
| `0x2D0` | 1 (8_8_8_8_GAMMA) / 1280 | 6527 |
| `0x388` | 1 (8_8_8_8_GAMMA) / 1280 | 1626 |
| `0x658` | 5 (16_16_16_16) / 640 | 925 |
| `0x388` | 0 (8_8_8_8) / 1280 | 150 |
| `0x689`, `0x68C`, `0x68D` | 3 (2_10_10_10_FLOAT) / 80 | 150 each (viewports 8x4, 20x12, 320x180) |
| `0x658` | 15, 7, 6, 14, 1, 0 / 80 | 56, 150, 50, 50, 50, 6 |

So the 3D scene is drawn into `0x2D0` as 8-bit gamma, the frame is composited in `0x388`, and the **whole
tone-map / exposure chain lives in `0x658`, which is viewed through seven different colour formats** — 16_16_16_16
fixed point, 16_16_16_16_FLOAT, 32_32_FLOAT, 16_16_FLOAT, 32_FLOAT, 8_8_8_8 and 8_8_8_8_GAMMA, all over the same
EDRAM range. The reference base treats exactly this as a bug class of its own (port 297, `asura_renut_view_sync_32bpp`:
every 32bpp view of one EDRAM range converted as the EDRAM holds the bits, latest alias by write sequence), and the
Vulkan path here creates one host image per (base, format, pitch) with the shared ownership transfer only running
when a target is needed for the current viewport — a 8x4 or 20x12 viewport can miss it entirely.

New diagnostic, `vulkan_rottr_skip_draw_base` (EDRAM base in tiles, decimal) and `vulkan_rottr_skip_draw_after`
(keep only the first N draws of a frame into that base, drop the rest, log the first four drops with the pixel
shader hash): cutting `0x388` (904) at 1-5 draws gives the raw buffer planes stacked with their own viewports
(mean 88-136, 56 % non-black) rather than a scene, so the composite is not the layer to bisect this way — its
tail passes are all load-bearing.

## 17. Where the white actually lives, and what the alias trace proves

Tools added this round: `rottr_alias_trace_base` (ownership-transfer log in `RenderTargetCache::ChangeOwnership`), `vulkan_rottr_capture_draw_base` / `_indices` / `_frame` / `_at_s` (per-draw dump of one target, up to 8 draws of a single frame, dumped at submission time under `rottr_draw<N>_<base>_<w>x<h>.ppm`).

### 17.1 The exposure chain is a scratch area inside the depth/scene region
`rottr_alias_trace_base=1624` (0x658), 320 s run, first 40 transfers of frame 303:

    388 f0 p16 msaa2  -> 658 f0 p1            tiles 658+2
    658 f0 p1         -> 658 f15 p1 (32_32_FLOAT)
    658 f15 p1        -> 388 f0 p16 msaa2
    658 f5 p8 msaa0   -> 658 f5 p8 msaa2      (MSAA expansion)
    658 f5 msaa2      -> 2D0 f1 p8 / 388 f3 / 000 f1 p16 msaa2
    658 f5 p8         -> 658 f6 p1 (16_16_FLOAT)
    658 f6 p1         -> 658 f15 p1 -> 658 f14 p1 (32_FLOAT) -> 658 f7 p1 (16_16_16_16_FLOAT)
    658 f7 p1         -> 658 f3 p4 (2_10_10_10_FLOAT)     tiles 658+2, 65A+2, 65C+44
    658 f5 p8         -> 688 / 68B / 68C / 68D            (the tiny 8x4, 20x12 levels)
    658 f3 p4         -> 000 f1 p16 msaa2                  tiles 658+48
    658 f5 msaa2      -> 000 f1 p16 msaa2                  tiles 7C8+56

So the "7 formats sharing 0x658" are one scratch chain: the game ping-pongs exposure/glare through 2-tile windows (f0 -> f15(32_32_FLOAT) -> f14(32_FLOAT) -> f7(16F) -> f3(2_10_10_10_FLOAT)), then feeds the tiny pyramid at 0x688..0x68D, and finally blends through the scene/depth region base 0x000. Ownership transfers are emitted for every step, and the transfer path uses UINT transfer formats (`GetColorOwnershipTransferVulkanFormat` -> R16G16B16A16_UINT / R32G32_UINT), i.e. bit-exact. Bit loss in ownership transfer is therefore ruled out as the cause.

### 17.2 The white is inside 0x388 at 1280x720, and it grows
`vulkan_rottr_all_targets_probe` sweep (60/120/240 s), attachment captures:

| target | 60 s | 120 s | 240 s |
|---|---|---|---|
| 388 1280x720 | mean 75.0, 100% non-black | mean 204.6 | mean 220.0 |
| 388 640x720 | mean 63/47/84 (G-buffer colours) | same | mean 46/62/38 |
| 2D0 1280x720 | 0.0 | 0.0 | 0.0 |

The 1280x720 0x388 dump is the on-screen symptom itself: a huge white radial glow centred slightly left of centre with a few window-pane pixels at the top right (`sweep_388_s3.png`). The glow is already inside the composite target, before any 2D overlay, and it saturates monotonically over the run. The 640-wide 0x388 view stays a plausible G-buffer, so only the 1280 composite's glow term is broken.

### 17.3 Resolves of the tiny chain do happen
`vulkan_submission_diagnostics=true`, 300 s: 158 `[resolve diagnostics]` lines, e.g.

    source_base=658 source_tiles=658+1x2 pitch=1 source_format=6  coord=32x32 dest=1D690000 copy_shader=5 dest_format=30
    source_base=002 source_tiles=002+1x1 pitch=2 source_format=7  coord=8x16  dest=1EDA2000 copy_shader=2 dest_format=32
    source_base=68D source_tiles=68D+1x64 pitch=1 source_format=0 coord=32x1024 dest=1D0F1000 copy_shader=0 dest_format=6

The `coord=8x16` / `dest_extent=32x16` pair is worth a second look (4x width mismatch between source rect and destination extent for a same-bpp format).

### 17.4 Ruled out this round
- `direct_host_resolve=false` (fall back to the EDRAM dump path instead of resolving from host images): screenshot spectrum identical to the default run (65.9 / 192.2 / 123.9 / 216.1 at 45/135/225/270 s). The direct-resolve path is not what breaks the picture.
- Per-draw attachment captures do not work as intended: the copies are recorded into the deferred command buffer, so all eight samples of a frame come back with identical statistics (mean 13.01). Bisecting the glow needs a different mechanism (drop-draw bisection worked before, capture does not).

### 17.5 Next target
The glow is produced by the glare/bloom levels that live in 0x689 / 0x68C / 0x68D (2_10_10_10_FLOAT, 8x4 / 20x12 / 320x180 viewports) and 0x658 f3 p4. Either the 2_10_10_10_FLOAT round trip (pack via `UnclampedFloat32To7e3`, read back through the resolve copy shader) is wrong, or a level is read at the wrong dimensions (the reference-base fixes for exactly this shape are port 626/627/628: a brightness pyramid level reading level 0, and the resolve target needing its own mip levels).
## 18. 小缓冲钳制对照 + LUT 跳过 + resolve 路径复核（2026-12-22 夜）

### 18.1 新增诊断：small resolve sanitizer
`vulkan_rottr_small_resolve_override`（0 关 / 1 钳制 / 2 清零），`vulkan_rottr_small_resolve_limit`（默认 1.0），
`vulkan_rottr_small_resolve_max_size`（默认 0x40000）。实现位置：`IssueCopy_ReadbackResolvePath` 的
`memcpy` 写回客户机内存之前（readback_resolve=full 路径的唯一出口），按 `RB_COPY_DEST_INFO.copy_dest_format`
解码 float16/float32 通道并钳制，NaN/Inf -> 0。

### 18.2 对照结果：钳制无效
`--vulkan_rottr_small_resolve_override=1 --vulkan_rottr_small_resolve_limit=1.0`，45/90/135/180/225 s 采样：
59.9/60.6/61.6、65.9/65.9/65.9、216.1、192.2、123.9 —— 与默认（65.9、192.2、216.1、123.9）几乎完全一致。
日志里确实钳到过值（`fmt=30 px=1536 ch=1 clamped=1072`、`fmt=32 px=1024 ch=4 clamped=64`），但屏幕无变化。
=> 小缓冲（暴露/泛光金字塔）里的满值不是白屏的直接成因。

### 18.3 跳过最终 3D LUT 调色：反而纯白
`--vulkan_rottr_skip_ps_hash=BFB0155E0F96EC1E`：45 s 直接 255/255/255（默认 65.9）。
=> 那一条绘制是最终写入者，它拿到的输入本身已经饱和；跳过时目标保持白色清屏值。不能作为"泛光/调色是病因"的证据。

### 18.4 resolve 路径复核：全部合法，无格式误选
158 条 `[resolve diagnostics]` 的 (copy_shader/dest_format) 分布：0/6 x70、2/32 x28、5/30 x28、6/17 x28、0/23 x4。
- 0/6：8_8_8_8 位等值，fast 32bpp 正确。
- 2/32：16_16_16_16_FLOAT 64bpp 位等值，fast 64bpp 正确。
- 5/30：k_16_FLOAT 走 full 16bpp（正确慢路径）。
- 6/17：2_10_10_10_FLOAT -> k_11_11_10 走 full 32bpp（正确）。
- 0/23：depth（copy_src_select=4，dest_format 被覆盖为深度格式 d24s8_float），fast 路径正确。
另外 `1D6D2000` 的 dest_format=17 是 **k_11_11_10**（11/11/10 UNORM 打包，不是浮点），
全 `FFFFFFFF` 就是 (1,1,1) 纯白，说明亮部提取这一级的**计算结果**就是满值，不是编码错。
`1D5A0000`（1280x720, dest_format=23）是**深度**解析目标，dump 出的 255/219/219 是深度字节，不是颜色。

### 18.5 结论与下一步
resolve 全链路（格式、shader 选择、字节形态）已排除；小缓冲钳制已排除；泛光 pass 已排除；调色 pass 是最终写入者。
剩下的唯一自洽解释：**场景 HDR 光照结果本身就是满值**，即像素/光照 shader 的输出在我们这里溢出。
下一步优先验证一个结构性缺口：本 SDK 的 Vulkan 纹理缓存里**不存在** Xenia 的
`RequestCopyOfDirtyRenderTarget`（脏 RT 被当作纹理采样前先解析回客户机内存）这一机制
（`grep -r "RequestCopyOfDirtyRenderTarget\|DirtyRenderTarget" sdk/src` 命中 0 处）。
若 ROTTR 的合成 pass 直接采样仍在 host image 里、尚未 resolve 的 640 宽场景目标，采样到的就是陈旧内存 -> 白。

## 19. 2026-12-22 深入：dump 命名修复 + 小缓冲实值 + 长跑时间线

### 19.1 dump 文件名不再互相覆盖
`CaptureDiagnosticColorAttachment` 现在按 `s{swEEP}_{base}_f{fmt}_p{pitch}_ms{msaa}_{w}x{h}.ppm` 命名，
并存 `slot_format_/slot_pitch_/slot_msaa_`（`render_target_cache.h` 数组 8→12）。
新增 cvar `vulkan_rottr_all_targets_base`（默认 -1）把 all-targets 扫描限制到某个 EDRAM base。

结果（同一帧、同一 base 的不同格式视图彻底分开）：
- `0x2D0 f0 p16 ms0 1280x720` = **一张干净的房间法线图**（墙、书桌、显示器、书架、台灯），mean 11.4/128.7/133.6，
  61 s 与 120 s 完全一致 → 几何与 G-buffer 正常。
- `0x2D0 f1 p16` 全 0（之前被误当成"0x2D0 全黑"）。
- `0x388 f0 p16 1280` = 75.0 @61 s → **220.1** @120 s（灰白）。
- `0x388 f1 p16 1280` = 29.6 @61 s → **182.0** @120 s，画面 = 白径向辉光 + 中间一块黑色矩形 → **这就是呈现到屏幕的那张**。
- `0x388 f3 p16 1280` = 255.0（恒定纯白）。
- `0x388 f2 p8 / f6 p8 640x720` = 62/46/84（半宽重解释视图，非独立渲染）。

### 19.2 小缓冲（曝光/泛光）里的实值：垃圾
新增 `vulkan_rottr_small_resolve_log`（只读不改）+ `vulkan_rottr_small_resolve_const_mode/const`（填常数）。
只读日志（`rottr_smalllog_20261222.log`，400 条，前 36 s）显示 guest 可见的 float 小缓冲里是垃圾：
`3.3032960971883414e31`、`-1.0048357318175369e36`、`1.452e15`、`-8111.95`、`517.45`… 且这些**常数逐帧重复**。
→ resolve 本身没写错格式，是**上游渲染进这些小目标的值就是垃圾**（或目标从未被写过）。

### 19.3 强制常数无效
`const_mode=1 const=0.18`：45/90/135/180 s = 59.6/60.4/61.9、同、187.3/189.0/190.0、同。
与 `override=2`（清零）几乎逐位相同 → **CPU 侧小缓冲内容不驱动画面亮度**。

### 19.4 长跑时间线（430 s，每 40 s 一张）
40 s / 80 s = 65.9 灰（Bink 片头）；120 s = 153.4（平滑灰径向渐变，137 色，**没有任何几何**）；
160 s = 192.2；200/240 s = 216.1；280 s = **0.0 全黑**；321/361/401 s = **237.1（2 色，整屏平白）**。
presenter 全程 50 fps（不是卡死，是画面本身没有几何）。

### 19.5 跳过场景累加/首绘只变暗
`--vulkan_rottr_skip_ps_hash=CF707A5B88F35BFC,C2F0EA19AE6FA2A7`：120 s = 135.5（默认 153.4）→ 只是变暗。

### 19.6 结论（本轮最大改判）
屏幕上**从第一帧 3D 起就只有一片巨大的柔和辉光、没有几何**，其亮度随曝光缓慢爬升（153→192→216）。
同一帧的 `0x2D0` host 侧 dump 是**完全正确的房间法线**，说明几何/GBuffer 没问题；
而合成 pass 采样到的"场景颜色"是黑的，只剩泛光可见。
→ 与 18.4 的 grep 结论合并：本 SDK 的 Vulkan 纹理缓存**没有 dirty render target 的 resolve-on-sample**
（Xenia 的 `RequestCopyOfDirtyRenderTarget` 在此完全缺失）。合成 pass 采样一张尚未写回 guest 内存的 RT，
读到陈旧/全零内容 → 几何消失；只有走小缓冲 resolve 的泛光留下来。
**下一步（结构性修法）**：在采样前把 dirty RT 解析写回 guest 内存（或先做"每帧把 live RT flush 进 guest 内存"的验证 hack）。
## 20. 2026-12-22：readback resolve 之后没有让纹理缓存失效（已修）

`sdk/src/graphics/vulkan/render_target_cache.cpp` 里 compute copy shader 那条 resolve 路径在写完后会调用
`texture_cache.MarkRangeAsResolved(copy_dest_extent_start, copy_dest_extent_length)`（第 1578 行）；
而 `--readback_resolve=full` 走的 `VulkanCommandProcessor::IssueCopy_ReadbackResolvePath`
只做了 `std::memcpy(destination, readback.mapped_data[...], written_length)`，**从未通知纹理缓存**。

后果：引擎把亮度缩减结果 resolve 到小目标（8x8 / 32x32）后，再把它当纹理采样时，纹理缓存里还是 resolve 之前的
host 副本（旧的/全零），曝光值因此是错的 —— 这正是基线 port 394（`ssasr_resolve_readback_small`，
"auto exposure read zeros → Icicle Valley white"）的同一类问题，只是发生位置在 Vulkan 的 readback 路径。

改动（已编译 rebuild40，7,246,520 字节，已拷进 `app/out/pc-linux`）：
- 新增 cvar `vulkan_rottr_resolve_marks_textures`（BOOL，默认 **true**，可关掉做 A/B）。
- memcpy 之后加 `texture_cache_->MarkRangeAsResolved(written_address, written_length)`。

效果（同参数 200 s，captura 45 s 一张）：
| 时刻 | 修前 | 修后 |
|---|---|---|
| 45 s | 59.6 | 0.0（本次启动偏慢，黑屏） |
| 90 s | 60.4 | 65.9 |
| 135 s | 187.3 | **101.9**（145 色） |
| 180 s | 192.2 | 192.2（47 色） |

→ 中段亮度从 187 掉到 102，说明这条路径确实在被采样、并且以前拿到的是错的；但画面仍是那片白径向辉光 +
黑色面板，白屏没有消除。**这是目前唯一一个既有实测改变、又符合基线修法形态的改动，保留为默认 true。**
下一步：这些小目标（8x8 / 32x32，`32_32_FLOAT` / `16_16_16_16_FLOAT`）resolve 出来的**内容本身**是
`3.3e31`、`-1.0e36` 这种垃圾（19.2），要查这些字的来源：是上游 shader 写坏，还是 resolve 的源/目标格式组合解错。
## 21. 2026-12-22 下午：泛光不是白源，最终那一笔只是搬运（三个新对照 + 一个探针）

### 21.1 `--readback_resolve=none`（回到默认 compute-copy 路径）
45/90/135 s 全黑（1 色），180 s = 179.4/180.6 灰（192 色）。空到画面前，比 full 路径更差
→ full 路径不是白屏成因，继续保留。

### 21.2 跳过泛光 PS `140CA5D1128FE5BC`（`--vulkan_rottr_skip_ps_hash`，hits=1 已确认生效）
45 s 黑、90 s 65.9、135 s **70.2（139 色）**，画面仍是**同一团光滑椭圆径向辉光**（`nobloom/captura_003_0135s.png`），
只比默认（101.9）暗，不出现任何几何。→ **白屏不是泛光铺出来的**，泛光只是把已有亮度再抬高约 30。

### 21.3 带 MarkRangeAsResolved 修复的 430 s 长跑（`run_long2_20261222.sh`，每 40 s 一张）
| t | 40 | 80 | 120 | 160 | 200 | 241 | 281 | 321 | 361 | 401 |
|---|---|---|---|---|---|---|---|---|---|---|
| mean | 66.6 | 66.6 | **88.8** | 190.0 | 216.2 | 123.9 | 244.0 | 0.0 | 236.5 | 236.5 |
| 色数 | 146 | 146 | 145 | 48 | 155 | 48 | 47 | 1 | 2 | 2 |
对比无修复的旧长跑：120 s 153.4 → **88.8**（修复有效），160 s 192.2 → 190.0，之后完全一致。
120 s 帧（`long2/captura_003_0120s.png`）与 135 s 是同一团椭圆辉光；241 s（`captura_006_0241s.png`）是
白底 + 一块巨大透视黑面片，右缘有几条细窗棂线。

### 21.4 探针：屏幕最终那一笔量的是什么
`--vulkan_rottr_probe_ps_hash=BFB0155E0F96EC1E`（150 s，`rottr_probebfb_20261222.log`）：
```
ps=BFB0155E0F96EC1E dest=388 fmt=0 pitch=1280 idx=3        <- 只有 3 个索引 = 一个三角形
tf0 type=2 addr=1D5A0000 fmt=6(8_8_8_8) tiled=1 pitch=40 size=1280x720
tf1 addr=1CC1D000/1CC1B000 fmt=6 tiled=0 pitch=8 size=256x2   (抖动 LUT)
tf2 addr=17C62000 fmt=18 tiled=1 128x128
tf3 addr=1D125000/1CC7E000/1CC75000 fmt=6 tiled=1 6176x7688   (虚拟图集)
tf0 bytes zero=0/256 min=DDDDDD00 max=E4EBF100 mean≈3744499566
```
tf0 = `1D5A0000` 的客户机字节就是 0xDD/0xE0–0xF1（≈221–235 的浅灰），**没有黑、没有几何**。
命中间隔约 1.2 s（该阶段约 1 fps，仍在加载）。

结论：屏幕那一笔（3 顶点）只是把 `1D5A0000` 里的浅灰搬到 `0x388` 再交给 presenter。
白不是泛光加的（21.2）、不是 2D UI 辉光（跳泛光后形态不变）、不是最终调色（18.3），
而是**更上游的 3D 绘制/合成写进 0x388（1626 draws/帧）时就已经是浅灰**。

### 21.5 下一步
按 PS 哈希统计每帧写入 `0x388` 的 1626 次绘制"谁把目标推过 200"，用 `vulkan_rottr_skip_ps_hash` 逐组
去掉，直接定位过曝写值者；并用 `--vulkan_submission_diagnostics=true` 确认 `1D5A0000` 的 resolve 源
（是 0x388 自反还是 0x2D0），以区分"合成过曝"与"场景色从未进入合成"。
## 22. 2026-12-22 下午续：三个硬事实（帧率 / 前台缓冲实值 / 最终那笔采的是深度）

### 22.1 这台机器只有 llvmpipe：guest 帧率 1.0–1.5 fps
```
[2026-12-22 15:24:27] Vulkan Info: [0] llvmpipe (LLVM 22.1.2, 256 bits)     <- 唯一的物理设备
```
用 `--vulkan_rottr_dump_guest_frames=1 --vulkan_rottr_guest_dump_s=N` 打帧号实测：
- `readback_resolve=full`：frame 209@15:23:13 → frame 222@15:23:26，**13 帧 / 13 s ≈ 1.0 fps**
- `readback_resolve=none`：frame 132→171，**39 帧 / 35 s ≈ 1.2 fps**
- `async_shader_compilation=true`：frame 123→162，**39 帧 / 38 s ≈ 1.0 fps**（没有帮助）

之前记录的 "presenter ~50 fps / 17999 of 18000" 是**presenter 重复呈现同一帧**，不是 guest 帧率。
→ 430 s 的长跑只有约 600 个 guest 帧；这个时间尺度下"画面停在白色"完全可能只是**游戏还没推进到下一状态**，
不再是"画面算错"的证据。llvmpipe 上每帧 8000+ 次绘制（2D0 6527 + 388 1626）就是这个量级。

### 22.2 前台缓冲（presenter 真正显示的客户机内存）逐帧实值：游戏自己在做淡入
`rottr_fbdump_20261222.log`，frame 209–222：
```
109 125 143 160 176 191 202 210 214 217 218 218 218 189   (frontbuffer@1C301000/1BF61000 的 R 均值)
```
13 帧内从 109 平滑爬到 218 并保持，然后回落。这是**游戏自己写进前台缓冲的淡入/淡出**，
不是我们的 resolve / copy 造成的（两条缓冲轮换，值同步）。前台缓冲是 tiled 的，
线性 dump 出来是横条纹（`fb12_front.png`），只能看均值。

### 22.3 一帧的 resolve 全表（`rottr_rdiag3_20261222.log`，82 条）
| 次数 | 源 base/src_select | 目的 | 格式 | 尺寸 |
|---|---|---|---|---|
| 14 | 658/0 | 1CC13000 | 32 | 64x1 |
| 14 | 658/0 | 1FA48000 | 6 | 32x32 |
| 13 | 000/4 (深度) | 1E1A0000 | 23 | 3072x1024 |
| 13 | **388/0** | **1F6B0000** | 6 | **640x360** |
| 13 | 688/0 | 1D6CC000 | 17 | 96x48 |
| 4 | 000/4 (深度) | **1D5A0000** | 23 | 1280x720 |
| 4 | **2D0/0** | **1C301000** | 6 | 1280x720 |
| 4 | 2D0/0 | 1D938000 | 6 | 1280x720 |
| 3 | 2D0/0 | 1BF61000 | 6 | 1280x720 |

即：3D 合成 `0x388` 以 **640x360** 解析给 `1F6B0000`；前台缓冲 `1C301000/1BF61000` 来自 **`0x2D0`**；
`1D5A0000` 只有**深度**解析写进去。

### 22.4 最终那一笔采的是深度缓冲（新疑点）
`--vulkan_rottr_probe_ps_hash=BFB0155E0F96EC1E`：
```
ps=BFB0155E0F96EC1E dest=388 fmt=0 pitch=1280 idx=3
tf0 addr=1D5A0000 fmt=6(8_8_8_8) tiled=1 pitch=40 1280x720
tf0 bytes min=DDDDDD00 max=E4EBF100
```
`1D5A0000` 唯一的写入者是 `000/4 -> 1D5A0000 fmt=23`（深度解析），却被按 8_8_8_8 颜色取样。
要么这一帧游戏本来就该在 `1D5A0000` 上有一份颜色（那么**我们少做了一次颜色解析**），
要么这个 pass 是次要层。这是目前唯一还没被排除的结构性可疑点。

### 22.5 结论
1. 本地全部实验都在 **llvmpipe（软件 Vulkan）1 fps** 下做的；这一条足以解释"画面几十年不变"。
   想真正判断 3D 是否正确，必须先让 guest 跑到真 GPU（WSL 里 mesa 26.2.4 没打包 dzn，
   `/usr/lib/x86_64-linux-gnu/libvulkan_dzn.so` 不存在；本 fork 的 CMake 只有 pc-linux 和 switch 两条路）。
2. 白色不是泛光/调色/小缓冲造成（§18、§21），也不来自 resolve 错写（§22.2）；
   前台缓冲的亮度是游戏自己逐帧写进去的淡入曲线。
3. 下一优先：确认 `1D5A0000` 应不应该同时有一份颜色解析（`000/0 -> 1D5A0000`），
   以及 `0x388 -> 1F6B0000 640x360` 这条"把 1280 合成缩成 640x360"的解析是不是游戏本来要的。
## 23. 2026-12-22 傍晚：推翻 §19.3 —— 小缓冲内容**确实**驱动画面（前提是纹理缓存要失效）

### 23.1 关键发现：旧"强制常数无效"的结论作废
§19.3 用 `small_resolve_const_mode=1 const=0.18` 得到"与清零完全相同"，据此判定小缓冲不驱动亮度。
那批实验跑在 `MarkRangeAsResolved`（§20）之前：resolve 写回客户机内存后纹理缓存仍是旧副本，
所以**替换出来的值根本没被采样到**。§20 修复默认开启后重跑同一组 cvar：

| 配置（均带 mark 修复） | 60 s | 120 s | 180 s | 唯一色数（120 s） |
|---|---|---|---|---|
| 基线 | 66.6 | 88.8 | 190.0 | 145 |
| `small_resolve_const_mode=1 const=0.18` | 60.2 | 137.6 | 192.4 | **420** |
| `small_resolve_override=1 limit=1.0`（钳到 ±1） | 66.2 | 101.6 | 189.6 | **632** |

色数从 145 涨到 420–632，120 s 帧里开始出现可辨认的块状结构（浅青色矩形、斑点区、右上亮方块），
`const018b/captura_002_0120s.png` 与 `clamp1b/captura_002_0120s.png` 可对比 §22 那张纯辉光。
→ 曝光/泛光金字塔的 guest 可见内容**是**画面亮度的一个真实输入，之前否掉它是错的。

### 23.2 仍然存在的大问题
无论怎么钳，画面主体仍是一个横跨全屏的柔和椭圆辉光（中心偏下），几何只以边缘细线和色块形式露出。
说明：泛光/亮部提取那一级的输入整体饱和（§18.4 已测到 `1D6D2000` 全 `FFFFFFFF` = 满值），
所以每一级 pyramid 都是满值，钳制只能压平，不能恢复结构。

### 23.3 下一步（收窄到菜单这一层）
菜单 = `9C1E08B0`（UI 合成，源 `1B3C0000` 1024x1024 图集，写 `0x2D0`）+ 被泛光盖住的 3D 房间。
要先把菜单文字/面板从白里救出来，须做两件事之一：
1. 让亮部提取的输入不再饱和（查 `1D6D2000` 那一级的源：它是由 `0x658` HDR 视图降采样来的，
   若 `0x658` 的 16_16_16_16 视图本身是垃圾值，问题在 HDR 写入侧）。
2. 或先把泛光整条链在菜单期关掉（`skip_ps_hash` 已能切 `140CA5D1`），确认 9C1E 的 UI 层自身是否正确。
## 24. 2026-12-23：3D 画面修好 —— 罪魁是"深度雾 pass + 空遮罩"，守卫已入库

### 24.1 结论先行
3D 场景从"整屏灰白 + 大椭圆"变成**正常渲染的游戏画面**（地图墙、剪报板、自行车、老板椅、
笔记本蓝屏、台灯、书架、地毯，逐帧随镜头变化）。原因是**一条 pass**：

| 项 | 值 |
|---|---|
| 像素着色器 | `ps=6552BFF0A8D3AC16`（1280x720，60 索引，`blend=06010601`） |
| 顶点着色器 | `FBD10178B2E566DE` |
| 目标 | `0x388`，`format=12`（`k_2_10_10_10_FLOAT_AS_16_16_16_16` → vk97 RGBA16F），`pitch=1280` |
| 采样 | `tf0=1EDA0000`（深度 `k_24_8_FLOAT`，1280x720）、`tf1=1F4D0000`（`k_16_16_FLOAT` 640x360）、`tf2=1F6B0000`（`k_16_16_16_16` 640x360 大气遮罩）、`tf3=1B8CA000`（256x256） |

### 24.2 位置精确到帧内第 27 条
用 `vulkan_rottr_hdr_chain_s` 逐槽读回 `0x388` 的 HDR 面原始浮点：

- 第 1–26 条（含延迟光照合成 `EB483070BEC9F372`）：`raw_mean 0.310/0.135/0.045`，`min 0.000`，`max 4.8` → **正常场景**
- 第 27 条（就是上面这条 ps）：读回 `raw_min` **恰好 16.000**，`mean 16.6`，`max 25.6` → **整面被压成常量**

### 24.3 反汇编与常量：为什么是 16
`dump_6552BFF0A8D3AC16.ucode.txt` 的收尾是
`mad r3.xyz_, r3.xyzz, c255.zzzz, c254.zzzz` + `max oC0, r3, r3`，即
`oC0.rgb = mask * c255.z + c254.z`。新增 `[ROTTR fog const]` 直接从
`XE_GPU_REG_SHADER_CONSTANT_256_X` 读像素常量，实测：

```
c26  = 0.200003 / -2.93e-06 / -1.0000305 / 1.0000305   (深度线性化)
c132 = 0.01 / -0.1 / 262016 / 0
c254 = 1 / 0.25 / 16 / 0                                ← c254.z = 16
c255 = 0.03125 / -1 / 0.5 / -0.25                       ← c255.z = 0.5（1280→640 缩放）
```

`c255.z = 0.5`、`c254.y = 0.25` 正好对上 1280→640 的采样缩放与半像素偏移，
说明这组常量确实属于本 pass，`+16.0` 是它自己带的。

于是：**遮罩为空 → 输出 rgb 恒为 16、alpha ≈ 0.031 → `dst * SRC_ALPHA` 把场景乘没，
再叠上 16**，这就是"灰底 + 椭圆"的全部来源（椭圆来自后续泛光/调色叠加）。

### 24.4 遮罩确实是空的
在纹理加载路径新增 `[ROTTR fog mask]`（按 guest 页 `1F6B0` + `k_16_16_16_16` + 640x360 命中），
把 1.8 MB 里的 640x360 数据 untile 后统计：

```
all_zero=0.00% red_zero=100.00% mean=0.0/0.0/0.0/2048.0 min=0/0/0/2048 max=0/0/0/2048
```

RGB 全 0、alpha 恒为 `2048/65535 = 0.03125`（正好等于 `c255.x`）。
同时新增 `[ROTTR fog depth]` 证明深度是好的：`zero=0.00% nonzero=100.00% saturate=0.00%`，
所以**不是深度解码问题，是这张遮罩没被填**。

### 24.5 修复：内容驱动的守卫（默认开启）
`sdk/src/graphics/vulkan/command_processor.cpp` 新增 cvar
`vulkan_rottr_skip_empty_fog_pass`（默认 `true`）：

- 命中 `ps=6552BFF0A8D3AC16` 时，每帧检查 `1F6B0000` 起 1.8 MB 的遮罩（每 4096 字节采样一次）
- 非零样本 ≤ 4 → 认为这一帧没有真正的大气遮罩，直接丢掉这条 draw（`[ROTTR fog guard]`）
- 有真实内容时照常绘制，游戏内的大气层不受影响

### 24.6 实测
| 场景 | 修复前 | 修复后 |
|---|---|---|
| 游戏内 48 s | 67.9 / 158 色（灰底 + 椭圆） | 53.4 / 182 色 |
| 游戏内 96 s | 67.9 / 158 色 | 34.6 / 183 色 |
| 游戏内 121 s | 67.9 / 158 色 | 62.4 / 193 色 |
| 游戏内 169 s | 67.9 / 158 色 | 34.7 / 208 色 |
| 游戏内 206 s | 67.9 / 158 色 | 31.9 / 182 色 |

210 s 连跑、镜头跟随漂移，全程无整屏灰白、无冻结。

### 24.7 仍未解决
1. **菜单/开场吸引画面偏暗**：该状态下这张遮罩确实没被填（守卫会跳过整条 pass），
   画面结构正确但缺少那层暖光。根因是"谁该把遮罩 resolve 到 `1F6B0000`"还没找到 ——
   `[ROTTR copy op]` 里写 `1F6B0000` 的四条解析全是 8-bit 目标格式（`dest_fmt=6/7/2`），
   没有一条是 64bpp，说明真正的遮罩写入缺失。
2. **游戏内偶发大块纯黑面片**：一块随镜头转动的 3D 几何（疑似体积光/投影锥）渲染成不透明黑。

### 24.8 本轮新增诊断 cvar（均已编译进 `librexgpu-xenos.so`）
`vulkan_rottr_hdr_chain_s`、`vulkan_rottr_all_targets_probe`、`vulkan_rottr_all_targets_base`、
`vulkan_rottr_skip_empty_fog_pass`；日志 tag：`[ROTTR hdr chain]`、`[ROTTR hdr stats]`、
`[ROTTR fog mask]`、`[ROTTR fog depth]`、`[ROTTR fog const]`、`[ROTTR fog guard]`、
`[ROTTR copy op]`、`[ROTTR rt created]`。

## 25. 2026-12-23（续）：0x388 的 pass 清单，以及“把所有吃空遮罩的 pass 全砍掉”为什么不成立

### 25.1 0x388 到底由多少种像素着色器画
`--vulkan_rottr_log_draws_to_base=904`（0x388）跑 215 s，去重后 **91 条** distinct ps。关键几条：

| n | ps | fmt/pitch | idx | 采样 |
|---|---|---|---|---|
| 5 | `A59C933749039366` | 2 / 640 | 30 | tf2=`1F6B0000` **f6**（8-bit）640x360 |
| 6 | `BF8809C59DB3F666` | 2 / 640 | 24 | tf2=`1F6B0000` **f6** 640x360 |
| 54 | `6552BFF0A8D3AC16` | 12 / 1280 | 60 | tf2=`1F6B0000` **f26**（`16_16_16_16`）640x360 ← 上一轮那条雾 pass |
| 55 | `269861D7E7729649` | 12 / 1280 | 120 | tf2=`1F6B0000` **f26** 640x360 |
| 56 | `5A17E4555E246566` | 12 / 1280 | 44 | tf2=`1F6B0000` **f26** 640x360 |
| 78 | `BB2AD53896FFC382` | 12 / 1280 | 102 | tf2=`1F6B0000` **f26** 640x360 |
| 52 | `EB483070BEC9F372` | 12 / 1280 | 24 | 延迟光照合成（`17D4F000` 4x4 哑纹理 + `1AC1C000`） |
| 62 | `BFB0155E0F96EC1E` | 0 / 1280 | 3 | 最终调色（`1D5A0000` + 3D LUT `17C62000`） |
| 71 | `1C655FDBDDB1E69D` | 1 / 1280 | 12 | UI 图集 `1B3C0000` 1024x1024 |

**同一个客户机地址 `1F6B0000` 被两种格式读**：n=5/6 按 **f6（8-bit RGBA，640x360，921,600 B）**读，
n=54/55/56/78 按 **f26（16_16_16_16，640x360，1,843,200 B）**读。相邻的 640x360 小缓冲还有
`1F4D0000`（f31 `16_16_FLOAT`）、`1F5C0000`（f6），与 `1F7A0000` 只隔 0xF0000 字节——正好是 8-bit 版的容量。
也就是说这块是**半分辨率暂存池**，同一地址在不同 pass 里按不同格式重写；64bpp 那一版在本移植里从没被写过
（`[ROTTR copy op]` 里写该地址的 4 条解析 `dest_fmt=6/7/2`，全是 8-bit）。

### 25.2 实验：把吃空遮罩的 pass 全部砍掉
把守卫从“只认 `6552BFF0A8D3AC16`”扩展为“任何 tf0..tf3 以 f26 640x360 采 `1F6B0000` 的 draw，只要遮罩为空就丢”，
跑同一个 215 s 脚本：

- **好处**：152–202 s 那块“左半屏倾斜纯黑面片”**消失**（暗像素占比从 54.6 % 回到 17 %）。
- **代价**：整帧掉到 **mean 16.4**、只剩几何轮廓（书房可辨认但极暗，台灯不亮、泛光没有），
  也就是把那层大气/体积光一起砍了；20 s 前的菜单态同理。

结论：**遮罩缺失是根因，跳过只是止血**。n=55/56/78 不是垃圾 pass，它们负责大气与体积光的加光；
n=54 负责那份 `+16` 的雾面。空遮罩时它们全都输出常量，于是要么整面 16、要么纯黑面片。

### 25.3 因此最终形态
- `vulkan_rottr_skip_empty_fog_pass`（默认 **true**）：只砍 `6552BFF0A8D3AC16`，保住画面亮度（58–63）；
- `vulkan_rottr_skip_empty_fog_samplers`（默认 **false**）：砍所有吃空遮罩的 draw，用于取证／需要“无黑块但偏暗”时手动开。

### 25.4 下一步该查什么
1. `1F6B0000` 的 64bpp 版本由谁写：需要在 `IssueCopy()` 里按目标地址过滤，把 4 条 8-bit 解析的**源 EDRAM base / 格式**
   打出来，判断是“少了一次 64bpp 解析”还是“格式映射把 64bpp 解析成了 8-bit”。
2. 顺带确认 `1F7A0000` 是否被同一批 64bpp 解析覆盖（若覆盖，说明地址布局本身说明这块池子是 8-bit 的，
   那 f26 的 fetch 才是错的，需要在纹理缓存里对这块地址强制按 f6 解码）。
3. 黑面片（`BB2AD53896FFC382` 一类）在遮罩补上后应自动消失，不必单独修。

## 26. 2026-12-23 下半场：`1F6B0000` 到底谁在写，以及一个真正被修掉的同步 bug

§25 留下的问题是“64bpp 遮罩没人写”。这一轮先把“有没有人写”变成数据问题，结论是：**有人写，而且写的是浮点格式**；
顺带在自家 readback resolve 路径里挖到一个真实的同步 bug，已修。

### 26.1 解析侧取证：目标 `1F6B0000` 的源与格式

`render_target_cache.cpp` 里本来就有一条 `[ROTTR 1F6B0 resolve checkpoint]`（只在 `--vulkan_submission_diagnostics=true` 时输出），
这次把它读了出来。`CopyDestFormat` 与 `ColorRenderTargetFormat` 共用同一套枚举值，所以 `dest_fmt` 不能当“8-bit”看：

```
copy op n=3  base=388 pitch=640 fmt=0  dest_fmt=6  dest_base=1F6B0000
             → checkpoint src_select=0 source_base=388 source_fmt=0 dest_fmt=6 dest=1F6B0000+000F0000
copy op n=4  base=388 pitch=640 fmt=2  dest_fmt=7  dest_base=1F6B0000
             → checkpoint source_base=388 source_fmt=2 dest_fmt=7 dest=1F6B0000+000F0000
```

即：**源永远是 HDR 合成面 `0x388`**，分辨率 640 宽，`dest_fmt=6` = `k_16_16_FLOAT`，
`dest_fmt=7` = `k_16_16_16_16_FLOAT`，extent `0xF0000` = 983,040 B = 640×384×4（pitch 对齐到 384 行）。
所以 §25 里“写该地址的全是 8-bit 解析”是**读错了枚举**；这块池子是按 **16-bit 浮点**写的。

### 26.2 生产侧取证：内存里确实有东西

新增 `vulkan_rottr_probe_1f6b0`（诊断用，默认关）：在 readback resolve 把结果 `memcpy` 进客户机内存之后，
若写入区间覆盖 `1F6B0000`，就把这 640×360 区域按 RGBA8 直读出来存 PPM 并统计。

```
[ROTTR 1F6B0 producer] n=1 dest=1F6B0000 len=983040 nonzero=98.33% mean=236.1/0.0/0.0/0.0  max=247/0/0/0
[ROTTR 1F6B0 producer] n=2 dest=1F6B0000 len=983040 nonzero=98.33% mean=188.8/0.0/0.0/0.0  max=192/0/0/0
[ROTTR 1F6B0 producer] n=3 dest=1F6B0000 len=983040 nonzero=98.16% mean=19.9/68.6/54.8/37.6 max=247/255/245/220
[ROTTR 1F6B0 producer] n=4 dest=1F6B0000 len=3768320 nonzero=99.81% mean=33.5/110.2/85.3/55.0 max=254/254/246/171
```

- n=1/n=2 只有 R 通道有低位字节（`16_16_FLOAT`：半浮点的低字节），正是“雾/密度遮罩”该有的样子；
- n=3/n=4 是 64bpp 浮点拷贝（按 RGBA8 直读会看到交错的半浮点字节）。

**所以 §25 里“按 16bpp untile 全 0”不是内存空，而是取样时机太早**：那几条 640×360 解析在本移植里从 **frame≈103** 才开始
（此前是标题/吸引画面，池子还没被填），而当时的 `[ROTTR fog mask]` 探针挂的是 `load_base`，正好在第一批解析之前。

### 26.3 真正修掉的 bug：readback resolve 没有报告“这段被写过了”

`IssueCopy_ReadbackResolvePath()` 用 CPU 把 resolve 结果 `memcpy` 进客户机内存，然后只调了
`texture_cache_->MarkRangeAsResolved()`（纹理侧记账），**从来没调 `shared_memory_->RangeWrittenByGpu()`**。
而纹理上传读的是 shared memory 镜像、脏页靠这个调用置位。结果就是：

- 客户机内存里 `1F6B0000` 已经是彩色/浮点数据；
- 采样它的 pass 上传到的仍是**镜像里的旧零**；
- 于是遮罩“看起来是空的”，`6552BFF0A8D3AC16` 走常量分支 → 整面 16.0；其余大气 pass 输出纯黑面片。

修复：`vulkan_rottr_resolve_range_written`（默认 **true**），memcpy 之后
`shared_memory_->RangeWrittenByGpu(written_address, written_length);`。
同时把雾守卫的空判从 shared memory 镜像改成读**客户机内存**（`memory_->TranslatePhysical`），
不再被镜像的滞后误导。

### 26.4 格式假设的对照实验（四个模式，全都要看一眼再否）

`vulkan_rottr_1f6b0_linear8`：0=不动 fetch（默认）、1=线性 8-bit、2=tiled 8-bit、3=`16_16_16_16_FLOAT`、4=`16_16_FLOAT`。
同一套 150 s 脚本（含 `input_script_sticks=105` 让镜头漂移）：

| 模式 | mean 走势 | 画面 | 结论 |
|---|---|---|---|
| 0（默认，仅加 range-written） | 58–63 | 完整书房，偶发黑面片 | **保留** |
| 1 线性 8-bit | 48.6 恒定 | 上下错行条带（pitch/摆位不对） | 否 |
| 2 tiled 8-bit | 23 → 62.6 | 结构完全正确、但**整帧红/橙色罩** | 否（但证明“读到了东西，只是量纲不对”） |
| 3 `16_16_16_16_FLOAT` | 26.3 | 品红块状撕裂 | 否 |
| 4 `16_16_FLOAT` | 67.9 / 9.3 | 一半是旧的白椭圆辉光回归 | 否 |

关键信息：模式 2 能把黑面片消掉、画面结构全对，只是颜色被“当成 8-bit 颜色”读成了红罩——
说明池子内容存在且被采样到了，**问题在量纲/布局，不在“没人写”**。

### 26.5 下一个可验证的假设

守卫在 mode3 跑里仍会在 **frame 110–113** 报“空”，而那批解析在别的跑里是 frame 103 开始写。
两者相差不到 10 帧，最可能是**同帧内的顺序问题**：雾 pass 在解析之前执行，读的是上一帧的池子；
若某帧池子恰好在 pass 之后、解析之前被别的东西清过一次，就会周期性出现“空 + 黑面片”。
下一步：给每次写 `1F6B0000` 和每次雾 pass 都带上 `frame_current_` 打点，先把“同帧前后次序”钉死，再决定是改顺序还是补一次预填。
## 27. 2026-12-23 晚场：黑面板锁定在 UI 层（0x2D0 → 9C1E08B0），并修好一个"抓不到"的诊断

菜单/开场画面（~80 s）现在的实测是 mean **35.1**（暗 24.6%），比上一版入库的 16.6 亮了一倍多，
但中间那**块黑矩形**一直在。这一轮把它的归属钉死了。

### 27.1 黑矩形不是大气 pass 写的

把 `0x1F6B0000` 池子剩下的三个消费者一起丢掉：

`--vulkan_rottr_skip_ps_hash=269861D7E7729649,5A17E4555E246566,BB2AD53896FFC382`

80 s 画面**完全一样**（黑矩形边缘略有差别，均值同级）。加上 §26 已经丢掉的 `6552BFF0A8D3AC16`，
四个读 `k_16_16_16_16` 遮罩的 pass 全部排除。

### 27.2 黑矩形属于 UI 层：`9C1E08B0A3E866BC`

`--vulkan_rottr_skip_ps_hash=9C1E08B0A3E866BC`：**黑矩形消失，同时整层 UI 一起消失**，
画面回落到"没有 UI 叠层"的暗底 3D（就是上一版入库的 17 号图那种状态）。
即：黑矩形是 UI 层里的一笔，`9C1E08B0` 是把 0x2D0 这一层压进画面的合成 pass。

### 27.3 菜单态 UI 层里到底有几笔

`--vulkan_rottr_log_draws_to_base=720`（0x2D0=720）一次跑出 **56 个不同的 pixel shader**：

- `9C1E08B0A3E866BC` idx=300（合成，早期 fetch 全是 `17ACA000` 1x1 dummy）
- `1C655FDBDDB1E69D` idx=56 tf0=`1B3C0000` 1024x1024 f6（图集）
- `85CB342FE25698B9` idx=6 tf0=`1B7E0000` 256x64 **f50=`k_8_8_8_8_AS_16_16_16_16`**；另一笔 tf0=`1B838000` 256x64 **f51=`k_DXT1_AS_16_16_16_16`**
- 之后 30 多笔 fmt=0/pitch=1040 或 1280、idx 上千的 UI 绘制，tf 覆盖 f51/f18/f60/f49
  （`fetch` 枚举已核对：50/51 是 `_AS_16_16_16_16` 变体，不是 DXT4_5/DXN；宿主格式表里
  `k_8_8_8_8_AS_16_16_16_16 → R8G8B8A8_UNORM`、`k_DXT1_AS_16_16_16_16 → BC1` 都已注册，不是"格式没实现"）

### 27.4 一个真正的诊断 bug：逐 draw 抓图为什么一直抓不到

`vulkan_rottr_capture_draw_base/indices` 的激活条件是"**每帧第一笔**（`capture_draw_count==1`）
时判断 `elapsed >= at_s`"。实测这条路里 `frame_current_` 在**一次 submission 内部不前进**，
于是 `count==1` 永远只发生在启动瞬间（elapsed≈0），条件永远不成立 —— 所以之前任何 `at_s=78/80`
的逐 draw 抓图都是**静默无输出**，不是"那一帧没有绘制"。

修法：改成"观察到的时间够了就激活，并从 0 开始计数"（`vulkan_rottr_log_draw_frame_*` 的实现），
同时保留 `at_s` 语义。新诊断验证有效，第一次就把 78 s 的整帧抓下来了。

### 27.5 78 s 那一帧的真实结构（800 笔，cap 打满）

`--vulkan_rottr_log_draw_frame_base=-2 --vulkan_rottr_log_draw_frame_at_s=78 --vulkan_rottr_log_draw_frame_max=800`：

- 开头 `0x658` 两笔 3 索引小 pass（`1F5C0000` f7 640x360）；
- 进 `0x388` 后先一笔 2304 索引、tf0=`1EDA0000`(f23 深度) 的 pass；
- 接着 **24 索引的后处理族**：`8292ACE6/2A04E07A/1C9D4108`，tf0=深度 `1EDA0000`、tf1=`1F138000` 1280x720 8-bit，blend `01010101`，在 388 上叠了 10+ 次；
- 场景几何：`8DBECE03F53C197C` idx 14322/31806/4416，tf0=`17F16000` 128x64 f18；
- `C710E56E2C17AB6D`（PBR 光照）idx 810/1956；
- **大批 `ps=0000000000000000`、idx=1、blend 07060706 或 06010601 的绘制**（各 20+ 笔），
  tf0 分别指向 `1AC24000`(128x128 f51) 与深度 `1EDA0000` —— 这些零 ps 单索引绘制是当前最可疑的一族；
- `0x2D0`（UI 层）在这一帧里**一笔都没有**，说明 80 s 时 UI 层不是每帧重画，而是**留在 EDRAM 里被合成**。

### 27.6 下一步（可直接照做）

1. 用新诊断把 `at_s=79/80/81` 各抓一帧，确认零 ps 单索引那一族是否每帧都在、以及 `0x2D0` 到底在哪一帧被重画；
2. 对 `9C1E08B0` 做"合成源 0x2D0 的内容 dump"（现在 `capture_2d0_s` 的落盘路径复用了 slot0 的名字，容易看错目标，先修路径再判读）；
3. 若要继续二分黑矩形归属，用 `vulkan_rottr_skip_ps_hash` 的逗号列表按 §27.3 的 56 个 hash 分批丢，每批 100 s。