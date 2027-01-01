#!/bin/bash
# g.sh pasta extra cena
export PATH=~/.local/bin:$PATH LP_NUM_THREADS=1; cd /tmp/vd; o=/tmp/vv/$1/$3; [ -e $o.ok ] && exit; rm -rf $o; mkdir -p $o
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --resolution 1920x1080 -- --tool=cena --o=promo --en $2 --cena=$3 --saida=$o > $o.log 2>&1
grep -q "SCRIPT ERROR" $o.log || touch $o.ok
