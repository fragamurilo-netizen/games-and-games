#!/usr/bin/env bash
# biomecanica_probe em quatro lutas ao mesmo tempo (40 s de luta levam uns 40 s). Saída em PASTA/bio1..4.txt.
# Uso (na pasta noite-de-luta/): bash tools/biomecanica_pares.sh PASTA 40 [--div=M57 --div2=M93 ...]
out="$1"; secs="$2"; shift 2; mkdir -p "$out"; i=0
cd "${REPO:-$(dirname "$0")/..}"
for pair in boxe:muay_thai wrestling:karate jiu_jitsu:kickboxing judo:boxe; do
  seed=$((11 + i * 7)); i=$((i + 1))
  (export XDG_DATA_HOME="$out/x$i"; mkdir -p "$XDG_DATA_HOME"
   timeout 200 godot --headless --path . --script res://tools/biomecanica_probe.gd -- --semente=$seed --par=$pair --secs="$secs" "$@" > "$out/bio$i.txt" 2>&1) &
done
wait
