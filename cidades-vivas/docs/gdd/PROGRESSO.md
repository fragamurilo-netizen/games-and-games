# Progresso — o que já foi feito e o que falta

Checklist vivo do GDD, por marco (cap. 8.2) e por sistema. **Atualizado a cada entrega**:
quem fecha um item marca `[x]` e põe a PR ao lado. `[~]` = começado, ainda não completo.

Última atualização: 16/12/2026.

## Resumo

| Marco | Situação |
|---|---|
| 0 · Base | feito (PRs 157 e 158) |
| 1 · Fundação técnica | em andamento |
| 2 a 14 | ver entregas e pendências em cada marco |

## Critério de conclusão para o GDD inteiro

O trabalho inclui **revisar e melhorar o que já existe**, além de implementar as partes ausentes. Uma caixa marcada registra uma entrega anterior; não dispensa a nova revisão. Código, arte, texto de design ou opção de menu, por si sós, não demonstram que o recurso funciona.

- [ ] Por capítulo, inventariar o comportamento esperado, o que o jogador consegue fazer hoje, onde encontra a função e quais entradas, estados e casos de erro estão sem cobertura. Registrar o teste e a versão de referência.
- [ ] Corrigir o que for superficial, incorreto ou inacessível. Demonstrar pelo fluxo normal de jogo o resultado da ação, a resposta dos moradores e a persistência quando aplicáveis. Conferir também interrupções, recusa e retomada.
- [ ] Repetir o mesmo roteiro antes e depois da mudança. Comparar resultados, capturas nas câmeras aplicáveis e custo de CPU, GPU e memória na mesma configuração. Reexecutar testes dos sistemas vizinhos. Só concluir com evidências, sem regressões abertas que impeçam o uso; documentar separadamente o que ainda não foi validado.

### Cobertura do mundo, menus e nome do jogo

- [ ] Cobrir 100% do território definido no GDD, com inventário de zonas, células, bairros, lotes, interiores, travessias, ilhas e áreas rurais. Usar dois totais separados: áreas construídas e áreas validadas no jogo. Registrar lacunas por coordenada. Uma amostra de trajetos ou a presença de terreno não fecha a cobertura.
- [ ] Testar o minimapa e o mapa grande juntos: posição, rumo, escala, destino, caminho válido, mudança de rota e chegada. Percorrer a pé e de veículo, atravessar bairros e entrar e sair de interiores nas duas câmeras. Conferir o retorno da rota após salvar.
- [ ] Inventariar e percorrer todos os menus e submenus do [cap. 13](13-interface-e-controles.md): foco inicial, ordem de navegação, seleção, confirmação, cancelar, voltar, restaurar e fechar. Exercitar teclado, mouse e controle, resoluções e escalas de texto, sem perder a seleção ou acionar o mundo por trás da interface.
- [ ] Rever o título de trabalho, testar legibilidade no menu e recolher a decisão do responsável pelo projeto. Manter o nome, o repositório, os identificadores e os arquivos salvos atuais até essa decisão.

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
- [ ] Raio-x só dentro do prédio do jogador
- [ ] Gerador de interiores únicos coerentes com a fachada (cap. 14.7)

**Mundo e streaming**
- [ ] Streaming por células (fim do travamento ao carregar) (cap. 7.4)
- [ ] Streaming por andar
- [ ] Mapa de Costa Verde inteiro em base (terreno, litoral, rios, rodovias)

**Simulação**
- [ ] Camadas de simulação Perto / Bairro / Cidade (cap. 7.3)
- [ ] Teste de consistência entre camadas (cap. 33.9)
- [ ] Núcleo da simulação em C++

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
- [~] Areia, lama e água mudando como se anda e dirige (água feita; areia e lama em #166)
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
- [ ] Salvar e carregar o mundo inteiro (cap. 13.5)

**Controles**
- [ ] Jogar inteiro com controle, ícones do DualSense (cap. 13.3.1)

### Câmeras alternáveis e interação no mapa (caps. [13](13-interface-e-controles.md) e [20](20-interacao.md))

- [ ] Manter a isométrica e oferecer terceira pessoa sobre o ombro como opção, com enquadramento original. Trocar nos dois sentidos por teclado, controle e menu, sem reiniciar, mudar o destino ou perder o foco. Guardar a escolha por perfil.
- [ ] A pé, permitir órbita, troca de ombro e recentralização. Suavizar arrancada, parada, escadas e passagem por portas. Recolher a câmera diante de obstáculos e devolver a distância aos poucos, sem atravessar paredes ou revelar ambientes fechados.
- [ ] Ao dirigir, acompanhar curvas, velocidade e marcha à ré. Permitir olhar ao redor. Ao sair, voltar ao modo a pé que estava em uso. Testar garagem, túnel, ponte e beco nas duas câmeras, com mouse e analógico.
- [ ] No mapa, selecionar rua, comércio, imóvel, ponto de ônibus ou objetivo. Ver nome, horário, acesso e serviços, criar ou remover um marcador e recalcular a rota se mudar de caminho. Conferir a correspondência entre mapa, minimapa e a entrada real.
- [ ] No local, oferecer ações por proximidade, horário e permissão: tocar a campainha, conversar, comprar, usar um objeto, pegar transporte. Explicar indisponibilidade ou recusa. Testar chegada, cancelamento e volta após salvar, sem duplicar cobrança ou recompensa.

### Detalhamento de Costa Verde por zona (marcos 4 e 9 a 11)

Meta dos dossiês: **26 zonas, 98 bairros**, além do campo, do litoral e das ligações entre cidades. O terreno gerado não comprova que uma zona está pronta. Acompanhar cada zona separadamente.

- [ ] [Porto Aurora](cidades/porto-aurora.md), 6 zonas e 22 bairros: calçadões da orla, armazéns do porto, ladeiras dos morros, Centro Velho, áreas residenciais e travessias para as ilhas.
- [ ] [Nova Paulânia](cidades/nova-paulania.md), 7 zonas e 32 bairros: diferenciar o Centro Expandido, as duas áreas da Zona Sul, Leste, Norte, Oeste, aeroporto e marginais. Ligar calçadas, estações de metrô e terminais.
- [ ] [Serra Azul](cidades/serra-azul.md), 4 zonas e 12 bairros: conectar cidade alta, vales, cidade baixa e estrada. Testar aclives, trilhas, hospedagens, cachoeiras e neblina.
- [ ] [Ribeira do Norte](cidades/ribeira-do-norte.md), 5 zonas e 16 bairros: ancoradouros, passarelas nos igarapés, distrito industrial, lago e mata. Conferir rotas na cheia e na vazante.
- [ ] [Planalto Central](cidades/planalto-central.md), 4 zonas e 16 bairros: quadras e travessias do Plano Piloto, margem do lago, cidades-satélite e entorno rural, com linhas de ônibus e rotas de trabalho.
- [ ] [Campo e litoral](01-mundo-e-cidades.md): Vale do Capim-Santo, Canaviais de Santa Edwiges, Cerrado do Buriti, Mata do Jaraqui e Litoral Sul. Ligar vilas, fazendas, praias, píeres e trilhas a paradas e serviços com rotina local.
- [ ] [Deslocamentos entre cidades](cidades/campo-e-estradas.md): fechar os trajetos de ida e volta pela Litorânea, Estrada da Serra, Tropeiros, BR-090 e BR-417. Conferir os acessos por ponte, túnel e balsa, a ferrovia, os terminais e as conexões de [ônibus](46-onibus-e-rodoviarias.md).

**Critérios para fechar cada zona ou trecho** (caps. [7.4](07-animacao-e-tecnologia.md), [14](14-lugares-por-dentro.md) e [23](23-altura-densidade-e-detalhe.md)). Anexar à PR o nome da zona, o trajeto, as medições e os defeitos em aberto.

- [ ] Percorrer rotas em dois sentidos, a pé e no transporte adequado, cruzando células sem buracos, degraus falsos, bloqueios invisíveis nem duplicação de moradores.
- [ ] Conferir a fachada contra a planta: acessos, andares, portas, janelas, uso e interiores. Entrar e sair sem perder posição ou estado de objetos.
- [ ] Comparar capturas nos dois modos, de dia e à noite. Reconhecer o lugar sem o nome do mapa, pela arquitetura, vegetação, placas, mobiliário, iluminação e sons.
- [ ] Acompanhar um dia de moradores: casa, trabalho, comércio, transporte e lazer. Verificar horários, fila e reações locais ao jogador.
- [ ] Fixar orçamento de memória e tempo por quadro na máquina de referência antes da medição. Registrar pico de RAM/VRAM, tempo por quadro no percentil 95 e pior pausa com cache frio e quente. Repetir a rota em alta velocidade e conferir três níveis de detalhe e descarte de células.

### Densidade jogável por bairro (caps. [19](19-cidade-acontecendo.md), [23.4](23-altura-densidade-e-detalhe.md) e [33](33-simulacao-a-fundo.md))

A ambição é oferecer mais possibilidades de jogo por percurso do que GTA 6. Isso não é uma comparação medida. A régua de aceite é uma referência própria de Cidades Vivas, fixada **antes** de cada rodada de mudanças. Contar carros, casas ou pedestres desenhados não basta.

- [ ] Fixar um circuito a pé por bairro, com ponto de partida, trajeto, duração, velocidade, versão, equipamento e sementes registrados. Repetir a mesma caminhada de manhã, à tarde e à noite, com tempo seco e chuva. Separar a primeira visita das voltas ao bairro.
- [ ] Contar ações distintas alcançáveis que mudem algo no mundo ou no personagem, por volta e por minuto. Descontar ícones sem ação, repetições e opções bloqueadas. Registrar lotes construídos, portas abertas ou abertas pelo jogador e fração de lotes com interior acessível naquele horário.
- [ ] Por faixa horária, medir quantos moradores têm destino e atividade verificáveis e quantas rotinas diferentes aparecem. Registrar eventos e atividades com consequência observável no retorno, como uma loja fechada, um convite ou uma alteração de estoque.
- [ ] Cronometrar o maior trecho sem escolha ou interação útil e localizar as quadras vazias. Distinguir uma pausa prevista no desenho da paisagem de uma rua comercial sem função.
- [ ] Repetir as medições com outras sementes e janelas de tempo. Publicar mediana, faixa de variação e pior percurso por bairro; comparar com a referência da mesma rota e com bairros de perfil semelhante. Fechar o item só se atingir as metas locais sem exceder o orçamento de quadros, memória e carregamento definido acima.

### Clima, lugares e reparos no território inteiro

- [ ] Integrar o clima já simulado ao cotidiano (caps. [22.3–4](22-luz-clima-e-agua.md), [27](27-corpo-que-muda.md) e [34](34-microdetalhes.md)). Comparar a mesma rota sob sol, vento, chuva e tempestade: água, condições do piso, deslocamento, busca de abrigo, sede, suor e exposição acumulada ao sol. Verificar bronzeamento gradual e mudança de planos dos moradores, inclusive após sair do bairro.
- [ ] Testar [locais marcantes](21-lugares-marcantes.md) como espaços ocupados, não fachadas. Piscinas com acesso e uso; hotéis com recepção, reservas, quartos e limpeza; bares com serviço e clientes; arranha-céus com circulação entre andares e endereços próprios. Acompanhar a rotina de um hóspede, um residente e um funcionário em horários diferentes ([cap. 45](45-casas-que-fazem-sentido.md)).
- [ ] Ligar incêndios e avarias fictícias ao [estado do cenário](47-mapa-destrutivel.md): ocorrência registrada, área indisponível, serviço interrompido, moradores redirecionados, vistoria, reparo e reabertura. Conferir o lugar antes, durante e depois da obra e ao recarregar. Para eventos de crime, mostrar reações e consequências na ficção, sem ensinar métodos reais.

## Marco 2 · Corpo e movimento
- [ ] Esqueleto de 65 ossos
- [ ] Captura própria + motion matching
- [ ] IK de pés e mãos
- [x] Ragdoll básico: soco forte, atropelamento, tiro e arremesso derrubam o corpo (#161)
- [ ] Ragdoll ativo (corpo que tenta se equilibrar e levanta animado)
- [ ] Rosto e emoções
- [ ] Criador de personagem
- [ ] Corpo que muda (cap. 27)
- [ ] Primeira pessoa

### Cobertura de animações (caps. [7.1](07-animacao-e-tecnologia.md) e [26](26-animacoes-para-tudo.md))

- [ ] Inventariar todas as ações do jogador e dos NPCs por identificador, ator, objeto, contexto, entrada, ciclo, interrupção e saída. Meta do capítulo: cerca de 2.400 clipes-base, com pelo menos três variantes por ação. Ambição mínima de variedade e fluidez: GTA San Andreas, sem reutilizar arquivos ou declarar equivalência sem medição.
- [ ] Cobrir locomoção e mudanças de direção, degraus, nado, embarque e desembarque por assento, sentar, levantar, montar e desmontar, trabalho, rotina doméstica, esporte, lazer, uso e transporte de objetos, gestos e turnos de fala.
- [ ] Comparar ações disponíveis com o catálogo e reportar cada lacuna. Testar transições nas duas câmeras com corpos, roupas e superfícies diferentes, sem salto de pose, deslizamento de pés ou mãos atravessando o objeto. Conferir também um morador fazendo a ação por iniciativa própria.

## Marco 3 · Vida funda
- [ ] Decisão em quatro camadas e planejador do dia
- [x] Memória e fofoca: base no `LifeSystem` (memória com peso, notícia de boca em boca, fama do jogador). Falta: segredos, mentira, memória de anos
- [ ] Relações, família e gerações
- [ ] Economia doméstica e trabalhos de verdade (cap. 25)
- [ ] Acontecimentos naturais com diretor (cap. 19)
- [ ] Mente a fundo: crenças, conversa, segredos (cap. 43). Feito: jeito em seis eixos, emoções com meia-vida, percepção (ouvir e ver), reação por jeito e idade, conversa de rua, acontecimentos do dia, agenda pelo jeito
- [ ] Amor e traição entre adultos (cap. 42)
- [ ] **Namoradas e relacionamentos do protagonista adulto** (caps. [31](31-celular.md) e [42.9](42-amor-e-traicao.md)): conhecer pessoas adultas com interesses, limites, rotina e iniciativa próprios. Só avançar quando houver interesse e consentimento mútuos. Impedir convites românticos do jogador a menores e parentes.
- [ ] Propor um encontro por mensagem ou conversa, combinar hora e local no mapa e permitir aceitar, recusar, remarcar ou cancelar. Manter a recusa sem insistência automática. Testar indisponibilidade, atraso e chegada ao local.
- [ ] Ligar decisões e lembranças a confiança, namoro, convivência e término. Salvar por pessoa, preservar a autonomia de cada uma e manter a história principal acessível sem namoro. Testar recusa, término e retomada da partida.
- [ ] Namoro adolescente, só entre adolescentes (cap. 42.0)
- [ ] Camada de linguagem local opcional (cap. 44)

### Conversas, vínculos e observação

- [ ] Fazer os diálogos responderem a lugar, horário, profissão, humor, relação, lembranças, testemunhas e escolhas. Uma pessoa só conhece o que viveu ou soube por uma fonte identificável. Testar a mesma pergunta com um estranho, uma amiga e uma parceira adulta antes e depois de uma promessa não cumprida.
- [ ] Ligar conversas a consequências: convite, recusa, mudança de planos, confiança, pedido de ajuda ou pista. Persistir os efeitos sem repetir automaticamente a mesma resposta, esquecer um limite expresso ou antecipar a história.
- [ ] Com o binóculo do jogo, permitir observar cenas públicas e ambientes autorizados através de janelas, respeitando distância e linha de visão ([cap. 28.3](28-assistir-e-observar.md)). Testar vidros, paredes, cortinas, mudança de luz e distância. Nunca exibir menores, cenas íntimas nem ambientes privados sem permissão nesse modo.
- [ ] Instalar cortinas e persianas operáveis apenas nos [interiores](14-lugares-por-dentro.md) que as comportam. Abrir, regular e fechar mudam a luz e a linha de visão. Salvar a posição e conferir a diferença de dentro e de fora, preservando sempre a privacidade.
- [ ] Medir o custo e a resposta física de portas, móveis, objetos e veículos perto e longe. Ao mudar de nível de detalhe, preservar pose, estado, posição e colisão coerentes. Conferir portas sem atravessar a mobília, objetos que não saltam e veículos que não reaparecem sobre o jogador.

### Cada morador e cada profissão (caps. [2](02-vida-simulada.md), [25](25-trabalhos.md), [33](33-simulacao-a-fundo.md) e [43](43-mente-dos-moradores.md))

- [ ] Manter uma ficha de autoria individual para cada morador: nome, história, motivação, casa, família e vínculos, trabalho ou motivo para não trabalhar, rotina e mudanças de vida. Identificar autor, revisão e pendências por ficha. Separar o que foi escrito à mão do que a simulação inventou depois. Números de combinações procedurais não comprovam autoria.
- [ ] Ao observar uma ação, conseguir explicar a intenção, o destino, o que a pessoa espera conseguir e por que mudou de ideia. Conferir se um imprevisto altera os planos e se a vida continua fora de tela, inclusive na passagem entre regiões e depois de salvar.
- [ ] Tornar os trabalhos jogáveis por pessoas e NPCs, com vaga, contratação, deslocamento, entrada, tarefas concretas por profissão, colegas e clientes, pausas, fim de turno e pagamento. Verificar atraso, falta, troca de turno, demissão e efeito no estabelecimento quando o funcionário não chega.
- [ ] Testar a mesma função com o jogador e um morador em dias diferentes. Comparar jornada, produção, estoque, serviço prestado, contracheque e orçamento da casa. Voltar após um dia fora do bairro sem duplicar turnos ou salários.
- [ ] Combinar liberdade urbana, simulação doméstica, gestão da cidade, individualidade dos moradores e vida nas ruas. GTA, The Sims, SimCity, inZOI e The Precinct são referências de ambição, sem copiar nomes, personagens, mapas, imagens, animações ou código.

- [ ] Separar o nível de detalhe da simulação do nível de detalhe visual. Perto, usar física, animação e ações completas; no bairro, manter agentes e agendas com passos menos frequentes; longe, avançar eventos e estado persistente sem montar cenas. Testar um morador que sai de casa, cumpre o turno e recebe fora de vista. Ao voltar, conciliar percurso, posição e salário sem teleporte incoerente, congelamento ou pagamento repetido. Comparar tempos de quadro e memória com o bairro visível, distante e ao retornar.
- [ ] Aplicar a privacidade de forma uniforme em janelas, binóculo e trocas de câmera ou de nível de detalhe. Nunca exibir menores nem intimidade nesses modos. Conferir a proteção também na entrada e saída de um cômodo ou de uma célula.

### Governo, gerações e tempo fora de tela

- [ ] Conectar as decisões da prefeitura ao orçamento, à fila de obras e aos serviços (caps. [9.7](09-sociedade-e-cultura.md), [19](19-cidade-acontecendo.md) e [47](47-mapa-destrutivel.md)). Dar custo, prazo, bairro e responsável a cada intervenção. Testar o mesmo reparo com verba disponível e adiada. Medir quando a rua reabre, a rota de ônibus muda e a população volta a usar o local. Não debitar a mesma despesa duas vezes.
- [ ] Acompanhar famílias ao longo das estações e dos anos (caps. [2.8](02-vida-simulada.md), [33](33-simulacao-a-fundo.md), [36.4](36-vida-civil.md) e [37](37-calendario.md)). Persistir nascimento e chegada de filhos, vínculos de cuidado, aniversários, mudanças graduais na aparência e nas rotinas, transições entre escola, trabalho e aposentadoria e mudanças de moradia.
- [ ] Dar a Bastos uma família com história e vínculos próprios. Após sua morte, permitir encerrar a trajetória ou continuar **no mesmo save** como filho adulto ou cônjuge adulto já existente. Apresentar os candidatos com a vida que de fato levam, sem fabricar herdeiro nem exigir romance ou intimidade. Com apenas menores ou sem sucessor elegível, preservar os vínculos de cuidado e oferecer um desfecho e a opção de voltar a um ponto anterior, sem substituir a gravação automaticamente.
- [ ] Testar a sucessão com vários candidatos, só um e nenhum. Comparar calendário, população, bens, dívidas, herança, compromissos e consequências antes e após recarregar. Quem assume mantém sua identidade e seus relacionamentos, não as habilidades e memórias de Bastos. Aplicar uma vez as mudanças decorrentes da morte e distinguir as missões pessoais encerradas das que podem continuar.
- [ ] Comparar dois mundos com a mesma data e condições iniciais: acompanhar o bairro de perto e voltar depois de passar um período em outra cidade. Conferir datas, vínculos, moradores e objetos da [casa](45-casas-que-fazem-sentido.md), orçamento e andamento das obras. Avançar o tempo e recarregar sem apagar nem duplicar fatos.

### Casa, necessidades e animais adotáveis

- [ ] **Comprar e ocupar uma casa** (caps. [24](24-casa-do-protagonista.md), [29](29-comprar-e-possuir.md) e [45](45-casas-que-fazem-sentido.md)): visitar o imóvel, conferir preço e situação, pagar uma única vez e receber acesso. Distinguir a nova residência do 1104 da história. Testar saldo insuficiente, compra repetida, mudança e propriedade após recarregar.
- [ ] **Usar a casa** (caps. [2](02-vida-simulada.md) e [20](20-interacao.md)): dormir na cama avança o relógio e recupera energia; cozinhar consome ingredientes e produz uma refeição; comer reduz a fome; o banho melhora a higiene; descansar no sofá recupera conforto. Comparar o tempo, o estoque e as necessidades antes e depois, inclusive se o jogador interromper a ação.
- [ ] **Autonomia dos moradores** (cap. [33](33-simulacao-a-fundo.md)): o morador escolhe segundo a necessidade, caminha até o mesmo objeto que o jogador usaria, reserva a vaga e recebe os mesmos efeitos pelo tempo de uso. Se estiver ocupado, aguarda ou procura outro. Ao cancelar ou sair, libera a vaga. Testar duas pessoas disputando um chuveiro e um único prato.
- [ ] **Adotar cães e gatos** (caps. [2.11](02-vida-simulada.md) e [12](12-natureza-e-campo.md)): apresentar o animal, confirmar a adoção, escolher nome e lar, alimentar, brincar e cuidar. Dar ao animal rotina, descanso e vínculo próprios. Conferir o retorno ao lar e a mudança de endereço sem duplicar o animal.
- [ ] **Salvar e recarregar** durante o preparo da refeição, o sono e o cuidado com o animal. Conferir dono e acesso, necessidades, inventário, hora, ações em curso, reservas válidas, identidade e vínculo dos animais. Repetir após descarregar a célula e voltar, sem cobranças nem efeitos em dobro.

### Mercado imobiliário, bens e visitas

- [ ] Oferecer **milhares de unidades compráveis**, com identificador, endereço, planta, acabamento, preço, ocupação e acesso verificáveis. Medir por cidade quantas estão disponíveis e quantas têm [interior próprio](14-lugares-por-dentro.md); não contar um prédio sem apartamentos acessíveis nem cópias do mesmo anúncio. Testar casas, apartamentos e imóveis de diferentes padrões ([cap. 45](45-casas-que-fazem-sentido.md)).
- [ ] Na imobiliária do [Aurora OS](31-celular.md), filtrar anúncios e ver fotos geradas a partir da unidade real. Marcar uma visita, chegar pelo mapa, comparar as fotos com a vista e os cômodos, comprar, receber a chave e mudar o endereço ([caps. 24](24-casa-do-protagonista.md) e [29](29-comprar-e-possuir.md)). Impedir dupla venda ou débito se o imóvel já saiu do mercado.
- [ ] Contratar limpeza e outros serviços com custo, agendamento, acesso temporário, execução e cancelamento. [Convidar a namorada](42-amor-e-traicao.md) adulta e receber uma resposta baseada em vínculo, horário e disponibilidade, inclusive recusa. Testar entrada, permanência e saída sem conceder acesso permanente nem ignorar o consentimento.
- [ ] Comprar veículos, vagas, garagens e hangares. Vincular cada bem ao proprietário por identificador persistente. Guardar dois carros do mesmo modelo com acabamentos diferentes e conferir posição, chaves, alterações e disponibilidade após trocar de cidade e recarregar.
- [ ] Em uma entrada não autorizada, representar apenas a situação fictícia abstrata. Variar as reações segundo o que cada pessoa presenciou, sua ligação com os envolvidos e a [memória](43-mente-dos-moradores.md). Conferir consequências posteriores sem conhecimento onisciente ([caps. 20](20-interacao.md) e [44](44-ia-avancada.md)).

### Comércios com equipe e mais espécies no mundo

- [ ] Diferenciar [interiores](14-lugares-por-dentro.md), cardápios, preços, horários e [turnos](25-trabalhos.md). Conferir uma reserva e o serviço de mesa num restaurante fino; a fila, a cozinha e a retirada por senha numa lanchonete de serviço rápido; o pedido ao barista e a mesa ocupada no café; a primeira fornada e o balcão da padaria. Repetir como cliente, funcionário e observador dos moradores, com reflexos na fome, no dinheiro e no tempo.
- [ ] Levar a mesma exigência a outros negócios, com funções próprias. Testar falta de ingrediente ou funcionário, espera, mudança de turno, fechamento e retomada. Um comércio que apenas muda a placa, cobra por uma opção indisponível ou funciona sem equipe não passa.
- [ ] Ampliar animais domésticos, de fazenda e silvestres nos [habitats correspondentes](12-natureza-e-campo.md). Conferir por espécie a silhueta e a pelagem, as [animações](26-animacoes-para-tudo.md) de locomoção, alimentação e repouso, a reação a pessoas, ruídos e clima e a circulação em terreno irregular. Rever de perto e de longe nas duas câmeras, sem patas deslizando nem saltos bruscos de detalhe. Medir custo de grupos e conferir a continuidade dos animais residentes e adotados após sair e voltar.

### Lazer, ocupação e aparência

- [ ] Levantar [atividades](15-atividades.md) adequadas a cada bairro por uso do espaço, perfil de moradores, horários e clima. Na praia, acompanhar a ida e a volta, o sol e a sombra, o preparo de uma refeição ou churrasco na área permitida e o consumo em quiosques. Jogador e moradores disputam as mesmas vagas, pagam e recuperam necessidades; chuva ou lotação podem mudar o programa.
- [ ] Na [Prainha do Sossego](21-lugares-marcantes.md), validar a sinalização, o acesso exclusivamente adulto e a escolha livre de frequentar a área. Manter o convívio social não sexual e não explícito e as mesmas regras de calor, sede, descanso, serviços e capacidade das demais praias. Não permitir registros ou observação de intimidade.
- [ ] Nas [academias](40-clubes-e-esportes.md), acompanhar cada morador da chegada à saída. Verificar escolha e reserva de aparelhos, exercícios, espera, cansaço, hidratação, banho e retorno à rotina. Comparar efeitos com o treino do jogador e preservar a privacidade dos vestiários.
- [ ] Verificar **milhares de combinações visualmente distintas** para moradores e protagonista ([caps. 3](03-criacao-e-casa.md), [27](27-corpo-que-muda.md) e [39](39-moda-e-estilo.md)). Contar separadamente as opções criadas à mão e os resultados de combinar corpo, rosto, cabelo e roupa. Descartar variações invisíveis, peças incompatíveis e cores repetidas. Inspecionar amostras nas duas câmeras, conferir identidade ao recarregar e medir tempo de quadro e memória em multidões.
- [ ] Dar a cada compromisso tempo de preparo e deslocamento. Para corrida, trabalho, praia, escola e passeio, acompanhar a escolha no armário, a disponibilidade e o volume das peças, a troca visível sem nudez e o tempo consumido. O banho altera a higiene; preservar a privacidade por enquadramento, vapor ou cortinas, sem pixelização ou mosaico. Crianças têm rotina escolar e cuidados próprios, nunca observação íntima. Apenas parceiros adultos podem consentir em intimidade implícita, sempre fora de cena e sem espectadores.
- [ ] Planejar milhares de ações ligadas a necessidades, trabalho, vínculos e lazer ([cap. 2](02-vida-simulada.md)). Auditar cada ação por pré-requisitos, acesso, duração, reação, interrupção, consequência e retomada. Contabilizar apenas ações verificáveis na partida, separando variações de texto ou figurino de atividades novas.

## Marco 4 · Porto Aurora completa
- [ ] Gerador de território, 6 zonas e 22 bairros
- [ ] Serviços do dia a dia por bairro
- [ ] Casa do protagonista (cap. 24)
- [ ] Celular (cap. 31)
- [ ] Comprar e possuir (cap. 29)
- [x] Trânsito realista (cap. 10 e 17): base no mapa gerado (faixas, semáforos, preferencial, perfis de motorista, rota, contorno, buzina, corredor de moto, hora do dia). Falta: viagem do morador no próprio carro, estacionados, ônibus e serviços no mapa gerado, acidente com socorro e guincho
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
- [ ] Mapa inteiro: meio-fio, faixa de pedestre e calçada por lote como em Porto Aurora
- [ ] Raiz de árvore levantando a calçada, buraco no asfalto, lixo e entulho que mudam com o dia
- [ ] Pichação e grafite nos muros, ambulantes e carrinho de pipoca

### Frota e oficina (caps. [17](17-veiculos-e-ruas.md) e [29](29-comprar-e-possuir.md))

- [ ] Ampliar quantidade, variedade e detalhe geométrico da frota com a ambição de grandes jogos de mundo aberto como GTA. Marcas, nomes e formas originais e fictícios. Separar modelos distintos de variações de pintura. Conferir por categoria silhueta, rodas, faróis, cabine, ocupantes e peças móveis de perto e à distância.
- [ ] Permitir escolher, visualizar, comprar, equipar e reverter modificações compatíveis com cada veículo. Preservar a identidade e a configuração do exemplar na garagem, ao trocar de cidade e ao recarregar. Testar saldo insuficiente, cancelamento e dois veículos iguais com configurações diferentes.

## Marco 5 · Violência e emergências
- [ ] Limitar as mecânicas de armas à ficção e a efeitos narrativos abstratos, sem instruções reais. Revisar textos, tutoriais e conteúdo de interface sob esse critério.
- [~] Brigas com adolescentes sem morte, criança intocável (regra pronta no `ActionGate`)
- [ ] Lutas e armas (cap. 16)
- [ ] Dano por região, sangue persistente, desmembramento (só adultos)
- [ ] SAMU, polícia e bombeiros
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
- [ ] Os ~120 minijogos (cap. 15)
- [ ] Clubes, futebol jogável e assistido (cap. 28 e 40)
- [ ] Eventos com público

### Circuito esportivo de MMA (caps. [15](15-atividades.md), [16](16-lutas-e-armas.md), [28](28-assistir-e-observar.md) e [40](40-clubes-e-esportes.md))

- [ ] Criar clubes, academias, ginásios, atletas e uma organização fictícia de MMA. O UFC serve apenas como referência de formato esportivo. Não usar nomes, imagens, marcas ou identidade visual de terceiros.
- [ ] Permitir treino esportivo, inscrição, calendário de eventos, participação e presença como espectador. Simular disputas por regras abstratas do jogo, sem instruções reproduzíveis de combate. Incluir atletas, equipe, árbitros, funcionários e público com horários e deslocamentos.
- [ ] Conectar resultados a classificação, carreira, convites e agenda futura. Simular ausência, adiamento e um evento fora de tela. Confirmar que o resultado, o histórico e a classificação sobrevivem ao recarregamento sem contar o mesmo evento duas vezes.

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

**Implementação jogável ainda a verificar** ([elenco](historia/mare-alta-elenco.md), [campanha](historia/mare-alta-campanha.md), [cap. 30](30-historia-mare-alta.md)). Os textos e a caixa de fala já registrados acima não equivalem a missões jogáveis.

- [ ] Ligar cada ficha do [cap. 11](11-elenco.md) a um personagem persistente, com nome, voz, retrato, residência, vínculos e rotina. Seguir as regras de ausência do roteiro: outra pessoa pode entregar uma pista, mas não herda confiança nem promessa.
- [ ] **Bastos livre para personalizar** ([ficha 01](historia/mare-alta-elenco.md), caps. [3](03-criacao-e-casa.md), [27](27-corpo-que-muda.md) e [39](39-moda-e-estilo.md)): editar nome, gênero, idade entre 25 e 38, rosto, corpo, pele, cabelo, barba, marcas, voz, postura, roupas, acessórios, traços e passado profissional. Espelhar as mudanças no modelo 3D, nas duas câmeras, nos retratos e na galeria.
- [ ] Preservar a identidade narrativa de Bastos, a família, a chave com abridor e a herança do 1104. Refletir a motivação escolhida (afeto, necessidade ou culpa) nas falas. Salvar por partida sem sobrescrever outros perfis. Criar duas versões bem diferentes, recarregar cada uma e conferir aparência, vínculos, escolhas e continuidade nas missões 01, 55 e 57.
- [ ] **Identidade visual do elenco**: produzir modelo 3D próprio para cada uma das 48 fichas principais de `data/personagens.json` e para os participantes adicionais da história, com rosto, silhueta, cabelo, roupa e gestos identificáveis nas duas câmeras. Respeitar a personalização do protagonista. Usar arte original do projeto; registrar autoria e procedência em [ESTILO](../ESTILO.md), inclusive para componentes externos CC0 permitidos. Não reproduzir personagens ou arquivos de outros jogos.
- [ ] **Retratos e galeria**: associar pelo mesmo identificador o modelo, a arte do retrato, as falas e a história individual. Conferir que a imagem mude com o interlocutor e que a galeria no menu permita consultar a arte e o que o jogador já descobriu. Não antecipar nomes, alianças, segredos, destinos ou capítulos ainda bloqueados, nem em miniatura.
- [ ] **Aceite por personagem**: comparar lado a lado modelo, retrato em diálogo e galeria. Validar as 48 associações principais e as adicionais sem imagem genérica ou trocada. Testar antes do encontro, após uma revelação, ao recarregar e em outra partida: a biografia deve mostrar apenas os fatos descobertos naquele arquivo.
- [ ] Controlar pré-requisitos, objetivos no mapa, horários, escolhas, falhas, retomada e efeitos persistentes. Validar cada missão desde o ponto de entrada até a cena de saída e recarregar antes e depois da decisão sem duplicar pistas nem recompensas.
- [ ] Escrever e ligar falas por personagem e situação, com legenda, indicação de quem fala, escolhas, interrupção e retomada. Experimentar respostas diferentes e conferir se a próxima conversa lembra a escolha sem revelar pistas não obtidas.
- [ ] M01 a M03, **Chegada**: escolher o trajeto do táxi, encontrar Rô, explorar o 1104 com Valdir e decidir com quem sair do velório de Ciro. Comparar as pistas de Kaique, Aurélio e Rodolfo com a alternativa de ficar com Rô.
- [ ] M04 a M15, **Herança**, Porto Aurora: reabrir o quiosque, reconstruir o caso do caderno e testar as consequências de entregar, guardar ou divulgar a informação.
- [ ] M16 a M27, **Concreto**, Nova Paulânia: encadear a apuração de Marina Kato e registrar os efeitos das escolhas na imprensa e nas alianças.
- [ ] M28 a M36, **Neblina**, Serra Azul: ligar os encontros no hotel e as pistas da serra ao histórico da investigação.
- [ ] M37 a M45, **Correnteza**, Ribeira do Norte: integrar rotas fluviais, agenda dos moradores e decisões da assembleia.
- [ ] M46 a M55, **Poder**, Planalto Central: conferir as consequências das provas, dos aliados e da escolha final.
- [ ] M56 e M57, **Maré Baixa**: voltar ao quiosque e ao farol com diálogos e presenças coerentes. Testar os seis desfechos (Delator, Jornalista, Chefe, Senador, Fugitivo e Morto) e o estado do mundo após cada um.
- [ ] Verificar as seis histórias paralelas e ocorrências que avançam sem o jogador. Testar um encontro perdido e uma ausência importante sem bloquear a investigação.

- [ ] Modos Vida Livre, Assumir morador, Dinastia e Observador

## Marco 13 · Cultura e mundo
- [ ] Sotaques e falas, fé, futebol estadual, carnaval
- [ ] Calendário completo, rádios e TV, moda, saúde
- [ ] Natureza, desastres e microdetalhes

### Aurora OS e áudio no mundo ([31](31-celular.md), [37](37-calendario.md) e [38](38-radio-tv-e-musica.md))

- [ ] Fazer o Aurora OS funcionar de ponta a ponta com aplicativos originais. Testar abrir, voltar, alternar, receber notificação e retomar depois de salvar. Cada tela precisa ler ou alterar o estado real da partida, sem contatos, saldos ou estatísticas de demonstração.
- [ ] Oferecer transporte e entregas por aplicativo: solicitar uma corrida e acompanhar a chegada; trabalhar como motorista ou entregador, aceitar ou recusar, cumprir o trajeto, pegar e deixar a pessoa ou encomenda. Conferir custo, ganho, tempo, cancelamento e efeito na agenda. Usar nome e identidade próprios, sem marcas de serviços reais.
- [ ] Ligar mapa, música, contatos, mensagens contextuais, estatísticas da academia, encontros entre adultos e configurações à simulação. Testar se o contato lembra o combinado, se treino de fato muda a ficha e se aceitar, recusar ou cancelar um encontro respeita os limites de cada pessoa.
- [ ] Produzir sons de ambiente, passos, objetos, interface e veículos, trilha original e estações com grade, locução e notícias do jogo. Documentar a procedência e a permissão de uso de cada faixa e efeito.
- [ ] Ouvir a mesma estação nos fones a pé e no rádio de carros e motos. Ao entrar, sair ou trocar de veículo, manter a programação no horário correto, sem voltar ao início da música nem tocar duas fontes ao mesmo tempo. Salvar estação, volumes separados por saída, efeitos, música e demais preferências. Conferir também após recarregar a partida.

## Marco 14 · Acabamento
- [ ] Interface no padrão do cap. 13.7
- [ ] Opções, acessibilidade e legendas
- [ ] DualSense completo: gatilhos, háptica, barra de luz, alto-falante
- [ ] Áudio completo e otimização final

### Revisão visual, desempenho e bugs

- [ ] Aprimorar texturas, materiais, geometria, luz e sombras de personagens, veículos e ambientes (caps. [22](22-luz-clima-e-agua.md) e [23](23-altura-densidade-e-detalhe.md)). Comparar as mesmas cenas antes e depois, de perto e de longe, em interiores, vias, praia e mata, com chuva e à noite. Conferir escala, repetição, reflexos e trocas de nível de detalhe.
- [ ] Medir na mesma máquina, versão de driver, resolução e percurso: FPS mediano e 1% mais lento, percentil 95 e 99 do tempo por quadro, memória, pausas e tempo até poder jogar. Distinguir quadros renderizados de tempos isolados de geração de células. Repetir com cache frio e quente antes e depois de otimizar.
- [ ] Rodada final de bugs: reproduzir e classificar P0 (perda de dados ou jogo não abre), P1 (travamento ou progressão bloqueada), P2 (função incorreta) e P3 (acabamento). Para cada caso, registrar versão, passos, esperado, observado e teste de regressão. Não liberar com P0 ou P1 abertos. Conferir versão candidata no Windows, partida nova, save antigo, as duas câmeras, teclado e controle.
