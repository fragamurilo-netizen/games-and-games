#!/usr/bin/env bash
# Trecho de uma luta em quadros e numa folha só. Uso (na pasta noite-de-luta/):
#   bash tools/filme_luta.sh PASTA DE ATE CAMERA PAR SEMENTE CADA     (CADA inteiro: uma foto a cada tantos quadros)
#   ex.: bash tools/filme_luta.sh /tmp/f1 19 20.7 perto wrestling,karate 18 6    clinch entrando
#        bash tools/filme_luta.sh /tmp/f2 37.2 39.4 perto wrestling,karate 18 8  queda saindo do clinch
out="$1"; mkdir -p "$out/f" "$out/x"; rm -f "$out"/f/*.png; export XDG_DATA_HOME="$out/x"
cd "${REPO:-$(dirname "$0")/..}"
timeout 280 xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution "${RES:-480x360}" \
  --script res://tools/luta3d_filme.gd -- --dir="$out/f" --de="$2" --ate="$3" --cam="$4" --par="$5" --semente="$6" --cada="$7" --qualidade="${Q:-1}" "${@:8}" > "$out/log.txt" 2>&1
ffmpeg -loglevel error -y -framerate 1 -i "$out/f/%04d.png" -vf "scale=480:-1,tile=4x4" -frames:v 1 -q:v 3 "$out/folha.jpg"
ls "$out/f" | wc -l
