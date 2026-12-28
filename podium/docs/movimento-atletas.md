# Mudanças de direção, expressões e atletas

## O que mudou

- Em deslocamento livre, `Mover` ganha velocidade angular aos poucos. Quanto mais rápida a corrida, menor o giro da bacia por segundo. A agilidade da ficha participa da conta. Um alvo que cruza a direção oposta não troca o sentido de uma meia-volta em andamento. Ações com contato marcado, saltos e capturas de corpo inteiro mantêm o tempo do esporte.
- Em `Apoios`, o pé em balanço prepara a direção da próxima pisada. A duração do passo cai quando a pessoa gira no lugar. Os controles continuam informando o destino e a orientação ao mesmo `Mover`, inclusive no robô sem animação.
- Na substituição, o posto mantém sua tarefa. O atleta que entra começa sem os apoios, a queda, a preparação de salto ou o embalo de quem saiu.
- Em plano aberto, `FaceRig.distant` conta o tempo das palavras e emoções sem calcular a malha facial. Ao retornar para um close, a câmera já encontra a reação na fase correspondente. Um impacto, uma piscada ou uma fala encerrados longe da câmera deixam de reaparecer na aproximação.
- O acervo de movimentos, o esqueleto de 60 ossos, os alvos das mãos, os clipes técnicos e o sistema de roupas continuam nas implementações existentes. A variação por posição atua na geração dos companheiros e reservas do futebol, futsal e futebol de areia. O ajuste é visual e respeita as juntas e a massa calculada. A troca de posição durante a partida não reconstrói a malha.

## Referências visuais e limites

Em Paris 2024, as referências da [final feminina entre Brasil e Estados Unidos](https://www.ussoccer.com/stories/2024/08/usa-vs-brazil-score-result-goals-stats-highlights-match-recap-paris-olympics-gold-medal-match) e da [final masculina entre França e Espanha](https://www.fff.fr/selection/matchs/3492-france-espagne.html) mostram mangas curtas, calções, meiões e chuteiras de cores variadas dentro de uma mesma equipe. Cabelos presos ou curtos, barbas e faixas individuais já fazem parte da geração de aparência. As paletas nacionais, os moldes e os acessórios do editor foram preservados. Nenhuma foto ou identidade real entrou no jogo.

Os estudos de [jogadores da primeira e segunda divisões italianas](https://pmc.ncbi.nlm.nih.gov/articles/PMC10299074/) e [jogadoras profissionais](https://pmc.ncbi.nlm.nih.gov/articles/PMC13295739/) sustentam diferenças médias de porte entre posições, especialmente no gol. A proporção exata das superfícies é uma escolha de modelagem. Goleiros tendem a ter mais volume nos braços e nas costas, com variação entre pessoas. Futsal e areia são aproximações. A função não determina etnia, aparência facial ou habilidade. Nacionalidade e tom de pele não substituem medidas corporais.

Em Milão-Cortina 2026, as imagens do [slalom masculino](https://sport.sky.it/olimpiadi/2026/02/16/olimpiadi-2026-milano-cortina-sci-slalom-speciale-maschile-diretta) e do [slalom feminino](https://www.lemonde.fr/sport/article/2026/02/18/ski-alpin-aux-jo-2026-mikaela-shiffrin-sacree-sur-le-slalom-met-fin-a-sa-disette-olympique_6667267_3242.html) orientaram as proteções de canela e mão. A placa acompanha o osso da perna e a concha acompanha o punho do bastão. As duas peças são exclusivas de `ski_m` e `ski_f`. A proteção é visual, sem mudar as colisões de baliza. O [estudo com 33 esquiadores de elite](https://pmc.ncbi.nlm.nih.gov/articles/PMC11754246/) mediu quadríceps e posteriores da coxa. A distribuição de carga do esqui recebeu ênfase maior no quadríceps. O snowboard recebeu ajuste menor por aproximação. Os parâmetros artísticos não correspondem a perímetros medidos nem a percentuais de composição corporal.

## Verificação da meia-volta

O teste pede uma virada de quase 180 graus no lugar e faz o alvo oscilar atrás do atleta. O tempo é medido até faltar menos de 0,07 rad para completar a volta. O deslocamento horizontal da ponta do pé considera quadros consecutivos de apoio, inclusive durante a troca de peso.

| Perfil e frequência | Pico antes e depois (rad/s) | Deslize antes e depois (m/s) | Duração final (s) |
| --- | --- | --- | --- |
| M, 30 Hz | 30,76 → 8,21 | 0,344 → 0,014 | 0,467 |
| F, 30 Hz | 31,40 → 8,42 | 0,266 → 0,014 | 0,467 |
| M, 60 Hz | 33,79 → 8,21 | 0,393 → 0,055 | 0,500 |
| F, 60 Hz | 34,58 → 8,42 | 0,311 → 0,047 | 0,500 |
| M, 120 Hz | 35,46 → 8,21 | 0,583 → 0,139 | 0,525 |
| F, 120 Hz | 36,33 → 8,42 | 0,480 → 0,126 | 0,508 |

O ensaio usa dois corpos e um único movimento de marcação. Há deslize residual, maior a 120 Hz. Os valores não representam médias de partidas. Não houve comparação com captura de movimento de uma equipe real.

## Finalização do passe no basquete

Na captura do passe de peito ou alto, o braço agora começa a estender com peso zero no instante em que a bola deixa a mão. A extensão usa a mesma transição de alcance das outras aproximações. Essa correção só é chamada com a bola já em voo.

Para isolar o ajuste, o teste de dez segundos foi repetido com os dois sorteios fixos e o novo giro nas duas execuções. Entre 3,167 e 3,183 s, o passe do atleta 7 passou de cinco variações bruscas nos ossos dos braços para uma. O maior pico desse passe caiu de 55 para 26 rad/s. No trecho todo, o pior pico passou de 55 para 40 rad/s. O deslize médio permaneceu em 0,197 m/s. A amostra é curta e ainda há trancos detectáveis durante a recepção.

## Defesa do flutuante

Na soltura do flutuante, a precisão agora considera o toque de arremesso e a infiltração, a posição da ajuda defensiva e a contestação com os braços. O novo cenário de `basquete_lances_test` fixa o arremessador a 3 m da cesta e desloca o marcador de trás para a frente a 1,1 m de distância. Em `basq_m`, `basq_f` e `b3_m`, a precisão calculada diminuiu a cada etapa, do arremesso livre à marcação por trás, à frontal e por fim à frontal com os braços levantados.

Na primeira rodada, o flutuante masculino de cinco contra cinco acertou 22 vezes em 24 tentativas, acima do teto de 20. A bola passa mais tempo no ar nesse arremesso. O motor agora projeta o desvio de mira por esse tempo adicional em relação ao arremesso padrão. Com os mesmos limites e sorteios, o masculino acertou 15 vezes, o feminino 12 e o masculino de três contra três 16. As 30 verificações passaram, incluindo a relação entre tempo de voo e dispersão. Esses números descrevem uma bateria pequena com jogadas preparadas.

## Como reproduzir

```sh
godot --headless --path . -- --tool=pivot_test
godot --headless --path . -- --tool=face_motion_test
godot --headless --path . -- --tool=proportions_test --contornos
godot --headless --path . -- --tool=weight_transfer_test
godot --headless --path . -- --tool=tranco_test --ev=basq_m --max=10 --sd=1 --quem=1
godot --headless --path . -- --tool=basquete_etapas_test
godot --headless --path . -- --tool=basquete_lances_test
godot --headless --path . -- --tool=tranco_test --ev=fut_m,basq_m,volei_f --max=20 --sd=1
```

O teste de trancos reinicia o sorteio global e o gerador independente dos movimentos em cada prova. Trechos curtos variam conforme os lances simulados. O custo de um quadro sem tela exclui o desenho na GPU.
