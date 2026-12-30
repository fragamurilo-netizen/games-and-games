# Podium 2.6

Base: 2.5.0 em `52471e5f` (PR #333), que já trazia a primeira etapa de [Podium 2.0](podium-2.0.md): regras por edição, repescagem, recordes e memória. A 2.6 junta por cima as frentes de confronto, atletas, individuais e arenas. **304 provas de 54 esportes.**

## O que entra
- **Esgrima**: florete e sabre, com prioridade de ataque, luz branca, ponta em linha e a frase de armas narrada. A janela do toque duplo da espada é a da 2.5.
- **Lutas**: greco-romana, com suplê, quadril, cintura e arrastão. Boxe, taekwondo, judô e luta nas categorias de peso de 2028.
- **Tiro esportivo** refeito: respiração, coração, gatilho em dois estágios e vento nos 50 m. Entram carabina três posições, tiro rápido, pistola 25 m e equipes mistas.
- **Duplas** masculinas, femininas e mistas no tênis, no tênis de mesa e no badminton.
- **Atletas**: deslize, giro e soltura de peso, disco e martelo; guarda do boxe na altura do queixo; cortada, saque, handebol e dardo com movimento captado.
- **Atletismo**: 200 m, 400 m, 400 m com barreiras (passadas contadas), 4x400 m masculino, feminino e misto, 4x100 m misto, 1500, 5000 e 10.000 m 3000 m com obstáculos com fosso, marcha atlética com cartões e zona de punição, decatlo e heptatlo com a tabela oficial de pontos. Nas provas longas as voltas do meio aceleram entre uma decisão e outra.
- **Natação**: programa inteiro, dos 50 m de cada nado aos 1500 m livre, 400 m medley e revezamentos com ordem escolhida pelo jogador. Uma física só (`NadoFis`) para jogador e rivais.
- **Ginástica**: argolas, cavalo com alças e barras paralelas.
- **Água**: surfe em bateria com prioridade, remo em dupla e de oito, canoagem K4 e C1; nadador de mar na altura certa da água.
- **Velódromo**: velocidade individual, com 200 m lançados e melhor de três.
- **Levantamento de peso** refeito: puxada pela trajetória da barra, rival que mexe na pedida e quatro categorias de 2028.
- **Hipismo**: desempate contra o relógio nos saltos e adestramento com cinco juízes.
- **Judô**: solo com chave de braço, estrangulamento e virada.
- **Coletivos**: escola de jogo por seleção e banco que muda a marcação conforme o placar e o relógio.
- **Arenas**: quinze céus e dez paisagens de foto, árvores escaneadas, pisos externos com cor de foto, chuva em mais doze esportes, sons próprios de cada esporte e voz dos árbitros. Tudo CC0 ou Apache 2.0, em `CREDITOS.md`.
- **Correções desta etapa**: máscara da esgrima cobre o rosto (medida na cabeça); mascote do vôlei não vira mais um clarão (cor negativa na borda dos triângulos); rivais do remo no tempo certo.

## Escolhas na junção
- Natação: vale a física da frente de individuais; da 2.5 ficaram o balanço do corpo na superfície, a pernada submersa com amplitude e o respiro.
- Futebol de campo continua com `FootballStrategy`; as escolas por seleção valem nos outros coletivos.
- Sedes escolhidas pelo jogador (`Lugares`): Pasadena usa a serra de foto e Innsbruck os Alpes; Long Beach e Tóquio ficam com o relevo e os prédios modelados.
- O arremesso do peso usa `Arremessos`, que liga o giro à soltura. As poses da 2.5 (`shot_keys`) ficaram no código, com o teste delas.
- O comando guardado da 2.5 (`Ctl.Command`) vale para as três armas.

## Conferir
`tournament_test`, `percurso_test`, `recordes_test`, `reading_test`, `roster24_test`, `limb_path_test`.
