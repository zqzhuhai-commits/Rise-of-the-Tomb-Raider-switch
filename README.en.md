# Rise of the Tomb Raider (Xbox 360) — static recompilation port to Switch / native PC

<p align=center>
  <a href="README.md"><img src="https://img.shields.io/badge/中文-lightgrey?style=for-the-badge" alt="中文版"></a>
  <a href="README.en.md"><img src="https://img.shields.io/badge/English-brightgreen?style=for-the-badge" alt="English version"></a>
</p>

<p align=center>
  <img src="docs/imgs/16-gameplay-202s.png" width="32%" alt="3D scene rendering in game, 202 s, lamp and bloom present">
  <img src="docs/imgs/15-gameplay-163s.png" width="32%" alt="3D scene rendering in game">
  <img src="docs/imgs/13-scene-draw12.png" width="32%" alt="3D scene draw replay">
  <img src="docs/imgs/07-cg-ok-40s.png" width="32%" alt="Bink video playing">
</p>

<p align=center><sub><b>Left</b>: in-game 3D after the <b>2026-12-23 fix</b> — map board, clippings, bicycle, office chair, laptop, lamp, bookshelf, rug. <b>Middle</b>: a single scene draw replayed (geometry, textures, depth all correct). <b>Right</b>: Bink video plays correctly.<br>
The 3D scene now composites; a dark menu state and one black quad remain, see below.</sub></p>

---

## 2026-12-24: title logo, main menu, and gameplay at last (PC debug ring)

<p align=center>
  <img src="docs/screenshots/2026-12-24-noinput-title-54s.png" width="32%" alt="Title screen with the RISE OF THE TOMB RAIDER logo">
  <img src="docs/screenshots/2026-12-24-noinput-menu-195s.png" width="32%" alt="Traditional Chinese main menu with 8 entries and save info">
  <img src="docs/screenshots/2026-12-24-gameplay-230s.png" width="32%" alt="Prologue snow scene: objective banner composited over the 3D scene">
</p>

<p align=center><sub><b>Left</b>: 54 s — the title screen finally draws: `RISE OF THE TOMB RAIDER` logo, study background and "press start".
<b>Middle</b>: 195 s — the full Traditional Chinese main menu (8 entries, save info, Y/X hints).
<b>Right</b>: 230 s — the playable prologue (Siberian ice wall), UI objective banner correctly composited over 3D.</sub></p>

<p align=center>
  <img src="docs/screenshots/2026-12-24-gameplay-347s.png" width="52%" alt="Prologue 347 s: Lara descends the ice wall, terrain shows diagonal noise">
</p>

<p align=center><sub>The same segment pushed to 347 s: Lara descends the ice wall, input and camera follow work. Known visual defects are listed below.</sub></p>

**Reached this round**: one cold start now reaches a playable prologue segment (title → autosave toast → main menu → load → snow climb), with UI text and sprites composited over the 3D scene. Evidence for the render path (front-buffer resolve ordering versus UI draws, full-frame write-back into guest memory) is in
[docs/MENU-UI-FRONT-ORDER-2026-12-24-zh-en.md](docs/MENU-UI-FRONT-ORDER-2026-12-24-zh-en.md) and
[docs/GAMEPLAY-2026-12-24-zh-en.md](docs/GAMEPLAY-2026-12-24-zh-en.md).

**Known visual defects (in progress)**

1. Large diagonal hatch/dither noise over every mountain and snow surface. A/B testing on 2026-12-24 with `--gamma_render_target_as_unorm16=false` removed (ramonDias07's suggestion, [issue #1](https://github.com/zqzhuhai-commits/Rise-of-the-Tomb-Raider-switch/issues/1)) produced an identical image (mean RGB within 0.4/255), so the flag is ruled out here; a 4× crop shows the stripes change orientation with each polygon facet, which pins the defect to texture space (decode layout / sampler), not presentation;
2. The sky clips to pure white, losing clouds and atmospheric depth (unaffected by the same gamma A/B test);
3. ~2.4 fps on software Vulkan / a weak GPU. Frame rate is explicitly not a goal right now.

<p align=center>
  <img src="docs/screenshots/2026-12-24-snow-default-gamma-374s.png" width="49%" alt="Default gamma, 374 s snow scene: hatch and white sky unchanged">
  <img src="docs/screenshots/2026-12-24-hatch-zoom-4x.png" width="49%" alt="4x crop of the hatch: surface-aligned stripes">
</p>

<p align=center><sub><b>Left</b>: 374 s snow scene launched <i>without</i> the gamma flag — same hatch, same white sky <b>Right</b>: 4× crop — the stripes follow each facet's orientation and break at facet borders, i.e. texture-space, not screen-space. Test method and texture census: [docs/SCENE-PATTERN-2026-12-24-zh-en.md](docs/SCENE-PATTERN-2026-12-24-zh-en.md)</sub></p>

Research port of the **Xbox 360** build of *Rise of the Tomb Raider* (2015). The PowerPC code is translated to C++ by
[ReXGlue](https://github.com/rexglue/rexglue-sdk) and rebuilt for two targets: **Nintendo Switch** (Atmosphère, ARM64,
Mesa/NVK) and a **native PC debug ring** (Linux x86_64, WSL) that runs the same recompiled program against the SDK's
Xenos/Vulkan backend. The PC ring exists so that translation and renderer bugs can be found without hardware.

*中文说明见 [README.md](README.md)。游戏版本与逐文件清单见 [docs/GAME-FILES-zh-en.md](docs/GAME-FILES-zh-en.md).*

---

## Status (2026-12-23)

The PC debug ring **renders the 3D scene correctly**. Bink video, the four vendor logos, font blitting and the 2D
composite were already fine; the 3D frame used to be a full-screen grey wash with a large elliptical glow, and that is
now traced to **one pass** (`ps = 6552BFF0A8D3AC16`, a depth-based atmosphere/fog composite) and fixed.

| Works | Still broken |
|---|---|
| Bink video playback (every `.bik` cinematic) | Menus and the attract loop are dark: in that state the atmosphere mask is never produced, so the guarded pass is dropped |
| SE / Eidos / Crystal Dynamics / Nixxes logo sequence | An occasional large pure-black quad in game (3D geometry that turns with the camera, likely a volumetric light or projection cone) |
| Font blitting and the 2D UI composite (`0x2D0` → `0x388` → front buffer) | Menu/HUD text still does not appear |
| **3D scene rendering**: geometry, textures, depth, deferred lighting, fog, tone mapping, bloom | Frame rate on software Vulkan (`llvmpipe`) is not representative of hardware |
| Guest geometry, textures and depth for scene draws (verified per-draw) | |

The fix, with all the numbers, is in
[docs/RENDER-STATUS-2026-12-23-zh-en.md](docs/RENDER-STATUS-2026-12-23-zh-en.md) (bilingual). Earlier evidence and the
rejected experiments are in [docs/RENDER-STATUS-2026-12-22-zh.md](docs/RENDER-STATUS-2026-12-22-zh.md) (Chinese), and the
lab notebook — now sections 1–24 — is [docs/rottr-lab-notes.md](docs/rottr-lab-notes.md) (Chinese, ~200 KB).

---

## The 2026-12-23 fix: one pass, one empty mask

The pixel shader `6552BFF0A8D3AC16` samples a 640×360 `k_16_16_16_16` atmosphere mask at guest address `1F6B0000` and
ends with

```
mad r3.xyz_, r3.xyzz, c255.zzzz, c254.zzzz     ; oC0.rgb = mask * c255.z + c254.z
max oC0, r3, r3
```

with the constants the game itself uploads: `c254 = (1, 0.25, 16, 0)`, `c255 = (0.03125, -1, 0.5, -0.25)`
(`0.5` / `0.25` are exactly the 1280→640 sample scale and half-texel offset, so they belong to this pass). The blend is
`src×ONE + dst×SRC_ALPHA`.

When the mask is empty — RGB zero, alpha a constant `2048/65535 = 0.03125` — the shader produces `rgb = 16.0` and
`alpha ≈ 0.031`, and the blend turns the finished HDR scene (raw mean `0.310 / 0.135 / 0.045`) into a flat `16.000`
across the whole surface. Tone mapping and bloom then show that as the grey wash with an elliptical glow.

The depth buffer the same pass samples (`1EDA0000`, `k_24_8_FLOAT`) is healthy (100 % non-zero), so the missing piece is
the mask, not depth decoding.

Fix, in `sdk/src/graphics/vulkan/command_processor.cpp`:

```cpp
REXCVAR_DEFINE_BOOL(vulkan_rottr_skip_empty_fog_pass, true, "GPU/Vulkan", …);
// for ps 6552BFF0A8D3AC16: sample the 1,843,200 bytes at 1F6B0000 once per frame;
// four or fewer non-zero samples -> the mask was never produced -> drop this draw.
```

With the mask present the pass still draws, so in-game atmosphere is unchanged. Before/after on a 210 s run:
`67.9 / 158 colours` (grey wash) versus `53.4 / 182`, `34.6 / 183`, `62.4 / 193`, `34.7 / 208` at 48/96/121/169 s.

---

## Required game version

This port is tied to one dump. **Check the hash before anything else** — the address tables (`huecos.toml`,
`analysis_overrides.toml`) are valid only for it.

| Item | Value |
|---|---|
| Game | Rise of the Tomb Raider, Xbox 360, 2015 base + Title Update |
| Title ID / Media ID | `53510823` / `0A657B25` |
| XEX version | `0.0.0.3` (build stamp `491.10_2015-09-22_08-45@UTR-BUILD08`) |
| Release shape | GOD (Games on Demand), region free, 14 languages incl. Traditional + Simplified Chinese |
| Title update | GOD slot `000B0000\tu00000003_00000000`, 656,900,096 B (release name says "TU4") |
| `default.xex` SHA-256 | `47E6476F6D393D86612E7AF938979E9C706B54DC526D8422413711999D41E585` |
| `default.xexp` SHA-256 | `622FA9155DB4672D9D11467A1E03B1E2EA8FBF4035A1701D30229AC3DCF13A82` |

Every file of the dump, with size and purpose, is documented in [docs/GAME-FILES-zh-en.md](docs/GAME-FILES-zh-en.md).

You must unpack the GOD container yourself into two sibling directories:

```
rottr-ultimate-game_root\   -> --game_data_root
rottr-ultimate-update\      -> --update_data_root
```

No game code, XEX, or asset is stored in this repository, and no prebuilt binary is published.

---

## What this repository contains

| Path | Contents |
|---|---|
| `src/` | Application entry point and the game layer (hooks, gap declarations, hand-written functions). |
| `CMakeLists.txt`, `cmake/` | Cross-compilation config; supports both the Switch target and the native host (PC) target. |
| `tools/` | Codegen, gap/trap analysis and validation tools (`find_gaps.py`, `analyze_traps.py`, …). |
| `tools/pc-harness/` | The PC debug ring: build script, run scripts, screenshot/statistics helpers used for the render investigation. |
| `huecos.toml` | 631 code-gap declarations, each validated by codegen. Valid only for the game version above. |
| `analysis_overrides.toml` | Manual overrides for functions codegen cannot infer. |
| `patches/` | `2026-12-22-vulkan-rottr.patch` (full unified diff), `2026-12-23-fog-guard.diff` (the fog-pass guard), the annotated source fragments, SHA-256 of the patched files. |
| `sdk/` | **Complete** patched copies of all 16 SDK sources this port modifies — file by file below. |
| `docs/` | Build notes, gap analysis, both render status documents, the lab notebook (sections 1–24), a bilingual screenshot index, and the evidence images. |
| `*-result.json`, `dependencies.lock.json` | Checkpoints left by each pipeline stage (historical, not re-run by CI). |

Not in the repository: game files, the original XEX, code generated from it, build objects, NRO/NSP images, console keys.

### `sdk/` file by file

| File | Purpose |
|---|---|
| `sdk/src/graphics/vulkan/command_processor.cpp` | Draw/copy command processor: resolve-writeback marks (`resolve_marks_textures`), the empty-atmosphere-mask guard (`skip_empty_fog_pass`), and every `[ROTTR …]` diagnostic cvar. **The biggest change.** |
| `sdk/src/graphics/vulkan/render_target_cache.cpp` | EDRAM render-target cache: `[ROTTR rt created]` / `[ROTTR hdr stats]`, reading back the raw floats of an HDR surface slot — this is what pinned draw 27 as the pass that flattened the frame. |
| `sdk/src/graphics/vulkan/texture_cache.cpp` | Texture loads: `[ROTTR fog mask]` (untiles and summarises the 640×360 `16_16_16_16` mask) and `[ROTTR fog depth]` (depth-buffer health probe). |
| `sdk/src/graphics/vulkan/pipeline_cache.cpp` | Vulkan pipeline cache and diagnostic switches (shader hashes, pipeline reuse). |
| `sdk/src/graphics/command_processor.cpp` | ROTTR fixes in the generic (non-Vulkan) draw command processor. |
| `sdk/src/graphics/util/draw.cpp` | Draw helpers; ROTTR vertex/index stepping fixes. |
| `sdk/src/graphics/pipeline/texture/cache.cpp` | Implementation of `MarkRangeAsResolved`: invalidates cached copies of any range that a resolve wrote. |
| `sdk/src/graphics/pipeline/render_target/cache.cpp` | Render-target abstraction (EDRAM slots, formats, pitch), ROTTR fixes. |
| `sdk/src/graphics/pipeline/shader/spirv_translator.cpp` | Xenos microcode → SPIR-V translator core (shader fetch, constants, output packing). |
| `sdk/src/graphics/pipeline/shader/spirv_translator_alu.cpp` | ALU translation (`mad`, `max`, `cndgt`, `rcp`, …); the `oC0 = mask*0.5+16` of the fog pass is generated here. |
| `sdk/src/graphics/pipeline/shader/spirv_translator_fetch.cpp` | Texture fetch (`tfetch2D`, `tf1`) and format mapping, including the `k_24_8_FLOAT` depth path. |
| `sdk/src/graphics/pipeline/shader/spirv_translator_rb.cpp` | Registers, branching and export (`exece`, `oC0` write-back). |
| `sdk/src/ui/rex_app.cpp` | Application entry and cvar config loading (where ROTTR's cvar file is hooked in). |
| `sdk/src/kernel/xboxkrnl/xboxkrnl_memory.cpp` | Guest physical memory allocation (`MmAllocatePhysicalMemoryEx` etc.), ROTTR fixes. |
| `sdk/include/rex/graphics/vulkan/render_target_cache.h` | Vulkan render-target cache interface (diagnostic slot arrays 8→12). |
| `sdk/include/rex/graphics/pipeline/render_target/cache.h` | Render-target abstraction interface (ROTTR extension fields). |

These are whole files: copy them over the matching rexglue-sdk checkout and build. To see what changed, use the two diffs
under `patches/`.

---

## The source changes that matter

Both live in `sdk/src/graphics/vulkan/command_processor.cpp`, and the complete patched files are committed under `sdk/`.

**1. Resolved ranges invalidate textures (2026-12-22).** The SDK's Vulkan texture cache had no equivalent of Xenia's
dirty-render-target tracking: after a resolve read the guest memory back, the cache kept serving its own stale copy, so
anything the guest later wrote there was never sampled. At the readback write-back:

```cpp
std::memcpy(destination, readback.mapped_data[read_index], written_length);
if (written_length && REXCVAR_GET(vulkan_rottr_resolve_marks_textures)) {
  texture_cache_->MarkRangeAsResolved(written_address, written_length);
}
```

**2. Empty atmosphere mask guard (2026-12-23).** As described above: `vulkan_rottr_skip_empty_fog_pass`, on by default.

If your SDK checkout differs from the one this repo pins, do **not** `git apply` a diff blindly — insert the fragments
from `patches/FIX-2026-12-22-zh.md`, or copy the three files from `sdk/` (their hashes are in `patches/SHA256-zh.md`).
The 2026-12-23 change is small and documented line by line in `docs/RENDER-STATUS-2026-12-23-zh-en.md`.

---

## Building and running the PC debug ring

Requirements: **Linux x86_64** (WSL2 is fine), **Clang 18+ or GCC 13+**, CMake, Vulkan loader, and the SDK pinned in
`dependencies.lock.json`. Details and limitations: `docs/BUILD.md`; the exact file layout and build order:
`docs/REPO-STRUCTURE-2026-12-22-zh.md` (Chinese).

1. Configure and build into `app/out/pc-linux` (the harness does this: `tools/pc-harness/build_runtime.sh`). This
   produces the `renut` executable and `sdk/out/linux-amd64/librexgpu-xenos.so`.
2. **Copy the freshly built `.so` next to the executable** — `renut` does not link it, it loads it as a GPU plugin, and
   forgetting this step silently keeps the old backend:
   `cp sdk/out/linux-amd64/librexgpu-xenos.so app/out/pc-linux/`
3. Run:

```bash
export SDL_AUDIODRIVER=dummy
export LD_LIBRARY_PATH=/path/to/sdk/out/linux-amd64
./renut \
  --game_data_root=/path/to/rottr-ultimate-game_root \
  --update_data_root=/path/to/rottr-ultimate-update \
  --user_data_root=/path/to/user-data \
  --gpu_plugin=xenos \
  --readback_resolve=full \
  --audio_mute=true \
  --fullscreen=false \
  --window_start_minimized=false
```

Useful debugging flags (all optional): `--vulkan_submission_diagnostics=true`,
`--vulkan_rottr_hdr_chain_s=<seconds>`, `--vulkan_rottr_skip_empty_fog_pass=false` (A/B the 2026-12-23 fix),
`--vulkan_rottr_resolve_marks_textures=false` (A/B the 2026-12-22 fix), `--nfsmw_captura_cada_s=<seconds>` +
`--nfsmw_captura_max=<n>` (periodic 1280×720 screenshots into `capturas/`), `--input_script="20:START@0.3,28:A@0.3"`
(scripted controller input to get past the title screens unattended), `--input_script_sticks=<seconds>` (camera drift).

---

## Building for Switch

Cross-compilation is the default CMake configuration; `tools/` and `build_guest.sh` prepare the guest code, `build_runtime.sh`
builds the runtime and Mesa/NVK, and the link/pack steps produce an NRO and an entry NSP with NRO0/ASET/NACP headers
checked. The Switch build does **not** yet apply the Title Update or mount DLC. Nothing has been run on hardware, so
`TESTING-zh.md` (Chinese) is still the pending first-boot procedure.

---

## Known issues

- Menus and the attract loop render dark (the atmosphere mask is unproduced there, so the guarded pass is dropped).
- An occasional large pure-black quad in game.
- Menu/HUD text does not draw yet.
- `MmAllocatePhysicalMemoryEx` fails 16 times and `BaseHeap::Alloc` 54 times at startup (size `0x10000` each); effect
  not yet confirmed.
- Performance on software Vulkan is not representative of hardware.

---

## License

Porting configuration and tools: GPL-3.0, see [LICENSE](LICENSE). Third-party components keep their own licenses, see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The game, its code and its assets belong to their owners; nothing here
grants any right to the game content.
