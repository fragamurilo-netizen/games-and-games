# Animação, rosto e física do corpo

Relatório das seções 4, 5 e 11 do programa de transformação do Podium.

## O que mudou no jogo

| Antes | Agora | Onde |
|---|---|---|
| A troca de movimento misturava duas poses | O corpo leva o embalo que tinha e assenta no movimento novo | `scripts/anim/inertia.gd` |
| Correr em campo era um ciclo acelerado | O jogo procura, entre 7.540 quadros captados, o trecho que combina com a velocidade e a curva pedidas (arranque, freada, virada, passo lateral) | `scripts/anim/steps.gd`, `Athlete.drive` |
| Pé de apoio travava e soltava de estalo | Trava onde tocou, solta como mola e o quadril cede quando a perna não alcança | `Athlete._plant` |
| Pancada não mexia no corpo | Tronco, cabeça e braços reagem na direção do golpe | `scripts/anim/flinch.gd`, `Athlete.shove` |
| Queda era uma gravação única | Corpo de 15 pontos cai com peso para o lado do empurrão, protege-se com as mãos e levanta com movimento captado | `scripts/anim/ragdoll.gd`, `Athlete.tumble`, `rise` |
| Todos corriam igual | Traço, porte e semente mudam tronco, ombros, braços e cabeça; o cansaço curva o corpo e pesa a respiração | `scripts/anim/manner.gd` |
| Rosto quase parado | 13 emoções, microexpressões, piscada, olhar em saltos, fala por sílabas, esforço e dor | `scripts/athlete/face_rig.gd` |

Emoções ligadas às provas: gol, ponto de vôlei e de raquete, vitória e derrota na luta agarrada, esforço no
levantamento e nas pegadas, dor em golpe e queda, humor de espera por traço.

## Medidas

Rodar `bash tools/run.sh tranco_test --ev=fut_m`. Ela joga 40 s com os corpos animados. Tranco é uma mudança de giro
acima do limite entre dois quadros, por atleta e minuto.

| Prova | Trancos antes | Trancos depois |
|---|---|---|
| 100m | 252 | 20 a 29 |
| fut_m | 115 | 77 a 81 |
| basq_m | 382 | 110 a 146 |
| volei_m | 148 | 95 |
| tenis_m | 165 | 127 |
| badminton | 412 | 309 |
| boxe_m | 292 | 184 a 190 |
| rug_m | 213 | 104 a 133 |
| judo_m | 398 | 252 |

Pé de apoio na corrida em linha reta (`slide_test --planta`): no pior caso escorrega 1% da velocidade, como antes.
O deslize medido em campo melhorou no futebol e no vôlei, mas não de forma clara no basquete e no judô.

### Custo

A animação ficou mais cara por atleta: no futebol, de 111 a 127 µs para 135 a 216 µs por quadro, em medidas que
variam bastante nesta máquina. Para compensar, quem está longe ou fora do quadro atualiza a pose em quadros alternados
(`Athlete.tick`). Isso baixou o futebol de 138 para 91 µs, o rúgbi de 146 para 103 e o basquete de 193 para 130. Os
números são de processador; quadros por segundo com placa de vídeo não foram medidos.

## Resultado das provas

As 152 provas terminam sem erro na semente 1. Em 133 o resultado é idêntico ao da base `1b57aba8`. Nas outras 19 ele
muda por causa do corpo novo (`b1149056`): esse commit sozinho dá exatamente os mesmos números que esta branch. O
sorteio da animação (`Athlete.rv`) é separado do sorteio das provas.

## Ferramentas

- `tranco_test`: trancos, deslize do pé, corpo boiando e custo. `LOD=1` mede com a economia de longe ligada.
- `campo_shot`, `queda_shot`, `feel_shot`, `jeito_shot`: tiras de deslocamento, quedas, expressões e jeito de cada um.
- `tools/content/gerar_passos.py` e `gerar_extras.py`: refazem o acervo a partir do CMU.
- `tools/content/gerar_jogo.py`: refaz os gestos de basquete e futebol (`quique`, `guarda`, `lances`, `lances_futebol`). Cada gesto
  traz o instante do contato (`toca`, `solta`) e, nos chutes, o rumo da batida em relação ao corpo.
- `bola_shot`: tira do pé na bola (passe, chute, falta, condução, domínio, corte, pedalada). `--diz=1` escreve as distâncias sem tela.
- `lance_shot`, `gesto_shot`, `jogada_shot`: tiras dos gestos gravados, sozinhos ou dentro da partida.

## Gestos captados em cima da marionete (2.0)

`tools/content/gerar_gestos.py` transforma um trecho do acervo CMU em quadros-chave da marionete e grava em
`assets/animacoes/gestos.json`; `Gestos.keys("cortada")` devolve o gesto no mesmo formato de `Plays` e `Strokes`. Assim o contato
com a bola, o pé preso ao chão, o espelho e a mistura continuam funcionando, e o corpo passa a ter a sequência de uma pessoa: bacia,
tronco, ombro, cotovelo, mão.

| Gesto | De onde | O que é escrito à mão |
|---|---|---|
| Cortada e saque em suspensão | arremessador de beisebol (124_01) | pernas do salto, subida dos braços, altura do contato |
| Arremesso do handebol | 124_01 | pernas do salto |
| Passe do handebol | 143_22, espelhado | passo |
| Dardo | 124_01, corpo inteiro | mão mais alta e mais atrás |
| Guarda e socos do boxe | boxeadores 13_17, 15_13 e 17_10 (`--socos`, em `clipes.bin`) | ritmo, para o contato cair no mesmo instante de antes |

`--cru=FID:ini:fim` desenha a tomada em bonecos em meio segundo, para escolher o trecho sem abrir o jogo.

## Peso, disco e martelo (`scripts/athlete/arremessos.gd`)

Não há captação livre destes gestos, então eles são escritos pela biomecânica. `Arremessos.giro(...)` dá o corpo em cada
instante do deslize ou do giro, com o pé de apoio preso ao chão, e acaba na posição de força, que é o primeiro quadro de
`Arremessos.keys("peso" | "disco" | "martelo")`: bacia, tronco e braço nessa ordem, perna esquerda travada, troca de pés depois da
soltura. A marca não muda: o ponto de saída continua vindo do ritmo. Foto: `gesto_shot --g=peso,disco,martelo --q=0`.

## O que falta

- Gestos ainda de marionete: judô e luta agarrada, bloqueio e manchete do vôlei.
- Os rivais do peso, disco e martelo entram já na soltura, sem o giro.
- Pé acompanhando terreno inclinado, e levantada depois de cair no skate e na escalada.
- Poeira na batida do corpo no chão: `Ragdoll.hit_v` já dá a força.
- Movimento de roupa e cabelo está com a frente de personagens.

## Lesão, cansaço e pressão no corpo (`scripts/anim/condicao.gd`)

`Condicao` lê `a.info["cond"]` (o mesmo dicionário de forma, confiança, experiência, fadiga e lesão) e mexe só na pose,
nunca no resultado da prova.

- **Lesão:** coxa, joelho, tornozelo e panturrilha dão a marcha de quem poupa a perna: o apoio nela dura menos, o tronco cai
  para o lado bom e o balanço encurta. Parado, o peso fica na perna boa. Ombro, punho e costas seguram o braço ou o tronco.
- **Pressão:** `Condicao.momento(peso, decisivo)` sobe na final e no ponto que decide. O mesmo momento encolhe um atleta e
  abre o peito de outro, conforme confiança, experiência e temperamento.
- **Foto:** `RES=700x330 bash tools/run.sh --foto condicao_shot --v=1.4 --quem=bem,coxa,joelho --n=10 --out=/tmp/c.jpg`
  (também `tornozelo`, `ombro`, `nervoso`, `confiante` e `cansado`; `--v=0` mostra parado e `--frente` muda a câmera).
