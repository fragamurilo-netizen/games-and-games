#!/usr/bin/env bash
# Trailer do jogo, gravado com o próprio jogo: cenas quadro a quadro, trilha composta aqui e montagem no ffmpeg.
#   bash tools/promo.sh [saída.mp4] [cena ...]    com nomes de cena, regrava só elas e monta de novo   (JOBS=4)
# LINGUA=en grava o trailer em inglês (promo_en.gd e trilha_en.py), que tem outro roteiro.
# As cenas e as frases ficam em scripts/ferramentas/promo.gd; a música, em tools/marca/trilha.py (precisa de numpy).
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH" LP_NUM_THREADS=1
saida="${1:-build/promo/filmdom.mp4}"; shift || true
pasta=promo; trilha=trilha; export EXTRA=""
ORDEM=(abre pessoa marca lote elenco set seculo capas telas estreia premio fim)
if [[ "${LINGUA:-pt}" == en ]]; then
  pasta=promo_en; trilha=trilha_en; EXTRA="--en"; export DUR=91
  ORDEM=(abre visao corpo marca lote elenco set tomadas seculo capas estreia mae premio fim)
fi
mkdir -p "build/$pasta"; d="$PWD/build/$pasta"
cenas=("$@"); [[ ${#cenas[@]} -gt 0 ]] || cenas=("${ORDEM[@]}")
grava() {
  rm -rf "$1/$2"; mkdir -p "$1/$2"
  xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --resolution 1920x1080 -- --tool=cena --o=promo $EXTRA --cena="$2" --saida="$1/$2" > "$1/$2.log" 2>&1
  if grep -q "SCRIPT ERROR" "$1/$2.log"; then echo "$2: erro, veja $1/$2.log"; exit 255; fi
  echo "$2: $(find "$1/$2" -name '*.jpg' | wc -l) quadros"
}
export -f grava
printf '%s\n' "${cenas[@]}" | xargs -P "${JOBS:-$(nproc)}" -I{} bash -c 'grava "$0" "$1"' "$d" {}
godot --headless --path . -- --tool=cena --o=promo --sons="$d/sons" > /dev/null 2>&1
python3 "tools/marca/$trilha.py" "$d/sons" "$d/trilha.wav"
rm -rf "$d/todos"; mkdir "$d/todos"; n=0
for c in "${ORDEM[@]}"; do for q in "$d/$c"/*.jpg; do printf -v alvo '%s/todos/%05d.jpg' "$d" "$n"; ln "$q" "$alvo"; n=$((n + 1)); done; done
ffmpeg -y -loglevel error -framerate 30 -i "$d/todos/%05d.jpg" -i "$d/trilha.wav" -af loudnorm=I=-14:TP=-1.2:LRA=11 -ar 48000 -c:v libx264 -preset slow -crf 22 -pix_fmt yuv420p -c:a aac -b:a 256k -movflags +faststart -shortest "$saida"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$saida"
