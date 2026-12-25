# Podium: luz, materiais e cenários

O que mudou na imagem do jogo, onde fica cada coisa e o que ainda falta. As fotos citadas são do próprio jogo, tiradas
com `play_test --foto`, com renderização por software: servem para ver o resultado, **não** para medir velocidade.

## O que mudou

| Assunto | Antes | Agora | Onde |
|---|---|---|---|
| Céu | gradiente com nuvens de ruído | atmosfera calculada e nuvens em volume, para manhã, dia e tarde; noite com estrelas e clarão da cidade | `tools/content/gerar_ceu.py`, `sky.gdshader` |
| Cor | tudo claro e pastel | AgX, com exposição e contraste por hora do dia; brilho só no que é forte de verdade | `Stage.sky()` |
| Luz ao ar livre | ambiente único | o céu ilumina a sombra; em lugares com arquibancada, uma sonda devolve a cor do piso e do público | `lights.gd` |
| Ginásio | reflexo genérico | o piso reflete a arena montada; névoa de refletor na Ultra e na Cinematográfica | `lights.gd` |
| Pisos | cores de interface | cores de tartan, grama, mato, asfalto e madeira medidas para parecer material | `Stage.floor_mat()` |
| Terra, rocha e casca | ruído | fotos CC0 (Poly Haven) | `tools/content/gerar_fotos.py`, `morro`, `casca` |
| Público | bonecos lisos de cor cheia | rosto, cabelo, dobras, jaqueta, polo e estampa, em cores comuns de roupa | `crowd.gdshader`, `tools/gen_crowd.gd` |
| Praia | a areia acabava atrás da quadra | areia e mar vão até o horizonte | `volley.gd` |

## Os cinco níveis

| | Baixa | Média | Alta | Ultra | Cinematográfica |
|---|---|---|---|---|---|
| Distância da sombra do sol (m) | 80 | 90 | 110 | 180 | 260 |
| Passos do reflexo de tela | 0 | 0 | 48 | 80 | 128 |
| Sonda de reflexo e luz do lugar | não | não | sim | sim | sim |
| Névoa de refletor no ginásio | não | não | não | 0,0014 | 0,0022 |

Escala, MSAA e tamanho do mapa de sombra ficam em `core/gfx.gd`. Para fotografar um nível: `--nivel=0` a `--nivel=4`.

## O que foi testado e ficou de fora

- **SDFGI**: precisa de vários quadros para convergir. A cada corte de câmera da TV a cena começaria preta. A sonda,
  fotografada uma vez, não tem esse problema.
- **Sol com tamanho aparente** (`light_angular_distance`): a luz vazava por dentro da sombra da cobertura e a pista
  clareava só na Ultra e na Cinematográfica. A penumbra vem de `shadow_blur`.
- **Sonda como luz ambiente com sol baixo**: o campo na sombra da arquibancada ficava quase preto. De manhã, à tarde e à
  noite a sonda só dá o reflexo e o ambiente vem do céu.

## Limites conhecidos

- Não houve medição em placa de vídeo. O contador da `arena_shot` marcou 11,0 milhões de triângulos no estádio à tarde
  (nível Alta). Pode incluir a captura única da sonda; isso não foi confirmado. É o primeiro número a conferir em GPU.
- A maratona demora a montar: 15,6 s sem tela neste ambiente, contra 13,1 s na versão 1.0 (uma medida de cada).
- TAA, sombra de contato, planar reflection, parallax, ray tracing e névoa volumétrica ao ar livre não foram feitos.
- Pedido para `project.godot`: `rendering/reflections/reflection_atlas/reflection_size=512`, com poucas vagas, para o
  reflexo do ginásio ficar mais nítido.

## Refazer os arquivos gerados

```
python3 tools/content/gerar_ceu.py      # assets/ceu (precisa de numba, scipy e OpenEXR; cerca de 1 min)
python3 tools/content/gerar_fotos.py package/asset   # assets/texturas/foto_*, a partir do pacote npm citado no script
bash tools/run.sh gen_crowd             # assets/publico (pessoas e poses; rodar se o molde do corpo mudar)
```

Licenças em `CREDITOS.md`.
