# saida lista tipo
FER=$(cd "$(dirname "$0")" && pwd); cd "${JOGO:?diga onde fica noite-de-luta em JOGO}"; mkdir -p "/tmp/$1"
for k in 0 1 2 3; do XDG_DATA_HOME=/tmp/xg$k timeout 110 godot --headless --path . --script res://tools/bodies_dump.gd -- --out=/tmp/$1 --parte=$k/4 --tipo=$3 --passo=0.05 --so=$2 >/tmp/$1/l$k 2>&1 & done; wait 2>/dev/null
grep -h -A2 "SCRIPT ERR" /tmp/$1/l? | head
for n in /tmp/$1/*.json; do echo "== $n"; "${PY:-python3}" "$FER/caps.py" $n pontos | awk '$1<1.0' | cut -c1-110; done
