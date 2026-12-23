# Luta 3D

`FightView3D` mostra em 3D a luta que o `FightStage2D` conduz. O palco 2D decide golpes, distância e
tempo; a vista 3D lê as juntas dele, soma a captura de movimento e veste o corpo.

## Medidas

- 1 U = 21,5 cm, ou 4,66 U por metro. Um atleta de 1,78 m tem cerca de 8,3 U.
- Mundo: X ao longo da dupla, Y para cima, Z para a câmera. O lutador olha para `rig.dir * X`.
- Molde da cabeça em decímetros: olhos em (1,245, 7,283, ±0,308), topo 8,49, queixo 6,19.

## Arquivos (`scripts/ui/fight2d/`)

| Assunto | Arquivo |
| --- | --- |
| Cena, câmeras, luz, árbitro, poses | `fight_view_3d.gd`, `arena_light.gd` |
| Arena, público, LED | `arena_bowl.gd`, `arena_set.gd`, `bowl_3d.gdshader`, `led_3d.gdshader` |
| Captura na guarda e nos socos, guarda por atleta (`OWN`), bacia assentada | `capture_layer.gd` |
| Passos: procura na gravação o andar que a luta pede | `footwork_3d.gd` |
| Chutes gravados: perna, pé de apoio e mira | `kick_layer_3d.gd` (o trecho e o tronco saem de `Capture.kick`) |
| Últimos centímetros da canela e da luva | `shin_contact.gd`, `strike_contact_3d.gd` |
| Corpo solto no nocaute e no knockdown | `loose_body_3d.gd` |
| Chão: encaixe, postura, golpes, aperto | `mat_3d.gd`, com as fichas em `mat_positions.gd` e `mat_fins.gd` |
| Levantada gravada de quem estava de costas | `rise_3d.gd` |
| Entrada: passada, corredor, câmeras | `gait_3d.gd`, `walk_set_3d.gd`, `walkout.gd` |
| Malha, medidas do corpo, rosto medido | `human_3d.gd`, `human_fit.gd`, `human_scan.gd` |
| Pele, cabelo, roupa, luva | `human_dress.gd`, `human_locks.gd`, `human_*.gdshader` |
| Sangue no ar e na lona | `arena_effects_3d.gd` |
| Sangue, hematoma e suor na pele | `human_skin.gdshader` (`rill`: por onde cada filete desce), medidas em `body_wear.gd` |

## Como as pernas andam

- `passada.bin` guarda sete treinos de boxe inteiros da CMU a 30 quadros por segundo (`tools/captura/passada.py`).
  A cada passo `footwork_3d.gd` procura o instante em que a pessoa gravada andava como a luta pede e tinha os
  pés onde os do atleta estão. Pé carregado fica onde pisou; pé no ar segue a gravação.
- O chute sai de três gravações de carateca (`circular`, `frontal`, `lateral`; `CHUTES` em `assar.py`). Quem não
  tem gravação está em `OWN_KICKS` e segue desenhado. `FightStage2D._step_into_kick` põe o pé de apoio na
  distância da perna, e `_spatial_reach` diz de quão longe o chute sai.
- Na troca de um lance por outro, tronco e mãos passam por `Capture.join` e as pernas por `_swing_round`. Os dois
  continuam com a velocidade que o corpo tinha.
- Para ver um golpe raro: `footwork_3d_probe.gd -- --golpes=chute_alto:head --fotos=4,6,6 --tira=a.png` (com tela).
  `--out=` grava os pontos por quadro. `tools/captura/comparar.py` compara com a gravação.

## Como a bacia fica quieta

- Quem foi gravado treinava boxe sozinho, quicando: a bacia dele gira de 28 a 41 graus para cada lado a cada ciclo de
  guarda, e a busca de passos troca de trecho umas três vezes por segundo. Solto na luta, isso vira rebolado.
- `Capture._settle` guarda duas leituras da bacia da passada (frente, cima e lugar sobre os pés): a postura, que anda
  devagar, e o gesto, que anda depressa. Fora do golpe só uma parte do gesto passa (`SETTLE_TURN`, `SETTLE_SLIDE`,
  `SETTLE_BOB`). No golpe (`_busy`) a bacia gravada volta inteira, porque ali o quadril é o motor.
- `Capture._quiet` faz o mesmo com o peito, o prumo e a cabeça do ciclo de guarda (`SETTLE_CHEST`). As mãos seguem
  inteiras. `STAND` diz até onde a perna da guarda estica; a guarda ficou mais alta que a do boxeador gravado.
- `Footwork.WIDE` abre para o lado os pés gravados: o boxeador da gravação pisa quase em linha e a base de MMA é mais
  larga. A busca de passos compara já descontando essa largura.
- `Footwork._tap` segura o pé na lona quando o passo gravado pousaria a menos de `TAP` de onde ele já está. Quem foi
  gravado quicava no lugar; quem luta só tira o pé para ir a algum lugar. O passo de verdade continua saindo, pela
  gravação ou por conta própria quando o corpo sai de cima do pé. Com a base fechada para o lado (`NARROW`), o passo
  que abre sai sempre. O trecho gravado acelera no máximo 20% para acompanhar a luta.
- Na entrada, `Gait.SWAY` tira parte do giro e do tombo das passadas largas e lentas.
- O que sai de `_settle` vai para `Capture.tape` junto com os pés, então a reprise repete o mesmo quadro.
- Prova: `tools/quadril_probe.gd` (no CI, "rebolado") anda pela luta de verdade e cobra giro, tombo, empino, balanço,
  postura da guarda parada e passos por segundo. `--solto` só mostra os números. Filme: `tools/luta3d_filme.gd -- --cam=perto`.

## Luz da luta e árbitro

- A jaula fica acesa e a plateia na penumbra. `FightView3D.HOUSE` é quanto da luz geral chega às arquibancadas e aos
  camarotes durante a luta; na entrada quem manda continua sendo `_dim_house`. `KEY` é o refletor principal (o único
  com sombra), `RIM` o contraluz frio e `FILL` os dois de preenchimento, que só abrem o rosto de quem olha para
  longe do principal. Preenchimento alto achata o corpo: o músculo some.
- `broadcast_grade.gdshader` escurece de leve os cantos da imagem da luta (`AppSettings.cinema`). Só multiplica a
  cor da cena; placar e legendas são desenhados por cima.
- O rodapé acolchoado da grade continua no lugar quando o painel sai da frente da câmera. Sem ele, quem encostava na
  grade do lado da câmera parecia apoiado no ar.
- O árbitro vem do desenho de lado, onde ele só encara o eixo da luta. `_ref_watch` gira o boneco em torno dos pés
  até ele olhar para o meio da dupla e o traz para perto da linha do meio; `_ref_back` é a distância no fundo
  (uns 2,5 m em pé, menos no clinch e no chão). Vale só enquanto `FightStage2D.ref_free()` diz que ele apenas
  acompanha; em sinal, contagem, separação, revista e anúncio a pose do desenho manda sozinha.
- Mãos do árbitro: `ref_hands_apart()` diz quando ele não toca em ninguém; aí cada mão fica na frente do próprio
  quadril. Na linha do meio as duas se encontravam.

## Tranco, cambaleio e sangue

- O tranco do golpe mora em `HitInertia` (cabeça, tronco e saída da linha), é gravado na fita e vale igual na reprise.
  `FightView3D.ROCK` faz o tranco do tronco (`trunk.z`) inclinar o corpo inteiro em torno do quadril: para trás no
  golpe na cabeça, dobrando sobre o golpe no corpo. Sem isso só o peito girava e a cabeça rodava no lugar. No
  quadro do contato o tranco ainda é zero, então a luva chega onde a cabeça estava.
- Balançado: o motor avisa em `rock` (`FightStage2D.rock`). `Capture.sample` recebe `hurt` e `_stagger` pende o
  tronco, deixa a cabeça cair e baixa as mãos; `_reel_seat` afunda a bacia e a faz passear sobre os pés
  (`REEL_*`). Entra em décimos e sai devagar. `felt` (a careta da pancada, `Rig2D.wince`) só baixa as mãos por
  um instante. Tudo isso altera a pose e os pés que vão para `Capture.tape`.
- A reação desenhada de lado (`HitReaction`) não chega ao tronco da captura: mexer nela não muda o 3D.
- Sangue: a trajetória da gota e o lugar da mancha são do palco (`_drop_velocity`, `_spot`) e não mudam com o
  tamanho desenhado. `ArenaEffects.DROP_SIZE`, `MARK_SIZE` e `SWEAT_SIZE` aumentam só o desenho, porque no tamanho
  real o sangue some na distância da transmissão. No calção, o sangue tira primeiro o azul e o verde do pano
  (`human_cloth.gdshader`); misturado por igual, calção azul meio molhado saía roxo.
- Provas: `tools/tranco_probe.gd` (no CI, "tranco") dá oito golpes limpos e cobra quanto a cabeça gira e viaja e
  quanto o tronco responde; `--serie=direto` mostra quadro a quadro. `fight_strip.gd --case=abalado` mostra quem
  ficou balançado; `--case=castigo --sangue=0.8` mostra dano e sangue.

## Como o chão funciona

- A transmissão 2D diz a posição, quem está por cima e o lance. `FightView3D._floor` (`mat_3d.gd`) monta os dois
  corpos por cima disso e devolve os 17 pontos do corpo solto, mais a inclinação da bacia e do peito e a abertura
  das mãos. Tudo vai para `Capture.tape`, então a reprise repete o mesmo quadro.
- As fichas usam o quadro do par, em U: X do quadril à cabeça de quem está por baixo, Y para cima, Z à esquerda dele.
  Mão e pé podem mirar um ponto da lona ou uma parte do corpo (`["F.che", ...]` do outro, `["M.wr0", ...]` do
  próprio). O encaixe sai certo para corpos de tamanhos diferentes.
- `by` diz quem troca para aquela postura, `hit` de onde saem os golpes e `hold` quanto ela dura (a ponte cai logo).
- Finalização: `pre` é a entrada, `lock` o encaixe, `pull` o que muda no aperto e `tap` onde a mão bate. A chave é o
  nome da cena de `sub_scenes.gd`; `frontal` atende quem pegou o pescoço na defesa da queda.
- Para conferir: `mat_sheet.gd -- --pos=guarda --postura=0,1`, `--lance=soco`, `--passa=meia` e
  `--fin=triangulo:b:guarda` (com tela). Com a luta inteira: `fight_strip.gd -- --3d --case=fins --subs=mata_leao:t:costas:fim`.
- Em cada corte de câmera no chão, `_open_side` testa 13 rumos e escolhe o que mostra os dois rostos sem corpo nem
  árbitro na frente. O detalhe do replay fecha nas cabeças e nos quadris (`_on_mat`). Filme: `fight_strip.gd --case=chao_inteiro`.
- Queda e levantada continuam nos caminhos delas; `Mat.over` mistura a passagem e `Mat.brake` segura os saltos.

## Cuidados

- O esqueleto anda com o nó raiz. Osso longe da raiz some da tela, porque a malha é cortada pela caixa.
- `coat` afina o corpo sob a camisa e precisa parar na gola.
- `peles3d.bin` e `rostos3d.bin` guardam só números. Foto nunca entra no repositório, no save ou no APK.
- `captura.bin` sai de `tools/captura/assar.py` com os BVH da CMU, que ficam fora do repositório.
- Classe nova: importe o projeto e rode `python3 tools/gen_screen_warmup.py`.
- A captura muda o ombro, então todo golpe novo precisa passar por `strike_chain`, `exchange_motion`,
  `impact_sequence` e `drape_motion` (`tools/ci_transmission.sh`). Elas medem o contato da luva, a mão
  livre, a emenda de dois golpes e a igualdade da reprise.
- Estado novo que muda a pose do 3D entra em `Capture.tape`; sem isso a reprise diverge.
- Na vista 3D a dupla guarda de 0,85 a 1,15 U a mais que no 2D quando ninguém bate
  (`FightStage2D._idle_gap`). O giro, a guarda e a leitura do lance são os mesmos.
- `lean` em `STYLES` e `OWN` soma aos 7 graus de `PLUMB`: a inclinação de quem foi gravado é tirada antes.
