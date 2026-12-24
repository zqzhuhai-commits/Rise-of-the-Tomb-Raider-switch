# Switch 图标与作者（2026-12-24）

## 改了什么

| 项目 | 旧 | 新 |
| --- | --- | --- |
| 图标 | `tools/switch/icon/katamari_icon.jpg`（katamari 封面） | `tools/switch/icon/rottr_icon.jpg`（Lara 举火把的冰洞构图，256×256 JPEG，quality 92） |
| NACP 作者 | `ChanseyIsTheBest` | `Xiao Fan` |
| NACP 名称 / 版本 | `Rise of the Tomb Raider` / `1.0.2` | 不变 |

源码位置：`app/CMakeLists.txt`

```cmake
set(RENUT_ICON "${CMAKE_CURRENT_SOURCE_DIR}/../tools/switch/icon/rottr_icon.jpg")
...
rexglue_switch_add_nro(renut
    NAME "${RENUT_GAME_NAME}"
    AUTHOR "Xiao Fan"
    VERSION "1.0.2"
    ${RENUT_ICON_ARG})
```

## 打包方式（不重编代码）

改图标/作者不需要重新编译：`nacptool` 重新生成 NACP，`elf2nro` 用现有 ELF 重打包即可。

```bash
nacptool --create "Rise of the Tomb Raider" "Xiao Fan" "1.0.2" renut.nacp
cp renut renut.stripped.elf && aarch64-none-elf-strip --strip-all renut.stripped.elf
elf2nro renut.stripped.elf renut.nro --nacp=renut.nacp --icon=rottr_icon.jpg
```

## 本版成品

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `renut-ROTTR-TU4-2026-12-24-icon.nro` | 92,100,464 B | `C8BB13CFAE2AFF8AB6F9C4D3A2758C79D24DDDC39AF5FD74B9CC586C09DFD12A` |

代码与第 5 版一致（`banjo_gpu_boost=false` + fence 等待日志），只换了图标和作者。
