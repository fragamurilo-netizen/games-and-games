#!/usr/bin/env bash
# Gera build/Podium-windows.zip. Precisa dos modelos de exportação do Godot 4.7.2 em
# ~/.local/share/godot/export_templates/4.7.2.stable (arquivo Godot_v4.7.2-stable_export_templates.tpz do site do Godot).
set -e
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
bash tools/chk.sh | tail -1
mkdir -p build/windows; touch build/.gdignore
godot --headless --path . --export-release Windows build/windows/Podium.exe 2>&1 | grep -E "ERR|rror" || true
cp tools/LEIA-ME-windows.txt build/windows/LEIA-ME.txt
cp tools/UNIFORMES-WINDOWS.txt build/windows/UNIFORMES.txt
(cd build/windows && zip -q -9 ../Podium-windows.zip Podium.exe LEIA-ME.txt UNIFORMES.txt)
ls -la build/Podium-windows.zip
