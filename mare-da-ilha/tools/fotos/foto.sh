#!/bin/bash
# foto.sh ferramenta args... (roda em segundo plano o chamador; imprime só erros úteis)
cd /home/claude/games-and-games/mare-da-ilha; export PATH=$HOME/.local/bin:$PATH
timeout ${TMO:-110} xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution ${RES:-1280x720} -- --tool="$@" 2>&1 | grep -vE '^$|^Godot|Vulkan|ALSA|audio' | head -${LIN:-30}
