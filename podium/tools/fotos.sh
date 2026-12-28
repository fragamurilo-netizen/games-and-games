#!/usr/bin/env bash
# Fotos de provas em paralelo e uma grade com todas. Precisa de Vulkan, Pillow e, no Linux, xvfb.
# G=3 bash tools/fotos.sh "fut_m 9,16,24" "tenis_m 12,20 2"     ("prova segundos [semente] [câmera 0 a 3]")
# PAR=1 tira uma foto por vez (máquina com pouca memória).
cd "$(dirname "$0")/.."; O=$(mktemp -d)
if [[ "${OS:-}" == Windows_NT ]]; then O=$(cygpath -m "$O"); fi
export O
bash tools/chk.sh | tail -4
printf '%s\n' "$@" | xargs -P "${PAR:-3}" -L1 bash -c 'RES=${R:-1280x720} TMO=200 bash tools/run.sh --foto play_test --ev=$0 --sd=${2:-1} --cam=${3:-0} --fotos=$1 --out="$O/n${3:-0}" 2>&1 | grep -vE "^OK|Killed"'
python3 - "${G:-2}" "$O" "$#" <<'P'
import sys, glob
from PIL import Image
n, d = int(sys.argv[1]), sys.argv[2]
fs = sorted(glob.glob(d + "/n*_*.jpg"))
if len(fs) < int(sys.argv[3]):
    sys.exit("Faltaram fotos, confira as mensagens do Godot em " + d)
w = 1700 // n; h = w * 9 // 16
g = Image.new("RGB", (w * n, h * max(1, (len(fs) + n - 1) // n)))
for i, f in enumerate(fs):
    g.paste(Image.open(f).resize((w, h)), (i % n * w, i // n * h))
g.save(d + "/grade.jpg", quality=85)
print(len(fs), "fotos; grade em", d + "/grade.jpg")
import shutil, tempfile, os
shutil.copy(d + "/grade.jpg", os.path.join(tempfile.gettempdir(), "grade.jpg"))
P
