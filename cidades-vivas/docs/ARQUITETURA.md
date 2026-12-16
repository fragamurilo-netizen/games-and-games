# Arquitetura

Tudo é montado em tempo de execução a partir de `data/`. A partida (`scripts/game_root.gd`)
liga os sistemas abaixo; cada um pode rodar sozinho numa ferramenta de `tools/`.

```
DB (data/*.json) ──► CityBuilder ──► Result: terreno, ruas, prédios, objetos, ônibus, vagas
                         │                └─► WorldIndex: objetos com vagas de uso, prédios, pontos
                         ├─► RoadNet ──► Traffic (carros, táxis, viaturas, ônibus)
                         └─► Nav (caminhos a pé) ──► SimWorld (moradores) ──► NpcManager (corpos)
Player ◄──► CrimeSystem (testemunhas, estrelas, Cop)          Hud (minimapa, dossiê, avisos)
```

## Autoloads

| Nome | Arquivo | Papel |
|---|---|---|
| `DB` | `scripts/autoload/db.gd` | Lê todos os JSON; `cfg("a.b")` lê `config.json` |
| `Clock` | `scripts/autoload/clock.gd` | Tempo de jogo (1 s real = 1 min), `boost` para dormir |
| `Bus` | `scripts/autoload/bus.gd` | Sinais globais (aviso, barulho, crime, dinheiro) |
| `Game` | `scripts/autoload/game.gd` | Dinheiro e estrelas da partida |

## Mundo

- `world/plan.gd` lê a planta em texto (1 caractere = 1 m) de `data/buildings/*.json`.
- `world/building_builder.gd` levanta paredes finas, pisos por cômodo, portas de verdade
  (`door.gd`, abrem sozinhas para quem tem a chave), janelas, escadas, telhado, letreiro,
  toldo e os móveis (`object_builder.gd`, receitas em `data/objects.json`).
- `city/city_builder.gd` monta a cidade de `data/cities/*.json`: relevo (`terrain.gd`), mar,
  avenidas com canteiro, faixas, semáforos, PARE, placas, calçadas, praças, quadras, postes,
  árvores, pontos de ônibus, vagas e todos os prédios dos lotes.
- Rua por cima disso, tudo regrado por `data/rua.json`:
  `city/road_surface.gd` (`RoadSurface`, malha do asfalto com coordenadas da própria rua para o
  shader `rua.gdshader`: trilha de pneu, sarjeta, remendos, trincas, poças; tinta gasta pela
  idade da rua), `city/street_dressing.gd` (`StreetDressing`: calçada por lote, meio-fio,
  rampas com colisão inclinada, piso tátil, bocas de lobo, golas, folhas e capim),
  `city/road_marking.gd` (`RoadMarking`: PARE, setas, vagas, área de ônibus, lombada da escola,
  nariz dos canteiros) e `city/street_props.gd` (`StreetProps`: fiação entre os postes, ramais,
  padrão de energia, lixeiras, orelhão, banca, frades, placas e caçamba) e
  `city/backyard_fill.gd` (`BackyardFill`: o miolo de cada quarteirão é repartido entre os
  prédios e vira quintal, com muro de divisa, piso, edícula, árvore, varal e tanque; muros e
  edículas entram como sólidos na `Nav` por `Result.nav_blocks`).
- Água (cap. 12.5/22.4): `world/ocean.gd` (`Ocean`, mar com ondas que refratam e quebram, maré,
  retornos, empuxo `floater.gd`, lancha e carro na água; `blend_to` troca o mar aos poucos),
  `actors/swimmer.gd` (nado, fôlego, afogamento, roupa e pistola molhadas, reboque),
  `actors/npc_water.gd` (moradores no mar) e `world/beach_safety.gd` (bandeiras e salva-vidas).
  Parâmetros em `data/water.json`; teste `tools/water_test.gd`.
- Clima: `world/weather.gd` (`Weather`, `data/weather.json`): sol, nublado, chuva, temporal e
  ressaca; o vento decide o mar e a chuva liga `cv_wet`.
- Shaders: `surface` (padrões procedurais: tijolo, azulejo, pedra portuguesa, ladrilho
  hidráulico, intertravado, piso tátil, granito, madeira…, com recorte de parede e raio-x perto
  do jogador), `rua` (asfalto e tinta de faixa), `glass`, `water`, `terrain`, `foliage` (copa,
  palmeira e capim),
  `character` e `outline` (contorno leve de "maquete").

## Gente

- `actors/human_builder.gd` gera o corpo com esqueleto de 19 ossos a partir de altura, idade,
  sexo, peso e músculo, com rosto, cabelo, barba, roupa, chapéu e calçado.
  `human_animator.gd` faz as poses (andar, correr, sentar, deitar, trabalhar, mirar, binóculo…).
- `sim/sim_world.gd` + `sim/person.gd`: moradores gerados das moradias (casais, filhos, idosos,
  solteiros), empregos das vagas dos prédios, escola, amizades, necessidades
  (`needs.json`), traços (`traits.json`), escolha de atividade por utilidade
  (`activities.json`), turnos (`jobs.json`), ônibus para quem trabalha fora, conversa,
  namoro do casal, medo, fuga, ferimento e luto. Roda para todo mundo, perto ou longe.
- `sim/nav.gd`: grade de 1 m da cidade (térreo dos prédios incluso) + grades dos andares de
  cima ligadas pelas escadas. Rua custa caro; faixa de pedestre é barata.
- `actors/npc_manager.gd` dá corpo (`npc_body.gd`) a quem está a ~60 m da câmera.

## Regras por idade (`ActionGate`)

- `core/action_gate.gd`: ponto único que decide se uma ação (catálogo em `data/actions.json`)
  pode acontecer entre ator e alvo. Criança (até 12) só recebe ações sociais; adolescente
  (13 a 17) briga sem morte e cai nocauteado (`SimWorld.knock_out`), não é atingido por arma,
  fogo, explosão nem veículo, e só namora outro adolescente; sedução, sexo, nudez e lugar
  adulto são só entre adultos. `SimWorld.hurt/kill`, os ataques do jogador e a intimidade
  do casal passam por ele. O `check` testa todas as ações com todas as idades de 0 a 17.

## Armas, ferimentos e gore (`scripts/combat/`)

- Catálogo em `data/weapons.json`: 120 armas inventadas (brancas, contundentes, revólveres,
  pistolas, espingardas, submetralhadoras, fuzis, pesadas, artesanais, não letais, arremesso e
  explosivos), calibres, tipos de munição, acessórios, `resistencia` dos materiais, regiões do
  corpo e o menu `violencia` (contida, realista, brutal; `config.json` → `violencia`).
- `weapon.gd` (`Weapon`): estado da arma na mão (carregador, modo semi/auto/rajada/bomba/
  ferrolho, trava, desgaste, recuo acumulado, recarga, nº de série).
- `ballistics.gd` (`Ballistics`): tiro (dispersão, projéteis da espingarda, queda com a
  distância, penetração por material, quem está atrás também leva), golpe corpo a corpo pelo
  osso que a lâmina alcança e explosão com obstáculo e membros arrancados.
- `wounds.gd` (`Wounds`): acerto pelo esqueleto (cápsula por osso), 14 regiões, ferimento,
  sangramento, manca/erra a mira/desmaia, ferido grave que cai e sangra (`SimWorld.wound_down`),
  integridade de 13 pontos de corte. Tudo passa pelo `ActionGate`: ações `tiro`, `golpe_arma`,
  `explosao`, `desmembrar` e `sangue_persistente` nunca atingem criança nem adolescente.
- `dismember.gd` (`Dismember`): corta a malha com pele (corpo e roupa), passa o peso para o osso
  pai, fecha o toco com tampa (pele, carne, gordura, osso, medula) e solta a parte como
  `RigidBody3D` posada como estava. O membro perdido fica gravado na `Person` e volta cortado
  quando o corpo é refeito.
- `gore_fx.gd` (`GoreFx`, nó `game.gore`): gotas com física que viram decalques (respingo,
  escorrido na parede, poça que cresce, rastro), sangue que seca com as horas, furo de bala por
  material, faísca, poeira, cápsulas no chão, jato do toco, explosão, fumaça. Os corpos ficam na
  camada de desenho 11 (`HumanBuilder.BODY_LAYER`): o sangue do chão não pinta quem está de pé,
  e o ferimento preso ao osso só pinta o corpo.
- `held_weapon.gd`, `weapon_mesh.gd`: arma na mão (cano para onde mira, clarão, luz) e modelos
  procedurais de todas as armas. `thrown.gd` e `fire_area.gd`: arremesso com pavio e fogo no chão.
- Animação (`HumanAnimator`): `hold`/`aiming`/`aim_pitch` por empunhadura e as ações `disparo`,
  `bombear`, `ferrolho`, `recarregar`, `destravar`, `corte`, `estocada`, `golpe_duplo`,
  `arremessar`, `reacao_*`; poses `agonia`, `rastejar` e `choque`; `limp` manca.
- Jogador: 1 a 9 e Tab trocam a arma, botão esquerdo atira (segurar no automático), direito
  mira com calma, X recarrega/destrava, V troca o modo de tiro. O policial usa a mesma balística.

## Física

- Motor: **Jolt** (`project.godot`). Camadas: 1 mundo, 2 atores, 3 veículos, 4 portas,
  5 água, 6 trânsito, 7 objetos soltos.
- `data/objects.json` → `"fisica": {"tipo": "fixo|medio|leve", "massa": kg}`. Objetos soltos
  sem vaga de uso viram `world/phys_prop.gd` (RigidBody congelado até alguém bater:
  aí voa, tomba e rola). O chão do carro e a navegação não enxergam a camada 7.
- `Vehicle`: massa em `data/vehicles.json`. Caixa de colisão começa no vão livre (~85% do raio
  da roda): meio-fio, lombada e rampa ficam com as rodas, não contam como batida. A altura vem
  da média do chão sob as rodas (`Chassis.sample`) e a caixa inclina com ele; sem chão embaixo
  cai com gravidade. Batida (`_resolve_hits`): só contato com normal deitada, uma vez por objeto
  no quadro, velocidade pela troca de momento (muro não se mexe, carro leve perde mais, pessoa
  quase nada), giro se bateu fora do centro. Dano = 0,24 × (Δv − 1,5)² × fragilidade da classe.
  Carro estacionado ou do trânsito que leva batida (`knock`) sai deslizando; o do trânsito vira
  destroço (`Traffic.wreck`, some longe da câmera depois de 90 s). Fumaça no motor abaixo de 45%.
- Jogador a pé empurra objetos soltos e não atravessa gente (esbarrão faz cambalear).
- `tools/physics_test.gd` (CI) confere tudo isso num pátio de teste; `tools/drive_test.gd` (CI)
  dirige no pátio (meio-fio, rampa, beirada, raspada, batidas), na fatia e em vias de Costa Verde
  com ponte e túnel.

## Veículos

- `vehicles/vehicle_builder.gd`: carroceria por seções (planta arredondada, perfil lateral,
  cabine com caída, caixas de roda recortadas), ônibus, moto, bicicleta, skate e lancha.
- `traffic/road_net.gd`: faixas e conversões, conflitos, semáforos com onda verde, PARE,
  troca de faixa e A*. `traffic/traffic.gd`: modelo de motorista (IDM), ônibus nas linhas,
  táxis atendendo chamado; o sensor à frente (`_probe`) é uma caixa da largura do carro
  arrastada pelo caminho, nas curvas também. `vehicles/vehicle.gd`: física de arcade do jogador.

## Jogador, crime e interface

- `actors/player.gd`: a pé, dirigindo, no táxi, usando móvel, dormindo. Interações por
  proximidade (pessoa, porta, móvel, gaveta, balcão).
- `sim/crime.gd` + `actors/cop.gd`: crimes de `crimes.json`, testemunhas no raio, estrelas,
  viatura com sirene, policiais que perseguem pelo `Nav`, prendem ou atiram.
- `ui/hud.gd`: minimapa com GPS, bússola, vida/fôlego, relógio, dinheiro, estrelas, avisos, ações, dossiê, táxi, pausa. `ui/speedometer.gd` (velocímetro), `ui/weapon_wheel.gd` (roda de armas, Tab), `ui/title_screen.gd` (abertura e opções).

## Testes (`tools/`)

| Ferramenta | O que confere |
|---|---|
| `check` | scripts, dados, `ActionGate` por idade, cidade, trânsito por 3 min, moradores por 3 h (CI) |
| `sim_test --horas=N` | agenda da cidade hora a hora, custo dos caminhos (CI) |
| `play_test [--out=]` | partida inteira; com `--out` salva fotos (CI roda sem tela) |
| `combat_test` | catálogo, gatilho, tiro por osso, menores protegidos, desmembramento, penetração, explosão, hemorragia (CI) |
| `combat_shots [--out=]` | fotos das armas, da mira, do tiro, do braço arrancado, do facão e da granada |
| `physics_test` | Jolt, física de todos os objetos, carro x lixeira, vaso e muro, moto x muro, freada (CI) |
| `drive_test [--so=patio\|fatia\|costa]` | meio-fio, rampa, beirada, raspada, batida em carro; fatia e vias de Costa Verde sem bater (CI) |
| `interact_shots [--out=]` | fotos antes e depois de sentar e deitar; falha se o recorte do prédio sumir |
| `preview_*` | fotos de prédios, cidade, pessoas, veículos e trânsito |
