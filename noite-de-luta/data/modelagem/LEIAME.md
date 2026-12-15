# Dados da modelagem pelas fotos (3.16.0)

Usados por `FaceFinder`, `FacePoints` e `PhotoModel` (scripts/generation/). Nenhuma foto fica aqui.

| Arquivo | O que é | Origem |
| --- | --- | --- |
| `rosto_haar.json` | Cascata de rosto de frente convertida para JSON | `haarcascade_frontalface_alt.xml` do OpenCV, licença Intel em `LICENCA_haarcascade.txt`. Refazer: `tools/modelagem/haar.py` |
| `pontos.bin` | 60 pontos do rosto (cascata de árvores de regressão, Kazemi e Sullivan 2014) e a regressão para a vista de frente | Treinado em `tools/modelagem/treinar_pontos.py` com 13.224 rostos do LFW (Labeled Faces in the Wild, UMass Amherst), usando o MediaPipe Face Landmarker (Apache 2.0) para marcar os pontos de treino |
| `calibracao.json` | Proporção do rosto ≈ W · traços do FaceGen, escala dos rostos reais e média das guias do editor | `tools/modelagem/calibrar.py` sobre 1.800 retratos desenhados pelo próprio jogo (`tools/modelagem/render_retratos.gd`) |

Para refazer tudo (Linux, ~1 h): crie um venv com `mediapipe`, `opencv-python-headless`, `numpy`,
`pillow` e `pyarrow` (no Debian/Ubuntu também `apt-get install libegl1 libgles2`) e baixe os modelos
`face_landmarker.task` e `selfie_multiclass_256x256.tflite` do MediaPipe para uma pasta. Depois:

1. `python tools/modelagem/base_pontos.py` monta a base de treino (gray 250 × 250 e pontos).
2. `python tools/modelagem/treinar_pontos.py --base BASE.npz --saida data/modelagem/pontos.bin`
   (10 níveis × 250 árvores, uns 30 min).
3. `godot --path . --script res://tools/modelagem/render_retratos.gd -- --out=PASTA --n=1800 --seed=11`
   (com janela ou Xvfb).
4. `python tools/modelagem/calibrar.py --renders PASTA --pontos data/modelagem/pontos.bin --saida data/modelagem/calibracao.json`.
5. Rostos do elenco: fotos em PASTA/<slug>/, `python tools/modelagem/medir_fotos.py` e
   `godot --headless --path . --script res://tools/photo_model_bake.gd -- --medidas=ARQUIVO`.
