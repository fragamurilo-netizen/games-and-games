class_name RegionTraffic
extends Node
## Trânsito das ruas geradas do estado, em volta do jogador. Cada carro é um Vehicle de verdade
## (o jogador pode tomar), leva gente da simulação dentro (VehicleCrew) e tem um motorista com
## jeito próprio de dirigir (perfis de data/traffic/fluxo.json: calmo, apressado, agressivo,
## idoso, aprendiz...). Os carros:
##  - têm origem e destino e seguem uma rota (A* nas vias), não ficam vagando;
##  - andam na faixa certa (avenida e rodovia dupla com duas por sentido), trocam de faixa para
##    ultrapassar ou para virar, voltam para a direita e fazem a curva por dentro do cruzamento;
##  - seguem o da frente pelo modelo IDM (distância em segundos, freio suave) e freiam para o que
##    estiver no caminho deles: outro carro, destroço, o jogador, gente atravessando;
##  - respeitam semáforo (verde, amarelo, vermelho, com onda verde), PARE e preferencial, esperam
##    brecha para entrar e para virar à esquerda e deixam o cruzamento livre;
##  - contornam carro quebrado ou parado pela contramão quando ela está livre, buzinam conforme a
##    paciência, abrem passagem para sirene; moto anda no corredor quando a fila para;
##  - ficam mais lentos na chuva e nas curvas; a quantidade segue a hora do dia (pico de manhã e
##    no fim da tarde, quase nada de madrugada) e o tipo de veículo segue o tipo de via.

const FAR := 190.0            ## além disso o carro é simulado mais devagar (sem raio no chão)
const SCAN_DT := 0.07
const S0 := 1.8               ## distância parada até o da frente (m)
const K_CAR := 0
const K_STATIC := 1           ## destroço, carro largado, estacionado no caminho
const K_PLAYER_CAR := 2
const K_PED := 3
const K_CHILD := 4
const K_PLAYER := 5

class RCar:
	var id := 0
	var v: Vehicle
	var a := -1                  # nó de onde veio
	var b := -1                  # nó para onde vai
	var nxt := -1                # nó depois de b (rota)
	var s := 0.0                 # metros andados de a para b
	var spd := 0.0
	var v0 := 11.0               # velocidade desejada neste trecho
	var route := PackedInt64Array()
	var ri := 0
	var lane := 0
	var lat := 0.0               # deslocamento atual para a direita do eixo
	var shift := 0.0             # desvio extra (contorno, corredor, dar passagem)
	var shift_target := 0.0
	var prof: Dictionary = {}
	var prof_id := "normal"
	var k_vel := 1.0
	var k_acc := 1.0
	var moto := false
	var half_w := 0.9
	# curva em andamento
	var tu := -1.0               # metros andados na curva (-1 = em trecho reto)
	var tlen := 0.0
	var turn_marks := PackedFloat32Array()
	var t0 := Vector3.ZERO
	var t1 := Vector3.ZERO
	var t2 := Vector3.ZERO
	var turn_v := 6.0
	var turn_shift := 0.0        # desvio com que a curva foi traçada (curva de rua, sem cruzamento)
	var r_out := 0.0
	var lane_out := 0
	var in_j := -1               # cruzamento ocupado agora
	var j_out := -1
	# o que o motorista está vendo
	var gap := 1e9
	var lead_v := 0.0
	var lead_kind := -1
	var lead_id := -1            # id do carro da frente (-1 = não é carro)
	var lead_hw := 0.9
	var stop_gap := 1e9          # até a linha de retenção, se não pode entrar
	var scan_t := 0.0
	var scan_elapsed := 0.0
	var lc_t := 0.0
	var wait := 0.0              # parado esperando a vez (s)
	var blocked := 0.0           # parado atrás de algo que não anda (s)
	var honk_cd := 0.0
	var make_way_t := 0.0        # em chamado, parado atrás de gente na rua (s)
	var stopped_j := -1          # já parou no PARE deste cruzamento
	var bypass := false
	var filtering := false
	var yielding := false
	var oi := -1                 # índice na lista de obstáculos do quadro
	var nj := -1                 # próximo cruzamento de verdade no caminho
	var nj_in := -1              # por qual braço chega nele
	var nj_out := -1             # por qual braço sai
	var nj_dist := 1e9           # metros até a linha de retenção dele
	var acc_t := 0.0
	var acc := 0.0
	var resident := -1           # morador dono do carro (viagem de casa para o trabalho), se houver
	var duty := ""               # "policia" ou "socorro": indo atender um chamado (Responders)
	var halt := false            # encostou e parou no local do chamado
	var job := ""                # serviço em curso (RoadService): "onibus", "taxi", "entrega", "morador"
	var dock_a := -1             # trecho onde vai encostar (dock_a -> dock_b); -1 = nenhum
	var dock_b := -1
	var dock_s := 0.0            # metros de dock_a até o ponto de parada (meio do carro)
	var dock_lat := 0.0          # distância do eixo até o meio do carro encostado
	var dock_hazard := false     # parou em fila dupla: pisca-alerta em vez de seta
	var dock_left := 1e9         # metros até ele pela rota
	var dock_slide := 24.0       # a quantos metros dele começa a deslizar para o meio-fio
	var dock_wait := 0.0         # preso antes de encostar (s)
	var dock_free := false       # nenhum cruzamento no meio
	var docked := false
	var pull_out := false        # vai sair da vaga: seta para a esquerda e espera brecha
	var pull_t := 0.0

var game: Node
var region: RegionSim
var cars: Array = []
var wrecks: Array = []              # [Vehicle, segundo em que bateu]
var rng := RandomNumberGenerator.new()
var net: LaneNet
var cfg: Dictionary = {}
var time := 0.0
var poles: SignalPoles
var stats := {"vermelho": 0, "madrugada": 0, "chamado": 0, "buzinas": 0, "trocas": 0, "contornos": 0, "batidas": 0, "max_espera": 0.0, "corredor": 0, "preferencia_pedestre": 0, "espera_no_sinal": 0, "sustos": 0}
var _graph: StreetGraph
var _t := 0.0
var _slow_t := 0.0
var _spawn_target := 0
var _spawn_left := 0
var _spawn_frame := -1
var _local_left := 0                  # viagens nas ruas do bairro ainda a iniciar
var _roads: Array[Vector2i] = []
var _weights_road := PackedFloat32Array()
var _local_roads: Array[Vector2i] = []
var _weights_local := PackedFloat32Array()
var _pool_graph: StreetGraph
var _retired: Array[Vehicle] = []
var _local_focus := Vector3.INF
var _next_id := 1
var _inside: Dictionary = {}        # nó -> Array[RCar] dentro do cruzamento
var _toward: Dictionary = {}        # nó -> Array[RCar] chegando (em trecho reto)
var _on_edge: Dictionary = {}       # a<<20|b -> Array[RCar]
var _ob_pos := PackedVector3Array()
var _ob_vel := PackedVector3Array()
var _ob_fwd := PackedVector3Array()
var _ob_hw := PackedFloat32Array()
var _ob_hl := PackedFloat32Array()
var _ob_kind := PackedInt32Array()
var _ob_id := PackedInt32Array()  # carro: id, a pé: metros até o próximo ponto em centímetros
var _ob_bucket: Dictionary = {}
var _sirens: Array = []
var responders: Responders          ## viatura e ambulância que atendem os chamados dos moradores
var parking: CurbParking            ## carros estacionados no meio-fio
var commuters: Commuters            ## moradores que vão de carro (o carro deles)
var service: RoadService            ## ônibus com ponto, táxi e entregas
var _weights: Dictionary = {}       # classe da via -> [[id, peso], ...]
var _rain := 0.0
var _night := false
var cost_ms := 0.0
var _mix := {}
var _mix_slot := -1
var _beat := {}                    ## ritmo do bairro em volta do jogador
var _beat_at := Vector3.INF
var force_target := -1           ## só para medir: ignora a hora e enche até este número
var _city: Traffic
var _inbound: Dictionary = {}    # (nó, faixa) -> faixa de entrada da cidade
var _outbound: Dictionary = {}   # (nó, faixa) -> faixa de saída da cidade
var _arrivals: Array[RCar] = []


func setup(g: Node, r: RegionSim) -> void:
	game = g
	region = r
	name = "TransitoDoEstado"
	rng.seed = int(DB.cfg("semente", 2026)) + 404
	var f := FileAccess.open("res://data/traffic/fluxo.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	region.traffic_cfg = cfg
	poles = SignalPoles.new()
	poles.name = "Semaforos"
	add_child(poles)
	responders = Responders.new()
	add_child(responders)
	responders.setup(g, self)
	parking = CurbParking.new()
	add_child(parking)
	parking.setup(self)
	commuters = Commuters.new()
	add_child(commuters)
	commuters.setup(self)
	service = RoadService.new()
	add_child(service)
	service.setup(self)


func vehicles() -> Array:
	var out: Array = []
	for c: RCar in cars:
		if is_instance_valid(c.v):
			out.append(c.v)
	for w: Array in wrecks:
		if is_instance_valid(w[0]):
			out.append(w[0])
	if parking:
		out.append_array(parking.vehicles())
	if commuters:
		# carros dos moradores parados no destino (os que estão andando já estão em `cars`)
		for v: Variant in commuters.cars.values():
			if is_instance_valid(v) and not v in out:
				out.append(v)
	return out


func car_of(v: Vehicle) -> RCar:
	for c: RCar in cars:
		if c.v == v:
			return c
	return null


## Quanto do trânsito cheio roda agora (0..1), pela hora e pelo dia da semana.
func demand() -> float:
	var beat := rhythm()
	var hours: Array = beat.get("horas", cfg.get("por_hora", []))
	if hours.size() < 24:
		return 1.0
	var h := Clock.hour_f()
	var i := int(floorf(h)) % 24
	var k := h - floorf(h)
	var d := lerpf(float(hours[i]), float(hours[(i + 1) % 24]), k)
	if not beat.is_empty():
		var off: Array = beat["fim_de_semana"]
		if Clock.weekday() == 6:
			d *= float(off[0])
		elif Clock.weekday() == 0:
			d *= float(off[1])
		if _party_night(h):
			d += float(beat["noite"])
	elif Clock.is_weekend():
		d = lerpf(d, minf(d, 0.75), 0.6) * (1.0 if h > 10.0 and h < 20.0 else float(cfg.get("fim_de_semana", 0.7)))
	return clampf(d, 0.03, 1.0)


## Ritmo do bairro onde o jogador está (fluxo.json, `ritmos`): centro enche em horário comercial e
## esvazia à noite, a orla vive no fim de semana e de noite, a indústria começa cedo.
func rhythm() -> Dictionary:
	var beats: Dictionary = cfg.get("ritmos", {})
	if beats.is_empty() or region == null or region.data == null:
		return {}
	if region.focus.distance_squared_to(_beat_at) > 60.0 * 60.0:
		_beat_at = region.focus
		var style := String(region.data.district_info(region.focus.x, region.focus.z).get("estilo", ""))
		_beat = beats.get((beats["por_estilo"] as Dictionary).get(style, "residencial"), {})
	return _beat


## Noite de sexta para sábado e de sábado para domingo, das 21h às 3h.
func _party_night(h: float) -> bool:
	return h >= 21.0 and Clock.weekday() in [5, 6] or h < 3.0 and Clock.weekday() in [6, 0]


## Metros de pista dentro do raio de simulação. Uma avenida atrai mais
## viagens que uma rua do mesmo tamanho. Uma estrada de terra atrai menos.
const ROAD_FLOW := {WorldData.RUA: 1.0, WorldData.AVENIDA: 1.6, WorldData.RODOVIA: 1.3,
		WorldData.RODOVIA_DUPLA: 2.0, WorldData.ESTRADA_TERRA: 0.28, WorldData.VICINAL: 0.56}
const OUTER_RADIUS := 340.0
const LOCAL_RADIUS := 138.0


func _collect_roads(focus: Vector3) -> void:
	if _pool_graph == _graph and _local_focus.distance_squared_to(focus) < 40.0 * 40.0:
		return
	_pool_graph = _graph
	_local_focus = focus
	_roads.clear()
	_weights_road.clear()
	_local_roads.clear()
	_weights_local.clear()
	var total := 0.0
	var local := 0.0
	for e: Vector2i in _graph.edge_cls:
		var weight := float(ROAD_FLOW.get(_graph.edge_cls[e], 0.0))
		if weight == 0.0:
			continue
		var p := _graph.pos[e.x]
		var q := _graph.pos[e.y]
		if maxf(p.x, q.x) < focus.x - OUTER_RADIUS or minf(p.x, q.x) > focus.x + OUTER_RADIUS \
				or maxf(p.z, q.z) < focus.z - OUTER_RADIUS or minf(p.z, q.z) > focus.z + OUTER_RADIUS:
			continue
		var length := net.length(e.x, e.y)
		if length < 12.0:
			continue
		var rel := focus - p
		rel.y = 0.0
		var along := rel.dot(net.dir(e.x, e.y))
		var side2 := rel.length_squared() - along * along
		if side2 >= OUTER_RADIUS * OUTER_RADIUS:
			continue
		var half := sqrt(OUTER_RADIUS * OUTER_RADIUS - side2)
		var span := minf(length, along + half) - maxf(0.0, along - half)
		if span <= 0.0:
			continue
		total += span * weight
		_roads.append(e)
		_weights_road.append(total)
		if side2 >= LOCAL_RADIUS * LOCAL_RADIUS:
			continue
		half = sqrt(LOCAL_RADIUS * LOCAL_RADIUS - side2)
		span = minf(length, along + half) - maxf(0.0, along - half)
		if span > 0.0:
			local += span * weight
			_local_roads.append(e)
			_weights_local.append(local)


func _target() -> int:
	if _graph == null or net == null:
		return 0
	_collect_roads(region.focus)
	if _weights_road.is_empty():
		return 0
	if force_target >= 0:
		return force_target
	var dense: Dictionary = cfg.get("densidade", {})
	var part := float((dense.get("por_qualidade", {}) as Dictionary).get(DB.cfg("grafico.qualidade", "media"), 1.0))
	var per_km := float(dense.get("carros_por_km", region.cfg.get("carros_por_km", 10.0))) * part
	var most := roundi(float(dense.get("max_carros", region.cfg.get("max_carros", 52))) * part)
	var full := clampi(roundi(_weights_road[-1] * 0.001 * per_km), 1, most)
	return maxi(roundi(full * demand()), mini(full, int(dense.get("minimo", 2))))


var _held_dt := 0.0
var _held_frame := -1
var _held_tick := -1


func _physics_process(delta: float) -> void:
	if region == null or region.graph == null:
		return
	# Com o quadro lento a física dá 2 ou 3 passos por quadro desenhado. O trânsito anda uma vez
	# por quadro, com o tempo somado: a tela mostra o mesmo e o custo cai pela metade.
	_held_dt += delta
	var frame_now := Engine.get_process_frames()
	# Chamado à mão (testes que avançam o trânsito num laço, no mesmo passo de física) anda sempre.
	var tick_now := Engine.get_physics_frames()
	if frame_now == _held_frame and tick_now != _held_tick:
		return
	_held_frame = frame_now
	_held_tick = tick_now
	delta = minf(_held_dt, 0.2)
	_held_dt = 0.0
	var t_us := Time.get_ticks_usec()
	time += delta
	var focus: Vector3 = region.focus
	# carro tomado pelo jogador ou batido sai do trânsito
	for c: RCar in cars.duplicate():
		if not is_instance_valid(c.v):
			_drop(c)
		elif c.v.mode != Vehicle.AI:
			_drop(c)
			if c.v.mode == Vehicle.PARKED:
				_crashed(c)
			if not c.v in game.loose_vehicles:
				game.loose_vehicles.append(c.v)
	# Solta primeiro os veículos que o jogador tomou. A troca do grafo não pode
	# recolocar o veículo do jogador na rua ou apagá-lo junto com a vaga antiga.
	if region.graph != _graph:
		var previous := _graph
		_graph = region.graph
		_local_focus = Vector3.INF
		net = region.lanes
		if net == null or net.graph != _graph:
			net = LaneNet.new()
			net.build(_graph, cfg)
		_connect_city()
		_rehome(previous)
		poles.reset(net, region)
		for k: Variant in parking.spots.keys():
			var v: Variant = parking.spots[k]
			if is_instance_valid(v) and (v.mode != Vehicle.PARKED or v.wrecked):
				parking.spots.erase(k)
				if not v in game.loose_vehicles:
					game.loose_vehicles.append(v)
		parking.rebind(previous)
		_spawn_left = 0
		_slow_t = 0.0
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow_t = 0.5
		_slow_tick(focus)
	# Em vez de criar três veículos e suas tripulações de uma vez, separa o custo
	# em quadros de vídeo distintos, inclusive ao recuperar passos atrasados da física.
	if _spawn_left > 0 and _spawn_frame != Engine.get_process_frames() and cars.size() < _spawn_target:
		_spawn_frame = Engine.get_process_frames()
		_spawn_left -= 1
		if _spawn(focus, _local_left > 0):
			_local_left -= 1
	_index()
	for c: RCar in cars:
		var d2 := Vector2(c.v.global_position.x - focus.x, c.v.global_position.z - focus.z).length_squared()
		if c.v.has_meta("boarding"):
			c.spd = 0.0
			c.v.speed = 0.0
			c.v.braking = true
			c.acc = 0.0
			c.acc_t = 0.0
			c.scan_t = 0.0
			continue
		c.acc_t += delta
		var interval := 1 if d2 < 80.0 * 80.0 else (2 if d2 < 150.0 * 150.0 else 4)
		if (c.id + Engine.get_physics_frames()) % interval == 0 or c.acc_t >= 0.066:
			_drive(c, c.acc_t, d2 < FAR * FAR)
			c.acc_t = 0.0
	# Remova do vetor só depois de atualizar os demais veículos do quadro.
	for c: RCar in _arrivals:
		_drop(c)
		_city.receive_from_region(c.v, _inbound[Vector2i(c.b, c.lane)], c.spd)
	_arrivals.clear()
	poles.update(time, focus)
	parking.update(delta, focus)
	commuters.update(delta)
	service.update(delta)
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - t_us) / 1000.0, 0.05)


## Associa apenas extremos coincidentes e com sentidos e larguras compatíveis.
## As chaves da rede regional mudam toda vez que outra célula vira o centro.
func _connect_city() -> void:
	_inbound.clear()
	_outbound.clear()
	_city = game.get("traffic") as Traffic if game else null
	if not _city or not _city.net:
		return
	_city.region_flow = self
	_city.outlets.clear()
	for id: int in _city.net.exits + _city.net.entries:
		var e: RoadNet.Edge = _city.net.edges[id]
		var rd: RoadNet.Road = _city.net.roads[e.road]
		var toward_end := (e.direction > 0) == e.exit
		var center := rd.b if toward_end else rd.a
		var a := _graph.nearest(Vector3(center.x, 0.0, center.y), true, 0.35, 0.5)
		if a < 0:
			continue
		var neighbors := _graph.car_neighbors(a)
		if neighbors.size() != 1:
			continue
		var b := int(neighbors[0])
		var d := e.tangent_at(e.length) if e.exit else -e.tangent_at(0.0)
		if d.dot(net.dir(a, b)) < 0.98 or net.lanes(a, b) != e.lanes_here or net.length(a, b) < 10.0:
			continue
		if rd.lane_offset(e.direction, e.lane) + 0.9 > _graph.hw_of(a, b):
			continue
		var key := Vector2i(a, e.lane)
		if e.exit:
			_city.outlets[e.id] = Vector3i(a, b, e.lane)
			_outbound[key] = e
		else:
			_inbound[key] = e


func can_receive(link: Vector3i, length: float) -> bool:
	for o: RCar in cars:
		if o.a == link.x and o.b == link.y and o.lane == link.z and o.s < (length + o.v.length) * 0.5 + 3.0:
			return false
	return true


func receive_from_city(v: Vehicle, link: Vector3i, spd: float) -> void:
	var c := add_car(v.kind, link.x, link.y, 0.0, v, link.z)
	c.spd = spd
	_find_junction(c)


func _entry(c: RCar) -> RoadNet.Edge:
	if c.nxt != c.a or c.duty != "" or c.job != "" or c.halt or c.resident >= 0 or c.tu >= 0.0:
		return null
	return _inbound.get(Vector2i(c.b, c.lane))


func _slow_tick(focus: Vector3) -> void:
	_rain = Weather.current.rain if Weather.current else 0.0
	var night: bool = game.is_night() if game.has_method("is_night") else false
	if night != _night:
		_night = night
		for c: RCar in cars:
			c.v.set_lights(night)
	var want := _target()
	_spawn_target = want
	# Mantém parte das viagens na rede do bairro. Sem isso, um centro
	# movimentado pode ter todos os carros a quatro quarteirões do jogador.
	_local_left = ceili(want * float(region.cfg.get("fracao_local", 0.25)))
	for c: RCar in cars.duplicate():
		var d := Vector2(c.v.global_position.x - focus.x, c.v.global_position.z - focus.z).length()
		if d < 140.0:
			_local_left -= 1
		if c.duty != "" or c.v.has_meta("boarding") or service.keeps(c):
			continue
		var excess := d > 230.0 and cars.size() > want + 2 and rng.randf() < 0.15
		var stuck := c.wait > 45.0 and d > 130.0
		if (d > 360.0 or excess or stuck) and not _in_view(c.v.global_position):
			_drop(c)
			c.v.queue_free()
	_spawn_left = clampi(want - cars.size(), 0, 4)
	for v: Vehicle in _retired.duplicate():
		if not is_instance_valid(v) or v.mode != Vehicle.PARKED or v.wrecked:
			_retired.erase(v)
		elif v.global_position.distance_squared_to(focus) > 170.0 * 170.0 and not _in_view(v.global_position):
			_retired.erase(v)
			game.loose_vehicles.erase(v)
			v.queue_free()
	for w: Array in wrecks.duplicate():
		var v: Variant = w[0]
		if not is_instance_valid(v) or (v as Vehicle).mode == Vehicle.PLAYER:
			wrecks.erase(w)
			continue
		var wv := v as Vehicle
		if time - float(w[1]) > 90.0 and wv.global_position.distance_to(focus) > 260.0 and not _in_view(wv.global_position):
			wrecks.erase(w)
			game.loose_vehicles.erase(wv)
			wv.queue_free()
	_sirens.clear()
	for v: Variant in game.all_vehicles() if game.has_method("all_vehicles") else []:
		if is_instance_valid(v) and (v as Vehicle).siren_on:
			_sirens.append(v)


func _drop(c: RCar) -> void:
	_leave_junction(c)
	cars.erase(c)


func _crashed(c: RCar) -> void:
	## Levou uma batida (Vehicle.knock): vira destroço, o motorista desce (VehicleCrew), quem
	## está por perto reage (LifeSystem) e o resto do trânsito contorna.
	c.v.wrecked = true
	c.v.locked = false
	c.v.set_brake(false)
	c.v.set_signal(Vehicle.HAZARD if rng.randf() < 0.7 else 0)
	c.v._coast += c.v.global_transform.basis.z * c.spd
	wrecks.append([c.v, time])
	stats["batidas"] += 1
	Bus.noise.emit(c.v.global_position, 45.0, "batida", c.v)


## O grafo muda ao trocar de célula. Reencontra os braços pela posição real,
## inclusive o terceiro braço de quem já iniciou uma curva. A curva em si
## continua em coordenadas do mundo, sem recolocar o carro no centro da rua.
func _map_node(old: StreetGraph, n: int) -> int:
	if n < 0 or n >= old.pos.size():
		return -1
	var at := old.pos[n]
	var id := _graph.nearest(at, true, 1.5, 1.5)
	return id if id >= 0 and _graph.pos[id].distance_squared_to(at) < 2.25 else -1


func _resume_route(c: RCar, old: StreetGraph) -> bool:
	var a := _map_node(old, c.a)
	var b := _map_node(old, c.b)
	var n := _map_node(old, c.nxt)
	if a < 0 or b < 0 or a == b or not _graph.astar.are_points_connected(a, b):
		return false
	if n == b or (n >= 0 and not _graph.astar.are_points_connected(b, n)):
		n = -1
	if c.tu >= 0.0 and n < 0:
		return false
	var route := PackedInt64Array([b])
	if n >= 0:
		route.append(n)
		for i in range(c.ri + 2, c.route.size()):
			var id := _map_node(old, c.route[i])
			if id < 0 or id == route[-1] or not _graph.astar.are_points_connected(route[-1], id):
				break
			route.append(id)
	c.stopped_j = b if c.stopped_j == c.b else -1
	c.a = a
	c.b = b
	c.s = minf(c.s, net.length(a, b))
	c.lane = mini(c.lane, net.lanes(a, b) - 1)
	c.route = route
	c.ri = 0
	c.nxt = n
	if n < 0:
		_pick_next(c)
	elif c.tu >= 0.0:
		c.lane_out = mini(c.lane_out, net.lanes(b, n) - 1)
		if net.is_junction(b):
			c.in_j = b
			c.j_out = n
			if not _inside.has(b):
				_inside[b] = []
			_inside[b].append(c)
	_edge_speed(c)
	_find_junction(c)
	return true


func _rehome(previous: StreetGraph = null) -> void:
	_inside.clear()
	for c: RCar in cars.duplicate():
		c.scan_t = 0.0
		c.nj = -1
		c.in_j = -1
		if previous and _resume_route(c, previous):
			continue
		if _project_route(c):
			continue
		cars.erase(c)
		retire(c.v)


## Quando o novo grafo divide uma rua longa, preserva a posição longitudinal
## e lateral do veículo. Só aceita o mesmo sentido, altura e faixa de rodagem.
func _project_route(c: RCar) -> bool:
	var p := c.v.global_position
	if p.distance_squared_to(region.focus) > 400.0 * 400.0 and not _in_view(p):
		return false
	_collect_roads(region.focus)
	var fwd := c.v.global_basis.z
	var best := 2.5
	var found := false
	for e: Vector2i in _roads:
		var a := e.x
		var b := e.y
		var d := net.dir(a, b)
		if d.dot(fwd) < 0.0:
			a = e.y
			b = e.x
			d = -d
		if d.dot(fwd) < 0.75:
			continue
		var rel := p - _graph.pos[a]
		var along := rel.dot(d)
		var length := net.length(a, b)
		if along < 0.0 or along > length - minf(net.radius(b), length * 0.45):
			continue
		var side := rel.dot(LaneNet.right_of(d))
		if side < 0.0 or side > _graph.hw_of(a, b) or absf(net.point(a, b, along, side).y - p.y) > 2.0:
			continue
		for lane in net.lanes(a, b):
			var err := absf(side - net.lane_off(a, b, lane)) + 3.0 * (1.0 - d.dot(fwd))
			if err < best:
				best = err
				found = true
				c.a = a
				c.b = b
				c.s = along
				c.lat = side
				c.lane = lane
	if not found:
		return false
	c.stopped_j = -1
	c.tu = -1.0
	c.route.clear()
	c.ri = 0
	c.shift = 0.0
	c.shift_target = 0.0
	_edge_speed(c)
	_pick_next(c)
	_find_junction(c)
	return true


## Um trecho removido não pode levar um carro visível com ele.
func retire(v: Vehicle) -> void:
	if v.global_position.distance_squared_to(region.focus) > 65.0 * 65.0 and not _in_view(v.global_position):
		v.queue_free()
		return
	v.set_mode(Vehicle.PARKED)
	v.speed = 0.0
	_retired.append(v)
	if not v in game.loose_vehicles:
		game.loose_vehicles.append(v)


# ------------------------------------------------------------------ nascer

func _in_view(at: Vector3) -> bool:
	if not is_inside_tree() or get_viewport().disable_3d:
		return false
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return false
	var center := at + Vector3.UP
	if cam.is_position_behind(center):
		return false
	# Margem em todos os lados, inclusive para a carroceria de ônibus e caminhões.
	var bounds := get_viewport().get_visible_rect()
	var span := bounds.size.y if cam.keep_aspect == Camera3D.KEEP_HEIGHT else bounds.size.x
	var margin := 7.0 * span / maxf(1.0, cam.size) if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else 80.0
	return bounds.grow(margin).has_point(cam.unproject_position(center))


func _local_edge(focus: Vector3, local := true) -> Vector2i:
	_collect_roads(focus)
	var weights := _weights_local if local else _weights_road
	var roads := _local_roads if local else _roads
	if weights.is_empty():
		return Vector2i(-1, -1)
	var e: Vector2i = roads[weights.bsearch(rng.randf() * weights[-1])]
	var inbound := _graph.pos[e.y].distance_squared_to(focus) < _graph.pos[e.x].distance_squared_to(focus)
	return e if inbound == (rng.randf() < 0.67) else Vector2i(e.y, e.x)


func _spawn(focus: Vector3, local: bool, kind := "", extra := {}) -> RCar:
	# Tentativas baratas de achar espaço na faixa real, sem criar carro,
	# tripulação ou rota até reservar um trecho livre e fora da vista.
	for attempt in 12:
		var close := local and attempt < 9
		var e := _local_edge(focus, close)
		if e.x < 0:
			continue
		var length := net.length(e.x, e.y)
		var limit := LOCAL_RADIUS if close else OUTER_RADIUS
		var along := (focus - _graph.pos[e.x]).dot(net.dir(e.x, e.y))
		var start := maxf(maxf(5.0, net.radius(e.x)), along - limit)
		var end := minf(length - maxf(5.0, net.radius(e.y) + (7.0 if net.is_junction(e.y) else 0.0)), along + limit)
		if start >= end:
			continue
		var s := rng.randf_range(start, end)
		var lane := rng.randi() % net.lanes(e.x, e.y)
		var at := net.point(e.x, e.y, s, net.lane_off(e.x, e.y, lane))
		var d2 := Vector2(at.x - focus.x, at.z - focus.z).length_squared()
		if d2 < 32.0 * 32.0 or d2 > limit * limit or _in_view(at) or not _clear_for_car(at):
			continue
		var cls := _graph.cls_of(e.x, e.y)
		if kind != "" and not cls in [WorldData.RUA, WorldData.AVENIDA]:
			continue
		var c := add_car(_kind(cls) if kind == "" else kind, e.x, e.y, s, null if kind == "" else game.traffic.make_vehicle(kind, Color(-1, 0, 0), extra), lane)
		_find_junction(c)
		c.spd = c.v0 * 0.6 if c.nj_dist > 35.0 else 0.0
		return c
	return null


func _clear_for_car(at: Vector3) -> bool:
	for o: RCar in cars:
		if is_instance_valid(o.v) and o.v.global_position.distance_squared_to(at) < 18.0 * 18.0:
			return false
	for w: Array in wrecks:
		if is_instance_valid(w[0]) and (w[0] as Vehicle).global_position.distance_squared_to(at) < 18.0 * 18.0:
			return false
	# Inclui também quem está atravessando e o carro deixado pelo jogador.
	for z in range(floori((at.z - 7.0) / 40.0), floori((at.z + 7.0) / 40.0) + 1):
		for x in range(floori((at.x - 7.0) / 40.0), floori((at.x + 7.0) / 40.0) + 1):
			var bucket: Variant = _ob_bucket.get(Vector2i(x, z))
			if bucket == null:
				continue
			for i: int in bucket:
				if _ob_pos[i].distance_squared_to(at) < 7.0 * 7.0:
					return false
	return true


## Põe um carro no trânsito no trecho a->b (usado pelo sorteio e pelas viagens dos moradores).
func add_car(kind: String, a: int, b: int, s: float, v: Vehicle = null, lane_hint := -1, staff := true) -> RCar:
	var continuing := v != null and v.mode == Vehicle.AI
	if v == null:
		v = game.traffic.make_vehicle(kind)
	if v.get_parent() != self:
		if v.get_parent():
			v.reparent(self, true)
		else:
			add_child(v)
	if not continuing:
		v.set_mode(Vehicle.AI)
		v.driver_id = -1
		v.set_lights(_night)
	var c := RCar.new()
	c.id = _next_id
	_next_id += 1
	c.v = v
	c.a = a
	c.b = b
	c.s = s
	c.moto = v.two_wheels()
	c.half_w = v.width * 0.5
	c.lane = lane_hint if lane_hint >= 0 else rng.randi() % net.lanes(a, b)
	c.lat = net.lane_off(a, b, c.lane)
	if staff and not continuing and game.get("crew") != null and game.crew:
		game.crew._staff(v)
	_profile(c)
	_edge_speed(c)
	cars.append(c)
	_pick_next(c)
	if not continuing:
		_place(c, 1.0, true)
	return c


func _kind(cls: int) -> String:
	## Sorteio pelo peso de trânsito de cada modelo, ajustado pelo tipo de via (caminhão na
	## rodovia, moto na rua) e pela hora (caminhão roda mais de noite).
	if not _weights.has(cls):
		var mix: Dictionary = (cfg.get("mistura_por_via", {}) as Dictionary).get(str(cls), {})
		var arr: Array = []
		for id in DB.vehicles:
			var d: Dictionary = DB.vehicles[id]
			var w := float(d.get("transito", 0.0))
			var vc := String(d.get("classe", "carro"))
			if w <= 0.0 or not vc in ["carro", "moto", "caminhao"]:
				continue
			arr.append([id, w * float(mix.get(vc, 1.0)), vc])
		_weights[cls] = arr
	var arr2: Array = _weights[cls]
	if arr2.is_empty():
		return "sedan"
	var truck_k := float(cfg.get("caminhao_de_noite", 1.6)) if _night else 1.0
	var now := _hour_mix()
	var weights := PackedFloat32Array()
	var tot := 0.0
	for e: Array in arr2:
		var w := float(e[1]) * (truck_k if e[2] == "caminhao" else 1.0) * float(now.get(e[0], 1.0)) * float(now.get(e[2], 1.0))
		weights.append(w)
		tot += w
	var r := rng.randf() * tot
	for i in arr2.size():
		var e: Array = arr2[i]
		r -= weights[i]
		if r <= 0.0 and weights[i] > 0.0:
			return e[0]
	return arr2[-1][0]


## Multiplicadores que valem agora (fluxo.json, `mistura_por_hora`): van escolar na entrada e na saída
## da escola, moto de entrega no almoço e no jantar, carga de madrugada, carro de passeio na folga.
func _hour_mix() -> Dictionary:
	var h := Clock.hour_f()
	var slot := Clock.day() * 48 + int(h * 2.0)
	if slot == _mix_slot:
		return _mix
	_mix_slot = slot
	_mix = {}
	var kind_of_day := "folga" if Clock.is_weekend() else "util"
	for row: Dictionary in cfg.get("mistura_por_hora", []):
		if not String(row["dias"]) in ["", kind_of_day] or not Clock.in_window(h, float(row["de"]), float(row["ate"])):
			continue
		var weights: Dictionary = row["pesos"]
		for id: String in weights:
			_mix[id] = float(_mix.get(id, 1.0)) * float(weights[id])
	return _mix


func _profile(c: RCar) -> void:
	var profs: Dictionary = cfg.get("perfis", {})
	var pick := "normal"
	var tot := 0.0
	for k in profs:
		tot += float(profs[k].get("peso", 0.0))
	var r := rng.randf() * tot
	for k in profs:
		r -= float(profs[k].get("peso", 0.0))
		if r <= 0.0:
			pick = k
			break
	# o jeito de quem dirige pesa: idade e traços da pessoa ao volante
	var drv: Person = null
	if c.v.driver_id >= RegionSim.ID0 and region:
		drv = region.by_id.get(c.v.driver_id)          # morador daqui no carro dele
	elif c.v.driver_id >= 0 and game.sim and c.v.driver_id < game.sim.people.size():
		drv = game.sim.people[c.v.driver_id]
	if drv:
		if drv.age >= 70 and rng.randf() < 0.7:
			pick = "idoso"
		else:
			var by_trait: Dictionary = cfg.get("perfil_por_traco", {})
			for t in drv.traits:
				if by_trait.has(t) and rng.randf() < 0.5:
					pick = by_trait[t]
					break
	if c.v.kind == "autoescola":
		pick = "aprendiz"
	c.prof_id = pick
	c.prof = profs.get(pick, {})
	var vc: Dictionary = (cfg.get("veiculo", {}) as Dictionary).get(String(c.v.def.get("classe", "carro")), {})
	c.k_vel = float(c.prof.get("vel", 1.0)) * float(vc.get("vel", 1.0)) * rng.randf_range(0.95, 1.05)
	c.k_acc = float(vc.get("acel", 1.0))


func _edge_speed(c: RCar) -> void:
	c.v0 = minf(net.speed_of(c.a, c.b) * c.k_vel, c.v.max_speed() * 0.9)
	if c.duty != "":
		# em chamado: acima do limite, mas no que o carro e a via aguentam
		c.v0 = minf(net.speed_of(c.a, c.b) * float(cfg.get("atendimento", {}).get("vel_chamado", 1.4)), c.v.max_speed() * 0.95)


# ------------------------------------------------------------------ rota

func _pick_next(c: RCar) -> void:
	## Escolhe o nó depois de `b` seguindo a rota; sem rota (ou fora dela), traça outra.
	if c.ri + 2 < c.route.size() and c.route[c.ri + 1] == c.b:
		c.ri += 1
		c.nxt = int(c.route[c.ri + 1])
		return
	var nb := _graph.car_neighbors(c.b)
	if nb.size() <= 1:
		c.nxt = c.a                       # rua sem saída: retorno
		c.route = PackedInt64Array()
		return
	var here := _graph.pos[c.b]
	# As pontas isoladas do A* quase nunca seriam destino. Parte das viagens
	# da vizinhança segue normalmente para a área inicial pela ligação mais próxima.
	if c.id % 5 == 0 and not _inbound.is_empty() and c.duty == "" and c.job == "" and c.resident < 0:
		var dest := -1
		var best_d := 240.0 * 240.0
		for key: Vector2i in _inbound:
			if key.y != 0 or key.x == c.a:
				continue
			var d := here.distance_squared_to(_graph.pos[key.x])
			if d < best_d:
				best_d = d
				dest = key.x
		if dest >= 0:
			var path := _graph.astar.get_id_path(c.b, dest)
			if path.size() >= 2 and path[1] != c.a:
				c.route = path
				c.ri = 0
				c.nxt = int(path[1])
				return
	for tries in 5:
		var dest: int = _graph.car_nodes[rng.randi() % _graph.car_nodes.size()]
		if _graph.pos[dest].distance_to(here) < 220.0:
			continue
		var path := _graph.astar.get_id_path(c.b, dest)
		if path.size() >= 3 and path[1] != c.a:
			c.route = path
			c.ri = 0
			c.nxt = int(path[1])
			return
	# sem rota boa: segue em frente
	var best := -1
	var bd := -2.0
	var d0 := net.dir(c.a, c.b)
	for m: int in nb:
		if m == c.a:
			continue
		var d := net.dir(c.b, m).dot(d0) + rng.randf() * 0.4
		if d > bd:
			bd = d
			best = m
	c.nxt = best if best >= 0 else c.a
	c.route = PackedInt64Array()


## Nó `k` passos à frente no caminho: 0 = b, 1 = o seguinte... (-1 se a rota não chega lá).
func _route_node(c: RCar, k: int) -> int:
	if k == 0:
		return c.b
	if k == 1:
		return c.nxt
	var i := c.ri + k
	if i < c.route.size() and c.ri < c.route.size() and c.route[c.ri] == c.b:
		return int(c.route[i])
	return -1


## Acha o próximo cruzamento de verdade no caminho (pode estar alguns trechos à frente) e a
## distância até a linha de retenção dele.
func _find_junction(c: RCar) -> void:
	c.nj = -1
	c.nj_dist = 1e9
	if _entry(c):
		return
	var a := c.a
	var b := c.b
	var k := 0
	var dist := net.length(a, b) - c.s
	if c.tu >= 0.0:
		a = c.b
		b = c.nxt
		k = 1
		dist = (c.tlen - c.tu) + net.length(a, b) - c.r_out
	if b < 0:
		return
	for guard in 14:
		var out := _route_node(c, k + 1)
		if net.junctions.has(b):
			if out < 0 or out == a:
				# a rota acaba aqui: conta como quem segue em frente (a rota nova sai na hora)
				out = _straight_arm(net.junctions[b], a)
			var L := net.length(a, b)
			c.nj = b
			c.nj_in = a
			c.nj_out = out
			c.nj_dist = dist - minf(net.radius(b), L * 0.45)
			return
		if out < 0 or dist > 120.0:
			return
		dist += net.length(b, out)
		a = b
		b = out
		k += 1


func _straight_arm(j: LaneNet.Junction, from: int) -> int:
	var d0 := net.dir(from, j.node)
	var best := -1
	var bd := -2.0
	for m: int in j.arms:
		if m == from:
			continue
		var d := net.dir(j.node, m).dot(d0)
		if d > bd:
			bd = d
			best = m
	return best


## Caminho até `dest` dando a volta no quarteirão, sem retorno no meio da rua.
func _path_ahead(c: RCar, dest: int) -> PackedInt64Array:
	if dest == c.a:
		return PackedInt64Array()
	_graph.astar.set_point_disabled(c.a, true)
	var path := _graph.astar.get_id_path(c.b, dest)
	_graph.astar.set_point_disabled(c.a, false)
	return path


## Manda o carro para um nó de destino (viagem de morador). Devolve falso se não há caminho.
func route_to(c: RCar, dest: int) -> bool:
	var path := _path_ahead(c, dest)
	if path.is_empty():
		path = _graph.astar.get_id_path(c.b, dest)      # só dando meia-volta
	if path.size() < 2:
		return false
	c.route = path
	c.ri = 0
	c.nxt = int(path[1])
	return true


# ------------------------------------------------------------------ o que há em volta

func _index() -> void:
	_toward.clear()
	_on_edge.clear()
	_ob_pos.clear()
	_ob_vel.clear()
	_ob_fwd.clear()
	_ob_hw.clear()
	_ob_hl.clear()
	_ob_kind.clear()
	_ob_id.clear()
	_ob_bucket.clear()
	for c: RCar in cars:
		var fwd := c.v.global_transform.basis.z
		# parado no local do chamado conta como obstáculo fixo: os outros contornam
		c.oi = _add_ob(c.v.global_position, fwd * c.spd, fwd, c.half_w, c.v.length * 0.5, K_STATIC if c.halt or c.docked else K_CAR, c.id)
		if c.nj >= 0:
			if not _toward.has(c.nj):
				_toward[c.nj] = []
			(_toward[c.nj] as Array).append(c)
		if c.tu < 0.0:
			var k := (c.a << 20) | c.b
			if not _on_edge.has(k):
				_on_edge[k] = []
			(_on_edge[k] as Array).append(c)
	for w: Array in wrecks:
		if is_instance_valid(w[0]):
			var wv: Vehicle = w[0]
			_add_ob(wv.global_position, Vector3.ZERO, wv.global_transform.basis.z, wv.width * 0.5, wv.length * 0.5, K_STATIC)
	for v: Variant in parking.spots.values():
		if is_instance_valid(v):
			var pk := v as Vehicle
			_add_ob(pk.global_position, Vector3.ZERO, pk.global_transform.basis.z, pk.width * 0.5, pk.length * 0.5, K_STATIC)
	var pv: Vehicle = null
	if game.player:
		pv = game.player.vehicle
		if pv:
			var f := pv.global_transform.basis.z
			_add_ob(pv.global_position, f * pv.speed, f, pv.width * 0.5, pv.length * 0.5, K_PLAYER_CAR)
		else:
			var walk: Vector3 = game.player.velocity
			walk.y = 0.0
			_add_ob(game.player.global_position, walk, Vector3.FORWARD, 0.35, 0.35, K_PLAYER, 800)
	for lv: Variant in game.loose_vehicles:
		if is_instance_valid(lv) and lv != pv and (lv as Vehicle).mode == Vehicle.PARKED and not (lv as Vehicle).wrecked:
			var l := lv as Vehicle
			_add_ob(l.global_position, Vector3.ZERO, l.global_transform.basis.z, l.width * 0.5, l.length * 0.5, K_STATIC)
	if game.npcs:
		for nb: Variant in game.npcs.bodies.values():
			if not is_instance_valid(nb):
				continue
			var body := nb as NpcBody
			if body.person == null or not body.person.ride.is_empty():
				continue
			var p := body.person
			var velocity := Vector3.ZERO
			var cm := 0
			if p.state in [Person.WALK, Person.FLEE] and p.path_i < p.path.size():
				var crossing: Dictionary = p.get_meta("travessia", {})
				# Se pede passagem, o motorista já vê a intenção. No sinal
				# fechado para pedestres, ainda espera no passeio.
				if not p.halt or crossing.get("pede", false):
					var direction := p.path[p.path_i] - p.pos
					direction.y = 0.0
					var dist := direction.length()
					if dist > 0.1:
						velocity = direction / dist * (SimWorld.RUN if p.running else SimWorld.WALK)
						cm = roundi(dist * 100.0)
			_add_ob(body.global_position, velocity, Vector3.FORWARD, 0.3, 0.3, K_CHILD if p.age < 13 else K_PED, cm)


func crossing_blocked(at: Vector3, fwd: Vector3, waiting: bool) -> bool:
	return crossing_risk(at, fwd, waiting, 16.0, SimWorld.WALK) != 0


## +1 ou -1: carro vindo da esquerda ou da direita. Módulo 2: quase
## atropelamento. Calcula quando cada um chegará à zona de conflito.
## Um carro em outro piso ou que já saiu da frente não trava a calçada.
func crossing_risk(at: Vector3, fwd: Vector3, waiting: bool, meters: float, pace: float) -> int:
	var risk := 0
	var reach := 47.0 if meters > 5.0 else 30.0
	for z in range(floori((at.z - reach) / 40.0), floori((at.z + reach) / 40.0) + 1):
		for x in range(floori((at.x - reach) / 40.0), floori((at.x + reach) / 40.0) + 1):
			var bucket: Variant = _ob_bucket.get(Vector2i(x, z))
			if bucket == null:
				continue
			for i: int in bucket:
				if (_ob_kind[i] != K_CAR and _ob_kind[i] != K_PLAYER_CAR) or _ob_vel[i].length_squared() < 0.81:
					continue
				var rel := _ob_pos[i] - at
				if absf(rel.y) >= 2.5:
					continue
				var ahead := rel.dot(fwd)
				var lateral := rel.cross(fwd).y
				var side := -1 if lateral > 0.0 else 1
				var speed := _ob_vel[i].cross(fwd).y
				if absf(speed) < 0.5:
					if ahead > 1.0 and ahead < meters + 1.0 and Intent.wait_for_car(waiting, ahead, absf(lateral)):
						risk = side
					continue
				# Ao passar a traseira, libera inclusive se o carro ainda está perto.
				var eta := -lateral / speed
				var buffer := (_ob_hl[i] + 0.75) / absf(speed)
				if eta < -buffer or eta - buffer > (3.4 if waiting else 3.0):
					continue
				var lane := ahead + _ob_vel[i].dot(fwd) * maxf(eta, 0.0)
				var gap := _ob_hw[i] + 0.65
				if lane < 0.65 or lane > minf(meters + gap, 11.0):
					continue
				var clear := (lane + gap) / pace
				var entry := (lane - gap) / pace
				if eta - buffer > clear + 0.45 or eta + buffer < entry - (1.1 if waiting else 0.8):
					continue
				if absf(speed) > 7.0 and eta - buffer < 0.65 and lane < gap + 1.3:
					return side * 2
				risk = side
	return risk


## Só agradece se há um motorista de fato parado antes da travessia.
func driver_stopped(at: Vector3, fwd: Vector3) -> bool:
	for i in _ob_pos.size():
		if _ob_kind[i] != K_CAR and _ob_kind[i] != K_PLAYER_CAR:
			continue
		var d := _ob_pos[i] - at
		if absf(d.y) > 2.5 or d.dot(fwd) < 0.8 or d.dot(fwd) > 10.0:
			continue
		var front := -d.dot(_ob_fwd[i]) - _ob_hl[i]
		if front >= 0.0 and front < 5.0 and absf(fwd.dot(_ob_fwd[i])) < 0.3 and _ob_vel[i].length_squared() < 0.64:
			return true
	return false


func _add_ob(p: Vector3, vel: Vector3, fwd: Vector3, hw: float, hl: float, kind: int, id := 0) -> int:
	var i := _ob_pos.size()
	_ob_id.append(id)
	_ob_pos.append(p)
	_ob_vel.append(vel)
	_ob_fwd.append(fwd)
	_ob_hw.append(hw)
	_ob_hl.append(hl)
	_ob_kind.append(kind)
	var k := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0))
	if not _ob_bucket.has(k):
		_ob_bucket[k] = []                 # Array comum: PackedInt32Array dentro de Dictionary é copiado no "as"
	(_ob_bucket[k] as Array).append(i)
	return i


## Caminho que o carro vai fazer nos próximos `look` metros (pontos no centro da faixa dele,
## deslocados `sh` metros para a direita).
func _path(c: RCar, sh: float, look: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var a := c.a
	var b := c.b
	var s := c.s
	var lane := c.lane
	var ri := c.ri
	var rem := look
	if c.tu >= 0.0:
		# curva de rua sem cruzamento: o caminho pedido (sh) também vale na curva
		var street := not net.junctions.has(c.b) and c.nxt != c.a
		var extra := (sh - c.shift) if street else 0.0
		var d_out := net.dir(c.b, c.nxt)
		var here := c.v.global_position
		if absf(extra) > 0.001:
			here += LaneNet.right_of(Vector3(c.v.global_transform.basis.z.x, 0, c.v.global_transform.basis.z.z).normalized()) * extra
		pts.append(here)
		if c.tlen - c.tu > 4.0:
			pts.append(_bez(c, _curve_time(c, (c.tu + c.tlen) * 0.5)))
		pts.append(c.t2 + LaneNet.right_of(d_out) * ((sh - c.turn_shift) if street else 0.0))
		rem -= maxf(c.tlen - c.tu, 0.0)
		a = c.b
		b = c.nxt
		s = c.r_out
		lane = c.lane_out
		var L0 := net.length(a, b)
		pts.append(net.point(a, b, L0, net.lane_off(a, b, lane) + (sh if street else 0.0)))
		rem -= L0 - s
	else:
		var entry := _entry(c)
		if entry:
			pts.append(c.v.global_position)
			pts.append(entry.pts[0])
			pts.append(entry.point_at(minf(look, entry.length)))
			return pts
		pts.append(net.point(a, b, s, c.lat + sh))
		var L := net.length(a, b)
		pts.append(net.point(a, b, L, c.lat + sh))
		rem -= L - s
	var guard := 0
	var keep := sh if c.tu < 0.0 or (not net.junctions.has(c.b) and c.nxt != c.a) else 0.0     # o desvio vale até o próximo cruzamento de verdade
	while rem > 0.0 and guard < 10:
		guard += 1
		if net.junctions.has(b):
			keep = 0.0
		var n := -1
		if c.tu < 0.0 and guard == 1:
			n = c.nxt
		elif ri + 2 < c.route.size() and c.route[ri + 1] == b:
			ri += 1
			n = int(c.route[ri + 1])
		if n < 0 or n == a:
			break
		a = b
		b = n
		lane = mini(lane, net.lanes(a, b) - 1)
		var L2 := net.length(a, b)
		var off := net.lane_off(a, b, lane) + keep
		pts.append(net.point(a, b, minf(L2, 2.0), off))
		pts.append(net.point(a, b, L2, off))
		rem -= L2
	return pts


## O que está no caminho: [distância livre até ele, velocidade dele no meu rumo, tipo, meia
## largura]. Distância 1e9 = caminho livre.
func _scan(c: RCar, sh: float, look: float, narrow := false) -> Array:
	var pts := _path(c, sh, look)
	var best := 1e9
	var bv := 0.0
	var bk := -1
	var bw := 0.9
	var bi := -1
	var lo := pts[0]
	var hi := pts[0]
	for p: Vector3 in pts:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	var my_hw := 0.35 if narrow else c.half_w
	var my_hl := c.v.length * 0.5
	for bz in range(floori((lo.z - 5.0) / 40.0), floori((hi.z + 5.0) / 40.0) + 1):
		for bx in range(floori((lo.x - 5.0) / 40.0), floori((hi.x + 5.0) / 40.0) + 1):
			var arr: Variant = _ob_bucket.get(Vector2i(bx, bz))
			if arr == null:
				continue
			for i: int in arr:
				if i == c.oi:
					continue
				var q := _ob_pos[i]
				var kind := _ob_kind[i]
				var margin := 0.3
				if kind == K_PED or kind == K_PLAYER:
					margin = 0.65
				elif kind == K_CHILD:
					margin = 1.4
				elif narrow:
					margin = 0.0
				var lim := my_hw + _ob_hw[i] + margin
				var arc := 0.0
				for k in pts.size() - 1:
					var A := pts[k]
					var ab := Vector2(pts[k + 1].x - A.x, pts[k + 1].z - A.z)
					var len := ab.length()
					if len < 0.01:
						continue
					var rel := Vector2(q.x - A.x, q.z - A.z)
					var t := rel.dot(ab) / (len * len)
					var tc := clampf(t, 0.0, 1.0)
					var level := lerpf(A.y, pts[k + 1].y, tc)
					if absf(q.y - level) > 2.5:
						arc += len
						continue
					if k == 0 and t <= 0.0:
						# ficou para trás; se está em cima de mim, o de número maior espera o outro sair
						if kind == K_CAR and rel.length() < 2.2 and c.id > _ob_id[i] and 0.0 < best:
							best = 0.0
							bv = 0.0
							bk = kind
							bw = _ob_hw[i]
							bi = _ob_id[i]
						break
					var offset := rel - ab * tc
					var d := offset.length()
					var crossing := false
					if kind >= K_PED and d >= lim and d < lim + 5.0 and t <= 1.0 and _ob_id[i] > 0:
						# Não espera a pessoa entrar na frente do para-choque.
						# Só antecipa se ela realmente caminha rumo à faixa.
						var vel := Vector2(_ob_vel[i].x, _ob_vel[i].z)
						var closing := -offset.dot(vel) / d
						if closing > 0.6:
							var delay := (d - lim) / closing
							var eta := (arc + tc * len - my_hl) / maxf(c.spd, 3.0)
							crossing = delay * vel.length() < _ob_id[i] * 0.01 and delay < minf(2.6, eta + 0.8)
					if d < lim or crossing:
						var sd := Vector3(ab.x, 0, ab.y) / len
						var align := absf(_ob_fwd[i].dot(sd))
						var hl := lerpf(_ob_hw[i] + 0.2, _ob_hl[i], align) if kind <= K_PLAYER_CAR else 0.3
						var free := arc + tc * len - my_hl - hl
						if free < best:
							best = free
							bv = _ob_vel[i].dot(sd) if kind < K_PED else 0.0
							bk = kind
							bw = _ob_hw[i]
							bi = _ob_id[i] if kind == K_CAR else -1
						break
					arc += len
	return [best, bv, bk, bw, bi]


# ------------------------------------------------------------------ dirigir

func _drive(c: RCar, dt: float, near: bool) -> void:
	if not is_instance_valid(c.v):
		return
	c.scan_elapsed += dt
	c.scan_t -= dt
	if c.scan_t <= 0.0:
		c.scan_t = SCAN_DT * (1.0 if near else 2.5) + float(c.id % 5) * 0.004
		_sense(c, near, c.scan_elapsed)
		c.scan_elapsed = 0.0
	else:
		c.gap -= (c.spd - c.lead_v) * dt
		c.stop_gap -= c.spd * dt
		c.nj_dist -= c.spd * dt
	if c.docked:
		_hold(c, dt)
		return
	if c.halt:
		# encostou no local do chamado: freia até parar e fica
		c.spd = maxf(c.spd - 4.5 * dt, 0.0)
		c.v.braking = true
		c.v.speed = c.spd
		c.v.spin_wheels(c.spd * dt)
		c.wait = 0.0
		if c.duty == "":
			c.v.set_signal(-1)                  # vai estacionar à direita
		_advance(c, c.spd * dt)
		_place(c, dt, near)
		return
	# velocidade desejada agora: via, perfil, chuva, curva à frente, manobra
	var v0 := c.v0 * (1.0 - _rain * float(cfg.get("chuva_vel", 0.22)))
	var bcomf := float(c.prof.get("freio", 2.4)) * (1.0 - _rain * 0.2)
	if c.tu >= 0.0:
		v0 = minf(v0, c.turn_v)
	elif c.nxt >= 0 and not _entry(c):
		var L := net.length(c.a, c.b)
		var r_in := minf(net.radius(c.b), L * 0.45)
		var dist := maxf(L - r_in - c.s, 0.0)
		v0 = minf(v0, sqrt(pow(_curve_speed(c.a, c.b, c.nxt, r_in), 2.0) + 2.0 * bcomf * dist))
	if c.bypass:
		v0 = minf(v0, 5.0)
	if c.pull_out:
		v0 = minf(v0, 3.0)
	if c.filtering:
		v0 = minf(v0, float(cfg.get("corredor_moto", {}).get("vel_max", 7.0)))
	if c.yielding:
		v0 = minf(v0, 1.5)
	if c.dock_a >= 0:
		v0 = minf(v0, _approach_dock(c))
	v0 = maxf(v0, 0.5)
	# IDM: acelera até v0, guarda distância em segundos, freia suave para o que vier primeiro
	var amax := float(c.prof.get("acel", 2.0)) * c.k_acc
	var T := float(c.prof.get("tempo", 1.3)) * (1.0 + _rain * 0.35)
	var acc := amax * (1.0 - pow(c.spd / v0, 4.0))
	var root := 2.0 * sqrt(amax * bcomf)
	if c.gap < 1e8:
		# Deixa espaço para atravessar, inclusive quando a pessoa para na pista.
		var clearance := S0
		if c.lead_kind >= K_PED:
			clearance += 1.4 if c.lead_kind == K_CHILD else 0.65
		elif c.bypass and c.lead_kind in [K_STATIC, K_PLAYER_CAR] and c.shift_target < 0:
			clearance = 0.65
		var s_star := clearance + maxf(c.spd * T + c.spd * (c.spd - c.lead_v) / root, 0.0)
		acc -= amax * pow(s_star / maxf(c.gap, 0.3), 2.0)
	if c.stop_gap < 1e8:
		var s_stop := 0.4 + maxf(c.spd * 0.4 + c.spd * c.spd / root, 0.0)
		acc = minf(acc, amax * (1.0 - pow(c.spd / v0, 4.0) - pow(s_stop / maxf(c.stop_gap, 0.3), 2.0)))
	acc = clampf(acc, -9.0, amax)
	# Soltar o freio e retomar leva tempo. Não há corte instantâneo de
	# velocidade ao ouvir uma sirene ou encontrar uma curva de limite menor.
	# Se a folga não basta para uma freada confortável, reage sem demora.
	var closing := maxf(c.spd - c.lead_v, 0.0)
	var danger := closing * closing > 2.0 * bcomf * maxf(c.gap - S0, 0.0) or c.spd * c.spd > 2.0 * bcomf * maxf(c.stop_gap - 0.4, 0.0)
	if acc > c.acc or not danger:
		acc = move_toward(c.acc, acc, (5.0 if acc > c.acc else 9.0) * dt)
	c.acc = acc
	c.spd = maxf(c.spd + acc * dt, 0.0)
	if c.spd <= 0.001:
		c.acc = 0.0
	if c.gap < 0.2 or c.stop_gap < 0.1:
		c.spd = 0.0
	elif c.stop_gap < c.spd * dt:
		c.spd = c.stop_gap / dt
	c.v.braking = acc < -0.9 or c.spd < 0.15
	c.v.speed = c.spd
	var step := c.spd * dt
	c.v.spin_wheels(step)
	if c.spd < 0.3:
		c.wait += dt
		stats["max_espera"] = maxf(float(stats["max_espera"]), c.wait)
	elif c.spd > 2.0:
		c.wait = 0.0
	_advance(c, step)
	_place(c, dt, near)
	_signal(c)


## A seta avisa o que o carro vai fazer: virar, mudar de faixa, contornar ou encostar. Liga uns
## três segundos antes da esquina. Motorista apressado (pouca cortesia) às vezes não dá seta para
## mudar de faixa, mas na conversão todos avisam.
func _signal(c: RCar) -> void:
	if c.tu >= 0.0 and net.junctions.has(c.b):
		return                                  # no meio da curva: fica a seta com que entrou
	var side := 0
	if c.bypass:
		side = 1 if c.shift_target < 0.0 else -1
	elif c.pull_out:
		side = 1
		if absf(c.shift) < 0.25:
			c.pull_out = false
	elif c.yielding or _docking(c):
		side = -1
	elif c.nj >= 0 and c.nj_dist < maxf(22.0, c.spd * 3.2):
		var ang := net.turn_angle(c.nj_in, c.nj, c.nj_out)
		if absf(ang) > 0.6:
			side = 1 if ang > 0.0 else -1
	if side == 0 and c.tu < 0.0:
		var off := net.lane_off(c.a, c.b, c.lane) - c.lat
		if absf(off) > 0.4 and (c.id % 4 != 0 or float(c.prof.get("cortesia", 0.3)) > 0.25):
			side = -1 if off > 0.0 else 1
	c.v.set_signal(side)


# ------------------------------------------------------------------ encostar e sair da vaga

## Marca onde o carro vai encostar. `lat` é a distância do eixo até o meio do carro parado.
func dock(c: RCar, a: int, b: int, s: float, lat: float, hazard := false) -> void:
	c.dock_a = a
	c.dock_b = b
	c.dock_s = s
	c.dock_lat = lat
	c.dock_hazard = hazard
	c.dock_left = 1e9
	c.dock_wait = 0.0
	c.docked = false
	c.pull_out = false
	# com carro parado antes da vaga, só entra depois de passar por ele
	c.dock_slide = 24.0
	if lat > net.lane_off(a, b, 0) + 0.5:
		var back := 0.0
		while back < 18.0 and curb_clear(a, b, s - back, c.v.length + 0.6, c.half_w, c.oi):
			back += 1.5
		c.dock_slide = clampf(back + 4.5, 6.5, 24.0)


## Volta para a faixa (já parado, espera ninguém vir por trás) ou desiste de encostar.
func undock(c: RCar) -> void:
	if c.docked:
		c.pull_out = true
		c.pull_t = 0.0
		return
	c.dock_a = -1
	c.dock_b = -1
	c.shift_target = 0.0


## Distância do eixo até o meio de um carro encostado no meio-fio deste trecho.
func curb_lat(a: int, b: int, half_w: float) -> float:
	return maxf(_graph.hw_of(a, b) * 0.98 - half_w - 0.12, net.lane_off(a, b, 0))


## Últimos metros antes de encostar: já fora da fila, sem contorno nem troca de faixa.
func _docking(c: RCar) -> bool:
	return c.dock_a >= 0 and c.dock_left < c.dock_slide and c.dock_free and not c.bypass


## Metros que faltam pela rota até o ponto de parada (a rua é uma corrente de trechos curtos) e se
## há cruzamento no meio. Guarda em dock_left e dock_free.
func _measure_dock(c: RCar) -> void:
	var before := c.dock_left
	c.dock_left = 1e9
	c.dock_free = true
	var a := c.a
	var d := 0.0
	var k := 0
	if c.tu < 0.0:
		if a == c.dock_a and c.b == c.dock_b:
			c.dock_left = c.dock_s - c.s
			return
		d = net.length(a, c.b) - c.s
	else:
		d = c.tlen - c.tu - c.r_out
	a = c.b
	while d < 95.0 and k < 24:
		k += 1
		var n := _route_node(c, k)
		if n < 0:
			break
		if net.is_junction(a):
			c.dock_free = false
		if a == c.dock_a and n == c.dock_b:
			c.dock_left = d + c.dock_s
			return
		d += net.length(a, n)
		a = n
	if before < 12.0:
		undock(c)                               # o ponto ficou para trás ou a rota mudou


## Vem chegando no ponto de parada: diminui, desliza para o meio-fio e para rente. Devolve a
## velocidade permitida agora.
func _approach_dock(c: RCar) -> float:
	_measure_dock(c)
	var left := c.dock_left
	if left < -2.5:
		undock(c)                               # passou do ponto (contornava alguém): segue
	if c.dock_a < 0 or left > 95.0:
		return 99.0
	if _docking(c):
		c.yielding = false
		c.filtering = false
		c.shift_target = c.dock_lat - net.lane_off(c.a, c.b, c.lane)
	c.stop_gap = minf(c.stop_gap, maxf(left, 0.0))
	# o carro da frente andou para trás, alguém largou um veículo ali: para onde está, em fila dupla
	c.dock_wait = c.dock_wait + 1.0 / Engine.physics_ticks_per_second if c.spd < 0.3 and left < 32.0 and c.dock_free else 0.0
	if c.dock_wait > 14.0:
		c.dock_hazard = true
		c.shift_target = c.shift
	if left < 1.0 and c.spd < 0.5 or c.dock_wait > 14.0:
		c.docked = true
		c.spd = 0.0
		c.acc = 0.0
	return 2.0 + maxf(left, 0.0) * 0.4


## Encostado: fica até o serviço mandar sair, e só entra na faixa quando ninguém vem por trás.
func _hold(c: RCar, dt: float) -> void:
	c.spd = 0.0
	c.v.speed = 0.0
	c.v.braking = c.pull_out
	c.wait = 0.0
	c.blocked = 0.0
	c.v.set_signal(1 if c.pull_out else (Vehicle.HAZARD if c.dock_hazard else 0))
	if not c.pull_out:
		return
	c.pull_t += dt
	if c.pull_t < 1.2 or not (_rear_clear(c, -c.shift, 0.8) or c.pull_t > 25.0):
		return
	c.docked = false
	c.dock_a = -1
	c.dock_b = -1
	c.shift_target = 0.0
	c.scan_t = 0.0


## Lugar `meters` à frente pela rota, sem passar do próximo cruzamento: {a, b, s} ou vazio.
func ahead(c: RCar, meters: float) -> Dictionary:
	var a := c.a
	var b := c.b
	var s := c.s + meters
	for k in range(1, 24):
		var length := net.length(a, b)
		if s <= length:
			return {"a": a, "b": b, "s": s}
		if net.is_junction(b):
			return {}
		s -= length
		var n := _route_node(c, k)
		if n < 0:
			return {}
		a = b
		b = n
	return {}


## Trecho útil do meio-fio de a->b, longe das esquinas e das emendas: Vector2(início, fim).
func curb_span(a: int, b: int, car_length: float) -> Vector2:
	var length := net.length(a, b)
	var half := car_length * 0.5
	return Vector2(maxf(parking._corner_clear(_graph, net, a, b, 3.5 + half), minf(2.8, length * 0.46)),
		length - maxf(parking._corner_clear(_graph, net, b, a, 5.0 + half), minf(2.8, length * 0.46)))


## Primeira vaga livre no meio-fio à frente, até o próximo cruzamento: {a, b, s} ou vazio.
func free_curb(c: RCar, from: float, reach := 60.0, room := 3.4) -> Dictionary:
	var m := from
	while m < from + reach:
		var at := ahead(c, m)
		if at.is_empty():
			return {}
		var span := curb_span(at.a, at.b, c.v.length)
		if at.s >= span.x and at.s <= span.y and curb_clear(at.a, at.b, at.s, c.v.length + room, c.half_w, c.oi):
			return at
		m += 1.5
	return {}


## Nenhum carro parado, destroço ou poste de gente ocupa o meio-fio neste ponto?
func curb_clear(a: int, b: int, s: float, room: float, half_w: float, skip := -1) -> bool:
	var d := net.dir(a, b)
	var r := LaneNet.right_of(d)
	var at := _graph.pos[a] + d * s + r * curb_lat(a, b, half_w)
	at.y = lerpf(_graph.pos[a].y, _graph.pos[b].y, clampf(s / maxf(net.length(a, b), 0.01), 0.0, 1.0))
	for z in range(floori((at.z - 14.0) / 40.0), floori((at.z + 14.0) / 40.0) + 1):
		for x in range(floori((at.x - 14.0) / 40.0), floori((at.x + 14.0) / 40.0) + 1):
			for i: int in _ob_bucket.get(Vector2i(x, z), PackedInt32Array()):
				if i == skip or _ob_kind[i] != K_STATIC and _ob_kind[i] != K_PLAYER_CAR:
					continue
				var rel := _ob_pos[i] - at
				if absf(rel.y) < 3.0 and absf(rel.dot(d)) < room * 0.5 + _ob_hl[i] and absf(rel.dot(r)) < half_w + _ob_hw[i] + 0.15:
					return false
	return true


## O trecho de rua mais perto de `at`, na mão que tem `at` do lado direito (ou na mão `fwd`).
## {a, b, s, d} ou vazio.
func locate(at: Vector3, reach := 45.0, fwd := Vector3.ZERO) -> Dictionary:
	var best := {}
	var score := reach
	for a: int in _graph.nodes_near(at, reach + 120.0):
		for b: int in _graph.car_neighbors(a):
			var d := net.dir(a, b)
			if fwd != Vector3.ZERO and d.dot(fwd) < 0.8:
				continue
			var rel := at - _graph.pos[a]
			if fwd == Vector3.ZERO and rel.dot(LaneNet.right_of(d)) < 0.0:
				continue
			var length := net.length(a, b)
			var s := clampf(rel.dot(d), 0.0, length)
			var p := net.point(a, b, s, 0.0)
			var dist := Vector2(p.x - at.x, p.z - at.z).length() + absf(p.y - at.y) * 2.0
			if dist < score:
				score = dist
				best = {"a": a, "b": b, "s": s, "d": dist}
	return best


## Manda o carro até o trecho a->b, entrando por `a`. Sem retorno na contramão.
func route_through(c: RCar, a: int, b: int) -> bool:
	if c.a == a and c.b == b:
		return true
	var path := _path_ahead(c, a)
	if path.is_empty():
		return false
	path.append(b)
	if path.size() >= 3 and path[path.size() - 3] == b:
		return false                            # só chegaria lá fazendo meia-volta
	if c.tu >= 0.0 and path[1] != c.nxt or path[1] == c.a and _graph.car_neighbors(c.b).size() > 1:
		return false
	c.route = path
	c.ri = 0
	c.nxt = int(path[1])
	return true


func _curve_speed(a: int, b: int, n: int, r_in: float) -> float:
	var ang := absf(net.turn_angle(a, b, n))
	if ang < 0.12:
		return 99.0
	var r := maxf(r_in, 2.0) / tan(minf(ang, 3.0) * 0.5)
	return sqrt(float(cfg.get("curva_acel_lateral", 2.3)) * clampf(r, 2.2, 400.0))


static func wants_bypass(static_lead: bool, blocked: float, dist_line: float, turning: bool, side_gap: float, side_speed: float, lead_gap: float, duty: bool) -> bool:
	## Só assume o contorno quando há espaço para voltar antes do cruzamento.
	## Dois obstáculos lado a lado não são necessariamente o mesmo destroço.
	if not static_lead or turning or dist_line <= maxf(8.0, lead_gap + 12.0):
		return false
	if blocked <= (0.5 if duty else 1.2):
		return false
	return side_gap > maxf(16.0, lead_gap + 12.0) and (side_speed > -0.5 or side_gap > 6.0 * (5.0 - side_speed))


func _sense(c: RCar, near: bool, sdt: float) -> void:
	var look := clampf(c.spd * 3.5 + 14.0, 18.0, 75.0)
	# saindo da vaga olha para a faixa em que vai entrar, não para o carro parado na frente
	var res := _scan(c, c.shift_target if c.pull_out else c.shift, look, c.filtering)
	if int(res[2]) >= K_PED and c.lead_kind < K_PED and float(res[0]) < 25.0:
		stats["preferencia_pedestre"] += 1
	c.gap = res[0]
	c.lead_v = res[1]
	c.lead_kind = res[2]
	c.lead_hw = res[3]
	c.lead_id = res[4]
	# encostando: o carro parado depois da vaga não é fila, o ponto de parada já o respeita
	if _docking(c) and c.lead_kind == K_STATIC and c.gap > c.dock_left - 1.5:
		c.gap = 1e9
	c.stop_gap = 1e9
	var city_lane := _entry(c)
	if city_lane:
		for o: Traffic.Car in city_lane.vehicles:
			var gap := net.length(c.a, c.b) - c.s + o.s - (o.v.length + c.v.length) * 0.5
			if gap < c.gap:
				c.gap = gap
				c.lead_v = o.spd
				c.lead_kind = K_CAR
	_find_junction(c)
	var dist_line := c.nj_dist
	if c.nj >= 0 and dist_line > -0.5 and dist_line < maxf(30.0, c.spd * c.spd / 3.0 + 14.0):
		var j: LaneNet.Junction = net.junctions[c.nj]
		if not _may_enter(c, j, dist_line):
			c.stop_gap = maxf(dist_line - c.v.length * 0.5 - 0.3, 0.0)
	if not near or _docking(c):
		return
	# parado atrás de algo que não vai andar
	var static_lead: bool = c.lead_kind == K_STATIC or (c.lead_kind == K_PLAYER_CAR and absf(c.lead_v) < 0.5)
	# em chamado, fila parada ou carro encostado na frente também se contorna pela contramão
	if c.duty != "" and c.lead_kind == K_CAR and c.lead_v < 2.0:
		static_lead = true
	# atrás de destroço ou de gente parada o tempo conta mesmo se o carro ainda rasteja;
	# só zera quando o caminho abre de verdade (senão a espera oscila e o contorno nunca sai)
	var behind := (static_lead or c.lead_kind == K_PLAYER) and c.gap < (16.0 if c.duty != "" else 12.0)
	if behind and c.spd < (5.0 if c.duty != "" else 4.0):
		c.blocked += sdt
	elif not behind and (c.spd > 3.2 or c.gap > 18.0):
		c.blocked = 0.0
	# buzina conforme a paciência
	c.honk_cd -= sdt
	if c.blocked > float(c.prof.get("buzina", 6.0)) and c.honk_cd <= 0.0:
		c.honk_cd = rng.randf_range(3.0, 7.0)
		stats["buzinas"] += 1
		Bus.noise.emit(c.v.global_position, 26.0, "buzina", c.v)
	# contorna pela esquerda (contramão, se preciso) o que está parado na faixa
	if c.bypass:
		if c.shift_target != 0.0 and absf(c.shift - c.shift_target) < 0.3 and _beside_clear(c):
			c.shift_target = 0.0
		elif c.shift_target == 0.0 and absf(c.shift) < 0.15:
			c.bypass = false
	elif static_lead and c.blocked > (0.5 if c.duty != "" else 1.2) and dist_line > 8.0 and (c.tu < 0.0 or not net.junctions.has(c.b)):
		var ds := -(c.lead_hw + c.half_w + 1.0) - maxf(c.shift, 0.0)
		var side := _scan(c, ds, 110.0)
		if wants_bypass(true, c.blocked, dist_line, false, float(side[0]), float(side[1]), c.gap, c.duty != "") and _rear_clear(c, ds, 1.0):
			c.shift_target = ds
			c.bypass = true
			c.blocked = 0.0
			stats["contornos"] += 1
	# sirene atrás: encosta à direita e quase para
	var yield_now := false
	# A viatura pode sair do mapa entre duas atualizações da lista.
	for entry: Variant in _sirens:
		if not is_instance_valid(entry):
			continue
		var sv := entry as Vehicle
		var rel := sv.global_position - c.v.global_position
		var fwd := c.v.global_transform.basis.z
		if rel.length() < 70.0 and rel.dot(fwd) < 4.0 and sv.global_transform.basis.z.dot(fwd) > 0.3 and absf(sv.speed) > 2.0:
			yield_now = true
	if c.duty != "":
		yield_now = false
		# gente parada na frente da viatura ou da ambulância: depois de um instante ouve a sirene e
		# a buzina e sai para o lado (sem isso o chamado ficava parado atrás de quem estava na rua)
		if (c.lead_kind == K_PED or c.lead_kind == K_CHILD) and c.gap < 5.0 and c.spd < 1.0:
			c.make_way_t += sdt
			if c.make_way_t > 1.5:
				c.make_way_t = 0.0
				_make_way(c)
		else:
			c.make_way_t = 0.0
	if yield_now != c.yielding and not c.bypass:
		c.yielding = yield_now
		c.shift_target = 0.9 if yield_now else 0.0
	# moto no corredor: a fila parou e há duas faixas no mesmo sentido
	if c.moto and not c.bypass and not c.yielding and c.tu < 0.0:
		var filt: Dictionary = cfg.get("corredor_moto", {})
		var nl := net.lanes(c.a, c.b)
		if not c.filtering and nl >= 2 and c.lead_kind == K_CAR and c.gap < 12.0 and c.lead_v < float(filt.get("vel_fila", 4.0)) and dist_line > 14.0:
			var w := net.lane_w(c.a, c.b)
			c.shift_target = -w * 0.5 if c.lane == 0 else w * 0.5
			c.filtering = true
			stats["corredor"] += 1
		elif c.filtering and (nl < 2 or (c.gap > 30.0 and absf(c.shift - c.shift_target) < 0.2 and _beside_clear(c))):
			c.filtering = false
			c.shift_target = 0.0
	# troca de faixa
	c.lc_t -= sdt
	if c.lc_t <= 0.0 and c.tu < 0.0 and not c.bypass and not c.filtering:
		c.lc_t = 0.9 + float(c.id % 7) * 0.05
		_lane_change(c, dist_line)


func _lane_change(c: RCar, dist_line: float) -> void:
	# Na emenda a geometria depende da faixa ocupada. Termine a transição
	# entre os dois canteiros antes de decidir trocar de faixa.
	if _entry(c) or (c.s < 14.0 and _outbound.has(Vector2i(c.a, c.lane))):
		return
	var nl := net.lanes(c.a, c.b)
	if nl < 2:
		c.lane = 0
		return
	c.lane = mini(c.lane, nl - 1)
	var want := c.lane
	var mandatory := false
	if c.dock_a >= 0 and c.dock_left < 90.0 and c.dock_free:
		want = 0
		mandatory = true
	elif c.nj >= 0 and dist_line < 90.0:
		var ang := net.turn_angle(c.nj_in, c.nj, c.nj_out)
		if ang > 0.6:
			want = nl - 1
			mandatory = true
		elif ang < -0.6:
			want = 0
			mandatory = true
	if not mandatory:
		if c.lead_kind == K_CAR and c.gap < maxf(14.0, c.spd * 2.2) and c.lead_v < c.v0 * 0.72:
			want = c.lane + 1 if c.lane + 1 < nl else c.lane - 1     # ultrapassa
		elif c.lane > 0 and c.gap > 40.0 and rng.randf() < 0.4 + float(c.prof.get("cortesia", 0.3)):
			want = c.lane - 1                                           # volta para a direita
	if want == c.lane or dist_line < 9.0:
		return
	var ds := net.lane_off(c.a, c.b, want) - net.lane_off(c.a, c.b, c.lane)
	var need := 5.0 + c.spd * (0.5 if mandatory else 0.9)
	var side := _scan(c, ds, maxf(22.0, c.spd * 2.5))
	if float(side[0]) < need:
		return
	if not _rear_clear(c, ds, 0.6 if mandatory else 1.0 + float(c.prof.get("cortesia", 0.3))):
		return
	c.lane = want
	stats["trocas"] += 1


func _rear_clear(c: RCar, ds: float, k: float) -> bool:
	## Ninguém vindo por trás (ou ao lado) na faixa de destino.
	var p := c.v.global_position
	var f := c.v.global_transform.basis.z
	var r := Vector3(-f.z, 0, f.x)
	for o: RCar in cars:
		if o == c:
			continue
		var rel := o.v.global_position - p
		if absf(rel.x) > 40.0 or absf(rel.z) > 40.0:
			continue
		var along := rel.dot(f)
		if along > 4.0 or along < -(8.0 + o.spd * 1.3 * k):
			continue
		if absf(rel.dot(r) - ds) < 1.7 and o.v.global_transform.basis.z.dot(f) > 0.5:
			return false
	return true


func _make_way(c: RCar) -> void:
	## Quem está a pé na faixa, logo à frente de um carro em chamado, dá um passo para o lado
	## (o lado em que já estava); caído, em atendimento ou se levantando fica onde está.
	Bus.noise.emit(c.v.global_position, 26.0, "buzina", c.v)
	stats["buzinas"] += 1
	if game.npcs == null:
		return
	var fwd := c.v.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var front := c.v.global_position + fwd * c.v.length * 0.5
	for nb: Variant in game.npcs.bodies.values():
		if not is_instance_valid(nb):
			continue
		var body := nb as NpcBody
		var p := body.person
		if p == null or not p.alive() or not p.ride.is_empty() or p.pose == "caido" or p.state == Person.RIDE:
			continue
		if (body.ragdoll and body.ragdoll.active) or body.getting_up():
			continue
		var rel := body.global_position - front
		rel.y = 0.0
		var ahead := rel.dot(fwd)
		var lat := rel.dot(side)
		if ahead < -1.0 or ahead > 6.0 or absf(lat) > c.half_w + 1.0:
			continue
		var out := side if lat >= 0.0 else -side
		p.pos += out * (c.half_w + 1.4 - absf(lat))
		body.global_position = p.pos
		p.fear = maxf(p.fear, 0.4)


func _beside_clear(c: RCar) -> bool:
	## A faixa de origem está livre ao lado e logo à frente (pode voltar do contorno).
	var p := c.v.global_position
	var f := c.v.global_transform.basis.z
	var r := Vector3(-f.z, 0, f.x)
	var back := -c.shift          # para onde fica a faixa (metros para a direita)
	for i in _ob_pos.size():
		if i == c.oi:
			continue
		var rel := _ob_pos[i] - p
		if absf(rel.y) > 2.5 or absf(rel.x) > 30.0 or absf(rel.z) > 30.0:
			continue
		var along := rel.dot(f)
		if along < -(c.v.length * 0.5 + _ob_hl[i] + 1.5) or along > 16.0:
			continue
		var gap := 1.4 if _ob_kind[i] == K_CHILD else 0.65 if _ob_kind[i] >= K_PED else 0.4
		if absf(rel.dot(r) - back) < c.half_w + _ob_hw[i] + gap:
			return false
	return true


# ------------------------------------------------------------------ cruzamento

func _eta(o: RCar, _node: int) -> float:
	return maxf(o.nj_dist, 0.0) / maxf(o.spd, 2.0)


func _held_by(o: RCar, c: RCar) -> bool:
	## o está parado colado atrás de c: não chega ao cruzamento enquanto c não sair da frente,
	## então esperar por ele trava os dois (rua lateral que desemboca colada no outro cruzamento)
	return o.lead_id == c.id and o.spd < 1.0 and o.gap < 6.0


func _may_enter(c: RCar, j: LaneNet.Junction, dist_line: float) -> bool:
	var d_in := net.dir(c.nj_in, c.nj)
	var ang := net.turn_angle(c.nj_in, c.nj, c.nj_out)
	var gap_t := float(c.prof.get("brecha", 4.0))
	var coming: Array = _toward.get(j.node, [])
	var inside: Array = _inside.get(j.node, [])
	var patient := c.wait < 22.0
	# 1) quem manda no cruzamento
	if j.ctrl == "semaforo":
		var st := net.light(j, c.nj_in, time)
		if st == LaneNet.RED:
			# Só o socorro em serviço pode passar, devagar e com a via livre.
			if c.duty == "" or c.spd > 3.0:
				return false
			for o: RCar in coming:
				if o.nj_in != c.nj_in and _eta(o, j.node) < gap_t + 2.0 and not _held_by(o, c):
					return false
			if not inside.is_empty():
				return false
		elif st == LaneNet.YELLOW:
			var free := dist_line - c.v.length * 0.5 - 0.3
			var braking := 3.2 * (1.0 - _rain * 0.2)
			if c.spd < 0.5 or free >= c.spd * 0.25 + c.spd * c.spd / (2.0 * braking):
				return false
	elif j.ctrl == "preferencial":
		var my := int(j.rank.get(c.nj_in, 0))
		if my < j.top:
			if j.stop_sign and c.stopped_j != j.node:
				if c.spd < 0.4 and dist_line < c.v.length * 0.5 + 3.5:
					c.stopped_j = j.node
				else:
					return false
			if patient:
				for o: RCar in coming:
					if o.nj_in == c.nj_in or int(j.rank.get(o.nj_in, 0)) <= my or _held_by(o, c):
						continue
					if _eta(o, j.node) < gap_t or o.wait > 0.0 and o.spd > 0.3:
						return false
	else:
		# ruas iguais: preferência de quem vem pela direita
		if c.wait < 3.0 + float(c.id % 4):
			var right := LaneNet.right_of(d_in)
			for o: RCar in coming:
				if o.nj_in == c.nj_in or _held_by(o, c):
					continue
				var from := _graph.pos[o.nj_in] - _graph.pos[j.node]
				if from.normalized().dot(right) > 0.4 and _eta(o, j.node) < 3.0:
					return false
	# 2) conversão à esquerda: espera brecha de quem vem de frente
	if ang > 0.6 and patient:
		for o: RCar in coming:
			if o.nj_in == c.nj_in or net.dir(o.nj_in, o.nj).dot(d_in) > -0.6:
				continue
			if net.turn_angle(o.nj_in, o.nj, o.nj_out) > 0.6:
				continue
			if j.ctrl == "semaforo" and net.light(j, o.nj_in, time) == LaneNet.RED:
				continue
			if _held_by(o, c):
				continue
			if _eta(o, j.node) < gap_t:
				return false
	# 3) quem já está dentro
	for o: RCar in inside:
		if o == c or o.a == c.nj_in:
			continue
		if _conflict(j, c.nj_in, c.nj_out, o.a, o.j_out):
			return false
	# 4) não fecha o cruzamento: só entra se couber do outro lado
	var ex: Array = _on_edge.get((c.nj << 20) | c.nj_out, [])
	var r_out := minf(j.radius, net.length(c.nj, c.nj_out) * 0.45)
	for o: RCar in ex:
		if o.spd < 1.5 and o.s < r_out + c.v.length + o.v.length * 0.5 + 2.0:
			return false
	return true


func _conflict(j: LaneNet.Junction, in1: int, out1: int, in2: int, out2: int) -> bool:
	if out1 == out2:
		return true
	var p := _graph.pos[j.node]
	var r := j.radius
	var a1 := _arm_pt(p, j.node, in1, r, true)
	var b1 := _arm_pt(p, j.node, out1, r, false)
	var a2 := _arm_pt(p, j.node, in2, r, true)
	var b2 := _arm_pt(p, j.node, out2, r, false)
	return Geometry2D.segment_intersects_segment(a1, b1, a2, b2) != null


func _arm_pt(p: Vector3, node: int, arm: int, r: float, entering: bool) -> Vector2:
	## Ponto na boca do cruzamento, do lado direito de quem entra (ou de quem sai) por esse braço.
	var d := net.dir(node, arm)
	var travel := -d if entering else d
	var q := p + d * r + LaneNet.right_of(travel) * 1.7
	return Vector2(q.x, q.z)


func _leave_junction(c: RCar) -> void:
	if c.in_j >= 0:
		var arr: Array = _inside.get(c.in_j, [])
		arr.erase(c)
		if arr.is_empty():
			_inside.erase(c.in_j)
		c.in_j = -1


# ------------------------------------------------------------------ andar e posicionar

func _advance(c: RCar, dist: float) -> void:
	var guard := 0
	while dist > 0.0 and guard < 6:
		guard += 1
		if c.tu >= 0.0:
			c.tu += dist
			dist = 0.0
			if c.tu >= c.tlen:
				dist = c.tu - c.tlen
				_end_turn(c)
			continue
		var L := net.length(c.a, c.b)
		var entry := _entry(c)
		if entry:
			c.s = minf(L, c.s + dist)
			if c.s >= L:
				_arrivals.append(c)
			return
		var edge_end := L - minf(net.radius(c.b), L * 0.45)
		# Reconfere o sinal no passo em que o para-choque alcança a linha,
		# mesmo entre duas sondagens dos carros distantes. Em trechos muito
		# curtos, o carro pode sair da curva anterior já além do limite do
		# para-choque. Nesse caso segura onde está, sem recuar ou avançar.
		var front_limit := edge_end - c.v.length * 0.5
		if c.s + dist >= front_limit - 0.3 and c.duty == "":
			var j: LaneNet.Junction = net.junctions.get(c.b)
			if j and j.ctrl == "semaforo" and net.light(j, c.a, time) == LaneNet.RED:
				c.s = maxf(c.s, front_limit - 0.3)
				c.spd = 0.0
				c.acc = 0.0
				c.v.speed = 0.0
				c.v.braking = true
				c.scan_t = 0.0
				return
		if c.s + dist < edge_end:
			c.s += dist
			return
		dist -= maxf(edge_end - c.s, 0.0)
		c.s = edge_end
		_start_turn(c)


func _start_turn(c: RCar) -> void:
	if c.nxt < 0:
		_pick_next(c)
	var a := c.a
	var b := c.b
	var n := c.nxt
	var L := net.length(a, b)
	var r_in := minf(net.radius(b), L * 0.45)
	var Ln := net.length(b, n)
	c.r_out = minf(net.radius(b), Ln * 0.45)
	var ang := net.turn_angle(a, b, n)
	var nl := net.lanes(b, n)
	if ang > 0.6:
		c.lane_out = nl - 1
	elif ang < -0.6:
		c.lane_out = 0
	else:
		c.lane_out = mini(c.lane, nl - 1)
	var j: LaneNet.Junction = net.junctions.get(b)
	var keep := c.shift if j == null and n != a else 0.0     # curva de rua: o desvio continua
	c.t0 = net.point(a, b, L - r_in, c.lat + c.shift)
	c.t2 = net.point(b, n, c.r_out, net.lane_off(b, n, c.lane_out) + keep)
	c.turn_shift = keep
	var d1 := net.dir(a, b)
	var d2 := net.dir(b, n)
	if n == a:
		# retorno: faz a volta na ponta da rua
		c.t1 = (c.t0 + c.t2) * 0.5 + d1 * (r_in + _graph.hw_of(a, b) * 1.2)
	else:
		var den := d1.x * d2.z - d1.z * d2.x
		if absf(den) < 0.12:
			c.t1 = (c.t0 + c.t2) * 0.5
		else:
			var w := c.t2 - c.t0
			var t := (w.x * d2.z - w.z * d2.x) / den
			c.t1 = c.t0 + d1 * clampf(t, 0.0, r_in + c.r_out + 12.0)
	c.t1.y = (c.t0.y + c.t2.y) * 0.5
	# A derivada de uma Bézier não é constante. Guarde os comprimentos
	# acumulados para que o velocímetro corresponda ao avanço na curva.
	var len := 0.0
	var prev := c.t0
	c.turn_marks.resize(9)
	for i in range(1, 9):
		var q := _bez(c, float(i) / 8.0)
		len += prev.distance_to(q)
		c.turn_marks[i] = len
		prev = q
	c.tlen = maxf(len, 0.5)
	c.tu = 0.0
	c.turn_v = maxf(_curve_speed(a, b, n, r_in), 2.2)
	if j or n == a:
		c.shift = 0.0
		c.shift_target = 0.0
		c.bypass = false
		c.filtering = false
	if j:
		c.in_j = b
		c.j_out = n
		if not _inside.has(b):
			_inside[b] = []
		(_inside[b] as Array).append(c)
		if j.ctrl == "semaforo" and net.light(j, a, time) == LaneNet.RED and net.light(j, a, time - 1.5) == LaneNet.RED:
			stats["chamado" if c.duty != "" else "vermelho"] += 1
			if OS.has_environment("CV_DEBUG_TRANSITO"):
				print("  [vermelho] #%d %s vel %.1f nj %d (este %d) nj_dist %.1f stop_gap %.1f perto %s rota %d/%d espera %.1f acc %.1f fase %.1f" % [c.id, c.prof_id, c.spd, c.nj, b, c.nj_dist, c.stop_gap, c.v.global_position.distance_to(region.focus) < FAR, c.ri, c.route.size(), c.wait, c.acc, fposmod(time + j.offset, net.cycle())])


func _end_turn(c: RCar) -> void:
	_leave_junction(c)
	c.a = c.b
	c.b = c.nxt
	c.s = c.r_out
	c.tu = -1.0
	c.lane = c.lane_out
	c.lat = net.lane_off(c.a, c.b, c.lane)
	c.stopped_j = -1
	_edge_speed(c)
	_pick_next(c)


func _bez(c: RCar, t: float) -> Vector3:
	var u := 1.0 - t
	return c.t0 * (u * u) + c.t1 * (2.0 * u * t) + c.t2 * (t * t)


func _curve_time(c: RCar, meters: float) -> float:
	if c.turn_marks.is_empty():
		return clampf(meters / maxf(c.tlen, 0.001), 0.0, 1.0)
	var i := clampi(c.turn_marks.bsearch(meters), 1, 8)
	var k := (meters - c.turn_marks[i - 1]) / maxf(c.turn_marks[i] - c.turn_marks[i - 1], 0.0001)
	return (i - 1 + clampf(k, 0.0, 1.0)) / 8.0


func _place(c: RCar, delta: float, near: bool) -> void:
	var at: Vector3
	var d: Vector3
	if c.tu >= 0.0:
		var t := _curve_time(c, c.tu)
		at = _bez(c, t)
		d = (c.t1 - c.t0) * (1.0 - t) + (c.t2 - c.t1) * t
		if not net.junctions.has(c.b) and c.nxt != c.a:
			# curva de rua (sem cruzamento): o desvio pedido (contorno, sirene) vale aqui também
			c.shift = move_toward(c.shift, c.shift_target, 1.6 * delta)
			var dn := Vector3(d.x, 0.0, d.z)
			if dn.length_squared() > 1e-6 and absf(c.shift - c.turn_shift) > 0.001:
				at += LaneNet.right_of(dn.normalized()) * (c.shift - c.turn_shift)
	else:
		# desliza até o centro da faixa e até o desvio pedido
		var want := net.lane_off(c.a, c.b, c.lane)
		c.lat = move_toward(c.lat, want, minf(1.3, c.spd * 0.45) * delta)
		var steer_rate := minf(1.6, c.spd * (1.2 if c.bypass or c.pull_out else (0.75 if c.dock_a >= 0 else 0.6)))
		c.shift = move_toward(c.shift, c.shift_target, steer_rate * delta)
		at = net.point(c.a, c.b, c.s, c.lat + c.shift)
		d = net.dir(c.a, c.b)
		# enquanto muda de lado o carro aponta um pouco para onde vai
		var side := (want - c.lat) + (c.shift_target - c.shift)
		if absf(side) > 0.05 and c.spd > 0.5:
			d = (d + LaneNet.right_of(d) * clampf(side, -1.0, 1.0) * minf(1.4 / maxf(c.spd, 1.4), 0.5)).normalized()
	d.y = 0.0
	if d.length_squared() < 1e-6:
		d = c.v.global_transform.basis.z
	d = d.normalized()
	# Os canteiros têm larguras diferentes. Ajuste os últimos metros da
	# própria pista em vez de trocar a posição lateral ao passar a divisa.
	var blend := 0.0
	if c.tu < 0.0 and not _inbound.is_empty():
		var lane := _entry(c)
		var outgoing := false
		if not lane:
			lane = _outbound.get(Vector2i(c.a, c.lane))
			outgoing = true
		if lane:
			var dist := c.s if outgoing else net.length(c.a, c.b) - c.s
			blend = 1.0 - smoothstep(0.0, 13.0, dist)
			var tangent := lane.tangent_at(0.0)
			var end := lane.pts[-1] + tangent * dist if outgoing else lane.pts[0] - tangent * dist
			at = at.lerp(end, blend)
			d = d.lerp(tangent, blend)
	var y := region._ground(Vector3(at.x, at.y + 1.0, at.z), near)
	# viaduto e túnel: longe do jogador a consulta devolve o terreno, lá embaixo ou lá em cima
	if absf(y - at.y) > 2.5:
		y = at.y
	y *= 1.0 - blend
	var yaw := atan2(d.x, d.z)
	var cur := c.v.rotation.y
	c.v.global_position = Vector3(at.x, y, at.z)
	c.v.rotation.y = lerp_angle(cur, yaw, clampf(delta * 9.0, 0.0, 1.0))
	c.v.steer = clampf(angle_difference(cur, yaw) * 4.0, -0.5, 0.5)
