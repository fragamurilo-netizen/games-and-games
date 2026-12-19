# Progresso — o que já foi feito e o que falta

Checklist vivo do GDD, por marco (cap. 8.2) e por sistema. **Atualizado a cada entrega**:
quem fecha um item marca `[x]` e põe a PR ao lado. `[~]` = começado, ainda não completo.

Última atualização em 19/12/2026.

## Revisão de Costa Verde em 19/12

- [x] Asfalto, concreto e cascalho com materiais PBR. Emendas, retornos, faixas de pedestres, pontes e calçadas têm verificações próprias.
- [~] Fachadas e interiores variam por bairro nas cinco cidades e nas onze vilas. A cobertura visual continua por amostragem.
- [x] Moradores com malha MakeHuman HM08 ajustada à ficha individual. Os 48 perfis da campanha têm quatro retratos ilustrados cada.
- [~] A rotina inclui conversas em grupo e compromissos com a família. Caminhada, corrida e gestos têm testes de transição.
- [x] Quatro níveis gráficos selecionáveis no jogo e persistentes. O celular permite anotações durante a partida.
- [~] A fila de famílias, o grafo de ruas e os veículos trabalham em etapas. Falta medir o jogo renderizado no PC de destino.

## Resumo

| Marco | Situação |
|---|---|
| 0 · Base | feito (PRs 157 e 158) |
| 1 · Fundação técnica | em andamento: mapa contínuo, streaming, interiores, água, clima, física e controle já jogáveis |
| 2 · Corpo e movimento | em andamento: esqueleto de 60 ossos, rosto, mãos, pés, ragdoll que levanta |
| 3 · Vida funda | em andamento: mente, memória curta, conversa, multidão |
| 4 · Porto Aurora e o mapa | em andamento: Costa Verde assada, ruas, trânsito, praia, serviços |
| 5 · Violência | em andamento: armas, ferimentos, socorro no mapa gerado |
| 6 a 11 | não começados como marco (há peças: surf, skate, bicicleta, cavalos, campo) |
| 12 · Maré Alta | 57 missões jogáveis em cadeia (ir, falar, escolher); faltam as cenas filmadas de cada uma |
| 13 e 14 | em andamento: HUD, clima, céu; falta áudio geral, salvar e acessibilidade |

O GDD (caps. 1 a 49 e os dossiês) continua a referência de design. O que está marcado
`[x]` abaixo existe no código. O que está `[ ]` ainda é desenho: não foi cortado, só
ainda não virou sistema. A entrega de 17/12/2026 fecha o miolo visual e de rua que
estava pela metade (ver o `HANDOFF.md`).

## Marco 0 · Base (PRs 157 e 158)

- [x] Porto Aurora inicial: orla, praia, morros, quadras, ruas de mão e contramão (#157)
- [x] Prédios montados por planta em texto, com interior andável e corte de paredes (#157)
- [x] Trânsito com ~40 veículos, semáforos, PARE, ônibus nos pontos e táxis (#157)
- [x] Moradores com família, necessidades, empregos, rotina e relações (#157)
- [x] Crime, testemunhas, estrelas e polícia (#157)
- [x] Nomes brasileiros por época e região (#158)
- [x] GDD completo, 46 capítulos e dossiês das cidades (#159)

## Marco 1 · Fundação técnica

**Segurança e regras**
- [x] `ActionGate` com catálogo de ações e regras por idade (#161)
- [x] Teste automático por idade no `check`, 0 a 17 anos (#161)

**Interiores**
- [x] Interior continua visível ao sentar, deitar ou usar um móvel (#161)
- [ ] Interiores só aparecem ao abrir a porta (cap. 1.7)
- [~] Raio-x só dentro do prédio do jogador (a câmera aberta não recorta a casa; a isométrica ainda corta)
- [x] Gerador de interiores únicos coerentes com a fachada (cap. 14.7)

**Mundo e streaming**
- [x] Streaming por células (fim do travamento ao carregar) (cap. 7.4)
- [ ] Streaming por andar
- [x] Mapa de Costa Verde inteiro em base (terreno, litoral, rios, rodovias)

**Simulação**
- [~] Camadas de simulação Perto / Bairro / Cidade (cap. 7.3): perto todo quadro, longe em rodízio (`RegionSim`)
- [ ] Teste de consistência entre camadas (cap. 33.9)
- [ ] Núcleo da simulação em C++

**Desenho e animação** (cap. 7)
- [x] Nível de detalhe da animação dos bonecos: rosto e dedos só perto da câmera, longe pula quadros, fora da tela a cada 8 (#233)
- [x] Veículos com as peças opacas num material só (~57 → ~12 chamadas de desenho por veículo); farol, freio e sujeira por instância (#233)
- [ ] Molde de veículo pronto antes de aparecer (o primeiro de cada modelo ainda leva 65–140 ms)

**Física e colisão** (cap. 1.6 e 7.2)
- [x] Jolt como motor de física, com massa e tipo físico por objeto (#161)
- [x] Objetos leves e médios que tombam, voam e rolam (#161)
- [x] Carro arremessa ou empurra objetos e sofre dano pela velocidade do impacto (#161)
- [x] Balanço da carroceria (frenagem, aceleração e curva) (#161)
- [x] Não atravessar gente: esbarrão faz cambalear e reclamar (#161)
- [x] Teste de física no CI (`physics_test`) (#161)
- [x] Ragdoll volta para a animação: levanta de costas ou de bruços (#166)
- [x] Soco empurra objetos soltos (#161)
- [x] Pegar objeto (E), largar (E) e arremessar (clique); objeto arremessado machuca e derruba (#161)
- [x] Mais objetos soltos: poltrona, mesas de bar e café, banqueta, carteira, guarda-sol (#161)
- [x] Veículo com suspensão por roda e pneus com deriva e limite de aderência (#166)
- [x] Pessoas empurradas pelo carro em baixa velocidade (#166)
- [x] Colisão em tudo, com o `check` percorrendo cada andar (cap. 23) (#166, #169)
- [x] Vidro que quebra, cerca que quebra, hidrante que esguicha (#166)
- [x] Areia, lama e água mudando como se anda e dirige (água no `Ocean`; areia, restinga e mangue seguram o passo também no mapa gerado)
- [x] Deformação da lataria por região e peças que soltam (#166, #169)

**Água** (cap. 12.5 e 22.4) — PR da física da água
- [x] Ondas com refração pelo fundo, empinamento, quebra na arrebentação e séries de ondas
- [x] Espraiamento na areia, maré pelo relógio do jogo, faixa molhada acompanhando a maré
- [x] Correntes de retorno (faixa escura sem espuma) e corrente ao longo da praia
- [x] Espuma da quebra, da espuma que sobra, da beira e do rastro; cáustica e cor pela profundidade
- [x] Condições do mar: calmo, normal, agitado, ressaca (`data/water.json`)
- [x] Empuxo (`Floater`): madeira e isopor boiam, metal afunda, onda e corrente levam
- [x] Nado do jogador: boia na onda, fôlego, correnteza, afogamento; NPC nadando boia
- [x] Lancha acompanha a onda (arfagem e balanço), encalha no raso; carro afoga o motor
- [~] Teste `water_test` no CI e fotos; falta conferir o visual numa GPU de verdade
- [x] Salva-vidas resgatando (jogador e moradores; reanimação na areia), bandeira por condição e no retorno, condição do mar ligada ao clima sem salto nas ondas
- [x] Moradores no mar: entram andando, ficam no raso, fogem da onda grande, o retorno leva, quem sabe nada de lado, saem com bandeira vermelha
- [x] Molhado: roupa escurece até onde a água chegou e seca (sol mais rápido, chuva não), pistola falha, celular estraga; fôlego na HUD
- [~] Clima básico (`Weather`): sol, nublado, chuva, temporal, ressaca; chuva molha o chão (`cv_wet`). Falta o visual da chuva e do céu nublado
- [~] Rios com correnteza, lagos e piscinas (WaterBody, falta ligar no mapa novo); mergulho; chuva na água e céu fechado; falta surf

**Salvar**
- [x] Salvar e carregar (cap. 13.5): relógio, dinheiro, estrelas, jogador, armas, missões, celular, habilidades e quem morreu ou se feriu. Quem não mudou volta da semente da casa. F5 salva; a hora cheia também, fora dos testes. Continuar na abertura lê o arquivo.

**Controles**
- [~] Jogar inteiro com controle, ícones do DualSense (cap. 13.3.1): mapa, câmera, mira, pesca e roda; faltam gatilho adaptativo e giroscópio

## Marco 2 · Corpo e movimento
- [~] Esqueleto de 65 ossos (há 60: corpo, rosto, dedos das mãos e dos pés)
- [ ] Captura própria + motion matching
- [ ] IK de pés e mãos
- [x] Ragdoll básico: soco forte, atropelamento, tiro e arremesso derrubam o corpo (#161)
- [~] Ragdoll ativo (corpo que tenta se equilibrar e levanta animado): levanta de costas e de bruços; ainda não se equilibra no ar
- [~] Rosto e emoções: piscar, olhar, boca ao falar; o sorriso segue alegria, raiva, tristeza e medo
- [ ] Criador de personagem
- [ ] Corpo que muda (cap. 27)
- [ ] Primeira pessoa

## Marco 3 · Vida funda
- [ ] Decisão em quatro camadas e planejador do dia
- [x] Memória e fofoca: base no `LifeSystem` (memória com peso, notícia de boca em boca, fama do jogador). Falta: segredos, mentira, memória de anos
- [ ] Relações, família e gerações
- [ ] Economia doméstica e trabalhos de verdade (cap. 25)
- [ ] Acontecimentos naturais com diretor (cap. 19)
- [ ] Mente a fundo: crenças, conversa, segredos (cap. 43). Feito: jeito em seis eixos, emoções com meia-vida, percepção (ouvir e ver), reação por jeito e idade, conversa de rua, acontecimentos do dia, agenda pelo jeito
- [ ] Amor e traição entre adultos (cap. 42)
- [ ] Namoro adolescente, só entre adolescentes (cap. 42.0)
- [ ] Camada de linguagem local opcional (cap. 44)

## Marco 4 · Porto Aurora completa
- [ ] Gerador de território, 6 zonas e 22 bairros
- [ ] Serviços do dia a dia por bairro
- [ ] Casa do protagonista (cap. 24)
- [x] Celular (cap. 31): Aurora OS com os 21 aplicativos, tecla J. Saldo, missão, GPS, mensagens e notas vêm da partida.
- [ ] Comprar e possuir (cap. 29)
- [~] Trânsito realista (cap. 10 e 17): faixas, semáforos, preferencial, perfis, rota, contorno, buzina, corredor, hora, estacionados e socorro (viatura e ambulância). Viatura e ambulância não travam mais no caminho: vaga longe da esquina mesmo quando a rua começa colada na avenida, gente a pé na frente sai para o lado e o prazo do chamado corre no tempo do jogo (#228). Falta: viagem do morador no próprio carro, ônibus no mapa gerado, guincho
- [ ] Ônibus com itinerário e rodoviária (cap. 46)
- [ ] Casas que fazem sentido (cap. 45)
- [ ] Praia viva no nível da régua visual (cap. 21.10)

**Ruas e calçadas** (cap. 17, 23 e 34)
- [x] Asfalto com agregado, trilha de pneu, óleo na vaga, remendo, vala de obra, trinca selada, sarjeta de concreto e poça na chuva; tinta das faixas gasta pela idade da rua
- [x] Calçada por lote (cada casa, loja e prédio calça o seu trecho), calçada verde, faixa de serviço, junta entre vizinhos
- [x] Meio-fio com quina chanfrada (granito, caiado, concreto) e amarelo nas esquinas e nos prédios públicos
- [x] Rampa rebaixada com abas e piso tátil de alerta em toda faixa de pedestre, com colisão inclinada
- [x] Piso tátil direcional na praça e nos prédios públicos, com ramal até a porta
- [x] Boca de lobo com grelha e tampa, gola de árvore, tronco caiado, folhas e flores de ipê no chão, capim nas juntas
- [x] Sinalização pintada: PARE, setas, vagas, área de ônibus, lombada com ESCOLA, nariz dos canteiros
- [x] Poste de concreto com transformador, fiação de média e baixa tensão, cabos de telefonia, ramal até o padrão de cada casa
- [x] Lixeira de grade, lixeira laranja no poste, orelhão, banca de jornal, frades, placas de trânsito, caçamba de entulho, pingo-de-ouro nos canteiros
- [x] Quarteirões cheios: lotes nas ruas laterais e nos vãos (sobrado geminado, casa estreita, loja com sobreloja e letreiro, prédio pequeno), miolo repartido em quintais com muro, edícula de laje e caixa d'água, árvore, varal com roupa, tanque e as coisas de cada casa
- [x] Mapa inteiro: postes de concreto dos dois lados de toda rua e avenida (alternados a cada ~30 m, fora das esquinas, das pontes e das portas), com transformador e lixeira, colisão e poça de luz à noite até onde a vista alcança
- [x] Mapa inteiro: rua com duas faixas de 3 m e vaga de 2,2 m dos dois lados (10,4 m de leito, calçada de 3 m), eixo amarelo tracejado e marcação das vagas; carros estacionados nos dois meios-fios
- [x] Mapa inteiro: meio-fio, faixa de pedestre antes da esquina e calçada que muda de lote em lote (cimento, pedra portuguesa ou ladrilho). A calçada segue até a boca do cruzamento; ponta solta liga na via vizinha ou fecha em meia-lua
- [x] Mapa inteiro: rua inteira em qualquer célula carregada (cada pedaço sai na célula onde fica, seguindo o relevo dela), calçada que para na boca de cada via sem entrar no asfalto e faixa de pedestre logo depois da rua de cruzamento (`estradas_test`)
- [x] Asfalto sem emenda de cor, pintura que não atravessa o cruzamento, rua que para perto de outra segue até ela e rua sem saída com balão de retorno (`estradas_test`)
- [x] Fins de rua emendados: pontas da mesma rua ou avenida que o mapa deixou soltas ligam em reta ou em curva, sem os prédios que ficavam no caminho (`tools/world/ligar_pontas.py`, `data/world/ligacoes.json`)
- [x] Pedaços de rua soltos: 84 ligados em T à rede, 211 trechos que não chegavam em lugar nenhum saem do mapa; curva em U com calçada mais limpa
- [x] Torres do mapa com embasamento de lojas, recuo nos andares de cima e coroa; marquise na portaria dos prédios
- [x] Qualidade leve por padrão (média): 3D em resolução menor com FSR, sombra e plantas até uma distância por nível
- [x] Favela densa: barracos colados em becos tortos, puxadinho, laje aberta, quartinho, caixa d'água azul, vergalhão, varal, antena, churrasqueira e fiação emaranhada com gato
- [x] 14 lugares marcantes no mapa (`data/world/marcos.json`): plataforma de petróleo, farol, cachoeira grande, mosteiro, observatório, mirante no encontro dos rios, ponte inacabada, aldeia, garimpo, pista clandestina, posto de rodovia, motel, curva perigosa e pedágio na boca do túnel; cada um acha lugar no relevo e ganha clareira
- [x] Mobília da rua no mapa gerado (`data/rua.json` "mapa_gerado"): ponto de ônibus (com banca ao lado em parte deles), orelhão e placa de velocidade depois do cruzamento nas calçadas; nas praças grandes, parquinho no areião, academia ao ar livre, mesas de xadrez com pergolado, quiosque, bicicletário e placa na entrada. Tudo com colisão, fora do leito, das portas e dos postes
- [x] Prédios de serviço com cara própria no mapa (`data/world/fachadas_servico.json`): hospital, UPA, posto de saúde, bombeiros, delegacia, batalhão, base da PM, escola, creche, faculdade, hotel, pousada, supermercado e atacarejo com cor de parede, fachada da frente, letreiro com o nome (em pé no recuo nas casas), marquise com pilar só dentro do lote, mastros com bandeiras fictícias e pátio de saída pintado. De perto, o prédio montado usa a mesma cor e o mesmo letreiro
- [ ] Mapa 100%: transporte (terminais, trem), porto com cais, viadutos, escadarias e quadras na favela, lugares especiais (estádio, shopping, presídio, aeroporto completo), túnel por dentro, vista ao longe
- [~] Raiz de árvore levantando a calçada e buraco no asfalto velho (no shader da via); lixo e entulho ainda não mudam com o dia
- [~] Painel pintado na lateral de parte dos barracos; falta pichação que acumula, ambulante e carrinho de pipoca

## Marco 5 · Violência e emergências
- [~] Brigas com adolescentes sem morte, criança intocável (regra pronta no `ActionGate`)
- [x] Lutas e armas (cap. 16): catálogo, tiro, corpo a corpo, roda de armas
- [x] Dano por região, sangue persistente, desmembramento (só adultos)
- [~] SAMU, polícia e bombeiros: viatura e ambulância atendem no mapa gerado; falta bombeiro e guincho
- [ ] Fogo que se alastra e destruição

## Marco 6 · Noite e desejo
- [ ] Atração, sedução, vida noturna (só adultos)
- [ ] Motéis, Solar das Gaivotas, cenas não explícitas
- [ ] Sete pecados, vícios e drogas (cap. 18)

## Marco 7 · Crime fundo
- [ ] Facções e favela com tráfico
- [ ] Investigação, justiça e vida civil (cap. 36)
- [ ] Presídio e assaltos planejados

## Marco 8 · Atividades e esporte
- [x] Os minijogos do cap. 15: catálogo jogável com habilidade, aposta e prêmio. Surf, skate, bicicleta, pesca e cavalo seguem no mundo; o resto treina pela mesma conta de acerto.
- [ ] Clubes, futebol jogável e assistido (cap. 28 e 40)
- [ ] Eventos com público

## Marco 9 · Primeira estrada e a serra
- [ ] Rodovia Litorânea e Estrada da Serra
- [ ] Vilarejos do Vale e linhas intermunicipais
- [ ] Serra Azul completa e cavernas

## Marco 10 · Metrópole
- [ ] Nova Paulânia completa (7 zonas, 32 bairros)
- [ ] Metrô, aeroporto, Paulânia Arena, reality

## Marco 11 · Norte e capital
- [ ] Ribeira do Norte completa (rio com cheia, barcos)
- [ ] Planalto Central completa (aviões, cerrado, canaviais)

## Marco 12 · História "Maré Alta"
- [x] Elenco e catálogo da campanha enviados pela Marcia no GDD (`historia/`) (#161)
- [x] Unificar caps. 11 e 30 com o material ampliado (#176)
- [x] Retrato e caixa de fala nas conversas (cap. 20.2, estilo em ESTILO.md) (#176); faltam as artes dos retratos
- [x] 57 missões, escolhas e o gancho dos finais (cap. 30): catálogo, ordem, ir ao lugar, falar, escolha, prêmio e GPS. As cenas únicas de cada missão (perseguição, caverna, invasão) ainda usam o resumo no lugar da encenação filmada.
- [ ] Modos Vida Livre, Assumir morador, Dinastia e Observador

## Marco 13 · Cultura e mundo
- [ ] Sotaques e falas, fé, futebol estadual, carnaval
- [ ] Calendário completo, rádios e TV, moda, saúde
- [ ] Natureza, desastres e microdetalhes

## Marco 14 · Acabamento
- [ ] Interface no padrão do cap. 13.7
- [ ] Opções, acessibilidade e legendas
- [ ] DualSense completo: gatilhos, háptica, barra de luz, alto-falante
- [ ] Áudio completo e otimização final
