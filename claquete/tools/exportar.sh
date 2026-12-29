#!/usr/bin/env bash
# Gera o executável de Windows em build/windows. Baixa só o modelo de exportação necessário.
set -euo pipefail
cd "$(dirname "$0")/.."
VER="4.7.2"; export PATH="$HOME/.local/bin:$PATH"
dir="$HOME/.local/share/godot/export_templates/${VER}.stable"
if [[ ! -f "$dir/windows_release_x86_64.exe" ]]; then
  mkdir -p "$dir"; tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/t.tpz" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_export_templates.tpz"
  unzip -q -j "$tmp/t.tpz" templates/windows_release_x86_64.exe templates/version.txt -d "$dir"
  rm -rf "$tmp"
fi
mkdir -p build/windows
godot --headless --path . --import > /dev/null 2>&1
godot --headless --path . --export-release "Windows" build/windows/Claquete.exe 2>&1 | tee build/exportar.log | tail -5
if grep -qE "SCRIPT ERROR|^ERROR" build/exportar.log; then exit 1; fi
[[ $(stat -c %s build/windows/Claquete.exe) -gt 40000000 ]] || { echo "Executável pequeno demais"; exit 1; }
ls -la build/windows
cp CREDITOS.md build/windows/
mkdir -p build/windows/Licencas
cp assets/fontes/*.txt build/windows/Licencas/
python3 tools/pipeline/creditos.py
cp tools/LEIA-ME.txt build/windows/

for foto in data/fotos/perfis-*.bin; do
  grep -Fq "res://$foto" build/exportar.log || { echo "Pacote ausente na exportação: $foto"; exit 1; }
done
for arq in FOTOS.txt CREDITOS.md LEIA-ME.txt; do test -s "build/windows/$arq"; done
