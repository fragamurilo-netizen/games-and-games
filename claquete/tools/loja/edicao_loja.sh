#!/usr/bin/env bash
# Monta a edição da loja (Android) numa pasta à parte: mesma versão do jogo, com nomes parecidos no lugar dos reais.
# Uso: bash tools/loja/edicao_loja.sh PASTA_NOVA [teste]
# Com "teste", a loja do jogo funciona sem cobrar nada: serve ao APK para experimentar fora da Play.
set -euo pipefail
dir="${1:?informe uma pasta nova}"; modo="${2:-}"
raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[[ ! -e "$dir" ]] || { echo "$dir já existe. Escolha uma pasta nova." >&2; exit 1; }
mkdir -p "$dir"
tar -C "$raiz" --exclude=./docs --exclude=./tools --exclude=./build --exclude=./data/fonte --exclude=./scripts/ferramentas/promo.gd -cf - . | tar -C "$dir" -xf -
python3 -I "$raiz/tools/loja/aplica_nomes.py" "$dir"
if [[ "$modo" == teste ]]; then sed -i 's/^custom_features="loja"$/custom_features="loja,loja_teste"/' "$dir/export_presets.cfg"; fi
echo "Edição da loja em $dir"
