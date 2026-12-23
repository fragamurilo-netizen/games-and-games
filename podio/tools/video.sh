#!/usr/bin/env bash
# Monta um vídeo com trechos de várias provas jogadas pelo robô. Precisa de xvfb, Vulkan e ffmpeg.
# bash tools/video.sh saida.mp4 "100m 4 3 1" "salto_hip 20 3 2" ...     ("prova segundo duração semente")
# Guarda os quadros em $D (padrão: pasta temporária); trecho já gravado não é refeito.
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
OUT="$1"; shift; export D="${D:-$(mktemp -d)}"; mkdir -p "$D"; echo "quadros em $D"
printf '%s\n' "$@" | xargs -P "${P:-4}" -L1 bash -c 'n="$0_${1}_${3:-1}"; [ -f "$D/$n.mp4" ] && exit 0
  timeout "${TMO:-560}" xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution 1280x720 --fixed-fps 30 -- --tool=play_test --ev=$0 --sd=${3:-1} --filme=$1 --dur=$2 --max=600 --out="$D/$n" >"$D/$n.txt" 2>&1
  ffmpeg -loglevel error -y -framerate 30 -i "$D/${n}_%04d.jpg" -c:v libx264 -crf 17 -preset fast -pix_fmt yuv420p "$D/$n.mp4" && rm -f "$D/${n}"_*.jpg; echo "$n pronto"'
: > "$D/lista.txt"
for c in "$@"; do set -- $c; echo "file '$D/$1_$2_${4:-1}.mp4'" >> "$D/lista.txt"; done
T=$(python3 - "$D/lista.txt" <<'P'
import subprocess, sys
print(sum(float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", l.split("'")[1]])) for l in open(sys.argv[1])))
P
)
ffmpeg -loglevel error -y -f concat -safe 0 -i "$D/lista.txt" -stream_loop -1 -i "${MUSICA:-assets/sons/tema.ogg}" -stream_loop -1 -i assets/sons/torcida.ogg \
  -filter_complex "[1:a]volume=0.9[m];[2:a]volume=0.35[c];[m][c]amix=2:normalize=0,afade=t=out:st=$(python3 -c "print($T-2)"):d=2[a]" \
  -map 0:v -map "[a]" -t "$T" -c:v libx264 -crf 21 -preset medium -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$OUT" && ls -la "$OUT"
