#!/usr/bin/env bash
# Gera a versão de PC. Uso: bash tools/exportar.sh SAIDA [windows|linux]
# Precisa do Godot 4.7.2 e dos modelos de exportação em ~/.local/share/godot/export_templates/4.7.2.stable.
# Trabalha numa cópia: as pastas lidas cruas pelo jogo ganham importação "keep", que o editor não usa.
set -euo pipefail
JOGO="$(cd "$(dirname "$0")/.." && pwd)"
SAIDA="$(mkdir -p "$1" && cd "$1" && pwd)"
ALVO="${2:-windows}"
COPIA="${COPIA:-$(mktemp -d /tmp/swellborn-export.XXXXXX)}"
GODOT="${GODOT:-godot}"

tar -C "$JOGO" --exclude=./.godot --exclude=./testes --exclude=./tools --exclude=./pacote-agua --exclude='*.import' --exclude='*.md' -cf - . | tar -C "$COPIA" -xf -
CRUAS="ondas texturas telas som musica fontes marca flora"
for p in $CRUAS; do
	[ -d "$COPIA/assets/$p" ] || continue
	find "$COPIA/assets/$p" -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.ogg' -o -name '*.woff2' -o -name '*.svg' \) -print0 2>/dev/null |
		while IFS= read -r -d '' f; do printf '[remap]\n\nimporter="keep"\n' > "$f.import"; done
done

VERSAO="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$COPIA/project.godot")"
FILTRO="data/*.json, assets/*.json, assets/*.bin, assets/*.png, assets/*.jpg, assets/*.ogg, assets/*.woff2, assets/*.txt"
predefinicao() { # número, nome, plataforma, arquivo
	cat <<P
[preset.$1]

name="$2"
platform="$3"
runnable=true
export_filter="all_resources"
include_filter="$FILTRO"
exclude_filter=""
export_path="$4"

[preset.$1.options]

binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
P
}
{
	predefinicao 0 windows "Windows Desktop" "$SAIDA/Swellborn.exe"
	cat <<P
application/modify_resources=true
application/icon="res://icon.svg"
application/file_version="$VERSAO.0"
application/product_version="$VERSAO.0"
application/product_name="Swellborn"
application/file_description="Swellborn"

P
	predefinicao 1 linux "Linux" "$SAIDA/Swellborn.x86_64"
} > "$COPIA/export_presets.cfg"

"$GODOT" --headless --path "$COPIA" --import
"$GODOT" --headless --path "$COPIA" --export-release "$ALVO"
if [ "$ALVO" = windows ]; then
	sed "s/VERSAO/$VERSAO/; s/\$/\r/" "$JOGO/tools/windows/LEIA-ME.txt" > "$SAIDA/LEIA-ME.txt"
fi
ls -la "$SAIDA"
