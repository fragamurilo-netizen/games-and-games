#!/bin/bash
# lote.sh SAIDA PX args...
o=$1; px=$2; shift 2; export GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true; cd /home/user/games-and-games/noite-de-luta; N=${N:-4}
for i in $(seq 0 $((N-1))); do (XDG_DATA_HOME=/root/work/casa/l$i timeout ${TMAX:-280} xvfb-run -a godot --path . --audio-driver Dummy --resolution 64x64 --script /root/work/r2d/lote.gd -- --parte=$i/$N --px=$px --out=/root/work/r2d/$o "$@" </dev/null >/root/work/r2d/$o.$i.log 2>&1) & done; wait
grep -h "SCRIPT ERROR\|Parse Error\|^fim\| at: res" /root/work/r2d/$o.?.log | sort | uniq -c | head
