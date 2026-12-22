# HANDOFF · Cidades Vivas

Prompt para o próximo agente. Leia tudo antes de começar. Responda à Marcia sempre em
português do Brasil.

## Revisão de 22/12/2026 · Personagens: fios, poros, olhos, grisalho e pelos (branch `claude/project-thread-s5owp6`, PR #270)

Segunda rodada sobre a revisão de 21/12 (logo abaixo). Pedido: mais variedade, realismo, textura e microdetalhe.

- **Cabelo.** O desenho dos fios sumia no cabelo claro (a luminância da textura estourava). `makehuman_pecas.py` agora normaliza cada textura pela mediana; o shader usa esse desenho também como relevo e brilho (`strand_l`).
- **Pele.** O relevo de poro, dobra e ruga sai da própria textura (`skin_l`). Valores altos deixam a pele com cara de casca: os atuais (0,14 na pele, 0,22 no cabelo) já foram dosados em foto.
- **Olho.** `assets/textures/gente/olho.png` (do acervo, via `makehuman_pecas.py`): RGB = veias do branco, A = fibras da íris, ambos em volta de 0,5. O ponto de luz na córnea é pintado no shader.
- **Grisalho.** `HumanBuilder._gray_of`: cada pessoa começa entre os 30 e os 55 anos e leva uns 28 até a cabeça quase toda branca; `grisalho` na ficha (0 a 1) manda. Vai em CUSTOM2.w dos fios (1 + parte branca). No shader os fios mais claros do desenho embranquecem primeiro. `Head.brow_color` acompanha. Cabelo que já é cinza na cor (a simulação troca a cor de 70% das pessoas depois dos 58) não ganha fios por cima.
- **Pelos do corpo.** Só adultos. `HumanBuilder._fur_level` dá de 0 a 7 (`pelos` na ficha manda); vai junto com a camada da pele em CUSTOM2.z (camada + 8 x nível, só na textura do corpo). `assets/textures/gente/pelos.png` diz onde: R = braços e pernas, G = peito e linha da barriga (o shader só usa em homem), B = direção. O mapa para no umbigo e não entra no alto da coxa. Menor de idade tem nível 0 no gerador e o shader ainda ignora o mapa para quem tem a marca de menor: mantenha as duas travas.
- **Criança.** A pele adulta enrugava entre os olhos no molde infantil. `HM08._soften_face` alisa a malha em volta da linha dos olhos na medida de `kid`; as bordas (pálpebra, lábio por dentro, pescoço) não se mexem. Custa uns 30 ms por criança montada.
- **Cílios e raiz.** Os cílios apontam para a frente (de frente parecem curtos e colados à pálpebra). A raiz pintada do cabelo rareia em fiapos por uns 7 mm abaixo da linha.
- Os 16 parâmetros por instância continuam todos ocupados: grisalho e pelos viajam nos vértices por isso.

Testes desta rodada: `check`, `check_makehuman`, `anatomy_test`, `elenco_test`, `cuidados_test`, `armario_test`, `escultura_test`, `criacao_test --partida`, `academia_test --todas`, `gestos_test`, `combat_test`, `crowd_test`, `play_test`, `story_test`. O `figurino_test` já falha na main desta data ("Sem uniforme para ..." em profissões novas), sem ligação com os personagens. Na verificação do GitHub o `commute_test` falhou duas vezes nesta PR e passa na máquina local; preso a um só núcleo ele falha em outro ponto ("ninguém com carro na rua perto do jogador"), ou seja, depende da velocidade da máquina.

O que falta, em ordem: (1) a borda das mechas na testa ainda é um recorte duro; (2) a ponta de fora da sobrancelha das crianças faz um gancho; (3) o coque usa uma textura esticada e o grisalho nele sai em manchas largas; (4) mais peles do acervo (meia-idade, asiática, segunda variante clara) dariam mais variedade de rosto, mas cada camada custa uns 11 MB de memória de vídeo sem compressão; (5) os itens que já estavam na lista de 21/12, abaixo.

## Revisão de 21/12/2026 · Personagens: pele, cabelo e boca (branch `claude/project-thread-s5owp6`)

Pedido da dona: melhorar muito os personagens que já estão no jogo. A base continua a malha HM08; o que mudou foi o que vai por cima dela. Origem das peças e comandos de conversão em `docs/ESTILO.md`, seção "Personagens e retratos".

- **Pele com textura.** `tools/content/makehuman_pele.py` gera oito camadas em `assets/textures/gente/pele/` (rosto na resolução original, corpo em 1024). A cor continua vindo da ficha: a textura é um multiplicador em volta de 0,5. As coordenadas vão em CUSTOM2 (`MO.tex`): xy = uv, z = camada (+4 no recorte da cabeça), w = 1 + mistura de idade (+2 para menor de 18 anos; 0 = sem textura). Vértices das emendas da textura são cópias no fim de `hm08.tres` (`dup` aponta o original).
- **Cabelo em mechas.** `tools/content/makehuman_pecas.py` prende dez cabelos do acervo à pele e grava `assets/characters/hm08_pecas.tres`; `scripts/actors/body/hm08_parts.gd` refaz a conta por pessoa (`hair_for` escolhe o corte pelo estilo e pelo tipo de fio; `add` aplica volume, chapéu e crescimento). Material 17 do shader. Estilos sem peça (raspado, careca) continuam pintados na pele. O `Hair.build` antigo só roda quando `hair_for` devolve vazio.
- **Sobrancelha, cílios e olho.** Sobrancelha é desenho do acervo aplicado no shader do rosto (`face_m`); cílios são tiras com textura própria montadas em `Head._eye`.
- **Boca.** Os dois lábios tinham o mesmo peso e não se separavam. `makehuman_mesh.py` agora acha os dois caminhos da costura entre o rosto e o interior da boca (o mais alto é o lábio de cima) e espalha o lado pela malha a partir deles. Dentes e língua (`Parts.add_solid`, material 18) seguem o meio da boca de cada pessoa, rígidos. Com a boca fechada eles escurecem: o `HumanAnimator` manda `mouth_open` para a malha (`_show_mouth`). Quem mover a mandíbula por outro caminho precisa mandar esse valor.
- **Regra de idade.** O conversor apaga a região íntima das texturas para todos; em menores o shader deixa o tronco liso. Não troque isso por uma textura "infantil" sem manter as duas proteções.
- O shader de personagem está com 16 parâmetros por instância, que é o limite do motor. Um novo precisa aproveitar um componente livre dos `face_*`.

Testes rodados nesta rodada: `check`, `check_makehuman`, `anatomy_test`, `elenco_test`, `family_queue_test`, `passos_test`, `rodas_test`, `region_test`, `criacao_test --partida`, `escultura_test`, `figurino_test`, `armario_test`, `academia_test --todas`, `cuidados_test`, `gestos_test`, `combat_test`, `play_test`, `story_test`, `crowd_test`. Fotos: `--tool=preview_anatomy --so=rosto|corpo|jogo [--expr=falando]`.

O que falta, em ordem: (1) os dentes de cima quase não aparecem ao falar e o sorriso não abre os lábios; (2) rosto de criança ainda parece adulto pequeno (sobrancelha franzida, traços marcados); (3) barba e bigode continuam pintados, sem fios; (4) cabelo sem balanço ao andar; (5) terno, gravata e tailleur como peças por cima, pedidos pela frente dos moradores para o estilo "executivo" (PR 263); (6) a camiseta de baixo das crianças aparece escura na gola.
## 1ª e 3ª pessoa · 22/12/2026 · branch `claude/project-thread-ipenw5`

Pedido do Murilo: jogar em 1ª e em 3ª pessoa, com gráfico bonito. A isométrica continua. A vista em
perspectiva tinha saído em `d9828b4`; esta volta é nova e vale para tudo (a pé, veículo, cavalo, água).

- `CameraRig.view` = `ISO`, `THIRD` ou `FIRST`. Tecla V (`camera_vista`) ou Opções; a escolha fica em
  `user://opcoes.cfg` (`visao`, `campo_visao`, `balanco`). Ferramentas de `tools/` sempre começam em ISO.
- `LookInput` prende o mouse e solta quando a partida para ou a roda de armas abre. O cursor é decidido
  só em `Pad._apply_cursor()`; não mexa em `Input.mouse_mode` em outro lugar.
- Mira: `GameRoot._center_aim()` lança um raio do centro da tela e preenche `Player.aim_point`,
  `aim_body` e `aim_sky` com `free_aim` ligado. Na isométrica continua o cursor no chão.
- 1ª pessoa: os olhos vêm do osso da cabeça na pose atual. O corpo é o de sempre; o shader dos
  personagens recolhe a cabeça pelo parâmetro global `cv_fp_head` (só na lente, a sombra mantém a cabeça).
  No veículo a lente segue `parts.root` e usa `Vehicle.driver_eye()` quando existir (PR 264).
- Dentro de prédio não há recorte nem silhueta nessas vistas (`_update_cut`).
- Gráficos: `Atmosphere.set_street_view()` aplica a tabela `perspectiva` de `data/atmosphere.json`
  por cima do nível de qualidade.
- Teste: `view_test` (no CI). Com `--out` tira fotos; `--so=custo` mede o tempo das três vistas.

### Movimentação, interação e controles (mesma branch)

- `scripts/actors/traversal.gd`: Espaço (✕/A sem nada para usar) lê a colisão à frente e decide entre
  transpor (até 1,25 m e fino), escalar (até 2,15 m) e pular. Move o jogador por curva, põe as mãos na
  beira com o IK do `GripPose` e desenha a pose por cima do `HumanAnimator`, sem mexer nele. Também
  guarda `step` (degrau sem tranco no corpo e na câmera) e a velocidade da queda (`fall_damage`).
- Interação: a distância desconta o quanto o alvo está na frente do olhar (`Player._attention`). Quem
  está atrás não rouba a tecla E. Com pessoa e objeto ao alcance, Z alterna. E apertado até 0,3 s antes
  de chegar vale ao chegar.
- `scripts/core/keymap.gd` + `scripts/ui/controls_panel.gd`: troca de teclas em `user://controles.cfg`.
  Texto de tecla na tela: escreva a tecla padrão e passe por `Pad.prompt_key` ou `Keymap.shown`, ou use
  `Keymap.label("acao")`. Ação nova que o jogador possa trocar entra em `Keymap.GROUPS`.
- Teste: `movement_test` (com `--out` tira fotos das passagens).

## Revisão de 20/12/2026 · Mundo e surfe

Base em `d9828b4`, PR #245. O [guia de partida](docs/COMO-JOGAR.md) explica como marcar o aluguel no GPS e pegar a primeira onda. O botão em Achar consulta os veículos disponíveis em `RideSpots`. A cobrança continua em `Player._pay_rental`. O teste `integracao_test` usa o botão do celular, posiciona o jogador junto à prancha, pega o veículo e o posiciona no pico para conferir o painel e a saída.

O deslocamento lateral da água entra em `Ocean.surf_sample`. As curvas de fase também estão nos materiais da água. Altere os dois lados em conjunto e rode `surf_wave_test`, `ride_test --so=surf`, `water_test`, `wake_test` e `storm_test`. O erro de inversão do primeiro teste compara os cálculos na CPU. A verificação visual usa `--tool=surf_shots --out=/tmp/surfe --serie`, com uma sequência a 15 quadros por segundo da melhor onda do piloto automático. A geometria da água é uma superfície deslocada, com espuma simulando a quebra.

Para reproduzir os ensaios de imagem da rua, rode `--tool=preview_world --local --climas=sol --ponto=faixa:1050:-1092:8:20:15:v --ponto=lontra:-10120:-9615:20:192:15.5 --out=/tmp/rua`. A opção `v` posiciona dois pedestres e um sedã com motorista na faixa para avaliar escala, materiais e sombras. Os controles do jogador mantêm a projeção isométrica.

Os testes `frota_fauna_test`, `anatomia_fauna_test`, `acabamento_veiculos_test`, `gestos_test`, `figurino_test` e `natureza_test` cobrem as peças e a movimentação. A variante distante das rodas e os movimentos de articulação nos animais dependem da distância. Confira os pares de modelos em `preview_catalogo` e os tecidos em `preview_figurino`.

## Revisão de 20/12/2026 · Vida em Costa Verde

Base em `548e4d4`, PR #245. O [guia de partida](docs/COMO-JOGAR.md) reúne os controles, a localização do arquivo de partida e um roteiro de primeiro dia. O [progresso do GDD](docs/gdd/PROGRESSO.md) diferencia os sistemas jogáveis dos trechos que ainda faltam.

### Cenário e simulação

- A iluminação usa a posição do sol e o clima regional. O sensor dos postes reage à neblina e à chuva. Até seis das 22 luzes próximas iluminam vitrines. A luz interna simulada de fachadas distantes segue horários por uso. Janelas e coberturas preservam a privacidade. A mudança de aparência do personagem também reaplica a silhueta atrás das paredes.
- Em `preview_world`, use `--local --climas=sol,temporal --ponto=manha:1050:-1092:49:45:9 --ponto=tarde:1050:-1092:49:45:17.8 --ponto=noite:1050:-1092:49:45:21`. O sufixo de `--ponto=atores:1050:-1092:5.5:45:21:a` põe dois modelos adultos de teste no mesmo ponto para conferir os tons de pele e a roupa sob as luzes.
- As janelas das plantas próximas recebem floreiras, persianas, roupa no varal e barrados de vitrine conforme o uso. Para conferir as duas distâncias, rode `vaos_test` e `peitoris_test`. No campo, `caminhos_test` cobre sinalização, trilhas e vegetação. `dunas_test`, `storm_test`, `water_test` e `wake_test` cobrem areia, chuva, água e esteiras.
- As ruas Enseada e Concha voltaram a atravessar os dois lotes obstruídos na orla. As torres ficam na Av. Kamilly Araújo, com as entradas verificadas. Os ajustes locais em `data/world/ajustes_viarios.json` incluem também a Travessa 130 em Nova Paulânia. O gerador preserva os becos onde prolongar a rua atingiria construções ou água.
- No mapa desta revisão, `rede_test --orla` contou 43.721 trechos ativos, 30.207 emendas e 8.249 ligações, 8.169 em T. Em 68 células, `estradas_test` verificou 32.037 amostras no eixo e 106.508 triângulos de calçada. Não houve asfalto encoberto nem calçada sobre o leito. Restam 88 pontas livres entre 619 examinadas, incluindo becos. A inspeção visual do mapa é amostral.
- Depois de alterar o mapa, faça o preparo em uma cópia do projeto. Para ajustes em ligações, rode `python3 tools/world/ligar_pontas.py` e `python3 tools/world/bake_world.py --so-mapa`. Confira as diferenças em `ligacoes.json`, `trechos.dat`, `gps.dat` e `mapa.dat`. Mudanças estruturais em lotes ou terreno podem exigir o preparo completo.

### Personagens e vida no mapa

O corpo HM08 serve ao criador e ao mundo. O peso em kg, a altura, os controles de volume e os oito grupos musculares afetam a malha e as roupas. O criador oferece 80 controles e quatro espaços de modelo. `criacao_test --partida`, `escultura_test`, `figurino_test`, `armario_test`, `academia_test --todas` e `cuidados_test` verificam a ficha, o guarda-roupa e a evolução. As medidas de gordura e força são do jogo. O estúdio usa fundo transparente e o Vulkan desliga a difusão da pele nessa prévia. Alguns penteados têm irregularidades nas bordas.

Os bairros têm 175 academias e 15 campi. As cinco redações do Correio da Costa têm endereço e letreiro próprios. Os turnos de polícia, bombeiros, medicina e jornalismo incluem uma visita externa. A escala usa chamados da central quando disponíveis nas proximidades ou uma visita de rotina. O editor só publica matérias checadas. Caixa e hotelaria usam problemas interativos na unidade. As tarefas do turno usam escolhas no celular depois de E no endereço. Extintor e primeiros socorros têm alcance, tempo de execução e interrupção física.

Os testes `integracao_test`, `carreiras_test`, `faculdade_test`, `familia_mundo_test` e `plantao_ativo_test` cobrem os fluxos. A ferramenta de carreiras posiciona o jogador nas plantas reais para acionar E e verificar as transições. Os percursos são testados separadamente. Para trânsito e ocorrências use `tracao_test`, `plantao_test`, `emergencias_test` e `responders_test`. O percurso completo do auto-bomba ainda requer conferência no mapa. O encontro para jantar com o cônjuge está implementado na simulação da área inicial. Moradores regionais mantêm suas rotinas.

### Desempenho da revisão de vida e carreiras

Medianas de três execuções por versão em Linux, sem GPU, quatro núcleos e 38 interiores em cache. Todas usaram Godot 4.7.2 com `--headless --fixed-fps 60 --path . -- --tool=perf_test --hora=8 --quadros=240 --etapas`. Houve 5.985 moradores ativos em cada ensaio. A posição de cada morador e a quantidade de carros próximos variam entre as execuções. O intervalo máximo da abertura e o pior quadro do percurso diminuíram. O início da partida e a média em deslocamento ficaram mais lentos com o novo conteúdo.

| Métrica | 548e4d4 | Revisão |
|---|---:|---:|
| Abertura (s) | 18,73 | 21,16 |
| Maior intervalo sem desenhar na abertura (ms) | 1365,0 | 994,0 |
| Tempo médio antes de mover o jogador (ms) | 19,9 | 19,6 |
| Tempo médio em deslocamento (ms) | 19,7 | 20,4 |
| Percentil 95 em deslocamento (ms) | 35,4 | 36,1 |
| Pior quadro em deslocamento (ms) | 84,9 | 58,3 |
| Tempo médio após o deslocamento (ms) | 18,9 | 21,0 |

## Revisão de 19/12/2026 · Costa Verde e personagens

Base do trabalho em `01615da`. Os materiais de rua são compartilhados entre a área inicial de Porto Aurora e o mapa gerado. O asfalto usa coordenadas do mundo. O eixo e as faixas usam a distância acumulada e as tangentes nas divisas. As ligações novas mantêm 7.819 encontros, incluindo 7.743 em T. Existem também becos e acessos com fim livre. Em caso de dúvida, confira o relevo, a ponte e as construções antes de prolongar uma rua.

- Para atualizar ligações, tangentes e a imagem do mapa após mudar as vias, rode `python3 tools/world/ligar_pontas.py` e depois `python3 tools/world/bake_world.py --so-mapa`. Versione `ligacoes.json`, `trechos.dat` e `mapa.dat` juntos.
- Para conferir o visual de um ponto com tela, use `--tool=preview_world --local --out=/tmp/cv --ponto=centro:948:-966:65:45:13.5 --ponto=rodovia:3048:-18004:59:25:14`. Sem `--local` também roda a carga contínua da vizinhança. A prévia monta o cenário sem os moradores e o tráfego da partida.
- A arquitetura local fica em `data/world/cidades/` e `scripts/world/costa_verde/cities/`. O gerador aplica acabamentos por bairro. Blocos estreitos compridos agora admitem interiores. A lista de camas usa os móveis colocados na planta.
- `HumanBuilder` usa a malha HM08 do MakeHuman, com roupas, cabelo e materiais do jogo. A procedência e a preparação dos recursos estão em `docs/ESTILO.md`. Para recriar as ilustrações de diálogo, use `node tools/content/retratos.cjs` com `sharp` instalado.
- O menu permite escolher a qualidade gráfica. As anotações do celular duram a partida atual.
- Em Godot 4.7.2, rode `godot --headless --path . --import` e depois `godot --headless --path . -- --tool=NOME`. Para o mapa use `rede_test`, `estradas_test`, `rodovias_test`, `obstaculos_test`, `bridge_test`, `cidades_test`, `blocos_test`, `detalhes_test` e `natureza_test`. Para os moradores use `check_makehuman`, `elenco_test`, `family_queue_test`, `passos_test`, `rodas_test` e `region_test`.

### Verificação de vias

A verificação de rede percorreu 43.721 trechos ativos e 30.207 emendas. A revisão das rodovias comparou a superfície da pista com o relevo interpolado em 227.689 pontos dos 528 trechos. A amostragem inclui as bordas nas curvas e os acessos às pontes. Os 272 segmentos internos de túneis ficam fora da comparação com o terreno externo. A saída da rampa da Rodovia dos Tropeiros, onde o perfil seguinte erguia um platô sobre o asfalto, faz parte desse percurso.

O ensaio separado de ruas e calçadas cobre 68 células. Encontrou 89 pontas livres em 620 amostradas, inclusive fins de rua e becos. A inspeção visual cobre pontos das cinco cidades, da mata, da rodovia e do litoral. Ainda vale procurar irregularidades fora dos pontos de amostra e na passagem por portais de túneis.

### Desempenho da simulação

Amostra de CPU em Linux, quatro núcleos disponíveis, Godot 4.7.2 sem renderização e 38 interiores em cache. Cada versão rodou sozinha, com `--tool=perf_test --quadros=240 --etapas`. O teste mede 235 quadros por fase e ignora os cinco iniciais. As duas execuções terminaram com 5.985 moradores ativos. Como o relógio acompanha o tempo real, a cena final tinha 19 moradores próximos na base e zero na revisão. Interprete os valores como o custo da sequência completa. Falta verificar FPS com GPU no Windows.

| Etapa | 01615da | Revisão |
|---|---:|---:|
| Abertura | 18,45 s | 18,41 s |
| Maior intervalo sem desenhar na abertura | 3,38 s | 1,34 s |
| Média no início | 105,2 ms | 17,3 ms |
| Média em deslocamento | 81,1 ms | 16,0 ms |
| Percentil 95 em deslocamento | 148,0 ms | 29,6 ms |
| Média após o deslocamento | 71,8 ms | 16,3 ms |

Para repetir a medição com mais pedestres, rode `godot --headless --fixed-fps 60 --path . -- --tool=perf_test --hora=8 --quadros=240 --etapas`. A opção de hora avança o relógio do jogo antes da primeira amostra. `--fixed-fps` controla o passo da simulação. Cada quadro é cronometrado pelo tempo real que leva para processar.

Nesse segundo ensaio, com as duas cópias avançadas até 8h, a média no percurso passou de 40,8 para 19,1 ms e o percentil 95 de 61,3 para 35,0 ms. Havia, respectivamente, 20 e 18 moradores próximos ao fim. Outras verificações breves ocorreram em paralelo nas duas execuções. Os resultados variam com a carga da máquina e o número de personagens visíveis. No teste separado `region_test`, a cena chegou a 35 corpos próximos às 21h.

A tela de carregamento pausa o desenho 3D enquanto o cenário está totalmente coberto. Ela restaura o estado anterior antes da transição e também se sair da árvore durante a carga.

## Histórico · Gráfico no PC da dona (RTX 3060)

O padrão "alta" estava com grão de filme, nitidez que realçava o ruído, SSIL, névoa volumétrica em resolução baixa, SSR de 48 passos, sombra 8192 em 4 cascatas e MSAA 2x. Isso granulava a imagem e comia o quadro.

Agora o padrão "alta" (o do `config.json`) fica limpo: grão zero, sem SSIL, sem névoa volumétrica, SSAO mais firme e com menos detalhe ruidoso, reflexo com 16 passos, sombra 4096 em 2 cascatas, TAA em vez de MSAA, e o relevo do chão com no máximo 5 passos de parallax. Ultra continua mais caro, também sem grão. O filtro de lente só aplica grão se o número for maior que zero.

## Entrega de 18/12/2026 · ruas inteiras, jogo leve e torres (branch `claude/cv-estradas-leveza`)

Pedido do dono: corrigir as estradas do mapa que ficavam incompletas e com textura errada, deixar o jogo bem leve no PC, refinar os gráficos e retomar a construção dos prédios das cidades.

- **Ruas inteiras.** Antes só a célula do primeiro ponto montava a via toda: o pedaço que passava na célula vizinha sumia quando aquela não estava carregada, e fora da célula a altura vinha do relevo bruto (o chão furava o asfalto). Agora cada trecho é cortado em pedaços e cada pedaço sai na célula onde fica o meio dele, com o relevo dela. Pedaços em linha reta (chão plano ou rampa) viram um só, para não gastar triângulo.
- **Cruzamento limpo.** A calçada é feita em pedaços de ~1 m e o pedaço que cai no leito de outra via (cruzamento, boca de rua em T, viela) fica de fora, com a ponta do meio-fio fechada. Sumiram os quadrados de ladrilho no meio do asfalto. A faixa de pedestre fica logo depois do asfalto da rua de cruzamento, dos dois lados (antes ficava dentro do cruzamento). As vias das 8 células vizinhas entram numa grade de baldes de 16 m (`_build_road_grid`) para essas perguntas.
- **Faixas alinhadas.** A ponta puxada até a outra rua (`_join_dangling`) não desloca mais a textura: o comprimento conta do primeiro ponto original (`arc0`).
- **Teste novo:** `estradas_test` (no CI depois do `fachadas_test`). Em 64 células: eixo sem asfalto 26,5% → 0; chão por cima do asfalto 52 → 0; calçada dentro do leito 6.257 → 559 (sobra em curva fechada da própria via). Montar a célula: ~195 → ~230 ms; triângulos das vias ~3.000 → ~3.900 por célula.
- **Leve.** Padrão do `config.json` passou para "media". Cada nível em `atmosphere.json` ganhou `escala_3d` (3D desenhado a 67% na baixa e 85% na média, FSR sobe para a tela), `sombra_distancia` (110/180/300 m), `plantas_distancia` (capim, arbusto e árvore somem a 220/380 m) e `plantas_sombra` (desligado na baixa). Para voltar ao visual cheio: `"qualidade": "alta"` no `config.json`.
- **Torres.** `_tower`: embasamento de lojas em pedra de dois andares (lote ≥ 14 m e 6+ andares), recuo no terço de cima das torres de 14+ andares com laje marcando a virada, coroa com platibanda e casa de máquinas, mastro em algumas. Paleta `TOWER` com bronze, verde e concreto além do azul. Prédio residencial de 4+ andares ganhou marquise na portaria (o `InteriorStreamer` esconde 1,6 m a mais na frente).

Fica para depois: medir o quadro no PC de verdade (aqui só dá para rodar com renderização por software); trocar a qualidade dentro do jogo, sem editar o `config.json`.

### Segunda rodada (mesma branch): asfalto, ruas sem saída e acabamento

O dono achou o asfalto ainda ruim, viu ligações e partes do mapa incompletas e detalhes mal feitos.

- **Asfalto** (`road.gdshader`). A idade do asfalto mudava em quadrados de 200 m (emenda reta de cor no meio da rua); agora muda devagar por ruído (`vnoise(p / 260)`). Buraco e remendo bem mais leves, trinca fina e só no asfalto velho, manchas suaves. O pedrisco e o grão some quando fica menor que o pixel (`fwidth`), o que tira o chiado de longe. Calçada: o material muda por lote de 8 m ao longo da rua, de cada lado (antes cortava em diagonal no meio da calçada). Meio-fio: troca a cada 48 m ao longo da rua.
- **Pintura no cruzamento.** A faixa some onde outra via cruza este leito, pela geometria (`_crossing_at`; a continuação quase paralela da mesma rua não conta). Antes vinha da marca de junção do vértice e a linha da rua atravessava o cruzamento.
- **Ruas que acabavam no vazio.** Rua e avenida que param de frente para outra via a até 60 m seguem em linha reta até ela (`_ray_end`; viela e terra até 34 m), sem passar por prédio, água, ponte ou túnel. A margem do `_join_dangling` subiu para RAY_MAX + 15 m, para toda célula onde o pedaço novo cai esticar igual. No mapa inteiro há ~4.300 pontas de rua soltas: ~600 têm outra via livre na frente; quase todo o resto é fim de rua de verdade (nada na frente em 60 m).
- **Rua sem saída.** Vira balão de retorno (`_turnaround`): asfalto mais largo que a rua, meio-fio de pé e calçada em anel; avenida ganha ilha de concreto no meio. Se o balão bater em prédio, fecha em meia-lua como antes.
- **Fachada** (`facade.gdshader`). Peitoril de concreto embaixo da janela, sombra do recuo no alto e de um lado do vidro, reboco mais liso (a parede parecia empelotada de perto) e grão que some de longe.
- `estradas_test`: sem leito 0, chão por cima 0, calçada no leito ~900 de 57 mil (sobra em curva fechada e em volta do balão). Triângulos das vias ~4.400 por célula.

Ficou de fora: os lotes vazios grandes entre os prédios (zoneamento do mapa assado).

### Terceira rodada: fins de rua emendados

O dono pediu para arrumar os fins de rua (os balões no meio do quarteirão e a avenida cortada por prédio).

- `tools/world/ligar_pontas.py` lê `vias.dat`, `predios.dat` e `relevo.dat` e grava `data/world/ligacoes.json` (roda sozinho em ~3 s e também no fim do `bake_world.py`). Pega pontas soltas de rua, avenida e viela da mesma classe. Pontas que se olham (até 35° cada) ligam em linha reta até 80 m (avenida 130, viela 40). Pontas lado a lado ou em L (o gerador às vezes deixa as duas mãos de uma avenida terminarem juntas) ligam numa curva até 50 m (avenida 70, viela 25), nunca mais fechada que a largura da via. Não liga por cima de água ou de outra via. Só tira prédio comum (casa, sobrado, prédio baixo, comércio, barraco, bloco, até 45 m de lado), até 4 (2 na curva); igreja, torre, palácio, posto e o resto barram a ligação, e viela não tira prédio nenhum. Hoje: 81 ligações (43 retas, 38 em curva) e 17 prédios tirados.
- `WorldData._load_links`: `road(id)` já devolve a via com os pontos da ligação, a ponta emendada leva a marca nova `V_LINK` (8) e o `world_cell` não faz balão nem puxa raio nela. `roads_in_cell` inclui a via nas células por onde só a ligação passa. Os prédios tirados somem do índice de células (`_cell_ids`) e ficam com distrito 0 no buffer, então o plano cívico, o campo, a rotina e o mapa passam reto.
- Árvore de rua e poste não nascem no leito de nenhuma via (nem da outra mão da própria via, na curva em U), e a calçada da via emendada corta onde cairia no asfalto da outra mão.
- O resto das pontas soltas (~6.200) é fim de rua de verdade: nada da mesma classe na frente, ou só do outro lado de água ou de outra via. Continuam com balão de retorno.

### Quarta rodada: pedaços de rua soltos

O dono viu nas fotos ruas mal acabadas e pedaços de rua sem começo nem fim.

- `ligar_pontas.py` ganhou uma segunda fase: junta as vias em grupos (encostam ou se cruzam, contando as ligações) e acha os grupos pequenos (até 300 m no total, só rua, avenida e viela) que não chegam na rede. Cada ponta solta do grupo procura a via mais perto de outro grupo, até 55 m, para a frente (até 65°), sem subir ou descer demais e sem passar por água, outra via ou prédio especial. Liga em T (até 2 por grupo; no JSON a ligação tem `via_b = -1` e um ponto só). Grupo que não liga sai do mapa inteiro (`sem_via` no JSON; `WorldData.roads_in_cell` pula essas vias). Hoje: 229 grupos soltos, 84 ligados, 211 vias tiradas (~17 km). No total são 183 ligações e 70 prédios tirados.
- A curva das ligações tem ponto a cada ~2,5 m (antes 6 m) e a calçada da via emendada mede "longe" pelo caminho na via (4 meias larguras) em vez de pelo número do ponto. Isso tirou os cacos de meio-fio e as manchas da calçada por fora da curva em U; ainda sobram uns pedacinhos de meio-fio claro em algumas curvas.
- O mapa do celular (`mapa.dat`) ainda desenha as vias tiradas até o próximo `bake_world.py`.
- Defeito antigo achado pelo `drive_test`: a ponte da via 9610 cruza a ponte da via 9292 (perto de x 540, z -2530) com 1,3 m de diferença de altura; o carro bate no tabuleiro da outra. Com as vias tiradas o sorteio do teste passou a pegar essa ponte, então o `drive_test` falha nela até as pontes que se cruzam ficarem na mesma altura.

## Entrega seguinte · save, celular, Maré Alta, minijogos

- Save versionado em `user://save/partida.json` (F5 e a cada hora fora dos testes). Continuar na abertura restaura relógio, dinheiro, estrelas, jogador, armas, missões, celular e habilidades. Mortos e feridos voltam; o resto da população sai da semente.
- Celular na tecla J, Aurora OS, 21 aplicativos ligados ao saldo, à missão e ao GPS.
- 57 missões em `data/story/mare_alta.json`, com as 5 escolhas. Cada uma é um nó de fala (`DialogueGraph`): a linha, as opções e o fim. A caixa de retrato abre quando o elenco existe. Ir ao marcador, falar (E) ou escolher. O prêmio entra no Banco Sol e toca um clique.
- Catálogo do cap. 15 em `data/minigames.json` (mais de 120), com habilidade, aposta e prêmio. Teste: `--tool=story_test`.
- Contorno do carro quebrado: a espera não zera enquanto o destroço continua na frente, e um destroço que aparece dos dois lados na mesma distância não trava a contramão.

Ainda não é o GDD inteiro: cada missão ainda não tem a encenação própria (perseguição, caverna, invasão, baile). Facções, presídio jogável, os 10 mil acontecimentos e a economia doméstica completa continuam no papel.

## Entrega de 18/12/2026 · rotina e vida dos moradores (branch `claude/cv-vida-npcs`)

Pedido do dono: simulação, comportamento e vida dos NPCs muito melhores, e o mundo acontecendo com naturalidade.

- **Agenda própria.** `Routine` (`scripts/life/routine.gd`, dados em `data/life/rotina.json`) substitui a agenda única do `RegionSim._plan`. Escola em turno, emprego com hora de entrada, plantão noturno, ambulante com carrinho, saídas curtas ao longo do dia e humor do dia puxado do evento de `vida.json`.
- **Família.** Adulto livre leva e busca a criança na escola; casal e família saem juntos, no mesmo passo.
- **No lugar.** `PlaceLife` (`scripts/life/place_life.gd`) troca postura, vira para a roda ou para a rua, dá uma volta e retorna, joga bola, apregoa.
- **Rua natural.** De madrugada a rua esvazia; quem só passa longe não ganha corpo; a chuva manda quem está ao ar livre para casa.

Antes e depois, medidos com `--tool=rotina_test --so_medir` perto da praça (main a118522 → esta branch):

| Momento | Antes | Depois |
|---|---|---|
| Terça 17h40, gente parada sem se mexer | 131 de 132 | 42 de 81 |
| Quarta 03h15, gente na rua | 337 | 30 |
| Sábado 10h30, gente na rua | 435 (129 de 131 congelados) | 76 (47 de 137 parados há 20 s) |
| Sábado com chuva, gente na rua | 413 (não mudava) | 39 (todos voltando para casa) |
| Posturas diferentes no sábado | 3 | 8 |
| Andar sem sair do lugar | 80 | 2 |
| Simulação da região por quadro | 24,7 ms | 3,3 ms |

Fica para depois: conversa de verdade dentro da roda (hoje é postura e fala solta), feira de rua e festa de bairro como eventos do mapa. Teste novo no CI: `rotina_test`, depois do `crowd_test`.

## Entrega de 17/12/2026 · ruas, cidade e gente

Pedido seguinte do dono, fechado nesta mesma entrega:

- **Ruas cortadas.** Ponta que para a até 8 m do eixo de outra via é puxada até ela na malha e vira cruzamento. A calçada e o meio-fio não somem mais no quarteirão inteiro em volta da esquina: param na boca e ganham um canto. Ponta que não acha ninguém fecha em meia-lua. Banco e lixeira não nascem em cima de prédio. O grafo de carro continua com o encaixe em T de antes (meia largura + 5 m), para não mudar o contorno do trânsito.
- **Organização.** O zoneamento dos 300 mil prédios continua o do mapa assado (não dá para redesenhar a cidade sem assar de novo). O que se via solto — calçada interrompida, rua no vazio, móvel no meio do lote — foi o que esta entrega corrigiu na hora de montar a célula.
- **NPCs.** O caminho a pé tira laço, fica na calçada da direita e, na curva fechada, atravessa pelo meio do cruzamento em vez de cortar a quina. Na faixa, espera carro que vem na frente (o da faixa ao lado não conta). Adulto para dois segundos na calçada de vez em quando. Se a rota trava mais de 1,6 s, pula o ponto.

## Entrega de 17/12/2026 · rua, gente e som

O GDD (caps. 1–49) segue sendo o desenho completo. Esta entrega não fecha os marcos 6 a 12
(missões, os ~120 minijogos, facções, celular, salvar). Fecha o que estava pela metade no
mapa, no corpo e no retorno do trânsito, e o `docs/gdd/PROGRESSO.md` passou a bater com o
código.

Feito:
- Mapa gerado: faixa de pedestre antes da esquina; calçada por lote (cimento, pedra
  portuguesa ou ladrilho) e meio-fio de concreto, granito ou caiado; raiz na calçada e
  buraco no asfalto velho; banco, lixeira e placa na calçada; viela com poste, fio e
  calçada estreita; degrau, vaso, ar-condicionado, varal e painel pintado nos prédios.
- Gente: mandíbula com gônio, têmpora preenchida, nuca e crânio menos em bulbo, orelha com
  hélice mais funda, cabelo liso sem fechar em capacete, pele menos brilhante. Óculos de
  grau e de sol por idade (sorteio estável; o protagonista não ganha sozinho). Quem espera
  encosta, debruça ou olha o celular. O sorriso segue a emoção e a boca mexe na conversa.
  Areia, restinga e mangue seguram o passo no mapa gerado.
- Carros: maçaneta em cada porta e para-barro atrás da roda de trás. O protagonista de
  fallback usa camisa curta, cinto e um tom de pele um pouco mais quente.
- Som: buzina (H e o trânsito), freada forte e batida saem em áudio sintetizado
  (`scripts/world/city_audio.gd`), mais baixo quanto mais longe da câmera.

Ainda em aberto, na ordem em que mais se sente ao jogar:
1. Viagem do morador no próprio carro, ônibus no mapa gerado, guincho e bombeiro.
2. As 57 missões da Maré Alta e os retratos pintados.
3. Salvar a partida. Celular. Os minijogos que o cap. 15 lista e ainda não existem.
4. Forma da cabeça ainda é grelha esculpida: o próximo salto é volume assado (crânio,
   mandíbula, nariz) em vez de só gaussianas.

Frente de cavalos e pesca: veja `docs/HANDOFF-cavalos-pesca.md`.

## Contexto

- Repositório `fragamurilo-netizen/games-and-games`, jogo em `cidades-vivas/` (Godot 4.7.2,
  GDScript, Jolt). GDD em `docs/gdd/` (README = índice; `PROGRESSO.md` = checklist por marco).
- Cadeia de PRs (nenhuma mergeada): #157 (base jogável) ← #158 ← #159 (GDD) ← **#161**
  (branch `claude/project-thread-3cxhgm`, trabalho deste thread). Não faça merge sem a Marcia pedir.
- Antes de entregar, rode: `tools/ci_run.sh` com `check`, `sim_test --horas=24`, `play_test`,
  `physics_test` (veja `.github/workflows/verificar-cidades-vivas.yml`). Fotos: `xvfb-run`
  com `mesa-vulkan-drivers` (`tools/ragdoll_shots.gd`, `tools/interact_shots.gd`).
- **Regra fixa:** sempre que entregar algo, marque no `docs/gdd/PROGRESSO.md` e republique a
  página do GDD (artifact `9327f8f9-e134-46f4-a708-89126b4fdc3e`; fonte em `index.html` +
  `index.json` + `gdd/*.md`, marked via cdn.jsdelivr).
- Entregar exe Windows: export preset "Windows" (embed_pck), zip, partes de 20 MB, copiar
  para `D:\CidadesVivas\builds\vN\` (desde 16/12/2026 todo o desenvolvimento fica em
  `D:\CidadesVivas\`: código em `codigo\`, builds em `builds\`, dados pesados em `dados-gerados\`;
  as versões antigas ficaram em `C:\Users\fraga\Downloads\CidadesVivas-teste\`) (última entregue: v3; próxima v4). Página do GDD: última versão 1797425496-b230.

## Regras que não mudam (ActionGate, cap. 7.5)

- Crianças (≤12) intocáveis. Adolescentes (13–17) podem brigar, mas só desmaiam (nunca morrem,
  nunca são mutilados); arma, fogo, explosão, veículo e arremesso não os atingem.
- Romance, sedução, nudez, intimidade e lugares adultos: só adultos. Romance juvenil inocente
  só entre NPCs adolescentes, diferença máx. 2 anos, nunca com adulto nem com o jogador.
- Arte original sempre (nada copiado de outros jogos).

## 1. Física (feito na #161 e no PR do branch `claude/project-thread-qdan8c`)

Feito na #161: Jolt, `PhysProp`, carro empurra objetos e toma dano por velocidade, balanço da
carroceria, esbarrão faz cambalear, ragdoll básico, soco empurra objetos, pegar/largar/arremessar.

Feito no branch `claude/project-thread-qdan8c` (PR empilhado sobre a #161), com testes em
`tools/physics_test.gd` (passando) e `tools/check.gd` (passando):
1. Ragdoll volta para a animação sem pular (`Ragdoll.capture_pose`, `HumanAnimator.set_pose_from`)
   e a pessoa levanta animada de costas (senta, ajoelha, fica de pé) ou de bruços (flexão, de
   quatro, ajoelha). `Ragdoll.face_up()` estava invertido e foi corrigido.
2. Carro devagar (abaixo de ~11 km/h) empurra adulto, que cambaleia e cai acima de ~6 km/h
   (ação `empurrao_carro`, crime "agressao" se cair); criança e adolescente saem da frente.
3. `scripts/vehicles/chassis.gd`: suspensão por raio em cada roda (mola e amortecedor na
   carroceria) e pneus com curva que satura (derrapa no limite, freio de mão solta a traseira);
   tração e freio limitados pelo atrito do chão.
4. `scripts/world/breakable.gd`: vitrines (Plan.VITRINE vira vidro sólido e quebrável), cercas
   de restinga na praia (novo objeto `cerca_madeira`, 70 segmentos em `porto_aurora.json`) e
   hidrantes na calçada (a cada ~70 m) que esguicham. Carro, tiro, soco, pé de cabra e objeto
   arremessado quebram. Crime novo "dano" (Bus.broken -> GameRoot).
5. Chão em `Terrain.surface_at` / `Terrain.ground_at` (pavimento, terra, rocha, areia, areia
   molhada, lama; física em `data/config.json`, "chao"): andar a pé e dirigir mais lentos, roda
   patina, carro afunda, poeira. A água ficou com a frente da água (PR #163, Ocean).
6. `scripts/vehicles/body_damage.gd`: lataria amassa no ponto da batida (vértices da malha) e
   peças soltam por região (para-choque com placa, retrovisor, farol, lanterna).
7. Colisão em tudo: janelas agora têm colisão; o `check` percorre cada andar de cada prédio
   (piso em todo cômodo, parede/janela/vitrine/muro/grade bloqueando).
Pedidos da dona também feitos: só pega o que tem `"pegavel": true` em `objects.json`; encostar
não empurra, empurrar é andar contra o objeto por 0,35 s (`scripts/actors/foot_contact.gd`,
mais lento quanto mais pesado, sem tombar, vagas de sentar vão junto); parado perto de um apoio
o jogador debruça (parapeito/balcão), encosta na parede ou olha a beirada.

Falta:
- Rodar e conferir as fotos: `tools/physics_shots.gd` (não chegou a rodar até o fim; use
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run ...` se não houver mesa-vulkan).
  Ajustar as poses novas (levantar, debruçado, encostado, beirada, empurrar) olhando as fotos.
- NPCs também debruçarem/encostarem quando esperam; NPC andando mais devagar na areia.
- Vitrine quebrada não acende à noite (fica fora de `glass_meshes`).
- Resolver conflitos com a PR #163 (água) em `player.gd`, `npc_body.gd` e `vehicle.gd` no merge.
- Rodar `sim_test --horas=24` e `play_test` (não rodaram neste thread por falta de tempo).

## 1b. Veículos: colisão, chão e batidas (branch `claude/project-thread-6r28am`, PR sobre a v5)

Pedido do dono: "carros batendo em tudo, física e dano". Achado com `tools/drive_test.gd`
(piloto automático nas faixas) e corrigido:
- Costa Verde: lavoura em fileira e árvores nasciam no meio das vias (a ocupação só marcava as
  pontas de cada trecho; agora marca a cada 1,5 m) e até dentro da fatia de PA (`_plant` pula a
  fatia). Ponte: tabuleiro em caixas niveladas fazia degrau de ~2,4 m a cada 25 m; agora a caixa
  inclina com a via (`_seg_box`) e tem guarda-corpo com colisão. Túnel: era parede (caixa no
  fundo da boca + morro); agora o relevo fica sem colisão no corredor (`_in_tunnel`), com chão,
  paredes e teto, e o morro por cima preenchido em caixas. Ferrovia ficou como estava.
- `Vehicle`: caixa de colisão a partir do vão livre (meio-fio não é batida), altura e inclinação
  pelas rodas, queda com gravidade, batida por troca de momento com dano por Δv, `knock` em
  estacionado/trânsito (desliza; do trânsito vira destroço), giro na batida fora do centro,
  fumaça no motor. `BodyDamage`: peças soltam por soma de pancadas ≥ 2,5 m/s (raspada não solta).
- `Traffic._probe`: caixa arrastada pelo caminho (curvas e conversões), enxerga destroços.
- Criança na frente de carro rápido pula de lado na hora (`NpcBody.pushed_by_vehicle`).

Falta: carro dentro do túnel fica escondido pelo morro (sem recorte); motorista do carro batido
não desce; trânsito não desvia do destroço (fica na fila até ele sumir).
## 1. Física (feito: #161 e #176)

> **Na junção na main (2026-12-16):** a #176 e a #166 fizeram as mesmas coisas de física em
> paralelo. Ficou o código da #166 (mais os ajustes da #169), porque água, veículos com
> interior e gente realista já estavam montados em cima dele. Os arquivos de física da #176
> (`breakable.gd`, `body_damage.gd`, `vehicle.gd`, `player.gd`, `npc_body.gd`, `ragdoll.gd`,
> `human_animator.gd`, `terrain.gd`, `building_builder.gd`, `objects.json`, `check.gd`,
> `physics_test.gd`) não entraram, nem as ferramentas de foto `dent_shots` e `getup_shots`, que dependiam deles; o texto abaixo descreve a versão da #176 e serve de
> referência para trazer o que ela tinha a mais. Os retratos e o GDD da #176 entraram.

Feito na #176 (branch `claude/project-thread-jdv0r3`, empilhada sobre a #161): levantar do
ragdoll de costas/de bruços (`HumanAnimator` poses `levantar_*`), carro devagar empurra gente
(`NpcBody.car_nudge`), pneus com deriva e suspensão por roda (`Vehicle._tires`,
`_suspension`), quebráveis (`scripts/world/breakable.gd`: vitrines do térreo, `painel_vidro`,
`cerca_madeira`, hidrante que esguicha), piso (`Terrain.surface_at/ground`: areia, terra,
lama; `relevo.lama` no JSON da cidade), lataria (`scripts/vehicles/body_damage.gd`) e o
`check` conferindo colisão de cada andar. Fotos: `getup_shots`, `break_shots`, `dent_shots`.

Ideias que ficaram de fora: cerca de madeira ainda não foi colocada no mapa (só existe como
objeto); água mexendo no andar/dirigir está na frente da água; som de vidro e batida.

## 2. Retratos de diálogo (feito na #176, faltam as artes)

**Decidido pela dona:** busto semi-realista pintado (a primeira opção abaixo). Os retratos
passaram para outra frente; este item fica registrado só para ela.

A Marcia quer: ao falar com personagens da história, aparece **retrato + fala**. Ela perguntou
**qual estilo gráfico usar para gerar os retratos** e ainda não recebeu resposta. Proposta a
enviar e registrar no GDD:
- Busto semi-realista pintado, vista 3/4, luz quente, fundo da cidade desfocado.
- Expressões por personagem: neutra, feliz, brava, triste (mínimo).
- Moldura na paleta da UI (coral, teal, painel escuro); 512×512 PNG; nome do arquivo
  `retratos/<id_personagem>_<expressao>.png`.
Tarefas: escrever subseção "Retrato e caixa de fala" no cap. 20.2 (`docs/gdd/20-interacao.md`)
e a seção de retratos em `docs/ESTILO.md`; depois implementar a caixa de fala (UI) que lê o
retrato pelo id do personagem com fallback para silhueta. Moradores comuns sem retrato.
Caixa de fala pronta (`scripts/ui/dialogue_box.gd`, `hud.dialogue.show_line(id, fala,
expressao)`), elenco em `data/personagens.json`, GDD 20.2 e `docs/ESTILO.md` "Retratos" com a
proposta (busto semi-realista pintado). Foi feita uma pergunta à dona sobre o estilo; se ela
escolher outro, mudar só o texto do 20.2 e do ESTILO. Falta gerar os PNGs em
`assets/retratos/<id>_<expressao>.png` e ligar a caixa às conversas das missões.

## 3. Elenco e catálogo "Maré Alta"

Feito: anexos no GDD (#161), caps. 11 e 30 unificados (#176, tabela de mudanças no 11.8).
Falta:
1. (Feito) Arquivos no `index.json` da página do GDD, grupo "História", e página republicada.
2. Unificar caps. 11 e 30 com o material ampliado (nomes, idades, papéis; resolver conflitos
   a favor do material da Marcia, conferindo as regras de idade acima).
3. Atualizar o corpo da PR #161 (ragdoll, pegar/arremessar, soco em objetos, novos objetos
   soltos, docs Maré Alta).
4. Gerar o exe v4 e avisar a Marcia dos controles novos: E pega/larga (só objetos pegáveis),
   clique arremessa, andar contra um objeto empurra, parado perto de parapeito/parede apoia.
   Itens 2, 3 e 4 desta seção ainda não foram feitos (os créditos acabaram).
1. Republicar a página do GDD (artifact `9327f8f9-…`): a sessão da #176 não tinha acesso a
   esse artifact. Arquivos mudados: `gdd/11-elenco.md`, `gdd/20-interacao.md`,
   `gdd/30-historia-mare-alta.md`, `gdd/PROGRESSO.md`.
2. Gerar o exe v4 e copiar para `C:\Users\fraga\Downloads\CidadesVivas-teste\v4\` (precisa
   do computador da dona). Controles novos: E pega/larga e avança a fala, clique arremessa,
   soco empurra objetos e quebra vidro.

<!-- As tarefas de mapa e de água acrescentam as seções delas abaixo. -->
# Passagem de trabalho — Cidades Vivas

## Física da água

**Prompt para o próximo agente:** continue a física da água do Cidades Vivas no branch
`claude/project-thread-5oxlcx` (PR aberta em cima da #164, que está em cima da #163 e da #161). Leia `AGENTS.md`, `docs/gdd/12` (12.5)
e `docs/gdd/22` (22.4). Rode `bash tools/setup_godot.sh` e depois
`godot --headless --path . -- --tool=water_test` (tem de terminar com "água: tudo certo").

### O que já existe
- `scripts/world/ocean.gd` (`Ocean`, acesso por `Ocean.current`): mar inteiro. Na montagem calcula a
  profundidade e o **tempo de viagem da onda até a praia** (Dijkstra pela celeridade real) numa grade
  de 4 m; a fase do swell vem desse tempo, então a onda refrata, encurta e empina sozinha. Quebra
  quando altura > 0,78 × profundidade. Espraiamento, ondulação de vento (Gerstner), maré pelo
  `Clock`, correntes de retorno. API: `height_at`, `water_depth_at`, `normal_at`, `current_at`,
  `velocity_at`, `rip_mask`, `splash`, `add_wake`, `boat_step`, `car_step`, `set_condition`.
  Malha única que segue a câmera (1 m no centro, 8 m longe) e piso do mar além do relevo.
- `assets/shaders/water.gdshader`: a MESMA função de onda (mudou uma, mude a outra). Fase passada
  como (cos, sin) para não dar linha no salto de 2π; bilinear à mão no mapa do fundo.
- `scripts/world/floater.gd` (`Floater`): empuxo por pontos; o `Ocean` põe sozinho em todo
  `RigidBody3D` que entra na água. Densidade por meta `tipo_fisico` (tabela em `data/water.json`)
  ou `densidade`. Usa a gravidade do projeto (19,6), senão nada boia.
- `scripts/actors/swimmer.gd` (`Swimmer`): seco / andando na água / nadando, fôlego, afogamento,
  aviso de retorno. Ligado em `player.gd` (`_foot` e `_swim_frame`) e em `npc_body.gd` (pose
  "nadando" boia).
- `vehicle.gd`: `_boat_move` usa `Ocean.boat_step`; carro do jogador usa `Ocean.car_step`.
- `city_builder.gd`: o mar antigo virou `r.ocean = Ocean.build(...)`.
- Parâmetros em `data/water.json` (condições, maré, retornos, nado, densidades).
- Testes: `tools/water_test.gd` (CI, passo novo no workflow) e trecho do mar em `play_test`.
  Fotos: `xvfb-run ... -- --tool=water_test --out=/tmp/agua` (com lavapipe:
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`).

### Feito depois (branch `claude/project-thread-7ydhyn`, PR em cima da #163)
- Clima: `scripts/world/weather.gd` (`Weather`, `data/weather.json`). Sol/nublado/chuva/temporal
  trocando a cada 3–8 h de jogo, ressaca como evento raro (swell de longe, 12–36 h). O vento
  escolhe a condição do mar e chama `Ocean.blend_to` (90 s). A transição guarda a fase das ondas
  (`swell_off`, também no shader), então nada salta. Chuva liga `cv_wet` (chão e roupa).
- `scripts/world/beach_safety.gd` (`BeachSafety`): bandeira em cada posto (`Ocean.flag()`,
  tabela `bandeiras` em `water.json`) e vermelha na boca de cada retorno; balançam com o vento.
  Salva-vidas de plantão (emprego `salva_vidas` em `vigiar_praia`) corre, nada e reboca quem se
  afoga (jogador via `Swimmer.tow_to`, morador via `Person.swim`). Afogado com salva-vidas por
  perto acorda na areia (`revive_player`, chamado em `game_root.on_player_down`).
- `scripts/actors/npc_water.gd` (`NpcWater`, chamado no `npc_body.gd`): moradores entram andando,
  ficam no raso, fogem da onda grande, o retorno leva; quem sabe nada de lado, quem não sabe
  cansa e se afoga; bandeira vermelha tira todo mundo e impede de entrar (`sim_world._find_target`).
- `Swimmer`: roupa molhada até a altura que a água chegou (`soak`/`soak_h`, instance uniforms
  no `character.gdshader`), seca (mais rápido no sol, nunca na chuva), pistola molhada falha,
  celular no bolso vira `celular_molhado`. Fôlego numa barra azul embaixo da vida na HUD; o
  clima aparece ao lado da data.
- `water_test` cobre tudo isso; fotos do posto com bandeira e de um banhista molhado.

### Feito depois (branch `claude/project-thread-5oxlcx`, PR em cima da #164)
- Visual da água (`water.gdshader`): a água agora é opaca e o fundo entra só pela refração, com
  absorção por canal (`absorb`, o vermelho some primeiro) e turvação (`turbidity`). Isso acabou
  com a **faixa escura na borda do relevo** (o fundo aparecia duas vezes, pela refração e pela
  transparência). Brilho do sol com aspereza de Cox-Munk pelo vento (sem manchas estouradas),
  `SPECULAR` 0,36 (F0 da água). Conferido só no lavapipe.
- Anéis de chuva na água (uniform `rain`, vem do `WeatherFx`) e modo `still` (lago, piscina, rio:
  sem swell nem mapa de fundo, `flow` arrasta as ondinhas). O `costa_verde.gd` da frente do mapa
  já passa `still = 1.0`: esse uniform agora existe.
- `scripts/world/weather_fx.gd` (`WeatherFx`, ligado no `game_root`): roda depois do `SkyRig` e
  fecha o céu (sol mais fraco, céu cinza, menos saturação), neblina na chuva, gotas em volta da
  câmera (GPUParticles). Quantidades em `data/weather.json`, campo `visual`.
- Bandeira com pano de verdade (`flag.gdshader`, plano subdividido que ondula pelo vento).
- `scripts/world/water.gd` (`Water`): porta única para toda água (`Water.at(x, z)` devolve o
  `Ocean` ou um `WaterBody`); `Swimmer` e `Floater` usam essa porta. `Ocean.bed_at` e
  `Ocean.splash_fx` novos.
- `scripts/world/water_body.gd` (`WaterBody`): piscina (lado raso e fundo), lago (contorno, fundo
  pela margem ou pelo relevo via `bed_fn`) e rio (linha do centro `[x, z, nível, largura]`, calha
  e correnteza mais forte no meio). Mesma interface do mar; registra sozinho em `Water`.
- Mergulho (`Swimmer.DIVE`, segurando "agachar" no fundo): desce até 2,6 m ou perto do fundo, gasta
  o ar (apneia de 40 s, barra mais clara na HUD), bolhas na superfície; sem ar sobe à força.
- Moradores: roupa molhada na água e na chuva, secando (`NpcWater.wet_clothes`, meta "molhado"
  na Person). Afogamento: decisão da dona — **adulto sem resgate a tempo morre afogado**;
  criança e adolescente a onda joga para o raso (`npc.afogar_s` em `water.json`).
- `water_test` cobre tudo isso (piscina, lago, rio, mergulho, afogamento, roupa do morador, céu).

### O que falta (em ordem)
1. Conferir numa GPU de verdade: cor rasa/funda (`absorb`, `turbidity`), brilho do sol, anéis de
   chuva, gotas, céu fechado, pano da bandeira, roupa molhada. Não houve tempo de tirar fotos do
   que entrou nesta PR (rode `water_test --out=...` com lavapipe e acrescente fotos de chuva).
2. Ligar os rios e lagos do mapa novo (`costa_verde.gd`, frente do mapa) ao `WaterBody.river` /
   `WaterBody.lake` para nadar, boiar e a correnteza funcionarem lá; o `flow` do shader hoje é um
   só por material (rio que faz curva precisaria da direção por vértice).
3. Ressaca invadindo o calçadão e quiosques fechando (cap. 12.4); aviso do tempo na TV/rádio.
4. Corpo de afogado: hoje vai ao fundo deitado; boiar depois de um tempo, achado na areia, notícia.
5. Surf usando a mesma onda (cap. 15): prancha, remar, pegar a onda na zona de quebra
   (`eval_wave` já dá fase, quebra e inclinação). Mergulho com equipamento, naufrágio, peixes.
6. Piscinas nos prédios (clube, hotel, casa rica) com `WaterBody.pool` e azulejo no fundo.

### Cuidado
- Outras tarefas mexem em física geral, mapa e gráficos: mantenha as mudanças em `player.gd`,
  `vehicle.gd`, `npc_body.gd`, `sim_world.gd`, `hud.gd`, `game_root.gd` e `city_builder.gd`
  pequenas (são só ganchos).
- A área do mar vem de `relevo.mar_area` na cidade (opcional) ou de `water_z`; o mapa novo pode
  passar `mar_area` para cobrir o litoral todo.
# HANDOFF — trabalho em andamento para o próximo agente

## Mapa e gráficos

> Prompt para o próximo agente. Siga sozinho, na ordem. Responda e escreva commits em pt-BR.
> Branch: `claude/project-thread-an0np9` (continua a `claude/project-thread-tyqlwi`) (feito em cima da branch da PR 159,
> `claude/project-thread-hc4tir`). Leia antes `AGENTS.md`, `docs/ARQUITETURA.md` e
> `docs/gdd/01-mundo-e-cidades.md` (+ `docs/gdd/cidades/*.md`).

### Objetivo (pedido da dona, Marcia)

"Monte a base de todo o mapa do jogo + refinamento dos gráficos." O mapa é o estado inteiro de
**Costa Verde** (5 cidades + zona rural, ~1.450 km² de terra) num mundo contínuo, com cara de
mapa de verdade (litoral orgânico, ilhas, rios, lagos, serras, rodovias, bairros), nunca um
"quadradão". Referência de realismo: mapas de jogos de mundo aberto atuais, mas a geografia é
100% própria e segue o GDD. A fatia de Porto Aurora feita à mão (`data/cities/porto_aurora.json`)
continua no meio, e o mapa gerado encosta nela.

### O que já está pronto (commitado)

| O quê | Onde |
|---|---|
| Geografia escrita à mão (km): litoral, ilhas, relevo (âncoras, serras, morros), 8 rios, 4 lagos, regiões de bioma, as 5 cidades com bairros/estilos/avenidas, 11 vilas, 16 rodovias, balsas, ferrovia, marcos, fronteira | `data/world/costa_verde.json` |
| Gerador offline (Python 3 + numpy, scipy, pillow): relevo, litoral fractal, rios com meandro e vales, lagos, perfil das rodovias com pontes, estradas vicinais, biomas, ruas e lotes de cada bairro | `tools/world/bake_world.py`, `cityplan.py` (estilos de bairro, lotes, superquadras), `geo.py`, `noise.py`, `maprender.py` (imagem do mapa estilo GTA com nomes) |
| Dados gerados (não editar à mão; rodar o gerador) | `data/world/relevo.dat` (PNG RGBA 20 m/px: R,G altura 16 bits de -100 a 1900 m; B = bioma&31 + bandeiras 32 via, 64 água, 128 urbano; A = bairro), `vias.dat` ("CVV1", pedaços de via ≤160 m + índice por célula de 250 m), `predios.dat` ("CVP1", 24 bytes por prédio + índice), `mundo.json` (bairros, cidades, rios, lagos, ilhas, marcos, nomes), `mapa.dat` (imagem do mapa) |
| Plantas por espécie e o que nasce em cada bioma | `data/world/vegetacao.json`, malhas em `scripts/world/costa_verde/vegetation.gd` |
| Leitura dos dados no jogo (altura, bioma, bairro, vias e prédios por célula, nome do lugar) | `scripts/world/costa_verde/world_data.gd` (`WorldData`) |
| Montagem de uma célula de 250 m em thread (relevo com saias, vias com calçada/meio-fio/pontes/trilhos, prédios por tipo, plantas, postes, caixas de colisão) | `scripts/world/costa_verde/world_cell.gd` (`WorldCell.build`), `geo_buf.gd` (`GeoBuf`) |
| Carregador de células em volta da câmera (WorkerThreadPool, 5×5 células, mar que segue a câmera, rios e lagos, colisão por HeightMapShape3D + caixas + troncos) | `scripts/world/costa_verde/costa_verde.gd` (`CostaVerde`) — **escrito, ainda não ligado nem testado** |
| Shaders novos | `assets/shaders/terrain_world.gdshader` (chão por bioma lendo `relevo.dat`), `road.gdshader` (asfalto com faixas, terra, trilhos, calçadas), `facade.gdshader` (janelas que acendem à noite, lojas, telhados, raio-x perto do jogador) |

Números do último assado (~400 s em resolução cheia): 16 rodovias, ~6.100 ruas, 123 vicinais,
~255 mil prédios (115 mil barracos, 52 mil casas, 31 mil palafitas...). Por cidade: Nova Paulânia
88 mil, Ribeira do Norte 63 mil, Porto Aurora 58 mil, Planalto Central 31 mil, Serra Azul 11 mil.

Para assar de novo: `pip install numpy scipy pillow numba` e
`python3 tools/world/bake_world.py` (rápido, sem saída: `--rapido`; só imagem: `--preview`).
A imagem com nomes sai em `/tmp/mapa_nomes.png`.

### Convenções que não podem mudar sem mexer nos dois lados

- Metros, x = leste, z = sul (norte = -z). Origem = centro da fatia de Porto Aurora
  (retângulo x -260..260, z -260..200). Células de 250 m alinhadas em 0.
- Classes de via: 0 rua, 1 avenida, 2 viela, 3 rodovia, 4 rodovia dupla, 5 estrada de terra,
  6 ferrovia, 7 pista de avião, 8 vicinal, 9 passarela (`WorldData.HALF_WIDTH`).
- Biomas: 0 oceano ... 17 bananal (enum em `world_data.gd` = `BIOMAS` no gerador).
- Prédio: frente = +Z local virada para a rua; `w` no X local, `d` no Z local;
  `Basis(UP, rot)`. Tipos na ordem de `tipos_predio` do `mundo.json`.
- Fachada (`facade.gdshader`): COLOR.rgb parede, COLOR.a = comprimento/100; UV em metros;
  UV2.x = estilo (+32 = face da frente), UV2.y = semente/altura do andar.

### Feito nesta rodada (branch `claude/project-thread-an0np9`, em cima da `tyqlwi`)

- Tudo compila e roda no Godot 4.7.2; `--tool=check` passa ("tudo certo").
- Vias estavam invisíveis (triângulos virados para baixo) e lagos idem: corrigido o sentido.
- A Ferrovia de Carga abria um cânion de 370 m em Nova Paulânia. O assador agora marca túnel
  (bandeira 4 por ponto, `WorldData.V_TUNNEL`) quando o corte passa de 18 m; o relevo não é
  cavado ali e o jogo desenha boca de túnel (`WorldCell._portal`) e não desenha a via dentro.
  Rampas máximas mais realistas (rodovia 10%, terra 20%, vicinal 22%, trilho 4,5%). Ainda sobram
  29,7 km de túnel (quase todo na ferrovia, que sobe a serra): dá para rever o traçado dela no
  `costa_verde.json` ou aceitar.
- Mapa reassado com isso (`data/world/*.dat`, `mundo.json`).
- Relevo distante: malha grossa (100 m) do estado inteiro por baixo das células, some onde já há
  célula (`hole_a`) e na fatia de PA (`hole_b`). Vista do alto não tem mais buraco.
- Colisão do relevo virou `ConcavePolygonShape3D` (sem escala; funciona no Jolt).
- Chão urbano por estilo de bairro (`district_kind_tex` no `terrain_world.gdshader`): favela
  com terra e cimento, centro calçado, gramado nos bairros nobres, pátio industrial.
- Água nova `assets/shaders/water_world.gdshader` para rios (correnteza ao longo do leito),
  lagos e mar aberto: sem as bolinhas repetidas de espuma, Fresnel, turbidez por cor. O
  `water.gdshader` NÃO foi mexido, porque a frente da água (PR 163, `nni5sv`) reescreve ele.
- Ligado no `game_root.gd` (só acréscimos): `costa` criado depois do `CityBuilder.build`,
  foco, postes, `place_name`, tecla M (ação "mapa") abre `StateMap` (`scripts/ui/state_map.gd`:
  arrastar, zoom no mouse, nomes, rodovias, jogador, ruas e prédios das células de perto).
- `tools/preview_world.gd`: fotos em vários lugares (`--lugares=`, `--esconder=rios,lagos`) ou
  `--medir` (tempo por célula, sem tela). Medido: montar 40–65 ms por célula na thread, virar nó
  5–10 ms na thread principal (ok para 40 m/s).

### Feito na rodada do mapa detalhado (branch `claude/project-thread-mphh09`, em cima da `an0np9`)

Pedido do Murilo: mapa inteiro com detalhe e realismo extremos, sem limite de tamanho ou escopo.

- **Relevo com erosão fluvial** (`tools/world/terra.py`, numba): o relevo autoral vira "alvo" e a
  erosão (stream-power implícito com relaxação, priority-flood, D8 sorteado) cava vales e
  espigões até o equilíbrio. `IT` e `KDT` no ambiente mudam iterações e força.
- **Córregos** tirados da vazão acumulada (`build_creeks`): 175 (672 km), com nome
  ("Córrego/Ribeirão ..."), leito cavado e mata ciliar.
- **Ruas por campo de direções** (`tools/world/streets.py`, numba): linhas de fluxo espaçadas
  seguindo curva de nível, margem d'água, avenidas autorais e ângulo do bairro. Pontes sobre
  córrego e rio (bandeira 2 por ponto), fecho de anel, sem espiral. `_grid_lines` do
  `cityplan.py` ficou sem uso.
- **Mancha urbana orgânica**: distância com ruído e fita ao longo das rodovias, bairros por
  Voronoi distorcido, encosta íngreme fica de fora.
- **Nomes de rua** (`tools/world/nomes.py` + `data/names.json`): gente com título, santos, datas,
  árvores, aves, pedras, estados; becos e travessas na favela. ~7 mil nomes.
- **Áreas** (`areas` no `mundo.json`, `WorldData.areas_in_cell`, `WorldCell._area`): praças
  (coreto, chafariz ou monumento, bancos, postes), campos de terra e de grama com traves,
  cemitérios murados com capela e túmulos (terreno reservado ANTES de traçar as ruas, em
  `_reserve`), escolas muradas, rodoviárias. O relevo é nivelado embaixo de campo e rodoviária.
- **Campo**: glebas com talhões retangulares girados, pivôs centrais, desmate em espinha de peixe
  na Amazônia, vicinais com três gerações de ramal, cerca de arame ao longo das estradas rurais
  (`_rural_fence`).
- Minimapa ligado ao mapa do estado (`hud.gd`, uma linha). `preview_world` ganhou
  `--ponto=nome:x:z:zoom[:yaw[:hora]]`. `tools/world/zoom.py` desenha planta de perto a partir de
  `--despejo arquivo.pkl` do assador.
- Nomes reais trocados: a avenida da orla de Porto Aurora virou "Av. Almirante Teodoro Brandão";
  em `costa_verde.json` saíram Conselheiro Nébias, Ana Costa, Vinte e Três de Maio, Radial Leste,
  Eixo Monumental e Eixo Rodoviário.
- Último assado (~370 s): 15.115 ruas, 343 mil prédios, 332 praças, 147 escolas, 29 campos,
  7 cemitérios, 4 rodoviárias. `--tool=check` passa.

Falta refinar: mancha de Nova Paulânia ainda arredondada; bordas de bioma um pouco geométricas;
campo visto de longe fica lavado e os pivôs mal aparecem; túmulos sem colisão.

### Feito na rodada praias + estradas (branch `claude/project-thread-mphh09`, base `main` 18ed012)

- Praias: `info["beach_w"]` (55 a 130 m, ruído) no `bake_world.py`; o `cityplan.py` recua a
  cidade atrás da areia (menos porto/industrial/palafitas/aeroporto). `build_beaches()` grava
  `praias` no `mundo.json`: `{nome, urbana, pts:[[x,z,nx,nz,w,urb]]}` a cada 24 m (42 praias,
  112 km, 10 urbanas). Formato combinado com a frente do surf: não mudar.
- Jogo: `WorldData.beach_points_in_cell()`; `WorldCell._beach()` põe calçadão contínuo, meio-fio,
  postes, coqueiros, ducha, lixeira, quiosque, posto de guarda-vidas, rede de vôlei, guarda-sóis
  com cadeira/canga/isopor; praia rural tem coqueiro, canoa perto de vila, tronco, quiosque rústico.
  Shader `terrain_world.gdshader`: areia seca, pegadas, ondulação, linha de maré e de sargaço,
  faixa molhada, conchas, restinga.
- Banhistas: `region_sim.gd` `_plan` manda gente à praia (fim de semana 55%, dia útil 18% no
  fim da tarde), troca para roupa de praia (`_dress(lk,"praia")`), sempre com parte de cima em
  mulheres e menores.
- Estradas: `build_links()` liga cada vila (asfalto se r>=0.3, senão terra) e cada marco
  (farol, cachoeira, mosteiro...) à malha; rodovia que acabava a menos de 700 m de cidade segue
  como avenida até o centro. Traçado pelo Dijkstra `terra.route` (custo por rampa ao quadrado,
  água, mar, cidade). Nome: `_art()` usa do/da para substantivo comum e "de" para nome próprio.
- Vicinais (estrada de fazenda) não ganham túnel: cortadas 3 pontos antes do primeiro túnel.
- Pontes de rua sem perfil: `WorldCell._anchor_bridges()` ancora o tabuleiro no chão do jogo nas
  cabeceiras.
- `drive_test.gd` desliga o trânsito da região (`region_traffic`) para medir só a via.
- Bug corrigido em `costa_verde.gd` `_multimesh_buffers`: `(dict[k] as PackedFloat32Array).append`
  escrevia numa cópia e os grupos de plantas ficavam vazios.

Estado do `drive_test` (16/12, 22:30 UTC): passa inteiro (fatia 590 m sem batida; 3 pontes de rua,
4 túneis e 14 vias comuns sem batida). Correções desta etapa:
- O assado punha o tabuleiro inteiro da ponte de rua na altura do vão (até 7 m acima do chão
  logo no primeiro ponto). `WorldData.anchor_bridges()` (antes `WorldCell._anchor_bridges`) agora
  limita a rampa a 10% (`BRIDGE_GRADE`) a partir de cada cabeceira, nunca abaixo do chão + 0,4 m,
  e usa `data.height()` (antes cada célula usava o próprio chão e a mesma ponte saía com duas
  alturas na divisa). O `drive_test` usa a mesma função para medir "fora da via".
- `WorldCell._road`: caixa de colisão em rampa no trecho chão→tabuleiro das vias sem perfil.
- Praias dentro da fatia de Porto Aurora (retângulo + largura + 60 m) não ganham móveis
  (o quiosque caía em cima da rua da fatia).
- `drive_test`: sorteio das pontes fixo (`seed(11)`), e desliga moradores e carros do mapa gerado.
- O `ci_run.sh` ainda marca "erro durante a execução" por vazamento de RID na saída (já
  acontecia na main); o código de saída do teste é 0.
Melhoria futura: fazer a rampa já no `bake_world.py` (perfil das pontes de vias sem perfil),
para o mapa 2D e o jogo baterem.

### Mapa menor e caprichado: recorte A (21/12, branch `claude/project-thread-mphh09`, base main 44c7b443)

Pedido do Murilo: reduzir o mapa e caprichar muito mais, com jogos de mundo aberto como régua.
Ele escolheu o recorte A (GTA 5 ~80 km²): Porto Aurora, Capim-Santo, orla e serra.
- `data/world/costa_verde.json` ganhou o bloco `recorte` (`retangulo_km` [-5, -7, 6.5, 3],
  `margem_km` 2.5, `metros_por_pixel` 10). Tirar o bloco volta ao estado inteiro.
- `bake_world.py` `apply_crop()`: limites = retângulo + margem; divisa jogável = retângulo; saem
  cidades, vilas, marcos, lagos, ilhas e balsas de fora. Fora da divisa o chão sobe em serra
  (`build_terrain`, "borda do recorte"): o mapa vira uma bacia entre serra e mar e as rodovias
  saem em túnel. `cityplan._playable()`: cidade e vila só a 250 m para dentro da divisa.
- `dunas.py` aceitava só grade de 20 m; agora qualquer `res`.
- Assado: ~2 min, 83 mil prédios (Porto Aurora + Capim-Santo), 3.075 ruas, 16 praias.
  `--tool=check` e `--tool=region_test` passam.

Segunda etapa (22/12, mesma branch, PR 255):
- Divisa no jogo: `mundo.json` meta `divisa` (polilinha a cada 40 m) e `world_cell._border_wall()`
  (parede invisível de 900 m). Rodovias cortadas 60 m antes da divisa, nunca dentro de túnel;
  vicinais só com 90% dentro.
- **Via Expressa da Aurora** (CV-101E, `elevado: true` no JSON): `road_profile(elevado=True)` põe o
  tabuleiro 9 m acima do chão (`ELEVADO_VAO`), rampa de 320 m nas pontas, vira túnel onde o perfil
  corta o morro (Morro do Farol, ~390 m). 7,6 km, 6,5 km elevados. Prédios a menos de hw+6 m do eixo
  saem (958). O `cityplan` ignora a elevada (rua passa por baixo).
- Bocas de túnel: `refine_tunnel_mouths()` põe pontos a cada 5 m na boca e o túnel começa onde o
  morro tem 7 m (`PORTAL_COBERTURA`) em cima; `fix_tunnel_mouths()` depois de todo o mexe-mexe no
  chão vira corte aberto o que ficou raso. No jogo: rampa de colisão do asfalto até o piso do túnel
  (o piso ficava 11 cm acima e o carro batia) e `_in_tunnel` sem o círculo em volta das pontas
  (abria buraco no corte depois da boca).
- `terrace_lots()`: chão de cada lote num patamar (porta alta na ladeira caiu de 13,5% para 8,1%
  dos prédios com mais de 2 m). Ponte de rua: rampa sai 0,4 m de dentro do chão.
- Fatia ligada ao mapa: ruas de `porto_aurora.json` vão até a borda do retângulo da fatia e
  `cityplan._slice_exits()` puxa uma rua de 160 m para fora em cada saída (mesmo nome);
  `ligar_pontas` aceita rua (não só avenida) na emenda. As 10 saídas ligam (ver `ligacoes.json`).
- `gps_test`: pontos do mapa antigo trocados pelas saídas da fatia.
- Testes verdes em 22/12: check, play_test, gps_test, drive_test (fatia e Costa Verde, 4 túneis
  e 3 pontes da via expressa). O erro de índice em `calendar_events.gd:31` no log é de outra frente.
- O Murilo pediu (21/12) autódromo de F1, aeroporto, zoológico, campings, fazendas, cidadezinhas,
  bairros com cara própria, orla e praias caprichadas, trilhas, cachoeiras, rios e lagos. Uma sessão
  no PC dele fez autódromo/aeroportos/zoológico/campings no branch local `claude/cv-costa-capricho`
  (commit 4b24bc35, sem push), mas sobre o mapa inteiro: autódromo e aeroportos ficaram perto de
  Nova Paulânia e Planalto, fora do recorte. Se esse branch subir, trazer os lugares para dentro.
  O fio dos prédios (PR 266) faz o aeroporto por dentro a partir de um prédio "terminal" (17) com
  ~320x60 m e 3 andares.

Terceira etapa (22/12, mesma branch, PR 255): lugares grandes e cidade com lógica de cidade real.
- Fonte: lista `lugares` em `costa_verde.json` (tipo, nome, rua, centro em km, w/d em km, rot).
  Código do gerador em `tools/world/lugares.py`: `flatten` (aplaina, duas passadas: antes das vias
  e no fim do bake), `roads` (pistas), `contents` (prédios e áreas), `settle` (lugar fora da cidade
  procura chão plano num raio de 1,5 km, longe de vias e dos outros lugares). Dentro da cidade quem
  monta é `cityplan._lugares` (reserva o retângulo, avenida em volta com o nome de `rua`).
- Autódromo (Ponta Dourada, centro 5000,-280): traçado de 3,9 km com curvas de raio real
  (`TRACADO` + `_fillet_loop`), classe PISTA_AVIAO com largura 15 m (hw 7 no jogo), Pista dos Boxes,
  4 boxes, torre, centro médico, paddock, largada (4950,50), 6 arquibancadas (áreas). Sentido da
  corrida: +x na reta dos boxes.
- Aeroporto (oeste, centro -3750,-1300): pista de 45 m ao longo de z, taxiway, pátio com aviões e
  fingers, terminal tipo 17 de 320x60 m e 3 andares, torre, 4 hangares, estacionamento. A CV-101E
  agora começa a leste do aeroporto.
- Zoológico (-1450,-3300): muro, portão, caminhos, 8 recintos (`especie`, `lago`), bilheteria,
  veterinária e lanchonete. Campings Recanto da Serra e Pedra do Sol (barracas, mesas, fogueiras).
- No jogo: `scripts/world/costa_verde/lugares_render.gd` desenha as áreas desses tipos e a pista
  (zebras, caixa de brita, guard-rail com colisão, pintura de pista de pouso). `world_cell._area`
  chama `LUGARES.area()` primeiro; `_road` chama `LUGARES.pista()` na classe PISTA_AVIAO.
- Contrato com o fio dos prédios: área grande com `nome` e lista `predios` [{uso, c}]. Arquibancada
  é área, não prédio.
- Cidade real (pedido do Murilo, 22/12): `cityplan._arterials` liga os centros de bairro com
  avenidas (árvore mínima da triangulação + 1/3 dos atalhos; não sobe favela, não cruza água larga
  nem ladeira). Lote em avenida vira comércio (45%) ou prédio (20%, se o bairro tem prédio).
  Bairro novo **Centro Empresarial** (`torres`, 550,-720, no fim da lista para não mudar os ids) e
  campo `centro` da cidade: a altura dos prédios cai com a distância do centro (`cbds`, 1,4 km).
  Avenida autoral não passa da divisa jogável (`_inner`, 60 m). Perfil de acabamento do bairro novo
  em `data/world/cidades/porto_aurora.json` (o `revestimentos.py` exige um por bairro).
- `estradas_test`: os pontos fixos do mapa antigo saíram; agora confere os cruzamentos da própria
  geração (leito no meio e nenhuma calçada). `drive_test --ids=1,2,3` repete só as vias que falharam.
- `calendar_events.gd`: índice do bairro é 1-based (dava erro fora da lista com 23 bairros).

- Orla (22/12, depois): `cityplan._beira_mar` traça a avenida beira-mar acompanhando a praia (linha
  da costa suavizada, deslocada `beach_w + 16 m` para dentro; só em bairro de orla/residencial, sem
  costão, longe 120 m de outra avenida). Esquina de bairro residencial vira comércio (38%).
  Os morros da fatia feita à mão continuam para fora dela (`info["pa_morro"]`: sem cidade, bioma
  mata); antes a cidade gerada aplainava tudo e deixava um degrau reto na divisa da fatia. Na foto
  o morro de fora ainda sai com cor de terra (material do chão em ladeira, frente das texturas).
- drive_test (22/12, último bake): 1 de 21 vias com batida leve (via 3277, ponte de rua curta logo
  depois de um cruzamento em 3110,-1790: degrau de 0,9 m em 8 m na entrada da ponte). Falta suavizar
  a rampa quando a ponte começa colada no cruzamento. `physics_test` falha também na main (não é do mapa).

- Fim do dia 22/12 (Murilo pediu para encerrar e seguir depois):
  - Estrada do Capim-Santo estava 745 m acima do chão: o perfil das rodovias agora usa só o trecho
    dentro do recorte (túneis caíram de 64 km para 3,7 km).
  - Arquibancada da reta oposta do autódromo recuada para (0,-262) local, 25 m do eixo (o fio dos
    carros, PR 264, achou ela fechando a pista; conferir com `--tool=corrida_test --so=mapa`).
  - Praças: `cityplan.spot(max_relief=4)` evita ladeira e `level_plazas()` nivela num plano de
    até 3% (12 niveladas). O desenho de dentro das praças é do fio "Refazer os parques e praças"
    (`praca_render.gd`); este fio só decide lugar e tamanho.
  - `revestimentos_test` e `natureza_test` (das texturas) estavam com pontos do mapa antigo:
    o de revestimentos agora procura calçada perto do centro de 5 bairros; o de natureza exige
    mata, pasto, mangue e areia (o recorte não tem amazônia, cerrado, cana nem restinga). Os dois
    passam. drive_test do último bake (CI em 186c269b): falham a via 2664 (ponte de rua, carro preso) e a 940 (avenida, batida leve); repetir com `drive_test --so=costa --ids=2664,940 --verbose` e corrigir a rampa da ponte.
  - Texturas do PC: o branch `claude/cv-costa-capricho` (a33fc69c) foi enviado ao GitHub em
    22/12 com o aval do Murilo; o fio das texturas decide o que entra (a PR 273 também refez ruas
    e calçadas). O commit 4b24bc35 (autódromo etc. no mapa antigo) não deve entrar.
  - Campo: o recorte tem pouco pasto (quase tudo mata/eucalipto na serra) e só ~10 sítios.
    Próximo passo: fazendas e cidadezinhas no norte do recorte, restinga atrás das praias de fora
    da cidade, lagoa e cachoeira com nome dentro do recorte (hoje só fora), depois trilhas.

Falta (em ordem): bairros com cara própria (mais nuance por estilo); orla e praias; campo com
fazendas e cidadezinhas; trilhas, cachoeiras, rios e lagos (o bake já planta 353 trilhas e 38
cachoeiras: conferir nas fotos); viadutos em cruzamentos de avenida. Sem pesar mais.

### Próximos passos (na ordem)

1. Rodar o jogo de verdade (`play_test` ou `godot --path .`) e sair da fatia a pé e de carro:
   conferir que o jogador não cai pelo relevo nas células novas e que a câmera acompanha.
2. Fotos com `preview_world` em todos os lugares (lavapipe: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`)
   depois das correções acima; ainda não foram vistas: água nova, chão por bairro, relevo distante,
   bocas de túnel.
3. Minimapa: chamar `StateMap.draw_world(self, game.costa, origin, game.player.global_position)` no
   `MiniMap._draw` do `hud.gd` logo depois do `draw_set_transform` (antes do `draw_texture` da fatia).
   A função já existe; falta só essa linha.
4. Densidade: favelas e barracos estão espalhados demais na grama (pouca viela visível);
   apertar o estilo `favela` no `cityplan.py` e assar de novo. Mata com poucas árvores por célula
   (subir densidade em `vegetacao.json`, conferir tempo).
5. Céu: `sky_rig.gd` (neblina de distância e cor por hora) para esconder a borda do relevo distante.
6. Quando a PR 163 (água) entrar: o `Ocean` dela cobre a fatia de PA; ligar `hole` do
   `water_world.gdshader` no mar do `CostaVerde` com o retângulo do mar dela (hoje o
   `setup` apaga o nó "mar" da fatia, que lá não existe mais).
7. Atualizar `docs/ARQUITETURA.md`, `docs/ESTILO.md`, `docs/CONTEUDO.md` e marcar no
   `docs/gdd/PROGRESSO.md` (vem da PR 161) os itens do Marco 1 "Mundo e streaming".
8. Juntar a branch da PR 159 (`hc4tir`) e, se já entrou, a `main`; rodar `--tool=check`.
9. Exportar para Windows (o `export_presets.cfg` não vai para o git; o filtro de arquivos
   precisa incluir `*.json,*.dat`) e entregar na pasta da dona
   `C:\Users\fraga\Downloads\CidadesVivas-teste\`.

### Cuidados

- Não mexer em `vehicle.gd`, `player.gd`, `action_gate.gd`, `sim_world.gd`, física e capítulos
  de Segurança/Interiores/Física do GDD: são da outra frente.
- Visual 100% próprio, nada de mapa ou nome copiado. Nomes de lugar sérios e críveis.
- Não commitar `.godot/`, `*.import`, `build/`.

## Gente realista (anatomia nova) · branch `claude/project-thread-we5vc8`, em cima da v5 (`9enadx`)

Pedido do Eduardo: geometria e anatomia realistas para todo tipo de NPC (idades, corpos, origens).
O trabalho parou no meio a pedido dele; o PR é rascunho. Continue no mesmo branch.

### O que está pronto (commitado)

- `scripts/actors/body/bones.gd`: esqueleto de **60 ossos** (19 de antes, nos mesmos índices, +
  mandíbula, olhos, pálpebras, sobrancelhas, cantos da boca, dedos dos pés e 3 falanges por dedo
  da mão). `human_builder.gd` reexporta as constantes antigas (`HumanBuilder.CABECA` etc.).
- `body/rig.gd`: proporções por idade (tabelas de 1 a 18 anos), sexo, puberdade, genes, gordura e
  músculo; `joint_positions` dos 19 ossos principais.
- `body/anatomy.gd` (`class_name Anatomy`) + `data/anatomy.json`: genes do corpo (21) e do rosto
  (25), ancestralidade por cidade, cor de pele por melanina, tipo de fio, cor de olho, herança dos
  pais, curvas de crescimento, encolhimento na velhice, efeito do trabalho. `Anatomy.derive(p)`
  completa qualquer aparência antiga com uma semente estável. **Ainda não está ligado no
  `sim_world.gd`** (ver abaixo).
- `body/body_cage.gd`: corpo contínuo (tronco, pescoço, braços, pernas) por gaiola de ~500 pontos
  subdividida 2x por Catmull-Clark; topologia, pesos e LODs calculados uma vez (`topo()`, ~0,2 s).
  Gordura e músculo por região, busto, glúteo, gravidez, folga e caimento da roupa.
- `body/head_mesh.gd`: cabeça esculpida emendada no anel do pescoço (zíper), 13 linhas-chave +
  relevo (nariz, lábios, queixo, arcada, maçãs, sulcos), órbitas, globo ocular com íris no shader,
  pálpebras (a de cima no osso da pálpebra, para piscar), cílios, orelhas. `Head.landmarks(j)` dá a
  posição dos ossos do rosto.
- `body/hair_mesh.gd`: calota de cabelo da linha da raiz ao topo, cortina nos cortes compridos,
  rabo, coque, tranças; liso/ondulado/cacheado/crespo mudam volume e cachos.
- Roupa em camadas: `MeshOut.set_layers` + `character.gdshader` (material 8) cortam gola, alça,
  manga, barra, lábios, sobrancelha, barba e couro cabeludo por pixel. Material 9 = pelo curto.
- Ferramentas: `tools/anatomy_test.gd` (36 pessoas, malha válida; no CI) e
  `tools/preview_anatomy.gd` (`--so=corpo|rosto|cabeca --quem=5,6`).

### O que falta (em ordem)

1. **Desempenho (urgente antes de juntar):** montar uma pessoa leva ~90 ms aqui no contêiner
   (corpo ~25, cabeça ~55, cabelo ~10). O `npc_manager` monta até 2 por 0,12 s na thread
   principal: vai engasgar. Fazer a montagem em segundo plano (`HumanBuilder.build_arrays` já não
   mexe em nó; `warm_up()` na thread principal; `WorkerThreadPool` no `npc_body.gd`, o corpo antigo
   fica invisível até chegar) e otimizar `head_mesh.gd` (`_relief` e `_paint` leem o dicionário `q`
   a cada vértice: tirar para variáveis locais num laço só).
2. **Mãos com dedos e pés/calçados:** hoje ainda são as peças antigas (`_hand`, `_foot` no
   `human_builder.gd`). Plano: palma ligada ao anel do pulso (`Cage.row(Cage.FAM_A, lado, 8.0)`,
   32 pontos), dedos em tubo com 3 falanges nos ossos `Bn.finger(s, f, seg)`, unhas pela camada de
   cima; pé ligado ao anel do tornozelo (`Cage.row(Cage.FAM_L, lado, 8.0)`, 40 pontos) com tênis,
   sapato social, chinelo com dedos e bota. Acertar a posição dos ossos dos dedos em `all_joints`.
3. **Ligar na simulação:** em `sim_world._make_person` usar `Anatomy.generate(rng, sexo, idade,
   mãe, pai, cidade)` (guardar `corpo`, `rosto`, `textura`, `olhos_cor`, `melanina` na pessoa e
   manter `altura/peso/musculo/pele/cabelo_cor`); escolher corte com `Anatomy.style_fits`;
   `_give_job` → `Anatomy.apply_job`; ragdoll do `npc_body` com `Anatomy.kg`.
4. **Animação do rosto e dos dedos** (`human_animator.gd`): piscar (`PALPEBRA_*`), olhar
   (`OLHO_*`), mandíbula falando, cantos da boca e sobrancelhas pelo humor; dedos fechando
   (punho, segurar). Os ossos novos hoje ficam parados (rotação zero).
5. Retoques visuais vistos nas fotos: sobrancelha fina demais em criança, orelha achatada,
   leve degrau entre a calota e a cortina do cabelo, chapéus antigos (`_hat`) ainda pelos raios
   aproximados da cabeça.
6. Docs: `docs/ARQUITETURA.md` (seção Gente), `docs/ESTILO.md`, GDD cap. 7/27 e
   `PROGRESSO.md` (Marco 2: esqueleto, rosto) e republicar a página do GDD quando entregar.

### Cuidados

- Pacote (`PackedInt32Array`, `PackedVector3Array`) dentro de `Array` é cópia: `(arr[i] as
  PackedX).append()` não muda nada. Use `Array` ou monte a fileira e depois anexe.
- O corpo tem que ser a primeira coisa escrita no `MeshOut` (índices fixos da topologia).
- Frente +Z, esquerda +X. A cabeça usa unidades da altura da cabeça, origem embaixo do queixo,
  z = 0 na linha do ouvido (`Head.to_body`/`from_body`).
- Crianças e adolescentes: corpo sem busto adulto (o `fdev` só cresce na puberdade); nada de
  conteúdo sexual.

### Continuação (2026-12-16) · branch `claude/project-thread-s5owp6`, em cima do `we5vc8`

Pedido novo do dono: personagens realistas de verdade, com a arte do The Sims 2 como régua
mínima (só referência, nada copiado); corpo montado nu e roupas como peças separadas por cima;
cada pessoa envelhece, engorda, emagrece, fica forte e troca de roupa. **O resultado ainda não
chegou nessa régua** e o dono parou o trabalho aqui. Sem PR aberto para este branch.

Pronto e commitado neste branch (em cima do que está descrito acima):

- **Item 1 feito:** montagem em segundo plano (`HumanBuilder.build_arrays`/`finish`,
  `WorkerThreadPool` no `npc_body.gd`/`npc_manager.gd`, `Person.looks_rev` para remontar).
- **Corpo nu + roupas em cascas:** `body/wear.gd` + `data/clothes.json` (`DB.clothes`). O corpo e a
  cabeça ficam na superfície 0 (`character.gdshader`); roupa, cabelo, calçado e chapéu na
  superfície 1 (`character_wear.gdshader`, sem descarte de face). O corpo não tem genitália
  modelada para ninguém; menor de 18 sempre recebe uma roupa de baixo justa que não sai; o
  `preview_anatomy --roupa=intima` só despe adultos.
- **Rosto:** pele da cabeça é o material 10; `CUSTOM0.xyz` leva a posição de repouso na cabeça em
  medida real e o shader pinta tudo por pixel (`face_paint` em `character.gdshaderinc`, uniformes
  por instância `face_a..face_k` montados em `Head._face_params`). A fenda do olho é recortada por
  pixel com a mesma conta de `Head.lid_edges`; a pele assenta na esfera das pálpebras (`_orbits`).
- **Cabelo:** bordas desfiadas por pixel (bit 1024), mechas (`_locks`), franja (`_fringe`), risca
  no meio, material cacheado (15).
- `preview_anatomy`: `--cabelo=X`, `--roupa=intima`, `--sem_lod`.

O que falta, além dos itens 2 a 6 acima:

- **Forma da cabeça (o pior ponto hoje):** perfil reto, mandíbula sem ângulo, nuca sem
  arredondado, crânio em bulbo, têmpora afundada, olhos pequenos e arregalados, orelha em placa.
  As 12 linhas-chave em superelipse (`KEYS`) + relevo por gaussianas (`_sculpt`) não dão conta.
  Caminho que eu ia tentar: esculpir a cabeça como união suave de volumes (crânio, maxilar,
  mandíbula com gônio, maçãs, nariz, lábios, queixo) numa ferramenta fora do jogo, amostrar na
  mesma grade (fileiras × 64 colunas) e gravar a base e os deltas por sexo, idade, gordura e gene
  num arquivo; em jogo, só somar os deltas. Olhos, pintura, ossos e cabelo continuam iguais.
- Cabelo curto e liso comprido ainda com ar de capacete; franja do "chanel" deixa pele à mostra.
- Gola da camisa com recorte estranho; alça do sutiã aparece na gola; pele com brilho de plástico.

Última conferência (2026-12-16): `check`, `anatomy_test` e `play_test` passaram. `water_test`,
`sim_test --horas=24` e `physics_test` não foram rodados depois das mudanças do rosto e do cabelo.
Fotos: `xvfb-run` + `mesa-vulkan-drivers`, `--tool=preview_anatomy --so=rosto|corpo|cabeca`.

### Rodada 3 (2026-12-16) · branch `claude/project-thread-we5vc8` (PR 170, base main)

Feito: `body/hand_mesh.gd` (mão emendada no pulso, 5 dedos com 3 falanges, unhas; ossos dos
dedos no lugar), `body/foot_mesh.gd` (pé do anel do tornozelo com dedos; calçados como casca:
tênis, sapato, sapatilha, salto, bota, coturno, chinelo/sandália com solado e tira; material 16
no shader), texturas próprias em `assets/textures/gente/` (gerador
`tools/content/texturas_gente.py`, mipmaps montados em `HumanBuilder._textures`), pele com SSS,
cabelo anisotrópico, e no `HumanAnimator` a camada `_face_layer`: piscar, olhar, mandíbula ao
falar (`talking`), sorriso (`smile`), punho/pegada. `preview_anatomy --expr=piscar|punho|sorriso|falando`.

Falta: salto alto de verdade (calcanhar levantado), costura/cadarço no tênis, polegar no punho
ainda meio solto, emenda do polegar na palma com quina, forma da cabeça e cabelo "capacete"
(ver acima), gola/alça do sutiã, ligar `smile` ao humor da pessoa e `talking` às conversas,
docs (ARQUITETURA, ESTILO: texturas próprias, GDD 7/27, PROGRESSO) e republicar o GDD.

## Armas, tiros, ferimentos e desmembramento · PR 181, branch `claude/project-thread-nouzfw` (base main)

**Pedido do Murilo (2026-12-16):** sistema de armas (~120, GDD cap. 4.2, 4.3, 16, 47 e 48), tiros e
desmembramento "bem realista, com animações", gore no máximo. **Regra fixa:** arma, morte, sangue
persistente e desmembramento só em adultos. Ele pediu para liberar adolescentes e isso foi
recusado: adolescente segue o GDD 4.5 (briga de soco, cai nocauteado). Não reabrir.

**Feito (veja `docs/ARQUITETURA.md`, seção "Armas, ferimentos e gore"):**
- `data/weapons.json`: 120 armas inventadas, 25 calibres, munição, mods, resistência dos
  materiais, regiões do corpo e o menu de violência (`config.json` → `violencia`).
- `scripts/combat/`: `weapon.gd` (estado da arma), `ballistics.gd` (tiro, corpo a corpo,
  explosão), `wounds.gd` (acerto por osso, ferimento, sangramento, ferido grave, cortes),
  `dismember.gd` (malha cortada com tampa e parte solta), `gore_fx.gd` (sangue, furos, cápsulas,
  explosão, fumaça), `held_weapon.gd`, `weapon_mesh.gd`, `thrown.gd`, `fire_area.gd`.
- Animações novas no `HumanAnimator` (mirar, coice, recarga, golpes, reações, agonia, rastejar,
  choque, mancar). Jogador com arsenal de teste (1–9, Tab, X recarrega, V modo). Policial usa a
  mesma balística. `SimWorld.wound_down` (ferido grave). Corpos na camada de desenho 11.
- `tools/combat_test.gd` (no CI) e `tools/combat_shots.gd` (fotos; com lavapipe leva ~10 min).

**Estado:** `combat_test` e `check` passaram localmente antes do último rebase na main (o Murilo
pediu para subir sem rodar de novo). Conflito resolvido em `db.gd` (manter `street` e `weapons`).

**Próximos passos, em ordem:**
1. Fotos: o `combat_shots` centra a câmera no jogador; as vítimas ficam atrás do minimapa.
   Pôr a câmera num marcador entre jogador e vítimas e tirar close do toco e do braço no chão.
2. Pose de mira: a de pistola sai com o braço esquerdo cruzado; acertar `_weapon_layer` para as
   duas mãos se encontrarem na arma (usar a posição do `HeldWeapon` como alvo de IK simples).
3. ~~Lâminas finas~~ **feito** (espessura mínima 7 mm). Corrigido também: trocar de arma duas vezes
   seguidas deixava a anterior presa na mão (teste `_swap_test`). Fotos agora enquadram as vítimas.
4. ~~Moradores armados~~ **feito**: tabela `porte` em `weapons.json` (por emprego e traço, só
   adultos), `Person.weapon`, `SimWorld._arm_people()`; ao ouvir tiro do jogador, armado corajoso,
   malandro ou policial revida (`SimWorld.fight_back` → `NpcBody._fight_tick` atira com
   `Ballistics.fire` no grupo `jogador`). Falta: soldado de facção (cap. 48) e fugir/deitar melhor.
5. ~~Roda de armas~~ **ligada** (main, PR 187): Tab tocado troca para a próxima arma, Tab segurado abre a roda.
6. Loja de armas e munição, registro/número de série raspado, perícia recolhendo cápsulas
   (`GoreFx.casings_near`) e limpeza de sangue (`GoreFx.clean_around`) pela faxina e chuva.

## Interface nova, velocímetro, abertura e câmera · branch `claude/project-thread-fzzode` (base main)

Pedido do Murilo (16/12/2026): UI/UX inspirada no layout do GTA 6 (só a organização da tela,
nada de logo, nome ou arte), velocímetro nos carros, uma abertura antes de cair no mundo e
câmera mais fácil de girar e inclinar. Tudo em português, reais e km/h.

Feito:
- `scripts/ui/hud.gd` reorganizado: vida e fôlego (barrinhas com ícone) e dicas no alto à
  esquerda; bússola em arco no alto (destino rosa, casa coral); hora, estrelas e dinheiro no
  alto à direita, com entradas/saídas de dinheiro aparecendo embaixo (toasts "dinheiro");
  minimapa arredondado embaixo à esquerda com ficha do veículo em cima, rota do GPS em rosa e
  distância; ações empilhadas embaixo à direita (texto + tecla redonda). API antiga mantida
  (`toast`, `set_prompt`, `show_person`, `show_taxi_menu`, `mark_taxi`, `dialogue`...).
- GPS: botão direito no mapa M marca/tira destino (`hud.set_waypoint(pos)`, `Vector3.INF`
  tira). A rota usa `RoadNet.find_path` do trânsito; fora da rede, linha reta. Táxi também
  vira destino. Ao chegar (<12 m) o destino some.
- `scripts/ui/speedometer.gd`: mostrador 240°, faixa vermelha na máxima do veículo,
  conta-giros e marcha simulados, luzes (farol, freio de mão, sirene, motor).
- `scripts/ui/weapon_wheel.gd`: segure Tab (0,18 s) → câmera lenta, 8 fatias por categoria,
  rodinha troca dentro da fatia, solta o Tab equipa. Usa `p.weapon_slots()`/`p.select_weapon()`
  da frente de armas (branch `claude/project-thread-nouzfw`) se existirem; senão a lista antiga.
  Arma/munição do canto usam `p.weapon_label()`/`p.ammo_label()` se existirem.
- `scripts/ui/title_screen.gd`: abertura com a baía desenhada à mão, menu Novo jogo /
  Continuar (lê `user://save/partida.json`, ainda não existe save) / Opções (tela cheia, VSync,
  inverter Y, sensibilidade, volume, em `user://opcoes.cfg`) / Sair. `main.gd` ganhou
  `start_game(opts)`; a frente "Carregar a cidade por partes" vai trocar só o corpo dele pela
  tela de carregamento. `-- --direto` pula a abertura.
- `camera_rig.gd`: inclinação variável (-82° a -16°). Segurar Q/R gira contínuo; botão do
  meio arrastando gira e inclina; PgUp/PgDn e Ctrl+rodinha inclinam; Home ou clique duplo no
  meio volta ao isométrico.
- `tools/hud_shots.gd`: fotos e checagens da interface.

Próximos passos:
- Juntar com a PR de armas quando ela entrar (só conferir `hud.gd` no canto da arma).
- Save de verdade para o "Continuar". Sons de menu e clique.
- Minimapa: ícones de lojas/serviços e zoom automático com a velocidade.
- Controle: ainda não há suporte a controle (gamepad) na câmera nem na roda.
### Interface e HUD refeitos (22/12/2026, mesmo branch, base main)

Pedido do Murilo: "refazer toda interface e hud do jogo, icones, spawn, configurações,
qualidade de vida". Câmera, interação, teclas e o painel de controles são do fio das câmeras
(PR 271): aqui só existe o botão que abre o painel dele.

Feito:
- `scripts/ui/hud_icons.gd` (`HudIcons`): 39 ícones próprios em vetor (vida, fôlego, ar,
  dinheiro, estrela, avisos, lugares, clima, som e uma por categoria de arma) e o Control
  `HudIcons.Glyph`. Folha para conferir: `--tool=icon_sheet --out=/tmp/icones`.
- HUD: vida e fôlego (ou ar) em duas barras logo embaixo do minimapa; no alto à direita
  relógio com ícone do tempo (sol, lua, nuvem, chuva), saldo com as entradas e saídas embaixo,
  estrelas e o cartão da arma (ícone da categoria, nome e munição). Avisos no alto à esquerda
  com ícone por tipo; o mesmo aviso repetido vira "×2". Ações no centro de baixo. Selo
  "Partida salva" no canto de baixo à direita (sinal novo `Bus.game_saved`, emitido por
  `SaveGame.write_data`). Tudo do HUD fica no nó `hud.frame`, que recebe escala e opacidade.
- `scripts/ui/settings_menu.gd` (`SettingsMenu`), montado de `data/ui/opcoes.json`: abas
  Imagem, Som, Jogo, Interface, Câmera e mira, Acessibilidade e Controles, com explicação do
  item em foco e "Restaurar padrão da aba". O `preferences.gd` continua dono de
  `load_options()`, `apply_options()` e `store()`; `SettingsMenu.load_all()` soma as chaves
  novas (`HUD_DEFAULTS`, `EXTRA_DEFAULTS`) e `TitleScreen.load_options()` passa por ele. Grava
  lendo o arquivo antes (não apaga chaves de outras telas). Controles abre
  `scripts/ui/controls_panel.gd` por caminho quando existir (`setup(options)`,
  `option_changed`, `open()`, `closed`).
- Volta ao jogo: depois do criador, `StartPicker` (`data/ui/inicio.json`) escolhe onde
  começar (praça, porta de casa, rodoviária, orla) e a hora (7h, 14h, 20h); vai em
  `opcoes_inicio` como `inicio` e `hora_inicio` (`game_root._start_point`,
  `_start_place`, `_start_extras`). Ao apagar ou ser preso, `DownScreen` mostra para onde
  voltar (`game_root.down_options`: hospital/UPA ou delegacia mais perto, casa, último
  salvamento) e `_finish_down` cobra e leva. Em `--tool` e com a opção desligada vai direto à
  primeira opção, como antes.
- Qualidade de vida: aba "Mensagens" na pausa (histórico dos avisos), dicas do carregamento em
  `data/ui/dicas.json` (teclado e controle), pausar e silenciar quando a janela perde o foco,
  limite de quadros, modo discreto do HUD.
- Fotos: `--tool=hud_shots` ganhou `00c_onde_comecar`, `01a_arma_e_salvo`,
  `01a2_voce_apagou`, `01b2_pausa_mensagens` e `01b3_opcoes_aba*`.

Falta: sons de menu; autosave por hora como opção (a linha fica num trecho que a PR 271
mexe); escolher a volta também pelo celular; ícone de colete quando existir colete.

## Interiores, veículos com gente e interiores acessíveis · branch `claude/project-thread-p1dc07` (PR 173)

**Feito**
- Interiores únicos e coerentes com a fachada para cada prédio (`scripts/world/interior/`: `interior_gen.gd`, `furnisher.gd`, `household_plan.gd`). Na Costa Verde, o `InteriorStreamer` troca a caixa do mapa pelo prédio de verdade a 12 m: gera em segundo plano com cache em disco e monta em fatias.
- Frota de 48 modelos com cabine por dentro (`data/vehicles/frota.json`, gerado por `tools/content/frota.py`). Carros refinados: para-choques moldados, faróis e lanternas que dobram a quina, grade, 4 desenhos de roda, vincos, palhetas e rack.
- `VehicleCrew`: todo veículo andando leva gente da simulação. O jogador aparece ao volante.
- Interiores acessíveis: 96% dos prédios do mapa já davam para entrar andando. Prédios altos liberados (`MAX_FLOORS` 40). Na montagem, telhado retangular sai numa peça só e as paredes saem por faixas de fileiras (`WALL_ROWS`), e o pico caiu de 189 para ~70 ms.
- Testes: `vehicle_test`, `interior_test --n=48`, `cv_interior_test` e `enter_test` (anda de verdade da calçada até dentro, arromba se estiver trancado, e sai; `--alto` testa prédios altos). Também `preview_cars` (fotos de cada carro) e `bench_cars` (tempo de montagem).

**Em aberto / próximos passos**
1. Barraco em morro (`enter_test --n=5`, alvo 4: prédio 320330, "Escadaria Santa Clara", no Morro do Farol): o jogador para a ~2 m da porta principal, pelo lado de fora. Quando falha, o `enter_test` imprime um diagnóstico. O que bloqueia é a colisão `paredes_0` do próprio prédio (ConcavePolygon), com normal virada para a rua. Ela tem mais de 34 cm, porque o degrau automático do jogador sobe livre mas não consegue avançar. Fica fora da planta do térreo, cuja porta "P" está na última fileira (8×10, sem folga em volta). A planta e a caixa do mapa não estão alinhadas nesse caso. Próximos passos: (a) ver onde `_build_floor_collision`/paredes põem faces fora da planta (base/embasamento até o chão no terreno inclinado?); (b) pôr degraus na porta principal quando `piso - chão > 0,15`.
2. Pico de ~70 ms ainda vem dos móveis ou das portas em prédio grande; dá para fatiar mais.
3. Geração de prédio alto leva ~7 s fora da tela. Tudo bem para prédio raro, mas com muitos juntos no centro a fila de 2 tarefas atrasa os vizinhos. Dá para priorizar o prédio mais perto ou o que tem a porta em frente ao jogador.
4. Torre (3) e lâmina (14) entram na tabela `USES` pelo fio "interiores dos prédios essenciais"; MAX_SIDE para campus também fica com ele.
5. Entrar de carro, garagem e elevador ainda não existem.


### Casas por dentro mais distintas (2026-12-21, mesmo branch, base main)

**Feito**
- Cada unidade (família ou loja) sorteia um estilo de mobília em `data/interiors/estilos.json` (8 estilos: clássico de família, moderno claro, moderno escuro, casa de praia, rústico, colorido, simples e aconchegante). O peso de cada estilo muda com classe, época, região, clima e fatos da família (idoso, criança, sozinho, estudante, dívida, mudança). Cada móvel escolhe a variação de cores (`Furnisher._variant`) cujos materiais o estilo prefere. A chance `mistura` deixa algumas peças fugirem do estilo, e móveis iguais na mesma casa saem iguais. O estilo e as variações ficam em `Ctx.looks`.
- Mais tapetes (sala, quartos, sala de jantar, inclusive em casa simples), plantas, luminárias e capacho em `arranjos.json`.
- Combinado com o fio dos moradores (`scripts/life/home_life.gd`): tanque, varal de chão e máquina de lavar ganharam a atividade `lavar_roupa` com vaga `em_pe_usando`. Esse fio lê `atividades`, `slots`, `unit` e `andar` de cada móvel; o `chegar` precisa cair na faixa livre da frente (`Item.clear`).

**Próximos passos**
1. Sala grande de mansão ainda fica vazia (só a mesa no meio): pôr um segundo conjunto de estar, ou dividir em ambientes.
2. Guardar o id do estilo no def exportado, para o morador comentar a casa ou a UI mostrar.
3. Mais variações por objeto nos `cores` (muitos têm só 3 ou 4), para os estilos terem por onde escolher.
4. `enter_test --n=3` na main de 21/12 (depois da PR 254): casa e loja falham porque a porta fica 2 a 5 m acima do chão onde o jogador para (planta e relevo desencontrados). Não vem da mobília. A chamada a `_floor_sample`, que não existe mais, foi trocada por `cv.data.height`.

## Vida dos moradores e trânsito (branch `claude/project-thread-a69srh`; 1ª parte na main pela PR 179/190)

Pedido do dono: "toda a base do amplo sistema de vida e IA dos NPCs + tráfego realista". Leia as
seções "Vida interior dos moradores" e "Trânsito do mapa gerado" do `docs/ARQUITETURA.md`.

Feito:
- `scripts/life/` (`LifeSystem`, `Mind`) + `data/life/vida.json`: percepção, emoção, memória,
  opinião, reação por jeito e idade (com teto por acontecimento), ligação para a polícia que
  vira estrela (`CrimeSystem.reported`), curiosos, socorro, conversa de rua, notícia de boca em
  boca, fama do jogador, chuva, acontecimentos do dia, agenda pelo jeito. Vale na fatia e no
  mapa gerado (antes os moradores do mapa gerado não reagiam a nada).
- `scripts/traffic/flow/` (`LaneNet`, `SignalPoles`) + `region_traffic.gd` reescrito +
  `data/traffic/fluxo.json`: ver a lista no `ARQUITETURA.md`.
- `street_graph.gd`: cruzamentos calculados (eram 24 nós de cruzamento em 5x5 células; são 198)
  e o balde de vizinhança corrigido. **Armadilha do GDScript:** `(dic[k] as PackedInt32Array)
  .append(x)` não grava nada (o `as` copia). O mesmo padrão ainda existe em
  `costa_verde.gd` (grupos de plantas, linha ~373) e em `actors/body/wear.gd` (fileiras de
  gola e cinto): não mexi, são de outras frentes, mas provavelmente estão perdendo dados.
- `region_sim.gd`: quem está fora da tela roda 1 quadro a cada 8 (`FAR_EVERY`, `Person.sim_t`);
  o custo caiu de ~45 ms para ~4,5 ms por quadro com 5.700 moradores ativos.
- `crime.gd`: testemunhas do mapa gerado contam; `reported()`.
- Testes novos no CI: `traffic_test`, `life_test`, `responders_test`.
- `scripts/traffic/flow/responders.gd` (`Responders`): viatura e ambulância atendem os chamados
  dos moradores no mapa gerado, com sirene pelo trânsito, equipe descendo e atendendo, ferido
  indo ao hospital (ver `ARQUITETURA.md`). No teste a ambulância chegou em ~65 s e a viatura em
  ~87 s (1 s = 1 min de jogo). A central sorteia 8 pontos de partida e manda o de rota mais
  curta: no mapa gerado, perto em linha reta pode ser 1 km de carro.
- `scripts/traffic/flow/curb_parking.gd` (`CurbParking`, `region_traffic.parking`): carros
  estacionados no meio-fio em volta do jogador, um carro fixo por vaga (mesma cor e modelo quando
  volta), lotação por hora (rua de bairro mais cheia à noite). Rua de mão dupla tem vaga de um
  lado só (`LaneNet.parks`) e a mão desse lado anda mais perto do eixo
  (`estacionados.faixa_com_vaga`). Avenida e rodovia não têm vaga. São `Vehicle` PARKED de
  verdade: o jogador pode tomar e o trânsito desvia. Teste dentro do `traffic_test`.
- O desvio e o esbarrão entre moradores ficaram com outra frente (PR 185, já na main, `Crowd` e
  `tools/crowd_test.gd`).
- `scripts/traffic/flow/commuters.gd` (`Commuters`): morador com carro vai dirigindo (anda até o
  carro na rua, entra, dirige com o jeito dele, estaciona perto do destino, desce; o carro fica lá
  e volta com ele). Gancho de 3 linhas em `RegionSim._next`. Teste `commute_test` no CI.
- `region_sim.gd`: folga de 18 m na divisa das células (`CELL_SLACK`). Antes, com a câmera
  tremendo em cima da divisa, o jogo remontava o grafo e as células a cada quadro (442 vezes num
  teste de 5 min; agora 5).
- Fila travada: num teste, um carro ficou 90 s parado atrás de outro num nó sem cruzamento
  (`gap 1.8`, `tipo 0`). Não investiguei; o `Commuters` desiste depois de `desiste_s` e
  termina a viagem pela agenda. Vale olhar o `_may_enter`/`_scan` nesse caso.
- Contorno de carro quebrado: falhava às vezes (e sempre depois das ruas mais largas da #212)
  porque o carro parava no meio de uma "curva de rua" (os trechos do grafo têm ~8 m e cada nó
  vira uma curva curta) e ali o desvio não valia. Agora o desvio (`shift`) vale dentro da curva
  de rua sem cruzamento (`_place`, `_path`, `turn_shift`). Passou 4 de 4. A buzina para o
  jogador parado na rua falhou 1 vez em 4 rodadas; não investiguei.
- `scripts/life/crowd.gd` (`Crowd`, rodado pelo `LifeSystem._crowd_step` a cada quadro só para
  quem tem corpo na tela): desvio pela direita de quem vem de frente, contorna parado e caído,
  quem cruza o caminho de outro cede a vez (`Person.pace` freia o passo), fila atrás de quem
  parou, separação de quem se encosta, limite para o desvio não sair da linha da rota
  (`_keep_on_route`: 1,3 m na rua, 0,4 m dentro de prédio), jogador a pé conta como obstáculo.
- Encontrão (alguém correndo ou dois que se cruzam sem ver): os dois param um instante; quem
  levou de alguém correndo cambaleia (`bump_hard`), o resto faz o "esbarrao" de ombro
  (`HumanAnimator`, lado em `action_side`). Falas pelo jeito (`Mind` amabilidade e
  neuroticismo): desculpa, "tudo bem" ou reclamação (`data/lines.json`: `esbarrao`,
  `esbarrao_desculpa`, `esbarrao_tudo_bem`). `LifeSystem.say_later` para a resposta.
- `Person.pace` multiplica o passo em `SimWorld._walk` e `RegionSim._step` (uma linha em cada).
- Teste: `-- --tool=crowd_test` (uns 40 s; `--so-logica` roda só a parte sem o jogo, em 1 s, a
  60 quadros por segundo: de frente, parado no caminho, cruzando, corredor, fila, mesmo lugar,
  multidão de 16). No CI. Fotos das animações: `--tool=crowd_shots --out=pasta` (precisa de tela).
- Armadilha: sem tela o jogo roda a ~4 quadros por segundo aqui; teste de movimento dentro do
  jogo fica instável por isso. A lógica é testada fora do jogo; dentro, só a integração.

Estado: pronto para revisão; `check`, `life_test` e `crowd_test` passam.

### Rodada de 21/12/2026: gente que usa a casa e o trabalho de verdade (`HomeLife`)

Pedido do dono: "pessoas que moram e usam casas de vdd", "npcs com IA, interação, empregos, vida".
Antes, no mapa gerado, quem estava em casa, no trabalho ou na loja ficava `Person.AWAY` (sem
corpo) mesmo com o interior montado na frente do jogador.

Feito:
- `scripts/life/home_life.gd` (`HomeLife`, criado pelo `RegionSim` quando existe
  `game.interiors`) + `data/life/casa.json` (horários, pesos, durações, falas e rótulos).
  Quando o `InteriorStreamer` monta um prédio (`built`), quem está nele pela agenda
  (`predio_atual`) ganha corpo lá dentro e usa a mobília: `goal.act = "dentro"`,
  `goal.site` = id do prédio no mapa, `goal.sub` = atividade de `data/activities.json`,
  `slot.user` marcado. No `dropped` todos voltam a ser só agenda.
- Casa: cada família usa só a própria unidade (apartamento 101+i da família ↔ i-ésima moradia
  do interior, em ordem de número; "casa", "casa_2" contam como uma). Dorme sempre na mesma
  cama (`site.beds`): casal na de casal, bebê no berço; **berço só até 2 anos e menor nunca
  divide cama com adulto** (casa cheia: sofá). Café, almoço e jantar na mesa (uma vez por
  refeição por dia); um adulto da casa, em rodízio por dia, cozinha antes; criança de 6 a 17
  faz lição em dia de semana; o resto por pesos por idade (TV só se a unidade tem TV,
  computador, leitura, brincar, lanche, louça, troca de roupa). Bebê fica no berço.
- Banheiro é privado: a pessoa anda até a porta e some (`AWAY`) até sair. Ninguém aparece no
  banho ou no vaso, de nenhuma idade.
- Trabalho: o funcionário do turno (`trabalho.bid`) ocupa vaga `funcionario` de móvel com
  atividade `"trabalho": true`, trocando de posto a cada 40 a 90 min; o cliente escolhe e paga
  (ou senta em bar, restaurante, café). `Player._worker_at` agora acha o funcionário do mapa
  (`game.life.find`, antes lia `game.sim.people[id]` e quebraria com id ≥ `RegionSim.ID0`).
- Caminho por dentro: grade por andar da planta (`Nav.walkable_kind`, móveis com `tam` e
  `bloqueia` ocupam células), escadas do `def.escadas`. Prédio com 4 andares ou mais tem
  elevador: anda até o hall da escada, some e sai no andar certo. Fora da vista o passo anda
  6x. Andando, o estado é `WALK` (o `Crowd` desvia e cede no corredor); parado, `ACT`.
- Saída: 10 min antes do próximo compromisso (`saida_antes`) a pessoa anda até a porta; só aí o
  `RegionSim._leave_inside` solta para a agenda (`_next` leva pela escada da entrada). Se o
  próximo compromisso é no mesmo prédio (em casa até meia-noite e de novo depois), continua lá
  dentro (`RegionSim.stays_inside`, `inside_until`).
- Interação: conversa na mesa, no café e na TV (um de cada vez por casa), funcionário no balcão;
  criança tem falas próprias (`*_crianca`). A invasão de domicílio agora é vista por quem está
  em casa com corpo (`Consequences._intrusion` usa `sees`); `HomeLife.is_in` substitui as
  checagens antigas de `AWAY` + `predio_atual`. Susto dentro de casa não faz fugir pela parede
  (`scare_region` pula quem está dentro; o corpo encolhe pelo medo).
- Teste `home_test` (no CI, ~80 s sem tela): jantar (32 moradores de um prédio na mesa do
  próprio apartamento, ninguém na mesma vaga), madrugada (cada um numa cama, regras de idade),
  manhã (alguém sai pela porta), loja (funcionário em vaga de funcionário). Com `--out=pasta` e
  tela tira fotos com o jogador como visita (sem disparar a invasão).

Rodada de 22/12/2026 (pedido do dono: "caprichar em cada bairro... pessoas", "centro com
arranha-céus funcionais, com trabalho, pessoas de terno trabalhando de vdd"):
- `data/world/vida.json`: `perfis_bairro` por estilo de bairro (`mundo.json bairros[].estilo`):
  arranjo da casa, filhos, idade, avô morando junto, renda, desemprego, chance de trabalhar
  perto e ofícios de quem trabalha longe; `campo` para sítio e celeiro. `RegionSim.profile_of`,
  `_family(r, perfil)`, `_give_work` lê o perfil (`meta perfil` em cada morador).
- `escritorios` (mesmo arquivo): fração de torre, lâmina e prédio que vira escritório por estilo
  de bairro (`RegionSim.is_office`). Escritório não tem morador; no `_work_in` vira o tipo
  `escritorio` (empregos em `empregos.escritorio`) e a vaga pesa pelos andares
  (`_pick_workplace`). Horário comercial de segunda a sexta (`entrada`, `horas`).
- Roupa: estilo `executivo` em `appearance.json estilos` e `figurino.json uniformes` (camisa,
  calça ou saia social, sapato, cinto). Paletó e gravata ainda não existem como peça: são do
  fio dos personagens; quando entrarem, basta pôr no `executivo`.
- Regra única com o fio dos prédios: se existe `scripts/world/costa_verde/office_plan.gd`
  (`OfficePlan`, PR 266) com prédios, `RegionSim.is_office` usa o plano dele (a mesma regra do
  `vida.json` mais os prédios de vidro); senão usa a regra do `vida.json`. Com o plano dele, o
  teste deu 89 escritórios e 695 pessoas trabalhando neles. Falta dar setor ao funcionário
  (`OfficePlan.company(id, andar)`, rótulos `escritorio_<setor>`).
- `HomeLife`: no trabalho, pausa do café ou conversa (`casa.json trabalho.pausa`) e, sem posto
  de funcionário na planta, trabalha na mesa ou no computador (`sem_posto`). O interior dos
  escritórios (baias, sala de reunião, copa) é do fio dos prédios: hoje a planta dessas torres
  ainda sai como apartamento.
- Teste `bairro_test` (no CI, ~2 min): visita favela, centro e mansões de Porto Aurora; na
  rodada local, favela com 1,8 filho por casa, R$ 80 na mão e 24% sem emprego; mansões com 0,4
  filho, R$ 1.771 e 4%; 33 escritórios no Centro Velho, 187 pessoas trabalhando neles, 168 lá
  ao meio-dia, 122 de roupa social.

Cuidados e falta (por ordem de ganho):
1. Quando outra regra toma a pessoa que está dentro (reação, conversa com o jogador, briga), o
   `HomeLife` solta a vaga e esquece, mas a pessoa continua no andar de cima; se depois ela
   seguir a agenda pela rua, o caminho sai do ponto onde está. Fazer as reações de dentro de
   casa ficarem dentro (fugir para outro cômodo, trancar a porta, ligar da janela).
2. Visita entre famílias (vizinho que janta na casa do outro) e festa de aniversário em casa.
3. Família do mapa (`_family`) e família da planta (`HouseholdPlan`, que escolhe as camas) são
   sorteios diferentes; a planta pode ter menos camas do que moradores (aí alguém dorme no
   sofá). Juntar as duas sementes resolve.
4. Luz do cômodo apagando quando todos dormem (`Building.room_lights`).
5. Funcionário que atende o jogador com fala e animação de entregar o produto.

Falta da rodada anterior (por ordem de ganho):
1. Pedestre distraído no celular andando (não desvia, esbarra mais) e grupos que andam juntos
   (casal, família de mãos dadas) desviando como um bloco.
2. Desvio em volta de obstáculos fixos (poste, banca, mesa de bar) e de carro parado na
   calçada: hoje só gente e o jogador contam.
3. Encontrão que vira discussão ou briga para quem é esquentado, passando pelo `ActionGate`.
4. Criança correndo que esbarra em adulto e pede desculpa; idoso que cai com encontrão forte
   (cuidar das regras de idade).
5. Som do encontrão.
## Céu, luz, sombra, névoa e clima (cap. 22) · branch `claude/project-thread-m6taa6`, em cima da main (#177)

**Prompt para o próximo agente:** continue a atmosfera do Cidades Vivas. Leia `docs/gdd/22` e
`data/atmosphere.json`. Teste: `bash tools/ci_run.sh atmos_test` (tem de dar "atmosfera: tudo
certo"). Fotos: `xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan
--resolution 1600x900 -- --tool=atmos_test --out=/tmp/atmos` (com lavapipe:
`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`; `--so=nome,nome` tira só algumas;
`--variantes=a;chave=valor|b;chave=valor` repete as fotos mudando números do JSON).

### O que existe
- `scripts/world/atmosphere.gd` (`Atmosphere`, `Atmosphere.current`): montada no `game_root` logo
  depois do `WeatherFx`. Quando existe, `SkyRig.update_sky` passa a conta para ela e o
  `WeatherFx` deixa de mexer no céu (só cuida das gotas e da chuva na água).
  - Sol pela latitude (-23°) e pela data (`solar_dir`): nasce a leste (+X), meio-dia ao norte
    (-Z), quase a pino em dezembro, baixo em junho. Cor e força do sol saem da atmosfera que ele
    atravessa (`transmittance`, a mesma conta do shader). Lua com fase real (`moon_phase_now`).
  - Céu: `assets/shaders/sky.gdshader` (Rayleigh + Mie integrados, sol, lua com fase, estrelas,
    Via Láctea, poluição luminosa, cúmulos e cirros com vento, base escura na chuva, clarão de
    relâmpago, arco-íris depois da chuva com sol baixo).
  - Névoa: cor tirada do horizonte do próprio céu (`_update_horizon`). Câmera isométrica usa
    névoa por profundidade com distância "virtual" (`iso_distancia_virtual`); câmera aberta usa
    névoa exponencial com perspectiva atmosférica, neblina mais grossa no baixo e volumétrica.
  - Sombras: cascatas recalculadas a cada quadro para a faixa de profundidade que a câmera vê
    (`_fit_shadows`), mapa 8192 na alta, filtro suave alto, PCSS pelo diâmetro do sol (0,53°).
    Sombra de nuvem: 9 decalques de 420 m que andam com o vento. Postes mais perto da câmera
    fazem sombra (`postes_com_sombra`).
  - Relâmpago (`strike`): clarão no céu e numa luz direcional, raio desenhado (só a menos de
    5 km), trovão na fila `thunders` com atraso de distância/343 m/s.
  - Filtro de cor: tabela 3D 17³ gerada por momento (dourado, hora azul, noite, nublado),
    `grade()`. Exposição: base por dia/noite + automática (`CameraAttributesPractical`).
  - Lente (`scripts/world/lens_fx.gd`, `assets/shaders/post/*.glsl`): CompositorEffect na GPU:
    nitidez, borda colorida no canto, calor no asfalto (só na câmera aberta), vinheta, grão.
- `scripts/world/weather_audio.gd`: chuva e vento gerados na hora e trovão sintetizado.
- `Weather`: estado novo `garoa` (ordem em `weather.json`, campo `ordem`), neblina da manhã à
  parte do tempo (`fog`, decidida às 4 h, mais provável depois de chuva e sem vento, some entre
  8 h e 10h30), `visibility_m()`, `force_fog()`. Temporal e chuva têm `raios_s`.
- Vento do clima nas árvores: global `cv_wind` (m/s) no `foliage.gdshader`.
- `CameraRig.view`: tecla V alterna isométrica e câmera aberta em perspectiva (vê o horizonte, o
  relevo distante e o céu). Q/R giram 30° nela.
- Qualidade em `grafico.qualidade` (baixa, media, alta, ultra; padrão alta). Ultra liga SDFGI.

### O que falta (em ordem)
1. Ajustar os números olhando numa GPU de verdade (o lavapipe é lento e não mostra bem a
   volumétrica e o SSR): `exposicao_dia`, `sol_forca`, `ambiente_forca`, força da sombra de nuvem.
2. Clima regional (cap. 22.3): hoje o tempo é um só no mapa todo. Próximo passo é frente fria que
   atravessa o mapa e neblina mais grossa na serra pela altitude.
3. Poças de verdade onde o terreno é baixo (hoje `cv_wet` molha tudo igual), gotas no vidro do
   carro e limpador.
4. Faróis com cone e poeira na luz (frente dos veículos), sirene pintando as fachadas.
5. Nuvem volumétrica de verdade (hoje são camadas 2D no céu + decalque de sombra).

### Cuidados
- O shader do céu e `Atmosphere.scatter/transmittance` são a mesma conta: mudou um, mude o outro.
- `fixed_hour` do `SkyRig` continua valendo para fotos.
- Em teste sem `Atmosphere` (ex.: `water_test`), o `WeatherFx` volta a fazer o céu antigo.
## Armas, tiros, ferimentos e desmembramento · PR 181, branch `claude/project-thread-nouzfw` (base main)

**Pedido do Murilo (2026-12-16):** sistema de armas (~120, GDD cap. 4.2, 4.3, 16, 47 e 48), tiros e
desmembramento "bem realista, com animações", gore no máximo. **Regra fixa:** arma, morte, sangue
persistente e desmembramento só em adultos. Ele pediu para liberar adolescentes e isso foi
recusado: adolescente segue o GDD 4.5 (briga de soco, cai nocauteado). Não reabrir.

**Feito (veja `docs/ARQUITETURA.md`, seção "Armas, ferimentos e gore"):**
- `data/weapons.json`: 120 armas inventadas, 25 calibres, munição, mods, resistência dos
  materiais, regiões do corpo e o menu de violência (`config.json` → `violencia`).
- `scripts/combat/`: `weapon.gd` (estado da arma), `ballistics.gd` (tiro, corpo a corpo,
  explosão), `wounds.gd` (acerto por osso, ferimento, sangramento, ferido grave, cortes),
  `dismember.gd` (malha cortada com tampa e parte solta), `gore_fx.gd` (sangue, furos, cápsulas,
  explosão, fumaça), `held_weapon.gd`, `weapon_mesh.gd`, `thrown.gd`, `fire_area.gd`.
- Animações novas no `HumanAnimator` (mirar, coice, recarga, golpes, reações, agonia, rastejar,
  choque, mancar). Jogador com arsenal de teste (1–9, Tab, X recarrega, V modo). Policial usa a
  mesma balística. `SimWorld.wound_down` (ferido grave). Corpos na camada de desenho 11.
- `tools/combat_test.gd` (no CI) e `tools/combat_shots.gd` (fotos; com lavapipe leva ~10 min).

**Estado:** `combat_test` e `check` passaram localmente antes do último rebase na main (o Murilo
pediu para subir sem rodar de novo). Conflito resolvido em `db.gd` (manter `street` e `weapons`).

**Próximos passos, em ordem:**
1. Fotos: o `combat_shots` centra a câmera no jogador; as vítimas ficam atrás do minimapa.
   Pôr a câmera num marcador entre jogador e vítimas e tirar close do toco e do braço no chão.
2. Pose de mira: a de pistola sai com o braço esquerdo cruzado; acertar `_weapon_layer` para as
   duas mãos se encontrarem na arma (usar a posição do `HeldWeapon` como alvo de IK simples).
3. ~~Lâminas finas~~ **feito** (espessura mínima 7 mm). Corrigido também: trocar de arma duas vezes
   seguidas deixava a anterior presa na mão (teste `_swap_test`). Fotos agora enquadram as vítimas.
4. ~~Moradores armados~~ **feito**: tabela `porte` em `weapons.json` (por emprego e traço, só
   adultos), `Person.weapon`, `SimWorld._arm_people()`; ao ouvir tiro do jogador, armado corajoso,
   malandro ou policial revida (`SimWorld.fight_back` → `NpcBody._fight_tick` atira com
   `Ballistics.fire` no grupo `jogador`). Falta: soldado de facção (cap. 48) e fugir/deitar melhor.
5. Roda de armas fica com a frente da interface: `player.weapon_slots()` e `select_weapon()`.
6. Loja de armas e munição, registro/número de série raspado, perícia recolhendo cápsulas
   (`GoreFx.casings_near`) e limpeza de sangue (`GoreFx.clean_around`) pela faxina e chuva.
## Bicicleta, skate e surf · branch `claude/project-thread-lxbvun` (base main)

Pedido do Murilo (16/12): mecânica de surf, skate e bicicleta; pistas de skate funcionais em
alguns lugares do mapa, corrimãos ("os ferros") para grind e ondas para o surf.

Feito:
- `scripts/vehicles/bike_ride.gd` (BikeRide): potência da perna (passeio 130 W, em pé 480 W)
  contra ladeira, rolamento por chão e ar; marchas automáticas pela cadência; fôlego (o mesmo
  `Swimmer.stamina`); inclinação na curva, derrapagem, freio, pé no chão, bunny hop; batida
  joga o ciclista. Teste: plano ~24 km/h, em pé ~39 km/h, subida 8% ~6 km/h, areia trava.
- `scripts/vehicles/skate_ride.gd` (SkateRide): remada, rolamento, areia/lama travam, curva
  pelo peso, tremedeira em velocidade, ollie, kickflip, voo saindo da borda da rampa (`_lip`),
  grind (50-50/5-0/boardslide) nas linhas de `SkatePark.lines` com equilíbrio em A/D.
- `scripts/actors/surf_ride.gd` (SurfRide): prancha na superfície do `Ocean` (gravidade pela
  inclinação da água, arrasto pela `velocity_at`, quilha), remar, furar onda (C), levantar
  (Espaço) só com a face empurrando e a prancha na velocidade da onda, manobras, tubo, vaca,
  borda, caldo, nota da onda. Teste: remada ~1,4 m/s; surfista automático fica ~6 s em pé.
- `scripts/world/skate_park.gd` (SkatePark): acha terreno plano e livre na grade do `Nav` e
  monta pistas de `data/rides.json` "pistas" (banco, funbox, caixote, corrimão, rampinha);
  registra meio-fio dos quarteirões como borda de grind.
- `scripts/world/ride_spots.gd` (RideSpots): bicicleta/skate/prancha do jogador na porta de
  casa, bicicletas compartilhadas (R$ 8), aluguel de pranchas nos postos de salva-vidas (R$ 40),
  skate largado (levar é furto).
- Jogador (`player.gd`): modos SURF e FALLEN, carregar prancha, queda com levantar,
  prompts; poses novas no `human_animator.gd` (pedalar com IK no pedal, skate, surf, caldo);
  HUD mostra marcha/cadência/W e dados da onda. Veículos novos em `data/vehicles/leves.json`.
- Teste: `godot --headless --path . -- --tool=ride_test [--so=bike|skate|surf] [--verbose]`.

Feito depois (2ª etapa):
- Rampinha: voo pela borda funciona ("Aéreo"), leitura da inclinação corrigida no `chassis.gd`
  (entre-eixos mínimo 0,1 m) e o skate pousa só descendo. Ladeira trocada por teste de 12,5 m/s
  com semente fixa (tremedeira).
- Picos de surf: `data/water.json` "picos" (Pico do Canto x -40, Pico da Laje x 40) aumentam a
  onda numa faixa; o mesmo fator no `ocean.gd` (CPU) e no `water.gdshader` (uniform `peaks`).
- Nota da onda por tempo na parede, manobras e tubo; vaca só depois de 0,7 s do drop.
- `ride_test` entrou no workflow do CI.

Falta / próximos passos:
- Nas praias do mapa grande ler `mundo.json` "praias" (pontos a cada 24 m, formato do fio do
  mapa) e pôr picos nas praias boas (Brava, Saco Fundo, Canoas, Conchas, Pedra Branca).
- Pistas de skate no mapa grande: ler `mundo.json` "areas" tipo "praca" (w > 40 = grande).
- Moradores andando de bicicleta/skate e surfando (hoje só o jogador).
- Fotos (preview) da bicicleta, skate, prancha e pista; tirar prints de depuração do teste.
## Prédios de serviço por dentro · branch `claude/project-thread-fddi3x` (PR #184 já na `main`; 2ª etapa em PR nova)

Pedido do Murilo: escolas, hospitais, bombeiros, polícia, hotéis, prédios, apartamentos, casas,
parques e mercados com interiores diferentes e funcionais, maiores ou menores, mais simples ou
sofisticados conforme a região.

**Feito**
- `scripts/world/interior/civic_gen.gd` (classe `CivicGen`): plantas de 17 usos novos dentro do
  `InteriorGen` (que chama `CivicGen.build` quando `CivicGen.handles(uso)`): escola, creche,
  faculdade, posto_saude (UBS), upa, hospital, bombeiros, delegacia, base_policia, batalhao,
  hotel, pousada, supermercado, atacarejo, salas_comerciais, kitnets, apartamentos_alto.
  Esqueleto comum: corredor no eixo comprido, duas faixas de salas, escada enclausurada numa
  ponta da faixa A (pé, 5 degraus e topo dentro da caixa; o pé fica onde o `nav.gd` espera).
  Porte por classe/rede (pública × particular), suítes (quarto + banheiro + entradinha), celas
  com grade (`X` na planta, `C_GRADE`), garagem de viaturas com `veiculos` no def (viatura fica
  fora: o teto de 2,85 m não cabe o caminhão), hotel com `diaria` no def, empregos por prédio.
- `apartamentos` com `padrao` = `kitnets` ou `alto` no spec vira o uso correspondente.
- Catálogo: `tools/content/objetos_servicos.py` → `data/objects/servicos.json` (96 móveis);
  `tools/content/interiores_servicos.py` → `data/interiors/*.servicos.json` (cômodos, arranjos,
  programas das salas comerciais e acabamentos); `data/surfaces_servicos.json`. O `DB` junta
  `X.servicos.json` em `X`. Os dois scripts validam ids de móvel e superfície.
- Teste: `godot --headless --path . -- --tool=civic_test [--v] [--uso=hotel] [--dump=/tmp/x.json]`
  (alcance a pé desde a porta da rua passando pelas escadas, cômodos e móveis obrigatórios,
  unicidade, mesma semente = mesmo prédio).

**Estado do teste**: `civic_test` passa inteiro (46 prédios, ~40 s) e já roda na verificação do
GitHub. Ajustes que vieram dele: escada virou caixa própria (antes abria buraco no corredor),
hall do prédio alto com 7 fileiras e portas sociais dos dois apartamentos, divisa das suítes
vira parede antes da porta, quitinete de até 40 m² usa a planta de sala-quarto
(`layout_unit(..., {"kitnet": true})`), escola térrea sempre com sala de aula. No mobiliador, as
fileiras (carteiras, gôndolas, bancos) agora são montadas de uma vez e o caminho é conferido no
fim (`_rows` → `_rows_pass`, `_fits_direct`): a faculdade de 4 andares caiu de 15 s para 2 s.
Fileiras de carteira usam corredor de 0,62 m e passagem central (senão a busca de caminho recusa).

**Ligado ao mapa** (`scripts/world/costa_verde/civic_plan.gd`, `data/world/servicos.json`):
`CivicPlan.of(data, InteriorStreamer.REGIONS)` lê o `predios.dat` uma vez (~0,5 s), estima os
moradores por bairro e escolhe, por cota, quais prédios viram posto, creche, mercado, base
comunitária (por bairro) e UPA, hospital, bombeiros, delegacia, batalhão, atacarejo, hotel,
faculdade (por cidade); pousada em vila/serra/litoral. Todo `campus` é escola (pública ou
particular pela classe do bairro). Nomes sérios e sem repetir na cidade ("UBS …", "Hospital
Municipal Dra. …", "3ª Delegacia de Polícia", "Escola Estadual Professora …"), sobrenomes que
soam como piada ficam de fora. No streamer: `spec_for` → `_civic_spec` põe uso, nome, rede e
letreiro (cores por uso em `SIGNS`); torre e lâmina entram; prédio de morar vira quitinete
(bairro D/E, centro velho) ou alto padrão (bairro A); lado máximo de 70 m só para serviço.
Hoje: 1.688 prédios de serviço no mapa. Teste: `-- --tool=civic_map_test [--v]` (na verificação).
Mobiliador: fileiras com `quebra` (corredor transversal) e `dupla` (gôndolas e porta-paletes de
costas): mercado e atacarejo cheios.

**Funcional** (2ª etapa, nova PR a partir da `main` depois que a #184 entrou pela #190):
`scripts/world/civic_service.gd` (classe `CivicService`, textos e valores em
`data/world/servicos_uso.json`). O `player.gd` pergunta ao `CivicService.prompt` antes da compra
comum e o `has_key_for` aceita a chave do hotel; o `game_root` liga `interiors.built` →
`CivicService.on_built` e chama `_civic_down` no `on_player_down`.
- Saúde (`atendimento_saude`): hospital, UPA e posto atendem e curam; SUS de graça com espera que
  depende da gravidade, particular cobra a consulta (R$ 350) e espera pouco.
- Hotel e pousada (`recepcao_hotel`): portas `quarto_*` nascem trancadas; a diária do def aluga um
  quarto e a chave abre só ele até o meio-dia seguinte (`CivicService.rentals`).
- Mercado (`mercado` + `caixa`): no horário, o caixa com funcionário vende as compras do mês,
  o atacarejo vende fardo e o autoatendimento vende a compra pequena (itens novos em `items.json`).
- Delegacia (`atendimento_policia`): registrar ocorrência ou se entregar quando procurado.
- Quem apaga fora da fatia feita à mão acorda no hospital ou UPA mais perto (público não cobra);
  preso vai para a delegacia ou batalhão mais perto.
- Empregos: `tools/content/empregos_servicos.py` acrescenta 40 empregos em `data/jobs.json` e
  9 uniformes em `data/appearance.json` (anexa sem reformatar); `vida.json` → `empregos` ganhou
  os usos de serviço; no `region_sim._work_in` (fio da IA) o tipo do prédio vem do `CivicPlan`.
- `civic_map_test` monta hotel, hospital, UPA, mercado, atacarejo e delegacia e confere tudo isso.

**Próximos passos**
1. (feito) `civic_test` passando e na verificação do GitHub.
2. Fotos por dentro: `preview_building --gerar=uso:semente:w:d:andares:classe --fotos=dentro`.
3. (feito, ver acima) Ligar ao mapa: escolher em tempo de execução (os ids do `predios.dat` mudam a cada bake)
   quais prédios viram serviço, por cotas por população (UBS 1/12 mil, UPA e hospital ≥1 por
   cidade, bombeiros 1/60 mil, delegacia 1/50 mil, batalhão 1 por cidade >100 mil, base
   comunitária 1 por favela, hotel 2–6 por cidade, pousada em vila/serra/litoral, supermercado
   1/10 mil, atacarejo 1/100 mil, creche 1/8 mil); `campus` (kind 13) = escola. No
   `interior_streamer.gd`: USES para campus/torre/lâmina, `spec_for` com uso/nome/rede e
   `supported()` com lado maior para uso institucional. O fio dos veículos/interiores mexe em
   distâncias, MAX_FLOORS, portas e entrada/saída do streamer: não mexer nisso.
4. (feito, ver "Funcional") Falta: viaturas e ambulâncias estacionadas a partir de `veiculos` do
   def; camareira com chave dos quartos (NPC); internação de NPC ferido no leito (`internado`).
5. Parques (praças do mapa) com parquinho, ATI, mesas e bancos — os móveis já estão no catálogo.

**Comércio de bairro com função** (3ª etapa, 21/12/2026, mesma branch, PR nova sobre a `main` da #254).
Pedido: "prédios com função" no mapa reduzido (Porto Aurora, Capim-Santo, orla e serra).
- `scripts/world/costa_verde/commerce_plan.gd` (`CommercePlan.of(data, civic)`, ~2 s ao abrir):
  decide o negócio de cada comércio, galpão e térreo de prédio do mapa (os ids mudam a cada
  bake, então é em tempo de execução), bairro por bairro, com `data/world/comercio.json`:
  cotas por moradores (padaria 1/2.600, farmácia 1/3.500, igreja de salão 1/3.200, oficina
  1/9.000, agência 1/60 mil…), espaçadas; galpão que sobra vira oficina, serralheria,
  distribuidora ou templo; o resto sorteado por peso (bar, mercadinho, lanchonete, salão…) sem
  repetir o vizinho colado; cidade com 30+ lojas sempre tem o básico (`minimo_cidade`). Nomes
  brasileiros únicos no bairro ("Mercadinho do Alê", "Padaria Nossa Senhora de Fátima").
  Hoje: 30.877 comércios de 35 tipos. API: `info(id)` → {tipo, nome, cidade, bairro, classe,
  em} e `kind_of(id)`. Sobrado com loja vira o comércio inteiro com a casa do dono em cima.
- Streamer: `_civic_spec` põe `spec.loja`, letreiro e cores (`letreiros`); loja inteira ganha
  `uso = loja` e o nome; loja no térreo de prédio de apartamentos fica no 1º salão.
  `InteriorGen` (VERSION 4): `_pick_shop` usa `spec.loja` uma vez, `_shop_building` usa os
  `fundos` do programa e os `dias`; o cômodo de venda leva `loja` no def (`comodos[ch].loja`).
- Conteúdo: `tools/content/objetos_comercio.py` → `data/objects/comercio.json` (30 móveis:
  forno de pizza, buffet, guichê e caixa eletrônico, elevador de oficina, banheira de pet,
  vitrines de ótica/joias/celular/perfume…); `tools/content/comercio.py` →
  `data/interiors/{programas,comodos,arranjos}.comercio.json` (27 programas novos), o
  `comercio.json` e anexos em jobs (27), items (26), activities (`trabalhar_servico`, trabalho),
  cotidiano (12 alimentos, 3 entregas) e `vida.json` → empregos (35 tipos).
- Uso: `scripts/world/business_service.gd` (`BusinessService.prompt`, chamado no `player.gd`
  logo depois do `CivicService`). Cada tipo lista em `comercio.json` → `vendas` o móvel (tag)
  e o que vende: comer na hora (vai para o metabolismo), comprar para a sacola, curativo na
  farmácia, cortar cabelo, consertar o carro na oficina/borracharia (carro do jogador perto da
  porta), consertar celular molhado, aposta na lotérica, pagar fatura/aplicar/resgatar na
  agência, lavanderia, dentista, autoescola. Fora do horário do programa: "Fechado agora".
  Cobra pelo extrato da casa (`household.move`). Não exige funcionário visível: o fio dos
  moradores (`home_life.gd`) põe o funcionário do turno nas vagas `funcionario` dos móveis com
  atividade de trabalho; o `region_sim._work_in` já dá o emprego pelo tipo da loja.
- `local_orders._shop_type` usa o `CommercePlan` (entrega de restaurante, pizzaria, açaí).
- Teste: `-- --tool=commerce_test [--v]` (na verificação): plano igual em duas rodadas, básico
  por cidade, nomes, um interior de cada tipo montado e o móvel que atende de cada um.

**Próximos passos do comércio**
1. Ícones no minimapa (fio do minimapa, `data/world/mapa_icones.json`): usar `kind_of(id)`.
2. Posto de combustível (kind 22) com loja de conveniência por dentro; igreja e serralheria
   ainda sem balcão de serviço (o uso é o culto e o trabalho de quem está lá).
3. Fotos por dentro de uma padaria, oficina e agência (`preview_building`).

**Escritórios do centro** (4ª etapa, 22/12/2026, pedido "centro com arranha-céus funcionais, com
trabalho, pessoas de terno trabalhando de verdade").
- `scripts/world/costa_verde/office_plan.gd` (`OfficePlan.of(data, civic)`): prédio ou torre de
  vidro, e a fração por estilo de bairro de `vida.json` → "escritorios" (regra do fio dos
  moradores, mesmo sorteio), sem serviço público nem loja do CommercePlan. Cada prédio ganha nome
  ("Centro Empresarial Atlântico") e cada andar acima do térreo uma empresa de um dos 16 setores
  de `data/world/escritorios.json` (advocacia, contabilidade, seguradora, imobiliária, call
  center, TI, construtora, agência marítima perto do porto, consultórios, coworking,
  publicidade, RH, idiomas, despachante, sede regional de banco, andar vago). Empresa grande
  ocupa andares seguidos; setor repetido no mesmo prédio pesa menos (`repeticao`); rede com
  várias unidades vira "… · Unidade {bairro}". API: `info(id)`, `company(id, andar)`,
  `companies_of(setores)`.
- Streamer: `uso = escritorio`, nome, `empresas` e letreiro no spec. `InteriorGen._offices`
  (VERSION 5): térreo `lobby_escritorio` (portaria, catracas, quadro de empresas); cada andar
  com o salão do setor (`call_center`, `secretaria_juridica`, `open_space_ti`…) e a faixa de
  salas do setor (sala de advogado, consultório, servidores, treinamento…); o cômodo leva
  `empresa` e `setor` no def. Prédio com 5 andares ou mais (escritório e apartamento) tem porta
  de elevador no hall de cada andar (`cond_extra.elevador`, regra no fim de `arranjos.hall`).
- Conteúdo: `tools/content/objetos_escritorios.py` → `data/objects/escritorios.json` (17
  móveis) e `tools/content/escritorios.py` → `comodos/arranjos.escritorios.json`,
  `escritorios.json`, tarefas `data/life/carreiras/{call_center,escritorio,advocacia}.json`;
  anexa empregos (jobs.json), rótulos `escritorio_<setor>` (vida.json) e 3 carreiras.
- Uso (`scripts/world/office_service.gd`, chamado no `player.gd` antes do BusinessService):
  elevador abre a lista de andares (`scripts/ui/choice_panel.gd`, teclas 1–9, Esc fecha) e leva
  ao mesmo ponto do hall no outro andar; quadro de empresas e portaria mostram quem está em cada
  andar; a recepção da empresa atende no horário do setor: seguro do carro (30 dias; na oficina
  o conserto cai para a franquia), consulta particular (cura), imposto de renda, licenciamento,
  idiomas, coworking, "ver vagas" (abre Carreiras no celular).
- Carreiras do jogador com `setores` em vez de `usos`: a vaga é a empresa do setor mais perto e
  o ponto é batido no andar dela (`careers._nearest_office`, `base.andar`).
- Teste: `-- --tool=office_test [--v]` (na verificação).
- Combinado com o fio dos moradores (PR 263): quem trabalha e em que prédio é dele
  (`region_sim._work_in`); a planta e a empresa de cada andar são deste fio.

**Rodoviária e aeroporto** (5ª etapa, 22/12/2026).
- O prédio `terminal` do mapa (tipo 17) passa a ter interior: com mais de 150 m é aeroporto
  (320x60, 3 andares), senão rodoviária (86x34, 2 andares). Streamer: `_terminal_spec` dá uso,
  nome ("Aeroporto de {cidade}", "Terminal Rodoviário de {cidade}") e letreiro; lado máximo
  `MAX_SIDE_TERMINAL` (330 m).
- Planta (`CivicGen._rodoviaria`, `_aeroporto`): saguão comprido no meio. Rodoviária: guichês
  com o nome de cada viação, lanchonete, farmácia, banca, guarda-volumes, sala de embarque com
  portas para a plataforma, sala dos motoristas; em cima restaurante e administração.
  Aeroporto: check-in com balcões em fileira e três portas na fachada, lojas, locadora,
  Polícia Federal; do lado do pátio raio-x, sala de embarque com portões e restituição de
  bagagem; 1º andar praça de alimentação, sala VIP, mirante; 2º administração e centro de
  operações. Lojas são unidades `loja_N` com tipo do comércio (atendem pelo BusinessService).
- Conteúdo: `tools/content/objetos_terminais.py` → `data/objects/terminais.json` (11 móveis) e
  `tools/content/terminais.py` → `comodos/arranjos.terminais.json`, `data/world/viagens.json`
  (viações, companhias aéreas, preço por km, horários, destinos fora do mapa), 6 empregos.
  Peça única com `n` [a, b] coloca uma só (o furnisher não repete a peça na regra): o gerador
  troca por `"n": "encher"` com `max`.
- Uso (`scripts/world/terminal_service.gd`, no `player.gd` antes do OfficeService): guichê ou
  check-in abre a lista de destinos (ChoicePanel) e cobra; a passagem fica no meta `passagem` do
  jogador com a hora da próxima saída. No aeroporto o raio-x é obrigatório: arma de fogo,
  explosivo ou arma proibida é apreendida e vira ocorrência (1 estrela). O portão espera até a
  hora e embarca: ônibus para outra cidade do mapa leva à rodoviária ou praça de lá
  (`game.teleport_player`); destino fora do mapa é ida e volta (passa a viagem e os dias, volta
  ao mesmo terminal). Painel mostra as próximas partidas.
- Desempenho: o aeroporto (149 cômodos) mobilia em ~5 s numa tarefa de fundo. As faixas são
  completadas com lojas e salas de tamanho normal (`_fill_shops`, `_fill_rooms`) e cômodo de
  terminal com mais de 150 m² usa grade de 40 cm no furnisher. Com cômodo gigante e grade de
  20 cm levava 15 s e travava o `teleport_test` no CI (a célula de chegada esperava na fila).
- Teste: `-- --tool=terminal_test [--v]` (na verificação). Usa os terminais do mapa e, se o mapa
  não tiver aeroporto (recorte novo), uma planta de exemplo do mesmo tamanho.

**Autódromo, zoológico e hangar** (6ª etapa, 22/12/2026).
- Marcação combinada com o fio do mapa: área do mundo.json com `tipo` "autodromo", "zoologico"
  ou "aeroporto" e a lista opcional `"predios": [{"uso": ..., "c": [x, z]}]`. Usos: boxes,
  torre_controle, arquibancada, centro_medico, bilheteria, veterinaria, terminal, hangar.
  `VenuePlan` (`scripts/world/costa_verde/venue_plan.gd`, `VenuePlan.of(data)`) liga cada ponto
  ao prédio de centro mais perto (até 60 m) e dá o nome ("Boxes · Autódromo Internacional de
  {cidade}"). O streamer aceita esses prédios de qualquer tipo (`_venue_spec`); terminal de área
  de aeroporto é sempre aeroporto.
- Plantas (`CivicGen`): `_boxes` (um box por equipe com portão largo, elevador de carro, pneus
  nas mantas, ferramentas, tanque e painel da equipe; telemetria e sala da equipe atrás;
  hospitalidade e imprensa em cima), `_control_tower` (direção de prova no último andar),
  `_grandstand` (lanchonetes, bares, enfermaria embaixo; camarotes em cima), `_track_medical`,
  `_ticket_office` (guichês, catracas, loja de lembranças), `_vet_hospital` (consultórios,
  cirurgia, quarentena, cozinha dos animais, laboratório), `_hangar`. Marca "grande" usa a grade
  de 40 cm no furnisher, como o terminal.
- Conteúdo: `tools/content/objetos_lugares.py` → `data/objects/lugares.json` (17 móveis) e
  `tools/content/lugares.py` → `comodos/arranjos.lugares.json`, `data/world/lugares.json`
  (nomes, 14 equipes, calendário de corridas, ingressos, dia de pista, alimentação dos animais),
  9 empregos.
- Uso (`scripts/world/venue_service.gd`, no `player.gd` antes do TerminalService): bilheteria do
  zoológico (fecha às segundas) e do autódromo (arquibancada ou camarote, com a corrida do dia);
  painel da equipe no box inscreve no dia de pista (terça a sexta, 9h às 17h;
  `VenueService.has_track_day(player)` é para o fio dos carros liberar a pista); direção de
  prova e telão mostram o calendário; mapa do parque, os horários da alimentação.
- Camping (áreas "camping" do mapa, usos "recepcao" e "banheiro" viram `recepcao_camping` e
  `banheiros_camping`): recepção com diária, mapa das trilhas e mercadinho; bloco de banheiros
  com chuveiros. Torre de área de aeroporto é torre de tráfego aéreo; uso de comércio
  ("lanchonete") monta o salão de vendas do tipo. O nome da área do mapa vale sobre o padrão.
- Conferido com o mapa da PR 255 (commit a01f98d1): os 19 pontos das 5 áreas acham prédio e
  todos ganham interior.
- Teste: `-- --tool=venue_test [--v]` (na verificação). Põe um autódromo de teste no mapa
  carregado para conferir a ligação ponto → prédio → interior.

**Próximos passos**
1. Dar ao morador do mapa o setor da empresa (`OfficePlan.company(id, andar)`) — fio dos
   moradores; o `RegionSim.is_office` já usa o OfficePlan (PR 263).
2. Avião e ônibus de verdade saindo do pátio/plataforma (hoje o embarque é corte de cena).
3. Conferir com as áreas reais do mapa quando a PR 255 trouxer as listas "predios"; recintos
   internos do zoológico (serpentário, aquário) se o mapa marcar esses prédios.
## Carregamento por partes e desempenho (branch `claude/project-thread-muq5th`)

Pedido do Murilo (2026-12-16): rodar liso com o mapa inteiro (~343 mil prédios, milhares de
moradores) e acabar com a espera ao abrir. Primeira parte na #186, segunda na PR 199.
Combinado com a frente da IA (PR 179) e da multidão (PR 185): elas ficam com o comportamento
(`_step`, `_plan`, `pace`, `scripts/life/`, `region_traffic.gd`); esta frente fica com o laço de
`_process`, `_bodies`, `_refresh`, a fila de famílias, o `traffic.gd` da fatia e a abertura.

### Feito
- `tools/perf_test.gd` (`--etapas`, `--quadros=N`, `--limite=ms`): abertura por etapa, quadros
  parado / andando / parado de novo, fila de famílias, moldes de carro.
- `game_root.gd`: `_stage` entre as etapas; `staged = true` monta uma etapa por quadro
  (`progress`, `ready_to_play`, `stage_ms`, `stage_max_block_ms`). Sem isso, tudo de uma vez.
- `main.start_game` + `scripts/ui/loading_screen.gd`: tela de carregamento por cima da partida
  em etapas; espera as células (`CostaVerde._missing`) e as famílias a < 120 m
  (`RegionSim.near_jobs`), no máximo 4 s, e some.
- `CityBuilder.build_staged`: a fatia em partes (um quadro por etapa e por prédio).
- `VehicleCache` (`vehicle.gd` chama no lugar do `VehicleBuilder.build`): molde por modelo,
  guardado como `PackedScene`, cor trocada nas cores dos vértices (marcadora `MARK`), freio e
  farol com material próprio por carro. Montar leva 50–120 ms; a cópia ~1 ms.
- `RegionSim`: níveis (perto todo quadro; longe em rodízio com `orcamento_agenda_ms`, tempo
  acumulado em `Person.sim_f`/`sim_t`); células ativas + anel preparado (`raio_preparo`) com
  fila de prédios por distância (`orcamento_familias_ms`); `prime(pos, raio)` na abertura;
  corpos em outra thread (`HumanBuilder.start`, `_finish_bodies`).

### Rodada 3 (2026-12-17, PR em cima da main 93f9407a)
- Medidor por sistema: chamar à mão o `_process`/`_physics_process` de cada nó com script e
  somar por arquivo (foi como achei os custos abaixo; o código da sonda está no histórico
  desta seção, não ficou no repo).
- `sim_world.gd`: necessidades em rodízio (`NEEDS_EVERY`, um oitavo por quadro, tempo acumulado
  em `Person.sim_t`): 12 → 3 ms.
- `player.gd`: `_update_prompt` (busca de portas, carros e gente, ~1,7 ms) 10 vezes por
  segundo em vez de todo tick de física: 12 → 1 ms.
- `traffic.gd`: carro a mais de `FAR_R` (150 m) do foco anda um tick a cada `FAR_EVERY` (4),
  com o tempo somado (`Car.acc_t`): 7 → 1 ms.
- `RegionSim`: fila de famílias por célula (`_queue`, `_order`), ordenada uma vez ao entrar;
  um prédio grande monta uma família por vez (`_populate_begin`/`_populate_step`); o mínimo
  do rodízio caiu para n/128 por quadro. Pior quadro andando: 590 → 210 ms.
- Abertura em etapas ganhou "cavalos" (o `place_player_horse` monta a célula do pasto na hora).

### Medições (headless, container Linux)
- Quadro com o jogo assentado: 77 → ~26–35 ms. Sobra por sistema: `region_sim` ~10 ms (fila
  4 ms + agenda 2 ms + corpos), `region_traffic` ~5 ms, `sim_world` ~3 ms.
- Abertura (main 93f9407a, de uma vez): ~19 s; cidade 5,2 s, trânsito 3,1 s, mapa 2,7 s
  (o campo da Costa Verde passou a ser carregado ali), jogador 1,5 s. Em etapas a tela não
  congela; o maior bloco é um prédio da fatia ou o relevo (~1 s).

### PC do Murilo (2026-12-22, medição interrompida a pedido dele)
- Ryzen 7 5700X (8 núcleos/16 threads), RTX 3060 12 GB (driver 621.40), 32 GB, monitor
  2560x1440 a 99 Hz. Opções salvas dele: qualidade "ultra", tela cheia, VSync.
- Com a CPU disputada por outros programas não saiu FPS confiável. Visto: GPU com 5–25 % de uso
  no 3D (sobrando, esperando a CPU); depois do pico da abertura (~1 min com ~11 núcleos, threads
  de interiores/células/corpos) o jogo usa 0,7–1,9 núcleo: preso na thread principal.
- Abertura lá: 70–80 s (cidade 17–33 s, trânsito 11 s, mapa 10 s, interiores 7 s).
- `perf_test` agora aceita `--qualidade=ultra` e `--opcoes` (opções salvas do jogador) e, com
  tela, imprime GPU/CPU de render e chamadas de desenho. Repetir no PC com tudo fechado:
  `--qualidade=media` a 1080p e `--opcoes` a 1440p.
- Testado na nuvem e desfeito: `physics/3d/run_on_separate_thread=true` deixa o quadro ~28 %
  mais curto, mas quebra todo raio/forma consultado fora do `_physics_process` ("Space state is
  inaccessible", `move_and_slide` no passo). Para ligar, antes é preciso levar as consultas de
  `_process` (RegionSim._ground, NpcBody, câmera, interação do jogador...) para o tick de física.
- Na main ed47d2f (nuvem, 4 núcleos): quadro ~37–44 ms parado; por script: region_sim 8 ms,
  region_traffic 5,7, traffic 4,2, sim_world 3,4, npc_body 2,4. A física roda ~2 ticks por
  quadro quando o quadro passa de 16 ms, então o que está no `_physics_process` pesa em dobro.

### Rodada 5 (2026-12-22, main f4f0025a, só nuvem)
- Na main: quadro 18–32 ms (varia muito entre rodadas no container), abertura ~21 s.
  Com as PRs 264 (carros), 272 (animações) e 273 (chão e plantas) juntas num branch local:
  39–57 ms e abertura 34 s (cidade 14 s em vez de 6 s, trânsito 7,7 s em vez de 3,4 s).
- `traffic.gd` e `region_traffic.gd` continuam no `_physics_process`, mas andam uma vez só por
  quadro desenhado, com o tempo dos passos pulados somado (`_held_dt`, teto de 0,2 s). Só pula o 2º passo do motor no
  mesmo quadro (`_held_tick` muda); chamado à mão no mesmo passo, como no `check` dos ônibus, anda sempre. Com a
  física a ~1,8 passos por quadro, o custo caiu de ~6–8 para ~3,5 ms (região) e de ~3–4 para
  ~1,7 ms (cidade). Verdes: traffic_test, traffic_lights_test, region_test, vehicle_test,
  car_transition_test, drive_test.
- `perf_test --scripts`: chama à mão o `_process`/`_physics_process` de cada nó com script e
  soma por arquivo, andando de carro. Também imprime passos de física por quadro e o censo de
  nós (35–45 mil; Porto Aurora tem ~17 mil, um prédio de escritórios aberto ~4,5 mil).
- Por script andando (com 264/272/273): region_sim 6–10 ms (fila de famílias 2, agenda 1,4,
  `_bodies` 1,1, perto 0,9), region_traffic 3,5, sim_world 2,5–3, npc_body 1,6–2, traffic 1,7,
  player 1,2. Física em thread própria segue pendente: ~70 consultas em 27 arquivos.
- Teleporte que às vezes travava 11–15 s (teleport_test no CI, "fatia"/"mar" depois de "rural"):
  a célula de destino já tinha sido pedida antes pelo streaming normal, como tarefa de baixa
  prioridade, e `_claim_cell` esperava por ela. A fila de baixa prioridade da WorkerThreadPool
  usa só ~30 % das threads (1 thread num runner de 4 núcleos) e é dividida com corpos de
  morador, interiores, GPS e trovões. Agora `preload_around` pede de novo na frente (alta
  prioridade) e a tarefa de fundo vira órfã, esperada quando acaba (`_orphans`). Reproduzido
  enchendo a fila com 30 tarefas de 400 ms: 11.034 ms antes, ~900 ms depois. Se passar de 2 s
  esperando uma célula, `costa_verde.gd` imprime quanto foi fila e quanto foi montagem.
- Cada pedido de célula leva um número (`_task_seq`, também no resultado em `_done`): o
  `_process` só fecha `_tasks[k]` quando o número bate, senão é o resultado repetido da órfã.
- `_bodies` pula logo quem está a mais de `VIEW_LIMIT` (210 m) sem corpo, fala ou pedido.
- Abertura por frente (nuvem): 264 (carros) leva "transito" de 3,4 para 7,6 s (13,9 s em
  etapas, maior bloco 2,2 s; 103 moldes em vez de 69); 272 e 273 sozinhas não mudam a abertura.
  Frente dos carros avisada (montar moldes aos poucos ou guardá-los em `user://`).
- Já falham na main f4f0025a, sem relação com esta frente: family_queue_test ("não houve pausa
  nos dois estágios", "morador órfão ao descarregar"), densidade_test ("nenhuma pessoa no
  comércio") e physics_test (correção no commit fb4da197 da PR 270).
- A mesma fila prendia o streaming normal (9 de 25 células depois de 10 s com a fila cheia):
  as células vizinhas da do jogador agora vão na fila da frente; o anel de fora segue no fundo.

### Próximos passos (na ordem)
1. Picos andando (~200 ms): `StreetGraph.build` ao trocar de célula (~60 ms) e `_refresh`
   (~10 ms); passar o grafo para uma thread.
2. `region_sim`: fila de famílias e `_bodies` (varre os ~4,4 mil moradores a cada 0,15 s).
3. Abertura: `CostaVerde` "campo" (2,1 s) e relevo da fatia (1,1 s) em thread; molde de
   carro em disco (`user://`) para a primeira abertura.
4. Meta: dá para andar em < 5 s e nenhum quadro passa de 50 ms no `perf_test`.

## Campo, mata, bichos e cavalos (branch `claude/project-thread-8sni8l`)

Pedido da Marcia: animais, casas de campo, cabanas no mato, lagoas, cachoeiras, acampamentos,
povoados, NPCs nesses lugares (trilheiros, caçadores, assassinos), montanhas mais reais, mata
densa, cavernas; depois "cavalos nos lugares certos" (estavam soltos no meio do pasto).

Feito (código novo em `scripts/world/costa_verde/wilds.gd`, `wild_builder.gd`,
`scripts/actors/animal.gd`, `animal_builder.gd`, `wildlife.gd`; dados em `data/world/campo.json`
e `data/animais.json`):
- `Wilds` (em `WorldData.wilds`): sorteio fixo por célula, ao carregar (~1,6 s): 669 lagoas,
  722 cabanas (22% abandonadas), ~206 casas de campo na beira de estrada rural, 357
  acampamentos (perto de água), 716 cavernas (lapas nas encostas), 401 mirantes nos picos, 141
  cachoeiras (trechos íngremes dos rios, fora de cidade), 19 povoados (casas, capela, venda,
  bar, escola, pracinha, postes), 413 piquetes de cavalo e ~3.500 trilhas ligando tudo.
  `Wilds.carve` mexe no relevo: cova das lagoas, platô das construções, leito em degraus das
  cachoeiras (o trecho do rio vira poços planos + quedas; `river_skip` tira esse trecho da fita
  do rio em `CostaVerde._rivers`).
- Serras: `WorldData.mountain_detail` (cristas e ravinas por ruído em crista, cresce com altura
  e inclinação, some perto de via/cidade/água). Pedras soltas nas encostas (`WildBuilder.scree`).
- Mata: `vegetacao.json` com sub-bosque (samambaias, xaxim, palmito, bromélia, tronco caído,
  toco, cipoal), densidade variando por ruído (mata fechada e clareiras). Formas novas em
  `Vegetation._build` (samambaia, tronco_caido, toco).
- Desempenho: colisão de troncos e caixas da célula repartida em corpos de até 48 formas
  (Jolt refazia o composto a cada forma): célula de mata foi de ~320 ms para ~18 ms na thread
  principal.
- Cavalos: `HorseHerds._spawn_cell` agora só põe cavalos dentro dos piquetes cercados (cerca de
  3 tábuas, porteira, baia coberta, cocho, feno); o cavalo do jogador fica no piquete mais perto.
- Bichos (`Wildlife` em `game.wildlife`): 16 espécies (capivara, veado, tatu, quati,
  cachorro-do-mato, onça-parda, onça-pintada, anta, javali, jacaré, gado, galinha, cachorro,
  garça, urubu, arara). Fogem, pastam, deitam; onça caça outros bichos e ataca gente de perto à
  noite ou provocada; javali e jacaré atacam feridos/encurralados; cachorro late; garça voa no
  susto; urubu e arara planam. Tiro (`Ballistics` chama `Animal.hit`) e golpe
  (`Wildlife.melee`); matar silvestre protegido = crime "caca_ilegal", criação = maus-tratos.
  "E  Carnear" põe a carne na caixa de isopor (vende junto com o peixe).
- Lagoas servem para pescar (`FishWater.sample`).

Falta (próximo agente):
1. **NPCs do campo** (não começou): `campo.json` já tem "gente" (morador_campo, povoado,
   campista, trilheiro, caçador, assassino) com rótulos, estilos de roupa (adicionados em
   `appearance.json`: campo, trilha, caca, assassino), armas e falas. Ideia: no
   `RegionSim._activate`, popular os lugares de `wilds.sites_in_cell` (famílias nas casas de
   campo/cabanas/povoados; campistas no acampamento; trilheiros andando pelas `wilds.trails`;
   caçadores com espingarda atirando em bichos via `wildlife.near` + `Animal.hit`; assassino na
   cabana abandonada/caverna que persegue adultos e o jogador). Usar `ActionGate` em tudo
   (assassino nunca mira criança; adolescente só desmaia). `_plan` precisa de um ramo para
   `p.get_meta("papel")` e `_next` precisa de caminho em linha reta fora das ruas.
2. (Feito em 16/12, 2ª rodada) Main juntada (conflito em `horse_herds.gd`: ficou o piquete
   desta frente + `_track`, `ground_at` e `_open_pasture` da main). `horse_fish_test` passa:
   o cavalo do jogador mora num piquete cercado, então o teste galopa num pasto aberto perto
   (`HorseHerds.open_pasture_near`) e confere os cavalos dentro do piquete mais perto
   (`nearest_paddock_with_horses`, `in_paddock`). Assobio de perto com o cavalo fechado no
   piquete agora tira ele pela porteira (`paddock_gate`). Os outros passos ficam com o CI.
   Atenção: o sorteio do `Wilds` muda um pouco de uma partida para outra (piquetes 410–418),
   então não dá para fixar coordenada de piquete em teste.
3. Fotos e ajuste visual: preview_world com `--ponto=nome:x:z:zoom` (lugares perto do começo:
   acampamento -5166,-888; cabana 383,-4968; lagoa -4548,-1626; caverna 2281,-4361; casa de campo
   -1930,-4606; mirante 2156,-5719; povoado -6024,1298; piquete -4992,291; cachoeira
   681,-4011). Pedras (`rocha`) ficam com cara de bola; trilha poderia ter shader próprio.
4. Interior das cabanas/casas de campo/povoados (os prédios sintéticos têm id -1 e o
   `InteriorStreamer` não monta interior para eles).
5. Bichos não aparecem no mapa do estado nem no minimapa; onça/javali não têm som.

## Noite com chuva: contornos claros e chiado (branch `claude/project-thread-1303zd`, base main)

Sintoma (foto da v7, 21:30, garoa, câmera aberta): contorno claro em volta de tudo (árvores,
fios e prédios parecendo arame), árvores como manchas escuras, chão com chiado.

- Causa: a nitidez do filtro de lente (`assets/shaders/post/lens.glsl`) somava até ±0,08 de
  brilho fixo nas quinas. De dia isso é pouco; de noite a cena inteira tem brilho ~0,02, então
  cada quina (e a linha escura do `outline.gdshader`) ganhava um halo claro do tamanho da cena,
  e a textura do chão molhado virava chiado. O grão também subia 2,5x à noite e 1,6x no escuro.
- Correção: limite da nitidez proporcional ao brilho local (no máximo ~10%); grão à noite
  1,4x (era 2,5x) e no escuro 1,15x (era 1,6x).
- Segunda causa (achada depois): a linha do `outline.gdshader` tinha cor fixa 0,06, que à noite
  fica MAIS clara que o fundo (~0,02) e a exposição automática ainda aumenta. Agora a cor da
  linha cai para 10% com `cv_night` e a força para 60%. Conferido com cena pequena no lavapipe:
  com `cv_night=0` as caixas ganham contorno lilás claro; com `cv_night=1` o contorno some.
- Falta: conferir no jogo inteiro, à noite com chuva, no PC da Marcia. Se ainda sobrar brilho,
  olhar o SSIL/volumétrica com chuva.

## Controle: DualSense, Xbox e 8BitDo (branch `claude/project-thread-vjf3ro`)

Feito: `scripts/core/pad.gd` (classe `Pad`) cria as ações no controle ao lado do teclado e guarda
qual aparelho foi usado por último. Um mapeamento só serve para todos (o Godot 4.7 lê pelo SDL na
posição do botão); só o rótulo muda (`Pad.style`: "ps", "xbox" ou "nintendo", pelo nome do
controle; 8BitDo em modo Switch/D-input vira "nintendo", em modo XInput vira "xbox").
- Analógico esquerdo anda; direito mira a pé (com ajuda de mira de 9° segurando L2/R2), espia no
  binóculo e gira a câmera no carro/cavalo (ou a pé segurando R1). L3 corre (toque trava até
  soltar o analógico). R2 atira/acelera, L2 mira/freia. Mapa: Create/Back ou touchpad.
- Ícones desenhados (`scripts/ui/pad_glyph.gd`) nos avisos, na pausa, no táxi e no mapa; os
  avisos de player.gd continuam escritos com teclas ("E  Conversar") e `Pad.prompt_key` traduz.
- Vibração em tiro, dano, batida de carro e queda; luz do DualSense (âmbar, vermelho com pouca
  vida, vermelho/azul com a polícia atrás) via `Input.set_joy_light`.
- Menu inicial, opções (foco do Godot), pausa (○/B fecha), mapa, roda de armas (L1 + analógico
  direito, direcional ← → troca dentro da fatia), táxi (↑↓ e ✕) e pesca (← → troca isca).
- Teste: `tools/pad_test.gd` (no CI). Fotos: `xvfb-run ... -- --tool=pad_test --out=/tmp/pad`.

Falta (não testado com controle de verdade, só eventos simulados):
1. Conferir no PC da Marcia com DualSense (USB e Bluetooth) e 8BitDo nos três modos; ajustar
   zona morta (`Pad.DEAD`), velocidade da câmera e da mira se ficar ruim.
2. Gatilhos adaptativos e áudio háptico do DualSense: o Godot não expõe; precisaria de GDExtension.
3. Giroscópio para ajuste fino da mira (`Input.get_joy_gyroscope` existe no 4.7) com opção no menu.
4. Remapeamento de botões no menu de opções e opção de inverter/sensibilidade do analógico.
5. Alguns textos ainda citam teclas (ex.: "Esc mostra os comandos" no aviso de boas-vindas).

## Minimapa detalhado · branch `claude/project-thread-ue0fxw` (PR para a `main`)

Feito:
- `scripts/ui/state_map.gd`, `cell_mesh()`: o desenho de perto de cada célula de 250 m (usado
  pelo minimapa e pelo mapa do estado com zoom) agora tem camadas: copas de árvore por bioma
  (mata, amazônia, parque, eucalipto, mangue, cerrado, pasto...), praças (piso, grama, caminhos,
  chafariz), campos com as linhas, cemitérios com covas, pátio de escola com quadra, rodoviária;
  calçada, meio-fio, asfalto escuro, pintura (tracejado, faixa dupla amarela, faixas de rolamento,
  acostamento, canteiro central, trilhos com dormentes, marcas de pneu na terra), faixa de
  pedestre antes dos cruzamentos, ponte mais escura; prédios com sombra (maior quanto mais
  andares), telhado por tipo (duas águas com cumeeira, galpão ondulado, laje com mureta, casa
  de máquinas e ar), piscina, e telhado colorido nos prédios de serviço (cruz vermelha na saúde).
  O mapa do estado monta no máximo 6 células novas por quadro; o minimapa 2 (a do jogador sempre).
- `scripts/ui/hud.gd`, `MiniMap`: carros na cor de cada um (estacionados, trânsito da fatia e
  do mapa grande), ônibus e táxi; ícones de serviço (saúde, polícia, bombeiros, escola, hotel,
  mercado) vindos do `CivicPlan`; nomes de rua girados ao longo da via (até 4, sem sobrepor);
  casa e destino presos na borda quando saem do quadro; pontos cardeais N/L/S/O; barra de escala;
  zoom que abre dirigindo rápido (2,1 → 1,0 px/m); borda pisca vermelho/azul com polícia atrás.
- `tools/minimap_shots.gd`: fotos do minimapa em Porto Aurora, Canto do Forte, um bairro de
  outra cidade, mata e procurado (`--out=/tmp/mm`).

Pendente / ideias seguintes:
1. O fundo (mapa assado a 20 m por pixel) ainda fica borrado entre os prédios; dá para pintar o
   chão urbano por lote (quintal, muro) ou assar o `mapa.dat` com mais resolução.
2. A fatia feita à mão (`MiniMap.build_image`, 1 px/m) não ganhou os mesmos detalhes; hoje a
   fatia quase não aparece porque o jogo começa no mapa grande.
3. Rios e lagos de perto (margem desenhada), cachoeiras, trilhas e acampamentos quando a frente
   de florestas entrar; ícones de loja/posto de gasolina quando houver uso para eles no CivicPlan.
4. Montar `cell_mesh` em thread (hoje é na hora do desenho; cada célula leva alguns ms).
5. Não rodei `sim_test`, `play_test` nem `physics_test`; só `check` (passou) e as fotos.

## Ruas, calçadas, quarteirões e chão (thread "Detalhar ruas, calçadas e cenário")

Feito e na main: PR #178 (asfalto, calçada por lote, meio-fio, rampas, piso tátil, sinalização,
postes de concreto com fiação, mobiliário), PR #189 (quarteirões cheios: modelos pequenos
`sobrado_geminado`, `casa_estreita`, `loja_sobreloja`, `predio_pequeno` e quintais no miolo pelo
`scripts/city/backyard_fill.gd`). PR deste fechamento: chão realista e muro de loja.

Chão realista (`assets/shaders/ground.gdshaderinc`): grama em três escalas de folha alongada
(sem Voronoi, que deixava cara de calçamento), terra com pedrinhas e rachadura, areia, rocha
com camadas e fendas tortas, folhiço de mata em três camadas de folhas. Parallax occlusion
(`g_pom`, até 14 passos, some quando o pixel passa de ~10 cm) e normal por diferença finita
(`g_normal`). Usado por `terrain.gdshader` (Porto Aurora), `terrain_world.gdshader` (mapa
inteiro, por bioma: o bioma que mais pesa decide o parallax) e `surface.gdshader` (padrões
`grama`, `areia` e o novo `terra` = 22). Os nomes do include começam com `g_` e o `out` se
chama `rgh` (o surface já tem uniform `rough`). Fotos de conferência: `tools/preview_city.gd`
(`gramado`, `gramado_perto`, `morro`, `areia_perto`) e `preview_world --ponto=nome:x:z:zoom`.

Muro de loja: `BackyardFill` deixa livre a faixa entre fachada e calçada de todo prédio e só
faz muro de frente em casa (loja, escola e delegacia ficam abertas).

Feito depois (postes e ruas largas, mesma PR 208):
- **Postes** (`WorldCell._street_poles`): poste de concreto (`poste_concreto`, com transformador e
  lixeira como em Porto Aurora, `data/rua.json` "mobiliario") dos dois lados de toda rua e
  avenida, alternados (um lado começa meio vão depois), a cada `poste_cada` = 30 m de cada lado
  (`data/world/vegetacao.json` "rua"). Pula a esquina (`poste_esquina` = 11 m do meio dos pontos
  marcados como cruzamento), ponte, túnel e a porta de prédio (2,5 m do meio da fachada). Tem
  colisão (entra em `trunks`). Nova Paulânia: de ~20 para ~45–95 postes por célula.
- **Luz à noite**: `GameRoot` agora tem 22 luzes de verdade (eram 14) nos postes mais perto;
  o resto da rua ganha uma poça de luz no chão (`assets/shaders/lamp_glow.gdshader`, disco
  aditivo que só aparece com `cv_night`; `CostaVerde.glow_mesh`, posição em `WorldCell.glows`,
  também nos postes de praça e de praia).
- **Ruas largas**: rua = 5,2 m de meia largura (duas faixas de 3 m e vaga de 2,2 m dos dois
  lados), calçada 3,0 m (`WorldData.HALF_WIDTH`, `WorldData.SIDEWALK`, `ROAD_CLASSES` no
  `bake_world.py`, `CORRIDOR` rua 8,3 no `cityplan.py`). Mapa reassado (ruas 15.003, prédios
  323 mil; eram 339 mil, as ruas largas comem um pouco dos lotes). Pintura no `road.gdshader`:
  eixo amarelo tracejado, linha da vaga a 3 m e marca a cada 6,5 m; minimapa igual.
- **Vagas dos dois lados**: `LaneNet.both_sides` (meia largura ≥ `dois_lados_meia_largura` em
  `data/traffic/fluxo.json`): as duas mãos estacionam no meio-fio e a faixa fica a 1,5 m do eixo.
- Fotos: `preview_world --ponto=np_noite:5735:-11299:45:135:21.5`.

Falta (em ordem):
1. Postes em viela de favela (hoje só rua e avenida têm), com gambiarra de fio.
2. ~~`drive_test` em rua de morro~~ (feito em 17/12): `smooth_street_ground()` no `bake_world.py`
   tira a curvatura do relevo até ~30 m das ruas (média só pela terra, sigma 30 m), logo depois de
   gerar as ruas. Rampa reta continua reta; a via 9973 e as pontes passam, `drive_test` código 0.
3. `life_test` falhou uma vez ("a raiva não caiu pela metade na meia-vida", 0.48): não tem
   relação com mapa; conferir se é instável.
4. Conferir numa GPU de verdade a força da poça de luz (`strength` no shader) junto com as
   luzes reais.
3. Ruas do mapa ainda sem meio-fio, faixa pintada e calçada com piso por lote (o que Porto
   Aurora já tem pelo `StreetDressing`/`RoadMarking`); portar para `world_cell.gd`.
4. `physics_test` falha na main por conteúdo de outra frente: "carrinho_camareira é pegável
   mas pesa mais que o limite" (não é deste PR).
## Mira das armas · PR 202, branch `claude/project-thread-wqspxy` (base main)

Feito:
- `scripts/ui/hud_crosshair.gd` (`HudCrosshair`, filho do `Hud` antes da roda de armas): mira
  na tela com arma de fogo ou de arremesso; esconde a setinha do mouse enquanto aparece.
  Segue `player.aim_point` projetado na tela, então serve para mouse, controle e ferramentas
  com `aim_lock`.
- Abertura dos traços = dispersão real (`Weapon.spread`) convertida em pixels na distância do
  alvo; espingarda vira anel. Com alguém sob a mira (`Player._aim_body`, 0,9 m do ponto) fica
  vermelha, desliza para o ponto do tiro e marca a pessoa com cantoneiras; criança em cinza.
- Mirando (botão direito): linha tracejada do cano ao alvo, distância em metros, câmera
  adianta até 7 m para o alvo (`game_root._process`) e não corre (`Player._foot`).
- Arco de recarga, aviso "TRAVADA · X" / "VAZIA · X". Granada: círculo de 1,8 m onde cai,
  preso no alcance (`Weapon.reach`, o mesmo limite de `_throw_weapon`) e vermelho além dele.
- `Player.aim_info()` junta tudo que a mira lê.
- Opções (tela de abertura, `TitleScreen`): "Tamanho da mira" (`mira_tamanho`, 0,6 a 1,8),
  "Cor da mira" (`mira_cor`: branco, verde, amarelo, ciano, rosa; preso numa pessoa continua
  vermelho) e "Linha do cano ao mirar" (`mira_linha`). A mira lê em `HudCrosshair.apply_options`.
- Arremesso: o arco de verdade desenhado no mundo (`Player._throw_arc`, a parábola com a mesma
  saída e velocidade do arremesso, `Player._throw_launch`, usado pelos dois). Termina na primeira
  coisa que o objeto toca; se for parede, um X âmbar no lugar do círculo.
- Algo no caminho do cano: `Ballistics.preview` refaz o caminho do tiro com a mesma penetração
  por material, sem efeito. X âmbar só onde a bala para (alvenaria, motor); anel âmbar pequeno
  onde ela atravessa (vidro, cerca, lataria, poste fino).

Testado: `check` passou. `hud_shots --so_mira` (só a parte da mira) tira as fotos 07 a 15:
chão vazio, mirando (abre 15 px, fecha 10 px), pessoa (vermelha com cantoneiras), espingarda
(anel), recarga (arco âmbar), parede no caminho (X), carro no caminho (anel onde passa pelo
vidro), granada perto e além do alcance (arco e círculo vermelho). Sem `--out` só confere.

Próximos passos:
1. Num lugar aberto, a granada além do alcance às vezes cai antes (o arco bate em algo do
   cenário no caminho); conferir no jogo se o arremesso real cai no mesmo ponto da prévia.
2. Opções da mira dentro do jogo (hoje só na tela de abertura, porque o menu de pausa não tem
   opções).

## Câmera aberta dentro dos prédios · branch `claude/project-thread-hplq4r` (base main)

Pedido da Marcia: na câmera aberta em perspectiva (tecla V, atrás do jogador) dentro de um
prédio não precisa enxergar pelas paredes. Na isométrica o recorte continua como era.

Feito:
- `game_root.gd` `_update_cut()`: com `camera.is_perspective()` e o jogador dentro, não liga o
  recorte (telhado, andares de cima e `cv_cut_building`) nem o raio-x (`cv_xray` = 0); avisa a
  câmera com `camera.indoor`.
- `camera_rig.gd`: dentro de casa a câmera aberta chega perto (até 3,4 m, inclinação -12°, FOV 62,
  near 0,05) e faz `cast_motion` de uma esfera (raio 0,22, camada 1) do olho do jogador para trás:
  encosta na parede/teto em vez de atravessar, e volta a se afastar devagar quando o caminho abre.
  Vale também na rua (atrás de prédio a câmera se aproxima, como câmera comum de terceira pessoa).

- Porta fechada: cada folha de porta (menos portão de grade) tem um corpo na camada 12
  ("camera", `Door.LAYER_CAMERA`) que gira junto com a folha. Só a câmera bate nele; fechada, a
  câmera não recua pela porta para a rua.
- Teste `tools/indoor_cam_shots.gd` (no CI): põe o jogador no meio de um cômodo e logo atrás da
  porta da frente fechada, gira a câmera aberta em 8 ângulos e confere que não há recorte nem
  raio-x, que nada fica entre o olho e a câmera e que a câmera continua dentro da casa; no fim
  volta para a isométrica e confere que o recorte volta. Sem a camada da porta ele falha.
  Com `--out=PASTA` e tela (xvfb + Vulkan) salva uma foto por ângulo.

Falta / conferir:
- Fotos: na nuvem o lavapipe passa de 10 min sem terminar. Rodar no PC
  (`godot --path . -- --tool=indoor_cam_shots --out=D:/CidadesVivas/fotos/camera`) ou jogar:
  entrar numa casa, apertar V, girar com Q/R.
- Se a câmera ficar perto demais em corredor estreito, ajustar `0.35` (mínimo) em `_clear_dist`.

## Bonecos e veículos: nível de detalhe e malha dobrada (branch `claude/cv-bonecos-veiculos-desempenho`)

Pedido do Murilo (2026-12-18): frente contínua para melhorar todos os bonecos e tudo que se
mexe (carros, ônibus, motos, bicicletas, bichos) e otimizar o jogo enquanto os gráficos
melhoram. Feito em cima da main, sem depender da #221.

### Feito
- `HumanAnimator.lod` (escolhido por `NpcBody.lod_for`, câmera lida uma vez por quadro): 0 = perto
  ou grande na tela (≥ 140 px), tudo; 1 = até 22 m do foco, sem rosto; 2 = até 45 m, a cada 2
  quadros; 3 = mais longe, a cada 3; 4 = fora da tela, a cada 8. O tempo pulado é somado (passo,
  fala e ação não atrasam). Sem rosto, a camada do rosto e das mãos ainda roda quando a mão
  fecha (arma, soco, volante, guidão) ou o corpo está caído; senão o rosto volta ao neutro
  (`_face_rest_pose`). Quem conversa perto do foco mantém o rosto.
- `VehicleFold` (no molde do `VehicleCache`): as peças opacas de cada malha viram uma superfície
  com `assets/shaders/vehicle.gdshader` (cor no vértice, aspereza/metal no UV, verniz/brilho no
  UV2, flocos do `car_paint` onde a tinta tinha). Freio e farol por instância
  (`Parts.set_lights`, `head_energy`/`brake_energy`); vidro, sirene e o que tem textura ou
  transparência ficam como estavam. `VehicleFold.enabled = false` volta ao molde original.
- Sujeira por veículo: `dirt` por instância (`Parts.set_dirt`), pó e barro de baixo para cima;
  `Vehicle._pick_dirt` espalha 40% limpos, 45% um pouco sujos, 15% bem sujos (caminhão e trilha
  sempre sujos, viatura e ambulância mais limpas).
- Ferramentas: `perf_parts` (raio-x da cena e ganho de cada sistema, A/B intercalado),
  `bench_people` (multidão, animação cheia × nível de detalhe), `bench_vehicles` (frota
  separada × dobrada, chamadas de desenho e foto; `--hora=21` acende os faróis).

### Medições
- Animação: 49 µs por corpo cheio → 24 µs sem rosto (o rosto é metade do custo), e os níveis
  2–4 ainda pulam quadros. Numa multidão de 60 perto da câmera, de 2,9 ms para 1,4 ms por quadro.
- Veículos: frota mista de 50 para 12 superfícies por veículo (carro ~67 → 14, ônibus 36 → 10,
  moto 17 → 6). Cada superfície é uma chamada de desenho, e outra por sombra.

### Próximos passos
1. Molde de carro em disco ou montado aos poucos: o primeiro de cada modelo ainda leva 65–140 ms
   no quadro em que aparece.
2. Juntar as peças soltas (portas, capô) que não se mexem na carroceria; rodas numa malha só.
3. HUD (~5 ms no raio-x): minimapa redesenha todo quadro e `place_name` varre as ruas.
4. Bichos e cavalos com o mesmo nível de detalhe dos bonecos.

## Minimapa e mapa com ícones que funcionam · branch `claude/project-thread-fzzode`

Pedido do Murilo (21/12/2026): refazer o minimapa "com ícones e tal com função de verdade".
- `scripts/ui/map_places.gd` (`MapPlaces.of(game)`): junta os lugares reais. Serviços vêm do
  CivicPlan, posto/igreja/rodoviária/estádio vêm do tipo de prédio do mapa grande, padaria/bar/
  lojas vêm dos prédios montados da cidade (com o horário deles) e os pontos de ônibus vêm da
  cidade. Categorias, ícones, cores, horários padrão e zoom mínimo ficam em
  `data/world/mapa_icones.json`. Quando surgir um uso novo de prédio, ponha o id em `usos`.
- Minimapa: ícones com prioridade quando encostam, apagados se o lugar estiver fechado, e o
  lugar mais perto (até 25 m) mostra o nome e o "Aberto até 22h"/"Fechado · abre às 7h".
- Mapa M: legenda à direita (liga/desliga cada tipo e ➜ traça o GPS até o mais perto aberto),
  cartão ao passar o mouse (nome, tipo, distância, horário); clique no ícone marca o lugar e o
  botão direito traça o GPS com o nome (`hud.set_waypoint_named`).
- Teste: `-- --tool=map_icons_test` (com `--out=` tira fotos).
- Lojas do mapa grande: categorias com `comercio` (tipos do CommercePlan, PR 260) e horário
  por tipo em `horario_comercio`. O código acha o plano por `game.interiors.commerce` sem citar
  a classe, então funciona antes e depois da PR 260 entrar (com ela: ~33,8 mil lugares).
- Prédios em pé (2.5D) no mapa M e no minimapa: `StateMap.draw_building` (fachadas com janelas
  por andar, telhado deslocado por `LIFT * altura`, de trás para a frente). Camadas do mapa: chão,
  asfalto, pintura, sombras, prédios (`TILE_LAYERS = 5`).
- A cidade inicial sai em vetor no mesmo desenho (`StateMap.slice_tile`, guardada em
  `minimap.slice_tile`); a imagem da fatia só existe sem o mapa do estado.
- Fotos do mapa M: `-- --tool=map_roads_shots --out=DIR [--zoom=1.6] [--so=inicio,jogador]`.
- No mundo (frente do mapa): a cidade inicial fica num parque e só a rua de cima e a avenida
  da orla ligam com as ruas do mapa grande; várias ruas do mapa grande terminam em toco.
- Falta: ícone do carro do jogador, ícones de missão, viadutos e túneis novos quando a frente
  do mapa criar (ponte e túnel já saem pelos flags da via).

## GPS mais inteligente · branch `claude/project-thread-fzzode`

Pedido do Murilo (22/12/2026): "gps mais inteligente".
- `scripts/ui/gps_network.gd`: de carro a rota é a mais **rápida** (A* com `TimedGraph._compute_cost`):
  tempo por classe de via (`SPEED`), espera média em cruzamento de 3+ braços (`JUNCTION_WAIT`),
  balsa (`FERRY_WAIT`), meia-volta logo na saída (`UTURN_WAIT`, usa a direção do carro) e
  trânsito parado (células de 24 m, retrato tirado pela HUD em `_gps_probe`: fila de 2+ carros
  lentos em até 2 km). A pé continua a distância. A resposta traz `eta` (s até o fim em cada
  ponto) e marca `JUNCTION` (bit 128) no `info` de quem termina em cruzamento.
- `scripts/ui/gps_navigation.gd`: manobras pela direção média de 22 m antes e depois do ponto
  (vire, mantenha-se, retorno, entre na rodovia, pegue a saída, "siga por X" quando a próxima
  está a mais de 900 m), `eta_left` e `arrival_text()` (relógio do jogo); de carro, revê a rota a
  cada 40 s e só troca se a nova chegar 20 s antes (`notice` vira aviso na HUD).
- Teste: `-- --tool=gps_test` (rota rápida, chegada, meia-volta, fila, manobras faladas).
- Com a PR 255 (mapa reduzido, gps.dat novo) o código funciona, mas os pontos fixos antigos do
  gps_test (transversal em z −381,9 e −293, Travessa 130) não existem mais: a frente do mapa deve
  trocar esses pontos por outros do mapa novo (falham igual com o GPS antigo).
- Falta: faixa certa para a manobra (precisa das faixas no gps.dat), voz, evitar pedágio/terra
  como opção do mapa, e o trânsito de longe (hoje só o que está simulado perto do jogador).

## Texturas, plantas, objetos e paisagem · branch `claude/project-thread-v65i1m` (PR 273, base `main`)

Pedido do Murilo: capricho muito maior no chão, nas árvores, nos objetos da rua, nas pedras, nas
estradas e na distância, sem pesar.

O que existe:
- **Texturas** (`assets/textures/natureza/`): refazer com `python3 tools/content/texturas_natureza.py`.
  Os sites de texturas CC0 estão bloqueados na nuvem, por isso são todas nossas.
- **Grama 3D** (`grass_field.gd`, `relva.gdshader`): ladrilhos montados em tarefa, raio por
  qualidade em `data/atmosphere.json` (`relva_raio`; 0 desliga). Na cidade cresce nas praças, nos
  morros e nos canteiros centrais (`CityBuilder.Result.medians`).
- **Mata distante** (`far_forest.gd`, `mata_longe.gdshader`): só na câmera em perspectiva, alcance em
  `mata_distante`. A folha `longe.png` sai de `tools/bake_longe.gd`; refaça se mudar as árvores.
- **Desgaste das ruas** (`road_wear.gdshaderinc`): vale para Porto Aurora e para o mapa. Na malha da
  estrada, `COLOR.g = 0` desliga a beirada quebrada (pontes).
- **Objetos** (`object_builder.gd`): partes novas `prisma`, `txt` (letra em relevo) e `pedra`.
  `mesh_for(id, variante, true)` devolve a malha de longe, sem peça miúda e com um material só.
  A troca acontece em `PROPS_NEAR` (125 m) no mapa.
- **Cercas** do mapa com mourão, arame e balancim.

Fotos: `preview_natureza --plantas=ids` ou `--objetos=id@altura:distância:giro` (com `--longe` para a
malha de longe) e `preview_world --local --lugares=none --ponto=nome:x:z:zoom:yaw:hora:p`.

Triângulos por quadro no mesmo ponto, antes e depois: rua da fatia 9,32 → 4,33 milhões; esquina do
mapa 2,57 → 1,88; isométrica na cidade 8,99 → 4,75; estrada com serra ao fundo 1,52 → 1,82 (a mata
distante entrou aí). Medido na nuvem, sem placa de vídeo: falta ver os ms no PC.

Testes: `check`, `natureza_test`, `detalhes_test`, `revestimentos_test`, `mobilia_test`,
`fachadas_test`, `estradas_test`, `marcos_test` e `commerce_test` passam rodados à mão. O CI para
antes de chegar em vários deles, em falhas que a `main` já tinha: `physics_test` (carro devagar não
empurra o adulto) e, às vezes, `teleport_test` (um teleporte de 11 a 15 s). `natureza_test`,
`detalhes_test` e `revestimentos_test` ainda não estão no fluxo do GitHub.

Falta: medir na placa de vídeo do Murilo; refazer `longe.png` se entrarem espécies novas.
## Movimentos gravados · branch `claude/project-thread-da4yyy`

Pedido do Murilo (22/12/2026): "animações muito melhores", já pensando na câmera em 1ª e 3ª pessoa.
- `data/movimentos.json` é o catálogo: clipes de origem, poses, passos por perfil e gestos. Para um
  movimento novo, acrescente o clipe, rode `tools/content/movimentos.mjs` (instruções no topo do
  arquivo) e cite o clipe numa pose. A origem é o Mesh2Motion (CC0), com mais de 200 animações.
- `MotionClips` guarda os quadros prontos, uma vez para todo mundo. `HumanAnimator` usa o clipe no
  corpo todo (dança, agachar, empurrar), do tronco para cima (conversa, celular, sentado) ou só
  nos braços. As pernas de quem anda, corre e espera continuam por conta, para a sola não deslizar.
- Quem fala varia o gesto e muda se estiver com raiva; em pé, a pessoa cruza os braços ou põe a mão na
  cintura depois de um tempo; cada um tem o seu jeito de andar por sexo, idade e sorte.
- O jogador usa o mesmo apoio de pé dos moradores nas curvas (`pedestrian`), pende ao arrancar e
  ao frear, e segura com as duas mãos o que carrega (`carrying`).
- Desempenho: longe da câmera lê o quadro mais próximo sem interpolar, `LOD_WAIT` limita as poses por
  segundo e quem está parado (`CALM`) usa 30. Medir com `bench_people` (`--max-fps 60`).
- Conferir: `-- --tool=movimentos_test` e `-- --tool=preview_movimentos --poses=... --clipes=...`.
- Levantar da cadeira (`SeatExit`): jogador e moradores perto da câmera levantam onde estavam e andam
  até o ponto de saída. A rotina do morador espera por ele (`Person.rising`). Longe da câmera, com o
  tempo acelerado ou em fuga, a troca é direta. Camas e bancos altos ainda saem direto.
- Pegar objeto (`PickUp`, chamado por `Player._pick`): chega perto, abaixa (ou estende a mão se ele
  está em cima de algo) e o objeto só se move quando as mãos chegam. Teste: `pegar_test`.
- Falta: levantar da cama, abrir porta com a mão na maçaneta, trabalhos por
  profissão (varrer, martelar, cavar, colher já existem na origem), mãos presas ao objeto por IK.
## Voz dos moradores · branch `claude/project-thread-2mrvnp`

Pedido do Murilo (22/12/2026): voz falada de verdade, variada por morador ("pode ser até simlish"), e nada
de texto por cima da cabeça ("parece que sou o magneto que leio pensamentos").
- Os balões saíram do HUD. `Person.say()` é a única porta: quem chama não muda nada, `scripts/world/voices.gd`
  toca a voz. O tempo da fala (`line_t`) nunca é menor que o áudio.
- Falas em português gravadas em 15 vozes (6 de mulher, 6 de homem, 3 de criança), com tom próprio por
  pessoa. Fala com lugar no meio (as fofocas com `{texto}`) e fala nova ainda não gravada saem em simlish.
- Formato, receita das vozes e como gravar: topo de `tools/content/vozes.py`. Ouvido: perto do jogador na
  câmera isométrica; na própria câmera quando ela for em perspectiva.
- Quem está sozinho não comenta mais o que pensa (`SimWorld.has_company`).
- Opções: volume "Vozes dos moradores" e "Legenda das falas dos moradores" (desligada).
- Teste: `voices_test`; com `--gravar=arquivo.wav` guarda o que se ouviu.
- Falta: voz do elenco da história (a caixa de fala continua só escrita) e do jogador.
