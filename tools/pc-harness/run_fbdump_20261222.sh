#!/bin/bash
cd /mnt/d/Codex/rottr-nx-port/app/out/pc-linux || exit 1
export SDL_AUDIODRIVER=dummy
export LD_LIBRARY_PATH=/mnt/d/Codex/rottr-nx-port/sdk/out/linux-amd64
pkill -f renut; sleep 1
rm -f capturas/*.png /mnt/d/Codex/rottr-nx-port/out/pc_runs/rottr_fb_*.ppm
timeout --signal=TERM --kill-after=8s 150s ./renut \
 --log_file=/mnt/d/Codex/rottr-nx-port/out/pc_runs/rottr_fbdump_20261222.log \
 --game_data_root=/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-game_root \
 --update_data_root=/mnt/e/BaiduYunDownload/Rise.of.the.Tomb.Raider.CHT.CHS.RF.X360.GOD.Incl.TU4.ALLDLC/port-build/rottr-ultimate-update \
 --user_data_root=/mnt/d/Codex/rottr-nx-port/out/pc_user_owner_20261219 \
 --audio_mute=true --window_start_minimized=false --fullscreen=false \
 --gpu_plugin=xenos --vulkan_submission_diagnostics=false --async_shader_compilation=false \
 --readback_resolve=full --nfsmw_captura_cada_s=125 --nfsmw_captura_max=1 \
 --vulkan_dump_geometry_spirv=false \
 --vulkan_rottr_chain_probe_s=100000 \
 --vulkan_rottr_dump_guest_frames=1 --vulkan_rottr_guest_dump_s=118 \
 --input_script="95:START@1,101:START@1,140:A@0.5"
echo RUN_EXIT_$?
