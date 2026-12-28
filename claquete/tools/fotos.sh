#!/usr/bin/env bash
# Fotos de todas as telas, em build/fotos (ou na pasta dada). Falha se alguma tela der erro de script.
cd "$(dirname "$0")/.." || exit 1
out="${1:-$PWD/build/fotos}"; log="$(mktemp)"
xvfb-run -a -s "-screen 0 1600x900x24" timeout 150 godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x900 -- --tool=fotos --saida="$out" > "$log" 2>&1
cod=$?
grep -E '^foto|SCRIPT ERROR|Parse Error|ERROR:|^ +at: .*res:' "$log"
if [[ $cod -ne 0 ]] || grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then echo "FOTOS COM ERRO (saída $cod)"; exit 1; fi
