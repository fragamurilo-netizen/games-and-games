#!/usr/bin/env bash
# prancha da luta 3D: real.sh SAIDA RES [args]   (GAME_DIR escolhe a árvore)
export PATH="$HOME/.local/bin:$PATH"
out="$1"; res="$2"; shift 2
d="/tmp/cp/data/re_$(basename $out)"; mkdir -p "$d"
export XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true
cd "${GAME_DIR:-/home/user/games-and-games/noite-de-luta}"
s=$(date +%s)
timeout "${T:-170}" xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution "$res" --script "res://tools/${RUN:-realismo_sheet}.gd" -- --out="$out" "$@" > "$out.txt" 2>&1
echo "== $(basename $out): código $? em $(( $(date +%s)-s )) s"; grep -E "SCRIPT ERROR|^ERROR|Parse Error|SHADER ERROR" "$out.txt" | sort | uniq -c | head -5
