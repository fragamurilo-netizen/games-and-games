# Futebol de campo 2.5

## Três linhas

Cada técnico mantém a leitura de espaços em `football_lines.gd`. Ela se
renova a cada 0,20 s e quando mudam o portador ou o atleta controlado.

- **Defesa.** O tempo de chegada inclui a velocidade inicial, a freada
  e a aceleração. Quem cerca o portador protege o centro, outro cobre a
  diagonal, o lado oposto encurta e a última linha acompanha infiltrações.
  A marcação individual não reutiliza quem já pressiona ou cobre.
- **Meio.** Um apoio oferece retorno e outro procura o espaço entre as
  linhas. Se o rival concentra gente na ala, a equipe considera inverter.
  O lateral só recebe a ordem de passar com cobertura disponível.
- **Ataque.** O passe leva em conta o risco de corte durante o percurso.
  Para atacar as costas da defesa, o jogador considera o corpo do passador,
  a distância até a linha e o corredor livre. Sem receber, volta. Os dois
  lados leem a posição legal no mesmo quadro, inclusive com o goleiro fora.

O receptor segue o lançamento. A defesa lê a bola em trânsito e usa a
previsão de interceptação. O ritmo solicitado varia com a direção,
o espaço, o desgaste e a necessidade de recuperação. O motor de
movimento continua responsável pela aceleração e frenagem. O portador
mantém a intenção de velocidade separada do fator de dificuldade e da
tradução em botões do robô.

## Escalação e substituições

A tela identifica a função e a responsabilidade de cada vaga nos cinco
desenhos. Ao comparar uma troca, os dois atletas recebem a nota de
`Escalacao.nota` para a mesma função. A ficha mostra o perfil habitual,
o encaixe, o vigor e a diferença dos fundamentos.

Na pausa, use **Comparar banco** sobre o titular para alternar entre os
reservas disponíveis. A ordenação considera a nota na vaga, até 12
pontos de desconto pelo desgaste e 3 pontos para o perfil natural.
Só a confirmação pede a troca. A lista se atualiza antes do pedido
seguinte e sinaliza expulsões, trocas pendentes e quem já saiu.

## Verificação e limites

Com `bash tools/run.sh setores25_test`, as 135 verificações passaram. Nos dois
sentidos de jogo, o cenário de inversão partiu de 5,1 m/s e levou 0,50 s
para mudar o sentido a 60 Hz. O maior passo de velocidade foi 0,176 m/s.
O teste também conferiu a posição legal a 9 m com o goleiro adiantado,
a leitura de cartão vermelho, a ordem das opções do banco e dois
pedidos seguidos de substituição. As 177 verificações de montagem
da partida em `partida_test` também passaram.

Com `bash tools/run.sh football_strategy_test --matches`, repetimos dois
amistosos dos robôs, com duração curta e as mesmas sementes e formações.

| Amistoso | Decisões antes / depois | Chutes antes / depois | Placar depois |
| --- | ---: | ---: | --- |
| Brasil × Egito, 4-3-3 × 5-4-1 | 139 / 117 | 1 / 3 | 1 × 0 |
| França × Espanha, 3-5-2 × 4-2-3-1 | 144 / 182 | 2 / 1 | 0 × 0, pênaltis 5 × 3 |

Nenhuma decisão inválida nas duas versões. A média por decisão do
portador na rodada final foi de 1,17 e 1,18 ms, respectivamente.
Os tempos não incluem o cálculo coletivo e a máquina estava executando
outras verificações. As duas partidas não bastam para estimar o
equilíbrio de todas as seleções ou a frequência média de gols.

## Referências

Os critérios de pressão, cobertura e proteção do centro seguem a
[metodologia de defesa por zona da FIFA](https://www.fifatrainingcentre.com/en/practice/talent-coach-programme/zonal-defending/from-principles-to-practice-using-a-progressive-methodology.php).
As aproximações e a busca de um terceiro jogador foram orientadas pela
[análise do ataque do México](https://www.fifatrainingcentre.com/en/fifa-world-cup-2026/mexico-dominating-the-final-third.php).
A [análise técnica da UEFA](https://www.uefa.com/uefachampionsleague/news/0275-151c0b511a6f-24fc28103a2e-1000--how-madrid-press-for-success/)
descreve a pressão lateral e a inversão para aproveitar o lado livre.
O acesso permitiu consultar os textos e as descrições dos lances.
Os vídeos incorporados não puderam ser reproduzidos. Os tempos,
distâncias e pesos são parâmetros do jogo, sem calibração quadro a
quadro a partir dessas gravações.
