# 本轮全量附件索引（2026-12-22）

修正：上文 docs/REPO-STRUCTURE-2026-12-22-zh.md 里说的“体积过大未上传”在这里补齐——大文件与二进制图片改走直链，按 SHA-256 校验。

## 1. 代码与数据

| 文件 | 字节 | SHA-256 | 直链 |
|---|---|---|---|
| 完整 unified diff（相对 SDK 上游快照） | 228206 | `360f7b3e016aec26f3f4b1fe97d21b552511221c75fdf8e5631539e1c24624df` | https://aka.doubaocdn.com/s/UXNjBOD77v |
| 实验笔记 §1–§23 | 190218 | `9b58d8bd9e309d2e2e574670bbf1c2705b378a4f4b78247ab08da24b87f5ea39` | https://aka.doubaocdn.com/s/IbVWQUg0Jj |
| `sdk/src/graphics/vulkan/command_processor.cpp`（含核心修复） | 494237 | `7bc6bbadbf508ffd70111a04d935d001e7dd60b6e516eb804828477d1bd00742` | https://aka.doubaocdn.com/s/poNQxqYshp |
| `sdk/src/graphics/vulkan/render_target_cache.cpp` | 390698 | `585d9250b8485e313b0c12a275afd88eaf825524e7cfb90c01b027918b89b7ec` | https://aka.doubaocdn.com/s/0MXqfuK71m |
| `sdk/include/rex/graphics/vulkan/render_target_cache.h` | 44697 | `9c85ba409db88c5b3b975b8a7c682463a38044522795a7229616356dcbf498ca` | https://aka.doubaocdn.com/s/GTBAgbWTmu |

校验：

```bash
sha256sum command_processor.cpp render_target_cache.cpp render_target_cache.h
```

两份 `.cpp` 可以直接整文件覆盖你本地的同名文件（前提是 SDK 基线一致）；基线不一致时请只用 `patches/FIX-2026-12-22-zh.md` 里的两段片段手工插入。

## 2. 证据图

基线 120 s：整屏椭圆辉光，无任何几何结构（mean 88.8，145 色）

![baseline 120s](https://aka.doubaocdn.com/s/ewpIbYFZHV)

钳制到 ±1.0 后的同一时刻：辉光里出现浅青矩形与斑点区（101.6，632 色）

![clamp 120s](https://aka.doubaocdn.com/s/hhSYCmXCbC)

填常数 0.18：137.6，420 色

![const018](https://aka.doubaocdn.com/s/xLzae2EVri)

EDRAM `0x2D0` f0 @120 s：完全正确的房间 G-buffer/法线图（墙、书桌、显示器、书架、台灯）——证明 3D 几何与贴图本身是算对的

![2d0 gbuffer](https://aka.doubaocdn.com/s/7jgrO1xUE6)

EDRAM `0x388` f1 @120 s：这就是屏幕上看到的东西，白辉光 + 黑面板

![388 oncamera](https://aka.doubaocdn.com/s/uqXBIfrCPD)

前台缓冲线性 dump（tiled 未解，横条纹；仅作亮度证据）

![frontbuffer](https://aka.doubaocdn.com/s/BPRcRYUPvv)

Bink CG 40 s：正常（mean 65.9，136 色）

![cg ok](https://aka.doubaocdn.com/s/i2Jls7AWQp)

321 s：整屏平白卡死

![stuck white](https://aka.doubaocdn.com/s/81JtVLkLvg)

## 3. 直链的局限

这些链接是临时 CDN 直链，不保证长期有效。长期可靠的保存方式是把上述 5 个二进制/大文本文件直接提交进仓库——这一步需要仓库的 git 写权限（本机无凭据、内置浏览器未登录）。拿到权限后一条命令即可补齐：

```bash
git -C D:/Codex/rottr-nx-port/dist/gh-20261222 push origin HEAD:main
```

（该本地仓库已 commit 全部 26 个文件，remote 已指向本仓库。）
