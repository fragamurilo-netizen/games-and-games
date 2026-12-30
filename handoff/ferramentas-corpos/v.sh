FER=$(cd "$(dirname "$0")" && pwd); cd "${JOGO:?diga onde fica noite-de-luta em JOGO}"; mkdir -p $1; rm -f "${1:?pasta}"/*
for k in 0 1 2 3; do XDG_DATA_HOME=/tmp/xg$k timeout 110 godot --headless --path . --script res://tools/bodies_dump.gd -- --out=$1 --parte=$k/4 --tipo=${4:-fin} --passo=0.03 --so=$2 $3 >$1/l$k 2>&1 & done; wait 2>/dev/null
grep -h -A3 'SCRIPT ERR' $1/l?|head -5; "${PY:-python3}" "$FER/treme.py" $1 0.95 1.85
