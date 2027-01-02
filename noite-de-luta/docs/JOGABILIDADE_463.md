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
