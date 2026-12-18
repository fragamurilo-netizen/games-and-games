# Plano de redesenho do CagePulse MMA — tela por tela

18/12/2026. Ponto de partida: 3.36.0 (PR 225). Este plano vale para as próximas rodadas e é a referência de quem mexer em tela.

## 1. Por que hoje parece feito por IA

Olhando as 55 telas no visual escuro, os problemas se repetem em quase todas:

1. **Tudo é a mesma lista.** Faixa vermelha + título em caixa alta + linhas com uma frase cinza embaixo. Início, Cinturões, Organização, Caixa, Temporada e Configurações têm a mesma cara. Jogo de verdade dá a cada tela um formato próprio.
2. **Texto demais.** Frases explicando regra no meio da tela ("Sobe com estrelas e finalizações; cai com card vazio"). Jogo mostra número, ícone e rótulo curto; a explicação fica num "?" ou numa folha.
3. **Sem tela principal de cada tela.** Quase nenhuma tela tem um ponto focal grande. O olho não sabe onde começar.
4. **Vermelho em tudo.** Aba, botão, filtro, link, alerta e destaque usam o mesmo vermelho. Nada se destaca.
5. **Formulário em vez de jogo.** Nova carreira, proposta de contrato e configurações são paredes de botões segmentados, como tela de cadastro.
6. **Painéis chapados.** Mesmo cinza, mesmo corte de canto, sem luz, sem camada, sem textura onde importa.
7. **Tipografia sem escala.** Muita letra de 11 a 13 px cinza, caixa alta em tudo, números pequenos onde deviam ser grandes.
8. **Sem movimento.** Telas aparecem secas; número não conta, aba não desliza, botão não responde ao toque.
9. **Ícones genéricos.** Ícones de sistema na barra de baixo e nas linhas.

## 2. Direção: "transmissão de luta"

O jogo vira uma transmissão: cada tela tem um **palco** (foto recortada, luz de arena, número grande) e, embaixo, **dados em blocos** (números grandes, rótulos curtos). Inspiração livre nas telas de referência, nos menus de jogos de esporte de console e em grafismo de TV de luta, sem copiar nenhum.

Regras que valem para todas as telas:

- **Um palco por tela.** No máximo um bloco grande no topo; o resto é denso e organizado.
- **Número antes de frase.** Linha de lista tem no máximo uma linha de apoio, e ela é dado (cartel, país, data), não frase. Explicação vai para o botão "?" que abre folha.
- **Papéis de cor fixos.** Vermelho = ação principal e corner vermelho. Dourado = cinturão, campeão, recorde. Verde/vermelho-claro = só resultado (V/D, alta/baixa). Azul = corner azul. Todo o resto em tons de cinza.
- **Três superfícies.** Fundo (#0A0A0A), painel (#161618), painel elevado (#202023). Textura (jaula, arena) só no palco.
- **Escala de letra curta.** Placar 60, Nome 44, Tela 36, Seção 28, Corpo 24, Rótulo 18 (em px do canvas de 600). Números sempre em Barlow Condensed, alinhados.
- **Toque com resposta.** Botão afunda (escala 0,97), aba desliza, tela entra com deslize curto (160 ms), número conta até o valor.
- **Escolha visual.** Onde hoje há parede de botões, entram cartões grandes com imagem (modo de jogo, organização), deslizadores (porcentagem, valor) e passos (assistente em etapas).

## 2b. Referência principal: o site do UFC (ufc.com.br)

Estudei as páginas do ufc.com.br em tela de celular (início, evento, card de lutas, perfil de atleta e rankings, 18/12). As telas do UFC no jogo seguem esse padrão de perto, porque é o visual licenciado. As outras ligas seguem o site de cada uma (cores, ritmo e tipo de letra), sem logo real.

O que o site faz e como entra no jogo:

- **Letra.** Tudo de título em caixa alta condensada e pesada; rótulos pequenos em caixa alta cinza; categoria de peso em vermelho pequeno acima do nome. Entra como regra do tema: Título/Nome/Seção sempre em caixa alta condensada, `Kicker` vermelho, `Meta` cinza.
- **Barra do topo.** Nome da seção no centro, em caixa alta, com um traço vermelho curto embaixo da aba ativa. Entra na barra de cada tela no lugar do título solto.
- **Marca vermelha.** Um traço vermelho grosso e curto colado na borda de baixo da foto, à esquerda. Entra no `HeroStage` e nos cartões com foto, no lugar das faixas vermelhas compridas.
- **Botões retos.** Primário preto cheio, secundário só com contorno, cantos retos, texto em caixa alta. Vermelho cheio só para a ação que importa na tela (o "Como assistir" do site). Entra no `CtaBar`.
- **Pôster do evento.** Dois lutadores grandes no fundo do pôster, nome do evento pequeno no topo, sobrenomes enormes empilhados com "vs", data no formato 13.12.26 e arena embaixo, setas para o evento anterior e o próximo. Barra fixa embaixo com nome e data à esquerda e o botão vermelho à direita. Abas "Card principal / Preliminares". Entra no card do evento e na noite.
- **Cartão de luta.** Categoria em vermelho no topo, um recorte de cada lado, nomes empilhados no meio com "vs", faixa preta de bônus ("Performance da noite"), etiqueta vermelha inclinada "VITÓRIA" no canto da foto do vencedor, linha com bandeira e país dos dois lados e a cotação no meio, e embaixo três colunas: Round, Tempo, Método. Vira o `BoutCard` (pré-luta e resultado no mesmo componente).
- **Lista numerada.** Número branco em quadrado vermelho, linhas finas vermelhas entre itens, rótulo cinza acima do título. Entra em "Em destaque" do Início, manchetes e top 5.
- **Faixa último/próximo evento.** Fundo escuro, duas colunas, dupla de recortes, "ÚLTIMO EVENTO" e "PRÓXIMO EVENTO" em cinza, sobrenomes embaixo. Entra no Início.
- **Perfil do atleta.** Fundo escuro, recorte grande à esquerda; à direita etiquetas cinza (#3 da categoria, #10 peso por peso, Ativo), apelido entre aspas, nome grande, categoria e cartel "13-4-0 (V-D-E)", e dois números grandes com traço vermelho curto embaixo. Depois "Última luta" com as duas cabeças e a etiqueta VITÓRIA, e o botão de contorno "Histórico de lutas". As estatísticas vêm em blocos: rosca de precisão, figura do corpo com % por área, números por minuto. Vira a ficha.
- **Rankings.** Um bloco por categoria: categoria em vermelho, nome do campeão, "CAMP.", recorte do campeão com o cinturão no ombro à direita e uma seta para abrir. Aberto, cada linha tem número pequeno, nome em caixa alta e, à direita, triângulo verde com quanto subiu, vermelho com quanto caiu ou a caixinha "NR". Vira a tela de rankings e a seta pós-evento.
- **Ritmo da página.** O site alterna faixas escuras (palco, destaque) com faixas claras (listas, cartões). No tema claro o jogo segue isso; no escuro as faixas claras viram painel grafite, mantendo o mesmo desenho.

## 3. Base (fase 0, antes das telas)

Tudo sai de componentes, para cada tela nova não inventar estilo.

| Componente | O que é | Substitui |
|---|---|---|
| `HeroStage` | Palco com fundo de arena/jaula, recorte do lutador, faixa de luz, título grande | as faixas `ink_card` soltas |
| `StatTile` / `StatRow` | Número grande + rótulo curto, 2 a 4 por linha, com divisores | linhas "rótulo ........ valor" |
| `FighterRow` | Retrato, ranking, nome em duas linhas, bandeira, cartel, forma, seta | as várias linhas de lutador diferentes |
| `BoutCard` | Dois corners, VS, rodada/título, cotação | confrontos espalhados em 6 telas |
| `SectionHead` | Título de seção + ação à direita ("Ver todos") | faixa vermelha + caixa alta repetida |
| `TabStrip` / `Segment` | Abas com sublinhado que desliza; segmento com estado claro | abas e filtros de hoje |
| `ChoiceCard` | Cartão grande com imagem para escolher (modo, liga, equipe) | botões segmentados de Nova carreira |
| `ValueSlider` / `Stepper` | Escolher número arrastando | paredes de 5 botões de valor |
| `InfoSheet` | Folha com a explicação, aberta pelo "?" | frases no meio das telas |
| `CtaBar` | Barra de ação fixa embaixo, 1 primária + 1 secundária | os botões vermelhos gigantes atuais |
| `Badge` | C de campeão, #ranking, HOJE, NOVO, hype | etiquetas soltas |
| `EmptyState` | Ilustração + uma frase + uma ação | "sem dados" em texto |

Também na fase 0: ícones próprios para a barra de baixo e para as linhas (luva, octógono, cinturão, contrato, academia, mercado), tema regerado com as três superfícies e a escala de letra, e as animações básicas em `Anim`.

## 4. Telas, na ordem em que vou refazer

### Fase 1 — o que o jogador vê toda semana

1. **Menu principal** (`menu_screen`). Hoje: logo, arte e seis botões iguais. Vira: tela cheia com a arte da luta, "Continuar" grande com o nome da carreira e a semana, Nova carreira e Boxe como cartões, Opções/Créditos discretos no rodapé.
2. **Início** (`hub_screen`, `hub_world_screen`). Hoje: lista longa de seções. Vira: palco da próxima noite (cartaz, contagem, hype), faixa "Para resolver" com 3 cartões no máximo, carrossel de campeões, atalhos em grade 2×2, botão fixo Avançar semana.
3. **Eventos** (`org_events_screen`). Vira: calendário em lista com data grande à esquerda, cartaz do principal, barra de lutas fechadas e hype como medidor; filtros como chips.
4. **Card do evento** (`org_event_screen`, `event_screen`). Vira: palco do principal (dois recortes, VS, cinturão), depois `BoutCard` por luta, abas Principal/Preliminares/Iniciais/Gestão, barra fixa Completar/Adicionar.
5. **Noite de luta** (`night_screen`, `gala_screen`). Vira: sequência de transmissão: cartaz da luta, entrada, resultado com selo do método, placar dos juízes animado.
6. **Luta ao vivo e HUD** (`fight_screen`, `fight_hud`). Vira: placar de TV no topo (round, tempo, barras de vida/cansaço), comentário em faixa, botões de plano como cartas.
7. **Resultados** (`results_screen`). Já refeito em parte; entra o `BoutCard` padrão e um resumo da noite no topo (bônus, finalizações, público).
8. **Rankings** (`rankings_screen`). Vira: palco do campeão (já feito), lista com `FighterRow`, seta de movimento colorida, filtros de categoria como chips roláveis com ícone de peso.
9. **Cinturões** (`titles_screen`). Já refeito; ajustar para o `HeroStage` e a linhagem como linha do tempo.
10. **Ficha do lutador** (`fighter_screen`, 5 abas). Vira: palco com recorte grande e cinturão, nota no octógono, três atributos em barras; abas como `TabStrip`; Técnicas com cartas de golpe; Carreira com linha do tempo de lutas; Treino e Contrato com `StatTile` e deslizadores.
11. **Organização** (`org_screen`, `org_hub_screen`). Vira: cabeçalho com escudo e prestígio em medidor circular; Finanças como gráfico de barras das últimas noites; Contrato de TV como cartão de contrato com prazo em barra.
12. **Caixa de entrada** (`inbox_screen`). Vira: cartões curtos com ícone do remetente, uma linha, ação direta no cartão; agrupados por urgência (Agora, Esta semana, Depois).

### Fase 2 — modo empresário

13. **Academia** (`gym_screen`). Manter a cena da academia como palco; abaixo, níveis da sede como cartões de melhoria com custo e efeito em número.
14. **Equipe** (`team_screen`). Lista de atletas com `FighterRow`, condição e próxima luta em chips; modo Cards em grade.
15. **Mercado, olheiro e talentos** (`market_screen`, `scout_screen`, `talent_screen`). Cartas de atleta com nota, potencial em estrelas e preço; filtros em chips.
16. **Proposta de contrato** (`offer_screen`, `offer_set_screen`). Hoje: parede de botões. Vira: cartão do atleta + deslizadores (comissão, mensalidade, duração, luvas) + medidor "chance de aceitar" que reage ao vivo.
17. **Plano de luta** (`fight_plan_screen`). Vira: cartas de estratégia (pressão, contra-ataque, queda) com efeito em número.

### Fase 3 — mundo e meta

18. **Combate** (`combate_screen`). Capa estilo portal de esporte, manchete com recorte, lista de notícias com miniatura.
19. **TV, destaques, replay e especiais** (`tv_screen`, `highlights_screen`, `replay_screen`, `tv_specials_screen`). Vitrine em carrossel com miniaturas grandes.
20. **Temporada e legado** (`season_screen`, `legacy_screen`, `history_screen`). Metas como cartões com progresso circular; hall e recordes como galeria.
21. **Rivalidades, circuito, competições, arenas, negócios** (`rivalry_screen`, `circuit_screen`, `competition_screen`, `venue_screen`, `business_screen`, `book_screen`, `challenge_screen`). Cada uma com o palco certo e dados em `StatTile`.
22. **Outras ligas** (diretório, ficha de quem é de outra liga). Mesma estrutura do UFC, mas com a cara do site de cada liga: cor, tipo de letra e ritmo de página tirados do site oficial dela, sem logo real.

### Fase 4 — criação e ajustes

23. **Nova carreira** (`new_career_screen`). Vira assistente em passos: 1) modo em `ChoiceCard` grandes (Empresário, Presidente, Campeão), 2) mundo (real/fictício) em cartões, 3) organização ou academia com escudo, 4) resumo e "Começar".
24. **Editor de carreira, visual e galeria** (`career_editor_screen`, `look_screen`, `photo_gallery_screen`). Ferramentas com prévia grande e controles embaixo.
25. **Configurações, créditos e licenças**. Lista limpa de opções com interruptores e deslizadores, sem parede de botões.
26. **Boxe** (`boxing_screen`, `boxing_fight_screen`). Mesmo sistema, palco de ringue.

## 5. Como cada tela é entregue

- Faço a tela com os componentes da fase 0, comparo com a anterior em print lado a lado e meço o tempo de montagem (`tools/screens_perf.gd`); não pode ficar mais lenta que 80 ms para montar.
- Cada fase sai em commit próprio no PR 225, com prints ANTES/AGORA para conferir.
- Nada muda regra de luta, ranking ou save. Sem logo real além do UFC licenciado.
