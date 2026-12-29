#!/bin/bash
cd /home/claude/games-and-games/mare-da-ilha; export PATH=$HOME/.local/bin:$PATH
timeout ${TMO:-100} godot --headless --path . -- --tool="$@" 2>&1 | grep -vE '^$|^Godot'
