#!/usr/bin/env bash
# Verificação completa: dados, scripts, regras e telas. É o mesmo comando aqui e no GitHub.
#   bash tools/ci.sh          tudo
#   bash tools/ci.sh rapido   sem as telas (dispensa xvfb)
set -uo pipefail
cd "$(dirname "$0")/.."
VER="4.7.2"; BIN="$HOME/.local/bin"; mkdir -p "$BIN"; export PATH="$BIN:$PATH"
if ! godot --version 2>/dev/null | grep -q "^$VER"; then
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/g.zip" "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip" || exit 1
  unzip -q -o "$tmp/g.zip" -d "$tmp"
  install -m 755 "$tmp/Godot_v${VER}-stable_linux.x86_64" "$BIN/godot"
  rm -rf "$tmp"
fi
echo "== Dados"
# A idade depende do ano corrente, então o arquivo versionado só é conferido pela estrutura.
cp data/gente.json /tmp/gente_versionada.json
python3 tools/pipeline/montar.py || exit 1
python3 tools/pipeline/teste_pipeline.py || exit 1
cp /tmp/gente_versionada.json data/gente.json
echo "== Scripts"
imp="$(godot --headless --path . --import 2>&1)"
if grep -qE "SCRIPT ERROR|Parse Error" <<< "$imp"; then grep -E -A3 "SCRIPT ERROR|Parse Error" <<< "$imp"; exit 1; fi
echo "== Regras"
out="$(timeout 300 godot --headless --path . -- --tool=teste 2>&1)"; cod=$?
echo "$out" | tail -n +3
if [[ $cod -ne 0 || "$out" == *"SCRIPT ERROR"* || "$out" != *" 0 falhas"* ]]; then echo "ERRO nas regras"; exit 1; fi
[[ "${1:-}" == rapido ]] && exit 0
echo "== Telas"
bash tools/fotos.sh || exit 1
echo "Tudo certo"
