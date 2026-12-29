#!/bin/bash
# exporta.sh: refaz assets/veiculos/jipe_*.res a partir do Cidades Vivas, numa cópia temporária.
set -e
AQUI=$(cd "$(dirname "$0")/../.." && pwd); C=$(mktemp -d)
cp -r "$AQUI/../cidades-vivas/." "$C/"; cp "$AQUI/tools/veiculos/exporta_jipe.gd" "$C/"
printf '[gd_scene format=3]\n[ext_resource type="Script" path="res://exporta_jipe.gd" id="1"]\n[node name="x" type="Node"]\nscript = ExtResource("1")\n' > "$C/exporta_jipe.tscn"
${GODOT:-godot} --headless --import --path "$C" > /dev/null 2>&1 || true
${GODOT:-godot} --headless --path "$C" res://exporta_jipe.tscn -- --out="$AQUI/assets/veiculos"
rm -rf "$C"
