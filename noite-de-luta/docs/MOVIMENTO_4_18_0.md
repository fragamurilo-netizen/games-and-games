# CagePulse MMA 4.18.0 — Corpo na medida de cada peso e luta em pé mais natural

Base `387b649f` da 4.17.0.

## Corpo (`athlete_anatomy.gd`, `human_fit.gd`)

O jogador apontou braço e perna enormes com cabeça pequena. A malha final foi medida em centímetros por divisão (`tools/corpo_real_probe.gd`) contra uma tabela de adultos (`HumanFit.ADULT`: média e variação por altura e peso).

- Cabeça de 7 a 10% maior, com peso maior nos atletas baixos. Pescoço mais grosso no raio inteiro.
- Ombro, braço, antebraço, coxa e panturrilha voltam para a faixa da tabela quando passam dela. O excesso de músculo ainda conta 20%, e 50% em atleta editado pelo jogador.

| Atleta | Medida | Antes | Agora | Tabela |
|---|---|---|---|---|
| Topuria | ombros | 58,4 | 53,9 | 48,4 |
| Topuria | braço | 41,6 | 39,0 | 33,2 |
| Topuria | coxa | 67 | 64,3 | 58,2 |
| Natália Silva | braço | 35 | 31,7 | 28,7 |
| Natália Silva | panturrilha | 45 | 38,1 | 35,9 |

A tabela é de pessoas comuns: lutador fica um pouco acima dela em ombro e braço.
Os valores de `ADULT` foram escritos de memória a partir do levantamento ANSUR II e **não foram conferidos na fonte**, que a rede desta sessão bloqueou.

## Pele, tatuagem e roupa

- `human_skin.gdshader`: relevo do músculo mais fundo. A tatuagem tem cor própria (`rig_ink.gd`, `human_dress.gd`).
- Nove atletas acertados olhando fotos: Pereira, Aspinall, Yadong, Natália Silva, Merab, Topuria, Kayla Harrison, Vallejos e Umar. O calção de Pereira e o de Umar seguem as fotos enviadas, não o retrato listado em `INDUMENTARIA_UFC.tsv`.

## Movimento (`footwork_3d.gd`, `capture_layer.gd`, `fight_stage_2d.gd`)

Comparação com a captura de boxe já usada no jogo, em comprimentos de perna:

| Medida | Captura | Antes | Agora |
|---|---|---|---|
| Comprimento da base | 0,69 | 0,60 | 0,66 |
| Altura do quadril | 0,90 | 0,92 | 0,89 |
| Sobe e desce do quadril | 0,031 | 0,013 | 0,020 |
| Balanço lateral da cabeça | 0,105 | 0,048 | 0,072 |
| Comprimento do passo | 0,24 | 0,215 | 0,233 |

`CaptureLayer._rhythm` cuida do joelho que cede, da troca de peso e da cabeça fora da linha. Cansaço e escola de luta agarrada reduzem o balanço. A duração do passo varia.

## Distância do soco

`_spatial_reach` põe o quadril mais longe nos retos. Cotovelo no impacto, mediana (`tools/distancia_soco_probe.gd`):

| Golpe | Antes | Agora |
|---|---|---|
| Jab | 125° | 133° |
| Direto | 128° | 132° |
| Direto no corpo | 71° | 118° |
| Gancho | 100° | 92° |

Fontes: [cinemática de boxeadores de elite](https://pmc.ncbi.nlm.nih.gov/articles/PMC7739747), [gancho](https://core.ac.uk/download/228083302.pdf), [velocidade da mão no soco no ar](https://pmc.ncbi.nlm.nih.gov/articles/PMC9357930), [faixas de distância](https://arxiv.org/html/2601.11492v2) e [ritmo de luta no MMA](https://pmc.ncbi.nlm.nih.gov/articles/PMC7879976).

## Limites

- O movimento não é captura de lutadores de MMA: o tronco vem de captura de boxe da CMU e os pés são calculados.
- A aceleração do quadril (pico 6,4) segue mais brusca que a gravada (4,5), e a base, mais larga (0,33 contra 0,23).
- Ombros de 3 a 5 cm acima da tabela e antebraços até 4 cm abaixo.
- Barba de Merab fina, rosto de Natália Silva sem foto de frente e tatuagens com desenho próprio, não cópia.
- `contorno-membros` reprova como antes (patela em F57 e M120). Sem teste em aparelho físico.
