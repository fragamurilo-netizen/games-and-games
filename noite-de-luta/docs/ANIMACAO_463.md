# Animação, golpes, chão e clinch da 4.63.0

Frente `claude/project-thread-9d5cpo`, sobre a 4.62.0. A referência de qualidade é o UFC Undisputed 3, sem copiar nada dele.
Como a luta 3D funciona por dentro está em [LUTA_3D.md](LUTA_3D.md).

## O que mudou

| Parte | O que se vê | Arquivo |
| --- | --- | --- |
| Chutes | Passo do pé de apoio, calcanhar que gira, quadril que passa e perna que para na pele | `strike_flow_3d.gd`, `data/corpo3d/golpes.bin` |
| Socos | O corpo inteiro bate: pé, quadril, ombro e a volta à guarda, com transferência de peso de um soco para o outro | `punch_flow_3d.gd`, `data/corpo3d/socos.bin` |
| Quem recebe | O golpe empurra a parte que tocou, na direção em que vinha, e o resto do corpo responde | `reel_3d.gd` |
| Esquiva de boxe | A cabeça sai da linha com joelho, quadril e tronco atrás dela | `slip_3d.gd` |
| Empurrão | As duas mãos no peito, e quem recebe cambaleia e procura a base | `shove_3d.gd` |
| Chão e quedas | Quedas, passagens e raspagens em caminhos de dois corpos | `mat_flow_3d.gd`, `grapple_clips.gd`, `data/corpo3d/agarre.bin` |
| Golpes por cima | O peso do tronco cai atrás do punho | `mat_3d.gd` |
| Grade | Duas pegadas novas, mãos que seguram e pressão em ondas contra a tela | `clinch_3d.gd`, `clinch_positions.gd` |
| Pés e quadril | Ver abaixo | `footwork_3d.gd`, `capture_layer.gd` |
| Depois do nocaute | Ver abaixo | `pounce_3d.gd` |

## Pés e quadril

O que incomodava: o quadril deslizava num ritmo liso, tirado de uma gravação, enquanto os pés davam passos calculados à parte.
Nas gravações de gente lutando, o quadril acelera e espera a cada passo.

- O pé apoiado guarda o rumo na lona. Ele só gira na ponta quando o quadril já virou bastante, ou no passo seguinte.
- O quadril segue os pés: vira com eles, espera o passo e vai com ele (`walk.twist`, `walk.ride`).
- Ao recuar, o pé de trás sai primeiro e o tronco fica em cima dos pés. Antes o tronco caía para a frente.

Medido em `passada.bin`, a captura de boxe da CMU: o quadril foge de 0,9 a 1,9 U/s de um caminho liso e vira 61 graus por
segundo em média. Os tetos de `quadril_probe` são bem menores que isso e continuam iguais.

## Depois do nocaute

Quem nocauteou corre para o lado do peito, planta um pé perto da cabeça, ajoelha, segura o corpo com uma mão e bate no rosto com
a outra, até o árbitro tirar. `FightStage2D.pounce_plan()` marca a hora de cada golpe e `laid_side` diz de que lado ele está.

## A queda que sumia

Quando o vídeo ou o jogador pulava um lance, ou a fila de lances enchia, a queda podia ser descartada e os dois apareciam no
chão. Agora `FightStage2D._bridge()` desenha uma queda ou uma levantada no lugar. Ela não conta na estatística.
Um corte pedido de propósito (`skip()`) troca a cena inteira de uma vez, sem deslizar.

## Três provas em que a medida mudou

Nenhum teto foi aumentado. O que mudou foi o ponto ou a cena da medida, e isso precisa ficar claro:

- `quadril_probe.gd`: o balanço do quadril é medido a partir do ponto que anda com os pés (`_root + ride`), e não de um ponto que
  desliza liso. Com a medida antiga, um quadril que espera o passo, como o de uma pessoa, contava como rebolado.
- `striking_arc_probe.gd`: a vista plana é medida numa luta plana separada, e a volta do jab e do direto se mede no braço
  (abaixo de 0,60 do comprimento), e não da cabeça ao punho.
- `exchange_motion_probe.gd`: a troca de golpes roda com o relógio da arena andando, como no jogo.

## De onde vieram os movimentos

- Chutes: conjunto de dados de caratê Kyokushin, CC0 (Szczęsna, Błaszczyszyn e Pawlyta; doi 10.1038/s41597-021-00801-5;
  figshare 12315629). Ferramenta: `tools/captura/carate.py`.
- Socos e passos: Carnegie Mellon (mocap.cs.cmu.edu), uso comercial livre. Ferramentas: `boxe.py` e `passada.py`.
- Luta agarrada: GrappleMap, de Eelis van der Weegen, domínio público. Ferramenta: `agarre.py`.
- Nada veio de Fight Night, Undisputed ou EA UFC.

## Limites

- O clinch na nuca ainda joga o tronco de quem leva a joelhada de 44 para menos 5 graus em 0,1 s.
- As posições de clinch e de grade são desenhadas, porque não há gravação livre de dois corpos em pé agarrados.
- Nada foi visto em celular de verdade nem em PC com placa de vídeo.

## Ferramentas

- `tools/fight_strip.gd -- --3d --case=kd_chao` e `--case=salto_chao`: a ida ao chão depois do knockdown e a queda que a fila pulava.
- `tools/traco_luta.gd`: grava as juntas dos dois atletas para medir em segundos.
- `tools/provas_movimento.sh PASTA 'regex'`: as provas de movimento, quatro por vez.
