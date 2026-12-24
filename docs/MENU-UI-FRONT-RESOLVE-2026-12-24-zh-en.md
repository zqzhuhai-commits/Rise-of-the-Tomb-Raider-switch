# Menu UI: presentation *is* the base-388 resolve — so the UI is drawn after it
# 主菜单 UI：上屏内容就是 base 388 的 resolve —— UI 在它之后才画

状态 / Status: 2026-12-24，诊断阶段（尚未修复）/ diagnostic stage, not yet fixed.

## 1. 呈现：只有两个 guest 地址，50/50 交替 / presentation samples exactly two pages

新增探针 `[ROTTR swap hist]`（`texture_cache.cpp`，`RequestSwapTexture`，每 20 s 汇总）：
```
[ROTTR swap hist] t=84.0 presents=189 1C301000x95 1BF61000x94
```
整轮里上屏采样的纹理只有 `1C301000` 和 `1BF61000` 两张，各约一半，合计 2.25 次/s。
Presentation samples only `1C301000` / `1BF61000`, alternating 50/50, 189 presents over 84 s
(≈2.25 fps).

## 2. 这两张就是 base 388 的 resolve 目标 / those are the base-388 resolve destinations

新增探针 `[ROTTR resolve dest hist]`（`render_target_cache.cpp`，所有彩色 resolve，每 20 s 汇总）：
```
[ROTTR resolve dest hist] 1F6B0000x1520(src388/f0/1280) 1D938000x96(src2D0/f0/1280)
                          1F5C0000x76(src388/f2/640) 1C301000x67(src388/f0/1280)
                          1BF61000x67(src388/f0/1280) 1EDA4000x39(src004/f7/8)
```

| 目标 dest | 次数 | 源 base | 源 fmt（寄存器读出） | 宽度 |
| --- | --- | --- | --- | --- |
| `1F6B0000` | 1520 | `388` | 0 | 1280 |
| `1D938000` | 96 | `2D0` | 0 | 1280 |
| `1F5C0000` | 76 | `388` | 2 | 640 |
| `1C301000` | **67** | `388` | 0 | 1280 |
| `1BF61000` | **67** | `388` | 0 | 1280 |

前缓冲两页各 67 次，正好是双缓冲 + 每帧一次；源都是 `388`，1280 宽。
Both front-buffer pages are resolved 67 times each — one per frame per buffer — always from base
`388` at 1280 px wide. So the image on screen *is* the base-388 resolve.

## 3. 没有任何一笔绘制直接打到前缓冲 / nothing draws into the front buffers

对 base 的绘制普查（41248 笔）里，`1BF61` / `1C301` / `1F6B0` 的绘制数都是 **0**；
388 上 15969 笔（`54F3D34D6CA6E309` 5643、`A4A965C189287B99` 2574、`5CA5E7630657E31C` 2208…）。
No draw in the census targets the front buffers at all (0 draws for `1BF61`/`1C301`/`1F6B0`),
while base `388` takes 15969 draws. Resolution: the front buffers are pure resolve targets.

## 4. 结论：UI 是在前缓冲 resolve 之后才画的 / the UI is drawn after the front resolve

结合此前的两张对照抓帧 /
Together with the two earlier paired captures:

| 抓帧时刻 | base 388 内容 |
| --- | --- |
| 每帧前缓冲 resolve 那一刻（`[ROTTR ui resolve check]`） | 只有场景，无菜单 / scene only |
| UI 画完的瞬间（`[ROTTR ui late]`） | 书房 + 完整繁中菜单 / room + full menu |

同一帧内顺序是：场景合成 → resolve 到前缓冲（上屏） → 画 UI。
所以菜单只在“resolve 恰好晚于 UI 绘制”的少数帧里进入画面，肉眼看到的就是约 0.7 s 的闪现。
Within one frame the order is: scene composite → resolve to the front buffer (presented) → UI draws.
The menu therefore only reaches the screen on the rare frames where the resolve happens to land
after the UI draw, which is the ~0.7 s flicker.

## 5. 下一步 / next step

在 UI 绘制时打印它的渲染目标 key（base / pitch / 宽 / 格式），与前缓冲 resolve 用的 key 对比：
若两者是同一个 base 的不同别名（pitch=8 的 640x4096 vs pitch=16 的 1280x2048），说明 UI 画进了
另一张 host 图像，需要在 host 侧按 EDRAM base 统一别名。
Print the render-target key (base / pitch / width / format) at UI draw time and compare it with the
key the front resolve uses. If they are different aliases of base `388` (pitch=8 640x4096 vs
pitch=16 1280x2048), the UI is drawn into a different host image and the aliases must be unified
per EDRAM base on the host side.
