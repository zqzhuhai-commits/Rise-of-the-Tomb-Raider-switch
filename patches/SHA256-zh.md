# 本轮 patched SDK 文件的 SHA-256

本地 3 份修改后文件的校验值（2026-12-22 构建所用版本），用于确认你手上的文件与本轮结论一致：

```
7bc6bbadbf508ffd70111a04d935d001e7dd60b6e516eb804828477d1bd00742  494237  sdk/src/graphics/vulkan/command_processor.cpp
585d9250b8485e313b0c12a275afd88eaf825524e7cfb90c01b027918b89b7ec  390698  sdk/src/graphics/vulkan/render_target_cache.cpp
9c85ba409db88c5b3b975b8a7c682463a38044522795a7229616356dcbf498ca   44697  sdk/include/rex/graphics/vulkan/render_target_cache.h
```

校验（在本地工作树根目录执行）：

```bash
sha256sum sdk/src/graphics/vulkan/command_processor.cpp \
         sdk/src/graphics/vulkan/render_target_cache.cpp \
         sdk/include/rex/graphics/vulkan/render_target_cache.h
```

两份 `.cpp` 的大小差异主要来自诊断探针（PPM dump、resolve 签名表、guest frame dump、逐 draw 捕获等），它们默认全部关闭，不影响 `MarkRangeAsResolved` 这条核心修复的行为。
