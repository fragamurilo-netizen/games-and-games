#!/bin/bash
# Fotos do laboratório com o boneco 3D (precisa de xvfb). Uso: tools/laboratorio/foto.sh CASOS.json PASTA nome [qualidade]
#   LIM=110 segundos de limite, RES=960x640 tela. Exemplo de caso com fotos: tools/laboratorio/foto.json
cd "$(dirname "$0")/../.."; export PATH=$HOME/.local/bin:$PATH XDG_DATA_HOME=/tmp/xdg_f_$3 XDG_CONFIG_HOME=/tmp/xdgc_f_$3; mkdir -p "$2" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
timeout ${LIM:-110} xvfb-run -a -s "-screen 0 1000x700x24" godot --fixed-fps 60 --resolution ${RES:-960x640} --path . --script res://tools/laboratorio_luta.gd -- --casos="$1" --dir="$2" --so="$3" ${4:+--qualidade=$4} > "$2/$3.log" 2>&1
grep -E "quadros|ERROR|SCRIPT" "$2/$3.log" | head -4; ls "$2/$3"*.png 2>/dev/null | wc -l
