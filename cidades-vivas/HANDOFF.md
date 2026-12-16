# Passagem de trabalho — Cidades Vivas

## Física da água

**Prompt para o próximo agente:** continue a física da água do Cidades Vivas no branch
`claude/project-thread-5oxlcx` (PR aberta em cima da #164, que está em cima da #163 e da #161). Leia `AGENTS.md`, `docs/gdd/12` (12.5)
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

### Feito depois (branch `claude/project-thread-5oxlcx`, PR em cima da #164)
- Visual da água (`water.gdshader`): a água agora é opaca e o fundo entra só pela refração, com
  absorção por canal (`absorb`, o vermelho some primeiro) e turvação (`turbidity`). Isso acabou
  com a **faixa escura na borda do relevo** (o fundo aparecia duas vezes, pela refração e pela
  transparência). Brilho do sol com aspereza de Cox-Munk pelo vento (sem manchas estouradas),
  `SPECULAR` 0,36 (F0 da água). Conferido só no lavapipe.
- Anéis de chuva na água (uniform `rain`, vem do `WeatherFx`) e modo `still` (lago, piscina, rio:
  sem swell nem mapa de fundo, `flow` arrasta as ondinhas). O `costa_verde.gd` da frente do mapa
  já passa `still = 1.0`: esse uniform agora existe.
- `scripts/world/weather_fx.gd` (`WeatherFx`, ligado no `game_root`): roda depois do `SkyRig` e
  fecha o céu (sol mais fraco, céu cinza, menos saturação), neblina na chuva, gotas em volta da
  câmera (GPUParticles). Quantidades em `data/weather.json`, campo `visual`.
- Bandeira com pano de verdade (`flag.gdshader`, plano subdividido que ondula pelo vento).
- `scripts/world/water.gd` (`Water`): porta única para toda água (`Water.at(x, z)` devolve o
  `Ocean` ou um `WaterBody`); `Swimmer` e `Floater` usam essa porta. `Ocean.bed_at` e
  `Ocean.splash_fx` novos.
- `scripts/world/water_body.gd` (`WaterBody`): piscina (lado raso e fundo), lago (contorno, fundo
  pela margem ou pelo relevo via `bed_fn`) e rio (linha do centro `[x, z, nível, largura]`, calha
  e correnteza mais forte no meio). Mesma interface do mar; registra sozinho em `Water`.
- Mergulho (`Swimmer.DIVE`, segurando "agachar" no fundo): desce até 2,6 m ou perto do fundo, gasta
  o ar (apneia de 40 s, barra mais clara na HUD), bolhas na superfície; sem ar sobe à força.
- Moradores: roupa molhada na água e na chuva, secando (`NpcWater.wet_clothes`, meta "molhado"
  na Person). Afogamento: decisão da dona — **adulto sem resgate a tempo morre afogado**;
  criança e adolescente a onda joga para o raso (`npc.afogar_s` em `water.json`).
- `water_test` cobre tudo isso (piscina, lago, rio, mergulho, afogamento, roupa do morador, céu).

### O que falta (em ordem)
1. Conferir numa GPU de verdade: cor rasa/funda (`absorb`, `turbidity`), brilho do sol, anéis de
   chuva, gotas, céu fechado, pano da bandeira, roupa molhada. Não houve tempo de tirar fotos do
   que entrou nesta PR (rode `water_test --out=...` com lavapipe e acrescente fotos de chuva).
2. Ligar os rios e lagos do mapa novo (`costa_verde.gd`, frente do mapa) ao `WaterBody.river` /
   `WaterBody.lake` para nadar, boiar e a correnteza funcionarem lá; o `flow` do shader hoje é um
   só por material (rio que faz curva precisaria da direção por vértice).
3. Ressaca invadindo o calçadão e quiosques fechando (cap. 12.4); aviso do tempo na TV/rádio.
4. Corpo de afogado: hoje vai ao fundo deitado; boiar depois de um tempo, achado na areia, notícia.
5. Surf usando a mesma onda (cap. 15): prancha, remar, pegar a onda na zona de quebra
   (`eval_wave` já dá fase, quebra e inclinação). Mergulho com equipamento, naufrágio, peixes.
6. Piscinas nos prédios (clube, hotel, casa rica) com `WaterBody.pool` e azulejo no fundo.

### Cuidado
- Outras tarefas mexem em física geral, mapa e gráficos: mantenha as mudanças em `player.gd`,
  `vehicle.gd`, `npc_body.gd`, `sim_world.gd`, `hud.gd`, `game_root.gd` e `city_builder.gd`
  pequenas (são só ganchos).
- A área do mar vem de `relevo.mar_area` na cidade (opcional) ou de `water_z`; o mapa novo pode
  passar `mar_area` para cobrir o litoral todo.
