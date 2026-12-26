#!/usr/bin/env bash
# Tira de quadros seguidos de uma prova jogada pelo robô, para ver a animação em movimento.
# bash tools/tira.sh PROVA SEGUNDO [semente] [câmera 0..3]      N=8 quadros, DT=0.1 s entre eles
# LIMPO=3 esconde torcida e arquibancada e baixa a qualidade: uns 2 s por quadro sem placa de vídeo.
# PERTO=3 usa a câmera de perto no atleta do jogador. COLS=4 colunas. Sai na pasta temporária impressa no fim.
cd "$(dirname "$0")/.."
ID=$1; T0=$2; SD=${3:-1}; CAM=${4:-0}
O=$(mktemp -d)
TS=$(python3 -c "print(','.join('%.3f' % ($T0 + i * ${DT:-0.1}) for i in range(${N:-8})))")
RES=${R:-960x540} TMO=${TMO:-400} LIN=10 bash tools/run.sh --foto play_test --ev="$ID" --sd="$SD" --cam="$CAM" --fotos="$TS" \
  --out="$O/f" ${PERTO:+--perto=$PERTO} ${LIMPO:+--limpo=$LIMPO --leve --q=${Q:-1} --borrao=0} | grep -vE "^OK|Killed"
python3 - "$O" "$ID" "${COLS:-4}" "$T0" "${DT:-0.1}" <<'P'
import sys, glob, re
from PIL import Image, ImageDraw
d, idn, cols, t0, dt = sys.argv[1], sys.argv[2], int(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5])
fs = sorted(glob.glob(d + "/f_%s_*.jpg" % idn), key=lambda f: int(re.findall(r"_(\d+)\.jpg$", f)[0]))
if not fs:
    print("nenhum quadro"); sys.exit(1)
im = [Image.open(f) for f in fs]
w, h = im[0].size
rows = (len(im) + cols - 1) // cols
g = Image.new("RGB", (w * cols, h * rows))
dr = ImageDraw.Draw(g)
for i, x in enumerate(im):
    g.paste(x, (i % cols * w, i // cols * h))
    dr.text((i % cols * w + 8, i // cols * h + 8), "%.2f s" % (t0 + i * dt), fill=(255, 255, 0))
out = d + "/tira_%s.jpg" % idn
g.save(out, quality=86)
print(len(im), "quadros em", out)
P
