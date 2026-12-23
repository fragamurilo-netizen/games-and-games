#!/usr/bin/env bash
# Gera build/Podio-windows.zip. Precisa dos modelos de exportação do Godot 4.7.2 em
# ~/.local/share/godot/export_templates/4.7.2.stable (arquivo Godot_v4.7.2-stable_export_templates.tpz do site do Godot).
set -e
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
bash tools/chk.sh | tail -1
mkdir -p build/windows; touch build/.gdignore
godot --headless --path . --export-release Windows build/windows/Podio.exe 2>&1 | grep -E "ERR|rror" || true
cp tools/LEIA-ME-windows.txt build/windows/LEIA-ME.txt; cp LICENCAS.txt build/windows/
(cd build/windows && zip -q -9 ../Podio-windows.zip Podio.exe LEIA-ME.txt LICENCAS.txt)
ls -la build/Podio-windows.zip
