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
| Telões com a luta ao vivo | `jumbotron_3d.gd`, `jumbotron_3d.gdshader`, placar em `arena_board_3d.gd` |
| Captura na guarda e nos socos, guarda por atleta (`OWN`), bacia assentada | `capture_layer.gd` |
| Passos: procura na gravação o andar que a luta pede | `footwork_3d.gd` |
| Do canto até o alcance do outro, andando | `corner_walk_3d.gd` |
| Chutes gravados: perna, pé de apoio e mira | `kick_layer_3d.gd` (o trecho e o tronco saem de `Capture.kick`) |
| Últimos centímetros da canela e da luva | `shin_contact.gd`, `strike_contact_3d.gd` |
| Corpo solto no nocaute e no knockdown | `loose_body_3d.gd` |
| Pose inteira: sem salto, sem osso esticado, sem junta ao contrário | `steady_3d.gd` |
| Chão: encaixe, postura, golpes, aperto | `mat_3d.gd`, com as fichas em `mat_positions.gd` e `mat_fins.gd` |
| Levantada gravada de quem estava de costas | `rise_3d.gd` |
| Entrada: aquecimento, escada, espera e equipe (gravados) | `cena_3d.gd`, `ring_entry.gd`, `ring_entry_3d.gd` |
| Passos do árbitro | `ref_steps.gd` |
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

### Do canto até o outro

Do sinal do árbitro até a distância de luta o atleta anda como gente, e não no passo de guarda: um pé passa do outro, o
tronco vai a prumo e a guarda fecha no último apoio (`corner_walk_3d.gd`). O palco continua dono do caminho e da
velocidade. `FightStage2D.out_left(i)` diz quanto falta para cada um, e a caminhada decide onde cada pé pisa.

- **Por que existe.** A saída do canto da 4.62 levava os dois a 76 cm/s com o passo de guarda, feito para quem já está
  perto. Os pés não acompanhavam: por cerca de um segundo e meio, em todo começo de round, os dois ficavam atrás do
  quadril com o tronco a 20 ou 30 graus. Na foto parecia que o atleta caía para a frente.
- **Pés.** A conta começa da chegada para trás: o último pouso de cada pé já é o lugar dele na guarda, e os outros dividem
  o que falta em passos perto de 0,72 perna. No chão a ponta não se mexe. Bacia, tronco, braços e inclinação dos pés saem
  da caminhada gravada da CMU, no compasso desses passos.
- **Vem reto.** `FightStage2D._arrived()` segura a volta em torno do outro, o passeio da dupla e os passos de medir
  distância até os dois chegarem. Antes eles já corriam de longe, e o corpo freava e disparava no meio do caminho.
- **O relógio espera** o último passo pousar (`coming_out`). Golpe, queda ou fim de round encerram a caminhada na hora, e o
  passo de guarda assume de onde os pés estão (`adopt`).
- **Reprise.** Os pontos vão para a fita com o resto do corpo, e a caminhada não é recalculada.
- **Prova:** `andar_probe.gd -- --modo=canto --teto`, com limite por atleta. `--folga`, `--ritmo` e `--caso` mudam a
  distância de largada, a velocidade da luta e o que acontece no caminho.

## Como a bacia fica quieta

- Quem foi gravado treinava boxe sozinho, quicando: a bacia dele gira de 28 a 41 graus para cada lado a cada ciclo de
  guarda, e a busca de passos troca de trecho umas três vezes por segundo. Solto na luta, isso vira rebolado.
- `Capture._settle` guarda duas leituras da bacia da passada (frente, cima e lugar sobre os pés): a postura, que anda
  devagar, e o gesto, que anda depressa. Fora do golpe só uma parte do gesto passa (`SETTLE_TURN`, `SETTLE_SLIDE`,
  `SETTLE_BOB`). No golpe (`_busy`) a bacia gravada volta inteira, porque ali o quadril é o motor.
- `Capture._quiet` faz o mesmo com o peito, o prumo e a cabeça do ciclo de guarda (`SETTLE_CHEST`). As mãos seguem
  inteiras. `STAND` diz até onde a perna da guarda estica; desde a 4.1.0 a guarda é baixa, com o
  joelho dobrado, e `TUCK` avança a cabeça e a encaixa entre os ombros.
- `Footwork.WIDE` abre para o lado os pés gravados: o boxeador da gravação pisa quase em linha e a base de MMA é mais
  larga. A busca de passos compara já descontando essa largura.
- `Footwork._tap` segura o pé na lona quando o passo gravado pousaria a menos de `TAP` de onde ele já está. Quem foi
  gravado quicava no lugar; quem luta só tira o pé para ir a algum lugar. O passo de verdade continua saindo, pela
  gravação ou por conta própria quando o corpo sai de cima do pé. Com a base fechada para o lado (`NARROW`), o passo
  que abre sai sempre. O trecho gravado acelera no máximo 20% para acompanhar a luta.
- `Capture._eased` (4.22) freia a altura do quadril na guarda: quando um pé ia longe, a conta da base derrubava a bacia
  um palmo e a devolvia em cinco quadros. A perna estica até `STRIDE` enquanto o corpo desce ou sobe
  (`SETTLE_LEG`, `SETTLE_LEG_MAX`). No golpe, no mergulho e na pancada recebida vale a altura do lance.
- Na entrada, `Gait.SWAY` tira parte do giro e do tombo das passadas largas e lentas.
- O que sai de `_settle` vai para `Capture.tape` junto com os pés, então a reprise repete o mesmo quadro.
- Prova: `tools/quadril_probe.gd` (no CI, "rebolado") anda pela luta de verdade e cobra giro, tombo, empino, balanço,
  postura da guarda parada e passos por segundo. `--solto` só mostra os números. Filme: `tools/luta3d_filme.gd -- --cam=perto`.

## Entrada, ida ao centro e passos do árbitro

Com cortes de câmera ligados, entrada, apresentação, intervalo, fim e anúncio são as cenas de [CENAS_DE_TV.md](CENAS_DE_TV.md). O que segue vale para o caminho sem cortes e para o que ele ainda empresta às cenas.

- Tudo o que se vê do corredor até a encarada é gente gravada (Carnegie Mellon): `tools/captura/cenas.py` corta os
  trechos e os junta ao `captura.bin`. A passada sai assentada (cada tornozelo na altura do apoio) e presa (o pé que
  pisa não anda). `Capture.advance` interpola o avanço da bacia entre os quadros: truncado, o pé tremia no chão.
- Ordem da chegada (`RingEntry.solve`): aquece na frente da escada, sobe um pé por degrau, passa a porta ou as cordas,
  vai ao centro, saúda e volta ao canto, onde continua aquecendo até a apresentação.
- A equipe não anda em bloco: `Gait.STYLES` tem uma passada por função e cada um espera com um trecho de `Cena3D.WAITS`.
- Na apresentação (`FightView3D._present`) os dois vão do canto ao centro com a passada gravada, no compasso da
  distância que andam. O pé manda na bacia, nunca o contrário.
- Árbitro: `RefSteps` escolhe primeiro o pé que abre para o lado do movimento, mantém `APART` entre os dois e a bacia é
  a média dos pés (`pelvis`). Perna cruzada é erro de prova.
- Provas: `entrada_passos_probe.gd` (deslize, degraus, vida na espera), `arbitro_passos_probe.gd`, `chegada_probe.gd`.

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

## Arena acesa, telões e imagem da transmissão

- A jaula é a maior fonte de luz da casa. A plateia recebe essa luz pela distância até a plataforma: `spill` em
  `stands_3d.gdshader` (piso), `cage` em `bowl_3d.gdshader` (arquibancada) e `veil` em `arena_shell.gdshader`
  (estrutura). `fine` liga o contraluz de cabeça e ombro, só do nível Alto para cima. O fundo não pode voltar ao preto.
- `Jumbotron3D` pendura os telões na treliça e mostra o sinal que está no ar: copia a textura da própria luta para um
  `SubViewport` 2D pequeno (`FEED`), a cada `EVERY` quadros. A arena não é desenhada duas vezes. O telão do lado da
  câmera sai da frente (`frame`), e o do corredor some na entrada.
- `AppSettings.fight_image` (Opções, Imagem da luta 3D): automática, limpa ou transmissão. `_wants_air` decide na
  automática: limpa enquanto a pessoa controla o lutador, transmissão ao assistir, na reprise e no evento. Muda lente,
  foco, brilho, vinheta e resposta do sensor (`air` em `broadcast_grade.gdshader`).
- `_develop` escreve a exposição (`_env.tonemap_exposure`) a cada quadro: fecha quando a lona enche o quadro visto de
  cima e abre no plano geral da arena.
- O assalto abre com a grua no alto (`_opening`) e o intervalo com a arena inteira por `ARENA_S` segundos.
- Gente em volta da jaula: `ArenaSet.PRESS` e a folha `imprensa.png` (12 pessoas), que sai de
  `tools/corpo3d/assar_imprensa.gd`.
- Torcida: `torcida.png` tem 24 pessoas em 5 poses (a linha 4 é a vaia) e sai de `tools/corpo3d/assar_torcida.gd`. Os
  dois shaders (`stands_3d` e `bowl_3d`) leem a mesma grade em `SHEET`: mudou a folha, mude os dois. `wardrobe` tinge a
  camisa cinza de cada pessoa. Vaia (`_booing`): na punição do árbitro e depois de `BOO_AFTER` segundos sem ação. É só
  imagem, não mexe na luta.
- A borda da sombra é definida por nível em `_build_world` (`directional_soft_shadow_filter_set_quality`). O padrão do
  Godot no celular é a borda dura.
- Fotos iguais para comparar: `tools/arena_fotos.gd` (`--tomadas`, `--sede`, `--ring`, `--imagem`, `--qualidade`, `--vaia`).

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

## Pele, músculo e pano

- A cor de pele da ficha (`r.skin`) vem de retrato de estúdio e é mais viva que pele. `human_skin.gdshader` mistura a
  cor com o próprio cinza (74% a 82%) e garante o azul perto de um terço do vermelho, depois de textura, relevo e
  regiões e antes de tatuagem, pelo, hematoma e sangue. Mexer na saturação é ali, não em `HumanDress.tone`.
- A luz que atravessa a pele (`wrap` em `light()`) tem pouca diferença entre os canais. Com o vermelho muito à frente
  a sombra virava uma faixa laranja. A lona devolve luz fria para cima só nas luzes direcionais
  (`LIGHT_IS_DIRECTIONAL`), então ela cai junto quando os refletores caem.
- Definição: `body_look.x` (de `AthleteAnatomy.definition`, com piso de 0,34 para lutador em `HumanDress.skin`)
  comanda a força do relevo (`relevo_*.png`, R e G), o sulco entre os músculos (B, elevado a `1 + 1,5 × definição`)
  e a sombra da dobra virada para baixo. Gordura alta continua apagando tudo. A forma do corpo vem das medidas da
  ficha (`HumanFit.body`); o piso só mexe na pele.
- Regiões: joelho e cotovelo (`worn`) mais escuros e foscos; esforço (`wet.x` e `expression.w`) avermelha rosto,
  pescoço, ombros e alto do peito, mais em pele clara; o brilho (`rough`) varia em manchas e cai na testa, no nariz,
  no ombro e no peito.
- Calção: `folds` é a ondulação larga, que também empurra a malha; `creases` são os vincos finos, que entram na cor
  ponto a ponto e só 3% no relevo. Como relevo forte eles quebravam em blocos, porque a inclinação sai da derivada
  da tela (`dFdx`). A crista é arredondada (`1 - x²`); com ponta em bico a luz fazia degraus.
- Cabelo e barba: de longe (`close_k` baixo) o ruído fio a fio não decide o corte, senão a borda chuvisca.
- Joelho: `FightView3D.BUCKLE`, `BUCKLE_FROM` e `BUCKLE_MAX` descem a bacia e tudo acima dela pelo tamanho do tranco
  do tronco (`HitInertia.trunk`, três eixos). A perna dobra sozinha porque o pé não sai do lugar.
- Para ver: `tools/luta3d_filme.gd --cam=busto` (peito para cima) e `--cam=inteiro` (os dois de perto), com
  `--div=F57` ou `M120`; `tools/human_sheet.gd` mostra os corpos parados, mas com outra luz.

## Gestos entre os golpes

- `guard_play.gd` decide o que cada um faz quando ninguém bate: jab que não sai, mão tateando, direto ameaçado, troca
  de nível, cabeça fora da linha, ombro. `TASTE` dá o peso por escola. A agenda sai do relógio do atleta (`rhythm`),
  sem sorteio, e a finta do motor (`finta`) manda na frente dela. O outro responde com `REAGE`, `LAG` depois.
- O gesto altera a pose e os pés que `capture_layer.gd` já grava em `Capture.tape`, então a reprise sai igual.
- `FightStage2D._close_in` fecha a distância do clinch antes de a dupla andar para a grade. Sem isso os dois iam para
  o mesmo lado na mesma velocidade e a pegada ficava a um braço de distância.
- `_lock_stuffed` cuida da pegada de cintura que não derruba. Toda queda que falha precisa prender as mãos no outro
  (`_ik`); só com ângulo os braços ficam esticados no ar.

## Ritmo e vida da luta (depois da 4.21.2)

Pedido do dono: "realismo, ritmo das lutas, fluxo, golpes e animações realistas". Só muda a apresentação: o motor, os resultados e o save não mudam.

- **Velocidade.** `FightStage2D.BLOW_PACE` leva o golpe do MMA em 3D de 82% para 92% do tempo real. A 100% a luva passa do alvo no contato (`strike_contact_3d_probe`). 2D e boxe ficam em 82%.
- **Troca.** `_trades()`: a resposta do outro sai com a mão do primeiro ainda voltando (`TRADE_HAND`, `TRADE_KICK`).
- **Entra e sai.** `_advance_dart()`: nos vazios um dos dois avança num passo com ameaça e o outro cede. `cue.dart` avisa a `guard_play.gd`. Passo maior ou mais frequente reprova o `quadril_probe`.
- **Base.** Peso entre os pés (`Capture.CENTER`) e calcanhar de trás solto (`HEEL`).
- **Soco no corpo.** Desce dobrando o joelho (`FightView3D.LOW_HIP`), com o tronco limitado (`LOW_LEAN`).
- **Chute circular.** `Capture.OVER` soma no contato o giro da bacia e a queda do tronco que faltam na gravação de karatê.
- **Clinch.** `_drive_clinch()`: fora da grade a dupla se empurra em arrancos e gira.
- **Medir.** `tools/luta_viva_probe.gd` grava os pontos em CSV e `tools/luta_viva.py` resume em metros. `tools/luta3d_filme.gd` filma um trecho.

## Câmeras da luta

- `LIVE` guarda cada câmera da luta em pé: lente, altura, quanto a dupla ocupa, ângulo, tempo no ar e tremida da mão.
  `ROTATION` volta sempre ao plano `aberto`. O round abre na `grua`, que termina a descida quando a troca começa.
- `_pick_side` escolhe o lado em cada corte: 0,42 rad de diferença do plano anterior, árbitro fora de cima dos dois e
  rostos virados para a lente. `_pair_yaw` acompanha devagar o giro da dupla.
- Só se corta com a fila de golpes vazia, com até 4 s de atraso. No clinch de mais de 1,5 s entra a `pegada`, da coxa
  para cima, que abre sozinha quando alguém solta ou derruba.
- Na queda a câmera segue do mesmo ângulo (`_live_yaw`) e corre junto (`rush`).
- `fight_light_probe` cobra a dupla inteira no quadro e a altura mínima dela durante a troca.
- Planos novos da transmissão: o `ombro` (de trás de um dos dois) e o de canto, que gira até onde os corpos ainda
  aparecem separados (`_clear_arc`). Colados, o `ombro` vira plano aberto. `_tallness` aperta o quadro no celular em pé.
- `festa`: separados os dois, a câmera corta para quem venceu correndo e volta para o árbitro no caído.
- Na grade a câmera filma através da tela (`pressed`). O arame perto da lente sai de foco em `cage_focus.gdshader`.
- Imagem: `broadcast_grade.gdshader` faz nitidez, contraste de meio-tom, sombra fria e luz quente. A torcida
  (`bowl_3d.gdshader`) recebe `soft` pela distância da câmera, luz da jaula nas primeiras filas e flash na reação forte.

## O fim da luta

- `_stop_time()` é o instante em que o árbitro separa, contado do golpe final. Tudo o mais sai dele: a corrida
  (`_ref_leaves`, `REF_SPRINT`), a mão no ombro de quem bate, o braço no alto, o joelho ao lado do caído e o começo da
  comemoração. No nocaute técnico em pé ele abraça quem perdeu, e as pernas cedem (`_knees_give`).
- Golpes depois do apagão: o motor manda `follow` (0 a 4). `POUNCE_LEAD` é a chegada e `POUNCE_STEP` cada golpe.
- `_runs_off` tira quem venceu do lugar e o leva até perto da grade em `RUN_OFF` segundos. O frio sai andando e o
  humilde se ajoelha. A transmissão fica `LIVE_AFTER` segundos ao vivo antes do replay.
- Acima de uns 3 U/s o passo de luta não acompanha e o pé desliza. `Rig2D.run_feet` usa o ciclo de corrida.
- `tools/parada_probe.gd` mede a chegada do árbitro, a velocidade, a distância e o trabalho na grade. Para ver:
  `fight_strip.gd -- --3d --case=ko_segue --festa=guerra`, `ko_segue_cara`, `ko_saida` e `tkope`.

## Trabalho na grade

- Clinch: `_pin_to_wall` deixa quem está preso em pé, de costas na tela, e cola o peito do outro (`PIN_GAP`).
- Chão: as fichas com `wall` em `mat_positions.gd` contam que a tela está em `X = WALL`. `_at_wall` diz se a dupla
  está perto dela e `_choose` prefere essas posturas ali. Fora da grade elas nunca são usadas.
- Filmes: `--case=parede` e `--case=chao_grade`.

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

- Fora do alcance as mãos descem um pouco (`loose` em `Capture.arm`, faixa em `RELAX`) e sobem quando a distância fecha.
  A medida veio de 2h45 de transmissão: punho a 0,39 de tronco abaixo do ombro no UFC, 0,03 antes e 0,18 agora.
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
- `lean` em `STYLES` e `OWN` soma aos 5 graus de `PLUMB`, e `HUNCH` curva mais 6 graus só enquanto ninguém bate: a inclinação de quem foi gravado é tirada antes.

## Um corpo não atravessa o outro

- Em pé, no clinch e na queda: `apart_3d.gd`, chamado por `FightView3D._part_bodies` depois que os dois têm a pose do
  quadro. Mede o volume na malha do próprio atleta, afasta os troncos e dobra braço e perna pela junta. `FLOOR` impede que
  o joelho de apoio afunde na lona e `EASE` limita a velocidade da correção.
- No chão: `solid_bodies_3d.gd`, chamado por `mat_3d.gd` depois do freio de movimento. Cada corpo são 20 cápsulas
  (`CAPS`, `GIRTH`). Nas costas, `choke` deixa o antebraço fechar no pescoço, `grab` prende a mão de quem se defende no
  braço do rival (`_regrip`) e `HUG` mantém o peito colado.
- A correção em pé depende dos quadros anteriores, por isso vai na fita da reprise (índice 7) e `Apart.play` a repete.
  A mão que deita na pele do rival também vai (`touch`, dois pontos no fim do lugar no chão).
- Prova: `corpos_probe.gd`. `TETO` é o pior caso aceito em centímetros, `--sem` mostra a luta sem a separação.
- Medido com M77, sem e com: golpe 11,7 e 4,4; clinch 13,1 e 5,0; queda 13,4 e 6,9; finalização 12,3 e 8,8.
- Custo por quadro em computador: de 1 a 5 ms a mais, conforme o lance. Não foi medido em celular.

## A pose fica inteira (a partir da 4.31)

`steady_3d.gd` é o último passo da pose de cada atleta. `FightView3D._steady_bodies` chama depois de `_pose_fighter` e
antes de `_part_bodies`, porque a separação dos corpos conserva o comprimento que os ossos tiverem. Ele lê os 17 pontos
do corpo (`Steady.points`, os mesmos de `loose_body_3d.gd`), acerta e veste a malha de novo. Não muda a pose do palco
nem o resultado da luta.

O que ele faz, na ordem:

1. **Salto de um quadro.** Bacia, pescoço, punhos e tornozelos têm velocidade máxima (`SPEED`, em cabeças por segundo).
   O que passa disso vira uma diferença que some em `FADE` segundos, em vez de teleporte. No contato do golpe o punho e
   o tornozelo não cedem: a luva chega onde o motor mandou.
2. **Estalo da bacia e do peito.** O giro tem teto (`TURN_PELVIS`, `TURN_CHEST`). Meia volta de verdade (`FLIP`) passa
   inteira, porque é troca de base.
3. **Cintura.** Em pé, peito e bacia torcem até `TWIST` graus. O excesso é dividido entre os dois.
4. **Perna de apoio curta.** Antes de o pé sair de onde pisou, o calcanhar sobe (`HEEL`), a bacia chega perto (`SINK`)
   e só então a perna cede (`PLANTED`).
5. **Ossos.** Braço e perna voltam ao comprimento do atleta, com folga `STRETCH`. O membro que bate ganha `REACH` para
   alcançar, nunca para encolher. Cotovelo e joelho giram em volta do membro com velocidade máxima (`POLE`).
6. **Joelho ao contrário.** A frente da coxa sai do eixo dos quadris. Canela que dobra para ela volta para trás.
7. **Pé.** Não vira além de `ANKLE_TWIST` em volta da canela, nem além de `HIP_TWIST` da frente da bacia em pé, nem
   passa da linha da canela (`PLANTAR`). Com a ponta na lona ele gira livre, que é o pivô do soco.
8. **Lona.** Mão, cotovelo, joelho e ponta do pé não entram nela. Joelho e cotovelo descansam a `REST` da lona. A
   ponta do pé que ia para baixo pousa para o lado em que já apontava.

A correção depende dos quadros anteriores, então vai na fita da reprise (índice 8). `Steady.play` a repete,
`Steady.between` a mistura na câmera lenta e `Steady.turned` a espelha. Sem isso a reprise mostra a pose crua.

`CAGEPULSE_SEM_FIRMAR=1` no ambiente desliga o passo, para comparar.

Um defeito antigo saiu junto: na reprise espelhada, `Capture.turned` virava os pés gravados dentro da própria lista do
quadro guardado. Cada vez que o mesmo quadro voltava à tela, na câmera lenta, os pés viravam de novo e as pernas
alternavam de lado a cada quadro. Agora a lista é copiada antes.

### Passo da guarda

`footwork_3d.gd` dava o passo curto (`_shuffle`) com o pé a 2 cm da lona, e o olho lia como pé escorregando. Agora o
pé sobe de 4 a 9 cm (`STEP_RISE`), sai e pousa de uma vez, e o calcanhar levanta antes da ponta (`lift`, usado em
`capture_layer.gd` com `STEP_HEEL`).

Na 4.43 mudou a hora do passo, não o desenho dele. O dono viu "pernas tremendo" nos vídeos de luta em pé, e a sonda
`tools/pernas_tremor_probe.gd` mostrou a causa: na guarda cada atleta dava de 2,7 a 3,9 passos por segundo, com o
pé um décimo de segundo no ar, porque o passo saía assim que o pé ficava 0,106 a 0,152 perna fora da base e durava
de 0,146 a 0,253 s. Agora o corpo balança mais em cima dos pés antes de pedir passo (`STEP_OPEN`, 0,20 a 0,24 perna,
e mais largo quando anda depressa), o voo dura de 0,26 a 0,36 s (`STEP_TIME`), o pé assenta 0,14 s antes de outro
sair (`STEP_REST`; só um desvio acima de `STEP_URGENT` fura a pausa) e pousa até meia perna à frente do corpo que
anda (`STEP_AHEAD`). Em quatro lutas: de 2,7 a 3,9 passos por segundo para 1,7 a 2,5; pé no ar de 0,10 a 0,14 s
para 0,18 a 0,22 s; passos de até 7 quadros de 36% a 76% para 5% a 30%; pé apoiado que escorrega de 8% a 12% para
6% a 8% dos quadros. Os passinhos que sobram são da finta e do balanço, quando o desenho do palco tem as pernas. Sobra também um vai e
volta de 1 a 2 cm no joelho, de 0,5 a 1,1 vez por segundo, quase sempre na perna de apoio enquanto o outro pé está
no ar (`--tremidas` na sonda); a origem não foi achada.
O ritmo da guarda de cada atleta (`style.speed`) também foi contido no `OwnStyle.pace`: valia de 0,72 a 1,35 e
agora de 0,86 a 1,14, porque ele acelera a passada gravada.

### Prova

`tools/defeitos_probe.gd` roda lutas inteiras do motor na vista 3D e conta, por minuto e por situação: salto, joelho ao
contrário, pé contrário, pé para trás da bacia, quadril quebrado, estalo da bacia, osso esticado e ponto dentro da
lona. Também mede quanto o pé apoiado escorrega. `--sem` roda sem o passo. `--olho=de:ate:quem` mostra quadro a quadro.
`tools/pes_probe.gd` separa o escorregão por tipo de lance. Troca de cena, de tomada da reprise e corte de câmera não
contam como salto.

`tools/luta3d_filme.gd` agora atravessa o fim do round e o intervalo.

Medido em quatro lutas inteiras (boxe x muay thai, wrestling x karatê, jiu-jítsu x kickboxing, judô x boxe), por minuto,
sem e com o passo:

| Defeito | Sem | Com |
| --- | --- | --- |
| Salto de um quadro | 5,5 | 1,9 |
| Joelho ao contrário | 3,7 | 3,3 |
| Pé virado além do tornozelo | 675 | 5,4 |
| Pé para trás da bacia, em pé | 5,0 | 0,4 |
| Quadril quebrado | 2,4 | 0,1 |
| Estalo da bacia | 5,4 | 0,3 |
| Osso esticado ou encolhido | 116 | 0,8 |
| Ponto dentro da lona | 0,7 | 0,2 |

São 52 minutos de luta. O pé apoiado que escorrega (mais de 1,5 cabeça por segundo com a ponta na lona) estava em 24% dos
quadros em pé com o passo antigo e ficou em 14% (boxe x muay thai, 150 s). As lutas levaram o mesmo tempo de máquina
com e sem o passo, dentro do ruído da medida. Não foi medido em celular.

O que ficou:

- **Joelho ao contrário nas quedas**: saiu na versão seguinte. Em `Apart._straight` o joelho é dobradiça
  (`KNEE_OVER`): empurrada pelo corpo do outro, a canela estica até a linha da coxa e para ali. Em quatro lutas
  inteiras foi de 3,3 para 0,5 por minuto, com `corpos_probe.gd` passando. Junto da grade a perna fica como estava
  (`Fighter3.wall`): esticada, o pé atravessava a tela.
- **Pé virado durante a queda** (de 20 a 80 quadros por luta): com a perna no ar e presa pelo outro, a pose do lance
  já vem com o pé torcido em volta da canela.
- **Cotoveladas e joelhadas do clinch**: num quadro do golpe o cotovelo ou o joelho andava de 30 a 40 cm (cerca de 24
  vezes numa luta de muay thai). Vem da pose do lance: com `CAGEPULSE_SEM_FIRMAR=1` o salto é o mesmo, e a separação
  dos corpos muda menos de 8 cm por quadro (`EASE`). Na 4.40 a dobra do braço da cotovelada passou a acompanhar o
  caminho inteiro do golpe (`Motion.arm`, `folded`): o pico caiu de 35 para 21 cm e os saltos, de 24 para 18 por luta.
  O que sobra é do começo e do fim do lance, quando o braço troca da pegada para o golpe e volta.
- **Joelhada na cabeça e na coxa em pé**: fica a uns 10 cm do alvo (um caso de cada em 52 minutos). A coxa não alcança;
  o quadril teria de entrar junto.
- De joelhos, o tornozelo fica rente à lona e o pé passa um pouco da linha da canela.

## A cotovelada encosta no alvo

Medido com `tools/impacto_luta_probe.gd` em quatro lutas inteiras (237 golpes em pé que acertaram): soco e chute chegam
com a ponta de 0 a 4 cm dentro do alvo e nenhum acerta no ar. A cotovelada na cabeça ficava a 3 cm na mediana e a 14 cm
no pior décimo, com 30% delas a mais de 6 cm do rosto. `StrikeContact.prepare` só tratava braço (`a`), perna (`l`) e
joelho (`k`); o cotovelo (`e`) ficava só com o desenho do palco, que aponta o cotovelo para a cabeça até onde o braço de
cima alcança.

- `StrikeContact.prepare` aceita `e` no golpe que entra limpo. Na guarda e no vento a cotovelada segue como era.
- `StrikeContact._elbow_step` (chamado por `lunge`): o tronco entra até `ELBOW_LEAN` para o braço de cima alcançar,
  também fora da gravação.
- `StrikeContact.elbow`: a ponta do cotovelo (`ELBOW_TIP`) termina na superfície do alvo, pelo lado de onde vinha. O
  ombro cede até 0,149 de cabeça e o antebraço acompanha dobrado, do mesmo tamanho. Depois da batida solta, como o soco.

Depois: mediana de 0 cm, pior décimo a 1 cm, nenhuma no ar.

## A meia-volta de quem vence

No nocaute em pé o palco vira o vencedor de frente para trás (`Rig2D.dir` troca de sinal) num quadro só. Na vista 3D o
corpo girava 178° de uma vez: os punhos andavam 82 cm e um joelho 64 cm naquele quadro, ao vivo e nas três tomadas da
reprise. Na câmera lenta a reprise ainda misturava a pose de antes com a de depois, e os braços encolhiam até 29%.

- `Steady.settle`: quando o sinal de `dir` troca com o atleta de pé, a pose nova vale, mas aparece girada de volta e
  desfaz o giro em `TURN_S` (0,45 s), em torno do eixo de pé que passa pela bacia. O que o passo guardava do quadro
  anterior gira junto (`_turned_state`) e cada ponto segue de onde estava (`swapped`), porque na virada os braços e
  as pernas trocam de lado. No quadro da virada nenhum ponto anda mais de 5 cm.
- A cabeça acompanha o peito quando ele gira mais de 15 a 40 graus em relação à pose do lance (`Steady._apply`).
- Na fita da reprise a meia-volta vai como ângulo (índice `COUNT + 4`), aplicada por último em `Steady.play`. Somada
  ponto a ponto, qualquer diferença entre a pose da reprise e a da luta esticava os antebraços.
- `FightStage2D` (reprise): entre dois quadros em que o atleta virou, a fita de captura dele não se mistura.

Medido na luta s25 (jiu-jitsu x kickboxing, nocaute técnico em pé): ao vivo, de 1 salto e 1 estalo de bacia para
nenhum; na reprise, osso esticado de 40 para 21 quadros, saltos de 5 para 2 e estalos de 9 para 6. O que sobra na
reprise é da troca de tomada.

## A reprise confere a fita

A correção do `Steady` vai gravada na fita como diferença, ponto a ponto, sobre a pose da luta. Na reprise a pose é
refeita a partir do quadro guardado, e nem sempre sai igual: no corpo que cai no nocaute (pose solta, tombo, câmera
lenta entre dois quadros) ela difere em até 80 cm no cotovelo. Somar a diferença gravada a uma pose que já vinha sã
esticava o antebraço até o dobro e punha o cotovelo 13 cm dentro da lona.

`Steady.play` agora confere o resultado antes de usá-lo: se braço, antebraço, coxa ou canela saem da faixa
`[1 - STRETCH - PLAY_SLACK, 1 + REACH + PLAY_SLACK]` do tamanho do atleta, ou se cotovelo, punho, joelho ou tornozelo
ficam mais de `PLAY_SUNK` abaixo da lona, a fita daquele quadro é descartada e a vista cai no `Steady.settle` sem
estado sobre a pose da própria reprise (o mesmo caminho de uma fita antiga).

Medido com `defeitos_probe.gd --semente=11 --pares=boxe:muay_thai` (nocaute aos 10,9 min, três tomadas de reprise):
osso esticado na reprise de 302 para 23 quadros, ponto dentro da lona de 106 para 2. O que sobra fica entre 12% e 15%.
O pé de quem cai continua torcido na reprise (372 quadros): a pose solta do tombo já vem assim, ao vivo também.

Na mesma leva, a folga `REACH` do membro que bate passou a valer só para o soco (parte `"a"`). Com a dobra nova da
cotovelada (4.40), a folga deixava o antebraço 17% mais comprido por alguns quadros no clinch: de 7 quadros para 0.

