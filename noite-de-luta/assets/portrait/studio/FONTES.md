# Retratos realistas do CagePulse

Desde a 3.86.0 o retrato realista é uma malha 2D com textura de foto. As
imagens ficam em `data/retratos/` e a montagem em
`scripts/generation/studio_portrait.gd`.

## De onde vêm as imagens

- **Pessoas 0 a 125**: as 126 bases adultas e fictícias das pranchas `m1` a `w7`,
  geradas para o jogo com o gerador de imagens da OpenAI. As pranchas saíram do
  repositório e continuam no histórico do git (commit `73a9289`). O número de
  cada pessoa é permanente, porque os saves guardam essa escolha em `studio_cast`.
- **Pessoas novas, corpos e cinturões**: gerados para o jogo com RealVisXL V5.0
  Lightning (licença CreativeML Open RAIL++-M). São adultos fictícios em roupa
  de luta ou de treino.
- **Pessoas inteiras da 4.22** (`gente_N.bin`): geradas para o jogo com o mesmo
  RealVisXL V5.0 Lightning. Cada foto é de um adulto fictício e serve a um só
  atleta por carreira. O número de cada um é permanente (`look.gente`).
- Nenhuma foto do elenco, do aparelho ou da internet entra neste banco. Fotos
  oficiais serviram só de referência para medir os lutadores reais, e o jogo
  leva apenas os números (`data/world/scan_rostos.json`). Sem medida, o atleta
  real sem foto continua em silhueta. A foto do aparelho nunca vai para o save.

## Ferramentas usadas no preparo

GFPGAN 1.4 (Apache 2.0) e 4xNomosWebPhoto RealPLKSR, de Philip Hofmann
(CC BY 4.0), ampliaram as bases. MediaPipe (Apache 2.0) marcou rosto e corpo,
`jonathandinu/face-parsing` separou cabelo, orelhas e pescoço, e o CLIP
ViT-L/14 (MIT) ajudou a classificar textura de cabelo e aparência. ArcFace (InsightFace
`buffalo_s`, uso de pesquisa) e ResNet18 serviram de juiz da semelhança. Só rodam no
computador de quem prepara o banco. O APK leva o resultado, sem nenhuma rede.

## Como refazer o banco

Os passos estão em `tools/retratos_hd/LEIAME.md`.

## Verificação

```
godot --headless --script res://tools/portrait_likeness_test.gd
godot --headless --script res://tools/portrait_cast_probe.gd -- --mundos
godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_portrait_runner --out=/tmp/retratos --lote --pesos
godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses
godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_identity_runner --out=/tmp/identidade --mobile
godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=body_catalog_runner --out=/tmp/corpos
```

`--amplo` no primeiro runner passa o lote de 384 para 8.192 retratos de cada
sexo. Os testes medem repetição de pixels, lacunas e contratos. Naturalidade,
emenda e semelhança precisam de olho humano.
