#!/bin/bash
# c.sh cena passo pasta
export PATH=~/.local/bin:$PATH LP_NUM_THREADS=1; cd /tmp/vd; o=/tmp/vv/$3/$1; rm -rf $o; mkdir -p $o
timeout ${LIM:-1200} xvfb-run -a -s "-screen 0 1200x2700x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --resolution 824x1784 -- --celular --entalhe=34,12 --idioma=en --tool=cena --o=promo --cel --cena=$1 --saida=$o --passo=$2 > $o.log 2>&1
echo $1 $(ls $o | wc -l); grep -hE "SCRIPT ERROR|Parse Error|botões" -A2 $o.log | head -8
