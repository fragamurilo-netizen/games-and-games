#!/usr/bin/env bash
# Atualiza as classes e compila tudo.
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
godot --headless --path . --import >/dev/null 2>&1; bash tools/run.sh check | grep -v "gdscript_resource_format\|Failed to load script"
