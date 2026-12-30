#!/bin/bash
# Refaz a pasta de obra /opt/w a partir do repositório, sem gerar nada. Rode de qualquer lugar: bash prepara.sh
# Depois: "bash prepara.sh modelos" instala o Python e baixa os modelos (uns 16 GB).
set -e
AQUI="$(cd "$(dirname "$0")" && pwd)"; JOGO="$(cd "$AQUI/../../.." && pwd)"; W="${OBRA_RAIZ:-/opt/w}"
mkdir -p "$W/prod/img" "$W/prod/ler" "$W/prod/cam" "$W/velhos" "$W/antigo"
cp "$AQUI"/*.py "$AQUI"/*.sh "$AQUI/edic.json" "$W/"
cp "$AQUI"/listas/* "$W/prod/"
# Banco da 4.21.2: base das medidas, dos saves antigos e da recomposição das 165 pessoas.
for f in rostos.json rostos_0.bin molde.bin; do git -C "$JOGO" show "9a74c49:./data/retratos/$f" > "$W/antigo/$f"; done
cp "$W/antigo/rostos.json" "$W/prod/antigo.json"; cp "$W/antigo/molde.bin" "$W/prod/antigo.bin"; cp "$W/antigo/rostos_0.bin" "$W/prod/antigo_rostos_0.bin"
if [ "$1" = modelos ]; then
  python3 -m venv /opt/venv
  /opt/venv/bin/pip install -q torch torchvision --index-url https://download.pytorch.org/whl/cpu
  /opt/venv/bin/pip install -q diffusers transformers accelerate safetensors mediapipe opencv-contrib-python-headless scipy pymatting numba pillow
  mkdir -p /opt/m/klein
  curl -sSL -o /opt/m/face_landmarker.task https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task
  /opt/venv/bin/python -c "from huggingface_hub import snapshot_download as s; s('jonathandinu/face-parsing')"
  bash "$AQUI/baixa_modelo.sh"
fi
if [ -x /opt/venv/bin/python ]; then
  FOTOS="$AQUI/fotos" IMG="$W/prod/img" /opt/venv/bin/python -c "
import glob,os
from PIL import Image
for f in glob.glob(os.environ['FOTOS']+'/*.webp'):
    d=os.environ['IMG']+'/'+os.path.basename(f)[:-5]+'.png'
    if not os.path.exists(d): Image.open(f).save(d)"
fi
echo "obra pronta em $W: $(ls "$W/prod/img" | wc -l) fotos"
