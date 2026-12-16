# Cidades Vivas — Documento de Design (GDD)

Versão 2.0 · dezembro de 2026 · classificação pretendida: **18 anos**

> Cinco cidades brasileiras inventadas, inteiras, cheias de gente que vive de verdade.
> Você pode trabalhar, amar, enriquecer, festejar ou tocar o terror. A cidade lembra de tudo.

Este GDD substitui a visão curta do `ROADMAP.md` e é a referência de design daqui em diante.
Os jogos citados pelo dono servem só como **régua de ambição** (escala, profundidade, detalhe).
Nada de nome, personagem, mapa, missão ou visual copiado: tudo aqui é original.

## Capítulos

| # | Arquivo | Assunto |
|---|---|---|
| 0 | este | visão, pilares, réguas de qualidade, números de escala |
| 1 | [01-mundo-e-cidades.md](01-mundo-e-cidades.md) | o mapa, as cinco cidades bairro a bairro, estradas, clima |
| 2 | [02-vida-simulada.md](02-vida-simulada.md) | moradores: mente, corpo, família, gerações, rotina, memória |
| 3 | [03-criacao-e-casa.md](03-criacao-e-casa.md) | criar personagem, roupas, casa, construção e decoração |
| 4 | [04-crime-e-violencia.md](04-crime-e-violencia.md) | combate, dano, armas, polícia, investigação, facções, entrar em tudo |
| 5 | [05-noite-e-desejo.md](05-noite-e-desejo.md) | sedução, festas, a mansão, vida noturna, os sete pecados |
| 6 | [06-jogador-e-economia.md](06-jogador-e-economia.md) | história, carreiras, negócios, dinheiro, progressão, missões |
| 7 | [07-animacao-e-tecnologia.md](07-animacao-e-tecnologia.md) | animações reais, simulação em camadas, streaming, desempenho |
| 8 | [08-producao.md](08-producao.md) | marcos, ordem de construção, métricas de "pronto" |

## Visão em uma frase

Um mundo aberto isométrico com **a escala e densidade de um mundo aberto de crime AAA**, a
**vida simulada de um simulador de vida**, o **detalhamento de objetos e corpos de um simulador
de vida moderno**, **violência crua e física** e uma **vida noturna adulta e provocante** — tudo
em cinco cidades brasileiras originais.

## Os oito pilares

1. **Um mapa só, sem fim de mapa.** As cinco cidades ficam num único território contínuo,
   ligadas por rodovias, estradas de terra, zona rural, mata, serra, rio e litoral. Sem tela
   de carregamento entre elas: você sai de Porto Aurora de carro e chega em Nova Paulânia
   passando por pedágio, posto, sítio, vilarejo e canavial.
2. **A cidade vive sem você.** Cada morador tem casa, emprego, família, agenda, humor,
   dinheiro e memória. Ele acorda, pega o ônibus, briga com o chefe, trai, se apaixona,
   envelhece e morre — perto ou longe da câmera.
3. **Tudo tem porta.** Todo prédio do mapa pode ser entrado: casas, lojas, escritórios,
   hospitais, bancos, motéis, presídios. Gaveta abre, geladeira tem comida, cofre tem senha.
4. **Ação tem peso.** Um tiro dói, sangra, aleija e mata. Testemunha liga para a polícia,
   viúva chora no velório, o jornal noticia, o bairro passa a ter medo de você.
5. **Detalhe de perto.** Do poro do rosto ao rótulo do xampu. Câmera isométrica com zoom
   que chega a meio metro do personagem e continua bonita.
6. **Desejo é sistema.** Atração, sedução, ciúme, festas e excessos são mecânicas com regras,
   não enfeite. Conteúdo adulto entre adultos, com consentimento simulado.
7. **Brasil de verdade (inventado).** Sotaques, comida, música, futebol, feriado, chuva de
   verão, carnaval, ônibus lotado, boteco, culto, baile, condomínio e favela no morro —
   favela feita com respeito e realismo: laje, beco, escadaria, gato de luz, comércio, igreja,
   baile, mototáxi, vizinho que se conhece pelo nome (cap. 1).
   Bairros com cara, gente e regras diferentes: o mesmo crime pesa diferente no condomínio e
   na comunidade.
8. **Liberdade com consequência.** Santo ou monstro, empresário ou bicheiro: o jogo não julga,
   mas a cidade reage e lembra.

## Réguas de qualidade (o que "nível AAA" quer dizer aqui)

| Área | Régua | Como medimos |
|---|---|---|
| Escala | um território contínuo de ~140 km² (5 cidades + campo) | km² com conteúdo, não vazio |
| Colisão | tudo que se vê bate: poste, banca, cerca, carro, gente | nenhum objeto atravessável no `check` |
| NPC ciente | morador reage ao que vê, ao lugar, à hora e a quem você é | cap. 2, "Percepção" |
| Densidade | nenhuma rua sem motivo para parar | ≥ 1 ponto de interesse a cada 40 m de calçada |
| Interiores | 100% dos prédios entráveis | `check` falha se um lote não tiver planta |
| População | ~34 mil moradores simulados no total | todos com nome, casa, agenda e memória |
| Vida | moradores passam 7 dias sem repetir o mesmo dia | `sim_test --dias=7` mede variedade |
| Violência | dano por região do corpo, sangramento, ragdoll ativo | 14 regiões de impacto, 6 tipos de ferimento |
| Animação | zero "deslize": pés presos ao chão, mãos no objeto | IK de pé e mão em 100% das interações |
| Detalhe | 1 objeto interagível por 2 m² em interior mobiliado | contagem automática por planta |

## Números de escala (metas da versão 1.0)

| Cidade | Área | Moradores | Prédios | Veículos ativos | Lojas e serviços |
|---|---|---|---|---|---|
| Porto Aurora | 9 km² | 5.500 | 1.400 | 600 | 180 |
| Nova Paulânia | 16 km² | 12.000 | 2.600 | 1.600 | 420 |
| Serra Azul | 12 km² (muita mata) | 3.000 | 700 | 250 | 90 |
| Ribeira do Norte | 11 km² (rio + mata) | 4.500 | 950 | 300 + 180 barcos | 120 |
| Planalto Central | 10 km² | 7.000 | 1.300 | 900 | 160 |
| Campo, estradas e vilarejos | ~80 km² (rodovias, sítios, mata, litoral) | 2.500 | 600 | caminhões, ônibus de linha, tratores | postos, pedágios, vendas, motéis, fazendas |

Os números saem dos dados (lotes × plantas × moradias), não de sorteio. Ninguém é figurante:
quem anda na calçada tem ficha completa.

## O que este jogo **não** é

- Não é cópia: nenhum nome, mapa, personagem ou missão de outro jogo.
- **Sexo só entre adultos.** Moradores têm vida sexual; cenas entre adultos são mostradas
  com mosaico na versão inicial (cap. 5). Crianças e adolescentes ficam **totalmente fora**
  de qualquer conteúdo sexual, de nudez ou de vida noturna adulta.
- **Crianças e adolescentes não podem ser mortos nem atacados.** Eles existem na vida
  simulada (escola, família, brincadeira) e são protegidos pelo código (cap. 4.5).
- Não tem violência sexual, nunca, em nenhuma forma.
