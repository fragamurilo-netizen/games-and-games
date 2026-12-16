# 8. Produção

## 8.1 A conta honesta

Os grandes mundos abertos de referência são feitos por estúdios de mil pessoas em quase uma
década. Este projeto chega lá por outro caminho: **sistemas e geração procedural guiada**
em vez de conteúdo feito à mão, dados em JSON que crescem sem mexer no código, e testes
automáticos que impedem a escala de quebrar o que já funciona. Mesmo assim, é trabalho de
anos, e por isso a ordem abaixo entrega um jogo jogável a cada marco.

## 8.2 Marcos

Cada marco termina com o `check`, o `sim_test` e o `play_test` verdes e fotos no PR.

| # | Marco | Entrega principal |
|---|---|---|
| 0 | **Base** (PR 157/158) | Porto Aurora inicial, prédios por planta, trânsito, moradores, crime, polícia, nomes |
| 1 | **Fundação técnica** | streaming por células, camadas de simulação, `ActionGate`, interiores só ao abrir, esqueleto de 65 ossos, física Jolt com colisão em tudo |
| 2 | **Corpo e movimento** | captura própria + motion matching, IK de pés e mãos, ragdoll ativo, rosto com emoção, criador de personagem v1, diversidade de corpos |
| 3 | **Porto Aurora completa** | gerador de território, os 7 bairros, Morro do Farol, porto, Ilha do Coral, hospital, bombeiros, SAMU, estádio pequeno |
| 4 | **Violência de verdade** | dano por região, sangue persistente, desmembramento, fogo que se alastra, destruição de paredes e estruturas leves, dano de veículos |
| 5 | **Vida funda** | emoções, memória, fofoca, árvore genealógica, ciclo da vida, 60 traços, 160 profissões, os sete pecados |
| 6 | **Noite e desejo** | atração, sedução, vida noturna, motéis, Solar das Gaivotas, cenas realistas não explícitas |
| 7 | **Crime fundo** | facções, investigação, justiça, presídio, assaltos planejados |
| 8 | **Primeira estrada** | Rodovia Litorânea, Vale do Capim-Santo, Serra Azul |
| 9 | **Metrópole** | Nova Paulânia com aeroporto, metrô, Paulânia Arena, Jardim Esperança |
| 10 | **Norte e capital** | Ribeira do Norte (barcos, cheia), Planalto Central, cerrado, canaviais |
| 11 | **História "Maré Alta"** | cinco capítulos, finais, modos Vida Livre, Assumir morador e Dinastia |
| 11a | **Atividades** | minijogos (sinuca, surf, futebol, montaria, fazenda, pesca…), eventos com público, carreiras esportivas |
| 11b | **Cultura e campo** | sotaques e falas por molde, fé, futebol estadual, carnaval, TV e rádio, fazendas, animais, desastres |
| 12 | **Acabamento** | salvar/carregar, opções, acessibilidade, legendas, áudio completo, otimização |

## 8.3 Métricas de "pronto" por cidade

- 100% dos lotes com planta e interior (o `check` confere).
- Cada bairro com pelo menos 3 plantas residenciais e 5 comerciais exclusivas.
- `sim_test --dias=7`: nenhum morador preso em lugar, nenhum dia repetido, todo emprego
  ocupado ou em processo de contratação, sem fome crônica sem causa.
- Densidade: ≥ 1 ponto de interesse a cada 40 m de calçada (script de contagem).
- Desempenho: 60 qps na máquina de referência no pior ponto da cidade (hora do rush).
- Testes do `ActionGate` contra menores: 100% bloqueados.

## 8.4 Formato de dados novos (resumo)

| Arquivo | Para quê |
|---|---|
| `data/districts/*.json` | bairros: classe, estilo, população, regras sociais, som, eventos |
| `data/territory.json` | relevo, rios, rodovias, posição das cidades, zonas rurais |
| `data/factions.json` | facções, territórios, hierarquia, negócios |
| `data/emotions.json` | emoções, gatilhos, decaimento, efeitos em pose e fala |
| `data/sins.json` | os sete pecados e as virtudes, ganhos, efeitos, crises |
| `data/injuries.json` | regiões, tipos de ferimento, sangramento, efeitos |
| `data/fire.json` | propriedades de fogo por material (ou campos em `surfaces.json`) |
| `data/events.json` | calendário: feriados, jogos, festas, eleições |
| `data/story/*.json` | capítulos, missões, personagens e ramificações da história |
| `data/slang.json` | gírias por grupo e geração |
| `data/clubs.json` | clubes, jogadores, tabela do estadual |
| `data/animals.json` | espécies, biomas, comportamento |
| `data/disasters.json` | desastres, gatilhos, efeitos |
| `data/anims/*.json` | catálogo de animações: clipe, camada, máscara, pontos de contato |

## 8.5 Riscos

| Risco | Plano |
|---|---|
| Desempenho com milhares de moradores | camadas de simulação + C++ cedo (marco 1), medir sempre |
| Animação ruim derruba tudo | marco 2 inteiro dedicado; captura própria |
| Conteúdo sexual e lojas | cenas não explícitas, regras de idade no código, checar regras da loja antes de publicar |
| Escopo infinito | cada marco jogável; cidade nova só depois da anterior passar nas métricas |
| Repetição visual | variação por bairro e geração guiada; revisão por fotos em todo PR |
