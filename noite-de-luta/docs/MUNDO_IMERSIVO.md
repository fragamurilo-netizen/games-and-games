# O mundo que anda sozinho e lembra

O pedido do dono: "Mundo muito mais imersivo". Vale em todos os modos, e entra no que já se vê e se toca: nenhuma tela de números nova.

## O que existe

| Peça | O que é | Onde |
|---|---|---|
| Mapa do mundo | o planeta impresso no papel dos cartazes: a academia da casa, a próxima noite de cada atleta com o rosto dele no ingresso, a rota do voo, as noites do mundo e uma folha por cidade | `scripts/ui/world/world_map.gd`, `world_places.gd`, `world_city.gd`, tela `mapa` |
| Viagem da semana | ao virar uma semana só, o mapa voa de noite em noite; o resultado é carimbado no cartaz quando a noite fecha de verdade na conta | `scripts/ui/world/week_trip.gd`, `Career.on_night`, `UIManager.busy_scene` |
| Memória | o que cidades, academias, ex-atletas e ligas guardam da casa | `scripts/systems/memoria.gd` |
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

## As cidades no lugar certo

`data/world/atlas.json` tem a posição de umas 1.660 cidades e `assets/ui/mundo/mapa.webp`, a costa. Como foram feitos, com as fontes:
`tools/mundi/LEIA.md`. Crédito na tela de créditos (Natural Earth, world-atlas, GeoNames).

## Provas

```bash
godot --headless --path . --script res://tools/mapa_probe.gd      # toda noite e toda academia têm lugar no mapa
godot --headless --path . --script res://tools/memoria_probe.gd   # o que cada um guarda, e que o tempo apaga
```

Ferramenta que abre um mundo salvo precisa chamar `RealWorld.sync(w)` depois de `GameWorld.from_dict`, como o jogo faz. Sem isso as casas
das ligas reais não marcam noite nenhuma.
