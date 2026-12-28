#!/usr/bin/env bash
# Requer os modelos de exportação do Godot 4.7.2. A pasta de saída é opcional.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"
out=${1:-build}
mkdir -p "$out/windows"
touch "$out/.gdignore"
stage=$(mktemp -d "$out/.export-XXXXXXXX")
bash tools/chk.sh | tail -1
# O pré-processamento de shaders do Windows exige uma placa com Vulkan.
# Em máquinas sem vídeo, use VIDEO=0 para gerar o pacote de testes.
video=(--headless)
if [[ "${VIDEO:-auto}" = 1 || ( "${VIDEO:-auto}" = auto && "${OS:-}" = Windows_NT ) ]]; then
    video=(--rendering-driver vulkan --audio-driver Dummy)
fi
# Uma exportação com erro nunca deve empacotar o executável de uma versão anterior.
if ! godot "${video[@]}" --path . --export-release Windows "$stage/Podium.exe" >"$stage/export.log" 2>&1 ||
    grep -q 'ERROR:' "$stage/export.log" || [[ ! -s "$stage/Podium.exe" ]]; then
    cat "$stage/export.log" >&2
    exit 1
fi
cp tools/LEIA-ME-windows.txt "$stage/LEIA-ME.txt"
cp tools/UNIFORMES-WINDOWS.txt "$stage/UNIFORMES.txt"
cp CREDITOS.md "$stage/"
(
    cd "$stage"
    sha256sum Podium.exe > SHA256.txt
    zip -q -6 Podium-windows.zip Podium.exe LEIA-ME.txt UNIFORMES.txt CREDITOS.md SHA256.txt
    unzip -tq Podium-windows.zip
)
mv "$stage"/{Podium.exe,LEIA-ME.txt,UNIFORMES.txt,CREDITOS.md,SHA256.txt} "$out/windows/"
mv "$stage"/{Podium-windows.zip,export.log} "$out/"
rmdir "$stage"
ls -la "$out/Podium-windows.zip"
