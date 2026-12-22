# patched SDK files（本轮完整快照的 SHA-256，便于校验）

本地 3 份修改后文件的校验值，用于确认你手上的文件与本轮结论一致：

```
（由本地生成，见下方命令）
```

重建方式（在本地工作树执行）：

```bash
sha256sum sdk/src/graphics/vulkan/command_processor.cpp \
         sdk/src/graphics/vulkan/render_target_cache.cpp \
         sdk/include/rex/graphics/vulkan/render_target_cache.h
```
