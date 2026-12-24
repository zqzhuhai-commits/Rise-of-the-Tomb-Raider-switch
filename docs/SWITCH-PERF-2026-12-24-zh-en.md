# 第 8 版：繁体中文语言键、fsi → fbo、管线缓存持久化（2026-12-24）

本页记录 Switch 侧第 8 版的三个改动、依据的实机数据，以及下次上机该怎么看结果。

## 1. 语言：`user_language = 10` 是错的，应为 17

`user_language` 用的是**主机系统设置的语言编号**，不是 XDBF 的 `XLanguage` 编号：

| 系统设置编号 | `XLanguageFromUserLanguage()` | 结果 |
|---|---|---|
| 8 | 10 | 简体中文（kSChinese） |
| 17 | 8 | 繁体中文（kTChinese） |
| 其它（包括旧配置的 10） | 1 | 回落英文 |

旧配置写的 10 不在表里，于是 `default: return 1` → 英文。这就是实机主菜单一直是英文的原因。第 8 版改成 17。

代码位置：`sdk/src/kernel/xam/xam_user.cpp` 的 `XLanguageFromUserLanguage()` / `NamedUserLanguage()`；枚举在 `sdk/include/rex/system/xcontent.h`。

## 2. 渲染路径：`fsi` → `fbo`

第 7 版实机主菜单的 overlay：720p、**GPU 99%（1305.6 MHz）**、MEM 1150/2132、**2 fps**。GPU 是真在忙，不是空闲等帧。

同一份 `rex_profile.log` 里每帧：

```
76 draws / 1.0 submit / 3.0 resolves / scissor 21.5 screens / 13 pipelines created per 10 s
```

`render_target_cache.cpp` 里对 fsi 路的注释 写得很直接：

> "Performance limited primarily by overdraw."

这条路的混合与深度测试都在像素着色器里手写完成，靠 fragment shader interlock 做顺序保证。我们这帧的 scissor 面积是 21.5 个 720p 屏，等于每个像素软件混合 21 次。SDK 对另一条路的评价是：

> "generally higher (performance)"

对应的是像素格式覆盖有限。所以第 8 版把 `render_target_path_vulkan` 改成 `fbo`，并保留一份 `rottr-switch-fsi.toml` 用于回退。

取值实现：`render_target_cache.cpp` 里只有 `== "fsi"` 才走 interlock，其余全部走 HostRenderTargets。

## 3. 管线编译：单核 10 分钟的加载画面

加载阶段（progress log，每 10 秒一段）：game **0 fps**、CPU total 95%（400% = 4 核，即抬起 1 核）、clocks **GPU 76.8 MHz**、`kickoff 6/s`，约 10 分钟才进主菜单。结合每帧新增 4 个管线 × ~70 ms ≈ 3 fps，判定为**单核在编着色器、GPU 闲着**。

第 8 版加了真正的 `VkPipelineCache`：

- 创建：`InitializeShaderStorage()` 开头从 `<cache_root>/vulkan-pipeline-cache.bin` 载入；
- 保存：`EndSubmission()` 末尾每 60 s 一次，`ShutdownShaderStorage()` 开头强制一次，临时文件 + `rename`；
- 上限 64 MB；
- 报错只 WARN 不抛。

效果是“第一次编过之后不再重编”，**不解决首启慢**。

## 4. 第 8 版编译的两个坑（给以后的人）

`VulkanDevice::Functions` 的函数表是宏列表，新增函数要在 `sdk/include/rex/ui/vulkan/functions/device_1_0.inc` 里加一行 `XE_UI_VULKAN_FUNCTION(vkXxx)`，加载代码自动展开。本次加了 `vkCreatePipelineCache` / `vkGetPipelineCacheData` / `vkDestroyPipelineCache`。

## 5. 下次上机看什么

1. 主菜单是否变成繁體中文（语言键生效）；
2. 加载界面 GPU 频率是否不再长期停在 76.8 MHz、等待是否缩短；
3. 主菜单帧率数字（上一版 2~3）；
4. 如果 fbo 路出现贴图/深度异常但速度明显变快，把 `rottr-switch-fsi.toml` 改名成 `rottr-switch.toml` 回退。

## 6. 产物

- NRO：`rottr.nro`（92,108,656 字节），SHA-256 `348AAC448F0B0107EA526C9DAFB32147700F901D79BA9EBC9EC0F66E7F26AECF`
- 配置：`rottr-switch.toml`（本版默认）与 `rottr-switch-fsi.toml`（回退用）
- 实机主菜单截图：`docs/screenshots/2026-12-24-switch-main-menu-2fps.jpg`

---

<details>
<summary>English</summary>

# Switch v8: Traditional-Chinese language key, fsi → fbo, pipeline-cache persistence (2026-12-24)

Three changes, the hardware data behind them, and what to look at next boot.

**1. Language.** `user_language` takes **console system-setting IDs**, not XDBF `XLanguage` IDs: 8 → Simplified Chinese, 17 → Traditional Chinese, anything else (including the old `10`) → 1 (English). The old value 10 was not in the table, so `XLanguageFromUserLanguage()` fell through to English — that is why the hardware menu was English. v8 uses 17. See `sdk/src/kernel/xam/xam_user.cpp` and `sdk/include/rex/system/xcontent.h`.

**2. Render path fsi → fbo.** v7 on hardware: 720p, **GPU 99% (1305.6 MHz)**, MEM 1150/2132, **2 fps** — the GPU is genuinely busy. Per frame in the same profile: `76 draws / 1.0 submit / 3.0 resolves / scissor 21.5 screens / 13 pipelines created per 10 s`. The SDK's own comment on the fsi path says "Performance limited primarily by overdraw": blending and depth testing happen in the fragment shader with interlock, and our scissor area is 21.5 × a 720p screen, i.e. 21 software blends per pixel. The other path is described as "generally higher (performance)" at the cost of format coverage. v8 therefore sets `render_target_path_vulkan = "fbo"` and keeps `rottr-switch-fsi.toml` as a rollback. Only the literal `"fsi"` takes the interlock path.

**3. Shader compilation on one core.** Loading: game 0 fps, CPU 95% of 400% (one core), GPU 76.8 MHz, about 10 minutes to the menu; ~4 new pipelines per frame × ~70 ms ≈ 3 fps. v8 adds a real `VkPipelineCache`: loaded at `InitializeShaderStorage()`, saved every 60 s in `EndSubmission()` and forcibly in `ShutdownShaderStorage()` (temp file + rename, 64 MB cap, WARN only on failure). This helps from the second boot on; it does not speed up the first one.

**Build note.** `VulkanDevice::Functions` is generated from macro lists: add `XE_UI_VULKAN_FUNCTION(vkXxx)` to `sdk/include/rex/ui/vulkan/functions/device_1_0.inc`. This round added `vkCreatePipelineCache`, `vkGetPipelineCacheData` and `vkDestroyPipelineCache`.

**What to check next boot.** (a) menu language is Traditional Chinese; (b) the loading screen no longer sits at 76.8 MHz and finishes sooner; (c) menu fps (2–3 in v7); (d) if the fbo path shows texture/depth corruption but is clearly faster, rename `rottr-switch-fsi.toml` to `rottr-switch.toml`.

**Artifacts.** `rottr.nro` (92,108,656 bytes), SHA-256 `348AAC448F0B0107EA526C9DAFB32147700F901D79BA9EBC9EC0F66E7F26AECF`; both toml files; hardware screenshot `docs/screenshots/2026-12-24-switch-main-menu-2fps.jpg`.

</details>
