#!/usr/bin/env bash
# Monta a edição da loja numa pasta à parte: mesmo jogo, só com conteúdo fictício.
# Uso: bash tools/edicao_loja.sh PASTA [--com-rostos]   (a pasta é criada, e apagada antes só se for de uma montagem anterior)
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd)"
dst="${1:?informe a pasta de saída}"
if [[ -e "$dst" && ! -f "$dst/data/edicao_loja.json" ]]; then
  echo "A pasta $dst já existe e não é uma edição da loja." >&2; exit 1
fi
rm -rf "$dst"; mkdir -p "$dst"; dst="$(cd "$dst" && pwd)"
case "$dst/" in "$src"/*) echo "Escolha uma pasta fora do jogo." >&2; exit 1;; esac
tar -C "$src" --exclude=./.godot --exclude=./build --exclude=./docs --exclude=./mods --exclude=./tests --exclude=./imagens --exclude=./CLAUDE.md --exclude=./AGENTS.md -cf - . | tar -C "$dst" -xf -
# Confere as fotos do mundo real, que não existem nesta edição.
rm -f "$dst/tools/real_photos_test.gd" "$dst/tools/real_photos_test.gd.uid"
mkdir -p "$dst/data"; echo '{}' > "$dst/data/edicao_loja.json"
log="$(mktemp)"; trap 'rm -f "$log"' EXIT
godot --headless --path "$src" --script res://tools/edicao_loja.gd -- --out="$dst" "${@:2}" 2>&1 | tee "$log"
if grep -qE "SCRIPT ERROR|^ERROR: Failed" "$log"; then
  echo "O gerador falhou. Rode antes: godot --headless --path \"$src\" --import" >&2; exit 1
fi
python3 -I "$src/tools/edicao_loja_conferir.py" "$src" "$dst"
