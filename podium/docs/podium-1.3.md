# Podium 1.3.0

### Como jogar

Em **Opções → Jogo**, selecione **Torneios de equipes → Grupos + eliminatórias**. A escolha vale nos Jogos e no formato padrão da Prova livre. A opção inicial mantém as chaves curtas. Em qualquer momento da partida, pause e use **Tab** ou o comando indicado para ver a classificação do grupo. Ao terminar, a tela de estatísticas guarda uma página por partida.

**Duração das partidas** é independente. Também dá para jogar as fases de grupos em partidas curtas. Em **Regulamentar**, um minuto no relógio dos coletivos dura 60 segundos de jogo. O basquete usa 24 segundos de posse e 14 no rebote de ataque. O 3x3 usa 12 segundos, termina aos 21 e desempata com dois pontos na prorrogação. Os sets de vôlei de quadra vão a 25 pontos e os de praia a 21. O último set vai a 15. São necessárias três vitórias em sets na quadra e duas na praia. Todos exigem dois pontos de vantagem.

O tênis regulamentar vai até dois sets, com vantagem, diferença de dois games e tie-break aos 6 a 6. O tênis de mesa exige quatro games de 11, o badminton dois de 21 com limite de 30 e o squash três de 11. Os formatos rápidos permanecem disponíveis. A mudança de formato vale ao iniciar a prova. Não há salvamento entre rodadas de um mesmo torneio.

### Estrutura das seleções

Referência para o calendário e o número de vagas da última edição realizada, Paris 2024. Os Jogos Mundiais 2028 continuam fictícios. Os links apontam para os organizadores das competições de referência.

| Prova | Primeira fase | Caminho até as medalhas |
| --- | --- | --- |
| [Futebol masculino](https://www.fifa.com/en/tournaments/olympicgames/paris2024/articles/draw-reaction) | 4 grupos de 4 | Dois de cada grupo nas quartas |
| Futebol feminino, [basquete](https://www.fiba.basketball/en/events/womens-olympic-basketball-tournament-paris-2024/competition-system), [vôlei de quadra](https://it.volleyballworld.com/volleyball/competitions/volleyball-olympic-games-paris-2024/competition/formula) e [rúgbi de sete](https://www.world.rugby/news/938141/rugby-sevens-pools-unveiled-for-olympic-games-paris-2024?lang=en) | 3 grupos de 4 | Dois por grupo e os dois melhores terceiros nas quartas |
| [Handebol](https://www.ihf.info/media-center/news/draw-procedure-paris-2024-olympic-games-revealed), [hóquei](https://www.fih.hockey/static-assets/pdf/paris-2024-hockey-regulations-february-2024-final-revised.pdf?v=1.1) e [polo aquático masculino](https://www.worldaquatics.com/competitions/paris-2024-water-polo-info) | 2 grupos de 6 | Quatro de cada grupo nas quartas |
| [Polo aquático feminino](https://www.worldaquatics.com/news/3899458/paris-2024-olympic-games-draw-completed-for-the-mens-and-womens-water-polo-tournaments-in-doha) | 2 grupos de 5, com uma folga por equipe | Quatro de cada grupo nas quartas |
| [Basquete 3x3](https://www.fiba.basketball/en/news/3x3-basketball-set-to-reach-new-heights-at-paris-2024) | 8 seleções em turno único | Duas vagas diretas na semi. Terceiro enfrenta o sexto e quarto enfrenta o quinto |
| [Vôlei de praia](https://en.volleyballworld.com/beachvolleyball/competitions/beach-volleyball-olympic-games-paris-2024/competition/formula) | 6 grupos de 4 | Doze primeiros e segundos e os dois melhores terceiros nas oitavas. Os outros quatro terceiros disputam duas vagas |

As outras partidas usam uma simulação de placar com semente independente, baseada na força das equipes e na duração escolhida. O jogo adapta o sorteio dos grupos e das chaves. Os critérios de desempate são simplificados. Não há pontos disciplinares, sorteio oficial nem disputa de todas as colocações de consolação. As duas derrotadas na semifinal disputam o bronze. Modalidades ainda sem os novos grupos, como futsal e futebol de areia, mantêm as chaves anteriores.

### O que mudou em campo

- Nas saídas de bola, laterais, escanteios e tiros de meta, os jogadores oferecem opções de passe e abrem espaço para o cobrador. A bola só ganha velocidade na cobrança. No futsal e na praia o goleiro usa as mãos para repor.
- A condução considera atrito, cadência e alcance. O primeiro toque descreve uma curva orientada pelo apoio. O passe leva em conta o movimento de quem recebe e o tempo de viagem. Ao sair para interceptar, o goleiro compara o próprio tempo de chegada ao do atacante.
- Nas entradas, as equipes do vôlei caminham por seu lado da rede. Há um plano do adversário e um passeio da câmera pela escalação. A troca de adversário ocorre sob a vinheta, depois do placar. O replay grava a bola dos coletivos e do vôlei e tem enquadramento específico para defesas.
- Há 24 novas falas em português brasileiro, com legendas. A narração detecta a última passagem real de bastão, o empate e a virada, a chance de quebra, sequências no basquete e novas situações de bola parada.

### Verificação

Em Godot 4.7.2 com Vulkan por software, comparamos a versão 1.2.1 com o novo código. A câmera percorreu nove posições com passo de 1/8 de pixel por superfície, em Alta, a 640 × 360. A métrica é a raiz da média do quadrado da segunda diferença temporal de luminância no quadro inteiro, em escala de 0 a 255. Menor significa menos oscilação nesse percurso.

| Superfície | Anterior | Atual |
| --- | ---: | ---: |
| Campo de futebol | 2,45 | 1,60 |
| Grama próxima | 13,80 | 8,27 |
| Tênis | 2,37 | 1,97 |
| Basquete | 4,35 | 3,77 |

Em 55 quadros de corrida, virada e freada a 60 Hz, o teste de tecido do futebol e basquete teve 464.508 pares de amostras móveis. O número de variações maiores que 2 cm entre quadros, em relação ao molde já animado, passou de 11.457 para 830. A checagem de folgas é local e não exclui toda interseção entre triângulos. A renderização por software também não permite avaliar o desempenho de uma GPU dedicada.

### Reprodução

A partir da pasta do Podium com Godot 4.7.2 instalado, rode os testes de simulação e os dois ensaios gráficos. Os ensaios gráficos exigem Vulkan, tela ou Xvfb e os arquivos já importados.

```bash
bash tools/chk.sh
bash tools/run.sh tournament_test
bash tools/run.sh football_clock_test
bash tools/run.sh football_flow_test
bash tools/run.sh football_read_test
bash tools/run.sh regulation_test
bash tools/run.sh calls_test
bash tools/run.sh lineup_test
bash tools/run.sh muscle_motion_test
TMO=360 bash tools/run.sh play_test --ev=fut_f --dur=0 --grupos --max=2500 --tv --pad
RES=640x360 TMO=300 bash tools/run.sh --foto surface_stability_test
RES=544x304 TMO=300 bash tools/run.sh --foto fabric_motion_test
```
