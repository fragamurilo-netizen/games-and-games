# saida tipos pares extra
FER=$(cd "$(dirname "$0")" && pwd); cd "${JOGO:?diga onde fica noite-de-luta em JOGO}"
mkdir -p $1; rm -f "${1:?pasta}"/*.json
for k in 0 1 2 3; do XDG_DATA_HOME=/tmp/xg$k timeout 900 godot --headless --path . --script res://tools/bodies_dump.gd -- --out=$1 --parte=$k/4 --tipo=$2 --pares=$3 $4 $5 > $1/log$k 2>&1 & done; wait; grep -h -m2 -A3 'SCRIPT ERROR' $1/log?
"${PY:-python3}" "$FER/med.py" "$1/*.json" -v > $1/res.txt; grep pior $1/res.txt | sort -k5 -n | cut -c1-230
