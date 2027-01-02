# Como lutadores de verdade se comportam, por peso e por tipo

Estudo de 01/01/2027, feito sobre a 4.62.0. Serve para o motor, a IA do rival, a animação e o mundo fora da luta
usarem os mesmos números. Os dados vêm do [UFCStats](http://ufcstats.com/statistics/events/completed?page=all), lidos
no [espelho de Greco1899](https://github.com/Greco1899/scrape_ufc_stats): 4.476 lutas de 2018 a 2026 no recorte por
peso e 6.000 de 2014 a 2026 no recorte por tipo, com atletas de quatro lutas ou mais.

## Medir o jogo na mesma régua

```bash
python3 tools/comportamento.py                 # 1.800 lutas em quatro processos, perto de um minuto
python3 tools/comportamento.py --n=300         # o dobro, para diferença pequena
python3 tools/comportamento.py --check         # sai com erro se algum peso passar da folga
```

`tools/comportamento_probe.gd` mede o motor e `tools/comportamento_real.json` guarda o UFC. A tabela mostra jogo e UFC
lado a lado, com `*` no que passou da folga. Antes de mexer em `STYLE_TEMPO`, `ROUND_PACE`, `SIG_POSTURE`, no fôlego ou
no nocaute, rode antes e depois.

## Como o peso muda a luta

| Peso | Min. por luta | Tentados / certos por min | Precisão | Cabeça / corpo / perna (certos) | Distância / clinch / chão (tentados) | Quedas tentadas / certas em 15 min | Controle | Fin. tentadas em 15 min | Knockdowns em 15 min | KO / fin. / decisão |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Mosca | 11,3 | 8,1 / 3,7 | 46% | 63 / 21 / 16 | 89 / 5 / 6 | 4,6 / 1,7 | 19% | 0,56 | 0,31 | 25 / 23 / 52 |
| Galo | 11,7 | 8,7 / 4,0 | 45% | 62 / 21 / 17 | 89 / 6 / 6 | 4,7 / 1,6 | 18% | 0,41 | 0,31 | 28 / 17 / 55 |
| Pena | 11,2 | 9,0 / 4,1 | 46% | 63 / 21 / 16 | 88 / 6 / 6 | 4,0 / 1,5 | 18% | 0,47 | 0,33 | 32 / 16 / 52 |
| Leve | 10,4 | 8,8 / 4,2 | 47% | 63 / 22 / 15 | 87 / 6 / 7 | 4,1 / 1,5 | 19% | 0,41 | 0,35 | 37 / 18 / 45 |
| Meio-médio | 11,2 | 8,3 / 3,9 | 47% | 63 / 20 / 17 | 87 / 7 / 6 | 3,6 / 1,3 | 18% | 0,33 | 0,34 | 35 / 16 / 48 |
| Médio | 10,9 | 8,0 / 3,8 | 48% | 64 / 21 / 15 | 87 / 7 / 7 | 3,8 / 1,4 | 18% | 0,41 | 0,33 | 37 / 19 / 44 |
| Meio-pesado | 9,4 | 7,8 / 3,9 | 50% | 61 / 20 / 18 | 84 / 8 / 8 | 3,3 / 1,1 | 17% | 0,30 | 0,47 | 49 / 16 / 35 |
| Pesado | 9,7 | 7,7 / 3,9 | 50% | 64 / 20 / 16 | 85 / 8 / 8 | 2,8 / 1,1 | 18% | 0,22 | 0,34 | 47 / 13 / 41 |
| Palha fem. | 12,5 | 8,9 / 4,1 | 45% | 61 / 23 / 16 | 86 / 8 / 6 | 3,8 / 1,4 | 21% | 0,40 | 0,12 | 16 / 19 / 65 |
| Mosca fem. | 12,8 | 9,2 / 4,0 | 43% | 62 / 22 / 16 | 88 / 7 / 5 | 3,3 / 1,3 | 20% | 0,41 | 0,09 | 17 / 19 / 64 |
| Galo fem. | 12,7 | 8,0 / 3,7 | 47% | 62 / 22 / 16 | 84 / 8 / 8 | 3,1 / 1,3 | 25% | 0,33 | 0,11 | 19 / 19 / 63 |

O que isso diz para o jogo:

1. **O leve solta mais e erra mais; o pesado solta menos e acerta mais.** A precisão sobe de 45% no galo para 50% no
   pesado. Não é só menos golpe: o golpe do pesado é mais escolhido, e quem defende tem menos perna para sair.
2. **Queda é coisa de categoria leve.** O mosca tenta 4,6 quedas em 15 minutos e o pesado 2,8.
3. **O pesado e o meio-pesado passam mais tempo colados e no chão batendo**: 16% dos golpes saem no clinch ou no chão,
   contra 11% no mosca e no galo.
4. **O meio-pesado é a categoria do nocaute**: 31% das lutas acabam em nocaute já no primeiro round. No pesado, 18% dos
   nocautes saem no primeiro minuto, o dobro das outras.
5. **Mulher não é homem com menos força.** No mosca elas soltam mais golpes que eles (9,2 contra 8,1 por minuto),
   controlam mais no chão (20 a 25% do tempo) e têm um terço dos knockdowns. Quase duas em cada três lutas vão aos juízes.
6. **Chute na perna quase não muda com o peso** (15 a 18% dos certos). Quem muda é o tipo de lutador e o round.

## O que muda de um round para o outro

Lutas que foram aos juízes, por lado:

| | R1 | R2 | R3 | R4 | R5 |
| --- | --- | --- | --- | --- | --- |
| Homens, três rounds: golpes tentados | 38,0 | 42,6 | 43,7 | | |
| Homens, três rounds: perna entre os certos | 23% | 16% | 12% | | |
| Homens, três rounds: quedas tentadas | 1,22 | 1,32 | 1,54 | | |
| Mulheres, três rounds: golpes tentados | 43,5 | 44,5 | 49,2 | | |
| Homens, cinco rounds: golpes tentados | 36,4 | 45,0 | 43,9 | 45,6 | 45,9 |
| Homens, cinco rounds: perna entre os certos | 24% | 19% | 16% | 13% | 11% |
| Homens, cinco rounds: quedas tentadas | 0,95 | 0,96 | 1,20 | 1,19 | 1,48 |

- O primeiro round é de estudo: menos golpe e mais chute na perna. Depois a mão sobe para a cabeça.
- Os primeiros 30 segundos são os mais calmos da luta. Em 6.495 lutas, 1,15% acabam em nocaute ali, contra 1,5% a 2,3% em cada meio
  minuto seguinte do primeiro round.
- **O ritmo não cai em luta de cinco rounds.** Quem chega ao quinto solta mais do que no primeiro.
- Queda cresce até o fim: é a arma de quem quer fechar o round.
- O fim da luta é cedo. Entre as lutas ainda vivas, os homens acabam com 28% no R1, 23% no R2 e 14% no R3.

## Como cada tipo luta

Os tipos são os do jogo (`Archetype`), dados pelas mesmas regras de `tools/repertorio_real.py`. Como as regras usam parte
destes números, leia como retrato do tipo, não como prova de que o tipo existe.

| Tipo | Atletas | Tentados / certos por min | Precisão | Cabeça / corpo / perna (certos) | Distância / clinch / chão (tentados) | Quedas tentadas / certas em 15 min | Controle | Fin. em 15 min | Knockdowns em 15 min | Vence por KO / fin. | Perde por KO |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pressão | 167 | 12,0 / 5,3 | 44% | 63 / 21 / 16 | 91 / 6 / 4 | 1,9 / 0,6 | 10% | 0,23 | 0,39 | 21% / 5% | 14% |
| Contra-atacador | 45 | 6,4 / 3,0 | 47% | 60 / 22 / 18 | 84 / 7 / 9 | 3,6 / 1,4 | 20% | 0,31 | 0,25 | 14% / 5% | 9% |
| Nocauteador | 76 | 7,6 / 3,6 | 48% | 59 / 21 / 20 | 85 / 7 / 8 | 1,9 / 0,7 | 11% | 0,23 | 0,85 | 37% / 4% | 15% |
| Chutador de distância | 26 | 8,8 / 4,3 | 49% | 45 / 29 / 25 | 90 / 6 / 3 | 2,7 / 0,8 | 13% | 0,35 | 0,20 | 11% / 7% | 15% |
| Sprawl and brawl | 27 | 8,6 / 3,9 | 46% | 61 / 23 / 16 | 92 / 6 / 3 | 1,3 / 0,5 | 8% | 0,10 | 0,37 | 19% / 2% | 19% |
| Wrestle-boxer | 50 | 9,3 / 4,2 | 45% | 65 / 19 / 15 | 82 / 9 / 9 | 6,0 / 2,0 | 22% | 0,31 | 0,24 | 17% / 5% | 18% |
| Clinch e grade | 55 | 7,1 / 3,5 | 49% | 59 / 24 / 17 | 72 / 19 / 9 | 4,5 / 1,5 | 25% | 0,32 | 0,18 | 15% / 6% | 15% |
| Pressão no chão | 102 | 6,7 / 3,2 | 48% | 68 / 19 / 12 | 73 / 9 / 17 | 8,7 / 3,4 | 40% | 0,47 | 0,18 | 14% / 15% | 14% |
| Controle por cima | 57 | 7,1 / 3,2 | 45% | 64 / 20 / 17 | 83 / 7 / 10 | 7,0 / 2,8 | 36% | 0,47 | 0,14 | 9% / 13% | 10% |
| Finalizador | 136 | 6,8 / 3,2 | 47% | 67 / 19 / 13 | 81 / 8 / 11 | 5,6 / 2,0 | 28% | 1,28 | 0,23 | 12% / 27% | 16% |
| Brigador | 36 | 9,8 / 4,2 | 43% | 64 / 20 / 16 | 90 / 6 / 4 | 3,1 / 0,9 | 13% | 0,25 | 0,29 | 16% / 9% | 20% |
| Completo | 572 | 7,9 / 3,6 | 46% | 63 / 21 / 16 | 86 / 7 / 7 | 3,2 / 1,1 | 17% | 0,34 | 0,28 | 16% / 7% | 15% |

O jeito de cada um, em uma frase que a IA e a animação conseguem seguir:

- **Pressão**: 12 golpes por minuto e toma 11. Quase não derruba. Vence andando para a frente, não trocando pouco.
- **Contra-atacador**: metade do volume da pressão, a melhor defesa de todas (63% dos golpes evitados) e **queda no
  bolso**: 3,6 tentativas em 15 minutos e 20% de controle. Não é estátua esperando o golpe.
- **Nocauteador**: volume normal, o triplo de knockdowns, e **chuta perna** (20% dos certos) para plantar o alvo.
- **Chutador de distância**: só 45% dos certos vão na cabeça. Corpo 29%, perna 25%.
- **Sprawl and brawl**: 92% do que solta é à distância. Não procura queda nem finalização.
- **Wrestle-boxer**: solta 9,3 por minuto **e** tenta 6 quedas. A mão vem antes da queda.
- **Clinch e grade**: 19% do que solta é no clinch. Mesmo ele passa 72% do trabalho à distância.
- **Pressão no chão**: 17% dos golpes saem no chão, 3,4 quedas certas e 40% do tempo por cima.
- **Controle por cima**: as mesmas quedas, mas bate menos no chão. Em pé, trabalha tanto quanto os outros.
- **Finalizador**: é agarrador, não quem espera de costas. Derruba 2 vezes em 15 minutos, controla 28% do tempo, bate no
  chão (11%) e tenta finalizar 1,3 vez.
- **Brigador**: toma 11 por minuto com a pior defesa (48%) e perde por nocaute 20% das vezes.

### Quando os estilos se cruzam

| Encontro | Golpes tentados por min | Quedas tentadas em 15 min | Controle | Vence |
| --- | --- | --- | --- | --- |
| Trocador contra trocador | 11,4 | 2,3 | 9% | 50% |
| Trocador contra agarrador | 7,1 | 1,3 | 8%, e passa 37% controlado | 40% |
| Agarrador contra trocador | 7,3 | 9,1 | 37% | 60% |
| Agarrador contra agarrador | 6,7 | 6,2 | 24% para cada um | 50% |
| Finalizador contra trocador | 8,0 | 6,8 | 26% | 49% |

O mesmo trocador solta 11 por minuto contra outro trocador e 7 contra um agarrador. **A ameaça de queda é que esfria a
mão dele.** Dois agarradores tentam menos quedas cada um (6 contra 9) e dividem o controle.

## Quando a luta muda de dono

Por round, usando golpes certos, knockdown, queda e controle para dizer quem levou cada um:

- **Quem está ganhando por 2 a 0 no terceiro round derruba.** Tenta 2,0 quedas e controla 33% do round. Quem está perdendo
  por 2 a 0 tenta 0,9, controla 10% e solta menos golpes (8,0 contra 9,0 por minuto), não mais.
- **Quem derrubou volta a derrubar.** Depois de uma queda certa, tenta 2,4 no round seguinte e controla 35% dele. Quem
  tentou e errou ainda insiste (1,6). Quem não tentou continua sem tentar (0,5).
- **Sofrer um knockdown dobra o perigo no round seguinte**: 10,3% são nocauteados nele, contra 5,3%. Mesmo assim o volume
  não cai. Quem derrubou com a mão no round anterior nocauteia 10,3% no seguinte e procura menos queda.
- **Trabalho no corpo anda junto com o fim.** Quem levou mais de 14 golpes no corpo num round é nocauteado em 10% dos
  rounds seguintes, contra 4% de quem levou nenhum ou um. É associação: quem bate muito no corpo também bate muito na cabeça.
- **Idade tira mão e queixo.** Dos 27 aos 30 anos: 8,4 golpes por minuto e 5,8% de rounds em que é nocauteado. Depois dos
  36: 7,6 e 9,3%.

## Como o mesmo atleta muda ao longo da carreira

546 atletas com dez lutas ou mais no UFC, comparados com eles mesmos.

| | Quatro primeiras | Meio | Quatro últimas |
| --- | --- | --- | --- |
| Idade média | 28,2 | 31,4 | 34,5 |
| Golpes tentados por min | 8,3 | 8,8 | 7,9 |
| Golpes levados por min | 3,1 | 3,7 | 4,0 |
| Defesa | 59% | 56% | 52% |
| Controle | 23% | 19% | 17% |
| Vence por nocaute | 23% | 21% | 12% |
| É nocauteado | 8% | 13% | 21% |
| Vence | 67% | 60% | 39% |

- **O jeito de lutar quase não muda. O que some é a defesa e o queixo.** A perna sobe só um ponto e a queda tentada cai de
  4,2 para 3,8 em 15 minutos.
- **Depois de ser nocauteado o atleta se solta menos.** Nas duas lutas seguintes tenta 0,64 golpe a menos por minuto do que
  nas duas anteriores (1.283 casos). Depois de perder por decisão, 0,35 a menos.

### A idade e o queixo

7.568 lutas do UFC de 2010 para cá, com a data de nascimento dos dois. Entre três anos ou mais de diferença:

| Idade do mais velho | até 30 | 31 a 33 | 34 e 35 | 36 e 37 | 38 e 39 | 40 ou mais |
| --- | --- | --- | --- | --- | --- | --- |
| O mais novo vence | 54% | 59% | 60% | 63% | 65% | 66% |

A diferença de força medida pelo cartel (Elo) não explica: ela é quase zero em todas as colunas. O cartel do veterano fala do que ele foi.

Quem perde por nocaute, em 9.698 participações de homens:

| | 0 | 1 | 2 | 3 | 4 | 5 ou mais |
| --- | --- | --- | --- | --- | --- | --- |
| Nocautes já sofridos: perde por nocaute | 9% | 24% | 19% | 34% | 20% | 34% |

| Idade | até 25 | 26 a 28 | 29 a 31 | 32 a 34 | 35 a 37 | 38 ou mais |
| --- | --- | --- | --- | --- | --- | --- |
| Perde por nocaute | 9% | 12% | 15% | 18% | 23% | 27% |

- **Luta nas costas não amolece o queixo; nocaute sofrido e idade, sim.** Com a mesma diferença de força, cada nocaute sofrido multiplica
  por 1,35 a chance de perder por nocaute, e cada cinco anos de idade, por 1,33. Dez lutas a mais, sem cair, dividem por 1,43.

## Como eles andam

Oito finais de MMA do exército dos EUA (Lacerda Cup de 2024, vídeo de domínio público, [DVIDS 919126](https://www.dvidshub.net/video/919126)),
filmadas por duas câmeras fixas. A pose de cada um foi lida quadro a quadro e levada para o plano do chão. São 183 segundos
com os dois em pé, e as duas câmeras concordam. São soldados treinados, não atletas do UFC, e nenhuma fonte confirma o peso
deles: serve para o jeito de andar, não para comparar categorias. Medidas em alturas de atleta (H, perto de 1,78 m).

| O quê | Medida |
| --- | --- |
| Distância entre os dois | mediana 1,0 H; metade do tempo entre 0,7 e 1,3 |
| Quase parado (menos de 0,12 H/s) | 25% a 40% do tempo |
| Rápido (0,5 a 0,9 H/s) | 20% do tempo |
| Arranque (mais de 0,9 H/s) | 3% a 4% do tempo |
| Para onde anda | 56% para o lado, 27% para a frente, 17% para trás |
| Giro em volta do outro | mediana 9 graus por segundo, 10% do tempo acima de 36 |
| Quando um avança | o outro cede de 5% a 30% do avanço |
| Passos | perto de 36 por minuto em cada pé, de 0,24 H |
| Base | pés a 0,26 H, virada 38 graus em relação ao rival, quadril a 42% do pé de trás para o da frente |
| Joelhos | 18 graus na frente, 15 atrás |
| Tronco | quase reto: entre 7 graus para trás e 5 para a frente em metade do tempo |
| Sobe e desce do tronco | 41 por minuto (boxeadores olímpicos: 47, número de Davis e outros citado [neste estudo das finais do Mundial feminino de boxe de 2023](https://www.mdpi.com/2411-5142/10/3/350)) |
| Mãos (0 no ombro, 1 no quadril) | 0,89 longe (mais de 1,1 H), 0,55 perto |

**A guarda desce fora do alcance e sobe quando a distância fecha.** É a diferença mais clara para o jogo, que deixa as mãos
altas o tempo todo.

## Quantos de cada tipo existem

Atletas do UFC com quatro lutas ou mais, em % do peso.

| | Leves (57 a 66) | Médios (70 a 84) | Pesados (93 a 120) | Mulheres |
| --- | --- | --- | --- | --- |
| Completo | 42 | 41 | 44 | 44 |
| Pressão | 12 | 12 | 8 | 20 |
| Finalizador | 13 | 11 | 8 | 5 |
| Pressão com chão | 5 | 8 | 14 | 5 |
| Nocauteador | 4 | 7 | 11 | 0 |
| Controle por cima | 5 | 3 | 1 | 8 |
| Wrestler que boxeia | 6 | 4 | 2 | 1 |
| Clinch e grade | 1 | 4 | 6 | 7 |
| Contragolpe, distância, sprawl, brigador | 12 | 10 | 7 | 10 |

O jogo fica no meio do caminho entre isso e uma divisão igual, para o elenco não virar quase metade de completos.

## O ritmo de uma carreira

Réguas em `tools/ritmo_real.json`. Medir o mundo do jogo: `tools/ritmo_mundo_probe.gd` e `tools/ritmo_mundo.py`.

- **Espera entre lutas**: mediana de 168 dias depois de vencer, 196 depois de perder e 204 depois de ser nocauteado. 11% das
  esperas passam de um ano e só 3% ficam abaixo de 60 dias.
- **Lutas por ano**: 1,7 para quem luta. Quase metade faz uma só, 41% faz duas, 12% faz três.
- **Quem sai do UFC**: 10% depois de uma derrota, 32% depois de duas seguidas, 48% depois de três, 57% depois de quatro.
- **Antes do UFC**: estreia profissional aos 22 anos, dez lutas em cinco anos e a chegada perto dos 28. Um em cada três
  chega invicto.
- **Última luta**: aos 32 anos na mediana, depois de seis lutas no UFC.
- **Ranking**: 78% do top 15 continua lá um ano depois, 63% dois anos depois. O mesmo campeão segue no cinturão em 42% dos
  casos depois de um ano (histórico do ranking oficial de 2018 a 2026, [martj42/ufc_rankings_history](https://github.com/martj42/ufc_rankings_history)).
- **Revanche**: 2,5% das lutas. **Troca de peso** na luta seguinte: 13% depois de perder, 6% depois de vencer.
- **Lutas que mudam antes da noite**: em 2022, 214 dos 725 pares anunciados. 77 lutas aconteceram com um substituto, que venceu 25
  ([auditoria do MMASucka](https://mmasucka.com/2022/12/26/every-ufc-fight-change-and-cancellation-of-2022/)). Lesão responde por 80
  das 214 mudanças.

## Onde a 4.62.0 foge disso

Medido em 3.600 lutas do motor, sem jogador (`tools/comportamento.py`, sementes 11 e 23).

| O quê | Jogo | UFC | Onde olhar |
| --- | --- | --- | --- |
| Golpes tentados por lado no R5 (médio, 84 kg) | 15 | 48 | fôlego: no gongo do R5 sobra 28% do tanque e 4 em cada 10 estão vazios |
| Golpes que saem no chão, homens | 2,5% | 6,6% | `SIG_POSTURE` 0,65: só a montada passa; guarda, meia, lateral e costas nunca contam |
| Golpes que saem no clinch, pesado | 18% | 8% | o clinch cresce com a massa no jogo (8% no mosca) e quase não cresce na vida real |
| Precisão, pesado | 43% | 50% | a precisão do motor não sobe com o peso |
| Finalizações tentadas em 15 min, homens | 0,70 | 0,40 | tenta quase o dobro e acerta metade |
| Meio-pesado: luta que acaba no R1 | 23% | 40% | a mão pesada demora a aparecer |
| Pesado: fim no R3, entre as lutas vivas | 22% | 10% | e sobra para o fim o que devia acabar cedo |
| Finalizador: controle | 8% | 28% | vira lutador de guarda: 0,9 queda em 15 min (real 2,0) e nenhum golpe no chão |
| Contra-atacador: golpes por min | 9,6 | 6,4 | solta mais que o brigador; não usa queda nem chute na perna (9% contra 18%) |
| Nocauteador: perna entre os certos | 8% | 20% | só mira a cabeça |
| Controle por cima: golpes por min | 4,7 | 7,1 | em pé ele some |
| Clinch e grade: golpes no clinch | 44% | 19% | mora no clinch |
| Sprawl and brawl: quedas tentadas em 15 min | 0,5 | 1,3 | ninguém muda de nível fora do estilo |

## O que a 4.63.0 fez com isso

### A luta simulada

Os números novos valem só para a luta sem jogador. `FightEngine._cal(simulada, jogada)` guarda os dois valores lado a lado, e a
luta jogada fica com os da jogabilidade.

- **Cada atleta luta pelo próprio perfil.** `Conduta` (`scripts/systems/conduta.gd`) lê os hábitos de 645 atletas do UFC
  (`data/world/repertorio_real.json`, chave `k`): volume, onde bate, queda, finalização, controle, clinch, chão, ritmo do primeiro e
  do último round, se avança ou recua, e de quanto em quanto tempo luta. Atleta gerado ganha os mesmos hábitos pelo tipo, pelo peso e
  pela cabeça dele. O editor pode trocar qualquer hábito em `vida.conduta`, dentro de `Conduta.LIMITES`.
- **Uma régua para cada elenco.** Atleta de verdade tem a mão medida nas lutas dele, mais forte que a sorteada. Por isso há o fator
  de golpe por peso `REAL_HIT` e o de finalização `REAL_SUB`.
- **Fora da elite a luta acaba mais cedo.** Em 9.983 lutas de outras ligas (Bellator, PFL, ONE, Cage Warriors, KSW, Rizin, LFA, Oktagon),
  36% acabaram em nocaute, 27% em finalização e 36% em decisão. O motor fazia o contrário: no nível 45 dava 19% de nocautes e 70% de
  decisões, porque dano e precisão crescem com o nível. `ROUGH` corrige por nível da dupla. No mundo inventado inteiro, a decisão foi de
  64% para 51%.
- **Quem teme a queda segura o chute na perna também.** Os chutes caem de 71% para 64% das armas de longe depois de uma entrada forte.
- **Luta desigual não vira finalização.** Medindo a força de cada um pelo cartel da época (Elo, 24 mil lutas), a maneira como a luta acaba
  quase não muda com a diferença: no UFC, de 16% a 20% de finalizações entre a luta parelha e a mais desigual. No motor ia de 16% a 27%, e
  passava de 35% nos casos extremos. `MISMATCH` segura isso. Sem ele as finalizações do mundo subiam ano a ano.

- **Os dois se medem antes.** O jogo derrubava demais logo na abertura: 4,5% das lutas tinham queda por golpe no primeiro minuto. `ESTUDO`
  segura o volume e a força no começo do primeiro round e devolve os dois até os 60 segundos. Agora são 3,5%, com 2,2% de nocautes no
  primeiro minuto. No UFC são 3,0%. Ficou um pouco abaixo de propósito: a prova `dano_ritmo` não aceita mais de 4% de quedas ali.

O elenco real, antes e depois, contra o UFC (`tools/comportamento_probe.gd -- --real`, lutas de três e cinco rounds em todos os pesos):

| Elenco real | Homens, 4.62.0 | Homens, agora | UFC | Mulheres, 4.62.0 | Mulheres, agora | UFC |
| --- | --- | --- | --- | --- | --- | --- |
| Nocaute | 51,8% | 36,7% | 35,9% | 20,0% | 16,6% | 17,0% |
| Finalização | 24,6% | 15,8% | 17,1% | 20,6% | 19,2% | 18,8% |
| Decisão | 23,6% | 47,5% | 47,1% | 59,4% | 64,2% | 64,2% |
| Golpes certos por minuto | 3,6 | 3,9 | 4,0 | 3,2 | 3,7 | 3,9 |
| Precisão | 43,3% | 48,3% | 47,0% | 41,6% | 47,1% | 45,0% |
| Golpes na perna | 15,1% | 15,7% | 16,3% | 17,4% | 13,9% | 15,8% |
| Golpes no corpo | 25,3% | 23,2% | 20,8% | 28,1% | 25,5% | 22,8% |
| Golpes que saem no clinch | 11,1% | 4,2% | 6,3% | 12,8% | 9,1% | 7,8% |
| Golpes que saem no chão | 2,1% | 8,1% | 6,6% | 2,6% | 7,6% | 5,9% |
| Quedas tentadas em 15 min | 3,4 | 3,5 | 3,9 | 3,9 | 3,5 | 3,5 |
| Tempo no controle | 16,3% | 20,3% | 18,1% | 21,0% | 21,5% | 21,4% |
| Finalizações tentadas em 15 min | 1,03 | 0,41 | 0,40 | 0,71 | 0,39 | 0,38 |
| Quedas por golpe em 15 min | 0,70 | 0,28 | 0,34 | 0,23 | 0,09 | 0,11 |

Onde ainda não bate: os homens batem menos no clinch e seguram um pouco mais no chão, e homens e mulheres ainda batem dois ou três pontos a
mais no corpo.

### A idade e o queixo

`Ritmo.mods` leva para a noite da luta o que a ficha não mostra. Dos 32 aos 37 a idade passa a cobrar passo, reação e fôlego
(`COM_IDADE`), e cada nocaute sofrido acima do comum tira queixo (`Health.road`). A cotação que o jogador lê (`Combate.odds`) conhece a
idade. O desgaste por luta (`Health.WEAR_FIGHT`) caiu dez vezes: cada luta gastava tanto quanto dez lutas de antes do jogo, e em cinco
anos de mundo os nocautes subiam de 29% para 33%. Carreira antiga volta uma vez para a régua nova (`Health.old_wear`).

Oito anos de mundo, 9.463 lutas, contra o UFC:

| Três anos ou mais de diferença, pela idade do mais velho | até 30 | 31 a 33 | 34 e 35 | 36 e 37 | 38 e 39 | 40 ou mais |
| --- | --- | --- | --- | --- | --- | --- |
| O mais novo vence no UFC | 54% | 59% | 60% | 63% | 65% | 66% |
| No jogo, antes | 55% | 58% | 55% | 53% | 55% | 55% |
| No jogo, agora | 56% | 59% | 62% | 64% | 66% | 68% |

| Homens que perderam por nocaute | UFC | Antes | Agora |
| --- | --- | --- | --- |
| Até 25 anos | 9% | 15% | 14% |
| 38 anos ou mais | 27% | 21% | 31% |
| Nunca tinham caído | 9% | 11% | 10% |
| Já tinham caído cinco vezes ou mais | 34% | 17% | 29% |

### A semana da luta

`SemanaLuta` (`scripts/systems/semana_luta.gd`, textos em `data/world/semana_luta.json`) leva cada luta do anúncio à encarada: redes,
bastidores, treino aberto, coletiva e pesagem. Cada atleta age pela voz e pelo temperamento dele, e o que um diz mexe no outro. O
resultado soma no máximo 12 ao interesse pela luta e 0,6 na cabeça de cada lado. Briga na encarada é rara: 3 em 155 lutas. No
empresário e no presidente a pessoa pede o tom (vender ou manter a calma) e o assistente sugere. Modo atleta usa a mesma regra.

### O que cada atleta decide

`Ritmo` (`scripts/systems/ritmo.gd`) responde a quatro perguntas, e o resto do jogo consulta:

1. **Quando ele quer lutar de novo** (`volta`). Uma parte para por uma temporada (`pausa`) e diz por quê: corpo, contrato, equipe,
   peso, grappling ou um nome grande.
2. **Se aceita o adversário** (`recusa`). Quem tem lugar a perder escolhe mais. A recusa vira notícia e rivalidade.
3. **Se espera um card em casa** (`chamado`). O calendário do ano já se conhece (`Calendar.noite`).
4. **O que o tempo parado tira** (`mods`): nada até 36 semanas, tudo depois de 82.

Ele também pode sair de uma luta marcada (`saidas`): lesão no camp, doença, visto, problema em casa ou a balança. A liga procura um
substituto (`Promotions.replace`), que entra sem camp (`EM_CIMA`), ou a luta cai. Lutas do jogador ficam de fora dessa regra, e no papel
de presidente as baixas são os imprevistos da noite (`FightWeek`).

O casamento das lutas (`Matchmaker._fill_top`), o sim ou não no papel de presidente (`Org.acceptance`) e as sugestões do assistente
(`MatchIdeas`) usam as mesmas respostas. Depois de cada luta ele também pode trocar de categoria (`Development._peso_depois_da_luta`).

Nove anos de UFC do jogo (três mundos de três anos, `tools/ritmo_mundo_probe.gd`) contra o UFC de 2018 a 2026:

| O quê | 4.62.0 | Agora | UFC |
| --- | --- | --- | --- |
| Dias até a próxima luta, depois de vencer (mediana) | 224 | 175 | 168 |
| Dias até a próxima luta, depois de perder | 259 | 217 | 196 |
| Dias até a próxima luta, depois de nocaute sofrido | 259 | 224 | 204 |
| Voltas que demoram mais de um ano | 5,3% | 11,6% | 11,2% |
| Lutas por ano de cada atleta | 1,42 | 1,53 | 1,68 |
| Sai da liga depois de 1, 2, 3 derrotas seguidas | 12%, 48%, 53% | 9%, 30%, 53% | 10%, 32%, 48% |
| Sai da liga depois de 4 e 5 derrotas seguidas | 59%, 74% | 63%, 68% | 57%, 59% |
| Muda de peso na luta seguinte, depois de perder e de vencer | 5,9%, 1,9% | 13,2%, 5,7% | 13,0%, 5,9% |
| Revanche | 4,2% | 2,8% | 2,5% |
| Lutas com um substituto | 3,0% | 14,7% | 15,1% |
| O substituto vence | | 31% | 33% |
| Segue no top 15 um ano depois | 78% | 76% | 78% |
| Mesmo campeão um ano depois | 46% | 47% | 42% |
| Um do top 15 contra alguém de fora | 1% (top 10) | 13,1% | 10,7% |
| Os dois estreando | 31% | 7% | 13% |
| Noites nos Estados Unidos | 42% | 68% | 71% |
| Vence quem volta depois de 365 a 500 dias parado | 52% | 44% | 42% |
| Lutas de cinturão por ano | 24 | 18 | 16 |
| Idade na última luta (mediana) | | 34 | 32 |

Onde ainda não bate: o atleta luta em casa menos do que na vida real no México (27% contra 43%), na Austrália (28% contra 39%), no Canadá
(22% contra 36%) e na França (19% contra 33%), para dois anos mais velho, e estreante contra estreante ficou raro demais.

### A turnê

`Calendar.noite(w, semana)` diz a cidade de cada noite do UFC, com as praças nos meses em que o UFC costuma ir: Londres em março,
Abu Dhabi em julho e outubro, Paris em setembro, Rio em outubro. Sete noites em cada dez ficam nos Estados Unidos e 45% em Las Vegas
(UFC de 2023 a 2026: 71% e 44%). Antes, 42% eram nos Estados Unidos e uma em cada cinco no Brasil.

O caminho para o UFC tem documento próprio: [Contender Series](CONTENDER_SERIES.md). O mapa, a viagem da semana e o que o mundo lembra da
casa estão em [Mundo imersivo](MUNDO_IMERSIVO.md).

### Medir de novo

```bash
godot --headless --path . --script res://tools/ritmo_mundo_probe.gd -- --anos=3 --semente=7 --arq=/tmp/m7.json   # uns 15 minutos
python3 tools/ritmo_mundo.py /tmp/m7.json          # jogo e UFC lado a lado; aceita vários arquivos
godot --headless --path . --script res://tools/atletas_vivos_probe.gd   # hábitos, semana da luta, idade e queixo, meio minuto
```
