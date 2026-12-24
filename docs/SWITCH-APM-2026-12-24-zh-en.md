# 第 7 版：apm 升频判定、memexport 回读、模版逐位复制

**日期**：2026-12-24
**SD 卡文件名**：`rottr.nro`（放在 `/switch/rottr-switch/`，与 `rottr-switch.toml` 同级）
**大小**：92,100,464 B　**SHA-256**：`E9135B23B40D2E360339D52E1C247F35CAEE997B3587CCBFCF41FFE059055877`

这一版只动三处，全部围绕"画面正确性 + 把 GPU 频率放回它该在的档位"。

---

## 1. apm 把 GPU 压到 76.8 MHz（真 bug，已修）

上一版实机 `rex_stderr.log`：

```
[apm] discarded 0x92220008: GPU 76.8 MHz, memory 1331.2 MHz (the GPU does not reach the requested clock)
[apm] going back to the original 0x00020003 (GPU 76.8 MHz)
```

`apmSetPerformanceConfiguration(0x92220008)` 是**成功**的 —— 460.8 MHz 的配置被接受并生效。
但 `pcv` 读回的是**瞬时** GPU 频率：GPU 空闲时它永远落在最低档 76.8 MHz，只有真正在提交
帧的时候才会爬上去。旧代码把这个读回值当成"升频有没有生效"的判据，于是判失败、回滚，
而回滚后的原配置读到的同样是 76.8 —— 整机最后停在比开机（307.2 MHz）慢 4 倍的状态。

**修法**（`sdk/src/ui/switch_apm.cpp`）：

- 判据只用 **EMC**：`apmSetPerformanceConfiguration` 返回成功 + 内存频率没被抬高，就接受。
- GPU 读数写进日志，但不再参与判断，并明确注明"空闲时读到最低档是正常的"。
- 回滚分支只在"这个配置会抬高内存频率"时才走。

配合 `rottr-switch.toml` 里 `banjo_gpu_boost = true`。实机请确认日志里出现：

```
[apm] SET configuration 0x92220008 (table: GPU 460, EMC 1331): memory stays at 1331.2 MHz ...
```

## 2. `readback_memexport_fast = false`（issue 正文第 6 节）

快路径会把同一地址**上一次**写入的结果交给 CPU（本作 c34 里本该是颜色，实际拿到的是位置
和半径），表现为冰雪上的蓝色/青色斑块。关掉后 CPU 要等 GPU，速度更慢，但取值正确。

## 3. 模版逐位复制补 `packed`（issue 正文第 7 节）

`VK_EXT_shader_stencil_export` 不可用时的降级路径逐位复制模版，`packed` 只在"深度被读过"
时才生成，导致丢弃被静默省略、模版恒为 0xFF，表现为大片黑、天空过曝、菜单文字缺失。

**已核对实机扩展列表：NVK（Mesa 26.2.3，GM20B）确实没有 `VK_EXT_shader_stencil_export`，
所以这条路径在 Switch 上必跑**；而 llvmpipe 有这个扩展，PC 侧一直没触发，这就是为什么
PC 上没看到这个症状。`render_target_cache.cpp` 的 `GetTransferShader` 里已补：

```cpp
if (source_stencil[0] != spv::NoResult) {
  // …
  packed = source_stencil[0];   // 之前漏了这一行
}
```

---

## 构建（Windows + devkitPro/MSYS2）

```bash
# cmake 重配后必须重做两步：WSL 里生成 63 个着色器，再把它们桩掉
wsl -d Ubuntu -u root bash /mnt/d/Codex/rottr-nx-port/out/pc_runs/switch_shaders_fix.sh
# build.ninja 里的 /e/ 路径要改回 E:/（build 语句里还要写成 E$:/）
bash /d/Codex/rottr-nx-port/out/pc_runs/fix_ninja_paths2.sh
bash /d/Codex/rottr-nx-port/out/pc_runs/fix_ninja_escape.sh
cd /e/rottr-switch-build && ninja -j 6 renut
```

post-build 自动 `nacptool --create "Rise of the Tomb Raider" "Xiao Fan" 1.0.2` +
`elf2nro --icon tools/switch/icon/rottr_icon.jpg`，产物 `renut.nro` 在仓库/SD 卡上统一叫 `rottr.nro`。

---

## English

**Build 7 — apm clock acceptance, memexport readback, per-bit stencil copy.**

SD filename is `rottr.nro`, placed next to `rottr-switch.toml` in `/switch/rottr-switch/`.

1. **apm pinned the GPU at 76.8 MHz (real bug, fixed).** `apmSetPerformanceConfiguration(0x92220008)`
   succeeded, but `pcv` reports the *instantaneous* GPU clock, which sits at the lowest step while the
   GPU is idle. The old code used that read as the acceptance test, concluded the raise had failed and
   restored the original configuration — which then also read 76.8, leaving the console four times
   slower than at boot. `switch_apm.cpp` now accepts on the memory clock alone (unchanged EMC + a
   successful set call) and only logs the GPU readback.
2. **`readback_memexport_fast = false`** — the fast path hands the CPU the previous contents of the
   same address (position and radius instead of colour in c34), which shows up as blue/cyan patches on
   snow.
3. **Stencil per-bit copy** — without `VK_EXT_shader_stencil_export` the fallback omitted
   `packed = source_stencil[0]`, so the depth move silently dropped discards and stencil stayed 0xFF
   (large black areas, blown-out sky, missing menu text). Confirmed on hardware: NVK here (Mesa 26.2.3,
   GM20B) does **not** expose that extension, so this path always runs on Switch — and llvmpipe does
   expose it, which is why PC never showed the symptom.
