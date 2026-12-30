#!/bin/bash
# gal.sh args...
cd /home/user/games-and-games/noite-de-luta; export XDG_DATA_HOME=/tmp/xdg
timeout 115 xvfb-run -a -s "-screen 0 800x600x24" godot --audio-driver Dummy --path . --resolution 400x300 --script res://tools/design_shots.gd -- --runner=facegen_galeria_runner --out=/tmp/fg "$@" 2>&1 | grep -E "ERROR|error|rostos em|^rosto|at:|SCRIPT" | head -20
