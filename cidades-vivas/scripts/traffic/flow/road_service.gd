class_name RoadService
extends Node
## Quem trabalha dirigindo no mapa gerado: ônibus que param nos abrigos de verdade (os que a
## célula montou na calçada), táxis que o jogador e os moradores chamam e entregadores que
## encostam na frente do comércio, descem, levam a mercadoria até a porta e voltam. O carro
## encosta e sai do meio-fio pelo RegionTraffic (dock, undock). Morador que trabalha longe e não
## tem carro espera no abrigo, embarca, e na volta desce no ponto perto de casa.
## Números em data/traffic/fluxo.json, "onibus", "taxi" e "entregas".

signal taxi_arrived(taxi: Vehicle)

enum { FREE, COMING, WAITING, BUSY }          # táxi
enum { ARRIVING, UNLOADING, RETURNING }       # entrega

class Stop:
	var pos := Vector3.ZERO
	var cell := Vector2i.ZERO
	var a := -1                  # trecho da rua (a -> b) na mão do abrigo; -1 = fora do grafo agora
	var b := -1
	var s := 0.0

class Coach:
	var car: RegionTraffic.RCar
	var stop: Stop
	var recent: Array = []       # últimos pontos atendidos
	var leave_t := -1.0          # segundo em que fecha a porta
	var retry := 0.0

class Cab:
	var car: RegionTraffic.RCar
	var state := FREE
	var who: Person              # morador (null = o jogador, quando não está livre)
	var pos := Vector3.ZERO      # para onde vai agora
	var place: Dictionary = {}
	var until := 0.0
	var t := 0.0
	var retry := 0.0
	var graph: StreetGraph

class Delivery:
	var car: RegionTraffic.RCar
	var state := ARRIVING
	var driver: Person
	var door := Vector3.ZERO
	var t := 0.0

var traffic: RegionTraffic
var stops: Array[Stop] = []
var buses: Array[Coach] = []
var cabs: Array[Cab] = []
var deliveries: Array[Delivery] = []
var riders: Array = []                 # [Person, Vehicle]: moradores sentados no ônibus ou no táxi
var stats := {"pontos": 0, "paradas": 0, "embarques": 0, "desembarques": 0, "corridas": 0, "entregas": 0, "perdidos": 0}
var rng := RandomNumberGenerator.new()
var _cfg_bus: Dictionary = {}
var _cfg_cab: Dictionary = {}
var _cfg_drop: Dictionary = {}
var _clock := 0.0
var _slow := 0.0
var _spawn_t := 3.0
var _drop_t := 6.0
var _graph: StreetGraph
var _cells: Array = []


func setup(t: RegionTraffic) -> void:
	traffic = t
	name = "ServicosDeRua"
	rng.seed = int(DB.cfg("semente", 2026)) + 517
	_cfg_bus = t.cfg.get("onibus", {})
	_cfg_cab = t.cfg.get("taxi", {})
	_cfg_drop = t.cfg.get("entregas", {})


## Veículo que não pode sumir por excesso de trânsito: tem serviço ou gente dentro esperando.
func keeps(c: RegionTraffic.RCar) -> bool:
	if c.job == "":
		return false
	if c.job == "taxi":
		var cab := cab_of(c.v)
		if cab and cab.who == null and cab.state != FREE:
			return true                         # chamado pelo jogador
	return c.v.global_position.distance_to(traffic.region.focus) < 330.0


func update(delta: float) -> void:
	_clock += delta
	if traffic.net == null:
		return
	if traffic._graph != _graph:
		_graph = traffic._graph
		_slow = 0.0
		_regraph()
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		_find_stops()
		_fleet()
	for b: Coach in buses.duplicate():
		_drive_bus(b)
	for cab: Cab in cabs.duplicate():
		_drive_cab(cab)
	for d: Delivery in deliveries.duplicate():
		_drive_delivery(d)
	_carry()


# ------------------------------------------------------------------ frota

func _fleet() -> void:
	_spawn_t -= 1.0
	_drop_t -= 1.0
	var focus: Vector3 = traffic.region.focus
	var h := Clock.hour_f()
	if _spawn_t <= 0.0:
		var near := 0
		for st in stops:
			if st.a >= 0 and st.pos.distance_to(focus) < RegionTraffic.OUTER_RADIUS:
				near += 1
		var hours: Array = _cfg_bus.get("horario", [4.5, 24.0])
		var want_bus := 0
		if near >= 2 and h >= float(hours[0]) and h < float(hours[1]):
			want_bus = clampi(ceili(near * float(_cfg_bus.get("por_ponto", 0.34)) * traffic.demand()), 1, int(_cfg_bus.get("max", 3)))
		var want_cab := clampi(roundi(float(_cfg_cab.get("max", 3)) * lerpf(0.35, 1.0, traffic.demand())), 1, 6)
		if buses.size() < want_bus:
			_new_bus(focus)
			_spawn_t = 2.5
		elif cabs.size() < want_cab:
			_new_cab(focus)
			_spawn_t = 2.5
	if _drop_t <= 0.0:
		_drop_t = float(_cfg_drop.get("cada_s", 9.0))
		var win: Array = _cfg_drop.get("horario", [6.5, 20.0])
		if deliveries.size() < int(_cfg_drop.get("max", 3)) and h >= float(win[0]) and h < float(win[1]):
			_new_delivery(focus)


func _alive(c: RegionTraffic.RCar) -> bool:
	return c != null and is_instance_valid(c.v) and c.v.mode == Vehicle.AI and c in traffic.cars


# ------------------------------------------------------------------ pontos de ônibus

## Os abrigos vêm das células montadas: os mesmos que se veem na calçada.
func _find_stops() -> void:
	var game: Node = traffic.game
	var costa: CostaVerde = game.get("costa")
	if costa == null:
		return
	var now: Array = costa.cells.keys()
	if now == _cells:
		return
	_cells = now
	var kept := {}
	for st: Stop in stops.duplicate():
		if costa.cells.has(st.cell):
			kept[st.pos] = true
		else:
			stops.erase(st)
	for k: Vector2i in now:
		for xf: Transform3D in (costa.cells[k] as CostaVerde.Cell).bus_stops:
			if kept.has(xf.origin):
				continue
			var st := Stop.new()
			st.pos = xf.origin
			st.cell = k
			stops.append(st)
			_bind(st)
	stats["pontos"] = stops.size()


func _bind(st: Stop) -> void:
	st.a = -1
	var at := traffic.locate(st.pos, 22.0)
	if at.is_empty():
		return
	var span := traffic.curb_span(at.a, at.b, 12.0)      # o ônibus inteiro cabe antes da esquina
	if span.y < span.x:
		return
	st.a = at.a
	st.b = at.b
	st.s = clampf(float(at.s) + 2.0, span.x, span.y)


func _regraph() -> void:
	for st in stops:
		_bind(st)
	for b in buses:
		b.car.dock_a = -1
		if not b.car.docked:
			b.stop = null
		b.retry = 0.0
	for cab in cabs:
		if not cab.car.docked:
			cab.car.dock_a = -1
			cab.graph = null
			cab.retry = 0.0
	for d in deliveries:
		if d.state == ARRIVING:
			d.car.dock_a = -1


## Vaga proibida: ali para o ônibus.
func at_stop(at: Vector3) -> bool:
	for st in stops:
		if absf(st.pos.x - at.x) < 13.0 and absf(st.pos.z - at.z) < 13.0:
			return true
	return false


func nearest_stop(at: Vector3, reach: float) -> Stop:
	var best: Stop = null
	var bd := reach
	for st in stops:
		var d := st.pos.distance_to(at)
		if st.a >= 0 and d < bd:
			bd = d
			best = st
	return best


# ------------------------------------------------------------------ ônibus

func _new_bus(focus: Vector3) -> void:
	var kinds: Array = _cfg_bus.get("modelos", ["onibus"])
	var districts: Array = traffic.region.data.districts
	var sign := "CENTRO"
	if not districts.is_empty():
		sign = String((districts[rng.randi() % districts.size()] as Dictionary).get("nome", sign)).to_upper()
	var line := 100 + posmod(hash(sign), 80)
	var c := traffic._spawn(focus, false, String(kinds[rng.randi() % kinds.size()]), {"letreiro": "%d  %s" % [line, sign]})
	if c == null:
		return
	c.job = "onibus"
	c.v.is_bus = true
	c.v.set_meta("linha", "%d %s" % [line, sign.capitalize()])
	var b := Coach.new()
	b.car = c
	buses.append(b)


func _drive_bus(b: Coach) -> void:
	var c := b.car
	if not _alive(c):
		_drop_riders(c)
		buses.erase(b)
		return
	if c.docked:
		if c.pull_out:
			return
		if b.leave_t < 0.0:
			b.leave_t = _clock + _at_stop(b)
		elif _clock >= b.leave_t:
			b.leave_t = -1.0
			b.stop = null
			b.retry = _clock + 1.0
			traffic.undock(c)
		return
	b.leave_t = -1.0
	if b.stop and c.dock_a < 0:
		b.stop = null                           # passou direto (o ponto estava tomado)
		stats["perdidos"] += 1
	if b.stop == null and _clock >= b.retry and c.tu < 0.0:
		b.retry = _clock + 2.0
		_next_stop(b)


func _next_stop(b: Coach) -> void:
	var c := b.car
	var here := c.v.global_position
	var fwd := c.v.global_transform.basis.z
	var order: Array = []
	for st in stops:
		if st.a < 0 or st in b.recent:
			continue
		var rel := st.pos - here
		var d := rel.length()
		if rel.dot(fwd) < 25.0 + c.spd * 2.0 and d < 40.0:
			continue                            # em cima da hora ou já passou
		# prefere os da frente e os perto do jogador
		order.append([d * (1.0 if rel.dot(fwd) > 0.0 else 1.8) + st.pos.distance_to(traffic.region.focus) * 0.7, st])
	order.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in mini(order.size(), 4):
		var st: Stop = order[i][1]
		if traffic.route_through(c, st.a, st.b):
			b.stop = st
			b.recent.append(st)
			if b.recent.size() > mini(4, stops.size() - 1):
				b.recent.pop_front()
			traffic.dock(c, st.a, st.b, st.s, traffic.curb_lat(st.a, st.b, c.half_w))
			return
	b.recent.clear()


## Abre a porta: desce quem mora perto e está voltando, sobe quem espera. Devolve o tempo parado.
func _at_stop(b: Coach) -> float:
	stats["paradas"] += 1
	var c := b.car
	var reg: RegionSim = traffic.region
	var here := b.stop.pos if b.stop else c.v.global_position
	var up := 0
	var down := 0
	for p: Person in reg.people:
		if p.state == Person.ACT and p.has_meta("ponto") and p.pos.distance_to(here) < 9.0:
			if not _seat(p, c.v, "No ônibus, indo trabalhar"):
				break
			p.remove_meta("ponto")
			up += 1
		elif down < 3 and p.state == Person.AWAY and p.ride.is_empty() and p.act_until - Clock.minutes < 50.0 \
				and (p.get_meta("trabalho", {}) as Dictionary).get("longe", false) and p.label == "No trabalho":
			var home: Vector3 = p.get_meta("porta", Vector3.INF)
			if home.is_finite() and home.distance_to(here) < 420.0:
				p.pos = _door_side(c.v)
				_walk_home(p, home)
				down += 1
	stats["embarques"] += up
	stats["desembarques"] += down
	var rain := Weather.current.rain if Weather.current else 0.0
	return Traffic.stop_duration(up + rng.randi_range(0, 2), down + rng.randi_range(0, 3), rain)


func _door_side(v: Vehicle) -> Vector3:
	var at := v.global_transform * Vector3(-v.width * 0.5 - 0.7, 0.0, v.length * 0.3 if v.is_bus else 0.0)
	at.y = traffic.region.data.height(at.x, at.z)
	return at


func _walk_home(p: Person, home: Vector3) -> void:
	var reg: RegionSim = traffic.region
	p.goal = {"act": "ir", "place": {"pos": home, "nome": "casa", "dentro": true}, "until": maxf(p.act_until, Clock.minutes + 5.0)}
	p.path = reg.graph.walk_path(p.pos, home)
	p.path_i = 0
	p.state = Person.WALK
	p.pose = "em_pe"
	p.running = false
	p.label = "Voltando para casa"
	reg.touched[p.id] = true


## RegionSim._next pergunta antes de mandar a pessoa a pé: vai de ônibus ou de táxi?
func try_ride(p: Person, place: Dictionary, until: float, target: Vector3) -> bool:
	if traffic.net == null or not p.ride.is_empty() or p.bid >= 0 or p.age < 14 or not place.get("longe", false):
		return false
	if p.pos.distance_to(traffic.region.focus) > 260.0 or Clock.minutes - float(p.get_meta("onibus_t", -1e9)) < 90.0:
		return false
	var luck := posmod(hash(p.id * 7 + int(Clock.minutes / 1440.0)), 1000) / 1000.0
	if luck < float(_cfg_cab.get("chance_morador", 0.08)):
		return _resident_cab(p, place, until, target)
	if luck > float(_cfg_bus.get("chance_morador", 0.7)) or buses.is_empty():
		return false
	var st := nearest_stop(p.pos, float(_cfg_bus.get("a_pe_ate_ponto", 320.0)))
	if st == null:
		return false
	var waiting := 0
	for q: Person in traffic.region.people:
		if q.has_meta("ponto") and q.goal.get("ponto") == st.pos:
			waiting += 1
	if waiting >= int(_cfg_bus.get("fila_max", 6)):
		return false
	# em fila ao longo do abrigo, de frente para a rua
	var d := traffic.net.dir(st.a, st.b)
	var spot := st.pos - LaneNet.right_of(d) * 0.9 + d * (1.2 - 0.75 * waiting)
	spot.y = traffic.region.data.height(spot.x, spot.z)
	p.set_meta("onibus_t", Clock.minutes)
	p.set_meta("ponto", true)
	p.goal = {"act": "esperar_onibus", "ponto": st.pos, "then": {"pose": "em_pe", "label": "Esperando o ônibus", "mins": 40.0, "face": spot - LaneNet.right_of(d) * 5.0}}
	p.path = traffic.region.graph.walk_path(p.pos, spot)
	p.path_i = 0
	p.state = Person.WALK
	p.running = false
	p.label = "Indo pegar o ônibus"
	traffic.region.touched[p.id] = true
	return true


func _seat(p: Person, v: Vehicle, label: String) -> bool:
	var crew: VehicleCrew = traffic.game.crew
	var cr: Dictionary = crew.crews.get(v.get_instance_id(), {})
	if cr.is_empty():
		return false
	var seats: Array = v.parts.seats
	var i := crew._free_seat(cr, seats, ["passageiro"], 0 if v.is_bus else 2)
	if i < 0:
		i = crew._free_seat(cr, seats, ["em_pe"])
	if i < 0:
		return false
	(cr["seats"] as Dictionary)[i] = p.id
	var st: Dictionary = seats[i]
	p.ride = {"v": v, "seat": i}
	p.state = Person.RIDE
	p.pose = String(st.get("pose", "sentado"))
	p.seat = float(st.get("h", 0.0))
	p.path = PackedVector3Array()
	p.label = label
	riders.append([p, v])
	return true


## Quem vai sentado acompanha o veículo. Se ele some longe da vista, a pessoa chegou ao trabalho.
func _carry() -> void:
	for r: Array in riders.duplicate():
		var p: Person = r[0]
		if p.state != Person.RIDE:
			riders.erase(r)
			continue
		if not is_instance_valid(r[1]) or (r[1] as Node).is_queued_for_deletion():
			riders.erase(r)
			_off(p)
			p.state = Person.AWAY
			p.act_until = float(p.goal.get("until", Clock.minutes + 420.0))
			p.label = "No trabalho"
			continue
		var v: Vehicle = r[1]
		if v.mode != Vehicle.AI:
			riders.erase(r)
			_off(p)
			p.pos = _door_side(v)
			p.state = Person.IDLE
			p.act_until = Clock.minutes
			p.fear = maxf(p.fear, 0.6)
			p.remember(Clock.minutes, "O veículo em que estava parou no meio do caminho")
			continue
		p.pos = v.global_position
		p.yaw = v.rotation.y


func _off(p: Person) -> void:
	if p.ride.has("v") and is_instance_valid(p.ride["v"]):
		var cr: Dictionary = traffic.game.crew.crews.get((p.ride["v"] as Vehicle).get_instance_id(), {})
		if cr.has("seats"):
			(cr["seats"] as Dictionary).erase(int(p.ride.get("seat", -1)))
	p.ride = {}
	p.seat = 0.0
	p.pose = "em_pe"


func _drop_riders(c: RegionTraffic.RCar) -> void:
	if c and is_instance_valid(c.v):
		_carry()


# ------------------------------------------------------------------ táxi

func _new_cab(focus: Vector3) -> Cab:
	var c := traffic._spawn(focus, true, "taxi")
	if c == null:
		return null
	c.job = "taxi"
	var cab := Cab.new()
	cab.car = c
	cabs.append(cab)
	return cab


func cab_of(v: Vehicle) -> Cab:
	for cab in cabs:
		if cab.car.v == v:
			return cab
	return null


## Livre ou esperando justamente o jogador: pode abrir a porta.
func boardable(v: Vehicle) -> bool:
	var cab := cab_of(v)
	return cab != null and _alive(cab.car) and cab.who == null


func nearest_taxi(pos: Vector3, max_d := 600.0) -> Vehicle:
	var best: Vehicle = null
	var bd := max_d
	for cab in cabs:
		if cab.state != FREE or not _alive(cab.car):
			continue
		var d := cab.car.v.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = cab.car.v
	if best == null and traffic.net:
		var fresh := _new_cab(traffic.region.focus)
		if fresh:
			best = fresh.car.v
	return best


func call_taxi(v: Vehicle, pos: Vector3) -> bool:
	return _send(cab_of(v), pos, COMING)


func send_taxi_to(v: Vehicle, dest: Vector3) -> bool:
	return _send(cab_of(v), dest, BUSY)


## O passageiro entrou e ainda escolhe o destino.
func hold_taxi(v: Vehicle) -> void:
	var cab := cab_of(v)
	if cab:
		cab.state = WAITING
		cab.t = _clock + 600.0
		if not cab.car.docked:
			cab.car.halt = true


func free_taxi(v: Vehicle) -> void:
	var cab := cab_of(v)
	if cab == null:
		return
	cab.state = FREE
	cab.who = null
	cab.car.halt = false
	traffic.undock(cab.car)
	cab.car.route = PackedInt64Array()


func _send(cab: Cab, pos: Vector3, state: int) -> bool:
	if cab == null or not _alive(cab.car):
		return false
	cab.pos = pos
	cab.state = state
	cab.graph = null
	cab.retry = 0.0
	cab.t = _clock + 240.0
	cab.car.halt = false
	if cab.car.docked:
		traffic.undock(cab.car)
	return true


func _drive_cab(cab: Cab) -> void:
	var c := cab.car
	if not _alive(c):
		if cab.who:
			_carry()
		cabs.erase(cab)
		return
	match cab.state:
		COMING, BUSY:
			if c.docked and not c.pull_out:
				_cab_there(cab)
				return
			if c.dock_a < 0 and c.tu < 0.0 and not c.docked and _clock >= cab.retry:
				cab.retry = _clock + 1.5
				_steer_cab(cab)
			if cab.who and cab.state == COMING and _clock > cab.t:
				_forget_cab(cab)
		WAITING:
			if cab.who == null and _clock > cab.t and not traffic.game.player.mode in [Player.TAXI, Player.BOARDING]:
				free_taxi(c.v)


## Traça (ou refaz) o caminho até o ponto combinado. Destino além das quadras carregadas: vai no
## rumo dele e refaz a rota quando o mapa em volta muda.
func _steer_cab(cab: Cab) -> void:
	var c := cab.car
	var goal := cab.pos
	var at := traffic.locate(goal, 60.0)
	if not at.is_empty():
		if _dock_near(c, at.a, at.b, at.s):
			return
		# do outro lado da rua também serve
		if _dock_near(c, at.b, at.a, traffic.net.length(at.a, at.b) - float(at.s)):
			return
	if cab.graph == _graph and c.route.size() > 2 and c.ri + 2 < c.route.size():
		return
	cab.graph = _graph
	var best := -1
	var bd := INF
	for n: int in _graph.car_nodes:
		var d := _graph.pos[n].distance_squared_to(goal)
		if d < bd and n != c.b:
			bd = d
			best = n
	if best >= 0:
		var path := _graph.astar.get_id_path(c.b, best)
		if path.size() >= 2 and path[1] != c.a:
			c.route = path
			c.ri = 0
			c.nxt = int(path[1])


func _dock_near(c: RegionTraffic.RCar, a: int, b: int, s: float) -> bool:
	if not _graph.astar.are_points_connected(a, b):
		return false
	if c.a == a and c.b == b and s < c.s + 10.0 + c.spd * 2.0:
		return false
	# a vaga pode ficar um pouco antes ou depois, seguindo a mesma rua
	var chain := [Vector3(a, b, 0.0)]
	var net := traffic.net
	var x := b
	var prev := a
	var gone := net.length(a, b)
	while gone - s < 26.0 and not net.is_junction(x):
		var n := -1
		for m: int in _graph.car_neighbors(x):
			if m != prev:
				n = m
		if n < 0:
			break
		chain.append(Vector3(x, n, gone))
		gone += net.length(x, n)
		prev = x
		x = n
	var fallback := Vector3.INF
	for off: float in [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0]:
		for link: Vector3 in chain:
			var q := s + off - link.z
			var i := int(link.x)
			var k := int(link.y)
			if q < 0.0 or q > net.length(i, k):
				continue
			var span := traffic.curb_span(i, k, c.v.length)
			if q < span.x or q > span.y:
				continue
			if not fallback.is_finite():
				fallback = Vector3(i, k, q)
			if traffic.curb_clear(i, k, q, c.v.length + 3.4, c.half_w, c.oi) and traffic.route_through(c, i, k):
				traffic.dock(c, i, k, q, traffic.curb_lat(i, k, c.half_w))
				return true
	if not fallback.is_finite() or not traffic.route_through(c, int(fallback.x), int(fallback.y)):
		return false
	# meio-fio cheio: fila dupla com o pisca-alerta, como se faz
	traffic.dock(c, int(fallback.x), int(fallback.y), fallback.z, net.lane_off(int(fallback.x), int(fallback.y), 0) + 0.3, true)
	return true


func _cab_there(cab: Cab) -> void:
	var v := cab.car.v
	if cab.who == null:
		cab.state = WAITING
		cab.t = _clock + 75.0
		taxi_arrived.emit(v)
		return
	var p := cab.who
	if cab.state == COMING:
		if p.state != Person.ACT or not p.has_meta("taxi") or p.pos.distance_to(v.global_position) > 26.0:
			if _clock > cab.t:
				_forget_cab(cab)
			return
		p.remove_meta("taxi")
		p.goal["until"] = cab.until
		if not _seat(p, v, "De táxi"):
			_forget_cab(cab)
			return
		stats["corridas"] += 1
		_send(cab, cab.place.get("pos", cab.pos), BUSY)
		cab.t = _clock + 1e6
	else:
		riders = riders.filter(func(r: Array) -> bool: return r[0] != p)
		_off(p)
		p.pos = _door_side(v)
		p.state = Person.IDLE
		p.act_until = Clock.minutes
		free_taxi(v)


func _forget_cab(cab: Cab) -> void:
	if cab.who:
		cab.who.remove_meta("taxi")
		if cab.who.state == Person.ACT:
			cab.who.act_until = Clock.minutes
	free_taxi(cab.car.v)


func _resident_cab(p: Person, place: Dictionary, until: float, _target: Vector3) -> bool:
	var pick: Cab = null
	var bd := 420.0
	for cab in cabs:
		var d := cab.car.v.global_position.distance_to(p.pos) if _alive(cab.car) else INF
		if cab.state == FREE and d < bd:
			bd = d
			pick = cab
	var at := traffic.locate(p.pos, 60.0)
	if pick == null or at.is_empty():
		return false
	var lat := _graph.hw_of(at.a, at.b) + 0.9
	var spot := traffic.net.point(at.a, at.b, at.s, lat)
	spot.y = traffic.region.data.height(spot.x, spot.z)
	p.set_meta("onibus_t", Clock.minutes)
	p.set_meta("taxi", true)
	p.goal = {"act": "esperar_taxi", "then": {"pose": "em_pe", "label": "Esperando o táxi", "mins": 90.0, "face": traffic.net.point(at.a, at.b, at.s, 0.0)}}
	p.path = PackedVector3Array([spot])
	p.path_i = 0
	p.state = Person.WALK
	p.running = false
	p.label = "Indo pegar o táxi"
	traffic.region.touched[p.id] = true
	_send(pick, spot, COMING)
	pick.who = p
	pick.place = place
	pick.until = until
	pick.t = _clock + 80.0
	return true


# ------------------------------------------------------------------ entregas

## Um furgão ou moto de entrega que já vem pela rua acha um comércio logo à frente e para nele.
func _new_delivery(focus: Vector3) -> void:
	var kinds: Array = _cfg_drop.get("modelos", [])
	var around := traffic.cars.filter(func(c: RegionTraffic.RCar) -> bool: return c.job == "" and c.v.kind in kinds).size()
	if around < int(_cfg_drop.get("rodando", 3)):
		traffic._spawn(focus, true, String(kinds[rng.randi() % kinds.size()]))
	for c: RegionTraffic.RCar in traffic.cars:
		if c.job != "" or c.duty != "" or c.resident >= 0 or c.tu >= 0.0 or c.bypass or not c.v.kind in kinds:
			continue
		if c.v.global_position.distance_to(focus) > 210.0 or not _graph.cls_of(c.a, c.b) in [WorldData.RUA, WorldData.AVENIDA]:
			continue
		if traffic.game.crew.riders_of(c.v).is_empty():
			continue
		var from := 16.0 + c.spd * 2.5 + c.v.length * 0.5
		var hazard := false
		var spot := traffic.free_curb(c, from)
		if spot.is_empty():
			spot = traffic.ahead(c, from)       # sem vaga: fila dupla
			hazard = true
			if spot.is_empty() or _graph.cls_of(c.a, c.b) != WorldData.RUA:
				continue
			var span := traffic.curb_span(spot.a, spot.b, c.v.length)
			if spot.s < span.x or spot.s > span.y:
				continue
		var at := traffic.net.point(spot.a, spot.b, spot.s, traffic.curb_lat(spot.a, spot.b, c.half_w))
		if at_stop(at):
			continue
		var door := _customer(at)
		if not door.is_finite():
			continue
		var d := Delivery.new()
		d.car = c
		d.door = door
		d.t = _clock + 45.0
		c.job = "entrega"
		var lat := traffic.net.lane_off(spot.a, spot.b, 0) + 0.3 if hazard else traffic.curb_lat(spot.a, spot.b, c.half_w)
		traffic.dock(c, spot.a, spot.b, spot.s, lat, hazard)
		deliveries.append(d)
		return


## Porta de quem recebe: o comércio mais perto ou, em rua só de casas, a de um morador.
func _customer(at: Vector3) -> Vector3:
	var reach := float(_cfg_drop.get("ate_porta_m", 38.0))
	var bid := traffic.region.shop_front(at)
	if bid >= 0:
		var shop := traffic.region._door_by_id(bid)
		if Vector2(shop.x - at.x, shop.z - at.z).length() < reach:
			return shop
	var best := Vector3.INF
	var bd := reach * 0.7
	for p: Person in traffic.region.people:
		var home: Vector3 = p.get_meta("porta", Vector3.INF)
		if absf(home.x - at.x) > bd or absf(home.z - at.z) > bd:
			continue
		var d := Vector2(home.x - at.x, home.z - at.z).length()
		if d < bd:
			bd = d
			best = home
	return best


func _drive_delivery(d: Delivery) -> void:
	var c := d.car
	if not _alive(c):
		if d.driver and d.driver.alive() and d.driver.state != Person.RIDE:
			d.driver.act_until = Clock.minutes      # ficou a pé: segue a vida
			if is_instance_valid(c.v) and c.v.mode == Vehicle.PLAYER:
				d.driver.remember(Clock.minutes, "Levaram o veículo durante uma entrega")
		deliveries.erase(d)
		return
	match d.state:
		ARRIVING:
			if c.docked:
				_unload(d)
			elif c.dock_a < 0 or _clock > d.t:
				_finish_delivery(d)
		UNLOADING:
			if _clock > d.t or not d.driver.alive():
				d.state = RETURNING
				d.t = _clock + 40.0
				if d.driver.alive() and d.driver.state != Person.FLEE:
					traffic.responders._walk(d.driver, _door_of(c.v), false, {"pose": "em_pe", "label": "Voltando para o veículo", "mins": 60.0})
		RETURNING:
			var p := d.driver
			if not p.alive():
				if _clock > d.t:
					deliveries.erase(d)             # o veículo fica ali com o pisca ligado
				return
			if p.pos.distance_to(c.v.global_position) < c.v.length * 0.5 + 1.6 or _clock > d.t and not p.on_screen:
				_sit_driver(c, p)
				stats["entregas"] += 1
				_finish_delivery(d)


func _door_of(v: Vehicle) -> Vector3:
	return traffic.commuters._door(v)


func _unload(d: Delivery) -> void:
	var v := d.car.v
	var crew: VehicleCrew = traffic.game.crew
	var cr: Dictionary = crew.crews.get(v.get_instance_id(), {})
	var seat := crew._seat_of(v.parts.seats, "motorista", 0)
	var id := int((cr.get("seats", {}) as Dictionary).get(seat, -1))
	if id < 0:
		_finish_delivery(d)
		return
	var p: Person = traffic.game.sim.people[id]
	(cr["ids"] as Array).erase(id)
	(cr["seats"] as Dictionary).erase(seat)
	v.driver_id = -1
	p.ride = {}
	p.seat = 0.0
	p.pose = "em_pe"
	p.bid = -1
	p.pos = _door_of(v)
	p.pos.y = traffic.region.data.height(p.pos.x, p.pos.z)
	var uniform := p.in_uniform
	traffic.responders._walk(p, d.door, false, {"pose": "em_pe_falando", "label": "Entregando mercadoria", "mins": 60.0, "face": d.door + (d.door - p.pos)})
	p.in_uniform = uniform
	d.driver = p
	d.state = UNLOADING
	var hold: Array = _cfg_drop.get("parado_s", [22, 45])
	d.t = _clock + rng.randf_range(float(hold[0]), float(hold[1]))


func _sit_driver(c: RegionTraffic.RCar, p: Person) -> void:
	var crew: VehicleCrew = traffic.game.crew
	var cr: Dictionary = crew.crews.get(c.v.get_instance_id(), {})
	if not cr.is_empty():
		crew._sit(cr, p, crew._seat_of(c.v.parts.seats, "motorista", 0), "Saindo para a próxima entrega")


func _finish_delivery(d: Delivery) -> void:
	deliveries.erase(d)
	d.car.job = ""
	traffic.undock(d.car)


func summary() -> Dictionary:
	var out := stats.duplicate()
	out["onibus"] = buses.size()
	out["taxis"] = cabs.size()
	out["entregando"] = deliveries.size()
	out["a_bordo"] = riders.size()
	return out
