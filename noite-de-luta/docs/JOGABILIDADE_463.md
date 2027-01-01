# Jogabilidade da 4.63: a luta jogada

Frente "Levar a jogabilidade do Cage Pulse ao AAA". Só muda a luta de quem controla o atleta. As lutas entre CPUs e o mundo da carreira continuam iguais: `world_fingerprint` dá `80e692476975884c`, o mesmo valor da 4.62.0.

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
