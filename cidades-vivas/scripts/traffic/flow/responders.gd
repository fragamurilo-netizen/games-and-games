class_name Responders
extends Node
## Central de ocorrências para as duas malhas viárias. Moradores chamam pelo
## LifeSystem e o jogador liga pelo celular. O veículo leva a própria equipe
## da simulação, que desembarca, presta socorro, faz o rescaldo ou investiga
## e retorna ao trânsito. Chamados próximos são atendidos pela mesma equipe.
## Números em data/traffic/fluxo.json, "atendimento".

enum { WAIT, DRIVE, OUT, BACK, DONE }

class Job:
	var kind := ""
	var protocol := 0
	var direct := false
	var note := ""
	var next_check := 0.0
	var treated: Dictionary = {}
	var city_car: Traffic.Car
	var graph_id := 0
	var officer: Cop
	var officer_person: Person
	var water: MeshInstance3D
	var extinguished := 0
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
var stats := {"apagados": 0, "chamados": 0, "juntados": 0, "despachados": 0, "chegaram": 0, "atendidos": 0, "hospital": 0, "obitos": 0, "desistiu": 0, "tempo_medio": 0.0}
var _clock := 0.0                # tempo de jogo: anda no passo da física, o mesmo dos carros
var _hooked := false
var _graph: StreetGraph


## Apenas protocolos do jogador ficam visíveis. Chamados de moradores
## são particulares, mesmo que duas ligações acabem na mesma ocorrência.
const PHONE := {190: "policia", 192: "socorro", 193: "bombeiros"}
const LABEL := {"policia": "190 · Polícia", "socorro": "192 · SAMU", "bombeiros": "193 · Bombeiros"}
const PHASE := ["Recebido", "Equipe a caminho", "Equipe no local", "Retorno à base", "Encerrado"]
var _protocol := 1
var _history: Array = []
var _shots: Array = []
var _patients := {}              # id do morador -> minuto da alta
var _next_visit := 0.0
var _clearance := preload("res://scripts/world/costa_verde/walk_clearance.gd").new()


func dial(number: int, pos: Vector3) -> String:
	if not PHONE.has(number) or not pos.is_finite():
		return "Número inválido."
	var kind: String = PHONE[number]
	var j := call_for(kind, pos)
	if j == null:
		return "Todas as equipes estão ocupadas. Tente novamente em instantes."
	var again := j.direct
	j.direct = true
	if not again:
		j.protocol = _protocol
		_protocol += 1
		if j.state == WAIT:
			j.t = minf(j.t, _clock + 3.0)
	return _report(j) + (" · Já registrado" if again else "")


func _report(j: Job) -> String:
	var phase: String = j.note if j.note != "" else PHASE[j.state]
	return "%s  ·  #%03d\n%s" % [LABEL[j.kind], j.protocol, phase]


func phone_status() -> String:
	var lines := PackedStringArray()
	for j: Job in jobs:
		if j.direct:
			lines.append(_report(j))
	for line: String in _history:
		lines.append(line)
	return "\n\n".join(lines)


func _update(j: Job, note: String, alert := false) -> void:
	if j.note == note:
		return
	j.note = note
	if j.direct and alert and game.get("phone"):
		game.phone.notify(LABEL[j.kind], note)


func snapshot() -> Dictionary:
	var active := []
	for j: Job in jobs:
		if j.state not in [WAIT, DRIVE, OUT]:
			continue
		active.append({"tipo": j.kind, "pos": [j.pos.x, j.pos.y, j.pos.z], "protocolo": j.protocol,
			"ligacoes": j.calls, "por": j.caller, "espera": maxf(0.0, j.t - _clock) if j.state == WAIT else 0.0})
	var ward := []
	for id: int in _patients:
		var patient: Person = game.life.find(id)
		# Passageiros de fora recebem novo id quando o tráfego renasce.
		if not patient or patient.origin.is_empty():
			ward.append([id, _patients[id]])
	return {"proximo": _protocol, "historico": _history.duplicate(), "ativos": active, "internacoes": ward}


func restore(data: Dictionary) -> void:
	# O tráfego é reconstruído ao carregar a partida. Refaça só os pedidos,
	# sem serializar nós, índices do grafo anterior ou duplicar passageiros.
	_protocol = maxi(1, int(data.get("proximo", 1)))
	_history = data.get("historico", []).slice(0, 3)
	_patients.clear()
	for row: Array in data.get("internacoes", []):
		if row.size() == 2:
			_patients[int(row[0])] = float(row[1])
	_rounds()
	for entry: Dictionary in data.get("ativos", []):
		var loc: Array = entry.get("pos", [])
		if loc.size() != 3:
			continue
		var j := call_for(str(entry.get("tipo", "")), Vector3(loc[0], loc[1], loc[2]))
		if j:
			j.protocol = int(entry.get("protocolo", 0))
			j.direct = j.protocol > 0
			j.calls = maxi(1, int(entry.get("ligacoes", 1)))
			j.caller = int(entry.get("por", -1))
			j.t = _clock + clampf(float(entry.get("espera", 0.0)), 0.0, 60.0)


func pursuit(at: Vector3) -> void:
	for active: Job in jobs:
		if active.kind == "policia" and active.state <= OUT and active.pos.distance_squared_to(at) < 8100.0:
			if active.state == WAIT:
				active.t = minf(active.t, _clock + 1.0)
			return
	var j := call_for("policia", at)
	if j:
		j.t = _clock + 1.0


## O tempo de procura passa mais devagar enquanto a patrulha se desloca.
## Uma viatura presa no trânsito não prolonga a busca indefinidamente.
func approaching(at: Vector3) -> bool:
	for j: Job in jobs:
		if j.kind == "policia" and j.state == DRIVE and _clock - j.t0 < 35.0 and j.pos.distance_squared_to(at) < 8100.0:
			return true
	return false


func _noise(at: Vector3, _radius: float, kind: String, _source: Node) -> void:
	if kind not in ["disparo", "explosao"]:
		return
	if _shots.size() >= 16:
		_shots.pop_front()
	_shots.append([at, _clock + float(cfg.get("seguranca_s", 6.0))])


func _unsafe(at: Vector3) -> bool:
	while not _shots.is_empty() and float(_shots[0][1]) <= _clock:
		_shots.pop_front()
	for event: Array in _shots:
		if at.distance_squared_to(event[0]) < 45.0 * 45.0:
			return true
	return false


func setup(g: Node, t: RegionTraffic) -> void:
	game = g
	traffic = t
	name = "Atendimento"
	rng.seed = int(DB.cfg("semente", 2026)) + 911
	cfg = t.cfg.get("atendimento", {})
	Bus.noise.connect(_noise)
	add_to_group("central_emergencia")


func fire_alarm(fire: FireArea) -> void:
	# Um morador precisa perceber o incêndio. Sem testemunha o jogador
	# ainda pode ligar para o 193. As ligações do mesmo local são agrupadas.
	if not game.get("life"):
		return
	for w: SimWorld in game.life.worlds():
		for p: Person in w.near(fire.global_position, 30.0):
			if not p.is_adult() or p.state in [Person.AWAY, Person.DEAD, Person.RIDE]:
				continue
			if not _contact(p.pos, fire.global_position, 30.0):
				continue
			game.life._call(p, {"pos": fire.global_position, "tipo": "bombeiros"})
			return


func _range(key: String, sub := "") -> float:
	var r: Variant = cfg.get(key, [10, 20])
	if sub != "":
		r = (r as Dictionary).get(sub, [10, 20])
	return rng.randf_range(float(r[0]), float(r[1]))


## Um chamado novo (também dá para chamar direto, sem passar pela LifeSystem).
func call_for(kind: String, pos: Vector3, caller: Person = null) -> Job:
	if not LABEL.has(kind) or not pos.is_finite():
		return null
	stats["chamados"] += 1
	for j: Job in jobs:
		if j.kind == kind and j.state <= OUT and absf(j.pos.y - pos.y) <= 3.0 and j.pos.distance_to(pos) < float(cfg.get("junta_m", 90) if kind == "policia" else 16.0):
			j.calls += 1
			if caller and j.caller < 0:
				j.caller = caller.id
			stats["juntados"] += 1
			return j
	if jobs.size() >= int(cfg.get("max_ativos", 4)):
		return null
	var j := Job.new()
	j.kind = kind
	j.pos = pos
	j.caller = caller.id if caller else -1
	j.t0 = _clock
	j.t = _clock + (1.0 if kind == "bombeiros" else _range("espera_s"))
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
	if not _patients.is_empty() and _clock >= _next_visit:
		_next_visit = _clock + 1.0
		_rounds()
	if jobs.is_empty():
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
			if j.direct:
				_history.push_front(_report(j))
				_history.resize(mini(_history.size(), 3))
			jobs.erase(j)


# ------------------------------------------------------------------ ida

func _base_map(at: Vector3) -> bool:
	return game.get("nav") and game.nav.grid.region.has_point(game.nav.cell_of(at))


func _vehicle(j: Job) -> String:
	var opts: Array = cfg.veiculo[j.kind]
	return String(opts[rng.randi() % opts.size()])


## Na área de Porto Aurora desenhada à mão o grafo é outro. O veículo
## respeita as conversões da RoadNet e freia pela mesma regra do tráfego.
func _urban_dispatch(j: Job) -> bool:
	var tr: Traffic = game.traffic
	var lane := tr.net.nearest_lane(j.pos, 150.0)
	var dest := int(lane[0])
	if dest < 0:
		return false
	var choice: Array = []
	var cost := INF
	for e: RoadNet.Edge in tr.net.edges:
		if e.kind != 0 or e.length < 20.0 or not tr._free_at(e.id, 6.0, 12.0):
			continue
		var at := e.point_at(6.0)
		var d := at.distance_to(j.pos)
		if d < 90.0 or d > 320.0 or d > cost or tr._observed(at) or traffic._in_view(at):
			continue
		var route := tr.net.find_path(e.id, dest)
		if route.is_empty():
			continue
		var length := 0.0
		for k: int in route:
			length += (tr.net.edges[k] as RoadNet.Edge).length
		if length < cost:
			cost = length
			choice = route
	if choice.is_empty():
		return false
	var car := tr._spawn(_vehicle(j), int(choice.pop_front()), 6.0)
	car.path = choice
	var end: RoadNet.Edge = tr.net.edges[dest]
	car.service_stop = {"edge": dest, "s": clampf(float(lane[1]), 2.0, maxf(2.0, end.length - 5.0))}
	game.crew._staff(car.v)
	j.city_car = car
	j.car = RegionTraffic.RCar.new()
	j.car.v = car.v
	_depart(j, cost)
	return true


func _depart(j: Job, distance: float) -> void:
	j.car.duty = j.kind
	j.car.v.siren_on = true
	j.car.v.set_lights(true)
	j.car.v.locked = true
	j.state = DRIVE
	j.t = _clock + maxf(float(cfg.get("desiste_s", 150)), distance / 6.0 + 60.0)
	stats["despachados"] += 1
	_update(j, "Equipe a caminho", true)


## A posição do chamado pode estar longe da câmera. Verifica a faixa
## que a equipe de fato vai ocupar, afastada do centro do cruzamento.
func _dispatch_start(edge: Vector2i) -> float:
	var net := traffic.net
	var s := maxf(5.0, net.radius(edge.x) + 1.0)
	if s > net.length(edge.x, edge.y) - net.radius(edge.y) - 5.0:
		return -1.0
	var at := net.point(edge.x, edge.y, s, net.lane_off(edge.x, edge.y, 0))
	if traffic.region.focus.distance_squared_to(at) < 45.0 * 45.0 or traffic._in_view(at):
		return -1.0
	return s if traffic._clear_for_car(at) else -1.0


func _dispatch(j: Job) -> void:
	if _clock - j.t0 > 55.0:
		_cancel(j, "Sem rota livre até o local")
		return
	if _base_map(j.pos):
		if not _urban_dispatch(j):
			j.t = _clock + 5.0
		return
	if not traffic._graph:
		return
	var graph: StreetGraph = traffic._graph
	j.dest = graph.nearest(j.pos, true, 205.0)
	if j.dest < 0:
		_cancel(j, "Sem acesso por estrada nas proximidades")
		return
	j.graph_id = graph.get_instance_id()
	# Primeiro compara distâncias pelas ruas, inclusive de ambulâncias que
	# ficaram livres após um atendimento. Nunca desvia viagens de moradores.
	var opts: Array = cfg.veiculo[j.kind]
	var best_car: RegionTraffic.RCar
	var best_len := INF
	for idle: RegionTraffic.RCar in traffic.cars:
		if idle.duty != "" or idle.resident >= 0 or idle.halt or idle.tu >= 0.0 or idle.in_j >= 0:
			continue
		if not is_instance_valid(idle.v) or idle.v.mode != Vehicle.AI or idle.v.kind not in opts:
			continue
		if idle.v.driver_id < 0 or idle.v.wrecked or idle.v.siren_on or idle.v.has_meta("boarding"):
			continue
		var route := graph.astar.get_id_path(idle.b, j.dest)
		if route.size() < 2:
			continue
		var distance := idle.v.global_position.distance_to(graph.pos[idle.b])
		for i in route.size() - 1:
			distance += graph.pos[route[i]].distance_to(graph.pos[route[i + 1]])
		if distance < best_len:
			best_car = idle
			best_len = distance
	var nm: Array = cfg.get("nasce_m", [240, 420])
	if j.direct or j.kind == "bombeiros" or (j.kind == "policia" and game.crime.wanted > 0):
		nm = cfg.get("urgencia_m", [95, 185])
	var best := Vector2i(-1, -1)
	var best_s := 0.0
	for tries in 12:
		var e := graph.random_car_edge(rng, j.pos, float(nm[0]), float(nm[1]))
		if e.x < 0:
			continue
		var start := _dispatch_start(e)
		if start < 0.0:
			continue
		var path := graph.astar.get_id_path(e.y, j.dest)
		if path.size() < 2:
			continue
		var plen := graph.pos[e.x].distance_to(graph.pos[e.y]) - start
		for i in path.size() - 1:
			plen += graph.pos[path[i]].distance_to(graph.pos[path[i + 1]])
		if plen < best_len:
			best_len = plen
			best = e
			best_s = start
	if best.x < 0 and not best_car:
		j.t = _clock + 5.0
		return
	var c := traffic.add_car(_vehicle(j), best.x, best.y, best_s, null, 0) if best.x >= 0 else best_car
	if not traffic.route_to(c, j.dest):
		if c != best_car:
			traffic._drop(c)
			c.v.queue_free()
		j.t = _clock + 5.0
		return
	j.car = c
	_depart(j, best_len)
	c.prof_id = "chamado"
	c.prof = (traffic.cfg.get("perfis", {}) as Dictionary).get("apressado", c.prof)
	c.k_vel = 1.0
	traffic._edge_speed(c)


func _cancel(j: Job, reason: String) -> void:
	stats["desistiu"] += 1
	_update(j, reason, true)
	_free_victims(j)
	if j.car and is_instance_valid(j.car.v) and j.car.v.mode == Vehicle.AI and not j.car.v.is_queued_for_deletion():
		_release(j)
	else:
		j.state = DONE


func _drive(j: Job) -> void:
	var c := j.car
	if OS.has_environment("CV_DEBUG_TRANSITO") and Engine.get_process_frames() % 60 == 0 and c and is_instance_valid(c.v):
		print("  [chamado %s] a %d b %d nxt %d dest %d dist %.0f vel %.1f tu %.1f in_j %d rota %d/%d halt %s modo %d" % [j.kind, c.a, c.b, c.nxt, j.dest, Vector2(c.v.global_position.x - j.pos.x, c.v.global_position.z - j.pos.z).length(), c.spd, c.tu, c.in_j, c.ri, c.route.size(), c.halt, c.v.mode])
	if c == null or not is_instance_valid(c.v) or c.v.mode != Vehicle.AI or c.v.is_queued_for_deletion():
		_cancel(j, "Equipe retirada de serviço")
		return
	if _clock > j.t:
		_cancel(j, "A equipe não conseguiu chegar")
		return
	if j.city_car:
		c.spd = j.city_car.spd
		if j.city_car.service_stop.get("chegou", false):
			_get_out(j)
		return
	# O índice do destino deixa de valer na troca de região.
	if not traffic._graph:
		return
	if j.graph_id != traffic._graph.get_instance_id():
		j.graph_id = traffic._graph.get_instance_id()
		j.dest = traffic._graph.nearest(j.pos, true, 205.0)
		if j.dest < 0 or (c.b != j.dest and c.a != j.dest and not traffic.route_to(c, j.dest)):
			_cancel(j, "Endereço fora da área de atendimento")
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
	if j.kind == "socorro" and _unsafe(j.pos):
		_update(j, "Aguardando a área ficar segura")
		return
	_update(j, "Equipe no local", true)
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
	v.siren_on = j.kind != "policia" or j.calls > 1    # luzes ficam girando no local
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
		elif j.kind == "bombeiros":
			run = true
			var approach := v.global_position - j.pos
			approach.y = 0.0
			target = j.pos + approach.normalized() * 6.0 + right * (k - 1) * 1.3
			then.label = "Abrindo linha de combate" if k == 0 else "Inspecionando a área"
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
	if caller.state in [Person.FLEE, Person.RIDE, Person.AWAY, Person.DEAD] or caller.goal.get("act") in ["caido_chao", "nocaute", "ferido_grave"]:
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
		if p.has_meta("obito_constatado") or p.state in [Person.AWAY, Person.RIDE] or absf(p.pos.y - pos.y) > 2.4:
			continue
		if p.state == Person.DEAD or act in ["caido_chao", "nocaute", "ferido_grave"] or p.health < 50.0:
			out.append(p)
	out.sort_custom(func(a: Person, b: Person) -> bool:
		if a.alive() != b.alive():
			return a.alive()
		return a.health < b.health)
	return out


# ------------------------------------------------------------------ no local

func _on_scene(j: Job) -> void:
	if j.car == null or not is_instance_valid(j.car.v) or j.car.v.mode != Vehicle.AI:
		_abandon(j)
		return
	if _clock < j.next_check:
		return
	j.next_check = _clock + 0.4
	if j.kind == "policia":
		if game.crime.wanted > 0 and j.officer_person == null and not j.crew.is_empty():
			_patrol(j)
		if j.officer_person and (not is_instance_valid(j.officer) or not j.officer.alive() or game.crime.wanted == 0):
			_rejoin(j)
		if is_instance_valid(j.officer) and j.officer.alive() and game.crime.wanted > 0:
			j.t = maxf(j.t, _clock + 2.0)
	elif j.kind == "socorro":
		if _unsafe(j.pos):
			_update(j, "Aguardando a área ficar segura")
			j.t = maxf(j.t, _clock + 8.0)
			return
		_triage(j)
	elif j.kind == "bombeiros":
		_extinguish(j)
	if _clock < j.t:
		return
	_rejoin(j)
	_end_water(j)
	_free_victims(j)
	for p: Person in j.crew:
		if p.state == Person.DEAD:
			continue
		var door := j.car.v.global_position + j.car.v.global_transform.basis.x * (j.car.v.width * 0.5 + 0.6)
		_walk(p, door, false, {"pose": "em_pe", "label": "Retornando à equipe", "mins": 999.0})
	if j.kind == "socorro" and j.treated.is_empty():
		_update(j, "Vistoria concluída sem paciente no local", true)
	elif j.kind == "bombeiros":
		_update(j, "Rescaldo concluído" if j.extinguished else "Vistoria concluída", true)
	elif j.kind == "policia":
		_update(j, "Atendimento encerrado", true)
	j.state = BACK
	j.t = _clock + 40.0


## O policial da patrulha sai do mesmo banco e usa o mesmo corpo que veio
## na viatura. Enquanto está como Cop, a ficha não anda sozinha no mapa.
func _patrol(j: Job) -> void:
	var p: Person = j.crew.back()
	if not p.alive() or p.state == Person.AWAY:
		return
	var officer := Cop.new()
	game.world.add_child(officer)
	p.in_uniform = true
	officer.setup(game, game.crime, rng.randi(), p)
	officer.global_position = p.pos
	officer.rotation.y = p.yaw
	officer.health = p.health
	game.crime.cops.append(officer)
	j.officer = officer
	j.officer_person = p
	p.state = Person.AWAY
	p.set_meta("em_patrulha", true)
	p.away_until = 1e12
	_update(j, "Patrulha em busca na região")


func _rejoin(j: Job) -> void:
	var p := j.officer_person
	if not p:
		return
	j.officer_person = null
	p.remove_meta("em_patrulha")
	p.state = Person.IDLE
	p.away_until = 0
	if is_instance_valid(j.officer):
		p.pos = j.officer.global_position
		p.health = j.officer.health
		game.crime.cops.erase(j.officer)
		j.officer.queue_free()
		j.officer = null
		if p.health <= 0.0:
			game.sim.kill(p)
			return
	game.sim.apply_then(p, {"pose": "em_pe_vigia", "label": "Vistoriando o local", "mins": 999.0})


func _contact(from: Vector3, to: Vector3, reach: float) -> bool:
	if from.distance_squared_to(to) > reach * reach or absf(from.y - to.y) > 2.1:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.1, to + Vector3.UP * 0.65, 1 | Door.LAYER_DOOR)
	return game.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _triage(j: Job) -> void:
	for p: Person in j.crew:
		if not p.alive() or p.state in [Person.AWAY, Person.FLEE, Person.RIDE]:
			continue
		if p.state == Person.WALK and p.path_i < p.path.size():
			continue
		var vic: Person
		for candidate: Person in j.victims:
			if candidate.state not in [Person.AWAY, Person.RIDE] and not j.treated.has(candidate.id) and _contact(p.pos, candidate.pos, 2.5):
				vic = candidate
				break
		if vic:
			_stabilize(j, vic, p)
		elif j.direct and not j.treated.has(-1) and game.player.health < 99.0 and game.player.health > 0.0 and _contact(p.pos, game.player.global_position, 3.0):
			game.player.health = maxf(game.player.health, 80.0)
			p.pose = "agachado"
			p.label = "Prestando primeiros socorros"
			j.treated[-1] = true
			stats["atendidos"] += 1
			_update(j, "Você recebeu primeiros socorros", true)
		else:
			for waiting: Person in j.victims:
				if j.treated.has(waiting.id) or waiting.state in [Person.AWAY, Person.RIDE]:
					continue
				if waiting.pos.distance_to(p.pos) > 2.0:
					var target := waiting.pos.move_toward(p.pos, 0.85)
					_walk(p, target, true, {"pose": "agachado", "face": waiting.pos, "label": "Fazendo a triagem", "mins": 999.0})
				break


func _stabilize(j: Job, vic: Person, medic: Person) -> void:
	var w: SimWorld = game.life.world_of(vic) if game.life else game.sim
	j.treated[vic.id] = true
	medic.pose = "agachado"
	medic.yaw = atan2(vic.pos.x - medic.pos.x, vic.pos.z - medic.pos.z)
	if vic.state == Person.DEAD:
		medic.label = "Constatando o óbito"
		vic.label = "Óbito constatado"
		vic.set_meta("obito_constatado", true)
		vic.remember(Clock.minutes, "Óbito constatado pelo socorro")
		stats["obitos"] += 1
		_update(j, "Óbito confirmado no local", true)
		return
	var nb: NpcBody = game.npcs.body_of(vic) if game.get("npcs") else null
	if nb and nb.has_meta("dano"):
		var wounds := Wounds.of(nb)
		wounds.bleed = 0.0
		wounds.shock *= 0.25
	stats["atendidos"] += 1
	var act := String(vic.goal.get("act", ""))
	if act not in ["ferido_grave", "nocaute"] and vic.health >= 35.0:
		medic.label = "Fazendo um curativo"
		vic.health = maxf(vic.health, 70.0)
		vic.act_until = Clock.minutes
		vic.remember(Clock.minutes, "Foi atendido pelo socorro na rua")
		_update(j, "Paciente atendido e liberado no local", true)
		return
	medic.label = "Estabilizando o paciente"
	vic.health = maxf(vic.health, 20.0)
	_patients[vic.id] = Clock.minutes + _range("internado_min")
	_admit(vic, _patients[vic.id])
	vic.remember(Clock.minutes, "Levado de ambulância para o hospital")
	if w is RegionSim:
		(w as RegionSim).touched[vic.id] = true
	stats["hospital"] += 1
	_update(j, "Paciente estabilizado e encaminhado ao hospital", true)


func _admit(p: Person, until: float) -> void:
	var w: SimWorld = game.life.world_of(p) if game.life else game.sim
	w._release(p)
	p.goal = {}
	p.path = PackedVector3Array()
	p.path_i = 0
	p.pose = "em_pe"
	p.set_meta("internado", true)
	p.state = Person.AWAY
	p.fear = 0.0
	p.act_until = until
	# A SimWorld usa away_until para o ônibus do trabalho. A alta deve
	# ocorrer sem embarque e sem pagamento de um turno que não aconteceu.
	p.away_until = until if p.id >= RegionSim.ID0 else 1e12
	p.label = "Internado no hospital"


func _rounds() -> void:
	for id: int in _patients.keys():
		var p: Person = game.life.find(id)
		# Um morador distante só é reconstruído quando a região volta a carregar.
		if not p:
			continue
		var until: float = _patients[id]
		if p.alive() and Clock.minutes < until:
			if p.state != Person.RIDE and (p.state != Person.AWAY or not p.has_meta("internado")):
				_admit(p, until)
			continue
		_patients.erase(id)
		p.remove_meta("internado")
		if not p.alive():
			continue
		p.health = maxf(p.health, 82.0)
		p.remember(Clock.minutes, "Recebeu alta do hospital")
		if p.state == Person.AWAY and p.origin.is_empty():
			p.state = Person.IDLE
			p.away_until = 0.0
			p.label = "Recebeu alta"


## O jato só é montado se o bombeiro estiver em posição, com o foco à
## vista. A distância e o arco são atualizados no mesmo ritmo da vistoria.
func _stream(j: Job, start: Vector3, end: Vector3) -> void:
	if not j.water:
		j.water = MeshInstance3D.new()
		j.water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.74, 0.89, 1.0, 0.68)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		j.water.material_override = mat
		var stream := ImmediateMesh.new()
		j.water.mesh = stream
		game.world.add_child(j.water)
	j.water.global_position = start
	var mesh := j.water.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var axis := end - start
	var side := axis.cross(Vector3.UP).normalized()
	for v: Vector3 in [side, axis.normalized().cross(side)]:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in 13:
			var t := k / 12.0
			var at := axis * t + Vector3.UP * t * (1.0 - t) * axis.length() * 0.22
			var width := 0.022 + t * t * 0.105
			mesh.surface_add_vertex(at - v * width)
			mesh.surface_add_vertex(at + v * width)
		mesh.surface_end()


func _end_water(j: Job) -> void:
	if j.water:
		j.water.queue_free()
		j.water = null


func _extinguish(j: Job) -> void:
	for node in get_tree().get_nodes_in_group("focos_incendio"):
		var fire := node as FireArea
		if not fire or fire.life <= 0.0 or fire.global_position.distance_to(j.pos) > 23.0:
			continue
		for p: Person in j.crew:
			if not p.alive() or p.state != Person.ACT or not _contact(p.pos, fire.global_position, 15.0):
				continue
			p.label = "Combatendo o incêndio"
			p.yaw = atan2(fire.global_position.x - p.pos.x, fire.global_position.z - p.pos.z)
			_stream(j, p.pos + Vector3.UP * 1.1, fire.global_position + Vector3.UP * 0.3)
			_update(j, "Equipe combatendo o fogo", true)
			j.t = maxf(j.t, _clock + 8.0)
			if fire.suppress(0.4):
				j.extinguished += 1
				stats["apagados"] += 1
				p.label = "Conferindo o rescaldo"
				_update(j, "Fogo controlado. Equipe em rescaldo", true)
			return
	_end_water(j)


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
	if j.city_car:
		j.city_car.service_stop.clear()
		j.city_car.wait_t = 0.0
		c.duty = ""
		if is_instance_valid(c.v):
			c.v.siren_on = false
			c.v.locked = false
	elif c and is_instance_valid(c.v):
		c.halt = false
		c.shift_target = 0.0
		c.duty = ""
		c.v.siren_on = false
		c.v.locked = false
		c.route = PackedInt64Array()
		if traffic._graph and c in traffic.cars:
			traffic._profile(c)
			traffic._edge_speed(c)
			traffic._pick_next(c)
	j.state = DONE


func _abandon(j: Job) -> void:
	_rejoin(j)
	_end_water(j)
	_update(j, "Veículo indisponível", true)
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
	p.path = footpath(p.pos, target)
	p.path_i = 0
	p.state = Person.WALK
	p.running = run
	p.pose = "correr" if run else "andar"
	p.label = String(then.get("label", ""))
	p.in_uniform = true


func footpath(start: Vector3, target: Vector3) -> PackedVector3Array:
	if _base_map(start) and _base_map(target):
		var here: Dictionary = game.city.index.building_at(start)
		var dest: Dictionary = game.city.index.building_at(target)
		return game.nav.path(start, here.building.bid if here.building else -1, maxi(here.floor, 0),
			target, dest.building.bid if dest.building else -1, maxi(dest.floor, 0))
	if not game.region or not game.region.data:
		return PackedVector3Array([target])
	var data: WorldData = game.region.data
	var points := PackedVector3Array([target])
	if traffic._graph and start.distance_to(target) > 40.0:
		points = traffic._graph.walk_path(start, target)
	var out := PackedVector3Array()
	var origin := start
	for waypoint in points:
		if origin.distance_squared_to(waypoint) < 0.01:
			continue
		var walls: Array = _clearance._near(origin, data)
		if origin.distance_to(waypoint) < 22.0:
			for wall in walls:
				waypoint = wall.exterior(waypoint)
		var detour := _clearance.avoid(origin, waypoint, walls)
		for via in detour:
			via.y = _ground(via)
			out.append(via)
			origin = via
	if _clearance._cache.size() > 80:
		_clearance.clear()
	return out if not out.is_empty() else PackedVector3Array([start])


func _ground(at: Vector3) -> float:
	if _base_map(at):
		return game.nav.ground_height(at)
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
