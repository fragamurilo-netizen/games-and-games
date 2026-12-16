# HANDOFF · Cavalos e pesca (Cidades Vivas)

Frente pedida pelo Murilo em 16/12/2026 ("Cavalos e pesca"). Branch `claude/project-thread-acvvzg`,
PR para a `main`. Responda sempre em português do Brasil.

## O que já existe

- **Dados**: `data/horses.json` (6 raças com cernelha, massa, velocidade por andamento, fôlego e
  susto; 13 pelagens; marcas de cara; nomes; quanto cavalo solto cada bioma tem; o cavalo do
  jogador "Sereno"; números da montaria) e `data/fishing.json` (30 peixes brasileiros por água,
  hora, peso, preço/kg, força, raridade e isca; 4 iscas; lixo; regras; quem compra peixe; píeres).
  `DB.horses` e `DB.fishing` (autoload `db.gd`).
- **Cavalo**: `scripts/actors/horse_builder.gd` (malha lisa com 17 ossos, pelagens, crina, cauda,
  sela, estribos, rédeas, cabresto), `horse_animator.gd` (passo, marcha, trote, galope, corrida com a
  ordem real das patas; parado, pastar, empinar, salto, caído), `horse.gd` (CharacterBody3D: manada,
  fuga, seguir no assobio, montado com andamentos, fôlego, salto, susto que derruba, vínculo,
  escovar, dano e morte), `horse_herds.gd` (manadas por célula de 250 m do mapa de Costa Verde, o
  cavalo do jogador, assobio, susto por `Bus.noise`).
- **Pesca**: `scripts/world/fish_water.gd` (que água tem num ponto: mar, mar fundo, mangue, rio,
  lago; usa `Water` e os rios/lagos do `mundo.json`), `scripts/actors/fishing.gd` (vara, linha com
  barriga, boia, arremesso com força, beliscão, fisgada com janela, briga com tensão e A/D contra o
  peixe, caixa de isopor, painel na tela), `scripts/world/pier.gd` (Píer da Aurora, x=120 na praia
  da fatia de Porto Aurora).
- **Jogador** (`player.gd`): modos `RIDE` e `FISH`. F monta/desmonta, Shift/C trocam o andamento,
  Espaço salta, H a pé assobia, E escova o seu cavalo, E na beira da água pesca, E no quiosque/bar/
  caixa do mercado vende os peixes. Montar cavalo de fazenda é crime `furto_animal`; atirar em
  cavalo é `maus_tratos_animal` (`crimes.json`). Tiro do jogador agora emite `Bus.noise`.
- **Poses** novas no `human_animator.gd`: `montado`, `montado_galope`, `pescar`, `pescar_puxar`,
  `escovar` e a ação `lancar`.
- **Ferramentas**: `tools/preview_horses.gd` (fotos das raças e andamentos) e
  `tools/horse_fish_test.gd` (partida de verdade: assobio, montar, andamentos, salto, desmontar,
  escovar, manadas, susto, píer, arremesso, fisgada, briga, venda).

## Estado e próximos passos

Veja a lista "Pendente" no fim deste arquivo (atualizada a cada etapa).

## Pendente
- Ajustar o `horse_fish_test` (eventos chegam 1–2 quadros depois) e pôr no CI.
- Pasto do Sereno: exigir uma área de pasto de verdade (não um pixel solto no meio da cidade).
- Assobio: escolher um ponto de chegada sem prédio no caminho.
- Pescar de barco (lancha parada), pesca de rede/arpão, moradores pescando, peixaria de verdade.
- Cavalo: ferrar, alimentar com item, carroça, rodeio/vaquejada, Jockey (GDD cap. 15).
