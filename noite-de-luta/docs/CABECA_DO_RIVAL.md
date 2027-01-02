# A cabeça do rival

Só vale na luta jogada contra a máquina, no MMA e no boxe. As lutas simuladas e assistidas seguem a calibração de
[COMPORTAMENTO_REAL.md](COMPORTAMENTO_REAL.md) e não mudaram. O treino também não usa.

Código em `scripts/systems/rival_mind.gd`, um por lado, guardado em `FightEngine.minds` e lido por `e.mind(i)`.

## O que estava errado

A 4.63 já tinha ritmo (`rival_rhythm.gd`) e memória curta (`direct_rival.gd`), mas essa memória era apagada em todo
clinch, queda e começo de round. Por isso o rival lutava no quinto minuto como no primeiro, e martelar o mesmo golpe
rendia o round inteiro.

## O que ele guarda

- **Como quem joga responde** a cada tipo de golpe: cobre, baixa o cotovelo, esquiva, levanta a canela, recua, devolve ou mergulha.
- **Por onde começa** depois de uma pausa, o que vem em seguida e em que compasso.
- **O que tenta no clinch e no chão**, por cima e por baixo.
- **O que rendeu para ele mesmo** e o que custou um golpe de volta.

As pistas perdem peso com o tempo (`FORGET`) e no intervalo (`BETWEEN`). Uma ou duas não bastam. Quem lê melhor é quem
tem mais QI e sangue-frio na ficha, e o nível do rival multiplica isso. Nada lê o direcional, os botões ou o comando na fila.

## O que ele faz com isso

| Quem joga | O rival |
|---|---|
| Fica fechado | Vai ao corpo, ao meio da guarda e às pernas |
| Recua em linha reta | Entra com dois ou três passos e fecha com chute longo |
| Esquiva sempre | Usa finta e gancho, corpo e chute baixo |
| Levanta a canela | Troca o chute pelas mãos |
| Devolve tudo | Mostra uma mão só e contragolpeia a resposta |
| Abre sempre com o mesmo golpe | Defende melhor esse golpe e tem a resposta que chega antes |
| Ataca no mesmo compasso | Bate um instante antes |
| Entra nas pernas atrás do jab | Não responde por cima do jab, tira o quadril e espera com uppercut ou joelho |
| Por baixo, só tenta levantar | Pesa em cima ou passa a guarda |

Ele também arma iscas (`BAITS`): mostra a mesma entrada duas ou três vezes e depois sai com a que se esconde atrás dela.
Nos últimos segundos de um round parelho aperta o ritmo. Um projeto que não rende é largado por 45 segundos.

Os chutes na perna voltaram à conta do atleta (`RivalRhythm._owes_leg`): quase toda resposta saía com a mão.

## Como a pessoa percebe

A narração diz quando a leitura aparece (`SAYS`) e o canto avisa no intervalo (`FightStudy.READ_TIP`). Variar a abertura,
a defesa e o compasso desfaz a leitura.

Na carreira, o que o rival viu vira `vida.fita` no atleta de quem jogou, só em proporções. O próximo adversário começa a
luta com essa ideia, bem mais fraca do que a vista ao vivo (`TAPE`).

## Medir

```bash
godot --headless --path . --script res://tools/rival_mente_probe.gd -- --n=8             # nove jogadores de teste
godot --headless --path . --script res://tools/rival_mente_probe.gd -- --n=8 --sem       # as mesmas lutas sem a leitura
godot --headless --path . --script res://tools/rival_mente_probe.gd -- --chao --n=12     # por baixo dele
godot --headless --path . --script res://tools/rival_mente_probe.gd -- --teto            # a prova do CI
```

Oito lutas por linha, um round, nível Normal, do segundo 170 ao fim:

| Jogador de teste | Golpes dele que entram por minuto, sem a leitura | Com a leitura |
|---|---|---|
| Só chute baixo | 7,1 | 4,0 |
| Só jab | 6,3 | 3,5 |
| Sempre fechado | 2,9 | 1,7 |
| Sempre checa a perna | 9,2 | 3,5 |
| Só contragolpe | 3,5 | 1,9 |
| Varia abertura, defesa e compasso | 4,8 | 5,5 |

Quem só vai às pernas derrubava em 25 de 133 tentativas e passou a 11 de 114. Quem só tenta levantar saía 4,9 vezes por
minuto debaixo do rival e passou a 2,6; quem mistura as saídas ficou igual (1,9 e 1,7). São amostras pequenas: servem
para o sentido e o tamanho, não para a casa decimal.

Golpe novo nas tabelas precisa existir em `FightEngine.STRIKES`; a prova cobra.
