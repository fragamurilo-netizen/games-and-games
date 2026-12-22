class_name Traffic
extends Node3D
## Trânsito da cidade. Carros, táxis, viaturas e ônibus andam pelas faixas da RoadNet com o modelo
## de motorista inteligente (IDM: distância segura, aceleração e freio suaves), respeitam semáforo
## (verde/amarelo/vermelho), PARE e preferencial, não entram no cruzamento se outra conversão
## conflitante está lá dentro, trocam de faixa quando precisam virar, freiam para pedestres e para o
## carro do jogador. Entram e saem pelas pontas do mapa. Ônibus seguem a linha e param nos pontos;
## táxis atendem o jogador (aceno com T). Carros estacionados ficam nas vagas.

signal bus_at_stop(bus: Vehicle, stop: Dictionary)
signal taxi_arrived(taxi: Vehicle)

const LOOK_AHEAD := 60.0

class Car:
	var v: Vehicle
	var edge := -1
	var s := 0.0
	var spd := 0.0
	var v0 := 13.0
	var path: Array = []         # próximas arestas planejadas
	var lc_from := -1            # troca de faixa: aresta antiga
	var lc_t := 1.0
	var in_inter := -1
	var stopped_t := 0.0
	var pending_dt := 0.0
	var wait_t := 0.0            # parado de propósito (ponto de ônibus, passageiro)
	var line: Dictionary = {}
	var next_stop := 0
	var service_stop := {}        # ponto da ocorrência no grafo da área inicial
	var taxi_job := {}           # {state: "indo_buscar"/"levando", target_edge, target_s}
	var blocked := 0.0
	var obstacle_d := 1e9
	var obstacle_t := 0.0
	var life := 0.0
	var gone := false
	var reason := ""
	var committed := -1          # já passou a retenção com sinal aberto
	var stop_done := -1          # aresta onde já cumpriu o PARE


var net: RoadNet
var city: CityBuilder.Result
var cars: Array = []
var parked: Array = []           # Vehicle estacionados
var wrecks: Array = []           # [Vehicle, hora] tirados do trânsito por batida
var time := 0.0
var target_cars := 34
var target_taxis := 4
var rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _bus_t: Dictionary = {}
var focus := Vector3.ZERO        # onde está a câmera (para checagens caras só por perto)
var _probe_shapes: Dictionary = {}  # largura (dm) -> BoxShape3D do sensor à frente
var night := false
var _weights: Array = []         # [id, peso] dos modelos que andam no trânsito
var _weight_sum := 0.0
var _flow: Dictionary = {}
var region_flow: RegionTraffic
var outlets: Dictionary = {}  # faixa de saída -> origem, destino e faixa no grafo regional


func setup(res: CityBuilder.Result, frame := Callable()) -> void:
	city = res
	net = res.net
	rng.seed = int(DB.cfg("semente", 2026)) + 11
	var tr: Dictionary = res.def.get("transito", {})
	target_cars = int(tr.get("carros", 34))
	target_taxis = int(tr.get("taxis", 4))
	var flow := FileAccess.open("res://data/traffic/fluxo.json", FileAccess.READ)
	if flow:
		_flow = JSON.parse_string(flow.get_as_text())
	for ln in res.bus_lines:
		_bus_t[ln["id"]] = rng.randf_range(5.0, float(ln["intervalo"]) * 0.6)
	if frame.is_valid():
		# O carregamento em etapas também prepara quem vai entrar pelas pontas da cidade.
		# Um molde por thread livre, sem criar carros invisíveis nem mudar as escolhas do trânsito.
		var services: Dictionary = tr.get("servicos", {})
		await VehicleCache.prepare_all(DB.vehicles.values().filter(func(def: Dictionary) -> bool:
			return float(def.get("transito", 0.0)) > 0.0 or int(services.get(def.id, def.get("frota_cidade", 0))) > 0), frame)
	await _spawn_parked(frame)
	# carros já espalhados pela cidade no começo
	for i in _target_for(Clock.hour_f(), Clock.is_weekend()):
		_spawn_anywhere(_pick_kind())
		if frame.is_valid() and i % 6 == 5:
			await frame.call()
	for i in target_taxis:
		_spawn_anywhere("taxi")
	_spawn_anywhere("viatura")
	_spawn_anywhere("viatura")
	for ln in res.bus_lines:
		_spawn_bus(ln, true)


## A mesma curva horária das vias regionais, com circulação residual no centro à noite.
## A frota diminui por saídas naturais, sem apagar carros para obedecer à meta.
func _target_for(hour: float, weekend: bool) -> int:
	var hours: Array = _flow.get("por_hora", [])
	if hours.size() < 24:
		return target_cars
	var i := floori(hour) % 24
	var demand := lerpf(float(hours[i]), float(hours[(i + 1) % 24]), hour - floorf(hour))
	if weekend:
		demand = lerpf(demand, minf(demand, 0.75), 0.6)
		if hour <= 10.0 or hour >= 20.0:
			demand *= float(_flow.get("fim_de_semana", 0.7))
	return roundi(target_cars * (0.30 + 1.20 * clampf(demand, 0.0, 1.0)))


func _pick_kind() -> String:
	## Sorteio pelo peso de trânsito de cada modelo (data/vehicles*, "transito"): carro popular
	## aparece muito, cupê esportivo e caminhão truck aparecem pouco.
	if _weights.is_empty():
		for id in DB.vehicles:
			var w := float((DB.vehicles[id] as Dictionary).get("transito", 0.0))
			if w > 0.0:
				_weights.append([id, w])
				_weight_sum += w
	if _weights.is_empty():
		return "sedan"
	var r := rng.randf() * _weight_sum
	for e: Array in _weights:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return _weights[-1][0]


func _service_fleet() -> void:
	## Veículos de serviço que circulam sempre (ambulância, coleta de lixo, polícia, carro-forte):
	## quantos de cada um vêm de "frota_cidade" no modelo, ou de "transito.servicos" da cidade.
	var want: Dictionary = (city.def.get("transito", {}) as Dictionary).get("servicos", {}).duplicate()
	for id in DB.vehicles:
		var n := int((DB.vehicles[id] as Dictionary).get("frota_cidade", 0))
		if n > 0 and not want.has(id):
			want[id] = n
	var have := {}
	for c: Car in cars:
		if is_instance_valid(c.v):
			have[c.v.kind] = int(have.get(c.v.kind, 0)) + 1
	for id in want:
		if int(have.get(id, 0)) < int(want[id]):
			var entry := _open_entry()
			if entry >= 0:
				_spawn(id, entry, 0.5)
				return


func _color_for(kind: String) -> Color:
	var d: Dictionary = DB.vehicles.get(kind, {})
	var cs: Array = d.get("cores", ["#cccccc"])
	return DB.col(cs[rng.randi() % cs.size()])


func make_vehicle(kind: String, col := Color(-1, 0, 0), extra := {}) -> Vehicle:
	var d: Dictionary = DB.vehicles.get(kind, DB.vehicles.get("sedan", {}))
	var v := Vehicle.new()
	v.setup(d, _color_for(kind) if col.r < 0.0 else col, extra)
	add_child(v)
	return v


# ------------------------------------------------------------------ estacionados

func _spawn_parked(frame: Callable) -> void:
	var occ := float(city.def.get("estacionamento", {}).get("ocupacao", 0.45))
	for spot in city.parking:
		if rng.randf() > occ:
			continue
		var kind := _pick_kind()
		# vaga de rua: só carro de passeio e moto que caibam nela
		for k in 12:
			var vd: Dictionary = DB.vehicles.get(kind, {})
			if vd.get("classe", "") in ["carro", "moto"] and float(vd.get("comp", 4.0)) <= 5.4:
				break
			kind = _pick_kind()
		if DB.vehicles.get(kind, {}).get("classe", "") == "moto" and rng.randf() < 0.5:
			kind = "hatch"
		var v := make_vehicle(kind)
		v.global_position = spot["pos"]
		v.rotation.y = spot["yaw"]
		v.set_mode(Vehicle.PARKED)
		parked.append(v)
		if frame.is_valid() and parked.size() % 6 == 0:
			await frame.call()
	# viaturas no pátio da delegacia
	for b: Building in city.buildings:
		if "policia" in b.tags:
			var front: Vector3 = b.entrance_world
			for k in 2:
				var v := make_vehicle("viatura")
				var side := b.global_transform.basis.x
				v.global_position = front + side * (11.0 + k * 2.6) + b.global_transform.basis.z * 2.0
				v.global_position.y = CityBuilder.CURB_H
				v.rotation.y = b.rotation.y + PI * 0.5
				v.set_mode(Vehicle.PARKED)
				parked.append(v)


# ------------------------------------------------------------------ criação

## A margem de tela protege também curvas da câmera e zoom afastado.
func _observed(pos: Vector3) -> bool:
	if pos.distance_squared_to(focus) < 80.0 * 80.0:
		return true
	if not is_inside_tree():
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(pos):
		return false
	return get_viewport().get_visible_rect().grow(112.0).has_point(cam.unproject_position(pos + Vector3.UP))


func _open_entry() -> int:
	if net.entries.is_empty():
		return -1
	var start := rng.randi_range(0, net.entries.size() - 1)
	for i in net.entries.size():
		var id: int = net.entries[(i + start) % net.entries.size()]
		var e: RoadNet.Edge = net.edges[id]
		if _free_at(id, 0.5, 16.0) and not _observed(e.point_at(0.5)):
			return id
	return -1


func _free_at(edge: int, s: float, gap: float) -> bool:
	var e: RoadNet.Edge = net.edges[edge]
	for c: Car in e.vehicles:
		if absf(c.s - s) < gap:
			return false
	return true


func _spawn_anywhere(kind: String) -> Car:
	for tries in 30:
		var e: RoadNet.Edge = net.edges[rng.randi() % net.edges.size()]
		if e.kind != 0 or e.length < 20.0:
			continue
		var s := rng.randf_range(5.0, e.length - 15.0)
		if _free_at(e.id, s, 12.0):
			return _spawn(kind, e.id, s)
	return null


## O veículo e sua tripulação continuam os mesmos na divisa.
func receive_from_region(v: Vehicle, lane: RoadNet.Edge, spd: float) -> void:
	v.reparent(self, true)
	var c := Car.new()
	c.v = v
	c.edge = lane.id
	c.spd = spd
	c.v0 = lane.speed * rng.randf_range(0.82, 1.08)
	c.life = 0.01
	lane.vehicles.append(c)
	cars.append(c)


func _spawn(kind: String, edge: int, s: float, extra := {}) -> Car:
	var c := Car.new()
	c.v = make_vehicle(kind, Color(-1, 0, 0), extra)
	c.v.set_mode(Vehicle.AI)
	c.edge = edge
	c.s = s
	var e: RoadNet.Edge = net.edges[edge]
	c.v0 = e.speed * rng.randf_range(0.82, 1.08)
	c.spd = minf(c.v0 * 0.6, sqrt(4.2 * maxf(0.0, e.length - s - CityBuilder.STOP_BACK - 0.5 * c.v.length)))
	e.vehicles.append(c)
	cars.append(c)
	_place(c)
	c.v.set_lights(night)
	if kind == "viatura" or c.v.service == "policia":
		c.v.is_police = true
	return c


func _spawn_bus(ln: Dictionary, anywhere := false) -> void:
	var path: Array = ln["path"]
	if path.is_empty():
		return
	var start := 0
	var s := 2.0
	if anywhere:
		start = rng.randi() % maxi(path.size() / 2, 1)
		while (net.edges[path[start]] as RoadNet.Edge).kind != 0 and start < path.size() - 1:
			start += 1
		s = (net.edges[path[start]] as RoadNet.Edge).length * 0.3
	if not anywhere and _observed((net.edges[path[start]] as RoadNet.Edge).point_at(s)):
		_bus_t[ln["id"]] = 3.0
		return
	if not _free_at(path[start], s, 16.0):
		return
	var c := _spawn("onibus", path[start], s, {"letreiro": "%s  %s" % [ln["id"], (ln["nome"] as String).get_slice("·", 1).strip_edges().to_upper()]})
	c.v.is_bus = true
	c.line = ln
	c.path = path.slice(start + 1)
	c.v0 = 11.0
	# próximo ponto ainda à frente
	c.next_stop = 0
	var stops: Array = ln["stops"]
	while c.next_stop < stops.size() and not (c.path.has(stops[c.next_stop]["edge"]) or (stops[c.next_stop]["edge"] == c.edge and stops[c.next_stop]["s"] > c.s)):
		c.next_stop += 1


# ------------------------------------------------------------------ laço

var _held_dt := 0.0
var _held_frame := -1
var _held_tick := -1


func _physics_process(delta: float) -> void:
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
	time += delta
	_update_signals()
	for c: Car in cars:
		if c.gone:
			continue
		c.pending_dt += delta
		# Trânsito distante anda pelo mesmo grafo em passos de até 1/15 s.
		# Veículos de serviço e os próximos ao jogador mantêm a precisão normal.
		if c.v.mode == Vehicle.AI and c.taxi_job.is_empty() and c.v.service == "" and not c.v.is_bus and not c.v.is_police and c.v.global_position.distance_squared_to(focus) > 150.0 * 150.0:
			if c.pending_dt < 0.066 and (c.v.get_instance_id() + Engine.get_physics_frames()) % 4 != 0:
				continue
		_drive(c, c.pending_dt)
		c.pending_dt = 0.0
	_cleanup()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 1.2
		_maintain()
	for ln in city.bus_lines:
		_bus_t[ln["id"]] = float(_bus_t[ln["id"]]) - delta
		if float(_bus_t[ln["id"]]) <= 0.0:
			_bus_t[ln["id"]] = float(ln["intervalo"])
			_spawn_bus(ln)


func _maintain() -> void:
	# carro batido some depois de um tempo, longe da câmera (o reboque levou)
	var keep_w: Array = []
	for w: Array in wrecks:
		var wv: Vehicle = w[0]
		if not is_instance_valid(wv):
			continue
		if wv.mode == Vehicle.PARKED and time - float(w[1]) > 90.0 and not _observed(wv.global_position):
			wv.queue_free()
			continue
		keep_w.append(w)
	wrecks = keep_w
	var n_car := 0
	var n_taxi := 0
	for c: Car in cars:
		if c.v.is_taxi:
			n_taxi += 1
		elif not c.v.is_bus and not c.v.is_police and c.v.service == "":
			n_car += 1
	_service_fleet()
	var target := _target_for(Clock.hour_f(), Clock.is_weekend())
	for i in mini(maxi(target - n_car, 0) + maxi(target_taxis - n_taxi, 0), 2):
		var entry := _open_entry()
		if entry < 0:
			break
		var taxi := n_taxi < target_taxis
		_spawn("taxi" if taxi else _pick_kind(), entry, 0.5)
		if taxi:
			n_taxi += 1


func _cleanup() -> void:
	var keep: Array = []
	for c: Car in cars:
		if c.gone:
			_leave_edge(c)
			if c.in_inter >= 0:
				(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(c.v.get_instance_id())
			if is_instance_valid(c.v) and c.v.mode == Vehicle.AI and c.v.get_parent() == self:
				c.v.queue_free()
		else:
			keep.append(c)
	cars = keep


func _leave_edge(c: Car) -> void:
	if c.edge >= 0:
		(net.edges[c.edge] as RoadNet.Edge).vehicles.erase(c)


func _update_signals() -> void:
	for hi in city.signal_heads.size():
		var h: Dictionary = city.signal_heads[hi]
		var it: RoadNet.Inter = net.inters[h["inter"]]
		var st := net.signal_state(it, h["axis"], time)
		SignalPoles.set_light(h.lens, st)


# ------------------------------------------------------------------ dirigir um carro

## Sinal paralelo ao percurso do pedestre. Só vale na calçada de partida.
func pedestrian_signal(at: Vector3, fwd: Vector3) -> int:
	if not net or fwd.length_squared() < 0.01:
		return -1
	var axis := 0 if absf(fwd.x) > absf(fwd.z) else 1
	var dir := signf(fwd.x if axis == 0 else fwd.z)
	for it: RoadNet.Inter in net.inters:
		if not it.lights:
			continue
		var d := Vector2(at.x, at.z) - it.pos
		var curb := -d[axis] * dir - it.half[axis]
		var side := absf(d[1 - axis]) - it.half[1 - axis]
		if curb >= -0.03 and curb <= 4.5 and side >= -0.2 and side <= 7.0:
			return net.signal_state(it, axis, time)
	return -1


func crossing_risk(at: Vector3, fwd: Vector3, waiting: bool, meters: float, pace: float) -> int:
	if not net or not net.bounds.grow(55.0).has_point(Vector2(at.x, at.z)):
		return 0
	var risk := 0
	for c: Car in cars:
		if c.gone or c.spd < 0.9 or not is_instance_valid(c.v):
			continue
		var rel := c.v.global_position - at
		if rel.length_squared() > 55.0 * 55.0:
			continue
		var velocity := c.v.global_transform.basis.z * c.spd
		var next_risk := Intent.vehicle_risk(rel, velocity, fwd, waiting, meters, pace, c.v.width * 0.5, c.v.length * 0.5)
		if absi(next_risk) > absi(risk):
			risk = next_risk
		if absi(risk) == 2:
			break
	return risk


func _next_edge(c: Car) -> int:
	if not c.path.is_empty():
		return c.path[0]
	var e: RoadNet.Edge = net.edges[c.edge]
	if e.next.is_empty():
		return -1
	if c.v.is_bus:
		return -1
	# escolha aleatória respeitando a faixa: mais chance de seguir reto
	var opts: Array = []
	var weights: Array = []
	for nx in e.next:
		var ne: RoadNet.Edge = net.edges[nx]
		# Se o limite do mapa estiver em vista, prefira continuar pelo bairro.
		if e.next.size() > 1 and ne.kind == 1 and not ne.next.is_empty():
			var out: RoadNet.Edge = net.edges[ne.next[0]]
			if out.exit and not outlets.has(out.id) and _observed(out.pts[-1]):
				continue
		opts.append(nx)
		weights.append(3.0 if ne.turn == "reto" else 1.0)
	if opts.is_empty():
		c.path.append(e.next[0])
		return e.next[0]
	var tot := 0.0
	for w in weights:
		tot += w
	var r := rng.randf() * tot
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			c.path.append(opts[i])
			return opts[i]
	c.path.append(opts[0])
	return opts[0]


static func stop_duration(boarding: int, leaving: int, rain: float) -> float:
	## A porta de saída funciona ao mesmo tempo que a de entrada.
	## Na chuva demora um pouco mais para subir e guardar o guarda-chuva.
	var flow := maxf(1.35 * boarding, 0.95 * leaving)
	return minf(5.0 + flow * (1.0 + 0.25 * rain), 22.0)


func _can_merge(c: Car, lane: RoadNet.Edge) -> bool:
	for other: Car in lane.vehicles:
		var gap := absf(other.s - c.s) - (c.v.length + other.v.length) * 0.5
		var closing := c.spd - other.spd if other.s >= c.s else other.spd - c.spd
		if gap < 3.0 + maxf(0.0, closing) * 1.8:
			return false
	return true


func _bend_speed(conn: RoadNet.Edge) -> float:
	# Estima o raio pelo comprimento de um quarto de círculo.
	return minf(conn.speed, sqrt(2.7 * maxf(2.0, conn.length * 2.0 / PI)))


func _drive(c: Car, delta: float) -> void:
	if not is_instance_valid(c.v) or c.v.mode != Vehicle.AI:
		c.gone = true
		return
	if c.v.has_meta("boarding"):
		c.spd = 0.0
		c.v.speed = 0.0
		c.v.set_brake(true)
		return
	c.life += delta
	var e: RoadNet.Edge = net.edges[c.edge]
	# troca de faixa planejada (o caminho pede a faixa vizinha)
	if not c.path.is_empty() and e.siblings.has(c.path[0]) and c.lc_t >= 1.0:
		var target: int = c.path[0]
		if _can_merge(c, net.edges[target]):
			_leave_edge(c)
			c.lc_from = c.edge
			c.edge = target
			c.lc_t = 0.0
			c.path.pop_front()
			e = net.edges[c.edge]
			e.vehicles.append(c)
	if c.lc_t < 1.0:
		c.lc_t = minf(c.lc_t + delta / 2.2, 1.0)
	# parado de propósito
	if c.wait_t > 0.0:
		c.wait_t -= delta
		c.spd = 0.0
		c.v.speed = 0.0
		c.v.set_brake(true)
		_place(c)
		return
	var gap := INF
	var lead_v := 0.0
	c.reason = ""
	# 1) carro da frente na mesma aresta
	for o: Car in e.vehicles:
		if o != c and o.s > c.s:
			var g := o.s - c.s - (o.v.length + c.v.length) * 0.5
			if g < gap:
				gap = g
				lead_v = o.spd
				c.reason = "fila"
	# Enquanto cruza a faixa, a traseira ainda ocupa a faixa anterior.
	for sibling in e.siblings:
		for o: Car in (net.edges[sibling] as RoadNet.Edge).vehicles:
			if o.lc_from == c.edge and o.lc_t < 0.65 and o.s > c.s:
				var g := o.s - c.s - (o.v.length + c.v.length) * 0.5
				if g < gap:
					gap = g
					lead_v = o.spd
					c.reason = "troca_faixa"
	# 2) olhando adiante pelas próximas arestas (e semáforo/cruzamento)
	var dist := e.length - c.s
	var nx := _next_edge(c)
	var merging := e.siblings.has(nx)
	if gap == INF and nx >= 0 and not merging:
		var acc := dist
		var k := 0
		var cur := nx
		while acc < LOOK_AHEAD and cur >= 0 and k < 4:
			var ce: RoadNet.Edge = net.edges[cur]
			var best := INF
			var bv := 0.0
			for o: Car in ce.vehicles:
				if o != c:
					var g := acc + o.s - (o.v.length + c.v.length) * 0.5
					if g < best:
						best = g
						bv = o.spd
			if best < INF:
				gap = best
				lead_v = bv
				c.reason = "fila_adiante"
				break
			acc += ce.length
			k += 1
			# Mesmo sem destino planejado já sabemos em que faixa a conversão termina.
			cur = c.path[k] if k < c.path.size() else -1
			if cur < 0 and ce.kind == 1 and not ce.next.is_empty():
				cur = ce.next[0]
			if ce.siblings.has(cur):
				break
	# 3) Meça a distância até a faixa pintada a partir do para-choque.
	var stop_d := dist - CityBuilder.STOP_BACK - 0.5 * c.v.length
	var limit := INF
	if e.kind == 0 and nx >= 0 and (merging or e.to_inter >= 0) and dist < LOOK_AHEAD:
		var why := "aguarda_faixa" if merging else _may_enter(c, e, net.edges[nx], stop_d)
		if why != "":
			limit = maxf(stop_d, 0.0)
			# O IDM deixa 2,2 m livres. Mire 1,6 m além para reter 60 cm antes da linha.
			if limit + 1.6 < gap:
				gap = limit + 1.6
				lead_v = 0.0
				c.reason = why
	# 4) Continue pela avenida regional se a faixa correspondente estiver livre.
	var transfer := false
	if nx < 0 and (e.exit or c.v.is_bus) and dist < LOOK_AHEAD:
		if outlets.has(e.id) and is_instance_valid(region_flow) and c.line.is_empty() and c.taxi_job.is_empty() and c.service_stop.is_empty():
			transfer = region_flow.can_receive(outlets[e.id], c.v.length)
			if not transfer:
				limit = minf(limit, dist)
				if dist < gap:
					gap = dist
					lead_v = 0.0
					c.reason = "fila_divisa"
		elif _observed(e.pts[-1]) or (dist < 6.0 and _observed(c.v.global_position)):
			if dist < gap:
				gap = dist
				lead_v = 0.0
				c.reason = "terminal"
		elif dist < 2.5 or (c.v.is_bus and dist < CityBuilder.STOP_BACK + 1.0):
			c.gone = true
			return
	# 5) ônibus: ponto
	if c.v.is_bus and c.line.has("stops"):
		var stops: Array = c.line["stops"]
		if c.next_stop < stops.size():
			var st: Dictionary = stops[c.next_stop]
			if int(st["edge"]) == c.edge:
				var d_stop := float(st["s"]) - c.s
				# +2: o IDM para a s0 (2,2 m) do alvo; assim o ônibus encosta no ponto mesmo
				if d_stop + 2.0 < gap:
					gap = maxf(d_stop + 2.0, 0.0)
					lead_v = 0.0
					c.reason = "ponto"
				if d_stop < 1.0 and c.spd < 0.6:
					c.next_stop += 1
					# Somente esta visita recebe os totais, sem mudar o ponto da linha.
					var visit := st.duplicate()
					bus_at_stop.emit(c.v, visit)
					var rain := Weather.current.rain if Weather.current else 0.0
					c.wait_t = stop_duration(visit.get("embarques", 0), visit.get("desembarques", 0), rain)
					c.spd = 0.0
					c.v.set_brake(true)
					_place(c)
					return
	# 6) Táxis e veículos de emergência param no destino combinado.
	var stop := c.service_stop if not c.service_stop.is_empty() else c.taxi_job
	if stop.has("edge") and int(stop["edge"]) == c.edge:
		var d_t := float(stop["s"]) - c.s
		if d_t + 2.0 < gap:
			gap = maxf(d_t + 2.0, 0.0)
			lead_v = 0.0
			c.reason = "passageiro" if c.service_stop.is_empty() else "ocorrencia"
		if d_t < 1.0 and c.spd < 0.5:
			if not c.service_stop.is_empty():
				c.service_stop["chegou"] = true
				c.wait_t = 600.0
			else:
				c.taxi_job.erase("edge")
				c.wait_t = 0.5
				taxi_arrived.emit(c.v)
	# 7) obstáculo físico (pedestre, jogador, carro do jogador) — só perto da câmera
	c.obstacle_t -= delta
	if c.obstacle_t <= 0.0:
		c.obstacle_t = 0.18
		c.obstacle_d = _probe(c) if c.v.global_position.distance_to(focus) < 90.0 else 1e9
	if c.obstacle_d < gap:
		gap = c.obstacle_d
		lead_v = 0.0
		c.reason = "obstaculo"
	# IDM
	var v0 := minf(c.v0, e.speed * 1.05)
	if e.kind == 1:
		v0 = minf(v0, e.speed if e.turn == "reto" else _bend_speed(e))
	var a_max := 1.6 if not c.v.is_bus else 1.0
	var wet := Weather.current.rain if Weather.current else 0.0
	v0 *= 1.0 - 0.2 * wet
	# Ônibus carrega gente em pé, por isso antecipa mais as paradas.
	var b_comf := (1.9 if c.v.is_bus else 2.6) * (1.0 - 0.2 * wet)
	# Desacelere ainda na reta, com mais antecedência em pista molhada.
	if e.kind == 0 and nx >= 0 and not merging and dist < LOOK_AHEAD:
		var conn: RoadNet.Edge = net.edges[nx]
		if conn.turn != "reto":
			var bend := _bend_speed(conn) * (1.0 - 0.2 * wet)
			v0 = minf(v0, sqrt(bend * bend + 1.3 * b_comf * maxf(0.0, dist - 2.0)))
	if c.lc_t < 1.0:
		v0 = minf(v0, maxf(1.0, (dist - 1.5) / maxf(0.1, 2.2 * (1.0 - c.lc_t))))
	var s0 := 2.2
	var T := (1.5 if c.v.is_bus else 1.25) * (1.0 + 0.35 * wet)
	var acc_free := 1.0 - pow(c.spd / maxf(v0, 0.1), 4.0)
	var acc_int := 0.0
	if gap < INF:
		var dv := c.spd - lead_v
		var s_star := s0 + maxf(0.0, c.spd * T + c.spd * dv / (2.0 * sqrt(a_max * b_comf)))
		acc_int = pow(s_star / maxf(gap, 0.1), 2.0)
	var a := a_max * (acc_free - acc_int)
	a = clampf(a, -9.0, a_max)
	c.spd = maxf(c.spd + a * delta, 0.0)
	if gap < 0.3:
		c.spd = 0.0
	c.v.set_brake(a < -0.8 or c.spd < 0.2)
	if c.spd < 0.2:
		c.stopped_t += delta
	else:
		c.stopped_t = 0.0
	# preso há muito tempo longe da câmera: some (evita engarrafamento eterno)
	if c.stopped_t > 45.0 and not c.v.is_bus and c.taxi_job.is_empty() and c.service_stop.is_empty() and not _observed(c.v.global_position):
		c.gone = true
		return
	var travel := c.spd * delta
	if travel > limit:
		travel = limit
		c.spd = 0.0
		c.v.set_brake(true)
	if c.lc_t < 1.0:
		travel = minf(travel, maxf(0.0, dist - 0.1))
		c.spd = travel / maxf(delta, 0.0001)
	if e.kind == 0 and not merging and travel > stop_d and travel > 0.0 and limit == INF:
		c.committed = e.id
	c.obstacle_d -= travel
	c.s += travel
	c.v.speed = c.spd
	c.v.spin_wheels(c.spd * delta)
	# passa para a próxima aresta
	while c.s >= e.length:
		var nxt := _next_edge(c)
		if nxt < 0 or e.siblings.has(nxt):
			if transfer:
				c.s = e.length
				_place(c)
				region_flow.receive_from_city(c.v, outlets[e.id], c.spd)
				c.gone = true
				return
			c.s = e.length
			c.spd = 0.0
			c.v.speed = 0.0
			if nxt < 0 and e.exit and not outlets.has(e.id) and not _observed(e.pts[-1]):
				c.gone = true
			break
		c.s -= e.length
		_leave_edge(c)
		if c.in_inter >= 0:
			(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(c.v.get_instance_id())
			c.in_inter = -1
		c.edge = nxt
		c.committed = -1
		c.stop_done = -1
		c.path.pop_front()
		c.lc_t = 1.0
		e = net.edges[c.edge]
		e.vehicles.append(c)
		if e.kind == 1:
			c.in_inter = e.inter
			(net.inters[e.inter] as RoadNet.Inter).occupants[c.v.get_instance_id()] = e.id
	_place(c)
	_signal(c, nx)


## Seta antes da conversão, na troca de faixa e ao encostar no ponto ou para o passageiro.
func _signal(c: Car, nx: int) -> void:
	var e: RoadNet.Edge = net.edges[c.edge]
	if e.kind == 1:
		return                                  # dentro do cruzamento: fica a seta com que entrou
	var side := 0
	if c.reason == "ponto" or c.reason == "passageiro":
		side = -1
	elif c.lc_t < 1.0 and c.lc_from >= 0:
		var from: RoadNet.Edge = net.edges[c.lc_from]
		var left := c.v.global_transform.basis.x
		side = 1 if (e.point_at(c.s) - from.point_at(minf(c.s, from.length))).dot(left) > 0.0 else -1
	elif nx >= 0 and e.length - c.s < maxf(24.0, c.spd * 3.2):
		var ahead: RoadNet.Edge = net.edges[nx]
		if ahead.kind == 1 and ahead.turn != "reto":
			side = 1 if ahead.turn == "esquerda" else -1
	c.v.set_signal(side)


func _may_enter(c: Car, lane: RoadNet.Edge, conn: RoadNet.Edge, stop_d: float) -> String:
	## "" se pode entrar no cruzamento; senão o motivo (vermelho, amarelo, pare, conflito, saida).
	var it: RoadNet.Inter = net.inters[lane.to_inter]
	if it.lights and c.committed != lane.id:
		var st := net.signal_state(it, lane.axis, time)
		if st == 2:
			return "vermelho"
		if st == 1:
			# amarelo: passa só se não dá mais para parar
			var need := c.spd * c.spd / (2.0 * 4.0)
			if c.spd < 0.5 or need < stop_d - 0.5:
				return "amarelo"
	elif not it.lights and lane.axis in it.stop_axes:
		# PARE: precisa parar antes de seguir (uma vez por faixa)
		if c.stop_done != lane.id:
			if c.stopped_t < 0.6 or stop_d > 3.5:
				return "pare"
			c.stop_done = lane.id
		if c.committed != lane.id and not _major_clear(it, lane):
			return "preferencial"
	# Quem cruza o sentido contrário à esquerda dá passagem a quem segue reto ou à direita.
	if c.committed != lane.id and conn.turn == "esquerda" and stop_d < 24.0:
		for id in conn.conflicts:
			var other: RoadNet.Edge = net.edges[id]
			if other.axis != lane.axis or other.direction == lane.direction or other.turn == "esquerda":
				continue
			var incoming: RoadNet.Edge = net.edges[other.prev[0]]
			for o: Car in incoming.vehicles:
				if o.spd > 0.8 and (o.path.is_empty() or o.path[0] == id):
					if incoming.length - o.s - o.v.length * 0.5 < o.spd * 3.2:
						return "contramao"
	# conflito com quem já está dentro
	for vid in it.occupants:
		var oe: int = it.occupants[vid]
		if conn.conflicts.has(oe):
			return "conflito"
	# saída livre (não trava o cruzamento)
	if conn.next.size() > 0:
		var out: RoadNet.Edge = net.edges[conn.next[0]]
		for o: Car in out.vehicles:
			if o.s - o.v.length * 0.5 < c.v.length + 2.2 and o.spd < 2.0:
				return "saida"
	return ""


func _major_clear(it: RoadNet.Inter, lane: RoadNet.Edge) -> bool:
	for eid in it.conns:
		var cn: RoadNet.Edge = net.edges[eid]
		var inc: RoadNet.Edge = net.edges[cn.prev[0]]
		if inc.axis == lane.axis:
			continue
		for o: Car in inc.vehicles:
			if inc.length - o.s < 22.0 and o.spd > 1.0:
				return false
	return true


func _probe(c: Car) -> float:
	## Caixa da largura do carro arrastada à frente seguindo o caminho (também nas curvas e
	## conversões) atrás de gente, do carro do jogador, de estacionado fora da vaga e de carro batido.
	## Devolve a folga até o obstáculo (m).
	var space := get_world_3d().direct_space_state
	var reach := maxf(4.0 + c.spd * 1.6, c.spd * 0.55 + c.spd * c.spd / 7.0)
	var half := c.v.length * 0.5
	var key := int(round(c.v.width * 10.0))
	if not _probe_shapes.has(key):
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(c.v.width * 0.8, 0.4), 1.0, 0.5)
		_probe_shapes[key] = bs
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe_shapes[key]
	q.collision_mask = 2 | 4
	q.exclude = [c.v.get_rid()]
	var up := Vector3(0, 0.75, 0)
	var prev := c.v.global_position + c.v.global_transform.basis.z * (half + 0.3) + up
	var done := 0.0
	for k in 3:
		var p := _path_point(c, c.s + half + 0.3 + reach * float(k + 1) / 3.0) + up
		var seg := p - prev
		var L := seg.length()
		if L < 0.2:
			continue
		var dir := seg / L
		q.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), prev)
		# cast_motion ignora quem já está encostado no para-choque.
		if k == 0 and not space.intersect_shape(q, 1).is_empty():
			return 0.0
		q.motion = seg
		var r := space.cast_motion(q)
		if r[0] < 1.0:
			return maxf(done + L * float(r[0]) - 0.8, 0.0)
		done += L
		prev = p
	return 1e9


## Ponto do caminho planejado a `s` metros do começo da aresta atual (segue para as próximas).
func _path_point(c: Car, s: float) -> Vector3:
	var e: RoadNet.Edge = net.edges[c.edge]
	var k := 0
	while s > e.length:
		var nx: int = c.path[k] if k < c.path.size() else (e.next[0] if not e.next.is_empty() else -1)
		if nx < 0 or e.siblings.has(nx):
			break
		s -= e.length
		e = net.edges[nx]
		k += 1
	var p := e.point_at(s)
	return Vector3(p.x, 0.0, p.z)


## Um carro do trânsito levou uma batida: sai do trânsito, desliza com o que sobrou da velocidade
## e fica parado ali como destroço. Os outros freiam atrás dele (o sensor enxerga a camada 3).
func wreck(v: Vehicle) -> void:
	var c := car_of(v)
	var spd := c.spd if c else 0.0
	release(v)
	v.set_mode(Vehicle.PARKED)
	v.wrecked = true
	v.driver_id = -1
	v.locked = false
	v.set_brake(false)
	v.siren_on = false
	v.set_signal(Vehicle.HAZARD if rng.randf() < 0.7 else 0)
	v._coast += v.global_transform.basis.z * spd
	v.speed = 0.0
	wrecks.append([v, time])


func _place(c: Car) -> void:
	var e: RoadNet.Edge = net.edges[c.edge]
	var p := e.point_at(c.s)
	var t := e.tangent_at(c.s)
	if c.lc_t < 1.0 and c.lc_from >= 0:
		var oe: RoadNet.Edge = net.edges[c.lc_from]
		var k := smoothstep(0.0, 1.0, c.lc_t)
		var old := oe.point_at(c.s)
		t += (p - old) * 6.0 * c.lc_t * (1.0 - c.lc_t) / (2.2 * maxf(c.spd, 3.0))
		p = old.lerp(p, k)
	var yaw := atan2(t.x, t.z)
	var cur_yaw := c.v.rotation.y if c.life > 0.0 else yaw
	var new_yaw := lerp_angle(cur_yaw, yaw, 0.35)
	c.v.global_position = Vector3(p.x, 0.0, p.z)
	c.v.rotation.y = new_yaw
	c.v.steer = clampf(angle_difference(cur_yaw, yaw) * 4.0, -0.5, 0.5)


# ------------------------------------------------------------------ serviços

func car_of(v: Vehicle) -> Car:
	for c: Car in cars:
		if c.v == v:
			return c
	return null


func release(v: Vehicle) -> void:
	## Tira o veículo do trânsito (roubado pelo jogador, batido...).
	var c := car_of(v)
	if c:
		_leave_edge(c)
		if c.in_inter >= 0:
			(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(v.get_instance_id())
		cars.erase(c)


func nearest_taxi(pos: Vector3, max_d := 140.0) -> Vehicle:
	var best: Vehicle = null
	var bd := max_d
	for c: Car in cars:
		if c.v.is_taxi and not c.taxi_job.has("busy"):
			var d := c.v.global_position.distance_to(pos)
			if d < bd:
				bd = d
				best = c.v
	return best


func call_taxi(taxi: Vehicle, pickup: Vector3) -> bool:
	## Manda o táxi buscar alguém na calçada perto de pickup.
	var c := car_of(taxi)
	if c == null:
		return false
	var r := net.nearest_lane(pickup, 25.0)
	if int(r[0]) < 0:
		return false
	var e: RoadNet.Edge = net.edges[r[0]]
	# faixa da direita do mesmo sentido (encosta na calçada)
	var target: int = r[0]
	for sib in e.siblings:
		if (net.edges[sib] as RoadNet.Edge).lane > (net.edges[target] as RoadNet.Edge).lane:
			target = sib
	var path := net.find_path(c.edge, target)
	if path.is_empty():
		return false
	path.pop_front()
	c.path = path
	c.taxi_job = {"busy": true, "edge": target, "s": clampf(float(r[1]), 4.0, (net.edges[target] as RoadNet.Edge).length - 6.0)}
	return true


func send_taxi_to(taxi: Vehicle, dest: Vector3) -> bool:
	var c := car_of(taxi)
	if c == null:
		return false
	var r := net.nearest_lane(dest, 60.0)
	if int(r[0]) < 0:
		return false
	var path := net.find_path(c.edge, r[0])
	if path.is_empty():
		return false
	path.pop_front()
	c.path = path
	c.taxi_job = {"busy": true, "edge": r[0], "s": clampf(float(r[1]), 4.0, (net.edges[r[0]] as RoadNet.Edge).length - 6.0)}
	return true


func hold_taxi(taxi: Vehicle) -> void:
	## O passageiro entrou e ainda escolhe o destino.
	free_taxi(taxi)
	car_of(taxi).taxi_job = {"busy": true}


func free_taxi(taxi: Vehicle) -> void:
	var c := car_of(taxi)
	if c:
		c.taxi_job = {}
		c.path = []


func set_night(on: bool) -> void:
	if on == night:
		return
	night = on
	for c: Car in cars:
		c.v.set_lights(on)
	for v: Vehicle in parked:
		if is_instance_valid(v):
			v.set_lights(false)
