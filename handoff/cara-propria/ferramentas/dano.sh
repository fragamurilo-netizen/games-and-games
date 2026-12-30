#!/usr/bin/env bash
# dano.sh PASTA [args]: ensaio de dano 3D (contact_damage_sheet)
export PATH="$HOME/.local/bin:$PATH"
o="$1"; shift; mkdir -p "$o"; rm -f "$o"/*.jpg
d="/tmp/cp/data/dano_$(basename $o)"; mkdir -p "$d"
export XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true
cd "${GAME_DIR:-/home/user/games-and-games/noite-de-luta}"
s=$(date +%s)
timeout "${T:-400}" xvfb-run -a -s "-screen 0 1600x1200x24" godot --audio-driver Dummy --path . --resolution "${RES:-1280x760}" --script res://tools/contact_damage_sheet.gd -- "$o" "$@" > "$o/log.txt" 2>&1
echo "== código $? em $(( $(date +%s)-s )) s, $(ls $o | grep -c jpg) imagens"; grep -E "SCRIPT ERROR|^ERROR|FALHOU" "$o/log.txt" | sort | uniq -c | head
