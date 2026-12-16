# 8. Produção

## 8.1 A conta honesta

Os grandes mundos abertos de referência são feitos por estúdios de mil pessoas em quase uma
década. Este projeto chega lá por outro caminho: **sistemas e geração procedural guiada**
em vez de conteúdo feito à mão, dados em JSON que crescem sem mexer no código, e testes
automáticos que impedem a escala de quebrar o que já funciona. Mesmo assim, é trabalho de
anos, e por isso a ordem abaixo entrega um jogo jogável a cada marco.

## 8.2 Marcos

Cada marco termina com o `check`, o `sim_test` e o `play_test` verdes, fotos no PR e uma
sessão de jogo gravada. A ordem põe primeiro o que **tudo o mais depende**, e entrega um
jogo jogável a cada passo, crescendo a partir de Porto Aurora.

| # | Marco | Entrega principal | Capítulos |
|---|---|---|---|
| 0 | **Base** (PR 157/158) | Porto Aurora inicial, prédios por planta, trânsito, moradores, crime, polícia, nomes | — |
| 1 | **Fundação técnica** | streaming por células e por andar, simulação em camadas em C++, `ActionGate`, interiores que só aparecem ao abrir, gerador de interiores únicos coerentes com a fachada, colisão em tudo (Jolt), salvar e carregar o mundo, jogar inteiro com controle (DualSense com ícones próprios) | 1.7, 7.3–7.5, 13.3, 14.7, 23, 32 |
| 2 | **Corpo e movimento** | esqueleto de 65 ossos, captura própria + motion matching, IK de pés e mãos, ragdoll ativo, rosto e emoções, criador de personagem, corpo que muda, primeira pessoa | 3.1, 7.1, 7.7, 13.1, 26, 27 |
| 3 | **Vida funda** | decisão em quatro camadas, planejador do dia, memória e fofoca, relações, família e gerações, economia doméstica, trabalhos de verdade, acontecimentos naturais com diretor, mente a fundo (crenças, conversa, segredos), amor e traição, camada de linguagem local opcional | 2, 19, 25, 33, 42, 43, 44 |
| 4 | **Porto Aurora completa** | gerador de território, as 6 zonas e 22 bairros, serviços do dia a dia, casa do protagonista, celular, comprar e possuir, trânsito realista, rede de ônibus com itinerário e rodoviária, casas que fazem sentido, praia viva | 1.9, 10, 45, 46, 14.8, 17, 21.10, 24, 29, 31, cidade 1 |
| 5 | **Violência e emergências** | lutas e armas, dano por região, sangue persistente, desmembramento, SAMU, polícia, bombeiros, fogo que se alastra, mapa destrutível com reparo pela cidade, ~120 armas (fogo, motosserra, brancas) | 4, 16, 47 |
| 6 | **Noite e desejo** | atração, sedução, vida noturna, motéis, Solar das Gaivotas, cenas realistas não explícitas, sete pecados, vícios e drogas | 5, 18 |
| 7 | **Crime fundo** | três facções com territórios e guerras, bandidos de rua, pobreza, lixo e população de rua, favela com tráfico, investigação, justiça e vida civil, presídio, assaltos planejados | 4.8–4.11, 21.7, 36, 48, 49 |
| 8 | **Atividades e esporte** | os ~120 minijogos, clubes, futebol jogável e assistido, eventos com público | 15, 28, 40 |
| 9 | **Primeira estrada e a serra** | Rodovia Litorânea e Estrada da Serra, vilarejos do Vale, primeiras linhas intermunicipais, Serra Azul completa, cavernas | 46.8, cidade 3, campo |
| 10 | **Metrópole** | Nova Paulânia completa (7 zonas, 32 bairros), metrô, aeroporto, Paulânia Arena, reality | cidade 2, 21.1 |
| 11 | **Norte e capital** | Ribeira do Norte e Planalto Central completas, rio com cheia, barcos, aviões, cerrado, canaviais | cidades 4 e 5 |
| 12 | **História "Maré Alta"** | 57 missões, escolhas, 6 finais; modos Vida Livre, Assumir morador, Dinastia e Observador | 6, 11, 30 |
| 13 | **Cultura e mundo** | sotaques e falas por molde, fé, futebol estadual, carnaval, calendário completo, rádios e TV, moda, saúde, natureza, desastres, microdetalhes | 9, 12, 22, 34, 35, 37–39 |
| 14 | **Acabamento** | interface no padrão do cap. 13.7, opções, acessibilidade, legendas, áudio completo, DualSense completo (gatilhos adaptáveis, háptica, barra de luz, alto-falante), otimização final | 13 |

## 8.2.1 Primeiro passo

O marco 1 começa por quatro PRs pequenos e testáveis, nesta ordem:
1. **`ActionGate`** com o teste automático contra menores (cap. 7.5): curto, e protege
   todo o resto desde o primeiro dia.
2. **Interiores só ao abrir** e raio-x só dentro do prédio do jogador (cap. 1.7): muda o
   que já existe e já aparece nas fotos.
3. **Streaming por células** no Porto Aurora atual, acabando com o travamento de ~20 s ao
   carregar (cap. 7.4).
4. **Camadas de simulação** "Perto / Bairro / Cidade" sobre o `SimWorld` atual (cap. 7.3),
   com o teste de consistência entre camadas (cap. 33.9).

## 8.3 Métricas de "pronto" por cidade

- 100% dos lotes com planta e interior (o `check` confere).
- Todo prédio com interior único gerado ou feito à mão (cap. 14.7), coerente com a fachada.
- Cada bairro com os serviços do cap. 14.8 e a densidade do cap. 23.4.
- `sim_test --dias=30`: nenhum morador preso em lugar, nenhum dia repetido, todo emprego
  ocupado ou em processo de contratação, sem fome crônica sem causa.
- Densidade: ≥ 1 ponto de interesse a cada 40 m de calçada (script de contagem).
- Desempenho: 60 qps na máquina-alvo (o PC do dono) no pior ponto da cidade (hora do rush).
  Tamanho em disco não entra na conta de "pronto": não há teto (README, "Tamanho e
  máquina-alvo").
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
| Desempenho com ~315 mil moradores simulados | camadas de simulação + C++ cedo (marco 1), medir sempre |
| Build e dados com dezenas de GB | dados pesados gerados por ferramenta no PC do dono, fora do git; `.pck` separado; entrega gerada no próprio PC |
| Animação ruim derruba tudo | marco 2 inteiro dedicado; captura própria |
| Conteúdo sexual e lojas | cenas não explícitas, regras de idade no código, checar regras da loja antes de publicar |
| Escopo infinito | cada marco jogável; cidade nova só depois da anterior passar nas métricas |
| Repetição visual | variação por bairro e geração guiada; revisão por fotos em todo PR |
