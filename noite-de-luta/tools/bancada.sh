#!/usr/bin/env bash
# Mede e fotografa a luta 3D numa pasta, sempre com as mesmas cenas. Rode antes e depois da mudança:
#   bash tools/bancada.sh /tmp/antes            (na versão de antes)
#   bash tools/bancada.sh /tmp/depois           (na versão de depois)
#   python3 tools/bancada_compara.py /tmp/antes /tmp/depois --out=/tmp/comparacao
# Opções: NIVEL=0|1|2|3 (1 é o que o celular comum recebe), PARES="medio pesado mulheres", QUADROS=12,
#         SO=tempo|imagens. Os tempos correm um de cada vez, com a máquina livre; as imagens, em paralelo.
set -euo pipefail
out="$(mkdir -p "$1" && cd "$1" && pwd)"
cd "$(dirname "$0")/.."
nivel="${NIVEL:-1}"
roda() { # largura x altura, argumentos
  local tela="$1"; shift
  local cmd=(godot --path . --resolution "$tela" --disable-vsync --audio-driver Dummy --script res://tools/bancada.gd -- --out="$out" --nivel="$nivel" "$@")
  if [ -z "${DISPLAY:-}" ]; then cmd=(xvfb-run -a -s "-screen 0 1200x1700x24" "${cmd[@]}"); fi
  "${cmd[@]}" 2>&1 | grep -E "^BANCADA|SCRIPT ERROR|Parse Error" || true
}
if [ "${SO:-tempo}" != "imagens" ]; then
  # Custo dos scripts, sem desenho: é o número mais estável de comparar.
  mkdir -p "$out/scripts"
  godot --headless --audio-driver Dummy --path . --script res://tools/bancada.gd -- --out="$out/scripts" --nivel="$nivel" --quadros=240 2>&1 | grep -E "SCRIPT ERROR|Parse Error" || true
  roda 390x844 --quadros="${QUADROS:-12}"
fi
if [ "${SO:-imagens}" != "tempo" ]; then
  for par in ${PARES:-medio}; do
    for cenas in rosto trocacao clinch chao arena; do
      roda 720x1558 --imagens --par="$par" --cenas="$cenas" &
    done
    wait
  done
fi
ls "$out" | grep -c png | sed 's/$/ imagens em '"${out//\//\\/}"'/' || true
