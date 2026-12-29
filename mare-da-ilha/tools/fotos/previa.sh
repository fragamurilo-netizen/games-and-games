#!/bin/bash
# previa.sh "tomadas" quadro saida [args] : um quadro pequeno de cada tomada, duas de cada vez
mkdir -p $3; T=($1); Q=$2; S=$3; shift 3
for ((i=0;i<${#T[@]};i+=2)); do
 for c in ${T[@]:i:2}; do (RES=${RES:-640x360} TMO=100 /home/claude/lab/video.sh --tomada=$c --ini=$Q --fim=$((Q+1)) --out=$S/$c "$@") & done; wait
done
