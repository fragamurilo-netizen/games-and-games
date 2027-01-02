# O mundo que anda sozinho e lembra

O pedido do dono: "Mundo muito mais imersivo". Vale em todos os modos, e entra no que já se vê e se toca: nenhuma tela de números nova.

## O que existe

| Peça | O que é | Onde |
|---|---|---|
| Mapa do mundo | o planeta impresso no papel dos cartazes: a academia da casa, a próxima noite de cada atleta com o rosto dele no ingresso, a rota do voo, as noites do mundo e uma folha por cidade | `scripts/ui/world/world_map.gd`, `world_places.gd`, `world_city.gd`, tela `mapa` |
| Viagem da semana | ao virar uma semana só, o mapa voa de noite em noite; o resultado é carimbado no cartaz quando a noite fecha de verdade na conta | `scripts/ui/world/week_trip.gd`, `Career.on_night`, `UIManager.busy_scene` |
| Memória | o que cidades, academias, ex-atletas e ligas guardam da casa | `scripts/systems/memoria.gd` |
| Popularidade por país | no presidente, o quanto cada país gosta da liga: é a tinta vermelha no mapa e uma folha por país com o porquê | `scripts/systems/publico.gd`, `world_country.gd` |
| Da última vez | na proposta e na folha de uma revanche, o lance que decidiu a luta passada | `scripts/ui/world/last_time.gd` |

Quem chega de outro lugar abre o mapa numa cidade com `UIManager.push("mapa", {"place": "Cidade|PAÍS"})`. A capa clicável é
`WorldMap.cover(w, altura)`.

## O que o mundo guarda

Tudo em `w.site.mem`, com teto de tamanho, e o tempo apaga devagar. Save antigo abre sem nada guardado e começa dali.

- **Cidades.** Vencer, e como se vence, conquista a praça; desistir de uma noite ou vencer o nome da terra esfria. `Memoria.torcida(w, ev,
  f, o)` diz de −1 (vaia) a 1 (a casa vem abaixo). Serve à entrada e à transmissão, e pesa pouco na luta simulada da casa.
- **Academias.** Quem perde para a casa guarda mágoa, e respeito. Com mágoa bastante, ela pede a luta, põe o nome dela na fila do
  casamento e manda recado.
- **Ex-atletas.** Por dois anos, quem saiu tem algo a provar contra a casa.
- **Ligas.** Recusar, desistir e falhar no peso custam confiança; aceitar em cima da hora ganha. A confiança entra na mesa de negociação.
- **Presidente.** A cidade lembra da noite que viu, e isso entra na procura por ingresso da próxima.

A regra só age nas lutas e nas noites da casa: o resto do mundo está medido contra o UFC (`COMPORTAMENTO_REAL.md`) e não pode mudar.
As lutas da semana correm em várias threads, então tudo o que `Career.fight_mods` chama só lê (`_ler`); quem cria é `livro`.

## A popularidade da liga em cada país

Pedido do dono em 02/01/2027: "popularidade da sua organização em cada pais". Só existe no modo presidente, em `w.site.pub`.

- **De onde parte.** Cada país tem um ponto de repouso: a tradição de luta dele (`CULTURA`), o prestígio da liga, a sede e os três atletas
  mais famosos de lá no elenco (campeão pesa mais). Liga pequena quase não existe fora de casa.
- **O que move.** Uma noite boa no país sobe o valor e cria hábito; morna ou vazia, desce. Cinturão vencido, cinturão perdido e luta
  principal mexem no país do atleta. Sem novidade, o valor volta devagar ao repouso. Noite após noite, o hábito sobe o próprio repouso.
- **O que muda no jogo.** A procura por ingresso naquele país (até 14% para mais ou para menos), o pay-per-view, o patrocínio e a próxima
  proposta de TV (de −7% a +10%, pela média dos mercados), o aceite de quem vai lutar em casa e parte da safra nova, que passa a nascer
  onde a liga criou hábito.
- **A economia medida continua valendo.** O prestígio já pesa sozinho nas contas. Na bilheteria vale o país contra a média das sedes; na TV e
  no pay-per-view, o público ganho com nomes e noites além do prestígio, contra o do dia em que a conta abriu. Save antigo abre com o
  hábito e os assuntos calculados das noites que já aconteceram nele.
- **Onde se vê.** No mapa (mais tinta, mais popular), na folha do país e da cidade, nas linhas da Sede, no Panorama da Organização e numa
  notícia quando um país muda de degrau.

`CULTURA` e `MERCADO` são estimativas do jogo, postas à mão, e não uma pesquisa: partem do peso de cada país em `data/world/mma.json` e do que é público
(Nielsen Sports, 2014 a 2016: interesse pelo UFC crescendo na Rússia, na Espanha e na Polônia; a Irlanda depois de ter um campeão).
O índice dos países é `assets/ui/mundo/paises.png`, feito por `tools/mundi/bake_paises.py`.

## As cidades no lugar certo

`data/world/atlas.json` tem a posição de umas 1.660 cidades e `assets/ui/mundo/mapa.webp`, a costa. Como foram feitos, com as fontes:
`tools/mundi/LEIA.md`. Crédito na tela de créditos (Natural Earth, world-atlas, GeoNames).

## Provas

```bash
godot --headless --path . --script res://tools/mapa_probe.gd      # toda noite e toda academia têm lugar no mapa
godot --headless --path . --script res://tools/memoria_probe.gd   # o que cada um guarda, e que o tempo apaga
godot --headless --path . --script res://tools/publico_probe.gd   # popularidade por país: o que a move e o que ela mexe
godot --headless --path . --script res://tools/economy_probe.gd -- --role=presidente --years=6 [--sem-popularidade]
```

Ferramenta que abre um mundo salvo precisa chamar `RealWorld.sync(w)` depois de `GameWorld.from_dict`, como o jogo faz. Sem isso as casas
das ligas reais não marcam noite nenhuma.
