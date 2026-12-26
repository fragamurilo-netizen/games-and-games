# Gráficos e cenários

A frente fez o trabalho e parou antes de escrever o relato. Este foi tirado do código e dos commits dela em 25/12/2026.

## O que mudou no jogo

- **Céu** (`assets/shaders/sky.gdshader`, `assets/ceu/`): atmosfera e nuvens em volume calculadas para manhã, dia e tarde por
  `tools/content/gerar_ceu.py`. A bruma pega a cor do céu na direção do olhar.
- **Luz ao ar livre** (`Stage.sky`): cor de câmera (AgX), sol com tamanho do nível Ultra para cima, brilho só no sol, no metal
  e no LED. No fim da tarde o gramado do estádio recebe a luz do céu, para não ficar escuro.
- **Reflexo do lugar** (`Stage`, `venue/lights.gd`): uma foto do próprio ginásio, tirada uma vez, vira reflexo do piso e da água
  e a luz ambiente. Nos estádios ela faz a sombra que a arquibancada joga no campo, só de dia.
- **Névoa de refletor** nos ginásios, do nível Ultra para cima.
- **Pisos**: cores que uma tinta ou borracha de verdade consegue ter; grama mais amarelada; terra e rocha de foto.
- **Árvores** adultas, com casca de foto e copa irregular. **Praia** que chega ao mar.
- **Público** com rosto, dobras e roupas variadas (`crowd.gdshader`, `tools/gen_crowd.gd`).

As fotos vêm da Poly Haven (CC0), anotadas em `CREDITOS.md`.

## Conferir

```bash
bash tools/run.sh --foto play_test --ev=fut_m --fotos=12 --nivel=3     # 0 Baixa a 4 Cinematográfica
bash tools/run.sh --foto arena_shot
```

## Falta

- Medir quadros por segundo numa placa de vídeo de verdade, nível por nível.
- Iluminação global em tempo real nos níveis Ultra e Cinematográfica: ficou de fora.
