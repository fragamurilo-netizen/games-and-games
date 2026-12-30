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
| `4_molde.py` | malha, 57 medidas, máscaras de região e de relevo |
| `5_fichas.py` | aparência, idade, tom e medidas de cabelo e barba |
| `6_empacota.py` | grava `rostos.json`, `rostos_N.bin` e `molde.bin` |
| `7_corpos.py` | recorta o corpo, tira a cabeça, mede juntas, cós e pescoço |
| `9_cintos.py` | recorta os cinturões |
| `8_empacota_corpos.py` | grava `corpos.json` e `corpos_N.bin` |

## Pessoas inteiras (4.22)

Desde a 4.22 cada atleta gerado usa a foto inteira de uma pessoa fictícia, só
dele. O banco acima continua para o retrato montado, a malha e as rugas.

| Passo | O que faz |
|---|---|
| `20_demanda.gd` | mede o que os atletas gerados pedem: origem, país, corte, barba, cor, idade e peso |
| `20_gente.py` | escreve `gente_pedidos.json` (primeira lista) e `gente_pedidos_2.json` com a mesma mistura |
| `gerar.py lista pasta molde=0.9` | gera as fotos em 1024 px. A mancha de `vulto` segura o enquadramento oficial |
| Action **Gerar gente do CagePulse** | a mesma geração em quarenta partes curtas, quinze máquinas do GitHub por vez, com as fotos em artefatos de 5 dias. Pula quem está em `gente_feitas.txt` |
| `21_gente.py medir FOTOS OBRA` | marca, recorta, mede e põe cada foto no quadro oficial de 640 px |
| `21_gente.py conferir FOTOS OBRA` | escreve `_conferir.json`: pares parecidos demais e fotos cujo corte, barba ou cor não batem com o pedido |
| `21_gente.py empacotar OBRA` | grava `gente.json`, `gente_formas.bin` e `gente_N.bin` com quem está em `gente_banco.json` |

- `gente_banco.json` é a lista aprovada. A posição de cada um é o número que vai
  para o save em `look.gente`: gente nova entra no fim, ninguém sai do lugar e
  quem não deve mais ser sorteado recebe `"fora": true`.
- Toda foto passa pelo olho antes de entrar. Fica fora quem não parece da origem
  pedida, quem se parece com outro do banco e quem tem defeito de geração.
- `sombras`, em `gente.json`, diz de que lado vem a luz do rosto e da boca. O
  jogo só junta traços de duas pessoas quando as duas luzes se parecem.
- `21_gente.py` usa também `sface/sface.onnx` (OpenCV Zoo, Apache 2.0) em
  `MODELOS`, para achar duas fotos da mesma pessoa.
- Prova: `godot --headless --script res://tools/pessoas_probe.gd`.

## Medir os lutadores reais

O retrato de um lutador real é o banco acima ajustado às medidas dele. As fotos
são só referência de quem prepara: ficam em `SCAN` (padrão `/opt/scan`), fora do
repositório, e o jogo recebe apenas números em `data/world/scan_rostos.json`.
Precisa também de `onnxruntime`, `torchvision` e do modelo de reconhecimento
`mbf.onnx` (InsightFace `buffalo_s`) em `MODELOS`.

| Passo | O que faz |
|---|---|
| `retratos_elenco.gd` (em `tools/`) | escreve `SCAN/elenco.json` com corte, barba e tom da ficha |
| `10_fotos.py` | lê `SCAN/fotos/<atleta>.png` ou `.jpg`: marcos 3D, alinhamento e máscara |
| `10_formas.py` | forma de todo o elenco e as 12 medidas extras `scan_1` a `scan_12` |
| `11_scan.py banco` | miniaturas dos doadores. Refaça se o banco mudar |
| `11_scan.py mede R M` | medidas, doadores, cabelo, barba e tom de cada atleta |
| `11_scan.py junta` | grava `scan_rostos.json` |

O `mede` alinha os 478 pontos da foto em 3D, resolve as medidas por mínimos
quadrados e escolhe os quatro doadores pela semelhança do rosto montado com a
foto. Cabelo sai da silhueta, da textura e da cor. A barba sai das regiões
escuras, dosadas pela ficha. Para refazer um atleta:
`python3 11_scan.py mede 0 1 nome-do-atleta && python3 11_scan.py junta`.

Regras:

- As pessoas 0 a 125 mantêm número e ordem. Gente nova entra sempre depois, e
  quem já saiu numa versão não muda de número: `studio_cast` está nos saves.
- Olhe cada imagem antes de empacotar. Corpos ruins vão em
  `OBRA/corpos_fora.txt`, rostos ruins em `OBRA/rostos_fora.txt`.
- O alvo dos corpos é gente comum e atleta de verdade, em todos os portes. Sem
  pose de fisiculturista, pele de plástico ou luz de propaganda.
- Mudou o banco ou os shaders? Suba `Portraits.VERSION`.
