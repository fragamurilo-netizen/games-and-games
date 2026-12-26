#!/usr/bin/env bash
# Baixa as fontes dos sons para uma pasta fora do repositório: bash tools/content/sons/fontes.sh [/tmp/fontes_som]
# Licenças em CREDITOS.md. Precisa de npm, curl, ffmpeg, fluidsynth e, em Python, numpy, scipy, mido, onnxruntime e piper-tts (só os fonemas).
set -euo pipefail
D="${1:-/tmp/fontes_som}"; mkdir -p "$D/npm" "$D/kokoro" "$D/fala"; cd "$D/npm"
for p in game-sound-effects@0.2.6 @fastmotion/sfx@0.7.0 generaluser@1.47.1; do npm pack "$p" >/dev/null; done
for f in *.tgz; do n="${f%.tgz}"; mkdir -p "$n"; tar xzf "$f" -C "$n" --strip-components=1; done
ln -sfn "$D/npm/game-sound-effects-0.2.6/public/sounds" "$D/jogo"
ln -sfn "$D/npm/fastmotion-sfx-0.7.0/sounds" "$D/cena"
ln -sfn "$D/npm/generaluser-1.47.1/GeneralUser.sf2" "$D/orquestra.sf2"
curl -fsSL https://storage.googleapis.com/download.tensorflow.org/data/speech_commands_test_set_v0.02.tar.gz | tar xz -C "$D/fala"
curl -fsSL https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2 | tar xj -C "$D/kokoro" --strip-components=1
echo "fontes em $D"
