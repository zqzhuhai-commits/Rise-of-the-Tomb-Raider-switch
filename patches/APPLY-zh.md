# 补丁说明 · 2026-12-22 Vulkan 渲染改动

`2026-12-22-vulkan-rottr.patch` 是对 `renut_nx_ultimate_base` 里 rexglue SDK 的三处改动，基线为未改动的上游拷贝。

涉及文件：

```
sdk/include/rex/graphics/vulkan/render_target_cache.h
sdk/src/graphics/vulkan/command_processor.cpp
sdk/src/graphics/vulkan/render_target_cache.cpp
```

## 应用

在 SDK 仓库根目录（与 `sdk/`、`app/` 同级）：

```bash
git apply --check patches/2026-12-22-vulkan-rottr.patch   # 先验证
git apply patches/2026-12-22-vulkan-rottr.patch
```

改完必须重新编译 SDK，**并且把产出的 `.so` 复制到 app 的构建目录**，`renut` 二进制本身不需要重新链接：

```bash
cmake --build app/out/pc-linux -j"$(nproc)"          # 触发 sdk 重编
cp sdk/out/linux-amd64/librexgpu-xenos.so app/out/pc-linux/
```

注意：改 `sdk/include/**` 会打穿 PCH，重编译约 8–10 分钟。若报 `stdint.h has been modified`：

```bash
find app/out/pc-linux -name '*.pch' -delete
```

## 内容分级

| 改动 | 性质 | 默认行为 |
|---|---|---|
| `MarkRangeAsResolved` 调用 | **修法** | 生效（`vulkan_rottr_resolve_marks_textures=true`） |
| 小缓冲 sanitize 扩展（const 模式、mean 日志、mode0 不钳制） | 诊断 | 关闭（`small_resolve_override=0`） |
| PPM dump 命名 / slot 上限 8→12 / base 过滤 | 诊断 | 不影响渲染 |
| 探针 cvar（probe/census/capture/skip） | 诊断 | 全部默认关闭 |

即：只应用补丁、不传任何 cvar，行为变化**只有** `MarkRangeAsResolved` 这一条，其余全部是关着的诊断通道。

## 已知风险

- slot 上限 8→12 会多占约 4×N 的 dump 缓冲区（仅在使用 sweep/census 探针时才分配），正常渲染路径不受影响；
- `MarkRangeAsResolved` 会让更多纹理被判定为已更新，实测帧率不变（llvmpipe 下 1.0 fps），但在真 GPU 上建议复测一次；
- 补丁不含任何针对 ROTTR 的硬编码地址逻辑（所有 base 都来自 cvar 或运行时读取），可安全用于其它 Xenia 移植。
