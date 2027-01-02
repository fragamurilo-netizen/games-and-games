#!/bin/bash
# Toca só o corpo em pé (`stand_3d.gd`) em cima de lugares já gravados por `rodar.sh` e mede.
#   tools/laboratorio/base_em_pe.sh PASTA_GRAVADA PASTA_NOVA caso1,caso2
set -u
aqui=$(cd "$(dirname "$0")/../.." && pwd); de=$(realpath "$1"); mkdir -p "$2"; para=$(realpath "$2"); cd "$aqui"
export XDG_DATA_HOME=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d)
timeout 100 godot --headless --path . --script res://tools/base_em_pe.gd -- --de=$de --para=$para --casos=$3 "${@:4}" > $para/base.log 2>&1
grep -vE "^$|^Godot Engine" $para/base.log | head -12
IFS=,; for c in $3; do python3 tools/captura/laboratorio.py medir $para/$c.bin 2>/dev/null; python3 tools/laboratorio/atraso.py $para/$c.bin; done
