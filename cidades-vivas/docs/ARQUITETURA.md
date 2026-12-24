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
- No mapa gerado, `world/costa_verde/world_cell.gd` completa a rua: faixa de pedestre
  antes da esquina, calçada por lote e meio-fio no `road.gdshader`, banco, lixeira e placa,
  viela com poste e fio, e um acabamento na fachada (degrau, vaso, ar-condicionado, varal).
- Voz dos moradores: `world/voices.gd` (`Voices`, `game.voices`). `Person.say()` vira áudio na boca de
  quem fala. São 15 vozes gravadas (`assets/vozes/`, `data/life/vozes.json`); cada pessoa tem sempre a
  mesma voz e o mesmo tom, pela idade, pelo sexo e pelo id. Texto sem gravação sai em simlish. A abertura
  da boca vem do som (`HumanAnimator.mouth`). Quem está em "conversar" puxa assunto baixinho entre as
  falas. Nada aparece sobre a cabeça; a legenda no pé da tela é opção, desligada de fábrica.
- Som de buzina, freada e batida: `world/city_audio.gd` (`CityAudio`), ouvindo `Bus.noise`.
- Rua da fatia feita à mão, tudo regrado por `data/rua.json`:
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
  `motion_clips.gd` lê os movimentos gravados; `data/movimentos.json` diz que clipe cada pose, passo
  e gesto usa.
- `sim/sim_world.gd` + `sim/person.gd`: moradores gerados das moradias (casais, filhos, idosos,
  solteiros), empregos das vagas dos prédios, escola, amizades, necessidades
  (`needs.json`), traços (`traits.json`), escolha de atividade por utilidade
  (`activities.json`), turnos (`jobs.json`), ônibus para quem trabalha fora, conversa,
  namoro do casal, medo, fuga, ferimento e luto. Roda para todo mundo, perto ou longe.
- `sim/nav.gd`: grade de 1 m da cidade (térreo dos prédios incluso) + grades dos andares de
  cima ligadas pelas escadas. Rua custa caro; faixa de pedestre é barata.
- `actors/npc_manager.gd` dá corpo (`npc_body.gd`) a quem está a ~60 m da câmera.

## Vida interior dos moradores (`scripts/life/`)

- `life/life_system.gd` (`LifeSystem`, `game.life`) fica por cima da rotina (SimWorld na fatia,
  RegionSim no mapa gerado) e vale para os dois. Dados em `data/life/vida.json`.
- **Perceber:** `life.stimulus(tipo, pos, {radius, by_player, victim})`. Chegam aqui o
  `SimWorld.scare` (tiro, assalto, arrombamento, barulho), o `SimWorld.hurt` (agressão), a morte
  de alguém (`person_died`) e o `Bus.noise` (buzina, batida). Cada pessoa no alcance ouve e/ou
  vê (visão para a frente, sono e parede reduzem), do mais perto para o mais longe.
- **Multidão:** `life/crowd.gd` (`Crowd`, em `life.crowd`, rodado a cada quadro só para quem
  tem corpo na tela). Desvio pela direita de quem vem de frente (`Person.dodge` vira o ombro no
  `HumanAnimator`), contorno de parado e caído, ceder a vez ao cruzar (só vê quem está no campo
  de visão: quem vem pelo lado pega de surpresa), fila atrás de quem parou, separação de quem se
  encosta, desvio limitado à linha da rota (`_keep_on_route`) e o jogador a pé como obstáculo.
  `Person.pace` (0..1) freia o passo em `SimWorld._walk` e `RegionSim._step`. Encontrão: os dois
  perdem o passo (`Person.bump`, `bump_side`, `bump_hard`; o `NpcBody` toca "esbarrao" de ombro
  ou "cambalear") e falam pelo jeito (desculpa, "tudo bem" ou reclamação). Teste: `crowd_test`
  (a parte de lógica roda sem o jogo a 60 quadros por segundo; `--so-logica` roda só ela).
- **Sentir e lembrar:** `life/mind.gd` (`Mind`, em `Person.mind`, criada só quando precisa):
  jeito em seis eixos (fixo por pessoa, puxado pelos traços), emoções com meia-vida, memória com
  peso (o que marcou fica), opinião sobre conhecidos e sobre o jogador.
- **Reagir:** a resposta é sorteada pelos pesos de `estimulos.*.respostas`, multiplicados pelo
  jeito: fugir, abaixar, olhar, filmar, chegar perto, ligar para a polícia ou para o socorro,
  socorrer, mandar parar, proteger a criança da casa, correr para um adulto. Cada resposta tem
  prioridade e teto por acontecimento. Quem liga para a polícia depois de ver o jogador chama
  `CrimeSystem.reported`. A reação usa os estados que já existiam (`flee`, `ACT` com pose) e o
  gancho `SimWorld.apply_then` (andar até um ponto e ficar lá numa pose).
- **Regras de idade:** criança só usa as respostas de `LifeSystem.CHILD_OK` (nunca se aproxima
  do perigo); resposta `so_adulto` nunca sai para menor de 18. Aqui ninguém fere ninguém: dano
  continua só em `SimWorld.hurt`, pelo `ActionGate`.
- **Conviver:** vizinhos e colegas que se cruzam na rua se cumprimentam ou param para conversar;
  na conversa cada um conta o que mais marcou e o outro passa a saber de ouvir falar (a opinião
  sobre o jogador corre de boca em boca). Com fama ruim, as pessoas evitam o jogador.
- **Dia a dia:** acontecimentos sorteados por pessoa e por dia (`eventos`), com sorteio fixo.
  `LifeSystem.extend_plan` acrescenta à agenda do `RegionSim._plan` a missa de domingo, a
  caminhada cedo, a saída à noite e o futebol, conforme o jeito de cada um (`agenda`).
- A ficha da pessoa ganhou "Sente", "Pensa em" e "De você" (`LifeSystem.dossier`).
- Teste: `tools/life_test.gd` (CI).
- **Rotina do mapa gerado:** `life/routine.gd` (`Routine`, em `RegionSim.routine`) monta a agenda
  que o `RegionSim._plan` devolve, com dados em `data/life/rotina.json`. Cada morador tem o seu
  dia: turno da escola, emprego com entrada e horas, plantão noturno (12x36, 6x1), ambulante com
  paradas e pregão, saídas curtas (padaria, almoço, mercado, praça, praia, bar, porta de casa,
  visita a parente) com janela, chance e quem pode ir, e o humor do dia vindo do evento de
  `vida.json` (`plano`: comemorar, espairecer, cansado, ficar em casa). A família anda junto:
  adulto livre leva e busca a criança na escola, casal e família saem juntos com o mesmo passo.
  `Routine.gait` dá a passada de cada um (pressa, lazer, noite, cansaço, idade).
- **Vida no lugar:** `life/place_life.gd` (`PlaceLife`, em `RegionSim.place_life`) cuida de quem
  chegou a um lugar aberto (`goal.act == "lugar"`): troca de postura de tempos em tempos, vira
  para o centro ou para a rua, dá uma volta e retorna, roda de caminhada, bola que corre no
  campo, pregão do ambulante. Só roda para quem tem corpo na tela.
- **Rua sem fantasmas:** quem só está de passagem longe da câmera não ganha corpo
  (`RegionSim._passing`, fração em `rotina.json: visivel_passando`); com chuva, quem está num
  lugar aberto volta para casa correndo e o plano da hora seguinte é refeito
  (`RegionSim._rain_check`). `Person.gait` e `Person.halt` levam a passada e a parada (carro na
  frente, vitrine) para a `Crowd`. Teste: `tools/rotina_test.gd` (CI).
- `life/home_life.gd` (`HomeLife`, `region.home_life`, dados em `data/life/casa.json`): no mapa
  gerado, quem está dentro de um prédio cujo interior foi montado (`InteriorStreamer.built`)
  ganha corpo e usa a mobília da própria unidade (cama fixa, mesa nas refeições, fogão, sofá,
  escrivaninha) ou o posto de funcionário; o banheiro esconde a pessoa. `goal.act = "dentro"`;
  o `RegionSim._tick` só cuida do fim do compromisso (`_leave_inside`, `stays_inside`). Caminho
  por grade da planta, escada e elevador (4+ andares). Teste `home_test`.

## Trânsito do mapa gerado (`scripts/traffic/flow/` + `region_traffic.gd`)

- `world/costa_verde/street_graph.gd`: além de ligar as pontas, agora calcula onde as ruas se
  cruzam (o gerador traça cada rua como uma linha solta) e onde uma ponta encosta em outra (T).
  Vértices a menos de 13 m de um cruzamento saem, para o trecho de chegada ficar reto.
- `traffic/flow/lane_net.gd` (`LaneNet`): faixas por sentido e hierarquia de cada classe de via,
  raio e linha de retenção de cada cruzamento e quem manda nele: semáforo (duas fases por eixo,
  onda verde), preferencial (a via menor tem PARE e espera brecha) ou livre (preferência de quem
  vem pela direita). `traffic/flow/signal_poles.gd` desenha os semáforos perto do jogador.
- `world/costa_verde/region_traffic.gd` (`RegionTraffic`): cada carro tem rota (A*), perfil de
  motorista (`data/traffic/fluxo.json`: calmo, normal, apressado, agressivo, idoso, aprendiz;
  a idade e os traços de quem dirige pesam), modelo IDM, curva suave dentro do cruzamento, troca
  de faixa (ultrapassar, virar, voltar para a direita), brecha para entrar e para virar à
  esquerda, não fecha o cruzamento, contorna carro parado pela contramão, buzina, abre para
  sirene, moto no corredor, mais devagar na chuva e na curva, vermelho tratado como PARE por
  parte dos motoristas de madrugada. A quantidade segue a hora (`por_hora`) e o tipo de veículo
  segue a via. O que o motorista enxerga é o que está no caminho dele (`_scan`): carro,
  destroço, jogador, pedestre. Todo carro leva gente (`VehicleCrew._staff`).
- Teste: `tools/traffic_test.gd` (CI).
- `flow/curb_parking.gd` (`CurbParking`, `region_traffic.parking`): carros parados no
  meio-fio perto do jogador, um por vaga fixa (sorteio pela chave da vaga, então o mesmo carro
  volta), lotação por hora e por classe de via (`fluxo.json`, "estacionados"). Rua de mão dupla
  tem vaga de um lado só (`LaneNet.parks`, `curb_off`) e a faixa desse lado anda mais perto do
  eixo. Entram como obstáculo fixo no `_scan` e na lista de veículos do jogo.
- `flow/commuters.gd` (`Commuters`, `region_traffic.commuters`): morador que vai de carro.
  `RegionSim._next` pergunta `try_drive` antes de mandar a pé: quem tem carro (sorte fixa pela
  pessoa, `fluxo.json` "carro_proprio") e vai a mais de 450 m anda até o carro dele parado na
  rua perto da porta, entra (`Person.ride`, motorista), sai pelo trânsito com o perfil de
  direção dele (`RegionTraffic._profile` lê o morador pelo `driver_id`), encosta perto do
  destino, desce e segue a pé; o carro fica estacionado lá (`game.loose_vehicles`) e é o mesmo
  na volta. Roubado pelo jogador, a pessoa lembra e passa a ir a pé. Quando o grafo em volta é
  remontado, cada viagem acha de novo o nó de destino. Teste: `tools/commute_test.gd` (CI).
- `flow/responders.gd` (`Responders`, `region_traffic.responders`): atende o sinal
  `LifeSystem.emergency_call`. Viatura ("policia") ou ambulância ("socorro") nasce a 240–420 m,
  vem pela rota com sirene (`RCar.duty`: acima do limite, passa o vermelho devagar depois de
  olhar, contorna fila pela contramão; os outros encostam), encosta perto do local (`RCar.halt`,
  vira obstáculo fixo e o trânsito contorna), a equipe desce (gente da `VehicleCrew`): PM
  conversa com quem ligou e os outros vigiam; socorrista corre até a vítima e se abaixa. Ferido
  espera no chão; leve levanta, grave vai para o hospital (`AWAY`), morto fica com óbito
  constatado. A equipe volta, embarca, a sirene desliga e o carro segue no trânsito comum.
  Chamados a menos de 90 m viram um só. Números em `fluxo.json`, "atendimento". Teste:
  `tools/responders_test.gd` (CI).

- `flow/road_service.gd` (`RoadService`, `region_traffic.service`): ônibus, táxis e entregas nas
  ruas geradas. Os pontos são os abrigos que a `WorldCell` montou. `RegionSim._next` pergunta
  `try_ride` a quem trabalha longe e não tem carro: ele anda até o abrigo, espera em fila e
  embarca (`riders`), ou chama um táxi. O `Player` fala com o serviço pela `_cab_desk`, com as mesmas
  funções do `Traffic` da área inicial. Teste: `tools/servicos_rua_test.gd` (CI).
- Encostar: `RegionTraffic.dock(carro, a, b, s, lateral, alerta)`; quando `RCar.docked` fica
  verdadeiro o carro parou; `undock` liga a seta, espera a brecha (`_rear_clear`) e volta à faixa.

## Direção

- `vehicles/powertrain.gd` (`Powertrain`, `Vehicle.power`): ficha mecânica do modelo
  (`data/mecanica.json`: classe, perfil, carroceria e modelo, nesta ordem), força do motor pela
  rotação, marchas, freio-motor. O `Speedometer` mostra a marcha e o giro dele.
- `vehicles/chassis.gd`: pneus com limite de aderência por eixo, transferência de peso, ABS e
  controle de estabilidade conforme a ficha. `skid_marks.gd` e `engine_audio.gd` leem o resultado.
- Teste: `tools/direcao_test.gd` (CI).

## Concessionárias (`scripts/play/car_*.gd`, `dealerships.gd`)

- `CarCatalog` junta o anúncio (`data/traffic/concessionarias.json`), a ficha da frota e as três fotos
  de `assets/catalogo/`. `CarOrders` cobra, financia e entrega; vive dentro do `Marketplace`, então a
  revenda e a partida salva já conhecem o carro comprado.
- `DealershipPlan` escolhe os terrenos a partir das avenidas do `WorldData`, que aplana o lote antes
  de o chão ser montado. `Dealership` é o prédio; `Dealerships` põe carros, vendedor e visitantes
  conforme a distância. `CarStore` é a mesma tela no celular e na mesa do vendedor.
- Teste: `tools/concessionaria_test.gd` (CI).

## Corrida (`scripts/play/race_day.gd`, `race_track.gd`)

- `RaceTrack` transforma a via fechada do autódromo em linha de corrida (menor curvatura) e em
  velocidade por ponto, respeitando asa, pneu e a elipse de atrito da freada.
- `RaceDay` é a prova. O adversário calcula a aceleração lateral que quer (curva da linha mais uma
  correção com amortecimento) e converte em volante; perto do jogador passa por `Vehicle.drive` no
  modo `RACE`, longe segue o traçado. Pilotos são `Person` da simulação.
- `ui/race_hud.gd` desenha luzes, tempos e classificação; `ui/race_window.gd`, inscrição e resultado.
- Teste: `tools/corrida_test.gd` (CI).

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
| `traffic_test [--out=]` | malha (faixas, cruzamentos, semáforos), pico sem carro encavalado nem sinal furado, carros estacionados (fora da faixa, longe da esquina, mesmo carro na mesma vaga), contorno de carro quebrado, buzina, madrugada (CI) |
| `commute_test` | morador anda até o carro, entra, dirige com o perfil dele, estaciona perto do destino e desce; de manhã gente sai de carro sozinha (CI) |
| `responders_test` | chamado de socorro e de polícia: veículo chega com sirene, equipe desce, ferido vai ao hospital, equipe embarca e sirene desliga; chamados do mesmo lugar juntados (CI) |
| `life_test` | reação a tiros por jeito e idade, ligação para a polícia, curiosos na batida, conversa e notícia de boca em boca, dia a dia, agenda (CI) |
| `rotina_test` | agenda nova dos moradores, vida no lugar, rua sem acúmulo de madrugada, chuva que esvazia a rua e custo da simulação (CI; `--so_medir` só imprime) |
| `interact_shots [--out=]` | fotos antes e depois de sentar e deitar; falha se o recorte do prédio sumir |
| `preview_*` | fotos de prédios, cidade, pessoas, veículos e trânsito |
