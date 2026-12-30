#!/usr/bin/env bash
# Roda várias provas de tools/ ao mesmo tempo, cada uma com a sua pasta de dados, e resume no fim.
# Uso, dentro de noite-de-luta/:  tools/provas_lote.sh check_scripts anatomy_3d skin_light
# O final _probe do nome pode ser omitido. PROVAS=3 é quantas rodam juntas. O texto de cada uma fica em $SAIDA (padrão /tmp/provas).
set -u
export SAIDA="${SAIDA:-${TMPDIR:-/tmp}/provas}" GODOT="${GODOT:-godot}"; mkdir -p "$SAIDA"
uma() {
	local n="$1" d s c e; [ -f "tools/$n.gd" ] || n="${n}_probe"; d="$(mktemp -d)"; s=$(date +%s)
	XDG_DATA_HOME="$d" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config" \
		timeout "${LIMITE:-600}" "$GODOT" --headless --path . --script "res://tools/$n.gd" > "$SAIDA/$n.txt" 2>&1
	c=$?; e=$(grep -cE "SCRIPT ERROR|^ERROR|Parse Error|^ERRO|FALHA|FORA" "$SAIDA/$n.txt"); rm -rf "$d"
	echo "$n: código $c, $e erros, $(( $(date +%s) - s )) s"
	[ "$c" -eq 0 ] && [ "$e" -eq 0 ]
}
export -f uma
printf '%s\n' "$@" | xargs -P "${PROVAS:-3}" -I{} bash -c 'uma {}'
