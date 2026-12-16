#!/usr/bin/env bash
# Instala o Godot 4.7.2 (Linux) em ~/.local/bin/godot e faz a primeira importação do projeto.
# Uso: bash cidades-vivas/tools/setup_godot.sh   (serve também como setup script do ambiente)
set -euo pipefail
VER="4.7.2"
BIN="$HOME/.local/bin"
mkdir -p "$BIN"
if [[ ! -x "$BIN/godot" ]] || ! "$BIN/godot" --version 2>/dev/null | grep -q "^$VER"; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/g.zip" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip"
  unzip -q -o "$tmp/g.zip" -d "$tmp"
  install -m 755 "$tmp/Godot_v${VER}-stable_linux.x86_64" "$BIN/godot"
  rm -rf "$tmp"
fi
export PATH="$BIN:$PATH"
cd "$(dirname "$0")/.."
# Primeira importação: gera .godot/ (fora do git) e o cache de classes (class_name).
godot --headless --path . --import >/dev/null 2>&1 || true
godot --version
