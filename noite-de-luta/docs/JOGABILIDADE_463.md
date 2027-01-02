# Jogabilidade da 4.63: a luta jogada

Frente "Levar a jogabilidade do Cage Pulse ao AAA". Só muda a luta de quem controla o atleta. As lutas entre CPUs seguem a calibração da frente dos lutadores reais (`docs/COMPORTAMENTO_REAL.md`): `incident_probe -- --n=40` dá o mesmo resultado, luta por luta, com e sem esta frente.

## O golpe do rival é decidido quando a luva chega

Até a 4.62 o resultado saía na hora em que o rival decidia o golpe, e a tela levava de 150 ms (jab) a 317 ms (chute) para mostrar o contato. Erguer a guarda nesse intervalo não mudava nada, embora a mão ainda estivesse no caminho.

Agora o golpe do rival tem três tempos: o gesto que avisa, o voo e o contato. No voo ele já tem alvo e sorteio, e quem defende ainda muda o resultado. A guarda, a esquiva, a canela e a distância valem como estiverem no contato.

| 96 lutas iguais, defesa no último instante | Entravam sem defender | Entram defendendo |
|---|---|---|
| Gancho, guarda erguida 150 ms antes | 24 | 5 |
| Direto, guarda erguida 160 ms antes | 28 | 5 |
| Direto, esquiva 160 ms antes | 28 | 7 |
| Chute baixo, canela 140 ms antes | 55 | 12 |
| Chute alto, guarda 200 ms antes | 22 | 3 |
| Chute no corpo, guarda baixa 200 ms antes | 47 | 38 |

O contato na tela acontece no mesmo quadro em que o motor decide (mediana e percentil 95 de 0 ms, contra 150 a 317 ms).

### O que dá para fazer com a mão do rival no ar

- Defender, dar passo, arrancar e agarrar o chute passam na hora.
- Uma reta mais rápida do que o que falta do golpe dele chega primeiro e corta o gesto. O jab corta o chute alto em 34 de 96 lutas. Um chute não corta outro chute que já saiu.
- Queda por baixo de um soco na cabeça entra com vantagem. Não existe contra uppercut, joelhada nem golpe no corpo.
- O clinch entra por dentro do gancho, se ainda houver 120 ms.
- O resto espera o contato. As dicas da tela calam nesse tempo.

Quem é tocado no meio do próprio golpe e não cai dele recolhe e arma de novo.

### Onde está

- `scripts/systems/direct_striking.gd`: `TRAVEL` e `flight()` (tempo de voo de cada golpe), `can_stop()` e `beats_to_it()` (quem chega primeiro).
- `scripts/systems/fight_pilot.gd`: `_launch`, `_foretell`, `incoming()`, `_waits()`, `_under()`.
- `scripts/systems/fight_engine.gd`: `_strike` foi dividido em `_aim_at`, `_sheet`, `_odds` e `_foresee`. `_cast` leva o sorteio do voo até o contato. `_beat` virou `_dress` e `_row`.
- `scripts/ui/fight2d/fight_stage_2d.gd`, bloco "Golpe do rival no ar": o palco desenha o gesto com o relógio do motor.
- `scripts/ui/fight2d/combat_motion.gd`: a defesa do jogador continua no corpo dele durante o golpe do outro.

### Contrato para quem desenha

`FightEngine.direct_state()["incoming"]` vem vazio ou com `{id, side, left, total, b}`. `left` é quanto falta para o contato, em segundos, já sem a fração do passo fixo. `b` é a ficha de um lance `golpe`, com a previsão do resultado refeita a cada passo. O lance de verdade chega com `b["flown"] = id`.

Lances que começam ou terminam no chão trazem `from`, `to` (nome próprio da posição, como tartaruga e joelho na barriga) e `top_from`. Depois de uma queda que entrou, de puxar para a guarda ou de ser devolvido à lona, ninguém trabalha no chão antes de 1,25 s.

Prova: `tools/golpe_no_ar_probe.gd` (`-- --parte=motor` e `-- --parte=palco` rodam separadas).

## Boxe no controle

O analógico direito é das mãos (Opções, "Analógico direito": socar ou agarrar). Empurrar solta a reta, o arco solta o gancho e o meio giro de baixo para cima solta o uppercut. No toque valem os mesmos traços. Com a guarda presa, o esquerdo move a cabeça com os pés plantados: a cabeça fica onde o polegar parar, vale menos a cada instante parada e volta sozinha. Empurrar o rival abre meio passo, menos contra a grade.

Prova: `tools/boxe_jogo_probe.gd`.

## Cada um anda com as próprias pernas

- Quem está parado fica parado. Antes a dupla inteira escorregava com o passo do outro: 0,10 m/s para trás, agora 0,01 (só ao levar um golpe).
- A régua da distância vai de -3 (2,26 m) a 2 (0,56 m). De 0 para baixo ninguém alcança ninguém. O round começa em -1,8, com os dois vindo do próprio canto.
- Andar de fora do alcance é mais rápido que medir de perto, com teto de 0,66 m/s. De costas vale 90% disso. Quem recua freia no último meio metro antes da grade.
- Golpe, queda ou agarrão pedido de fora entra com um passo e sai quando alcança. De mais longe que um passo ele sai curto, como sempre. Se o outro recuar no meio, passa no vazio.
- Queda de longe entra menos: até 15 pontos a menos no limite do mergulho.

| `andar_probe --s=10` | Base f81bdc78 | Agora |
|---|---|---|
| Para a frente: agachado, peso fora da base | 7,3% e 10,2% (reprovava) | 2,6% e 4,2% |
| Para trás: agachado, peso fora da base | 3,6% e 8,0% | 1,6% e 4,7% |
| De lado: peso fora da base, sem apoio | 11,9% e 6,0% (reprovava) | 0,8% e 0% |

O palco segue a mesma régua em `_range_gap`, e a saída do canto termina onde o motor espera os dois (`_way_in`). Em `footwork_3d.gd`, com os dois pés longe do corpo sai primeiro o mais fora do lugar: antes o da frente pisava sem parar e quem recuava ficava sentado no ar.

## O rival tem ritmo

`scripts/systems/rival_rhythm.gd` decide em pé: onde ficar, quando entrar, quantos golpes por entrada, quando sair, o que fazer ao ser defendido e como responder a quem entra nele. Ele lê a `Conduta` do atleta (`docs/COMPORTAMENTO_REAL.md`): volume, quedas, clinch, chão, pressão, contra-ataque, o que muda quando está na frente ou atrás nos pontos e o que faz no aperto. Não lê botão.

| Contra um jogador parado | Golpes por minuto | Entradas com 2 ou mais | Distância mediana | Entradas de queda em 15 min |
|---|---|---|---|---|
| Completo | 15,4 | 57% | 1,42 m | 4,5 |
| Pressão | 25,3 | 60% | 1,24 m | 0 |
| Distância | 16,2 | 46% | 1,59 m | 0 |
| Pressão de chão | 13,0 | 53% | 1,07 m | 13,5 |

Antes, perto de 80% das entradas eram de um golpe só.

O nível (`FightEngine.set_level(0..4)`, `scripts/systems/fight_level.gd`) muda o aviso do golpe, a emenda, a pausa, a leitura e o tamanho das séries. Atributo não muda com o nível.

Prova: `tools/rival_ritmo_probe.gd -- --teto`. Martelar o botão não compensa: em 64 lutas, quem martela vence 5 e perde 31 no primeiro round. Quem solta os mesmos golpes dois a dois, na hora certa, vence 10 e perde 12.

## A luta de boxe na mão

`boxing_rules.gd` liga as regras do ringue no mesmo motor (`e.boxe`): só mãos, guarda que muda de altura, clinch que o juiz separa, contagem com volta pelo equilíbrio, três quedas e a papeleta do circuito. `boxing_bout.gd` leva o round jogado para dentro da luta simulada: um round jogado vira registro em `played`, e a partida relida do arquivo dá a mesma luta. A tela é `ui/screens/boxing_fight_screen.gd` com `ui/components/ring_play.gd`.

`BoxingMatch.setup()` aceita, além do que já havia:

| Opção | O que faz |
|---|---|
| `gloves` | 8, 10 ou 12 onças. Muda a força que chega e o quanto corta |
| `home` | 1 se o atleta 0 luta em casa, -1 se é o atleta 1. Pesa só em round parelho |
| `risk` | Quanto a luta aceita de risco: mais alto, mais interrupção |

`halt(lado, "toalha")` no intervalo, ou `halt(lado, "toalha", segundo)` no meio do round que está na tela. `health()` devolve, por atleta, cortes (lado, centímetros, pontos), nariz, mão, olhos, pancada na cabeça e semanas sem contato.

Provas: `boxe_jogo_probe`, `boxe_motor_probe`, `design_shots --runner=boxe_jogado_runner --parte=exibicao|carreira|medico`.

## Esquiva no boxe

Na luta de boxe jogada não há sorteio de esquiva. Cada cabeça tem lugar, velocidade e freio (`boxing_slip.gd`, `Pilot._heads`), e a luva acha o rosto ou passa no vazio pelo quanto a cabeça saiu de onde o outro a viu. Vale para os dois lados. O MMA e as lutas simuladas não passam por aqui (`FightEngine.ducking()`).

| Soco | O que tira do caminho | O que piora |
|---|---|---|
| Jab e direto | Sair para qualquer lado, baixar ou puxar além do alcance | Ficar parado fora do lugar: o braço já vai para lá |
| Gancho | Passar por baixo. Sair no sentido do soco tira a força | Ir ao encontro dele: as velocidades se somam |
| Uppercut | Puxar para trás ou sair do meio | Baixar em cima dele |
| No corpo | Distância | O tronco acompanha menos da metade do que a cabeça anda |

A cabeça leva 0,23 s do meio ao lado. Saída cedo demais é corrigida, tardia leva de raspão. O soco do ringue viaja 1,5 vez mais devagar que o do MMA para caber essa decisão. Quem erra tomba para a frente (`over`), e a mão do lado da saída volta com mais força. Um minuto balançando sem parar custa perto de 5% do fôlego.

Medida, 60 socos do rival por linha, com a distância presa (`esquiva_boxe_probe`):

| Soco | Parado | Saiu cedo | Na hora | Tarde |
|---|---|---|---|---|
| Direto, saída de lado | 30 entram | 27 | 5 | 31 |
| Gancho, por baixo | 29 | 33 | 5 | 29 |
| Uppercut, para trás | 28 | 28 | 4 | 27 |

O rival tem o mesmo corpo e não lê botão. Ele espera o soco que costuma vir depois do anterior, aprende a sequência repetida, reage só ao que já saiu, cai na finta (`sell`) e fica desconfiado depois de ser pego na volta (`wary`). Quem balança sempre no mesmo compasso é lido (`Head.beat`), e quem sai sempre para o mesmo lado recebe o soco que mora lá (`hunt`).

Comandos: L2 e o analógico esquerdo soltam a cabeça, com as mãos livres. R1 e um empurrão dão a saída curta, que volta sozinha. Girar sem soltar leva a cabeça com a guarda no alto. No toque, Guarda e o direcional. Fora da linha o soco volta no rosto, por baixo vai na costela.

Para quem desenha:

- `direct_state().heads`: as duas cabeças em metros de um atleta de 1,78 m a partir da guarda parada. x na direção do outro, y para a esquerda do próprio corpo, z para baixo. Contínuo.
- `direct_state().over`: o tombo atrás do soco que não achou nada, de 0 a 1.
- Lance `golpe`: `def` (`slip`, `roll`, `lean`, `back` ou a mão que parou), `duck` ([x, y, z] da cabeça de quem defende quando a luva chega), `gap` (metros entre a luva e o rosto) e, só no soco de quem joga, `due` (segundos até a luva chegar).
- `motion_cue` leva `heads` e `over` para a reprise.

Provas: `esquiva_boxe_probe`, `boxe_jogo_probe`.

## Feridas

`scripts/systems/fight_wounds.gd` é o rosto e o corpo de um atleta. `fight_hurt.gd` liga esse rosto ao motor (`e.hurt`), só na luta jogada. A simulação do mundo continua com a conta antiga e a impressão não mudou.

O golpe entra com ferramenta, lugar e força. Cotovelo e joelho são estreitos e duros, a luva de 4 onças corta pouco e a de 10 quase nada. A pele abre onde há osso embaixo. O corte guarda lugar, ângulo, tamanho, profundidade, abertura e fluxo. Pancada em cima aprofunda e abre, o sangue seca com o tempo, e o curativo fecha o fluxo, nunca a pele. O inchaço continua subindo depois do golpe.

O que muda na luta:

- Golpe que vem do lado do olho fechado, ou com sangue no olho, é visto mais tarde.
- Nariz quebrado tira o ar, e a boca cheia de sangue também.
- Coxa, panturrilha, costela e antebraço guardam a pancada de cada lado. Por enquanto isso só vai para a imagem: o passo pesado vem do dano de perna que já existia.
- Longe do rival o atleta limpa o olho com a luva (lance `limpa`, 0,60 s).
- O rival procura o corte e o lado cego. Não lê botão: lê o rosto.

| Um golpe limpo num rosto inteiro | Corta |
|---|---|
| Cotovelo em pé | 13,6%, dois terços na sobrancelha |
| Cotovelo no chão | 13,0% |
| Canela | 6,3% |
| Luva de 4 onças | 0,5 a 0,7% |
| Luva de 10 onças | 0,6% |

Lutas inteiras jogadas pelo robô:

| | 56 lutas de MMA | 40 de boxe, 6 rounds |
|---|---|---|
| Atletas com corte | 22% | 15% |
| Nariz sangrando | 27% | 19% |
| Nariz quebrado | 8% | 2 de 80 |
| Lábio aberto | 20% | 28% |
| Olho meio fechado | 14% | 13% |
| Olho fechado | 1% | 1 de 80 |

### Contrato para quem desenha

`rig.harm` existe em toda luta (jogada, assistida, boxe, corner e reprise) e é só leitura. X positivo é a direita do atleta, Y sobe, uma unidade tem perto de 7,5 cm.

- `cut_at[i]` (x, y, ângulo, centímetros; 0 é vaga livre), `cut_now[i]` (profundidade, abertura, fluxo, segundos), `cut_kind[i]` (0 rasgado no osso, 1 fatiado, 2 esfolado), `cut_past[i]` (já escorreu, já secou, recém-limpo, vaselina).
- `swell`, `bruise`, `ripe`, `raw`: lado direito, lado esquerdo e meio. Nos lados: sobrancelha, embaixo do olho, maçã, mandíbula. No meio: testa, nariz, boca, queixo.
- `lids` e `eyes` (direito, esquerdo), `nose`, `nose_past`, `mouth`, `limbs`, `stain`.
- No lance do golpe: `flank` (1 é a direita de quem levou), `spot`, `burst` (0 a 1) e, no chão, `hand`.

Prova: `tools/wounds_probe.gd` (`-- --tabela` mostra as taxas).

### De onde vieram os números

- Cortes do MMA: sobrancelha e pálpebra 43%, em volta do olho 27%, lado direito 53%: [PMC8240847](https://pmc.ncbi.nlm.nih.gov/articles/PMC8240847), [PMC10926996](https://pmc.ncbi.nlm.nih.gov/articles/PMC10926996).
- Lesões por luta e por região: [PMC5315252](https://pmc.ncbi.nlm.nih.gov/articles/PMC5315252), [PMC8010826](https://pmc.ncbi.nlm.nih.gov/articles/PMC8010826), [PMC1724673](https://pmc.ncbi.nlm.nih.gov/articles/PMC1724673) (boxe profissional), [PMC2966561](https://pmc.ncbi.nlm.nih.gov/articles/PMC2966561) (nariz).
- Cortes e cutman: [WBA](https://www.wbaboxing.com/box-medical-articles/the-head-cut-in-boxing), [BASEM](https://basem.co.uk/wp-content/uploads/2024/01/facial-injuries-resource.pdf).

## Médico

`ring_doctor.gd` decide quando o médico olha, `ui/components/doctor_exam.gd` mostra. Ele entra no meio do round (uma vez por round, com o relógio parado) e antes do gongo. Olha o corte, o olho e a cabeça, diz o que viu e acende a lanterna. Quem joga segue a luz com o analógico, e a resposta do atleta atrasa conforme a cabeça dele. Ele libera, avisa ou para pelo que está no rosto: não há sorteio.

O médico do MMA olha com 0,59 de gravidade e o do boxe com 0,50. Em 56 lutas de MMA jogadas, exame em 21% e uma parada.

Prova: `tools/doctor_probe.gd`.

## O minuto do corner

`cutman.gd` é a conta e `ui/components/corner_hands.gd` a tela. Cada ferramenta age onde encosta: o ferro gelado baixa o inchaço e perde o frio, o cotonete segura o corte enquanto a pressão não sai do lugar, a vaselina só pega em pele seca e faz a luva escorregar depois, a água entra no intervalo da respiração. O lugar de cada corte é o do rosto, da testa ao queixo. O cuidado vai para o registro do round.

## Sparring

O treino jogado usa o motor, os comandos e a imagem da luta. `fight_training.gd` fica preso em `FightEngine.spar` e diz o que muda: o peso do golpe, o que o parceiro faz, onde recomeçam e o que vale ponto. Fora do treino `spar` é nulo e nada disso roda.

Para abrir:

```gdscript
const Training := preload("res://scripts/systems/fight_training.gd")
Training.open(atleta, parceiro, {"behavior": "jab", "intensity": 0.4, "rounds": 3, "done": func(resumo): ...})
```

| Opção | Valor | Padrão |
|---|---|---|
| `behavior` | `parado`, `defende`, `jab`, `boxe`, `chutes`, `quedas`, `clinch`, `por_cima`, `por_baixo`, `livre` | `livre` |
| `round_s`, `rounds` | 30 a 600 s, 1 a 12 | 180, 3 |
| `intensity` | 0 a 1. Abaixo de 0,70 ninguém cai nem se corta | 0,5 |
| `level`, `adapt` | nível do parceiro (`fight_level.gd`) e se ele sobe ou desce um ponto no round | 2, falso |
| `goals` | `[{"k": "jab", "n": 20}]`, com as chaves de `GOALS` | nenhuma |
| `start` | `{"st": [fôlego de quem joga, do parceiro]}` | inteiros |
| `gym` | `tier` (0 garagem, 1 academia, 2 centro), `name`, `c1`, `c2`, `wins`, `seed` | academia comum |
| `scenery` | `Callable(raiz: Node3D)` no lugar do salão padrão | `spar_hall.gd` |
| `done` | recebe `report()` uma vez, também quando a pessoa sai no meio (`finished` falso) | |

Os dois entram como cópia. A ficha não muda: quem chama decide o que fazer com o resumo.

O técnico (`spar_coach.gd`) pede um golpe, uma sequência ou uma defesa por vez, olhando a guarda do parceiro, o que está entrando e o que a pessoa ainda não usou. Pedido cumprido vale 300 pontos, e a sequência de cumpridos chega a dobrar. Quem bate recomeça em um segundo. O recorde de cada treino fica em `user://sparring.cfg`.

`vida.fio` (`{golpe: 0 a 1}`, do arsenal do modo atleta) dá até 3 pontos de precisão e 4% de peso ao golpe, só na luta jogada.

O octógono é da casa: `CanvasArt.gyms[NOME] = [cor, cor]` e `_ads` só com esse nome tiram patrocinador, painel, prédio e torcida.

Provas: `sparring_probe`, `design_shots --runner=sparring_runner`.

## Nível do rival

`AppSettings.fight_level`, de 0 (Fácil) a 4 (Lenda), nas opções de luta, na pausa e na folha da luta rápida. Muda aviso, pausa dentro da série, leitura e ritmo. Atributo, dano e fôlego são os do atleta em qualquer nível. O Arcade passou a usar o nível no lugar de mexer nos atributos do rival, e o chefe vem um ponto acima.

## Luta na grade

`scripts/systems/cage_work.gd`, só na luta jogada, com as costas de alguém na tela. Sem sorteio: três números decidem quem sai e quem segura.

- `press`: o peso do peito. Sobe enquanto quem prende empurra para a frente e cai quando ele bate, erra a queda, descansa ou o outro sai de lado.
- `slide`: o quadril de quem está preso fora da linha, ao longo da tela. Anda com o analógico para os lados; quem prende acompanha no mesmo eixo. O rival acompanha com o atraso do nível (`FOLLOW`), então fingir um lado e sair pelo outro funciona.
- `arms`: o braço por dentro (`esgrima`), para um ou para o outro.

Preso, soltar precisa de `margin` acima de `LEAVE` e inverter, acima de `TURN`. O botão acende quando dá. Apertar antes da hora entrega o corpo: o outro cola de novo, e a tela diz o que faltou. Prendendo, "dominar" recoloca o quadril, e a queda pede peso em cima, braço por dentro e o quadril dele na frente. O tempo de controle conta conforme o peso, não por encostar. O estado vai em `direct_state().wall`.

Medido em 16 lutas por jeito, 20 s: parado, ninguém sai e 9 caem; só o braço por dentro tira 3 a 8; braço e passo de lado, 10 a 14, em cerca de 4 s. Prendendo, quem acompanha segura 13 a 15 de 16, e quem encosta e descansa perde a posição em 3 a 5 s. Queda (80 tentativas): 26 cedo, 11 com ele saindo de lado, 38 na hora.

Provas: `grade_jogada_probe`, `clinch_jogado_probe`.
