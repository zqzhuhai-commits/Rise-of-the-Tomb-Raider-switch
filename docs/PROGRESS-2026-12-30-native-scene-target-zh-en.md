# 原生渲染器 · 2026-12-30：主场景色目标 `1E2B0000` 回读恒零

> 本轮只动 `app/src/me/masseffect/masseffect_native_targets.cpp`，补丁见 `patches/2026-12-30-native-resolve-tile-view.diff`。
> 跑测环境：PC、llvmpipe + Vulkan、GOD 自带 TU4、1280×720、每次 400–460 秒。

## 1. 当前状态

- `k_16_16_16_16`（guest 颜色格式 5）此前每帧被 `Reject(105)` 整批丢掉的解析已经修好，游戏内 HUD、任务条恢复正常出图。
- **3D 场景仍然纯黑**：只剩 HUD。
- 本轮新增开关 `banjo_native_resolve_from_tile_view`（Banjo 组，默认开）：一个颜色解析如果它自己的视图“自上次解析以来没有被绘制过”，先按原始 16 位字把同一 EDRAM 基址、同一行距（pitch）、同为 64bpp 的**另一个视图**的内容整图搬进目标视图，再走原有解析。
- 诊断开关：`--banjo_native_target_trace=true` 打印 `1E2B0000` 的视图状态与同基址视图清单；`ME_TILE_VIEW_FORCE=1` 跳过“无绘制”门强制借料。

## 2. 实测结果：假设不成立

**目标回读**（`ME_DUMP_TARGETS`，每 20 秒一组，共 8 组，数值一致）：

| 目标 | 尺寸 | 非零像素 | 均值 RGBA | 最大值 |
|---|---|---|---|---|
| `1E2B0000` | 640×360 | 0 / 230400（0.0%） | 0.00 0.00 0.00 0.00 | 0 0 0 0 |
| `1E1C0000`（对照） | 640×360 | 230400 / 230400（100%） | 128.34 4.38 18.58 56.00 | 184 227 254 59 |

**同一帧里同一地址被解析成三种 guest 格式**（`1E2B0000`，都是 640×360，矩形都在 0,0）：

```
scene resolve: 1E2B0000 from drawn view format 0 (8_8_8_8)    -> resolved guest 6,  draws since previous resolve 43
scene resolve: 1E2B0000 from drawn view format 2 (2_10_10_10) -> resolved guest 7,  draws since previous resolve 40
scene resolve: 1E2B0000 from drawn view format 5 (16_16_16_16) -> resolved guest 26, draws since previous resolve 253
```

**借料一次都没触发**，原因很明确：

- `1E2B0000` 解析所读的那个视图是 EDRAM 基址 658 上的 class 5 视图，640×720、宿主格式 92（`R16G16B16A16_SNORM`）、64bpp、已 prepared；
- 它**一直在被画**：`pending 1419 / 1450 / 1483`，所以“自上次解析以来无绘制”这个门永远不成立；
- 同一基址上其余 64bpp 视图只有 320×720（MSAA 1/1）与 80×720 等，**没有第二个 640×720 无 MSAA 的 16 位视图**，几何筛选后无候选。

**解析目标侧**：

```
tile view resolve: 1E2B0000 guest 26 resolve into a 640x360 host 92 guest 26 image, prepared 0 revision 22313
tile view resolve: 1E2B0000 guest 26 resolve into a 640x360 host 92 guest 26 image, prepared 1 revision 22392
```

首次 `prepared 0`，之后恒为 1，revision 每帧递增约 78 —— 目标宿主图像每帧都被重新创建/清空，但**内容写进去还是全零**，问题在取料侧而不是目标侧。

## 3. 拒绝计数（按原因，10 秒统计块）

| 类别 | 计数 | 说明 |
|---|---|---|
| 复制/清除 | `14×8` | 只有一种：`Reject(14)` = 带指数偏移的解析不支持该格式组合；**没有出现 `3×`**（= 复制进 3D 纹理/数组），因为 3D 切片解析已经实现（`banjo_native_3d_resolve` + 切片写回 guest 内存） |
| 绘制 | `12×2924 … 12×3148`、`109×56 … 109×69` | 本树里 12 对应几处深度目标原因（MODE4 半范围需要采样型 D32S8、MSAA 深度网格非法、无法创建深度目标）；`109` = `100+9`，即 guest 颜色格式 9 的渲染目标暂不支持 |

对照 12 月 25 日那版记录里的 `vertices outside their buffer`（code 12，约 14 条/帧）：**本版没有出现**，那条路径已经不再被拒。

带指数偏移的解析是成功记日志的（例如 `RT 658 fmt 5 host 92 (640x720) -> 1F6B0000 guest 26 host 92 (640x360) bias -5`），失败的那 8 次/块是 `fmt 3 → guest 17` 那一类小目标。

## 4. 新发现：`Log2TexelBytes()` 缺 `VK_FORMAT_R16G16B16A16_SNORM`

- `16_16_16_16` 的宿主格式（92，`R16G16B16A16_SNORM`）在 `Log2TexelBytes()` 里没有 case，于是按 4 字节/纹素参与目的地基址与 tile 位移的算术（实际应为 8 字节）。
- 补上 `case VK_FORMAT_R16G16B16A16_SNORM: return 3;` 后，游戏在启动约 50 秒处**整条渲染线程静默**（音频继续；把本开关关掉的对照组同样静默），已回退。
- 这说明这条 64bpp SNORM 解析链的目的地址算术与纹素大小是强耦合的，那里很可能就是“写到别处、读到零”的根源。

## 5. 下一步

1. 把矩形列表的深度钳制搬到原生路径：目前只在 `PA_CL_CLIP_CNTL.clip_disable` 时钳制，而 32×32×32 调色表是用 z/w = -9 的矩形列表逐层画的。
2. 用 `--banjo_native_target_trace` 加上逐 draw 回读，找“第一个应该有颜色却仍为零”的 draw。
3. 查 `14×8` 的带偏移解析失败会不会让自动曝光的亮度图吃到旧数据（亮度恒零会把场景色乘成零）。
4. 在修好 `Log2TexelBytes` 的纹素大小之前，先确认 Snorm16 这条链的地址算术，再决定是否把它作为默认改动。

## 6. 向上游提的问题

1. `1E2B0000` 解析所读的 class 5 视图是 640×720，而复制矩形只有 640×360 且落在 0,0 —— 这个“左上角 360 行”是否本身就取错了半区？
2. `k_16_16_16_16` → `R16G16B16A16_SNORM` 宿主目标的纹素大小，在 LP3 / NFSMW 里是怎么参与目的基址与 tile 位移的？补上 SNORM case 就卡死渲染线程，是否是已知的关联点？
3. 同一 EDRAM 基址在一帧内换三种 guest 格式、而只有其中一种被真正画过，LP3 是怎么决定该把哪个视图的像素交给解析的？
4. 带指数偏移（bias -5）的解析偶尔失败，是否应该先修这一类，再查场景色？

<details>
<summary>English</summary>

# Native renderer, 2026-12-30: the scene colour target `1E2B0000` reads back all zero

> Only `app/src/me/masseffect/masseffect_native_targets.cpp` changed; patch: `patches/2026-12-30-native-resolve-tile-view.diff`.
> Environment: PC, llvmpipe + Vulkan (emulated and native renderer in the same tree), TU4 from the GOD container, 1280×720, 400–460 s per run.

## 1. State

- The resolves dropped by `Reject(105)` on every frame for guest colour format 5 (`k_16_16_16_16`) are fixed; the in-game HUD and objective bar draw again.
- **The 3D scene is still pure black**, HUD only.
- New switch `banjo_native_resolve_from_tile_view` (group Banjo, default on): when a colour resolve's own view has had no draw since its last resolve, the pixels of the other 64bpp view of the same EDRAM base and pitch are copied in first as raw 16-bit words, then the original resolve runs. It exists to test the "one tile, different guest views" hypothesis.
- Diagnostics: `--banjo_native_target_trace=true` prints the `1E2B0000` view state and the views sharing its base; `ME_TILE_VIEW_FORCE=1` skips the no-draw gate.

## 2. Result: the hypothesis does not hold

Readback (`ME_DUMP_TARGETS`, one set every 20 s, 8 sets, identical):

| Target | Size | Non-zero pixels | Mean RGBA | Max |
|---|---|---|---|---|
| `1E2B0000` | 640×360 | 0 / 230400 (0.0%) | 0.00 0.00 0.00 0.00 | 0 0 0 0 |
| `1E1C0000` (control) | 640×360 | 230400 / 230400 (100%) | 128.34 4.38 18.58 56.00 | 184 227 254 59 |

In one frame the same address is parsed as three guest formats, all 640×360 and all at 0,0: format 0 (8_8_8_8) → guest 6 with 43 draws since the previous resolve, format 2 (2_10_10_10) → guest 7 with 40, format 5 (16_16_16_16) → guest 26 with 253.

The borrow never fires, and the reason is clear:

- The view that resolve reads is the class 5 view at EDRAM base 658: 640×720, host format 92 (`R16G16B16A16_SNORM`), 64bpp, prepared;
- it is **constantly drawn into** (`pending 1419 / 1450 / 1483`), so the no-draw gate never opens;
- the only other 64bpp views of that base are 320×720 (MSAA 1/1) and 80×720 — there is no second 640×720 non-MSAA 16-bit view, so no candidate survives the geometry filter.

On the destination side the image is `prepared 0` the first time and `prepared 1` afterwards, with the revision rising about 78 per frame, so the 640×360 host image is recreated/cleared every frame while its contents stay zero: **the problem is on the source side**.

## 3. Rejection counts by cause (10 s blocks)

- Copies/clears: `14×8` only — `Reject(14)`, a biased resolve not supported for that format combination. No `3×` (copy into a 3D texture/array), because 3D slice resolves are implemented (`banjo_native_3d_resolve` plus a slice write-back to guest memory).
- Draws: `12×2924 … 12×3148` and `109×56 … 109×69`. In this tree 12 covers depth-target causes (MODE4 half range needing a sampled D32S8 attachment, invalid MSAA depth grid, could not create a depth target); `109` = `100+9`, guest colour format 9 render targets not supported yet.

The `vertices outside their buffer` rejections of the 25 December record (code 12, about 14 per frame) **no longer occur**.

Biased resolves are logged when they succeed (`RT 658 fmt 5 host 92 (640x720) -> 1F6B0000 guest 26 host 92 (640x360) bias -5`); the 8 failures per block are the `fmt 3 -> guest 17` small targets.

## 4. New finding: `Log2TexelBytes()` has no `VK_FORMAT_R16G16B16A16_SNORM`

- Host format 92 has no case there, so it enters the destination base and tile displacement arithmetic as 4 bytes per texel instead of 8.
- Adding `case VK_FORMAT_R16G16B16A16_SNORM: return 3;` makes the whole render thread go quiet about 50 s after start (audio keeps running; the control run with this switch off stops the same way), so it was reverted.
- That means the destination address arithmetic of this 64bpp SNORM chain is tightly coupled to the texel size, which is probably where "written somewhere else, read back as zero" comes from.

## 5. Next

1. Port the rectangle-list depth clamp to the native path (today it only clamps on `PA_CL_CLIP_CNTL.clip_disable`, and the 32×32×32 grading table is drawn with z/w = -9 rectangles).
2. Use `--banjo_native_target_trace` with per-draw readback to find the first draw that should have colour but stays zero.
3. Check whether the `14×8` biased-resolve failures leave the auto-exposure luminance target with stale data (a luminance that stays zero multiplies the scene colour to zero).
4. Fix the SNORM texel-size arithmetic before making it the default.

## 6. Questions

1. The class 5 view the `1E2B0000` resolve reads is 640×720, while the copy rectangle is only 640×360 at 0,0 — is that top 360 rows the wrong half to begin with?
2. How does the texel size of a `k_16_16_16_16` → `R16G16B16A16_SNORM` host target enter the destination base and tile displacement in LP3 / NFSMW? Adding the SNORM case stalls the render thread — is that a known coupling?
3. When one EDRAM base changes guest format three times in a frame and only one of them is actually drawn, how does LP3 decide which view's pixels the resolve should receive?
4. Should the occasional biased (bias -5) resolve failures be fixed before chasing the scene colour?

</details>
