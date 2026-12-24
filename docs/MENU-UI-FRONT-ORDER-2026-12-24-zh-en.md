# 菜单 UI 前端 resolve 时序证据 / Front-Buffer Resolve Ordering Evidence

> 2026-12-24 · Rise of the Tomb Raider (Xbox 360 CHT/CHS GOD TU4) → PC/Switch 静态重编译移植
> 本轮结论：**UI 不再被"晚到的全屏 pass"覆盖，前缓冲 resolve 的源面已经带着菜单**，问题被进一步压缩到 present 采样侧。

## 1. 中文

### 1.1 之前悬着的问题
上一轮只能证明"UI 确实每帧画进 base 388"，但 `[ROTTR ui trace]` 的 200 事件窗口里只有 `F`（全屏 pass）和 `U`（UI 文字），**看不到 `R`（前缓冲 resolve）**，因此怀疑"resolve 早于 UI"或"UI 被后续全屏 pass 覆盖"。

### 1.2 本轮直接定量
在 `VulkanRenderTargetCache::Resolve()` 里给两个前缓冲目标（`1C301000` / `1BF61000`）加了三条探针：

| 探针 | 位置 | 作用 |
| --- | --- | --- |
| `[ROTTR front resolve vs ui]` | resolve 入口 | 打印"距上一次 UI 绘制多少毫秒"、"这中间又画了多少笔" |
| `[ROTTR front ui shot]` | resolve 入口 | 在那一刻直接抓 base 388 的 EDRAM 画面存 PNG |
| `[ROTTR front write audit]` | 拷贝段前后 | 打印 copy shader、extent、是否真的写了 guest 内存 |

实测输出（同一轮）：

```
[ROTTR front resolve vs ui] dest=1BF61000 src_base=388 since_ui_ms=0 draws_since_ui=0
[ROTTR front ui shot]       n=1 dest=1BF61000 src_base=388 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1C301000 src_base=388 since_ui_ms=0 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1BF61000 src_base=388 since_ui_ms=1 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1C301000 src_base=388 since_ui_ms=3 draws_since_ui=0
```

**结论 A：顺序是对的。** 前缓冲 resolve 就紧跟在那一次 UI 绘制之后 0–3 ms，之间没有任何其它绘制。此前"被全屏 pass 覆盖"的假设被否掉。

**结论 B：resolve 的源面确实带菜单。** 上述时刻抓下来的 base 388 就是完整主菜单（`docs/screenshots/2026-12-24-front-ui-shot.png`：8 项繁中菜单 + 存档信息 + Xbox Live 提示 + 书房背景）。

### 1.3 于是剩下的唯一嫌疑
源面正确、时序正确、目标地址就是 present 采样的两个页面，那么"窗口里看不到菜单"只可能出在 **present 采样侧**：

1. resolve 写 guest 内存之后，present 采样到的纹理没有真正重取（缓存/失效范围不匹配）；
2. 或者 resolve 的写入格式与实际采样格式不一致，导致 UI 那几层在转换时被压掉。

下一轮探针方向：在 present 取样那一刻把"采样器真正读到的内容"落盘，与 base 388 逐像素对比。

## 2. English

### 2.1 Open question from the previous round
The `[ROTTR ui trace]` ring (200 events) only ever showed `F` (full-screen pass) and `U` (UI text) events and never `R` (front-buffer resolve), so the leading hypotheses were "resolve happens before the UI draw" and "the UI is overdrawn by a later full-screen pass".

### 2.2 What was measured this round
Three probes were added around the two presented targets (`1C301000` / `1BF61000`) inside `VulkanRenderTargetCache::Resolve()`:

| Probe | Purpose |
| --- | --- |
| `[ROTTR front resolve vs ui]` | milliseconds since the last UI draw, and how many draws happened in between |
| `[ROTTR front ui shot]` | dumps the base-388 EDRAM image at that exact resolve |
| `[ROTTR front write audit]` | copy shader, extent, and whether guest memory was actually written |

Observed:

```
[ROTTR front resolve vs ui] dest=1BF61000 src_base=388 since_ui_ms=0 draws_since_ui=0
[ROTTR front ui shot]       n=1 dest=1BF61000 src_base=388 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1C301000 src_base=388 since_ui_ms=0 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1BF61000 src_base=388 since_ui_ms=1 draws_since_ui=0
[ROTTR front resolve vs ui] dest=1C301000 src_base=388 since_ui_ms=3 draws_since_ui=0
```

**Finding A — ordering is correct.** The front-buffer resolve lands 0–3 ms after the UI draw with zero draws in between; the "overdrawn by a later full-screen pass" hypothesis is dead.

**Finding B — the resolve source really contains the menu.** The base-388 snapshot taken at that moment is the complete main menu (`docs/screenshots/2026-12-24-front-ui-shot.png`: eight Traditional Chinese entries, save metadata, Xbox Live notice, study background).

### 2.3 Remaining suspect
Correct source, correct ordering, and destination addresses identical to the two pages presentation samples. Therefore the loss must happen **on the presentation side**: either the sampled texture is not re-fetched after the resolve writes guest memory (cache / invalidation range mismatch), or the resolve write format does not match the sampled format and the UI layers get crushed during conversion.

Next probe: capture what the sampler actually reads at `RequestSwapTexture` and compare it pixel-by-pixel with base 388.

## 3. 复现 / Reproduce

```bash
# Windows 侧
wsl -d Ubuntu -u root
cd /mnt/d/Codex/rottr-nx-port/app/out/pc-linux && ninja -j 12
cp /mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64/librexgpu-xenos.so /mnt/d/Codex/rottr-nx-port/app/out/pc-linux/
cp /mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64/librexruntime.so   /mnt/d/Codex/rottr-nx-port/app/out/pc-linux/

cd /mnt/d/Codex/rottr-nx-port/out/pc_runs
rm -rf present_sweep && mkdir -p present_sweep
bash run_present_sweep.sh        # 205 s，2 s 一帧窗口连拍
grep -E 'front resolve vs ui|front ui shot' present_sweep/run.log
```

抓到的 PPM 落在 `out/pc_runs/rottr_cap_s*_388_1280x720_f*.ppm`，用 `ppm2png.py` 转 PNG。
