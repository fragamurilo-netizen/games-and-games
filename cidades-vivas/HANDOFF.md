# HANDOFF — trabalho em andamento para o próximo agente

## Mapa e gráficos

> Prompt para o próximo agente. Siga sozinho, na ordem. Responda e escreva commits em pt-BR.
> Branch atual: `claude/project-thread-3i4ohq` (em cima de `claude/project-thread-tyqlwi`, que veio da PR 159,
> `claude/project-thread-hc4tir`). Leia antes `AGENTS.md`, `docs/ARQUITETURA.md` e
> `docs/gdd/01-mundo-e-cidades.md` (+ `docs/gdd/cidades/*.md`).

### Objetivo (pedido da dona, Marcia)

"Monte a base de todo o mapa do jogo + refinamento dos gráficos." O mapa é o estado inteiro de
**Costa Verde** (5 cidades + zona rural, ~1.450 km² de terra) num mundo contínuo, com cara de
mapa de verdade (litoral orgânico, ilhas, rios, lagos, serras, rodovias, bairros), nunca um
"quadradão". Referência de realismo: mapas de jogos de mundo aberto atuais, mas a geografia é
100% própria e segue o GDD. A fatia de Porto Aurora feita à mão (`data/cities/porto_aurora.json`)
continua no meio, e o mapa gerado encosta nela.

### O que já está pronto (commitado)

| O quê | Onde |
|---|---|
| Geografia escrita à mão (km): litoral, ilhas, relevo (âncoras, serras, morros), 8 rios, 4 lagos, regiões de bioma, as 5 cidades com bairros/estilos/avenidas, 11 vilas, 16 rodovias, balsas, ferrovia, marcos, fronteira | `data/world/costa_verde.json` |
| Gerador offline (Python 3 + numpy, scipy, pillow): relevo, litoral fractal, rios com meandro e vales, lagos, perfil das rodovias com pontes, estradas vicinais, biomas, ruas e lotes de cada bairro | `tools/world/bake_world.py`, `cityplan.py` (estilos de bairro, lotes, superquadras), `geo.py`, `noise.py`, `maprender.py` (imagem do mapa estilo GTA com nomes) |
| Dados gerados (não editar à mão; rodar o gerador) | `data/world/relevo.dat` (PNG RGBA 20 m/px: R,G altura 16 bits de -100 a 1900 m; B = bioma&31 + bandeiras 32 via, 64 água, 128 urbano; A = bairro), `vias.dat` ("CVV1", pedaços de via ≤160 m + índice por célula de 250 m), `predios.dat` ("CVP1", 24 bytes por prédio + índice), `mundo.json` (bairros, cidades, rios, lagos, ilhas, marcos, nomes), `mapa.dat` (imagem do mapa) |
| Plantas por espécie e o que nasce em cada bioma | `data/world/vegetacao.json`, malhas em `scripts/world/costa_verde/vegetation.gd` |
| Leitura dos dados no jogo (altura, bioma, bairro, vias e prédios por célula, nome do lugar) | `scripts/world/costa_verde/world_data.gd` (`WorldData`) |
| Montagem de uma célula de 250 m em thread (relevo com saias, vias com calçada/meio-fio/pontes/trilhos, prédios por tipo, plantas, postes, caixas de colisão) | `scripts/world/costa_verde/world_cell.gd` (`WorldCell.build`), `geo_buf.gd` (`GeoBuf`) |
| Carregador de células em volta da câmera (WorkerThreadPool, 5×5 células, mar que segue a câmera, rios e lagos, colisão por HeightMapShape3D + caixas + troncos) | `scripts/world/costa_verde/costa_verde.gd` (`CostaVerde`) — **escrito, ainda não ligado nem testado** |
| Shaders novos | `assets/shaders/terrain_world.gdshader` (chão por bioma lendo `relevo.dat`), `road.gdshader` (asfalto com faixas, terra, trilhos, calçadas), `facade.gdshader` (janelas que acendem à noite, lojas, telhados, raio-x perto do jogador) |

Números do último assado (~400 s em resolução cheia): 16 rodovias, ~6.100 ruas, 123 vicinais,
~255 mil prédios (115 mil barracos, 52 mil casas, 31 mil palafitas...). Por cidade: Nova Paulânia
88 mil, Ribeira do Norte 63 mil, Porto Aurora 58 mil, Planalto Central 31 mil, Serra Azul 11 mil.

Para assar de novo: `pip install numpy scipy pillow` e
`python3 tools/world/bake_world.py` (rápido, sem saída: `--rapido`; só imagem: `--preview`).
A imagem com nomes sai em `/tmp/mapa_nomes.png`.

### Convenções que não podem mudar sem mexer nos dois lados

- Metros, x = leste, z = sul (norte = -z). Origem = centro da fatia de Porto Aurora
  (retângulo x -260..260, z -260..200). Células de 250 m alinhadas em 0.
- Classes de via: 0 rua, 1 avenida, 2 viela, 3 rodovia, 4 rodovia dupla, 5 estrada de terra,
  6 ferrovia, 7 pista de avião, 8 vicinal, 9 passarela (`WorldData.HALF_WIDTH`).
- Biomas: 0 oceano ... 17 bananal (enum em `world_data.gd` = `BIOMAS` no gerador).
- Prédio: frente = +Z local virada para a rua; `w` no X local, `d` no Z local;
  `Basis(UP, rot)`. Tipos na ordem de `tipos_predio` do `mundo.json`.
- Fachada (`facade.gdshader`): COLOR.rgb parede, COLOR.a = comprimento/100; UV em metros;
  UV2.x = estilo (+32 = face da frente), UV2.y = semente/altura do andar.

### Feito nesta passada (branch `claude/project-thread-3i4ohq`)

- Passos 1 a 4 e boa parte do 5 e 6: compila, está ligado no `game_root.gd`, `play_test` roda a
  partida inteira com o mundo novo. `tools/preview_world.gd` tira fotos de lugares do estado e
  da tela de mapa (`--lugares=mapa,borda,nova_paulania,...`) e mede as células (`--medir`:
  50 a 290 ms na thread, 6 a 8 ms na principal).
- Corrigido: asfalto gerado de costas (sumia); cortes de 370 a 850 m de rodovia/ferrovia no
  morro (gerador agora limita corte a 12 m e aterro a 22 m, `MAX_CUT`/`MAX_FILL`); chão furando
  as ruas (pontos a cada passo do relevo); fachadas sem janela na parede virada para a câmera
  (usava a normal de visão); colisão do relevo agora é `ConcavePolygonShape3D`.
- Tela de mapa (M, `scripts/ui/world_map.gd`), minimapa com recorte do estado fora da fatia.
- Rios e lagos com `water_calm.gdshader` (o `water.gdshader` é da frente da água, não mexer).
  Neblina por hora no `sky_rig.gd`.

### Próximos passos (na ordem)

1. Ponte do Rio Aurora (~-3570, -5430): um pedaço do tabuleiro aparece torto/sem asfalto na
   foto `rio_aurora`; conferir junção de pedaços de via entre células e o salto de altura.
2. Emenda com a fatia de PA: a mata dos morros da fatia termina num corte reto; o relevo gerado
   desce dos morros da fatia em 70 m. Suavizar (mata gerada continuando, ou faixa maior).
3. Rodovias com viaduto de até 22 m acima do chão em serra: ver se fica bom dirigindo; se não,
   deixar a via acompanhar mais o relevo (`MAX_FILL`) e assar de novo.
4. Quando juntar a frente da água (`claude/project-thread-nni5sv`): ela troca o mar da cidade por
   `Ocean` (física). O `CostaVerde.setup` apaga o nó "mar" da fatia e põe um plano de mar que
   segue a câmera; decidir um só (o `Ocean` aceita `relevo.mar_area` para cobrir o litoral).
5. Marcar no `docs/gdd/PROGRESSO.md` (vem da PR 161) os itens do Marco 1 "Mundo e streaming".
6. Instanciar a colisão da célula num quadro separado se der engasgo numa GPU real.
7. Exportar para Windows (o `export_presets.cfg` não vai para o git; o filtro precisa incluir
   `*.json,*.dat`) e entregar em `C:\Users\fraga\Downloads\CidadesVivas-teste\`.

### Cuidados

- Não mexer em `vehicle.gd`, `player.gd`, `action_gate.gd`, `sim_world.gd`, física e capítulos
  de Segurança/Interiores/Física do GDD: são da outra frente.
- Visual 100% próprio, nada de mapa ou nome copiado. Nomes de lugar sérios e críveis.
- Não commitar `.godot/`, `*.import`, `build/`.
