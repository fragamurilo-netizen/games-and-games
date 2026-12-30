FER=$(cd "$(dirname "$0")" && pwd); cd "${JOGO:?diga onde fica noite-de-luta em JOGO}"
for k in 0 1 2 3; do XDG_DATA_HOME=/tmp/xg$k timeout 110 godot --headless --path . --script res://tools/ground_legs_probe.gd -- --parte=$k/4 --rapido > /tmp/gl$k.log 2>&1 & done; wait; grep -m2 -A3 'SCRIPT ERROR' /tmp/gl?.log; grep -hE 'cima|baixo' /tmp/gl?.log | sort > $1; grep -h "ERROR:" /tmp/gl?.log
