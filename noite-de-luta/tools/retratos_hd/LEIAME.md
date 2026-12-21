# Banco de rostos e corpos dos retratos realistas

Só é preciso rodar para trocar ou aumentar o banco. O jogo lê apenas
`data/retratos/`. Tudo roda em CPU. `OBRA` (padrão `/opt/w`) é a pasta de
trabalho, `MODELOS` (padrão `/opt/m`) guarda os modelos do MediaPipe
(`face_landmarker.task`, `pose_landmarker_heavy.task` e `selfie.tflite`, o
segmentador multiclasse). Precisa de `torch`, `diffusers`, `transformers`,
`spandrel`, `mediapipe`, `pymatting`, `opencv-python` e `pillow`.

| Passo | O que faz |
|---|---|
| `0_rostos_novos.py`, `0_corpos_novos.py` | escrevem os pedidos: idade, origem, corte, barba, marcas, porte |
| `gerar.py lista.json pasta` | gera as imagens (cerca de 50 s cada em 4 núcleos) |
| `1_ampliar.py` | amplia as 126 bases antigas para 1024 px |
| `1_novos.py` | marca e recorta as pessoas geradas |
| `2_marcos.py` | alinha, segmenta e mede orelhas e pescoço |
| `3_camadas.py 0 1` | separa pele limpa, cabelo e barba na cabeça média |
| `4_molde.py` | malha, 45 medidas, máscaras de região e de relevo |
| `5_fichas.py` | aparência, idade, tom e medidas de cabelo e barba |
| `6_empacota.py` | grava `rostos.json`, `rostos_N.bin` e `molde.bin` |
| `7_corpos.py` | recorta o corpo, tira a cabeça, mede juntas, cós e pescoço |
| `9_cintos.py` | recorta os cinturões |
| `8_empacota_corpos.py` | grava `corpos.json` e `corpos_N.bin` |

Regras:

- As pessoas 0 a 125 mantêm número e ordem. Gente nova entra sempre depois, e
  quem já saiu numa versão não muda de número: `studio_cast` está nos saves.
- Olhe cada imagem antes de empacotar. Corpos ruins vão em
  `OBRA/corpos_fora.txt`, rostos ruins em `OBRA/rostos_fora.txt`.
- O alvo dos corpos é gente comum e atleta de verdade, em todos os portes. Sem
  pose de fisiculturista, pele de plástico ou luz de propaganda.
- Mudou o banco ou os shaders? Suba `Portraits.VERSION`.
