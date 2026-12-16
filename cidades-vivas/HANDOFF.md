# HANDOFF — trabalho em andamento para o próximo agente

## Mapa e gráficos

> Prompt para o próximo agente. Siga sozinho, na ordem. Responda e escreva commits em pt-BR.
> Branch: `claude/project-thread-an0np9` (continua a `claude/project-thread-tyqlwi`) (feito em cima da branch da PR 159,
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

Para assar de novo: `pip install numpy scipy pillow numba` e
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

### Feito nesta rodada (branch `claude/project-thread-an0np9`, em cima da `tyqlwi`)

- Tudo compila e roda no Godot 4.7.2; `--tool=check` passa ("tudo certo").
- Vias estavam invisíveis (triângulos virados para baixo) e lagos idem: corrigido o sentido.
- A Ferrovia de Carga abria um cânion de 370 m em Nova Paulânia. O assador agora marca túnel
  (bandeira 4 por ponto, `WorldData.V_TUNNEL`) quando o corte passa de 18 m; o relevo não é
  cavado ali e o jogo desenha boca de túnel (`WorldCell._portal`) e não desenha a via dentro.
  Rampas máximas mais realistas (rodovia 10%, terra 20%, vicinal 22%, trilho 4,5%). Ainda sobram
  29,7 km de túnel (quase todo na ferrovia, que sobe a serra): dá para rever o traçado dela no
  `costa_verde.json` ou aceitar.
- Mapa reassado com isso (`data/world/*.dat`, `mundo.json`).
- Relevo distante: malha grossa (100 m) do estado inteiro por baixo das células, some onde já há
  célula (`hole_a`) e na fatia de PA (`hole_b`). Vista do alto não tem mais buraco.
- Colisão do relevo virou `ConcavePolygonShape3D` (sem escala; funciona no Jolt).
- Chão urbano por estilo de bairro (`district_kind_tex` no `terrain_world.gdshader`): favela
  com terra e cimento, centro calçado, gramado nos bairros nobres, pátio industrial.
- Água nova `assets/shaders/water_world.gdshader` para rios (correnteza ao longo do leito),
  lagos e mar aberto: sem as bolinhas repetidas de espuma, Fresnel, turbidez por cor. O
  `water.gdshader` NÃO foi mexido, porque a frente da água (PR 163, `nni5sv`) reescreve ele.
- Ligado no `game_root.gd` (só acréscimos): `costa` criado depois do `CityBuilder.build`,
  foco, postes, `place_name`, tecla M (ação "mapa") abre `StateMap` (`scripts/ui/state_map.gd`:
  arrastar, zoom no mouse, nomes, rodovias, jogador, ruas e prédios das células de perto).
- `tools/preview_world.gd`: fotos em vários lugares (`--lugares=`, `--esconder=rios,lagos`) ou
  `--medir` (tempo por célula, sem tela). Medido: montar 40–65 ms por célula na thread, virar nó
  5–10 ms na thread principal (ok para 40 m/s).

### Feito na rodada do mapa detalhado (branch `claude/project-thread-mphh09`, em cima da `an0np9`)

Pedido do Murilo: mapa inteiro com detalhe e realismo extremos, sem limite de tamanho ou escopo.

- **Relevo com erosão fluvial** (`tools/world/terra.py`, numba): o relevo autoral vira "alvo" e a
  erosão (stream-power implícito com relaxação, priority-flood, D8 sorteado) cava vales e
  espigões até o equilíbrio. `IT` e `KDT` no ambiente mudam iterações e força.
- **Córregos** tirados da vazão acumulada (`build_creeks`): 175 (672 km), com nome
  ("Córrego/Ribeirão ..."), leito cavado e mata ciliar.
- **Ruas por campo de direções** (`tools/world/streets.py`, numba): linhas de fluxo espaçadas
  seguindo curva de nível, margem d'água, avenidas autorais e ângulo do bairro. Pontes sobre
  córrego e rio (bandeira 2 por ponto), fecho de anel, sem espiral. `_grid_lines` do
  `cityplan.py` ficou sem uso.
- **Mancha urbana orgânica**: distância com ruído e fita ao longo das rodovias, bairros por
  Voronoi distorcido, encosta íngreme fica de fora.
- **Nomes de rua** (`tools/world/nomes.py` + `data/names.json`): gente com título, santos, datas,
  árvores, aves, pedras, estados; becos e travessas na favela. ~7 mil nomes.
- **Áreas** (`areas` no `mundo.json`, `WorldData.areas_in_cell`, `WorldCell._area`): praças
  (coreto, chafariz ou monumento, bancos, postes), campos de terra e de grama com traves,
  cemitérios murados com capela e túmulos (terreno reservado ANTES de traçar as ruas, em
  `_reserve`), escolas muradas, rodoviárias. O relevo é nivelado embaixo de campo e rodoviária.
- **Campo**: glebas com talhões retangulares girados, pivôs centrais, desmate em espinha de peixe
  na Amazônia, vicinais com três gerações de ramal, cerca de arame ao longo das estradas rurais
  (`_rural_fence`).
- Minimapa ligado ao mapa do estado (`hud.gd`, uma linha). `preview_world` ganhou
  `--ponto=nome:x:z:zoom[:yaw[:hora]]`. `tools/world/zoom.py` desenha planta de perto a partir de
  `--despejo arquivo.pkl` do assador.
- Nomes reais trocados: a avenida da orla de Porto Aurora virou "Av. Almirante Teodoro Brandão";
  em `costa_verde.json` saíram Conselheiro Nébias, Ana Costa, Vinte e Três de Maio, Radial Leste,
  Eixo Monumental e Eixo Rodoviário.
- Último assado (~370 s): 15.115 ruas, 343 mil prédios, 332 praças, 147 escolas, 29 campos,
  7 cemitérios, 4 rodoviárias. `--tool=check` passa.

Falta refinar: mancha de Nova Paulânia ainda arredondada; bordas de bioma um pouco geométricas;
campo visto de longe fica lavado e os pivôs mal aparecem; túmulos sem colisão; rodovias acabam
na borda das cidades em vez de virar avenida.

### Próximos passos (na ordem)

1. Rodar o jogo de verdade (`play_test` ou `godot --path .`) e sair da fatia a pé e de carro:
   conferir que o jogador não cai pelo relevo nas células novas e que a câmera acompanha.
2. Fotos com `preview_world` em todos os lugares (lavapipe: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`)
   depois das correções acima; ainda não foram vistas: água nova, chão por bairro, relevo distante,
   bocas de túnel.
3. Minimapa: chamar `StateMap.draw_world(self, game.costa, origin, game.player.global_position)` no
   `MiniMap._draw` do `hud.gd` logo depois do `draw_set_transform` (antes do `draw_texture` da fatia).
   A função já existe; falta só essa linha.
4. Densidade: favelas e barracos estão espalhados demais na grama (pouca viela visível);
   apertar o estilo `favela` no `cityplan.py` e assar de novo. Mata com poucas árvores por célula
   (subir densidade em `vegetacao.json`, conferir tempo).
5. Céu: `sky_rig.gd` (neblina de distância e cor por hora) para esconder a borda do relevo distante.
6. Quando a PR 163 (água) entrar: o `Ocean` dela cobre a fatia de PA; ligar `hole` do
   `water_world.gdshader` no mar do `CostaVerde` com o retângulo do mar dela (hoje o
   `setup` apaga o nó "mar" da fatia, que lá não existe mais).
7. Atualizar `docs/ARQUITETURA.md`, `docs/ESTILO.md`, `docs/CONTEUDO.md` e marcar no
   `docs/gdd/PROGRESSO.md` (vem da PR 161) os itens do Marco 1 "Mundo e streaming".
8. Juntar a branch da PR 159 (`hc4tir`) e, se já entrou, a `main`; rodar `--tool=check`.
9. Exportar para Windows (o `export_presets.cfg` não vai para o git; o filtro de arquivos
   precisa incluir `*.json,*.dat`) e entregar na pasta da dona
   `C:\Users\fraga\Downloads\CidadesVivas-teste\`.

### Cuidados

- Não mexer em `vehicle.gd`, `player.gd`, `action_gate.gd`, `sim_world.gd`, física e capítulos
  de Segurança/Interiores/Física do GDD: são da outra frente.
- Visual 100% próprio, nada de mapa ou nome copiado. Nomes de lugar sérios e críveis.
- Não commitar `.godot/`, `*.import`, `build/`.
