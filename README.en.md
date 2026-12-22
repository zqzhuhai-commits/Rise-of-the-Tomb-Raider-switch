# Rise of the Tomb Raider (Xbox 360) — static recompilation port to Switch / native PC

<p align=center>
  <a href="README.md"><img src="https://img.shields.io/badge/中文-lightgrey?style=for-the-badge" alt="中文版"></a>
  <a href="README.en.md"><img src="https://img.shields.io/badge/English-brightgreen?style=for-the-badge" alt="English version"></a>
</p>

<p align=center>
  <img src="docs/imgs/13-scene-draw12.png" width="32%" alt="3D scene draw replay">
  <img src="docs/imgs/07-cg-ok-40s.png" width="32%" alt="Bink video playing">
  <img src="docs/imgs/04-edram2d0-gbuffer.png" width="32%" alt="EDRAM 0x2D0 G-buffer">
</p>

<p align=center><sub><b>Left</b>: a single 3D scene draw replayed — geometry, textures and depth are all correct (too bright, sky unshaded). <b>Middle</b>: Bink video plays correctly. <b>Right</b>: the room G-buffer in EDRAM <code>0x2D0</code> (walls, desk, monitor, bookshelf).<br>
Whole-frame compositing is still broken; status and evidence below.</sub></p>

Research port of the **Xbox 360** build of *Rise of the Tomb Raider* (2015). The PowerPC code is translated to C++ by
[ReXGlue](https://github.com/rexglue/rexglue-sdk) and rebuilt for two targets: **Nintendo Switch** (Atmosphère, ARM64,
Mesa/NVK) and a **native PC debug ring** (Linux x86_64, WSL) that runs the same recompiled program against the SDK's
Xenos/Vulkan backend. The PC ring exists so that translation and renderer bugs can be found without hardware.

*中文说明见 [README.md](README.md)。游戏版本与逐文件清单见 [docs/GAME-FILES-zh-en.md](docs/GAME-FILES-zh-en.md)。*

---

## Status (2026-12-22)

The PC debug ring **boots and runs the recompiled game**. The presentation chain and 2D are correct; the 3D scene
renderer is not.

| Works | Broken |
|---|---|
| Bink video playback (every `.bik` cinematic) | 3D scene compositing: the frame is a full-screen elliptical glow with a black panel, brightness ramping up over ~200 s |
| SE / Eidos / Crystal Dynamics / Nixxes logo sequence | Menu and HUD text never appear (only the glow) |
| Font blitting and the 2D UI composite (`0x2D0` → `0x388` → front buffer) | Frame rate: ~1.0–1.5 fps, because the only Vulkan device here is `llvmpipe` (software) |
| Guest geometry, textures and depth for scene draws (verified per-draw) | Bloom/exposure chain input is saturated to `1.0` before it is downsampled, so clamping only flattens it |

Nothing has been validated on real Switch hardware yet. The full evidence, numbers and rejected experiments are in
[docs/RENDER-STATUS-2026-12-22-zh.md](docs/RENDER-STATUS-2026-12-22-zh.md) (Chinese) and
[docs/rottr-lab-notes.md](docs/rottr-lab-notes.md) (Chinese, ~190 KB, sections 1–23).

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
| `patches/` | The render fix: full unified diff, the two annotated source fragments to insert by hand, and SHA-256 of the patched files. |
| `sdk/` | **Complete** patched copies of the three SDK sources this port modifies (see below). |
| `docs/` | Build notes, gap analysis, the 2026-12-22 render status, the lab notebook, a bilingual screenshot index, and 12 evidence images. |
| `*-result.json`, `dependencies.lock.json` | Checkpoints left by each pipeline stage (historical, not re-run by CI). |

Not in the repository: game files, the original XEX, code generated from it, build objects, NRO/NSP images, console keys.

---

## The one source change that matters

The SDK's Vulkan texture cache had no equivalent of Xenia's dirty-render-target tracking: after a resolve read the
guest memory back, the texture cache kept serving its own stale copy, so anything the guest later wrote into that
memory was never sampled. Fix (in `sdk/src/graphics/vulkan/command_processor.cpp`, at the readback write-back):

```cpp
std::memcpy(destination, readback.mapped_data[read_index], written_length);
if (written_length && REXCVAR_GET(vulkan_rottr_resolve_marks_textures)) {
  texture_cache_->MarkRangeAsResolved(written_address, written_length);
}
```

with `REXCVAR_DEFINE_BOOL(vulkan_rottr_resolve_marks_textures, true, "GPU/Vulkan", …)` and the existing
`MarkRangeAsResolved` from `sdk/src/graphics/pipeline/texture/cache.cpp`. Effects measured with this enabled are in the
status document; it is on by default.

If your SDK checkout differs from the one this repo pins, do **not** `git apply` the 228 KB diff blindly — insert the
two fragments from `patches/FIX-2026-12-22-zh.md` instead. The three patched files are also committed whole under
`sdk/`, and `patches/SHA256-zh.md` lists their hashes.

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
`--vulkan_rottr_chain_probe_s=<seconds>`, `--vulkan_rottr_resolve_marks_textures=false` (A/B the fix),
`--vulkan_rottr_small_resolve_max_size=<bytes>`, `--nfsmw_captura_cada_s=<seconds>` + `--nfsmw_captura_max=<n>`
(periodic 1280×720 screenshots into `capturas/`), `--input_script="95:START@1,101:START@1,140:A@0.5"`
(scripted controller input to get past the title screens unattended).

Expect ~1 fps on `llvmpipe`. Any real GPU changes the picture completely and is worth trying first.

---

## Building for Switch

Cross-compilation is the default CMake configuration; `tools/` and `build_guest.sh` prepare the guest code, `build_runtime.sh`
builds the runtime and Mesa/NVK, and the link/pack steps produce an NRO and an entry NSP with NRO0/ASET/NACP headers
checked. The Switch build does **not** yet apply the Title Update or mount DLC. Nothing has been run on hardware, so
`TESTING-zh.md` (Chinese) is still the pending first-boot procedure.

---

## Known issues

- 3D frames are a glow, not a scene (see Status). The 3D G-buffer itself is correct — verified pixel by pixel on the
  menu room: walls, desk, monitor, bookshelf, lamp are all there in `0x2D0` frame 0.
- `MmAllocatePhysicalMemoryEx` fails 16 times and `BaseHeap::Alloc` 54 times at startup (size `0x10000` each); effect
  not yet confirmed.
- Menu/HUD text never draws, because the composite is starved of a correct scene image upstream.
- Performance on software Vulkan is not representative of hardware.

---

## License

Porting configuration and tools: GPL-3.0, see [LICENSE](LICENSE). Third-party components keep their own licenses, see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The game, its code and its assets belong to their owners; nothing here
grants any right to the game content.
