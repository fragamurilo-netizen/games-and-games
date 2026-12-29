# Medições do Claquete

## Versão 1.0.0

Rodei 21 carreiras de até seis anos com o robô, três por combinação. A ordem em cada linha é a das sementes. O retorno divide o valor recebido pelo custo das obras. As falências encerram a medição daquela partida. São resultados do jogo.

| Início e porte | Estreias | Com lucro | Retorno | Falências |
|---|---|---|---|---|
| 1925 US médio | 26 / 33 / 29 | 40% / 45% / 40% | 0,95 / 1,05 / 0,99 | 0 |
| 1950 BR médio | 37 / 9 / 9 | 41% / 11% / 11% | 1,07 / 0,66 / 0,61 | 2 |
| 1974 US médio | 31 / 33 / 20 | 66% / 61% / 40% | 1,58 / 1,47 / 1,06 | 0 |
| 1999 KR médio | 36 / 28 / 33 | 70% / 53% / 70% | 1,33 / 1,17 / 1,32 | 0 |
| 2027 BR independente | 1 / 13 / 2 | 0% / 66% / 50% | 0,89 / 1,28 / 1,03 | 2 |
| 2027 BR médio | 32 / 33 / 39 | 48% / 60% / 50% | 1,14 / 1,22 / 1,20 | 0 |
| 2027 US gigante | 44 / 38 / 40 | 48% / 44% / 22% | 1,25 / 1,21 / 1,01 | 0 |

Em outras duas partidas com perfil de fundador, cada uma com 1.560 semanas, o robô atravessou a última safra histórica no Brasil e começou já na safra simulada nos EUA. Os valores abaixo usam a máquina compartilhada, sem interface. O total de lançamentos e de filmes com lucro muda conforme as estratégias e a semente. Não é um teste de FPS.

| Carreira | Mediana semanal | p95 | Pico | Memória estática | Estreias | Com lucro | Retorno |
|---|---:|---:|---:|---:|---:|---:|---:|
| Brasil médio, 2012 a 2042 | 9,18 ms | 122,67 ms | 886,23 ms | 720,6 MiB | 163 | 88% | 2,17 |
| EUA grande, 2027 a 2057 | 8,02 ms | 128,31 ms | 830,66 ms | 616,1 MiB | 114 | 57% | 1,34 |

O saldo acumulado no teste brasileiro ainda é excessivo em carreiras longas. A mudança na circulação internacional reduziu o retorno agregado de 2,22 para 2,17 nessa partida, embora uma parcela maior das obras tenha recuperado o custo. No teste americano o retorno subiu de 1,17 para 1,34. A distribuição não é a única variável que muda quando o robô escolhe outro plano para o filme.

Na demonstração gráfica com a fundadora Marta Ribeiro e a semente 713, a cópia de O Último Rolo durou 2 min 11 s. A reprise no Brasil vendeu 353 dos 420 lugares previstos em três sessões, com saldo de aproximadamente US$ 170. A prova de regras de diretoria usa outra obra e escala para testar a divisão dos valores com um sócio.

## Medições de referência anteriores à versão 1.0

### Abertura de telas em Claquete

Medidas em milissegundos na máquina de desenvolvimento. Cada célula informa mediana / p95. Foram usados 5 processos por versão e duas reaberturas por processo. No método de posto mais próximo, com 5 e 10 amostras, o p95 coincide com o maior valor observado. A amostra é pequena e o servidor era compartilhado.

| Tela | Abertura | Primeiro quadro anterior | Primeiro quadro atual | Imagens prontas anterior | Imagens prontas atual |
|---|---|---:|---:|---:|---:|
| Elenco | Primeira (n=5) | 500,6 / 659,0 | 527,3 / 566,3 | 5846,6 / 8012,1 | 6030,1 / 6498,3 |
| Elenco | Reabertura (n=10) | 168,6 / 341,8 | 155,1 / 359,5 | 219,2 / 444,4 | 185,5 / 395,0 |
| Gerador de cartazes | Primeira (n=5) | 329,6 / 696,3 | 359,9 / 531,9 | 7032,3 / 8613,6 | 7298,7 / 8287,9 |
| Gerador de cartazes | Reabertura (n=10) | 52,9 / 92,2 | 53,4 / 141,5 | 86,0 / 235,0 | 82,5 / 171,8 |
| Set | Primeira (n=5) | 212,7 / 296,5 | 276,5 / 523,3 | 661,1 / 820,1 | 1170,7 / 1381,1 |
| Set | Reabertura (n=10) | 43,0 / 89,4 | 56,2 / 92,0 | 65,3 / 122,6 | 76,8 / 122,0 |

## Condições da medição

- Godot 4.7.2 stable, OpenGL de compatibilidade, janela de 1280 × 720, Xorg virtual com Mesa 25.0.7 e renderização por CPU no llvmpipe. Áudio no modo Dummy. A máquina reportou AMD EPYC 9V45. Os tempos dependem da carga compartilhada e não estimam o desempenho em uma placa de vídeo dedicada.
- As duas cópias isoladas usam a mesma partida salva no código anterior, com semente 713 e estúdio médio brasileiro no ano de 2012. O teste começa na semana 5, durante a filmagem de um longa de suspense com equipe fictícia. A locação Rio existe nas duas bases. O filme de teste tem o título O Último Rolo e a primeira cena se passa em um bar. É uma carga comum para comparação, sem a introdução jogável.
- Os processos foram executados em série. Inverteu-se a ordem das versões em cada par. Em cada processo houve três voltas na ordem Elenco, Gerador de capas e No set, com retorno ao lote entre as telas. A primeira usa um processo novo com a partida e o lote já carregados. As duas voltas seguintes preservam o cache de texturas da sessão. O teste não limpa o cache de arquivos do sistema operacional.
- A contagem começa antes de chamar a navegação normal da interface. O primeiro quadro termina no primeiro sinal frame_post_draw depois da abertura. Imagens prontas inclui a espera pela fila de texturas de Fabrica, com duas observações consecutivas sem pendências ao fim de quadros desenhados. Esse tempo pode incluir outros desenhos em segundo plano. O teste não pede espera artificial ou captura durante a medição. A tela de elenco usa a lista padrão, até 40 pessoas por vez. Verificou-se a entrega de 24 cartazes com notas em todas as passagens pelo gerador.
- Também se mediu o intervalo síncrono entre entrar em ir() e a devolução do controle pela interface. O registro bruto contém esse tempo e o número de quadros até as texturas estarem prontas. O arquivo bruto contém uma linha para cada medição de tela. Os manifestos locais identificam os arquivos das duas cópias por soma de verificação. A versão atual representa o estado do projeto no início da medição, com o índice de elenco. Alterações posteriores podem mudar os resultados.

| Tela | Montagem anterior, primeira | Montagem atual, primeira | Montagem anterior, reabertura | Montagem atual, reabertura |
|---|---:|---:|---:|---:|
| Elenco | 420,5 / 599,2 | 472,7 / 499,9 | 134,2 / 273,5 | 114,5 / 246,2 |
| Gerador de cartazes | 208,5 / 479,1 | 245,6 / 273,7 | 23,5 / 46,2 | 26,6 / 100,9 |
| Set | 153,8 / 165,2 | 199,8 / 288,7 | 17,8 / 52,5 | 29,3 / 48,0 |

- A versão anterior teve pico de memória residente de 1264.3 MiB e tempo total de processo entre 20.10 s e 24.74 s. O RSS foi registrado por ru_maxrss do processo Godot nas rodadas 4 e 5.
- Na versão anterior, o Godot relatou até 400 instâncias ObjectDB em aberto ao encerrar. O registro ocorreu depois das medições, sem erro de script durante as passagens.
- A versão atual teve pico de memória residente de 1230.7 MiB e tempo total de processo entre 22.98 s e 23.59 s. O RSS foi registrado por ru_maxrss do processo Godot nas rodadas 4 e 5.
- Na versão atual, o Godot relatou até 6 instâncias ObjectDB em aberto ao encerrar. O registro ocorreu depois das medições, sem erro de script durante as passagens.

## Trailer com duração solicitada de 30 segundos

A mesma partida da versão anterior avançou até a pós-produção e foi salva em outro arquivo. Um processo por versão, na mesma resolução. A medição inclui a montagem com a opção fiel, semente 713, e a abertura em tela cheia, pausada para excluir a contagem inicial de dois segundos. Após o sinal de pronto, aguardou-se mais um quadro desenhado. A versão atual prepara apenas o plano do monitor na abertura pausada e carrega o restante ao pressionar Play. Para comparar a preparação completa, o tempo de reprodução inclui a chamada a toca() e a espera pelo restante dos recursos. Na primeira abertura foram reproduzidos três segundos de vídeo e medidos os intervalos entre quadros. Seguiram-se quatro reaberturas com o cache da sessão.

- Versão anterior com 17 cortes e duração de 28.1 s. Primeira abertura até o primeiro quadro em 92.4 ms e até a prévia em 5072.8 ms. Do início até a reprodução completa pronta, 5072.8 ms. Reabertura até a prévia, mediana / p95 de 43.5 / 62.3 ms. Entre 211 quadros do trecho, a mediana / p95 foi de 12.4 / 24.7 ms. Pico de memória residente de 912.0 MiB, com 11.66 s de processo.
- Versão atual com 17 cortes e duração de 28.1 s. Primeira abertura até o primeiro quadro em 44.8 ms e até a prévia em 68.3 ms. Do início até a reprodução completa pronta, 6431.4 ms. Reabertura até a prévia, mediana / p95 de 35.1 / 77.7 ms. Entre 266 quadros do trecho, a mediana / p95 foi de 9.9 / 17.5 ms. Pico de memória residente de 924.4 MiB, com 12.59 s de processo.

## Avanço semanal em partidas longas

Duas partidas automáticas sem interface com a opção de carreira. Cada rodada cobre 1.560 semanas e mede a chamada que avança o tempo, sem incluir as escolhas anteriores do robô. Os tempos em milissegundos e a memória estática do Godot são medidas do servidor compartilhado. Não correspondem ao desempenho da máquina do jogador.

| Início | Estúdio | Mediana | p95 | Máximo | Memória estática | Filmes | Retorno |
|---|---|---:|---:|---:|---:|---:|---:|
| Brasil, 2012 | Médio | 8,30 | 125,44 | 968,96 | 745,7 MiB | 164 | 2,22 |
| EUA, 2027 | Grande | 6,65 | 103,06 | 606,17 | 616,5 MiB | 110 | 1,17 |

Na primeira rodada brasileira, antes de reduzir o custo das consultas, o p95 foi de 427,44 ms. Uma revisão intermediária marcou 167,86 ms e abriu a partida de 2042 em 636 ms. Mudanças econômicas alteraram as decisões do robô, portanto as amostras longas não são trajetórias idênticas.

## Economia em seis anos

O robô sem as opções de fundador jogou três sementes em cada combinação. O retorno de uma rodada divide a soma de receitas pela soma de gastos das obras da amostra. Os resultados abaixo são por partida, na ordem das sementes. O fechamento do estúdio pode interromper a rodada antes dos seis anos. Os números são resultados de simulação.

| Ano | Sede e porte | Filmes lançados | Percentual com lucro | Retorno | Falências |
|---|---|---|---|---|---:|
| 2027 | BR independente | 1 / 13 / 2 | 0% / 66% / 50% | 0,89 / 1,28 / 1,03 | 2 |
| 2027 | BR médio | 32 / 33 / 39 | 48% / 60% / 50% | 1,14 / 1,22 / 1,20 | 0 |
| 1925 | US médio | 26 / 33 / 29 | 40% / 45% / 40% | 0,95 / 1,05 / 0,99 | 0 |
| 1950 | BR médio | 37 / 9 / 9 | 41% / 11% / 11% | 1,07 / 0,66 / 0,61 | 2 |
| 1974 | US médio | 29 / 31 / 11 | 89% / 53% / 27% | 1,53 / 1,30 / 0,82 | 1 |
| 1999 | KR médio | 36 / 28 / 33 | 70% / 53% / 70% | 1,33 / 1,17 / 1,32 | 0 |
| 2027 | US grande | 41 / 38 / 37 | 63% / 34% / 37% | 1,38 / 1,04 / 1,04 | 0 |

Os cenários mais frágeis são o Brasil de 1950 e a produtora brasileira independente em 2027. No outro extremo, o estúdio médio brasileiro bem estabelecido continua excessivamente lucrativo em 30 anos. As 90 observações de telas ficam em [desempenho.csv.txt](desempenho.csv.txt).
