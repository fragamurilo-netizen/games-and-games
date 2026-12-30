#!/usr/bin/env bash
# Equilíbrio: o robô joga vários inícios em paralelo. bash tools/balanco.sh [anos] [partidas] [ano:país:porte ...]
# VER=1 lista cada filme lançado, com orçamento, bilheteria e notas.
cd "$(dirname "$0")/.." || exit 1
anos="${1:-6}"; partidas="${2:-1}"; shift 2 2>/dev/null || shift $#
[[ $# -gt 0 ]] || set -- 1925:US:medio 1950:BR:medio 1974:US:medio 1999:KR:medio 2027:BR:independente 2027:BR:medio 2027:US:gigante
d="$(mktemp -d)"; i=0
for x in "$@"; do
  IFS=: read -r y p t <<< "$x"
  godot --headless --path . -- --tool=robo --ano0="$y" --pais="$p" --porte="$t" --anos="$anos" --partidas="$partidas" ${VER:+--ver} ${CARREIRA:+--carreira} > "$d/$i" 2>&1 &
  i=$((i + 1)); (( i % ${JOBS:-3} == 0 )) && wait
done
wait
for ((k = 0; k < i; k++)); do grep -v -e '^Godot' -e '^$' "$d/$k"; done
cod=0
if grep -qE 'SCRIPT ERROR|^ERROR:|Parse Error' "$d"/*; then cod=1; fi
for f in "$d"/*; do grep -q 'ms/ano' "$f" || cod=1; done
rm -rf "$d"
exit "$cod"
