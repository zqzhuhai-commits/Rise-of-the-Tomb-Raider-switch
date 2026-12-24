# Switch 第 5 版：厂商 LOGO 卡住的定位与修复（2026-12-24）

## 一、第 4 版实机到底停在哪

第 4 版（92 MB slim）能进到四家厂商 LOGO + 右下转圈，然后画面不动。日志证据：

| 证据 | 数值 | 含义 |
| --- | --- | --- |
| `renut_007.log` 末行 | `17:24:44.667` `[gm] fallbacks ...` | 主日志在启动约 20 秒后完全停笔，之后不再有 `[ROTTR logo page]` 之类的探针 |
| 最后一次绘制 | `[ROTTR logo page] n=6 frame=34` `17:24:43.818` | 第 34 帧画完就不再提交新帧 |
| 最后一次 IO | `[io] SLOW: read 327680 bytes of 'bigfile.000.tiger' at 1249937408 took 13.5 ms` | 读的是 bigfile 1.25 GB 偏移处（关卡/标题串流），本身只花 13.5 ms，不是卡在 SD 读盘 |
| `rex_profile.log` | 8 次 dump，10 秒时 `3.1 fps / 76 draws per frame`，之后全部 `0.0 fps`，`CPU total 111%`，每个 guest 线程 `CPU 0.0%` | 进程没崩：guest 全部停在等待里，而 1.1 个核在空转 → 有宿主线程在忙等一个永不完成的 GPU 同步对象 |
| `rex_stderr.log` | `[apm] discarded 0x92220008 / 0x92220007: GPU 76.8 MHz`，`going back to the original 0x00020003 (GPU 76.8 MHz)` | `banjo_gpu_boost` 先请求 460.8 MHz 两次都被判失败，回落时把 GPU 停在 **76.8 MHz**，比开机时的 307.2 MHz 还慢 4 倍 |

结论：不是数据没挂上、不是着色器补丁失效（`ps_nan=0 ps_ffc=0`，LOGO 页 `nonzero=5667/16384`），而是 **GPU 侧一次提交没有回头，guest 在等它**；同时 apm 把 GPU 降到了最低档，把这种等待放大成"永久卡住"。

## 二、第 5 版改了什么

1. **不再动 apm**（`rottr-switch.toml` 里 `banjo_gpu_boost = false`）。开机就是 307.2 MHz，不会再被自己的回落逻辑压到 76.8 MHz。
2. **把"等 fence"从静默变成有日志**（`sdk/src/graphics/vulkan/command_processor.cpp`，`VulkanCommandProcessor::CheckSubmissionFenceAndDeviceLoss`）：原来 `vkWaitForFences(..., UINT64_MAX)` 会一直挂着且什么都不打印；现在按 1 秒切片等待，每 2 秒打一行：

   ```
   submission fence still not signalled 12 s after the await: 3 submission(s) in flight,
   awaiting submission 812 (completed 809)
   ```

   出现这行 = 确认卡在 GPU 提交（NVK 没把 fence 打回来）；一行都不出现 = 卡在 guest 的别的等待上（内核对象/IO），下一版换方向查。

## 三、第 5 版成品

| 项目 | 值 |
| --- | --- |
| 文件 | `renut-ROTTR-TU4-2026-12-24-fence.nro` |
| 大小 | 92,098,852 B |
| 来源 | 第 4 版源码 + 上面两处改动，`ninja -j 6 renut` |
| 配置 | 同目录 `rottr-switch.toml`（本版新增 `banjo_gpu_boost=false`、`banjo_stall_watch_seconds=1`） |

SD 卡布局不变：

```
/switch/rottr-switch/
    renut-ROTTR-TU4-2026-12-24-fence.nro
    rottr-switch.toml
    game/     (含 default.xex，83 项)
    update/   (TU4，41 项)
    dlc/      (15 个 STFS，可选)
```

## 四、着色器能不能"先渲染完再开始游戏"

现状（都已经在跑）：

- `masseffect_nvk_cache_per_stage = true` → 设 `NVK_SWITCH_STAGE_CACHE`，VS/PS 分阶段编译，换个 pipeline 组合不再重编同一段。
- `banjo_renut_pipeline_cache = true`、`banjo_pipeline_cache_max_mb = 128` → 管线缓存文件落盘，下次启动直接命中。
- `banjo_mesa_disk_cache_off = true` → 目前 **关掉** 了 Mesa 自己的 fossilize 磁盘缓存（打开会在 SD 上写缓存，之前观测到写线程占着缓存锁、ring 线程在 `vkCreateGraphicsPipelines` 里等锁）。

要真正做到"开机先编译完再进游戏"，缺的不是开关，而是一次 **warm-up 重放**：把游戏实际用到的 pipeline 状态录下来，启动时先 `vkCreateGraphicsPipelines` 一遍再进主循环。这需要先有一次完整跑通的管线清单（本作现在还卡在 LOGO，拿不到清单），所以顺序上要等画面走通再做。

短期能立刻见效的两个做法（下一版可加）：

1. 打开 `banjo_mesa_disk_cache_off = false`，让 NVK 的编译结果持久化到 SD，第二次启动省掉重复编译（代价是首次写盘时的锁竞争）。
2. 在 title 之前插一个显式的 "precompile pass"：只创建管线、不提交 draw，把首帧 hitch 提前到加载条里。

## 五、下一步的判定表

第 5 版实机测试后，看 `logs/rex/` 与 `rex_stderr.log`：

| 现象 | 结论 | 下一步 |
| --- | --- | --- |
| 出现 `submission fence still not signalled` | NVK 提交/fence 有洞 | 抓 pending 提交号，定位那一段 PM4 里用了什么（resolve、memexport、occlusion） |
| 没有该行，日志同样停在 LOGO | 卡在 guest 等待（内核对象/IO/音频） | 打开 `banjo_stall_watch_waits` 的等待对象明细，看 parked 在哪个对象上 |
| 帧率高于第 4 版（307.2 MHz 生效）且能过 LOGO | apm 是主因 | 再谈 460.8 MHz 的正确请求方式 |
