# 本轮全量附件索引（2026-12-22）

本页取代 `docs/REPO-STRUCTURE-2026-12-22-zh.md` §5 里“体积过大未上传”的说法：下列文件已全部以真实字节提交进本仓库。

## 1. 代码与数据

| 文件 | 字节 | SHA-256 |
|---|---|---|
| `patches/2026-12-22-vulkan-rottr.patch` | 228206 | `360f7b3e016aec26f3f4b1fe97d21b552511221c75fdf8e5631539e1c24624df` |
| `docs/rottr-lab-notes.md` | 190218 | `9b58d8bd9e309d2e2e574670bbf1c2705b378a4f4b78247ab08da24b87f5ea39` |
| `sdk/src/graphics/vulkan/command_processor.cpp`（含核心修复） | 494237 | `7bc6bbadbf508ffd70111a04d935d001e7dd60b6e516eb804828477d1bd00742` |
| `sdk/src/graphics/vulkan/render_target_cache.cpp` | 390698 | `585d9250b8485e313b0c12a275afd88eaf825524e7cfb90c01b027918b89b7ec` |
| `sdk/include/rex/graphics/vulkan/render_target_cache.h` | 44697 | `9c85ba409db88c5b3b975b8a7c682463a38044522795a7229616356dcbf498ca` |

下载后可校验：

```bash
sha256sum command_processor.cpp render_target_cache.cpp render_target_cache.h
```

用法二选一：

- 基线一致：直接拿三份文件覆盖你 SDK 的同名文件；
- 基线不一致：只用 `patches/FIX-2026-12-22-zh.md` 里的两段片段手工插入（`MarkRangeAsResolved` 调用 + 对应的 cvar）。

`patches/2026-12-22-vulkan-rottr.patch` 是对着一个较早的 SDK 快照生成的，跨 fork 直接 `git apply` 可能因行号/上下文不一致而失败，仅作为���完改动”的参考。

## 2. 证据图（已入仓，以下链接为仓库内相对路径）

基线 120 s：整屏椭圆辉光，无任何几何结构（mean 88.8，145 色）

![baseline 120s](imgs/01-baseline-glow-120s.png)

钳制到 ±1.0 的同一时刻：辉光里出现浅青矩形与斑点区（101.6，632 色）

![clamp 120s](imgs/02-clamp-120s.png)

填常数 0.18：137.6，420 色

![const018](imgs/03-const018-120s.png)

EDRAM `0x2D0` f0 @120 s：完全正确的房间 G-buffer/法线图（墙、书桌、显示器、书架、台灯）——证明 3D 几何与贴图本身是算对的

![2d0 gbuffer](imgs/04-edram2d0-gbuffer.png)

EDRAM `0x388` f1 @120 s：这就是屏幕上看到的东西，白辉光 + 黑面板

![388 oncamera](imgs/05-edram388-oncamera.png)

前台缓冲线性 dump（tiled 未解，横条纹；仅作亮度证据）

![frontbuffer](imgs/06-frontbuffer-raw.png)

Bink CG 40 s：正常（mean 65.9，136 色）

![cg ok](imgs/07-cg-ok-40s.png)

321 s：整屏平白卡死

![stuck white](imgs/08-stuck-white-321s.png)

## 3. 仍未入仓的部分

- `app/` 与 `sdk/` 的**整棵源码树**（约 2.5 万个文件，含 `thirdparty/`）：只能靠 `git push`，网页上传不现实；
- `app/assets/default.xex(xexp)`、`app/generated/**`：由游戏 XEX 派生，按仓库规矩不入公开仓。

所以“别人能继续编译”的完整条件：本仓库（app 侧）+ SDK 上游固定 commit + 本页的 3 份 SDK 文件（或两段片段），三者叠起来即可。
