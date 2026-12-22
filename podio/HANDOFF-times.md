# Notas do thread de esportes coletivos e skate (22/12/2026)

Branch `claude/project-thread-hsdpmn`. Para juntar ao `HANDOFF.md` único. Trabalho encerrado como estava, sem recursos novos na fila.

## O que mudou
- **`core/mover.gd` (compartilhado):** opções novas, desligadas por padrão: `inert` (aceleração, frenagem e limite de curva), inclinação do corpo, passo lateral sem escorregar, `grip_v`, `pace`, `slide`.
- **`sports/team.gd`** (futebol, handebol, hóquei, polo, lacrosse; base de basquete, rúgbi e flag): corrida com peso (menos no polo), bola tocada à frente e quicada com a mão, faltas, barreira, pênaltis, amarelo e vermelho com expulsão, lateral com as mãos, escanteio com área cheia, tabelas.
- **`sports/basket.gd`** (5x5 e 3x3): aro e tabela com colisão real, tempo do arremesso decide curto ou longo, rebote com salto, bloqueio de rebote, corta-luz, falta no arremesso e lance livre.
- **`sports/volley.gd`** (quadra e praia): rodízio, saque com efeito ou flutuante, ataque do fundo, cobertura de bloqueio, bola de graça, bola que quica depois do ponto.
- **`sports/skate.gd`** (rua, park, BMX): tipo de grind pela direção, barra de equilíbrio, manual ligando combos, bônus de switch, truque repetido vale menos, pés presos ao shape.
- **Ferramentas:** `tools/medias.sh "provas" "sementes"` (médias por partida; `DIF=0|2`, `PULA=1` pula o chk) e `tools/aro_test.gd`.

## Pela metade
- Flag: o robô termina quase sempre em 4º (flag_m 4,4,4; flag_f 2,4,4). Já era difícil antes; pode ter piorado.
- Futebol: rivais fracos contra o robô (3,0 a 1,5 e 2,5 a 0,7 gols por jogo), poucos escanteios e laterais.
- Rúgbi masculino fácil (robô 1º nas 3 sementes). Hóquei e polo com poucos chutes.
- Basquete: rivais quase não acertam de três; a câmera aberta não enquadra bem o lance livre.
- Skate: a queda ainda é um escorregão simples. Notas ajustadas só contra o robô, que raramente cai.
- BMX não ganhou equilíbrio nem manual, só as mudanças gerais. O surfe do Pódio não foi mexido.

## Testado (só por robô, no Linux)
- `chk.sh`: 81 scripts, 0 erros.
- 28 provas x 3 sementes na dificuldade padrão: 0 erros, 0 falhas, todas terminam.
- Fácil e difícil: só fut_m, basq_m, volei_m, skate_rua_m e hand_m, 1 semente cada, 0 erros.
- `aro_test` OK (tolerância de 13 pontos; em vários casos cai um pouco menos do que o pedido). `pad_test` certo, com controle simulado. `flow_test --dias=2` certo, 19 provas.
- Fotos vistas: basquete (drible, marcação, lance livre), skate de rua (flip, grind, manual), vôlei de quadra (saque, bloqueio, mergulho, roda).

## Não testado
- Pessoa jogando, controle de verdade, desempenho em placa de vídeo real, exe de Windows.
- Visual depois das mudanças: futebol (faltas, barreira, cartões, escanteio, lateral), handebol, hóquei, polo, lacrosse, rúgbi, flag, vôlei de praia, 3x3, park e BMX. Enterrada e rebote não foram vistos de perto.
- Nenhuma partida foi conferida especificamente com expulsão.
