#!/usr/bin/env bash
# ferramenta temporária com tela: tela.sh NOME /caminho/abs/tool.gd [args]
export PATH="$HOME/.local/bin:$PATH"
n="$1"; sc="$2"; shift 2
d="/tmp/cp/data/t_$n"; mkdir -p "$d"
export XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true
cd "${GAME_DIR:-/home/user/games-and-games/noite-de-luta}"
s=$(date +%s)
timeout "${T:-110}" xvfb-run -a -s "-screen 0 1200x1200x24" godot --audio-driver Dummy --path . --resolution "${RES:-640x640}" --script "$sc" -- "$@" > "/tmp/cp/out/t_$n.txt" 2>&1
echo "== $n: código $? em $(( $(date +%s)-s )) s"; grep -E "SCRIPT ERROR|^ERROR|Parse Error|SHADER ERROR" "/tmp/cp/out/t_$n.txt" | sort | uniq -c | head -5
