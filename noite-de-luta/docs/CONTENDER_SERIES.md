# Contender Series: como é de verdade e como ficou no jogo

O pedido do dono: "contender séries do UFC mais realista". Regras e mundo em `scripts/systems/contender_series.gd`, a noite na tela em
`scripts/ui/contender_kit.gd`, a régua em `tools/contender_probe.gd`. Na edição da loja a estrutura é a mesma e o nome é o do mundo
espelhado (`MirrorBrands`).

## Como é de verdade

Medido nas **149 lutas das temporadas 8, 9 e 10** (2024 a 2026), nas páginas de resultado de cada noite.

| | Real |
|---|---|
| Calendário | dez terças-feiras seguidas, a partir da segunda terça de agosto, em Las Vegas |
| Noite | cinco lutas de três rounds, nenhuma vale cinturão |
| Contratos por temporada | 42, 46 e 46 |
| Contratos por noite | 4 em 15 noites, 5 em 9, 6 em 4, 3 em uma e 2 em outra |
| Como as lutas acabam | nocaute 53%, finalização 15%, decisão 32% |
| Quando acabam antes do fim | 1º round 64%, 2º 25%, 3º 12% |
| Quem acaba a luta assina | 99 de 101 (98%) |
| Quem vence por decisão unânime assina | 23 de 38 (61%) |
| Quem vence por decisão dividida assina | 6 de 10 |
| Quem perde por decisão assina | 6 de 48 (12,5%), e sempre com o vencedor contratado também |
| Quem é chamado | 26 anos no meio da lista, metade invicta, de 3 a 14 vitórias, muitos campeões regionais |
| Substituto em cima da hora | perto de 1 em cada 10 |
| Quem volta no ano seguinte | 15 dos 98 da temporada 10 já tinham passado por lá; 11 dos 48 derrotados da 9 voltaram na 10 |
| Estreia no UFC | 172 dias depois (metade entre 130 e 193) na temporada 8; 190 (151 a 235) na 9 |
| Quem ganha a estreia | 25 de 39 e 31 de 42 (69%) |

O presidente não decide luta a luta. Depois da última ele conversa com os dois casamenteiros e chama os nomes um por um, com todo
mundo junto. Nocaute e finalização quase sempre valem o contrato. Decisão vale quando houve ritmo, dano ou uma história; controle sem
dano, peso perdido e ponto descontado pesam contra.

## O que o jogo faz

- **Quem é chamado** (`nota`, `lista`): idade, invencibilidade, cinturão regional, como venceu, quem já passou por lá e deixou boa
  impressão. O peso de cada categoria segue a divisão real das vagas. `why` diz em uma linha por que cada um foi chamado.
- **Doze atletas reais** do elenco regional que já lutaram lá sem contrato guardam isso (`elenco_regional.json`, campo `contender`):
  podem voltar, e o convite conta que é a segunda chance.
- **A luta** (`FightEngine.VITRINE`, só na simulação): ninguém tem contrato e todo mundo vai para acabar. É mais aberta do que a
  luta comum do mesmo par.
- **Substituto**: o adversário que cai é trocado na semana. Se o nome certo é o do atleta do jogador, o telefone toca.
- **Fim da noite** (`close`): `_le` mede cada um (ritmo, quedas sofridas pelo outro, controle sem dano, idade, zebra, balança, faltas),
  `_escolhe` decide todos juntos e `_anuncio` monta a ordem dos nomes.
- **Depois do sim** (`sign`, `estreia`): a estreia fica combinada para quando ele quer voltar e, se houver noite, perto de casa.
  `Ritmo` respeita a data.
- **Depois do não** (`volta`): quem perdeu ou ficou no quase guarda o motivo, e pode ser chamado um ano depois.
- **O promotor regional protege a promessa** (`Matchmaker.promessa_cost`, `Houses`): invicto com uma a sete vitórias luta mais vezes e
  pega adversário um pouco abaixo dele, e dois invictos quase nunca se cruzam antes da hora.
- **Os olheiros** (`_olheiros`, `Development.achado`): se a noite ficaria com menos da metade de invictos, um deles traz um nome que o
  mundo ainda não conhecia, de 20 a 30 anos, pronto para lutar, no lugar de quem tem mais derrotas. Ele já chega numa academia e fica
  no mundo depois, com contrato ou sem.

## Quem joga

| Papel | O que acontece |
|---|---|
| Empresário | o atleta dele recebe o convite com a vaga guardada, luta, e no fim da noite a lista sai na tela, nome por nome. Se ele estiver nela, a proposta se responde ali mesmo |
| Presidente | as cinco lutas aparecem com a lista do matchmaker já carimbada. Ele toca em quem entra ou sai e anuncia. Sem resposta até a semana virar, vale a lista |
| Atleta | a cena é do modo atleta, que usa `sign` ou `refuse` |

`b.result.contrato[str(id)]` guarda a decisão: `ok`, `why` (motivo), `say` (o que ele disse), `back` (quer ver de novo), `like` (de 0 a 1),
`n` (a vez no anúncio) e `next` (semana e cidade da estreia). Enquanto o presidente não anuncia há também `pend` e `sug`.

As frases são do jogo, sem nome de quem fala: nada é citação de pessoa real.

## Medir de novo

```
godot --headless --path . --script res://tools/contender_probe.gd -- --anos=1 --semente=7 [--papel=presidente] [--mundo=arquivo] [--check]
```

`--mundo` guarda o mundo pronto em maio e aproveita na próxima vez. Uma temporada tem cinquenta lutas: os números balançam de um mundo
para outro, e a folga de cada um está em `REAL`.

Medida de 02/01/2027, uma temporada em três mundos (148 lutas). A estreia e quem volta vêm de duas temporadas nos mesmos mundos, antes
do último acerto dos nocautes:

| | Jogo | Real |
|---|---|---|
| Nocaute, finalização, decisão | 53%, 16%, 30% | 53%, 15%, 32% |
| Fins no 1º, 2º e 3º round | 57%, 25%, 17% | 64%, 25%, 12% |
| Contratos por temporada | 45, 45 e 44 | 42, 46 e 46 |
| Quem acaba a luta assina | 102 de 103 | 99 de 101 |
| Quem vence por decisão assina | 62% (270 decisões) | 60% |
| Quem perde por decisão assina | 12% (270 decisões) | 12,5% |
| Invictos entre os chamados | 52% | 50% |
| Substituto em cima da hora | 9% | 10% |
| Idade no meio da lista | 26 | 26 |
| Quem volta, na segunda temporada | 9% a 11% | 15% |
| Estreia no UFC, em dias | 147, 161 e 203 | 172 e 190 |
| Quem ganha a estreia | 67% | 69% |

## Fontes

- [Dana White's Contender Series](https://en.wikipedia.org/wiki/Dana_White%27s_Contender_Series) e as páginas das
  [temporadas 8](https://en.wikipedia.org/wiki/Dana_White%27s_Contender_Series_season_8) e
  [9](https://en.wikipedia.org/wiki/Dana_White%27s_Contender_Series_season_9)
- UFC: [resultados da temporada 10](https://www.ufc.com/news/dana-whites-contender-series-season-10-week-1-results),
  [pesagens da temporada 10](https://www.ufc.com/news/official-weigh-in-results-dana-whites-contender-series-season-10),
  [semana 10 da temporada 9](https://www.ufc.com/news/week-10-results-scorecards-fight-recaps-contract-winners-interviews-dana-whites-contender-series-season-9),
  [a conversa com os casamenteiros](https://www.ufc.com/news/dana-white-contender-series-season-10-week-2-kaik-brito-cristian-perez-arguing-matchmakers),
  [oito anos de série](https://www.ufc.com/news/dana-whites-contender-series-eight-years)
- ESPN: [temporada 8](https://africa.espn.com/mma/story/_/id/40736416/dana-white-contender-series-results-how-watch-stream-season-8)
- MMA Sucka: [quem venceu e ficou fora](https://mmasucka.com/news/dana-white-ufc-contracts-dwcs-finale-snub/) e
  [quem perdeu e assinou](https://mmasucka.com/news/dana-white-makes-contender-series-history-with-two-fighters-signed-despite-losses/)
- Bloody Elbow: [vitória por controle sem contrato](https://bloodyelbow.com/2025/10/01/dana-white-refuses-to-sign-khabib-nurmagomedovs-teammate-despite-dominant-contender-series-win)
