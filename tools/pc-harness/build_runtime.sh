#!/bin/bash
cd /mnt/d/Codex/rottr-nx-port
cmake --build app/out/pc-linux --target renut -j6 > /mnt/d/Codex/rottr-nx-port/out/pc_runs/rebuild40.log 2>&1
echo "EXIT=$?"
grep -m8 "error:" /mnt/d/Codex/rottr-nx-port/out/pc_runs/rebuild40.log
