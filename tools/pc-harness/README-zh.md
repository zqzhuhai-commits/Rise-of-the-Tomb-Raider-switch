# PC 调试环实验脚本（llvmpipe / Vulkan）

这些脚本用来复现 `docs/RENDER-STATUS-2026-12-22-zh.md` 里的数据。环境是 WSL Ubuntu + Mesa llvmpipe（软件 Vulkan），实测 1.0–1.5 fps，这是硬约束。

## 文件

| 文件 | 用途 |
|---|---|
| `build_runtime.sh` | 重编 SDK + app（Tail 成 rebildN.log，FIN 靠 EXIT=0 + grep error） |
| `run_baseline_430s.sh` | 带 `MarkRangeAsResolved` 修复的基线长跑，每 40 s 截图，430 s |
| `rawppm2png.py` | PPM → PNG（WSL 里没装 PIL，纯 Python 手写 PNG） |
| `pstats.py` | PPM 采样统计：mean / 非黑占比 |

本机还有一批本轮用过的变体脚本（`run_clamp1b` / `run_const018b` / `run_rbnone` / `run_nobloom2` / `run_rdiag3` / `run_probebfb` / `run_fbdump` / `run_sweeptag` / `run_map2d0`，命名前缀均为 `run_*_20261222.sh`），结构与本目录的 `run_baseline_430s.sh` 完全一致，只改 cvar 组合与时长，未随本次提交上传。

## 调用方式

脚本必须存成 LF 换行。从 Windows 侧调用时，`bash -lc "..."` 会把参数吞掉，不要用：

```powershell
& 'C:\Windows\System32\wsl.exe' -d Ubuntu -u root bash /mnt/d/Codex/rottr-nx-port/out/pc_runs/run_long2_20261222.sh
```

长跑（>300 s）请放后台轮询，不要阻塞在前台。

## 脚本里缺一不可的几行

```bash
export SDL_AUDIODRIVER=dummy
export LD_LIBRARY_PATH=/mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64
pkill -f renut; sleep 1
rm -f capturas/*.png
timeout --signal=TERM --kill-after=8s 430s ./renut <args>
```

- 参数名是 `--game_data_root` / `--update_data_root`，**不是** `--game_root` / `--update_root`；
- 截图参数是 `--nfsmw_captura_cada_s` / `--nfsmw_captura_max`，**不是** `--vulkan_captura_*`；
- 截图落在 `app/out/pc-linux/capturas/captura_NNN_XXXXs.png`（1280x720，约 2.7 MB），每次运行前会被清空，重要帧要立刻拷走。

## 判构建成功

只看两件事：脚本打印 `EXIT=0`，以及 `grep -m8 "error:" rebildN.log` 没有输出。
无匹配时 grep 返回码是 1，**这不代表构建失败**；不要在脚本里对编译输出用 `tail`，会把 error 行吞掉。
