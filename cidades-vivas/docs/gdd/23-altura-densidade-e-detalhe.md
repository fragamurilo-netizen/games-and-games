# 23. Altura, densidade, robustez e detalhe

Regra do dono: os lugares não são só chão. A cidade é pensada em **três dimensões**: o que
há embaixo, no nível da rua, em cada andar e em cima dos telhados, com densidade, robustez
e detalhe em todos os níveis.

## 23.1 Os níveis da cidade

| Nível | O que existe | Exemplos jogáveis |
|---|---|---|
| **Subsolo profundo** (−30 a −10 m) | metrô, túneis de trem, galerias pluviais, esgoto, cofres, túneis de fuga | fugir pelo esgoto, assalto pelo túnel até o cofre do banco, abrigo em enchente que vira armadilha |
| **Subsolo raso** (−10 a 0 m) | garagens de prédio (2–4 níveis), porões, adegas, estoques, casas de máquinas, passagens subterrâneas, cavernas (Serra Azul) | perseguição em garagem, laboratório no porão, festa na adega |
| **Rua** (0 m) | calçadas, térreos comerciais, praças, estacionamentos, vielas, becos | o mundo do dia a dia |
| **Andares baixos** (1–5) | sobrelojas, escritórios pequenos, apartamentos, lajes da favela, varandas, marquises | invadir pela marquise, festa na laje, tiroteio de janela em janela |
| **Andares médios** (6–20) | apartamentos, escritórios, hotéis, hospitais | morador espiando pela janela do 12º, suicídio tratado com seriedade, incêndio no 14º |
| **Andares altos** (21–58) | coberturas, sedes de empresas, restaurantes panorâmicos, mirantes | cobertura com piscina, escritório do diretor, fuga de helicóptero |
| **Telhados e céu** | lajes, caixas d'água, antenas, helipontos, outdoors, varais, pombais, telhados de zinco | correr pelos telhados do morro, atirador no telhado, helicóptero da polícia, drone de filmagem |
| **Estruturas elevadas** | viadutos, elevados, passarelas, metrô elevado, teleférico, pontes, guindastes do porto | perseguição no elevado, pular do viaduto para o caminhão, gente morando embaixo do viaduto |

## 23.2 Prédios altos de verdade

- **Todo andar existe e é entrável** (cap. 14.7). O Edifício Coroa tem 58 andares, cada um
  com planta própria: lojas no térreo, garagem em 4 subsolos, escritórios de empresas
  diferentes por andar, academia no 30º, restaurante no 56º, heliponto no topo.
- **Elevadores funcionais**: cabine que sobe de verdade, botões, espera, lotação, conversa
  constrangida no elevador, elevador de serviço, elevador que para entre andares (apagão),
  poço acessível para quem arromba a porta.
- **Escadas**: escada de incêndio com portas corta-fogo (fogo e fumaça seguem as regras
  do cap. 4.7), escadas de serviço, escadas externas.
- **Fachada viva**: de fora se vê o que acontece em cada andar (cap. 1.7): luz acesa,
  cortina, gente na varanda, roupa no varal, ar-condicionado pingando, vaso de planta,
  bandeira do time. Isso é gerado do interior real, andar por andar.
- **Câmera e verticalidade**: na isométrica, a câmera revela o andar em que o jogador
  está e corta os de cima; atalho para subir e descer o corte; na primeira pessoa é natural.

## 23.3 Favela vertical

- Casas empilhadas que cresceram de baixo para cima: térreo da avó, primeiro andar do
  filho, segundo da neta, laje no topo; escadas externas estreitas, passagens por cima
  das casas dos outros, becos cobertos por lajes (túneis a céu fechado).
- O morro é um labirinto em 3D: dá para atravessar de um lado a outro sem tocar a rua,
  pelos telhados e lajes. A polícia e a facção conhecem rotas que o jogador aprende.
- Densidade de gente por metro quadrado maior que em qualquer outra parte da cidade.

## 23.4 Densidade em três dimensões

A régua de densidade deixa de ser só "por metro de calçada" e passa a ser **por volume**:

| Medida | Meta |
|---|---|
| Pontos de interesse por 40 m de calçada | ≥ 1 (cap. 0) |
| Objetos interagíveis por m² de interior mobiliado | ≥ 0,5 |
| Pessoas visíveis numa rua comercial às 12h | 20 a 60 por quarteirão |
| Andares com vida visível na fachada, de noite, em prédio residencial | ≥ 40% |
| Telhados com algo (caixa d'água, antena, varal, laje usada) | ≥ 70% fora do bairro nobre |
| Subsolos com uso (garagem, porão, estoque) em prédios de 4+ andares | 100% |

O `check` mede tudo isso por bairro e gera um mapa de calor de densidade para revisão.

## 23.5 Robustez

"Robusto" aqui quer dizer que o mundo **aguenta ser usado** sem quebrar a ilusão:
- **Nada é casca**: toda parede tem espessura, todo piso aguenta peso, toda porta leva a
  algum lugar, todo prédio tem estrutura coerente (pilar no térreo da garagem onde a
  fachada sugere).
- **Física consistente**: o que cai do 20º andar cai de verdade, com dano; o que está na
  varanda pode ser derrubado; carro no 3º subsolo da garagem pode ser roubado e sair pela
  rampa.
- **Sem buracos de colisão**: o `check` percorre automaticamente cada andar e cada
  telhado com um "testador" que anda, pula e cai, e acusa onde atravessa parede, fica
  preso ou cai no vazio.
- **Estado persistente**: o que o jogador muda (porta arrombada, vidro quebrado, sangue,
  móvel fora do lugar) fica até alguém consertar (cap. 4.7, 13.5), em qualquer andar.
- **Carga e desempenho**: prédio alto carrega por andar (só o andar do jogador e os
  vizinhos ficam completos), com streaming vertical igual ao horizontal (cap. 7.4).

## 23.6 Detalhe em todos os níveis

Cada nível tem seu repertório de detalhe, para não haver "andar vazio":
- **Subsolo**: manchas de infiltração, canos, medidores, extintores, placas de vaga
  numeradas, carros de moradores reais, lixo do condomínio, ratos, eco.
- **Térreo**: o já descrito nos cap. 14 e 17.
- **Andares**: corredores com tapete, quadro de avisos do condomínio, porta de cada
  apartamento diferente (capacho, enfeite, olho mágico, adesivo), lixeira de andar,
  hidrante, cheiro de comida (som e fumaça leve na cozinha).
- **Telhados**: caixa d'água com tampa solta, antenas parabólicas, fios, pombos, guimbas
  de cigarro de quem sobe para fumar, cadeira velha, churrasqueira de laje, pipas presas.
- **Estruturas elevadas**: pichação no alto do viaduto (como alguém chegou ali?), gente
  morando embaixo com barracas e colchões, ambulantes na passarela, faixa de protesto.
