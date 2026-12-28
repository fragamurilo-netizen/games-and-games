# Podium: o que vem agora

Passagem de 27/12/2026 para quem continua o jogo. O pedido da Marcia foi fechar placas e camisas de basquete nesta etapa e deixar cinco frentes para a sequência:

1. [Gramados e sombras do cenário](#1-gramados-e-sombras-do-cenário)
2. [Pele molhada e suada, areia no corpo, tatuagens e acessórios](#2-pele-areia-tatuagens-e-acessórios)
3. [Luz e pós-processamento](#3-luz-e-pós-processamento)
4. [Esportes de inverno](#4-esportes-de-inverno)
5. [Transmissão e transições](#5-transmissão-e-transições)

Nenhuma delas foi começada nesta etapa. O que está descrito como "já existe" veio das versões anteriores.

> A versão mais recente é a **2.1.0**. Comece pelo [guia da 2.1](podium-2.1.md). O texto abaixo é da passagem da 1.8 e continua valendo como lista de frentes.

## Onde está o trabalho

- Branch `claude/project-thread-1x8scc`, [PR 312](https://github.com/fragamurilo-netizen/games-and-games/pull/312), sobre `codex/podium-realismo` ([PR 310](https://github.com/fragamurilo-netizen/games-and-games/pull/310), a 1.7). O 310 entra primeiro. **A Marcia ainda não aprovou juntar nenhum dos dois.**
- Continue de uma branch nova a partir desta, ou desta mesma se o PR ainda estiver aberto.
- Leia antes o [AGENTS.md](../AGENTS.md) (regras de marca, nomes fictícios, controles, conferência por foto) e o [guia da 1.8](podium-1.8.md).
- As fotos de referência que a Marcia mandou são de atletas reais. O repositório é público: elas servem para olhar, não entram aqui.

## O que ela espera

Resumo dos pedidos que valem para as cinco frentes:

- Realismo máximo com base na vida real, sem limite de tamanho de arquivo: o jogo é de PC e pode passar de 5 GB.
- Corpos atléticos e bem detalhados, roupa que cai sobre o corpo, barba só em homens.
- Movimento natural: micromovimentos, olhares, reações, conversas.
- "Reflexo do sol e da luz em corpos molhados, suados, areia fica no corpo", "falta sombra nos objetos do cenário", "gramados altamente realistas", "caprichar mais nos esportes de inverno e adicionar os que faltam", "melhorar transições" e "sistemas de transmissão".

## Como trabalhar sem perder tempo

| Para | Comando |
| --- | --- |
| Compilar tudo | `bash tools/chk.sh` |
| Um teste | `godot --headless --path . -- --tool=NOME_test` |
| Jogar provas com o robô | `bash tools/provas.sh "100m basq_m" 1` |
| Tudo o que o GitHub roda | `bash tools/ci.sh` (15 a 21 min no GitHub) |
| Foto de uma prova em jogo | `bash tools/run.sh --foto cena_rapida --ev=fut_m --t=9,9.5 --out=/tmp/x.jpg` |
| Várias fotos sem reabrir o jogo | a mesma, com `--fica=/tmp/pedido` (o cabeçalho de `tools/cena_rapida.gd` explica) |
| Cenário de câmera livre | `cena_shot --ev=ID --cams="x,y,z,ax,ay,az,fov;..."` |

- Sem placa de vídeo, o Vulkan roda por software: **um processo de foto por vez**. Depois de mexer em `athlete*.gdshader`, a primeira foto leva de um a dois minutos a mais, e `run.sh` corta em 110 s. Use `TMO=400`.
- Estádio cheio em qualidade 2 é lento nessas condições. Use `--q=1`, ou deixe de fora `--cheio`.
- Arquivo novo com `class_name` só é reconhecido depois do `chk.sh`. Textura nova pede `godot --headless --import .`.
- **Desempenho em placa de vídeo nunca foi medido.** Antes de encarecer luz, grama ou sombra, peça uma medição no PC dela (F3 durante a partida, ou `frame_profile --ev=fut_m --q=3`).

## 1. Gramados e sombras do cenário

**Já existe.** Grama em três distâncias: cor, corte e desgaste no piso (`assets/shaders/grama.gdshaderinc`), lâminas em cascas (`grama3d.gdshader`, montadas por `scripts/venue/grass.gd`) e tufos com folhas curvas perto da câmera (`turf_close.gdshader`, `scripts/venue/turf_close.gd`), que cedem sob o pé e soltam terra. Sete desenhos de corte em `Grass.MOWING`. No golfe há mato alto e trevo.

**Falta.**
- Grama: variação de espécie e de umidade, brilho contra o sol, marcas de carrinho que ficam até o fim, transição mais suave entre tufo e casca. A tinta das linhas já sobe pelas folhas (`Grass.paint`).
- Sombra: estas peças estão com a projeção desligada de propósito, por custo. São as primeiras a rever:

| Peça | Onde |
| --- | --- |
| Bandeiras de mão e mastros | `Stage.flags`, `Stage._banners` em `scripts/venue/stage.gd` |
| Cadeiras e panos da arquibancada | `Stage._flush_chairs`, `Stage._flush_drapes` |
| Público sentado | `Stage.crowd` (só quem está de pé no nível do campo projeta) |
| Face das placas de LED | `Stage.boards`; o gabinete já projeta |
| Bandeirinha de escanteio e traves do rúgbi | `corner_flag` e `rugby_posts` em `scripts/venue/props_jogo.gd` |
| Prédios e chão da cidade, terreno | `Entorno.cidade`, `Entorno._terreno` |
| Árvores distantes | `Arvores._grupo` |
| Cercas e portas da neve | `scripts/venue/snow_course.gd`, chamadas `node(…, false)` |
| Outras peças soltas | `grep -rnE "\.node\([^)]*false\)" scripts/venue` |

- O alcance da sombra do sol vai de 80 a 260 m conforme a qualidade (`directional_shadow_max_distance` em `stage.gd`). Peça além disso fica sem sombra mesmo com a projeção ligada: vale um decalque ou sombra pré-calculada.

**Conferir.** `luz_shot --o=grama` (segundos, sem prova), `campo_shot`, `paisagem_shot --cena=campo`, e os testes `relva_test`, `pitch_contact_test`, `surface_test`, `venue_detail_test`.

## 2. Pele, areia, tatuagens e acessórios

**Já existe.** Em `assets/shaders/athlete_skin.gdshader`: filme de suor concentrado nas zonas oleosas e quentes (`suor`), gotas (`droplets`), escorrido (`rivulet`) e chuva. A areia da pele (`beach_contact`, em `extremidades.gdshaderinc`) pega joelho, canela, pé, antebraço e mão. O esforço alimenta o suor em `Athlete._exert`; água de fora entra por `Athlete.set_wetness` e areia por `set_sand` (`scripts/venue/sand.gd`). A roupa tem os seus em `kit_sand.gdshaderinc` e `cloth.gd`. O replay guarda os três valores. Tatuagens: 15 estilos em quatro lugares (dois braços, panturrilha e pescoço), em `athlete_ink.gdshaderinc`; quem usa o quê é sorteado por `Extras.ODDS` (`scripts/core/extras.gd`).

**Falta.**
- Suor e água: a água de fora molha o corpo inteiro por igual. Falta molhar só até onde a água chegou e secar de cima para baixo. Conferir o brilho com o sol baixo e com refletor.
- Areia: a pele usa um valor só e zonas fixas. Tronco, coxa, ombro e rosto nunca se sujam, nem depois de um mergulho de peito. Falta guardar onde o corpo encostou e soltar a areia quando a pessoa bate a mão para limpar.
- Tatuagens: nas fotos de hoje, o fechamento de braço ainda parece traço grosso, sem sombreado. Faltam peito, costas, costela, coxa e mão, desenho com meio-tom e tinta envelhecida. Nada de marca, personagem ou desenho de atleta real.
- Acessórios: corrente, brinco, anel e relógio não existem. Óculos e viseira têm malha própria (`Gear.glasses`, `Gear.visor`). Manga, munhequeira, faixa e fita são desenhadas no material da pele e podem ganhar volume.
- Todo campo novo precisa entrar no editor (`scripts/ui/athlete_editor.gd`) e na ficha, com foto na grade como os cortes de cabelo.

**Conferir.** `face_shot --suor=0..1`, `body_shot --extras --tat`, `cena_rapida --ev=praia_f --cam=perto`, e os testes `portrait_test`, `surface_contact_test`, `sand_rope_test`, `equipment_test`.

## 3. Luz e pós-processamento

**Já existe.** Céu, sol, exposição e curva AgX em `Stage.sky` (`scripts/venue/stage.gd`); refletores do ginásio, luz rebatida do piso e sombra de contato em `scripts/venue/lights.gd`; cinco qualidades e as opções de sombra, luz indireta (SSIL ou SDFGI), reflexo e névoa em `scripts/core/gfx.gd`; lente, grão e cor da emissora em `assets/shaders/broadcast.gdshader`; desfoque de movimento em `scripts/cine/borrao.gd`; desfoque de profundidade com foco no assunto em `scripts/core/tv_cam.gd`; luz que atravessa orelha e nariz em `athlete_skin.gdshader`.

**Falta.**
- Reflexo da lente e raios de sol na névoa, só quando o sol entra no quadro.
- Exposição que se adapta quando a câmera sai do túnel ou passa da sombra para o sol.
- Cor da imagem por horário e por sede. Hoje as três opções valem para tudo.

**Cuidado.** Cada `Environment` é ajustado em duas etapas (`Stage.sky`, depois `Lights` ou `Gfx.tune`): mexer só na primeira pode não aparecer. Efeito novo precisa respeitar a qualidade e a opção de movimento reduzido, e ficar desligado no modo de compatibilidade.

**Conferir.** `luz_shot --o=ginasio|sol|areia|grama --q=0..2`, `arena_shot`, os horários com `play_test --hora=dia|tarde|noite`, e os testes `broadcast_test`, `indoor_test`, `surface_stability_test`.

## 4. Esportes de inverno

**Já existe.** Quatro provas: slalom de esqui (`ski_m`, `ski_f`) e gigante paralelo de snowboard (`snow_m`, `snow_f`), em `scripts/sports/winter.gd`, com a física das bordas em `winter_edge.gd`, o traçado em `winter_line.gd`, a montanha em `scripts/venue/snow_course.gd` e o equipamento em `scripts/venue/alpine_gear.gd`. As balizas dobram e voltam. Estão em Prova livre, Duelo local e na carreira, que tem Jogos de inverno em 2026, 2030 e 2034. **A campanha dos Jogos Mundiais continua só com as 156 provas de verão** (`day_events` em `scripts/core/game.gd`).

**Falta.**
- Dar mais vida às quatro: neve em leque na curva (hoje é o mesmo respingo da água, em `alpine_gear.gd`), trilho que fica na pista, público com roupa de frio, respiração visível.
- Provas novas. Ordem sugerida, pelo que dá para aproveitar:

| Prova | Aproveita |
| --- | --- |
| Descida livre e super-G | `winter.gd` com outro traçado |
| Snowboard e esqui estilo livre (big air, halfpipe) | manobras e quedas de `skate.gd` |
| Patinação de velocidade | raias e parciais de `race_pace.gd` |
| Patinação artística | rotinas e notas de `routine.gd` |
| Hóquei no gelo | `team.gd` com o taco do hóquei na grama |
| Biatlo e esqui de fundo | `race_pace.gd` com o tiro de `shooting.gd` |
| Salto de esqui, bobsled, luge, skeleton e curling | quase tudo novo |

- Cada prova nova entra em `data/esportes.json`, `data/regras.json`, `data/regulamentos.json`, `data/potencias.json` (tradição de cada país), nos recordes e no histórico, com uniforme em `kits.gd`. O `ci.sh` acusa prova sem regra. Precisa funcionar com teclado, controle e robô.
- Marque a prova com `"inverno": true` se ela usar outro script: `Historico.inverno` lê esse campo para o calendário da carreira e o histórico de medalhas.
- Uma campanha de inverno separada da de verão é uma escolha de produto: confirme com a Marcia.

**Conferir.** `winter_test`, `provas.sh "ski_m ski_f snow_m snow_f" "1 2"`, `cena_rapida --ev=ski_m --cam=perto`.

## 5. Transmissão e transições

**Já existe.** `scripts/cine/diretor.gd` comanda abertura, replays e plano do vencedor; `entrada.gd`, a fila e as raias; `corte.gd`, os planos nas paradas; `encontro.gd` e `festa.gd`, os cumprimentos e o fim; `grafismo.gd`, os cartões; `vinheta.gd`, a passagem do pódio; `rastro.gd`, o caminho da bola. As placas do estádio e as telas do campo agora mostram a prova ao vivo (`PlacasVivas`, `PainelLed`).

**Falta.**
- Passagens entre planos: hoje é corte seco ou a vinheta do pódio. Variar por esporte e casar o movimento das duas câmeras.
- Passagem entre animações do atleta: `pose_continuity_test` e `continuity_test` apontam onde o quadril ou a mão salta. Os números atuais são o ponto de partida.
- Entrevista na beira do campo, com repórter e cenário (hoje a zona mista abre depois do resultado, só com o busto, em `scripts/ui/athlete_interview.gd`), placar da emissora com troca animada, comparação lado a lado de duas tentativas, câmera suspensa por cabo.
- Recado ao vivo nas placas: toda prova já mostra a chamada e o pódio, mas só o futebol e os outros esportes de gol avisam o lance (`placas.mostra` em `team.gd`). Recorde, ponto de set e ippon são os próximos.
- `PainelLed` só está no atletismo. Natação, ginástica e levantamento ganham muito com placar de nota e de tempo.

**Cuidado.** Nada da transmissão pode mudar o resultado: `cine_shot --seco` confere, e `repete_test` joga duas vezes com a mesma semente.

**Conferir.** `cine_shot --ev=ID --so=abre,replay,vencedor`, `encontro_shot`, `festa_shot`, e os testes `broadcast_test`, `festa_test`, `replay_control_test`.

## Pontas soltas desta etapa

- `basquete_lances_test` acusa uma falha: o arremesso flutuante do masculino entra 22 vezes em 24, e o teto é 20. Já acontecia antes das camisas. O teste não está no `ci.sh`.
- `cloth_lifetime_test` só roda com Vulkan.
- As cores de 18 seleções de basquete estão em `CamisaBasquete.SELECOES`. As outras saem da bandeira e podem ganhar camisa própria ali.
- As cinco laterais e as letras em bloco aparecem no editor de uniformes por nome, sem foto na grade.
- Placar de campo e relógio foram conferidos em foto no atletismo. Nas outras modalidades só as placas de LED mudaram.
