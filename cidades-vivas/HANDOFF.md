# HANDOFF — trabalho em andamento para o próximo agente

## Mapa e gráficos

> Prompt para o próximo agente. Siga sozinho, na ordem. Responda e escreva commits em pt-BR.
> Branch: `claude/project-thread-tyqlwi` (feito em cima da branch da PR 159,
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

### Próximos passos (na ordem)

1. `godot --headless --path . --import` e corrigir erros de parse dos arquivos novos
   (`costa_verde.gd`, `world_cell.gd`, `vegetation.gd`, `geo_buf.gd`, `world_data.gd` e os 3
   shaders). Nada disso foi rodado no Godot ainda.
2. Ligar no `scripts/game_root.gd` (mexer o mínimo; outra thread edita `_update_cut` e a linha
   do `cv_xray`): depois do `CityBuilder.build`, criar `CostaVerde`, chamar
   `setup(city.terrain, city.root)` e `preload_around(city.spawn, 1)`; em `_process`, fazer
   `costa.focus = camera.focus`. Em `_update_lights`, juntar `costa.lights_near(focus, 120)` aos
   `city.lamps`. Em `place_name`, fora de `costa.in_handmade_slice(p)` usar `costa.place_name(p)`.
3. Testar com foto (xvfb + Vulkan): criar `tools/preview_world.gd` que monta o mundo, põe a
   câmera em alguns pontos (centro de PA, borda da fatia, Nova Paulânia, serra, rio Jaraqui,
   Planalto) e salva PNGs. Conferir emenda com a fatia de PA, ruas sem piscar (z-fight),
   prédios virados para a rua, plantas fora das ruas, água dos rios/lagos na altura certa.
4. Medir tempo por célula (`CostaVerde.stats`). Meta: montar sem travar dirigindo a 40 m/s.
   Se pesar, reduzir densidade de barracos/vielas no `cityplan.py` (estilo `favela`) e de
   plantas no `vegetacao.json` (`espaco`), e assar de novo. Conferir se `HeightMapShape3D`
   com escala funciona no Jolt (a outra thread trocou a física para Jolt); se não, usar
   `ConcavePolygonShape3D` com os triângulos do relevo.
5. Tela de mapa (tecla M, ação "mapa"): `Control` com `data.map_img`, arrastar e zoom,
   nomes de `mundo.json`, marcador do jogador. Minimapa do HUD (`scripts/ui/hud.gd`, classe
   `MiniMap`): fora da fatia de PA, desenhar recorte de `map_img` (mexer o mínimo).
6. Gráficos: `water.gdshader` (o `costa_verde.gd` já passa `still = 1.0` para rios e lagos;
   declarar esse uniform e usar menos onda quando 1), espuma na beira, reflexo; `sky_rig.gd`
   (neblina de distância, cor por hora); conferir a câmera com torres altas (raio-x da fachada).
7. Atualizar `docs/ARQUITETURA.md`, `docs/ESTILO.md`, `docs/CONTEUDO.md` e marcar no
   `docs/gdd/PROGRESSO.md` (vem da branch `claude/project-thread-3cxhgm`, PR 161) os itens do
   Marco 1 "Mundo e streaming" com o número da PR. Só mexer nesses itens.
8. Antes de pedir revisão, juntar a branch da PR 159 (`claude/project-thread-hc4tir`) e, se
   já tiver sido juntada, a `main`. Rodar `godot --headless --path . -- --tool=check`.
9. Exportar para Windows (o `export_presets.cfg` não vai para o git; o filtro de arquivos
   precisa incluir `*.json,*.dat`) e entregar na pasta da dona
   `C:\Users\fraga\Downloads\CidadesVivas-teste\`.

### Cuidados

- Não mexer em `vehicle.gd`, `player.gd`, `action_gate.gd`, `sim_world.gd`, física e capítulos
  de Segurança/Interiores/Física do GDD: são da outra frente.
- Visual 100% próprio, nada de mapa ou nome copiado. Nomes de lugar sérios e críveis.
- Não commitar `.godot/`, `*.import`, `build/`.
