#!/usr/bin/env bash
# Atualiza as classes e compila tudo. Preserva a saída com erro do Godot para o CI e a exportação.
set -eo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"
godot --headless --path . --import >/dev/null
timeout "${TMO:-110}" godot --headless --path . -- --tool=check 2>&1 |
    grep -vE '^$|^Godot Engine|libspeechd|gdscript_resource_format|Failed to load script'
