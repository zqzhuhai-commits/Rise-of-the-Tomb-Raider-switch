#!/bin/bash
cd /mnt/d/Codex/rottr-nx-port/app/out/pc-linux || exit 1
export SDL_AUDIODRIVER=dummy
export LD_LIBRARY_PATH=/mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64
pkill -f renut; sleep 1
rm -f capturas/*.png
timeout --signal=TERM --kill-after=8s 300s ./renut \
 --log_file=/mnt/d/Codex/rottr-nx-port/out/pc_runs/rottr_const018b_20261222.log \
 --game_data_root=/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-game_root \
 --update_data_root=/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-update \
 --user_data_root=/mnt/d/Codex/rottr-nx-port/out/pc_user_owner_20261219 \
 --audio_mute=true --window_start_minimized=false --fullscreen=false \
 --gpu_plugin=xenos --vulkan_submission_diagnostics=false --async_shader_compilation=false \
 --readback_resolve=full --nfsmw_captura_cada_s=60 --nfsmw_captura_max=5 \
 --vulkan_dump_geometry_spirv=false --vulkan_rottr_chain_probe_s=100000 \
 --vulkan_rottr_small_resolve_const_mode=1 --vulkan_rottr_small_resolve_const=0.18 \
 --input_script="95:START@1,101:START@1,140:A@0.5,180:A@0.5,240:A@0.5"
echo RUN_EXIT_$?
