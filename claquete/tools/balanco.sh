#!/usr/bin/env bash
# Equilíbrio: três inícios em paralelo, com o robô jogando. bash tools/balanco.sh [anos] [partidas]
cd "$(dirname "$0")/.." || exit 1
d="$(mktemp -d)"
for i in medio independente gigante; do
  godot --headless --path . -- --tool=balanco --inicio=$i --anos="${1:-8}" --partidas="${2:-6}" > "$d/$i" 2>&1 &
done
wait; cat "$d"/{medio,independente,gigante} | grep -v -e '^Godot' -e '^$'; rm -rf "$d"
