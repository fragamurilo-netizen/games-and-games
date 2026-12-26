#!/usr/bin/env bash
# Tira de um gesto no meio da partida jogada pelo robô, seguindo quem o faz.
# bash tools/tira_gesto.sh PROVA GESTO [semente] [vez]       GESTO: bandeja, cravada, dupla, suspensao, passe, livre, giro, drible...
# N=8 quadros, DT=0.1 s entre eles, ANG=90 (graus a partir da frente dele), DIST=5 m, COLS=8, R=300x360
cd "$(dirname "$0")/.."
O=$(mktemp -d)
RES=${R:-300x360} TMO=${TMO:-300} LIN=${LIN:-12} bash tools/run.sh --foto play_test --ev="$1" --gesto="$2" --sd="${3:-1}" --vez="${4:-1}" \
  --n="${N:-8}" --dt="${DT:-0.1}" --ang="${ANG:-90}" --dist="${DIST:-5}" --antes="${ANTES:-0}" --fotos=9999 --out="$O/f" --limpo=3 --leve --q=1 --borrao=0 \
  | grep -vE "^OK|Killed"
python3 - "$O" "$1" "${COLS:-8}" "${SAI:-/tmp/gesto_$1_$2.jpg}" <<'P'
import sys, glob, re
from PIL import Image
d, idn, cols, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
fs = sorted(glob.glob(d + "/f_%s_*.jpg" % idn), key=lambda f: int(re.findall(r"_(\d+)\.jpg$", f)[0]))
if not fs:
    print("nenhum quadro"); sys.exit(1)
im = [Image.open(f) for f in fs]
w, h = im[0].size
g = Image.new("RGB", (w * cols, h * ((len(im) + cols - 1) // cols)))
for i, x in enumerate(im):
    g.paste(x, (i % cols * w, i // cols * h))
g.save(out, quality=86)
print(len(im), "quadros em", out)
P
