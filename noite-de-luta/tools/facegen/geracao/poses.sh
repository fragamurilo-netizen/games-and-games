#!/bin/bash
cd /home/user/games-and-games/noite-de-luta; export XDG_DATA_HOME=/tmp/xdg2
timeout 110 xvfb-run -a -s "-screen 0 800x900x24" godot --audio-driver Dummy --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses "$@" 2>&1 | grep -vE "godot-cpu|set_use_vsync|^$|Godot Engine|OpenGL|V-Sync" | tail -30
