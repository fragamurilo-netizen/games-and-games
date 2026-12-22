extends Node
## godot --headless --path . -- --tool=trajetos_test
## Acrescente --mapa para testar percursos entre portas das cinco cidades.
## Geometria e decisões com relógio controlado. Não depende de um sorteio
## de trânsito colocar exatamente um motorista na frente de um pedestre.

const Clearance := preload("res://scripts/world/costa_verde/walk_clearance.gd")
var region_traffic := RegionTraffic.new()
var sim := RegionSim.new()
var _failures := 0
var _checks := 0
var cfg: Dictionary


func _ready() -> void:
	_run.call_deferred()


func _check(test: bool, msg: String) -> void:
	_checks += 1
	if not test:
		_failures += 1
		printerr("FALHA: ", msg)


func _graph(shift := false) -> StreetGraph:
	var g := StreetGraph.new()
	if shift:
		g._node(Vector3(12, 8, 15))
	var center := g._node(Vector3.ZERO)
	for arm: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var main := arm.x == 0
		g._link(center, g._node(arm * 80.0), WorldData.AVENIDA if main else WorldData.RUA, 8.5 if main else 5.2)
	for i in range(center, center + 5):
		g.car_nodes.append(i)
	return g


func _roads(g: StreetGraph) -> void:
	var tr := region_traffic
	tr._graph = g
	tr.net = LaneNet.new()
	tr.net.build(g, cfg)


func _walk(g: StreetGraph) -> void:
	var s := Vector3(-34, 0, 8)
	var e := Vector3(-28, 0, 8)
	var local := g.walk_path(s, e)
	_check(local[0] == s and local[-1] == e, "perdeu uma das portas")
	for pt in local:
		_check(pt.x >= -34.0 and pt.x <= -28.0 and pt.z >= 6.4, "cortou rua ou voltou à esquina")
	var path := g.walk_path(s, Vector3(29, 0, 8))
	var crossing := false
	for i in range(1, path.size()):
		var arm := region_traffic.net.crossing_arm(path[i - 1], path[i])
		if arm.x >= 0:
			_check(arm == Vector2i(0, 4), "braço errado da avenida")
			crossing = true
	_check(crossing, "não reconheceu a travessia")
	var turn := g.walk_path(s, Vector3(11, 0, -28))
	for i in range(1, turn.size()):
		var point := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, turn[i - 1], turn[i])
		_check(point.length() >= 5.9, "atalho pelo centro do cruzamento")
	var wall := Clearance.Wall.new({"x": 0.0, "z": 0.0, "rot": 0.56, "w": 8.0, "d": 10.0})
	var outside := wall.exterior(Vector3(1, 5.0, 1))
	_check(outside.y == 5.0 and wall.exterior(outside).is_equal_approx(outside), "destino preso na parede")
	var a := Vector3(-10, 3, 0)
	var b := Vector3(10, 3, 0)
	var detour := Clearance.new().avoid(a, b, [wall])
	_check(detour.size() > 1 and detour[-1] == b, "não desviou da casa rotacionada")
	for via in detour:
		_check(wall.hit(Vector3(a.x, 0, a.z), Vector3(via.x, 0, via.z)) == INF, "entrou pela parede")
		a = via


func _pedestrian() -> Person:
	var p := Person.new()
	p.id = 24
	p.state = Person.WALK
	p.pos = Vector3(-9.8, 0, 6.5)
	p.path = PackedVector3Array([Vector3(9.8, 0, 6.5)])
	p.mind = Mind.new()
	return p


func _crossing() -> void:
	var tr := region_traffic
	var p := _pedestrian()
	var j: LaneNet.Junction = tr.net.junctions[0]
	_check(j.ctrl == "semaforo", "sem semáforo no teste")
	tr.time = 4
	_check(sim._car_blocks(p) and p.get_meta("gesto_rua") == "olhar_faixa", "não conferiu o sinal")
	tr.time = 9
	_check(sim._car_blocks(p) and not p.get_meta("travessia").pede, "entrou com sinal fechado")
	tr.time = 30
	_check(not sim._car_blocks(p), "não avançou com sinal aberto")
	p.pos += Vector3.RIGHT * 4.0
	tr.time += tr.net.cycle() - 26.0
	_check(not sim._car_blocks(p), "ficou no meio do asfalto quando o sinal mudou")
	j.ctrl = "livre"
	p = _pedestrian()
	p.running = true
	tr.time += 1.0
	var at := p.pos + Vector3(2.2, 0, 6.0)
	tr._add_ob(at, Vector3.FORWARD * 12.0, Vector3.FORWARD, 1, 2, RegionTraffic.K_PLAYER_CAR)
	_check(sim._car_blocks(p) and tr.stats.sustos == 1, "correndo na chuva ignorou o carro")
	_check(p.get_meta("gesto_rua") == "recuo_faixa" and p.line != "", "faltou a reação local")
	_check(p.mind.emo.susto > 0.4 and p.mind.mem.size() == 1, "faltou lembrar do susto")
	tr.time += 0.2
	_check(sim._car_blocks(p) and tr.stats.sustos == 1, "susto duplicado a cada leitura")
	tr._ob_bucket.clear()
	tr.time += 1.0
	_check(not sim._car_blocks(p), "não retomou a travessia")
	p = _pedestrian()
	tr.time += 10.0
	var i := tr._add_ob(p.pos + Vector3(3.4, 0, -12), Vector3.BACK * 8.0, Vector3.BACK, 1, 2, RegionTraffic.K_CAR)
	_check(tr.crossing_blocked(p.pos, Vector3.RIGHT, false), "não antecipou o carro vindo da lateral")
	_check(sim._car_blocks(p), "entrou na frente do carro")
	tr._ob_pos[i] = p.pos + Vector3(3.4, 0, -4)
	tr._ob_vel[i] = Vector3.ZERO
	tr.time += 1.0
	_check(not sim._car_blocks(p) and p.get_meta("gesto_rua") == "agradecer_faixa", "motorista cedeu, mas o pedestre não reagiu")
	tr._ob_vel[i] = Vector3.FORWARD * 9.0
	_check(not tr.crossing_blocked(p.pos, Vector3.RIGHT, false), "esperou carro que já passou")
	tr._ob_vel[i] = Vector3.BACK * 9
	_check(not tr.crossing_blocked(p.pos + Vector3.UP * 5, Vector3.RIGHT, false), "travou o pedestre no viaduto")


func _cars() -> void:
	var tr := region_traffic
	var c := RegionTraffic.RCar.new()
	c.v = Vehicle.new()
	c.a = 1
	c.b = 0
	c.nxt = 4
	c.route = PackedInt64Array([0, 4])
	c.s = 28.0
	c.lat = tr.net.lane_off(c.a, c.b, 0)
	c.spd = 9.0
	tr._ob_bucket.clear()
	var q := tr.net.point(c.a, c.b, c.s + 15.0, c.lat)
	var i := tr._add_ob(q + Vector3.UP * 5.0, Vector3.ZERO, Vector3.FORWARD, 0.3, 0.3, RegionTraffic.K_PED)
	_check(tr._scan(c, 0.0, 26.0)[0] > 1e8, "motorista freou para pedestre em outro piso")
	tr._ob_pos[i] = q + Vector3.BACK * 3.6
	tr._ob_vel[i] = Vector3.FORWARD * SimWorld.WALK
	tr._ob_id[i] = 1000
	_check(tr._scan(c, 0, 26)[0] < 15.0, "motorista esperou o pedestre entrar sob o carro")
	tr._ob_vel[i] = Vector3.BACK * SimWorld.WALK
	_check(tr._scan(c, 0, 26)[0] > 1e8, "motorista freou para alguém se afastando")
	tr._ob_vel[i] = Vector3.FORWARD * SimWorld.WALK
	tr._ob_id[i] = 35
	_check(tr._scan(c, 0, 26)[0] > 1e8, "inventou travessia na esquina")
	tr._start_turn(c)
	c.tu = c.tlen * 0.4
	var before := tr._bez(c, tr._curve_time(c, c.tu))
	var last := c.t0
	for sample in range(1, 9):
		var pt := tr._bez(c, tr._curve_time(c, c.tlen * sample / 8.0))
		_check(absf(last.distance_to(pt) - c.tlen / 8.0) < c.tlen * 0.012, "velocidade irregular na curva")
		last = pt
	tr.cars.append(c)
	var old := tr._graph
	_roads(_graph(true))
	tr._rehome(old)
	_check(c.a == 2 and c.b == 1 and c.nxt == 5 and c.in_j == 1, "esqueceu a curva na mudança de célula")
	_check(c.tu > 0.0 and tr._bez(c, tr._curve_time(c, c.tu)).is_equal_approx(before), "saltou durante a curva")
	_check(tr._inside.get(1, []).has(c), "liberou a preferencial no meio da curva")
	tr._leave_junction(c)
	tr.cars.clear()
	c.v.free()


func _stairs() -> void:
	var p := _pedestrian()
	p.on_screen = true
	p.pos = Vector3.ZERO
	p.path = PackedVector3Array([Vector3.RIGHT * 20.0, Vector3.RIGHT * 30.0])
	for i in 300:
		p.pos += Vector3.RIGHT * SimWorld.WALK / 60.0
		sim._unstick(p, 1.0 / 60.0)
	_check(p.path_i == 0, "pulou um ponto apesar do avanço a 60 Hz")
	var steps := PackedVector3Array([Vector3(0, 0, 5), Vector3(3, 2, 5), Vector3(3, 2, 4), Vector3(0, 4, 4)])
	sim._route(p, Vector3(30, 0, 0), steps.duplicate(), PackedVector3Array())
	_check(p.pos == steps[-1] and p.path[3] == steps[0], "não iniciou a descida na soleira")
	sim._step(p, 0.3)
	_check(p.pos.y < 4.0 and p.pos.y > 3.5 and p.pos.x > 0.0, "perdeu a altura do lance superior")
	p.pos = Vector3.ZERO
	p.goal = {}
	sim._route(p, steps[0], PackedVector3Array(), steps)
	p.pos = steps[0]
	p.path_i = 1
	sim._step(p, 0.3)
	_check(p.pos.y > 0.0 and p.pos.y < 0.5 and p.pos.x > 0.0, "saltou para o lance de cima")
	_check(p.path[-1] == steps[-1], "o acesso não leva até a soleira")


func _gestures() -> void:
	var anim := HumanAnimator.new()
	for name: String in ["olhar_faixa", "recuo_faixa", "agradecer_faixa"]:
		anim.play_action(name)
		anim.action_t = anim.action_len * 0.25
		var bones := anim._base()
		_check(anim._action_layer(bones), "gesto ausente " + name)
		_check(bones[anim.B.CABECA] != Quaternion.IDENTITY, "cabeça parada " + name)
		for q: Quaternion in bones:
			_check(q.is_normalized() and q.is_finite(), "osso inválido " + name)


func _regional() -> void:
	var data := WorldData.new()
	if not data.load_all():
		_check(false, "falha ao abrir Costa Verde")
		return
	sim.data = data
	var visited := 0
	for city: Dictionary in data.meta.cidades:
		if city.vila:
			continue
		visited += 1
		var ref: Array = DB.cities["porto_aurora"]["spawn_jogador"] if int(city.ordem) == 1 else city.c
		var at := CostaVerde.cell_of(Vector3(ref[0], 0, ref[1]))
		var g := StreetGraph.new()
		g.build(data, at - Vector2i.ONE, at + Vector2i.ONE, data.pa_rect)
		_roads(g)
		var doors := PackedVector3Array()
		for z in range(at.y - 1, at.y + 2):
			for x in range(at.x - 1, at.x + 2):
				for b: Dictionary in data.buildings_in_cell(x, z):
					var door := sim._door(b)
					if not data.pa_rect.has_point(Vector2(door.x, door.z)):
						doors.append(door)
		var trips := 0
		var crossings := 0
		var protected := 0
		var longest := 0
		var p := Person.new()
		var clearance := Clearance.new()
		for i in range(1, doors.size(), maxi(doors.size() / 40, 1)):
			var start := doors[i - 1]
			var end := doors[(i + 17) % doors.size()]
			if start.distance_to(end) < 8.0:
				continue
			p.path = g.walk_path(start, end)
			_check(not p.path.is_empty() and p.path[-1] == end, "perdeu destino regional")
			p.pos = start
			p.path_i = 0
			# O mapa da serra tem trajetos longos de muitos segmentos. O
			# limite aqui é para os desvios novos, e não para a rota original.
			longest = maxi(longest, p.path.size())
			for leg in p.path.size() + 96:
				if p.path_i >= p.path.size():
					break
				var before := p.path.size()
				clearance.prepare(p, data)
				protected += int(p.path.size() > before)
				var point := p.path[p.path_i]
				if region_traffic.net.crossing_arm(p.pos, point).x >= 0:
					crossings += 1
				_check(point.is_finite(), "ponto inválido")
				p.pos = point
				p.path_i += 1
			_check(p.path_i == p.path.size(), "percurso não termina em " + String(city.nome))
			trips += 1
		print(city.nome, " — percursos ", trips, ", travessias ", crossings, ", desvios ", protected, ", maior rota ", longest, " pontos")
		_check(trips > 0, "sem percursos em " + String(city.nome))
	_check(visited == 5, "faltou uma cidade")
	data.wilds.data = null


func _run() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	sim.game = self
	var graph := _graph()
	_roads(graph)
	_walk(graph)
	_crossing()
	_cars()
	_gestures()
	_stairs()
	if "--mapa" in OS.get_cmdline_user_args():
		_regional()
	print("Percursos, travessias, reações e curvas: %d verificações, %d falhas" % [_checks, _failures])
	region_traffic.free()
	sim.free()
	get_tree().quit(1 if _failures else 0)
