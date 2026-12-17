# Dados da modelagem pelas fotos (3.16.0 e 3.23.0)

Usados por `FaceFinder`, `FacePoints`, `PhotoModel` e `PhotoLayers` (scripts/generation/). Nenhuma foto fica aqui.

| Arquivo | O que é | Origem |
| --- | --- | --- |
| `rosto_haar.json` | Cascata de rosto de frente convertida para JSON | `haarcascade_frontalface_alt.xml` do OpenCV, licença Intel em `LICENCA_haarcascade.txt`. Refazer: `tools/modelagem/haar.py` |
| `pontos.bin` | 60 pontos do rosto (cascata de árvores de regressão, Kazemi e Sullivan 2014) e a regressão para a vista de frente | Treinado em `tools/modelagem/treinar_pontos.py` com 13.224 rostos do LFW (Labeled Faces in the Wild, UMass Amherst), usando o MediaPipe Face Landmarker (Apache 2.0) para marcar os pontos de treino |
| `calibracao.json` | Proporção do rosto ≈ W · traços do FaceGen, escala dos rostos reais e média das guias do editor. Desde a 3.23.0, o bloco `fx`: quanto cada um dos 18 ajustes finos (`fxf`) muda as 22 proporções | `tools/modelagem/calibrar.py` sobre 1.800 retratos desenhados pelo próprio jogo (`tools/modelagem/render_retratos.gd`); o bloco `fx` de `tools/modelagem/jacobiano_fx.py` (444 retratos, ±7% em cada traço) |
| `camadas.json` (3.23.0) | Rede 14 → 32 → 5 que diz, em cada ponto de uma grade presa aos olhos, se é fundo, cabelo, pele do corpo, pele do rosto ou roupa | `tools/modelagem/treinar_camadas.py` com o segmentador `selfie_multiclass_256x256` do MediaPipe (Apache 2.0) como professor, 2,74 milhões de pontos de 3.089 imagens (fotos do elenco e retratos do jogo), 95,0% de acerto na validação. A grade é a de `tools/modelagem/grade.py` |
| `cabelos.json` (3.23.0) | Os 448 cortes, 276 barbas, 22 cores de cabelo e 25 tons de pele do jogo medidos com a mesma grade, a reta de luz (foto → jogo) e o viés de cabelo e barba das fotos | `tools/modelagem/tabela_cabelos.py` sobre retratos do jogo (`render_retratos.gd --looks=…`); luz e viés pelos atletas com estudo à mão |

Para refazer tudo (Linux, ~1 h): crie um venv com `mediapipe`, `opencv-python-headless`, `numpy`,
`pillow` e `pyarrow` (no Debian/Ubuntu também `apt-get install libegl1 libgles2`) e baixe os modelos
`face_landmarker.task` e `selfie_multiclass_256x256.tflite` do MediaPipe para uma pasta. Depois:

1. `python tools/modelagem/base_pontos.py` monta a base de treino (gray 250 × 250 e pontos).
2. `python tools/modelagem/treinar_pontos.py --base BASE.npz --saida data/modelagem/pontos.bin`
   (10 níveis × 250 árvores, uns 30 min).
3. `godot --path . --script res://tools/modelagem/render_retratos.gd -- --out=PASTA --n=1800 --seed=11`
   (com janela ou Xvfb).
4. `python tools/modelagem/calibrar.py --renders PASTA --pontos data/modelagem/pontos.bin --saida data/modelagem/calibracao.json`.
5. Camadas (3.23.0): `python -I tools/modelagem/treinar_camadas.py --pontos data/modelagem/pontos.bin
   --fotos FOTOS --renders PASTA --segmentador selfie_multiclass_256x256.tflite --saida data/modelagem/camadas.json`.
6. Tabela de cabelos: `python tools/modelagem/tabela_cabelos.py --lista LISTA.json`, renderize com
   `render_retratos.gd --looks=LISTA.json --out=PASTA` e meça com `--medir --partes PASTA:0
   --rede data/modelagem/camadas.json --pontos data/modelagem/pontos.bin --saida data/modelagem/cabelos.json`.
7. Ajuste fino: `python tools/modelagem/jacobiano_fx.py --lista LISTA.json`, renderize e meça com
   `--medir --renders PASTA --pontos data/modelagem/pontos.bin --calibracao data/modelagem/calibracao.json`.
8. Rostos do elenco: fotos em PASTA/<slug>/, `python tools/modelagem/medir_fotos.py --camadas
   data/modelagem/camadas.json` e `godot --headless --path . --script res://tools/photo_model_bake.gd --
   --medidas=ARQUIVO`.

Mudou o desenho do retrato, do cabelo ou da barba? Refaça os passos 3, 4, 6, 7 e 8, nessa ordem.

Escanear pelas fotos (3.27.0) não tem treino novo: `FaceScan` usa os mesmos `pontos.bin` e o detector
de rosto no retrato do próprio jogo, e `InkScan` tem os limites no código (calibrados em 20 fotos de
corpo inteiro da ESPN conferidas à mão; `tools/ink_scan_probe.gd -- --fotos=PASTA --out=PASTA2`
mostra as regiões e a tinta de cada uma). Mudou o desenho do rosto? Confira com
`tools/face_scan_probe.gd` e `tools/scan_online_probe.gd` antes de entregar.
