# UI 层绘制顺序与像素着色器归属（2026-12-23 第 28 轮）

## 中文

### 1. 这轮先排除了一个假设

上一轮怀疑：`0x2D0` 上的 UI 绘制之所以变成纯色块，是因为端口把"分析认为不写颜色"的 pixel shader
丢弃了（`IsPixelShaderNeededWithRasterization` 返回 false → `pixel_shader = nullptr`）。

为此新增 cvar：

```
--vulkan_rottr_keep_ps_always=true   # 即使分析说不写颜色，也保留绑定的 PS
```

实测 100 s（菜单 80 s 抓图）：**画面与不带该开关时完全一致**——面板仍是纯黑，文字仍然没有。
→ "PS 被丢弃"不是黑块与丢字的成因。

### 2. 新增逐笔诊断字段

`--vulkan_rottr_log_draw_frame_base=720 --vulkan_rottr_log_draw_frame_at_s=12 --vulkan_rottr_log_draw_frame_max=400`
的每一行现在追加：

| 字段 | 含义 |
|---|---|
| `psreg=` | 寄存器层面真正绑定的 PS hash（即使随后被丢弃也记录） |
| `psnull=` | 1 = 该笔的 PS 被"不需要"判定丢弃 |
| `ec=` | `RB_MODECONTROL.edram_mode` |
| `cm=` | `RB_COLOR_MASK` 低 16 位（颜色通道写掩码） |
| `wct=` | PS 的 `writes_color_targets()` 位图 |
| `kill=` | PS 是否会 `kill` 像素 |
| `prim=` | `VGT_DRAW_INITIATOR.prim_type` |

### 3. 结论一：`0x2D0` 里 93% 的绘制是合法的空操作

一帧 400 笔里 **374 笔** 是同一形态：

```
psreg=A4A965C189287B99 psnull=1 ec=4 cm=0000 wct=01 kill=0 prim=1 idx=1
```

`cm=0000` = 颜色通道写掩码全关，`idx=1` = 一个索引。这类绘制在真机上同样不写任何像素，
Xenia 系端口把它判成"不需要 pixel shader"是正确的。之前把这些笔当成"UI 丢失"是误读。

### 4. 结论二：真正的 UI 只有 ~26 笔，且顺序是对的

同一帧内真实的 UI 提交顺序：

```
draw   1  ps=0000000000000000                                    (清屏/背景)
draw   2  ps=9C1E08B0A3E866BC idx=300 blend=07060706             (面板底板，纯色)
draw   4  ps=A4A965C189287B99 idx=108 blend=07060706
draw  14  ps=85CB342FE25698B9 idx=6   blend=01060106 tf0=256x64   (字形)
draw  15  ps=9C1E08B0A3E866BC idx=48  blend=07060706             (按钮底)
draw  16  ps=1C655FDBDDB1E69D idx=56  blend=07060706 tf0=1024x1024 (图标/图集)
draw  17  ps=85CB342FE25698B9 idx=6                              (字形)
...
draw  26  ps=1C655FDBDDB1E69D idx=2240
```

即：**底板先画，字形与图标后画，顺序正确**。所以"UI 先画、3D 后洗掉"的假说也不成立。

### 5. 结论三：字形图页里有像素，但采样参数很反常

字形绘制采样的 256×64 页在不同时刻是这些地址，且都**不是空的**：

| 时刻 | tf0 | 零值抽样 | 格式 |
|---|---|---|---|
| 0.6 s | `1B7E0000` | 0 / 4096 | `f50` / `e1` |
| 0.6 s | `1B7F0000` | 1655 / 4096 | `f51` / `e1` |
| 1.0–1.3 s | 同上（重复） | 同上 | |
| 2.2 s | `17D69000` | 217 / 4096 | `f51` / `e1` |
| 2.2 s | `17D64000` | 756 / 4096 | `f2` / `e0` |

注意两件事：

1. 同一批字形绘制里 `f50 / f51 / f2` 与 `e1 / e0` **混用**，而 3D 场景纹理走的是另一套格式；
2. 这些页都在 0–2.5 s 内被采样，随后 100 s 内**再也没有出现过字形绘制**（日志上限所致，
   但至少说明菜单出现前的这几秒是字形绘制的唯一窗口）。

下一步就是把 `256×64` 这一页按声明格式转成 PNG 直接看：如果能看到可读的字形轮廓，问题在采样/混合；
如果是一片雪花，问题在格式解释。

## English

### Round 28 — UI draw order and pixel-shader attribution

**Ruled out:** the black panel and the missing text are *not* caused by dropping a bound pixel
shader. A new switch `--vulkan_rottr_keep_ps_always=true` keeps the shader even when the ucode
analysis claims it writes no colour; a full 100 s run with it produced a byte-identical frame.

**Per-draw diagnostics added:** `psreg` (shader actually bound in the register file), `psnull`
(dropped by the "not needed" rule), `ec` (`edram_mode`), `cm` (`RB_COLOR_MASK`), `wct`
(`writes_color_targets`), `kill`, `prim`.

**Finding 1 — most "UI" draws are legal no-ops.** Of 400 draws into `0x2D0` in one frame, 374 look
like `psreg=A4A965C189287B99 psnull=1 ec=4 cm=0000 idx=1 prim=1`. With the colour write mask at zero
the real GPU writes nothing either; discarding them is correct.

**Finding 2 — the real UI is ~26 draws and its order is right.** Panel fill
(`9C1E08B0`, 300 indices) comes first, then glyphs (`85CB342F`, 6 indices, `blend=01060106`), then
atlas quads (`1C655FDB`). Text is submitted *after* the panel, so draw order does not explain the
loss.

**Finding 3 — glyph pages hold pixels, but their fetch state is odd.** The 256×64 pages sampled by
the glyph shader are `1B7E0000` (0/4096 zero samples, `f50`/`e1`), `1B7F0000` (1655/4096, `f51`/`e1`),
`17D69000` (217/4096, `f51`/`e1`) and `17D64000` (756/4096, `f2`/`e0`) — a mix of `f50`, `f51` and
`f2` with two different endianness values, while 3D textures use another set entirely.

Next step: dump that 256×64 page as a PNG using its declared format. Readable glyph outlines mean the
bug is in sampling/blending; noise means the format is being decoded wrongly.
