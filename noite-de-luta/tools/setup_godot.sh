#!/usr/bin/env bash
# Instala o Godot 4.7.2 (Linux, sem editor gráfico necessário) em ~/.local/bin/godot.
# Uso: bash noite-de-luta/tools/setup_godot.sh   (serve como "setup script" do ambiente do Codex)
# Precisa de acesso a github.com. Opcional: TEMPLATES=1 baixa também os modelos de exportação Android.
set -euo pipefail
VER="4.7.2"
BIN="$HOME/.local/bin"
mkdir -p "$BIN"
if ! command -v godot >/dev/null 2>&1 || ! godot --version 2>/dev/null | grep -q "^$VER"; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/g.zip" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip"
  unzip -q -o "$tmp/g.zip" -d "$tmp"
  install -m 755 "$tmp/Godot_v${VER}-stable_linux.x86_64" "$BIN/godot"
  rm -rf "$tmp"
fi
case ":$PATH:" in *":$BIN:"*) ;; *) echo "export PATH=\"$BIN:\$PATH\"" >> "$HOME/.bashrc"; export PATH="$BIN:$PATH";; esac
if [ "${TEMPLATES:-0}" = "1" ]; then
  dst="$HOME/.local/share/godot/export_templates/${VER}.stable"
  mkdir -p "$dst"; tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/t.tpz" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_export_templates.tpz"
  unzip -q -o "$tmp/t.tpz" 'templates/android_*' 'templates/version.txt' -d "$tmp"
  cp "$tmp"/templates/* "$dst"/; rm -rf "$tmp"
fi
# Primeira importação (gera .godot/, que não vai para o git).
cd "$(dirname "$0")/.."
# O editor às vezes aborta no meio e deixa imagens sem importar: a passada seguinte continua dali.
for i in 1 2 3; do
  godot --headless --path . --import >/dev/null 2>&1 && break
  echo "Importação interrompida (passada $i)." >&2
done
godot --version
