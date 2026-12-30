#!/usr/bin/env bash
# vivo.sh NOME RES [args]: sobe a bancada
export PATH="$HOME/.local/bin:$PATH"
n="$1"; res="$2"; shift 2
d="/tmp/cp/data/vivo_$n"; mkdir -p "$d"; rm -f /tmp/cp/vivo/$n.*
export XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true
cd "${GAME_DIR:-/tmp/cp/prox/noite-de-luta}"
exec xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution "$res" --script /tmp/cp/tmptools/vivo.gd -- --nome=$n "$@" > /tmp/cp/vivo/$n.txt 2>&1
