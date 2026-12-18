class_name Responders
extends Node
## Quem atende os chamados dos moradores no mapa gerado. Quando alguém liga (LifeSystem emite
## `emergency_call`), a central manda o veículo de verdade: viatura da PM para "policia",
## ambulância para "socorro". Ele nasce longe da vista, vem pelas ruas com sirene (os outros
## encostam à direita, ele passa o vermelho devagar e contorna fila pela contramão), encosta perto
## do local e a equipe desce: os PMs vão até o ponto, um deles conversa com quem ligou e os outros
## ficam olhando em volta; os socorristas correm até a vítima, se abaixam e atendem. Ferido leve
## levanta e segue; ferido grave vai para o hospital (some da rua por um tempo); morto fica com o
## óbito constatado. Depois a equipe volta, embarca, a sirene desliga e o veículo segue no
## trânsito comum. Vários chamados do mesmo lugar viram um só atendimento.
## Números em data/traffic/fluxo.json, "atendimento".

enum { WAIT, DRIVE, OUT, BACK, DONE }

class Job:
	var kind := ""               # "policia" ou "socorro"
	var pos := Vector3.ZERO
	var caller := -1
	var calls := 1
	var state := WAIT
	var t := 0.0                 # segundo (relógio do Responders) da próxima mudança
	var t0 := 0.0                # quando o chamado entrou
	var car: RegionTraffic.RCar
	var dest := -1               # nó do grafo onde encosta
	var crew: Array = []         # Person (da SimWorld) que desceram
	var victims: Array = []      # Person atendidas
	var arrived_t := -1.0        # quanto o veículo levou para chegar (s)

var game: Node
var traffic: RegionTraffic
var cfg: Dictionary = {}
var jobs: Array = []
var rng := RandomNumberGenerator.new()
var stats := {"chamados": 0, "juntados": 0, "despachados": 0, "chegaram": 0, "atendidos": 0, "hospital": 0, "obitos": 0, "desistiu": 0, "tempo_medio": 0.0}
var _clock := 0.0                # tempo de jogo: anda no passo da física, o mesmo dos carros
var _hooked := false
var _graph: StreetGraph


func setup(g: Node, t: RegionTraffic) -> void:
	game = g
	traffic = t
	name = "Atendimento"
	rng.seed = int(DB.cfg("semente", 2026)) + 911
	cfg = t.cfg.get("atendimento", {})


func _range(key: String, sub := "") -> float:
	var r: Variant = cfg.get(key, [10, 20])
	if sub != "":
		r = (r as Dictionary).get(sub, [10, 20])
	return rng.randf_range(float(r[0]), float(r[1]))


## Um chamado novo (também dá para chamar direto, sem passar pela LifeSystem).
func call_for(kind: String, pos: Vector3, caller: Person = null) -> Job:
	if not kind in ["policia", "socorro"]:
		return null
	stats["chamados"] += 1
	for j: Job in jobs:
		if j.kind == kind and j.state != DONE and j.pos.distance_to(pos) < float(cfg.get("junta_m", 90)):
			j.calls += 1
			stats["juntados"] += 1
			return j
	if jobs.size() >= int(cfg.get("max_ativos", 4)):
		return null
	var j := Job.new()
	j.kind = kind
	j.pos = pos
	j.caller = caller.id if caller else -1
	j.t0 = _clock
	j.t = _clock + _range("espera_s")
	jobs.append(j)
	if kind == "socorro":
		# ferido espera o socorro no chão (não levanta e vai embora antes da ambulância chegar)
		j.victims = _victims(pos)
		for vic: Person in j.victims:
			if vic.alive() and vic.state == Person.ACT:
				vic.act_until = Clock.minutes + 9999.0
				vic.label = "Esperando o socorro"
	return j


func _on_call(kind: String, pos: Vector3, caller: Person) -> void:
	call_for(kind, pos, caller)


func _physics_process(delta: float) -> void:
	# o relógio do chamado anda junto com o trânsito: em aparelho lento a física fica para trás
	# do relógio de parede, e a viatura desistia antes de ter rodado o tempo que tinha
	_clock += delta


func _process(_delta: float) -> void:
	if not _hooked and game.get("life") != null and game.life:
		game.life.emergency_call.connect(_on_call)
		_hooked = true
	if traffic.net == null:
		return
	if traffic._graph != _graph:
		# mapa em volta remontado: nós novos, destino e rota de novo
		_graph = traffic._graph
		for j: Job in jobs:
			if j.state == DRIVE and j.car and j.car in traffic.cars:
				j.dest = _graph.nearest(j.pos, true, 160.0)
				if j.dest >= 0:
					traffic.route_to(j.car, j.dest)
	for j: Job in jobs.duplicate():
		match j.state:
			WAIT:
				if _clock >= j.t:
					_dispatch(j)
			DRIVE:
				_drive(j)
			OUT:
				_on_scene(j)
			BACK:
				_back(j)
		if j.state == DONE:
			jobs.erase(j)


# ------------------------------------------------------------------ ida

func _dispatch(j: Job) -> void:
	var graph: StreetGraph = traffic._graph
	j.dest = graph.nearest(j.pos, true, 160.0)
	if j.dest < 0:
		j.state = DONE
		stats["desistiu"] += 1
		return
	# a central manda quem está mais perto pelas ruas: sorteia alguns pontos de partida e fica com
	# o de rota mais curta (no grafo gerado, ponto perto em linha reta pode ser longe de carro)
	var nm: Array = cfg.get("nasce_m", [240, 420])
	var best := Vector2i(-1, -1)
	var best_len := 1e9
	for tries in 8:
		var e := graph.random_car_edge(rng, j.pos, float(nm[0]), float(nm[1]))
		if e.x < 0:
			continue
		var path := graph.astar.get_id_path(e.y, j.dest)
		if path.size() < 2:
			continue
		var plen := graph.pos[e.x].distance_to(graph.pos[e.y])
		for i in path.size() - 1:
			plen += graph.pos[path[i]].distance_to(graph.pos[path[i + 1]])
		if plen < best_len:
			best_len = plen
			best = e
	if best.x < 0:
		j.t = _clock + 5.0             # sem rua livre agora: tenta de novo daqui a pouco
		return
	var opts: Array = (cfg.get("veiculo", {}) as Dictionary).get(j.kind, ["viatura"])
	var kind := String(opts[rng.randi() % opts.size()])
	if not DB.vehicles.has(kind):
		kind = "viatura" if j.kind == "policia" else "ambulancia"
	var c := traffic.add_car(kind, best.x, best.y, 0.0)
	c.duty = j.kind
	c.prof_id = "chamado"
	c.prof = (traffic.cfg.get("perfis", {}) as Dictionary).get("apressado", c.prof)
	c.k_vel = 1.0
	traffic._edge_speed(c)
	if not traffic.route_to(c, j.dest):
		traffic._drop(c)
		c.v.queue_free()
		j.t = _clock + 5.0
		return
	c.v.siren_on = true
	c.v.set_lights(true)
	c.v.locked = true
	j.car = c
	j.state = DRIVE
	# desiste se demorar demais para o caminho que tem (trânsito travado, rua fechada)
	j.t = _clock + maxf(float(cfg.get("desiste_s", 150)), best_len / 6.0 + 60.0)
	stats["despachados"] += 1


func _drive(j: Job) -> void:
	var c := j.car
	if OS.has_environment("CV_DEBUG_TRANSITO") and Engine.get_process_frames() % 60 == 0 and c and is_instance_valid(c.v):
		print("  [chamado %s] a %d b %d nxt %d dest %d dist %.0f vel %.1f tu %.1f in_j %d rota %d/%d halt %s modo %d" % [j.kind, c.a, c.b, c.nxt, j.dest, Vector2(c.v.global_position.x - j.pos.x, c.v.global_position.z - j.pos.z).length(), c.spd, c.tu, c.in_j, c.ri, c.route.size(), c.halt, c.v.mode])
	if c == null or not is_instance_valid(c.v) or c.v.mode != Vehicle.AI:
		# o jogador tomou a viatura, ou ela bateu: o chamado fica sem ninguém
		_free_victims(j)
		j.state = DONE
		stats["desistiu"] += 1
		return
	if _clock > j.t:
		_free_victims(j)
		_release(j)
		stats["desistiu"] += 1
		return
	var here := c.v.global_position
	var d := Vector2(here.x - j.pos.x, here.z - j.pos.z).length()
	var node: Vector3 = traffic._graph.pos[j.dest]
	var dn := Vector2(here.x - node.x, here.z - node.z).length()
	if c.halt:
		if c.spd < 0.2:
			_get_out(j)
		return
	# chegando: tira o pé para encostar no ponto certo
	if c.b == j.dest or c.nxt == j.dest:
		c.v0 = minf(c.v0, 4.0 + dn * 0.12)
	# encosta perto do local (ou do ponto da rua mais perto dele), fora de curva e de cruzamento
	var close := d < float(cfg.get("encosta_m", 28)) or dn < 14.0 or (c.a == j.dest and c.tu < 0.0)
	if close and c.tu < 0.0 and c.in_j < 0:
		c.halt = true
		c.shift_target = 1.2
	elif c.route.size() > 0 and c.ri + 2 >= c.route.size() and c.b != j.dest and dn > 30.0:
		# a rota acabou longe (rua sem saída, mão única): traça de novo
		traffic.route_to(c, j.dest)


func _get_out(j: Job) -> void:
	var v := j.car.v
	j.arrived_t = _clock - j.t0
	stats["chegaram"] += 1
	stats["tempo_medio"] = lerpf(float(stats["tempo_medio"]), j.arrived_t, 1.0 if int(stats["chegaram"]) == 1 else 0.3)
	var crew: VehicleCrew = game.crew
	var cr: Dictionary = crew.crews.get(v.get_instance_id(), {})
	var ids: Array = (cr.get("ids", []) as Array).duplicate()
	var fwd := v.global_transform.basis.z
	var right := Vector3(-fwd.z, 0, fwd.x)
	for id: int in ids:
		var p: Person = game.sim.people[id]
		if p.state != Person.RIDE:
			continue
		var st: Dictionary = v.parts.seats[int(p.ride.get("seat", 0))]
		var local: Vector3 = st["p"]
		var side := 1.0 if local.x >= 0.0 else -1.0
		p.ride = {}
		p.seat = 0.0
		p.pose = "em_pe"
		p.bid = -1
		p.pos = v.global_transform * Vector3(side * (v.width * 0.5 + 0.6), 0.0, local.z)
		p.pos.y = _ground(p.pos)
		p.yaw = atan2(fwd.x, fwd.z)
		j.crew.append(p)
	cr["ids"] = []
	cr["seats"] = {}
	v.driver_id = -1
	v.siren_on = j.kind == "socorro" or j.calls > 1    # luzes ficam girando no local
	if j.kind == "socorro":
		for vic: Person in _victims(j.pos):
			if not vic in j.victims:
				j.victims.append(vic)
	var caller: Person = game.life.find(j.caller) if game.life and j.caller >= 0 else null
	var k := 0
	for p: Person in j.crew:
		var target := j.pos
		var then := {"pose": "em_pe_vigia", "label": "Atendendo ocorrência", "mins": 999.0, "face": j.pos}
		var run := false
		if j.kind == "socorro":
			run = true
			if not j.victims.is_empty():
				var vic: Person = j.victims[k % j.victims.size()]
				target = vic.pos + right * (0.7 if k % 2 == 0 else -0.7)
				then = {"pose": "agachado", "label": "Socorrendo a vítima", "mins": 999.0, "face": vic.pos}
			else:
				target = j.pos + right * (1.2 * k)
				then = {"pose": "em_pe_vigia", "label": "Procurando a vítima", "mins": 999.0, "face": j.pos}
		else:
			if k == 0 and caller and caller.alive() and caller.state != Person.AWAY and caller.pos.distance_to(j.pos) < 60.0:
				target = caller.pos + (j.pos - caller.pos).normalized() * 1.1 if caller.pos.distance_to(j.pos) > 0.2 else caller.pos + right
				then = {"pose": "em_pe_falando", "label": "Ouvindo quem chamou", "mins": 999.0, "face": caller.pos}
				_hold_caller(caller, p)
			else:
				var a := float(k) * 2.1
				target = j.pos + Vector3(cos(a), 0, sin(a)) * 3.5
		_walk(p, target, run, then)
		k += 1
	j.state = OUT
	j.t = _clock + _range("no_local_s", j.kind)


func _hold_caller(caller: Person, cop: Person) -> void:
	var w: SimWorld = game.life.world_of(caller)
	if caller.state == Person.FLEE:
		return
	w._release(caller)
	caller.path = PackedVector3Array()
	caller.path_i = 0
	w.apply_then(caller, {"pose": "conversar", "label": "Falando com a polícia", "mins": 6.0, "face": cop.pos})
	if w is RegionSim:
		(w as RegionSim).touched[caller.id] = true


func _victims(pos: Vector3) -> Array:
	var out: Array = []
	var around: Array = []
	if game.get("region") != null and game.region:
		around.append_array(game.region.near(pos, 30.0))
	around.append_array(game.sim.near(pos, 30.0))
	for p: Person in around:
		var act := String(p.goal.get("act", ""))
		if p.state == Person.DEAD or act in ["caido_chao", "nocaute"] or (p.alive() and p.health < 50.0 and p.state != Person.AWAY and p.ride.is_empty()):
			out.append(p)
	out.sort_custom(func(a: Person, b: Person) -> bool: return (a.state != Person.DEAD) and b.state == Person.DEAD)
	return out


# ------------------------------------------------------------------ no local

func _on_scene(j: Job) -> void:
	if j.car == null or not is_instance_valid(j.car.v) or j.car.v.mode != Vehicle.AI:
		_abandon(j)
		return
	# viatura que veio pelo chamado também vê o jogador procurado por perto
	if j.kind == "policia" and game.get("crime") != null and game.crime and game.crime.wanted > 0 and game.player:
		if game.player.global_position.distance_to(j.pos) < 30.0:
			game.crime.last_pos = game.player.global_position
			game.crime.seen_t = 0.0
	if _clock < j.t:
		return
	if j.kind == "socorro":
		_treat(j)
	for p: Person in j.crew:
		if p.state == Person.DEAD:
			continue
		var door := j.car.v.global_position + j.car.v.global_transform.basis.x * (j.car.v.width * 0.5 + 0.6)
		_walk(p, door, false, {"pose": "em_pe", "label": "Voltando para a viatura" if j.kind == "policia" else "Voltando para a ambulância", "mins": 999.0})
	j.state = BACK
	j.t = _clock + 40.0


func _treat(j: Job) -> void:
	for vic: Person in j.victims:
		var w: SimWorld = game.life.world_of(vic) if game.life else game.sim
		if vic.state == Person.DEAD:
			vic.label = "Óbito constatado"
			vic.remember(Clock.minutes, "Óbito constatado pelo socorro")
			stats["obitos"] += 1
			continue
		stats["atendidos"] += 1
		var act := String(vic.goal.get("act", ""))
		if act == "caido_chao" and vic.health >= 35.0:
			# leve: levanta e segue a vida
			vic.health = maxf(vic.health, 70.0)
			vic.act_until = Clock.minutes
			vic.remember(Clock.minutes, "Foi atendido pelo socorro na rua")
			continue
		# grave: vai para o hospital
		w._release(vic)
		vic.health = maxf(vic.health, 20.0)
		vic.path = PackedVector3Array()
		vic.path_i = 0
		vic.pose = "em_pe"
		vic.state = Person.AWAY
		var until := Clock.minutes + _range("internado_min")
		vic.act_until = until
		vic.away_until = until
		vic.label = "Internado no hospital"
		vic.remember(Clock.minutes, "Levado de ambulância para o hospital")
		if w is RegionSim:
			(w as RegionSim).touched[vic.id] = true
		stats["hospital"] += 1


func _back(j: Job) -> void:
	if j.car == null or not is_instance_valid(j.car.v) or j.car.v.mode != Vehicle.AI:
		_abandon(j)
		return
	var v := j.car.v
	var all_in := true
	for p: Person in j.crew:
		if p.state == Person.DEAD or p.state == Person.RIDE:
			continue
		if p.pos.distance_to(v.global_position) < v.length * 0.5 + 2.2 or _clock > j.t:
			_board(j, p)
		else:
			all_in = false
	if all_in:
		_release(j)


func _board(j: Job, p: Person) -> void:
	var crew: VehicleCrew = game.crew
	var v := j.car.v
	var cr: Dictionary = crew.crews.get(v.get_instance_id(), {})
	if cr.is_empty():
		return
	var seats: Array = v.parts.seats
	var seat := -1
	if v.driver_id < 0:
		seat = crew._seat_of(seats, "motorista", 0)
	if seat < 0 or (cr["seats"] as Dictionary).has(seat):
		seat = crew._free_seat(cr, seats, ["passageiro"])
	if seat < 0:
		seat = crew._free_seat(cr, seats, ["motorista", "passageiro", "cobrador"])
	if seat < 0:
		return
	crew._sit(cr, p, seat, "Em serviço (%s)" % String(DB.jobs.get(p.job, {}).get("nome", p.job)).to_lower())


func _release(j: Job) -> void:
	## Fim do atendimento: sirene desliga e o veículo volta ao trânsito comum.
	var c := j.car
	if c and is_instance_valid(c.v):
		c.halt = false
		c.shift_target = 0.0
		c.duty = ""
		c.v.siren_on = false
		c.v.locked = false
		c.route = PackedInt64Array()
		traffic._profile(c)
		traffic._edge_speed(c)
		traffic._pick_next(c)
	j.state = DONE


func _abandon(j: Job) -> void:
	## O veículo sumiu (tomado ou batido) com a equipe fora: ela fica a pé e segue com a vida.
	for p: Person in j.crew:
		if p.state != Person.DEAD and p.state != Person.RIDE:
			p.act_until = Clock.minutes
	_free_victims(j)
	j.state = DONE


func _free_victims(j: Job) -> void:
	## Ninguém veio: quem esperava o socorro no chão levanta quando der.
	for vic: Person in j.victims:
		if vic.alive() and vic.state == Person.ACT and vic.act_until > Clock.minutes + 1000.0:
			vic.act_until = Clock.minutes + 2.0


# ------------------------------------------------------------------ andar

func _walk(p: Person, target: Vector3, run: bool, then: Dictionary) -> void:
	target.y = _ground(target)
	p.goal = {"act": "reacao", "bid": -1, "floor": 0, "then": then}
	p.path = PackedVector3Array([target])
	p.path_i = 0
	p.state = Person.WALK
	p.running = run
	p.pose = "correr" if run else "andar"
	p.label = String(then.get("label", ""))
	p.in_uniform = true


func _ground(at: Vector3) -> float:
	if game.get("region") != null and game.region and game.region.data:
		return game.region.data.height(at.x, at.z)
	return at.y


## Quantos chamados estão em cada fase (para o teste e para o painel).
func summary() -> Dictionary:
	var out := {"esperando": 0, "a_caminho": 0, "no_local": 0, "voltando": 0}
	for j: Job in jobs:
		match j.state:
			WAIT: out["esperando"] += 1
			DRIVE: out["a_caminho"] += 1
			OUT: out["no_local"] += 1
			BACK: out["voltando"] += 1
	return out
