#!/bin/bash
# Toca lutas inteiras sem tela e grava cada quadro dos dois corpos. Cada caso num processo, quatro por vez.
#   tools/laboratorio/rodar.sh PASTA [CASOS.json] caso1 caso2 ...
# Depois:  python3 tools/captura/laboratorio.py medir PASTA/caso1.bin
set -u
aqui=$(cd "$(dirname "$0")/../.." && pwd)
dir=$1; shift
casos=$aqui/tools/laboratorio/casos.json
case "${1:-}" in *.json) casos=$(realpath "$1"); shift;; esac
mkdir -p "$dir"; dir=$(realpath "$dir"); cd "$aqui"
one() { n=$1; export XDG_DATA_HOME=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d)
  timeout 280 godot --headless --fixed-fps 60 --path . --script res://tools/laboratorio_luta.gd -- --casos=$casos --dir=$dir --so=$n > $dir/$n.log 2>&1
  grep -E "quadros|ERROR|SCRIPT" $dir/$n.log | head -4; }
export -f one; export casos dir
[ $# -eq 0 ] && set -- $(python3 -c "import json,sys;print(*[c['nome'] for c in json.load(open(sys.argv[1]))])" "$casos")
printf '%s\n' "$@" | xargs -P 4 -I{} bash -c 'one {}'
