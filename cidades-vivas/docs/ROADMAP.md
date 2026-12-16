> **Atualizado:** a visão completa e os marcos novos estão em [`gdd/`](gdd/README.md) (cap. 8).
> Este arquivo fica como histórico do plano inicial.

# Roteiro

Cinco cidades, feitas uma de cada vez, cada uma inspirada em lugares reais do Brasil (sem
copiar mapa): traçado, relevo e prédios com a cara da região. Ano: 2026.

## As cinco cidades

| # | Cidade | Inspiração | O que ela traz |
|---|---|---|---|
| 1 | **Porto Aurora** (feita a base) | orlas de Santos e do Rio | praia, calçadão, avenida beira-mar, morros, farol, comércio de bairro, delegacia, escola |
| 2 | **Nova Paulânia** | centro e avenidas de São Paulo | metrópole: arranha-céus, shopping, metrô de superfície, **aeroporto**, **estádio**, hospital, bombeiros, prefeitura, biblioteca, trânsito pesado e motoboys |
| 3 | **Serra Azul** | Petrópolis e Gramado | serra: estrada sinuosa, **florestas**, **cavernas**, cachoeira, chalés, hotel, teleférico, trilhas, frio e neblina |
| 4 | **Ribeira do Norte** | Manaus e cidades ribeirinhas | rio: porto, **barcos**, hidroavião, palafitas, mercado flutuante, mata fechada, chuva forte |
| 5 | **Planalto Central** | Brasília | capital: eixos e tesourinhas, superquadras, **arena**, palácios e ministérios, lago, helicópteros, segurança pesada |

As cidades se ligam por estrada (e depois por avião, barco e helicóptero). Cada uma tem a sua
população gerada, com parentes e conhecidos que moram nas outras.

## Marcos

1. **Base (este PR)** — motor de prédios por planta, cidade 1, trânsito com ônibus e táxi,
   moradores com vida, jogador, crime e polícia, interface.
2. **Porto Aurora completa** — hospital, bombeiros, posto, supermercado, lojas, piscina pública,
   hotel na orla, quadra de praia com jogo, mais linhas de ônibus, morro com casas, trilha
   no costão; saúde (ambulância leva ferido), bombeiros (incêndio), corpo no IML.
3. **Passada de arte** — texturas PBR CC0 (ambiente "games-and-games"), sons de cidade,
   motor, passos, sirene, música de rádio no carro; mais roupas e cabelos; animações de
   transição (abrir porta, entrar no carro).
4. **Vida mais funda** — namoro, casamento, gravidez e nascimento, mudança de casa,
   envelhecer e morrer, fofoca (o que um viu chega aos outros), memória do jogador por
   pessoa, compromissos por celular, empregos para o jogador.
5. **Crime mais fundo** — assaltos com plano, receptação, facções, investigação (a polícia
   junta testemunhos, câmera de segurança, digital), julgamento, presídio.
6. **Nova Paulânia** e, na sequência, Serra Azul, Ribeira do Norte e Planalto Central, cada
   uma com seus veículos (avião, barco, helicóptero) e esportes (estádio, arena).
7. **Salvar e carregar**, opções de gráfico, controle, legendas e acessibilidade.

## Como escalar

- Cidade nova = um JSON de cidade + plantas novas em `data/buildings/` + objetos novos.
- População, empregos, rotas de ônibus, semáforos e caminhos saem sozinhos dos dados.
- Os testes do CI (`check`, `sim_test`, `play_test`) valem para todas as cidades.
