#!/bin/bash
cd /home/claude/games-and-games/mare-da-ilha; export PATH=$HOME/.local/bin:$PATH
timeout ${TMO:-600} xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution ${RES:-1280x720} --fixed-fps ${FPS:-30} --disable-vsync -- --tool=${FERR:-video_mar} "$@" 2>&1 | grep -vE '^$|^Godot|Vulkan|ALSA|audio' | head -20
