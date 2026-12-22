#!/usr/bin/env bash
# Roda uma ferramenta: bash tools/run.sh [--foto] NOME [args]. Sem --foto, sem tela.
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
F='^$|libspeechd|^Godot|Vulkan|ALSA|audio|at: (init_output|_check|_free_rids|cleanup|clear)|leaked|still in use|Backtrace|backtrace|^ +\[[0-9]\] _(ready|run) \(res://(tools|scripts/main)'
if [[ "$1" == "--foto" ]]; then shift
  timeout "${TMO:-110}" xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution "${RES:-1280x720}" -- --tool="$@" 2>&1 | grep -vE "$F" | head -"${LIN:-40}"
else
  timeout "${TMO:-110}" godot --headless --path . -- --tool="$@" 2>&1 | grep -vE "$F" | head -"${LIN:-60}"
fi
