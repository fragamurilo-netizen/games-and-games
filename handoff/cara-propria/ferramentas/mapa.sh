#!/usr/bin/env bash
# mapa.sh SEMENTE N : despeja mapas em /tmp/cp/out/mapas4
export PATH="$HOME/.local/bin:$PATH"; d=/tmp/cp/data/mapas_$1; mkdir -p $d; find $d -name "*~retrato*.bin" -delete
export XDG_DATA_HOME=$d XDG_CONFIG_HOME=$d/config XDG_CACHE_HOME=$d/cache
cd /tmp/cp/prox/noite-de-luta; timeout 100 xvfb-run -a -s "-screen 0 800x600x24" godot --audio-driver Dummy --path . --script /tmp/cp/tmptools/mapas74.gd -- --semente=$1 --n=$2 --out=/tmp/cp/out/mapas4 2>&1 | grep "tom \|BARBA\|SCRIPT ERR\| at: .*human_p" | cut -c1-200
