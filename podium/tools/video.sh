#!/usr/bin/env bash
# Vídeo com som de uma prova jogada pelo robô, com a transmissão: bash tools/video.sh PROVA SAIDA.mp4 [args do cine_shot]
cd "$(dirname "$0")/.."; export PATH="$HOME/.local/bin:$PATH"
[[ -z "$VK_ICD_FILENAMES" && -f /opt/lavapipe/lvp_icd.json && ! -d /usr/share/vulkan/icd.d ]] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
export P="$1"; O="$2"; shift 2; T="$(mktemp -d)"; R="${RES:-960x540}"
timeout "${TMO:-1800}" xvfb-run -a -s "-screen 0 ${R}x24" godot --path . --rendering-driver vulkan --resolution "$R" --fixed-fps 30 --write-movie "$T/v.avi" -- --tool=cine_shot --video --ev="$P" "$@" > "$T/log" 2>&1
grep -E "ERROR|SCRIPT|planos" "$T/log" | head
ffmpeg -loglevel error -y -i "$T/v.avi" -c:v libx264 -crf 21 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$O" && rm -r "$T"
