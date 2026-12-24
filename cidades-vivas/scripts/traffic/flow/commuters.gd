class_name Commuters
extends Node
## Morador do mapa gerado que vai de carro. Quem tem carro (sorte fixa pela pessoa, chance em
## data/traffic/fluxo.json, "carro_proprio") e precisa ir longe sai de casa a pé até o carro dele,
## parado na rua perto da porta, entra, sai dirigindo pelo trânsito (com o jeito de dirigir que é
## o dele: idade e traços escolhem o perfil), encosta perto do destino, desce e vai a pé o resto.
## O carro fica estacionado lá, e na volta é o mesmo carro que o leva para casa. Se o jogador
## rouba o carro parado, a pessoa fica sabendo e passa a ir a pé. Batida no caminho: a pessoa desce
## e fica ali. Só começa viagem perto do jogador (longe da vista a agenda já resolve o resto).

enum { TO_CAR, DRIVING, PARKING }
const UNSEEN := 130.0        ## a esta distância do jogador o carro pode sair de cena

class Trip:
	var p: Person
	var v: Vehicle
	var car: RegionTraffic.RCar
	var place: Dictionary = {}
	var until := 0.0
	var dest := -1
	var dest_pos := Vector3.ZERO
	var state := TO_CAR
	var t0 := 0.0

var traffic: RegionTraffic
var cfg: Dictionary = {}
var trips: Dictionary = {}           # id da pessoa -> Trip
var cars: Dictionary = {}            # id da pessoa -> Vehicle estacionado (o carro dela)
var stats := {"saidas": 0, "chegadas": 0, "pela_agenda": 0, "roubados": 0, "batidas": 0, "a_pe": 0, "desistiu": 0}
var _clock := 0.0
var _graph: StreetGraph               # grafo em que os destinos foram marcados


func setup(t: RegionTraffic) -> void:
	traffic = t
	name = "Motoristas"
	cfg = t.cfg.get("carro_proprio", {})


## A pessoa tem carro? (sorte fixa: a mesma pessoa sempre tem ou sempre não tem)
func owns_car(p: Person) -> bool:
	if p.age < 18 or p.age > 85 or p.has_meta("sem_carro"):
		return false
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id) ^ 0x5eed
	return r.randf() < float(cfg.get("chance", 0.45))


## RegionSim._next chama antes de mandar a pessoa a pé. Devolve true se ela vai de carro.
func try_drive(p: Person, place: Dictionary, until: float, target: Vector3) -> bool:
	if traffic.net == null or trips.has(p.id) or not p.ride.is_empty() or p.bid >= 0:
		return false
	var focus: Vector3 = traffic.region.focus
	if Vector2(p.pos.x - focus.x, p.pos.z - focus.z).length() > float(cfg.get("raio_inicio", 260.0)):
		return false
	var far: bool = place.get("longe", false)
	if not far and Vector2(target.x - p.pos.x, target.z - p.pos.z).length() < float(cfg.get("a_pe_ate_m", 450.0)):
		return false
	if trips.size() >= int(cfg.get("max", 8)) or not owns_car(p):
		return false
	if Clock.minutes - float(p.get_meta("carro_t", -1e9)) < 60.0:
		return false
	var graph: StreetGraph = traffic._graph
	var dest := graph.nearest(target, true, 220.0)
	if dest < 0:
		return false
	var v: Vehicle = cars.get(p.id)
	if v != null and (not is_instance_valid(v) or v.mode != Vehicle.PARKED or v.global_position.distance_to(p.pos) > 160.0):
		if is_instance_valid(v) and v.mode == Vehicle.PARKED:
			v.queue_free()                      # o carro dele ficou longe: conta como se estivesse aqui
		cars.erase(p.id)
		v = null
	if v == null:
		v = _park_near(p)
		if v == null:
			return false
		cars[p.id] = v
		if not v in traffic.game.loose_vehicles:
			traffic.game.loose_vehicles.append(v)
	var tr := Trip.new()
	tr.p = p
	tr.v = v
	tr.place = place
	tr.until = until
	tr.dest = dest
	tr.dest_pos = target
	tr.t0 = _clock
	trips[p.id] = tr
	_walk_to_car(tr)
	stats["saidas"] += 1
	return true


func _door(v: Vehicle) -> Vector3:
	var seats: Array = v.parts.seats
	var si := _driver_seat(v)
	var local: Vector3 = seats[si]["p"] if si >= 0 else Vector3(0.4, 0, 0.3)
	var side := 1.0 if local.x >= 0.0 else -1.0
	return v.global_transform * Vector3(side * (v.width * 0.5 + 0.55), 0.0, local.z)


func _driver_seat(v: Vehicle) -> int:
	var seats: Array = v.parts.seats
	for i in seats.size():
		if String(seats[i].get("papel", "")) == "motorista":
			return i
	return 0 if not seats.is_empty() else -1


func _walk_to_car(tr: Trip) -> void:
	var p := tr.p
	var door := _door(tr.v)
	door.y = traffic.region.data.height(door.x, door.z)
	p.goal = {"act": "ir_carro", "then": {"pose": "em_pe", "label": "Entrando no carro", "mins": 9999.0, "face": tr.v.global_position}}
	p.path = PackedVector3Array([door]) if p.pos.distance_to(door) < 40.0 else traffic._graph.walk_path(p.pos, door)
	p.path_i = 0
	p.state = Person.WALK
	p.running = false
	p.label = "Indo até o carro"
	traffic.region.touched[p.id] = true


func _park_near(p: Person) -> Vehicle:
	## O carro da pessoa, parado no meio-fio da rua mais perto da porta.
	var graph: StreetGraph = traffic._graph
	var net: LaneNet = traffic.net
	var n := graph.nearest(p.pos, true, 70.0)
	if n < 0:
		return null
	var nb := graph.car_neighbors(n)
	if nb.is_empty():
		return null
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id) ^ 0xca5
	var m := int(nb[r.randi() % nb.size()])
	var L := net.length(n, m)
	var s := clampf(L * 0.5, 0.0, L)
	if net.is_junction(n):
		s = clampf(net.radius(n) + 6.0, 0.0, L * 0.8)
	var lat := net.curb_off(n, m, 0.92)
	if lat <= 0.0:
		lat = graph.hw_of(n, m) * 0.98 - 1.0
	var at := net.point(n, m, s, lat)
	var v: Vehicle = traffic.parking.make_parked(r, at, net.dir(n, m))
	if v:
		v.locked = false                       # o dono tem a chave
	return v


func update(delta: float) -> void:
	_clock += delta
	if traffic._graph != _graph:
		_regraph()
	for id: int in trips.keys():
		var tr: Trip = trips[id]
		match tr.state:
			TO_CAR:
				_to_car(tr)
			DRIVING:
				_driving(tr)
			PARKING:
				_parking(tr)
	# carro roubado pelo jogador, batido ou largado longe
	for id: int in cars.keys():
		var v: Variant = cars[id]
		if not is_instance_valid(v):
			cars.erase(id)
			continue
		var veh := v as Vehicle
		if trips.has(id) and (trips[id] as Trip).state != TO_CAR:
			continue
		if veh.mode == Vehicle.PLAYER:
			cars.erase(id)
			stats["roubados"] += 1
			var owner: Person = traffic.region.by_id.get(id)
			if owner:
				owner.remember(Clock.minutes, "Teve o carro roubado na rua")
				owner.set_meta("sem_carro", true)
				if owner.mind != null:
					(owner.mind as Mind).feel("raiva", 0.4)
		elif veh.global_position.distance_to(traffic.region.focus) > float(cfg.get("raio_limpa", 420.0)) and not trips.has(id):
			traffic.game.loose_vehicles.erase(veh)
			veh.queue_free()
			cars.erase(id)


func _regraph() -> void:
	## O mapa em volta foi remontado (o jogador andou): os nós mudaram de número. Cada viagem
	## acha de novo o nó de destino e traça a rota no grafo novo.
	_graph = traffic._graph
	if _graph == null:
		return
	for id: int in trips.keys():
		var tr: Trip = trips[id]
		tr.dest = _graph.nearest(tr.dest_pos, true, 220.0)
		if tr.dest < 0:
			if tr.state == TO_CAR:
				_give_up(tr, false)
			else:
				_finish_far(tr)
			continue
		if tr.car and tr.car in traffic.cars:
			traffic.route_to(tr.car, tr.dest)


func _to_car(tr: Trip) -> void:
	var p := tr.p
	if not is_instance_valid(tr.v) or tr.v.mode != Vehicle.PARKED or tr.v.wrecked:
		_give_up(tr, true)
		return
	# chegou na porta do carro
	if p.state == Person.ACT and p.label == "Entrando no carro":
		_board(tr)
		return
	# levou um susto no caminho (LifeSystem mandou fazer outra coisa): desiste da viagem
	if String(p.goal.get("act", "")) != "ir_carro" or p.state == Person.FLEE or not p.alive() or _clock - tr.t0 > 90.0:
		_give_up(tr, false)


func _board(tr: Trip) -> void:
	var p := tr.p
	var v := tr.v
	var seat := _driver_seat(v)
	if seat < 0:
		_give_up(tr, true)
		return
	# o trecho e a mão em que o carro está parado
	var at := traffic.locate(v.global_position, 40.0, v.global_transform.basis.z)
	if at.is_empty():
		at = traffic.locate(v.global_position, 40.0)
	if at.is_empty():
		_give_up(tr, true)
		return
	var st: Dictionary = v.parts.seats[seat]
	p.ride = {"v": v, "seat": seat}
	p.state = Person.RIDE
	p.bid = -1
	p.pose = String(st.get("pose", "dirigir"))
	p.seat = float(st.get("h", 0.0))
	p.path = PackedVector3Array()
	p.label = "Dirigindo (%s)" % ("indo trabalhar" if String(tr.place.get("nome", "")) != "casa" else "voltando para casa")
	traffic.game.loose_vehicles.erase(v)
	var spot := v.global_transform
	var c := traffic.add_car(v.kind, at.a, at.b, at.s, v, 0, false)
	v.driver_id = p.id
	c.resident = p.id
	c.spd = 0.0
	# sai de onde estava: liga a seta, espera a brecha e desliza da vaga para a faixa
	var off := (spot.origin - traffic._graph.pos[at.a]).dot(LaneNet.right_of(traffic.net.dir(at.a, at.b)))
	if absf(off - c.lat) < 5.0:
		v.global_transform = spot
		c.shift = off - c.lat
		c.shift_target = c.shift
		c.docked = true
		traffic.undock(c)
	# o jeito de dirigir é o dele (idade e traços)
	traffic._profile(c)
	traffic._edge_speed(c)
	if not traffic.route_to(c, tr.dest):
		traffic._drop(c)
		_get_off(tr, false)
		_give_up(tr, true)
		return
	tr.car = c
	tr.state = DRIVING
	tr.t0 = _clock


func _driving(tr: Trip) -> void:
	var p := tr.p
	var c := tr.car
	if not is_instance_valid(tr.v):
		# o carro sumiu longe da vista: a viagem termina pela agenda
		_finish_far(tr)
		return
	p.pos = tr.v.global_position
	p.yaw = tr.v.rotation.y
	if tr.v.mode == Vehicle.PLAYER:
		return                                 # o jogador tomou: VehicleCrew não cuida desta pessoa
	if not c in traffic.cars:
		if tr.v.wrecked or tr.v.mode == Vehicle.PARKED:
			stats["batidas"] += 1
			p.remember(Clock.minutes, "Bateu o carro no caminho")
			_get_off(tr, false)
			trips.erase(p.id)
			p.state = Person.IDLE
			return
		_finish_far(tr)
		return
	var here := tr.v.global_position
	var node: Vector3 = traffic._graph.pos[tr.dest]
	var dn := Vector2(here.x - node.x, here.z - node.z).length()
	if OS.has_environment("CV_DEBUG_TRANSITO") and Engine.get_process_frames() % 90 == 0:
		print("  [morador %d] a %d b %d nxt %d dest %d dist %.0f vel %.1f v0 %.1f gap %.1f tipo %d stop %.1f espera %.1f rota %d/%d" % [p.id, c.a, c.b, c.nxt, tr.dest, dn, c.spd, c.v0, c.gap, c.lead_kind, c.stop_gap, c.wait, c.ri, c.route.size()])
	if c.b == tr.dest or c.nxt == tr.dest:
		c.v0 = minf(c.v0, 4.0 + dn * 0.15)
	# perto do destino já procura vaga no meio-fio, como quem conhece a rua
	if dn < 85.0 and c.dock_a < 0 and c.tu < 0.0 and not c.docked and not c.pull_out and c.lane == 0:
		var spot := traffic.free_curb(c, 9.0 + c.spd * 2.2)
		var curb := Vector3.INF
		if not spot.is_empty():
			curb = traffic.net.point(spot.a, spot.b, spot.s, traffic.curb_lat(spot.a, spot.b, c.half_w))
		if curb.is_finite() and curb.distance_to(node) < 45.0 and not traffic.service.at_stop(curb):
			traffic.dock(c, spot.a, spot.b, spot.s, traffic.curb_lat(spot.a, spot.b, c.half_w))
			c.job = "morador"
			tr.state = PARKING
			return
	var arrived := dn < 16.0 or (c.a == tr.dest)
	if arrived and c.tu < 0.0 and c.in_j < 0:
		c.halt = true
		c.shift_target = 1.4
		tr.state = PARKING
	elif c.route.size() > 0 and c.ri + 2 >= c.route.size() and c.b != tr.dest and dn > 30.0:
		traffic.route_to(c, tr.dest)
	# demorou demais e ninguém está vendo: chega pela agenda. À vista do jogador o carro não some.
	if _clock - tr.t0 > float(cfg.get("desiste_s", 240.0)) and here.distance_to(traffic.region.focus) > UNSEEN:
		_finish_far(tr)


func _parking(tr: Trip) -> void:
	var c := tr.car
	if not is_instance_valid(tr.v) or not c in traffic.cars:
		_finish_far(tr)
		return
	tr.p.pos = tr.v.global_position
	if c.job == "morador":
		if c.dock_a < 0:
			c.job = ""                          # a vaga ficou para trás: procura outra
			tr.state = DRIVING
			return
		if not c.docked:
			return
	if c.spd > 0.2:
		return
	traffic._drop(c)
	c.job = ""
	tr.v.set_mode(Vehicle.PARKED)
	tr.v.set_brake(true)
	tr.v.speed = 0.0
	tr.v.driver_id = -1
	tr.v.set_lights(false)
	if not tr.v in traffic.game.loose_vehicles:
		traffic.game.loose_vehicles.append(tr.v)
	_get_off(tr, true)
	stats["chegadas"] += 1
	trips.erase(tr.p.id)


func _get_off(tr: Trip, walk_on: bool) -> void:
	var p := tr.p
	var reg: RegionSim = traffic.region
	p.ride = {}
	p.seat = 0.0
	p.pose = "em_pe"
	if is_instance_valid(tr.v):
		p.pos = _door(tr.v)
	p.pos.y = reg.data.height(p.pos.x, p.pos.z)
	reg.touched[p.id] = true
	if not walk_on:
		p.state = Person.IDLE
		return
	# o resto a pé: até a porta do destino, ou some de vista se o destino é longe daqui
	var target := tr.dest_pos
	p.goal = {"act": "ir", "place": tr.place, "until": tr.until}
	p.path = reg.graph.walk_path(p.pos, target) if reg.graph else PackedVector3Array([target])
	p.path_i = 0
	p.state = Person.WALK
	p.running = false
	p.label = "Saindo do carro"


func _finish_far(tr: Trip) -> void:
	## A viagem acabou longe da vista: a pessoa chega pela agenda e o carro fica no destino.
	var p := tr.p
	if tr.car and tr.car in traffic.cars:
		traffic._drop(tr.car)
	if is_instance_valid(tr.v) and tr.v.mode != Vehicle.PLAYER:
		tr.v.queue_free()
	cars.erase(p.id)
	p.ride = {}
	p.seat = 0.0
	p.pose = "em_pe"
	p.pos = tr.dest_pos
	if tr.place.get("longe", false):
		_away(p, tr.until)
	else:
		traffic.region._arrive_at(p, tr.place, tr.until)
	trips.erase(p.id)
	stats["pela_agenda"] += 1


func _away(p: Person, until: float) -> void:
	p.state = Person.AWAY
	p.act_until = until
	p.label = "No trabalho"


func _give_up(tr: Trip, no_car: bool) -> void:
	var p := tr.p
	trips.erase(p.id)
	stats["desistiu" if not no_car else "a_pe"] += 1
	p.set_meta("carro_t", Clock.minutes)       # não tenta de novo logo em seguida
	if p.state == Person.ACT and p.label == "Entrando no carro":
		p.act_until = Clock.minutes             # a agenda manda de novo (agora a pé)
	if no_car:
		cars.erase(p.id)
