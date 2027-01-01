#!/bin/bash
# som.sh video saida filtro entradas...  junta imagem e som
v=$1; o=$2; f=$3; shift 3; i=(); for a in "$@"; do i+=(-i $a); done
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $v)
F=$(python3 -c "print($D-0.8)")
ffmpeg -v error -y -i $v "${i[@]}" -filter_complex "$f,apad,atrim=0:$D,afade=t=out:st=$F:d=0.8,loudnorm=I=-14:TP=-1.2:LRA=11,aresample=48000[a]" -map 0:v -map "[a]" -c:v ${CV:-copy} -c:a aac -b:a 256k -movflags +faststart $o
ffmpeg -hide_banner -nostats -i $o -af ebur128=peak=true -f null - 2>&1 | tail -14 | grep -E " I:| Peak:"; ls -la $o
