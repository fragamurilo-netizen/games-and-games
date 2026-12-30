#!/usr/bin/env bash
# O dedo nas telas do celular: os casos certos e quatro macacos com toques ao acaso, tudo ao mesmo tempo.
#   bash tools/toque.sh [semente]     TELA=412x892
cd "$(dirname "$0")/.." || exit 1
S="${1:-1}"; TELA="${TELA:-412x892}"; log="$(mktemp -d)"; cod=0
roda() { xvfb-run -a -s "-screen 0 1200x2700x24" timeout "${LIM:-150}" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution "$TELA" -- --celular --entalhe=34,16 --tool=toque "${@:2}" > "$log/$1" 2>&1; }
[[ -z $SO || $SO == certo ]] && roda certo &
[[ -z $SO || $SO == macaco ]] && for i in 0 1 2; do roda "macaco$i" "--macaco=$((S * 4 + i))" & done
wait
grep -hE '^toque|^FALHOU' "$log"/* ; grep -hE "terminou" "$log"/*
if grep -qE "SCRIPT ERROR|Parse Error" "$log"/*; then cod=1; cat "$log"/* | grep -vE "leaked|still in use" | grep -A5 -E "SCRIPT ERROR|Parse Error" | awk '!v[$0]++' | cut -c1-200 | head -"${N:-60}"; fi
grep -q FALHOU "$log"/* && cod=1
rm -rf "$log"; exit $cod
