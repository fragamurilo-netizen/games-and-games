# Passagem de trabalho — Cidades Vivas

## Física da água

**Prompt para o próximo agente:** continue a física da água do Cidades Vivas no branch
`claude/project-thread-nni5sv` (PR aberta em cima da #161). Leia `AGENTS.md`, `docs/gdd/12` (12.5)
e `docs/gdd/22` (22.4). Rode `bash tools/setup_godot.sh` e depois
`godot --headless --path . -- --tool=water_test` (tem de terminar com "água: tudo certo").

### O que já existe
- `scripts/world/ocean.gd` (`Ocean`, acesso por `Ocean.current`): mar inteiro. Na montagem calcula a
  profundidade e o **tempo de viagem da onda até a praia** (Dijkstra pela celeridade real) numa grade
  de 4 m; a fase do swell vem desse tempo, então a onda refrata, encurta e empina sozinha. Quebra
  quando altura > 0,78 × profundidade. Espraiamento, ondulação de vento (Gerstner), maré pelo
  `Clock`, correntes de retorno. API: `height_at`, `water_depth_at`, `normal_at`, `current_at`,
  `velocity_at`, `rip_mask`, `splash`, `add_wake`, `boat_step`, `car_step`, `set_condition`.
  Malha única que segue a câmera (1 m no centro, 8 m longe) e piso do mar além do relevo.
- `assets/shaders/water.gdshader`: a MESMA função de onda (mudou uma, mude a outra). Fase passada
  como (cos, sin) para não dar linha no salto de 2π; bilinear à mão no mapa do fundo.
- `scripts/world/floater.gd` (`Floater`): empuxo por pontos; o `Ocean` põe sozinho em todo
  `RigidBody3D` que entra na água. Densidade por meta `tipo_fisico` (tabela em `data/water.json`)
  ou `densidade`. Usa a gravidade do projeto (19,6), senão nada boia.
- `scripts/actors/swimmer.gd` (`Swimmer`): seco / andando na água / nadando, fôlego, afogamento,
  aviso de retorno. Ligado em `player.gd` (`_foot` e `_swim_frame`) e em `npc_body.gd` (pose
  "nadando" boia).
- `vehicle.gd`: `_boat_move` usa `Ocean.boat_step`; carro do jogador usa `Ocean.car_step`.
- `city_builder.gd`: o mar antigo virou `r.ocean = Ocean.build(...)`.
- Parâmetros em `data/water.json` (condições, maré, retornos, nado, densidades).
- Testes: `tools/water_test.gd` (CI, passo novo no workflow) e trecho do mar em `play_test`.
  Fotos: `xvfb-run ... -- --tool=water_test --out=/tmp/agua` (com lavapipe:
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`).

### O que falta (em ordem)
1. Conferir o visual numa GPU de verdade (só foi visto no llvmpipe). Ajustar se preciso: brilho do
   sol nas ondas (`ROUGHNESS`), quantidade de espuma na arrebentação, cor rasa/funda.
2. A borda do relevo (z = 200 em Porto Aurora) aparece como faixa mais escura no mar. Some quando
   o mapa novo (outra tarefa) cobrir o mar com relevo; se não sumir, ver GI/SDFGI no `SkyRig`.
3. Ligar `Ocean.set_condition` ao clima (vento forte → agitado, ressaca do cap. 12.4) e mostrar a
   bandeira do salva-vidas; salva-vidas que resgata quem se afoga (hoje cai em "VOCÊ APAGOU"
   com `on_player_down("afogado")`; dá para tratar esse caso em `game_root.gd`).
4. NPCs na água: hoje só a pose "nadando" boia; falta andar no raso, sair correndo da onda, ser
   levado pelo retorno.
5. Fôlego na HUD (hoje são avisos com `toast`), roupa molhada, celular/pólvora estragando.
6. Rios, lagos e piscinas (reaproveitar `Ocean` com outra área e sem swell), embaixo d'água,
   surf usando a mesma onda (cap. 15).

### Cuidado
- Outras tarefas mexem em física geral, mapa e gráficos: mantenha as mudanças em `player.gd`,
  `vehicle.gd`, `npc_body.gd` e `city_builder.gd` pequenas (são só ganchos).
- A área do mar vem de `relevo.mar_area` na cidade (opcional) ou de `water_z`; o mapa novo pode
  passar `mar_area` para cobrir o litoral todo.
