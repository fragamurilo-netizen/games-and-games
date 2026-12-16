# HANDOFF · Cidades Vivas

Prompt para o próximo agente. Leia tudo antes de começar. Responda à Marcia sempre em
português do Brasil.

## Contexto

- Repositório `fragamurilo-netizen/games-and-games`, jogo em `cidades-vivas/` (Godot 4.7.2,
  GDScript, Jolt). GDD em `docs/gdd/` (README = índice; `PROGRESSO.md` = checklist por marco).
- Cadeia de PRs (nenhuma mergeada): #157 (base jogável) ← #158 ← #159 (GDD) ← **#161**
  (branch `claude/project-thread-3cxhgm`, trabalho deste thread). Não faça merge sem a Marcia pedir.
- Antes de entregar, rode: `tools/ci_run.sh` com `check`, `sim_test --horas=24`, `play_test`,
  `physics_test` (veja `.github/workflows/verificar-cidades-vivas.yml`). Fotos: `xvfb-run`
  com `mesa-vulkan-drivers` (`tools/ragdoll_shots.gd`, `tools/interact_shots.gd`).
- **Regra fixa:** sempre que entregar algo, marque no `docs/gdd/PROGRESSO.md` e republique a
  página do GDD (artifact `9327f8f9-e134-46f4-a708-89126b4fdc3e`; fonte em `index.html` +
  `index.json` + `gdd/*.md`, marked via cdn.jsdelivr).
- Entregar exe Windows: export preset "Windows" (embed_pck), zip, partes de 20 MB, copiar
  para `C:\Users\fraga\Downloads\CidadesVivas-teste\vN\` (última entregue: v3; próxima v4). Página do GDD: última versão 1797425496-b230.

## Regras que não mudam (ActionGate, cap. 7.5)

- Crianças (≤12) intocáveis. Adolescentes (13–17) podem brigar, mas só desmaiam (nunca morrem,
  nunca são mutilados); arma, fogo, explosão, veículo e arremesso não os atingem.
- Romance, sedução, nudez, intimidade e lugares adultos: só adultos. Romance juvenil inocente
  só entre NPCs adolescentes, diferença máx. 2 anos, nunca com adulto nem com o jogador.
- Arte original sempre (nada copiado de outros jogos).

## 1. Física (feito na #161, falta o resto)

Feito: Jolt, `PhysProp` (objetos soltos congelados até levar impacto), carro empurra objetos
e toma dano por velocidade, balanço da carroceria, esbarrão faz cambalear, ragdoll básico
(`scripts/actors/ragdoll.gd`, 12 ossos físicos, até 14 ao mesmo tempo), soco empurra objetos,
pegar (E) / largar (E) / arremessar (clique) até 30 kg, objeto arremessado machuca e derruba
adulto e passa reto por criança. Testes em `tools/physics_test.gd`.

Falta (em ordem):
1. Ragdoll ativo: blend do ragdoll de volta para a animação de levantar (hoje o corpo
   "teleporta" para a pose em pé depois de ~2,2 s). Animação de levantar de bruços/de costas
   (`Ragdoll.face_up()` já diz qual).
2. Pessoas empurradas pelo carro em baixa velocidade (hoje só atropelamento acima do limite).
3. Veículo com suspensão e pneus de verdade (`VehicleBody3D` ou raycast próprio).
4. Quebráveis: vidro, cerca, hidrante que esguicha.
5. Areia, lama e água alterando andar e dirigir.
6. Deformação de lataria por região e peças que soltam.
7. Colisão em tudo, com o `check` percorrendo cada andar.

## 2. Retratos de diálogo (cap. 20.2 + docs/ESTILO.md)

A Marcia quer: ao falar com personagens da história, aparece **retrato + fala**. Ela perguntou
**qual estilo gráfico usar para gerar os retratos** e ainda não recebeu resposta. Proposta a
enviar e registrar no GDD:
- Busto semi-realista pintado, vista 3/4, luz quente, fundo da cidade desfocado.
- Expressões por personagem: neutra, feliz, brava, triste (mínimo).
- Moldura na paleta da UI (coral, teal, painel escuro); 512×512 PNG; nome do arquivo
  `retratos/<id_personagem>_<expressao>.png`.
Tarefas: escrever subseção "Retrato e caixa de fala" no cap. 20.2 (`docs/gdd/20-interacao.md`)
e a seção de retratos em `docs/ESTILO.md`; depois implementar a caixa de fala (UI) que lê o
retrato pelo id do personagem com fallback para silhueta. Moradores comuns sem retrato.

## 3. Elenco e catálogo "Maré Alta"

Feito: os anexos da Marcia viraram `docs/gdd/historia/mare-alta-elenco.md` (do .docx) e
`docs/gdd/historia/mare-alta-campanha.md` (do .html); notas no topo dos caps. 11 e 30
apontam para eles (o material ampliado prevalece); README atualizado.
Falta:
1. (Feito) Arquivos no `index.json` da página do GDD, grupo "História", e página republicada.
2. Unificar caps. 11 e 30 com o material ampliado (nomes, idades, papéis; resolver conflitos
   a favor do material da Marcia, conferindo as regras de idade acima).
3. Atualizar o corpo da PR #161 (ragdoll, pegar/arremessar, soco em objetos, novos objetos
   soltos, docs Maré Alta).
4. Gerar o exe v4 e avisar a Marcia dos controles novos: E pega/larga, clique arremessa,
   soco empurra objetos.

<!-- As tarefas de mapa e de água acrescentam as seções delas abaixo. -->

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
