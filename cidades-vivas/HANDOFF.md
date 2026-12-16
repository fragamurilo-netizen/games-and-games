# Passagem de trabalho — Cidades Vivas

## Física da água

**Prompt para o próximo agente:** continue a física da água do Cidades Vivas no branch
`claude/project-thread-7ydhyn` (PR aberta em cima da #163, que está em cima da #161). Leia `AGENTS.md`, `docs/gdd/12` (12.5)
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

### Feito depois (branch `claude/project-thread-7ydhyn`, PR em cima da #163)
- Clima: `scripts/world/weather.gd` (`Weather`, `data/weather.json`). Sol/nublado/chuva/temporal
  trocando a cada 3–8 h de jogo, ressaca como evento raro (swell de longe, 12–36 h). O vento
  escolhe a condição do mar e chama `Ocean.blend_to` (90 s). A transição guarda a fase das ondas
  (`swell_off`, também no shader), então nada salta. Chuva liga `cv_wet` (chão e roupa).
- `scripts/world/beach_safety.gd` (`BeachSafety`): bandeira em cada posto (`Ocean.flag()`,
  tabela `bandeiras` em `water.json`) e vermelha na boca de cada retorno; balançam com o vento.
  Salva-vidas de plantão (emprego `salva_vidas` em `vigiar_praia`) corre, nada e reboca quem se
  afoga (jogador via `Swimmer.tow_to`, morador via `Person.swim`). Afogado com salva-vidas por
  perto acorda na areia (`revive_player`, chamado em `game_root.on_player_down`).
- `scripts/actors/npc_water.gd` (`NpcWater`, chamado no `npc_body.gd`): moradores entram andando,
  ficam no raso, fogem da onda grande, o retorno leva; quem sabe nada de lado, quem não sabe
  cansa e se afoga; bandeira vermelha tira todo mundo e impede de entrar (`sim_world._find_target`).
- `Swimmer`: roupa molhada até a altura que a água chegou (`soak`/`soak_h`, instance uniforms
  no `character.gdshader`), seca (mais rápido no sol, nunca na chuva), pistola molhada falha,
  celular no bolso vira `celular_molhado`. Fôlego numa barra azul embaixo da vida na HUD; o
  clima aparece ao lado da data.
- `water_test` cobre tudo isso; fotos do posto com bandeira e de um banhista molhado.

### O que falta (em ordem)
1. Conferir o visual numa GPU de verdade (só foi visto no lavapipe). Ajustar se preciso: brilho do
   sol nas ondas (`ROUGHNESS`), espuma na arrebentação, cor rasa/funda, escurecido da roupa
   molhada (`character.gdshader`, `soak`), pano da bandeira (hoje uma caixa fina; dá para fazer
   malha com ondulação no vértice).
2. A borda do relevo (z = 200 em Porto Aurora) aparece como faixa mais escura no mar. Some quando
   o mapa novo (frente do mapa, branch `claude/project-thread-tyqlwi`) cobrir o mar com relevo;
   se não sumir, ver GI/SDFGI no `SkyRig`.
3. Visual do clima: gotas de chuva, anéis da chuva na água (cap. 22.4), céu nublado e neblina no
   `SkyRig`. Avisar mudança de tempo na TV/rádio quando existirem. Ressaca invadindo o calçadão
   e quiosques fechando (cap. 12.4).
4. Moradores: hoje quem se afoga sem salva-vidas é jogado para o raso depois de 30 s (ninguém
   morre afogado). Decidir com a dona se adulto pode morrer afogado (crianças e adolescentes não).
   Moradores ainda não molham a roupa (só o jogador).
5. Rios, lagos e piscinas: a frente do mapa já cria rios e lagos (`costa_verde.gd`, uniform
   `still` no `water.gdshader`). Falta separar do `Ocean` uma interface comum (altura, fundo,
   corrente) para o `Swimmer`, o `Floater` e o `NpcWater` funcionarem em qualquer água;
   embaixo d'água; surf usando a mesma onda (cap. 15).

### Cuidado
- Outras tarefas mexem em física geral, mapa e gráficos: mantenha as mudanças em `player.gd`,
  `vehicle.gd`, `npc_body.gd`, `sim_world.gd`, `hud.gd`, `game_root.gd` e `city_builder.gd`
  pequenas (são só ganchos).
- A área do mar vem de `relevo.mar_area` na cidade (opcional) ou de `water_z`; o mapa novo pode
  passar `mar_area` para cobrir o litoral todo.
