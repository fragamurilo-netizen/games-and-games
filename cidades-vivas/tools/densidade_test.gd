extends Node
## A primeira passagem mede a agenda de segunda nas cinco praças com as nove células
## completas. A segunda mede os corpos HM08 e carros reais no início da partida.
## godot --headless --path . -- --tool=densidade_test
## godot --headless --path . -- --tool=densidade_test --partida

var npcs := NpcManager.new()
var sim: SimWorld
var region := RegionSim.new()
var life := LifeSystem.new()
var rt := RegionTraffic.new()
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", msg)


func _run() -> void:
	if "--partida" in OS.get_cmdline_user_args():
		await _start()
		return
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		get_tree().quit(1)
		return
	region.setup_region(self, cv, cv)
	life.setup(self)
	rt.region = region
	rt.cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	region.traffic_cfg = rt.cfg
	var visited := 0
	for city: Dictionary in cv.data.meta["cidades"]:
		if city["vila"]:
			continue
		visited += 1
		var ref: Array = DB.cities["porto_aurora"]["spawn_jogador"] if int(city["ordem"]) == 1 else city["c"]
		var center := Vector3(ref[0], 0, ref[1])
		var plaza := Vector3.INF
		for a: Dictionary in cv.data.meta["areas"]:
			if a["tipo"] != "praca":
				continue
			var p := Vector3(a["c"][0], 0, a["c"][1])
			if cv.data.pa_rect.grow(80.0).has_point(Vector2(p.x, p.z)):
				continue
			if p.distance_squared_to(center) < plaza.distance_squared_to(center):
				plaza = p
		_check(plaza.is_finite(), "cidade sem praça")
		var t := Time.get_ticks_msec()
		Clock.minutes = 420.0
		region.prime(plaza)
		rt._graph = region.graph
		rt.net = region.lanes
		var peak := rt._target()
		_check(peak > 8 and peak <= int(rt.cfg["densidade"]["max_carros"]), "quantidade de viagens do pico")
		for i in 12:
			var e := rt._local_edge(plaza)
			_check(e.x >= 0 and region.graph.astar.are_points_connected(e.x, e.y), "trecho local sem ligação")
		print(city["nome"], " ", plaza, " ", region.people.size(), " moradores em ", Time.get_ticks_msec() - t, " ms")
		for hour: float in [7.0, 9.5, 12.5, 16.5, 18.0, 20.0, 3.0]:
			Clock.minutes = hour * 60.0
			_measure(plaza)
		_check(rt._target() < peak / 3.0, "pico e madrugada sem contraste")
	_check(visited == 5, "faltou testar uma cidade")
	# A travessia precisa detectar inclusive o carro que vem do setor vizinho.
	var at := Vector3(39, 0, 1)
	rt._add_ob(at + Vector3(6, 0, 0), Vector3(4, 0, 0), Vector3.RIGHT, 1, 2, RegionTraffic.K_CAR)
	_check(rt.crossing_blocked(at, Vector3.RIGHT, false), "travessia desprotegida")
	_check(not rt.crossing_blocked(at, Vector3.LEFT, false), "carro atrás travou a travessia")
	_check(not rt.crossing_blocked(at + Vector3.UP * 5, Vector3.RIGHT, false), "viaduto travou a travessia")
	_check(not rt._clear_for_car(at), "carro novo sobre outro")
	life.free()
	rt.free()
	region.free()
	npcs.free()
	cv.free()
	print("DENSIDADE: ", "ok" if _fails == 0 else "%d falhas" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _measure(plaza: Vector3) -> void:
	var near := 0
	var close := 0
	var outside := 0
	var fronts := 0
	var walks := 0
	var distinct := {}
	var labels := {}
	for p: Person in region.people:
		region._settle_now(p)
		var d := Vector2(p.pos.x - plaza.x, p.pos.z - plaza.z).length()
		if p.state == Person.AWAY or region._passing(p):
			continue
		outside += 1
		var place: Dictionary = p.goal.get("place", {})
		if place.has("fachada"):
			fronts += 1
			var b := region.data.building(int(place.fachada))
			var offset := Basis(Vector3.UP, -float(b.rot)) * (p.pos - Vector3(b.x, p.pos.y, b.z))
			_check(offset.z > float(b.d) * 0.5 and absf(offset.x) > 0.5, "cliente na parede ou na porta")
			_check(p.is_adult(), "menor incluído em intervalo de adulto")
		if d < NpcManager.R_IN:
			if p.goal.get("faz") == "caminhada":
				walks += 1
				distinct[Vector2i(int(p.pos.x), int(p.pos.z))] = true
				p.on_screen = true
				region.place_life.tick(p, 0.02)
				_check(p.state == Person.WALK and p.path.size() == 1, "caminhada não começou")
				p.on_screen = false
			near += 1
			if d < 20.0:
				close += 1
			labels[p.label] = int(labels.get(p.label, 0)) + 1
	if Clock.hour() == 7:
		_check(near >= 5 and close >= 3, "praça vazia no começo")
		_check(walks >= 2 and distinct.size() > 1, "caminhantes no mesmo ponto")
	if Clock.hour() == 3:
		_check(near < 4, "praça cheia de madrugada")
	if Clock.hour() in [7, 12, 20]:
		_check(fronts > 0, "nenhuma pessoa no comércio")
	print("  %s rua=%d 62m=%d 20m=%d voltas=%d comércio na região=%d carros=%d %s" % [Clock.hhmm(), outside, near, close, walks, fronts, rt._target(), labels])


func _start() -> void:
	life.free()
	rt.free()
	region.free()
	npcs.free()
	var g: Node = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	_check(g.built, "a montagem do jogo falhou")
	Weather.current.force("sol")
	var start := Time.get_ticks_msec()
	for sec: int in [2, 4, 8, 15]:
		while Time.get_ticks_msec() - start < 1000 * sec:
			await get_tree().process_frame
		var r: RegionSim = g.region
		var traffic: RegionTraffic = g.region_traffic
		var at: Vector3 = g.player.global_position
		var near := 0
		var close := 0
		var walking := 0
		var cars := 0
		var moving := 0
		var labels := {}
		for id: int in g.npcs.bodies:
			if id < RegionSim.ID0:
				continue
			var p := r.person(id)
			near += 1
			if p.pos.distance_to(at) < 20.0:
				close += 1
			if p.state == Person.WALK:
				walking += 1
			labels[p.label] = int(labels.get(p.label, 0)) + 1
		for c: RegionTraffic.RCar in traffic.cars:
			if c.v.global_position.distance_to(at) < 140.0:
				cars += 1
				if c.spd > 0.5:
					moving += 1
		_check(near <= int(r.cfg.max_corpos) and g.npcs.bodies.size() <= NpcManager.MAX_BODIES, "excedeu corpos")
		_check(r._body_jobs.size() <= NpcManager.MAX_JOBS, "excedeu trabalhos de montagem")
		_check(traffic.cars.size() <= int(r.cfg.max_carros), "excedeu veículos")
		if sec == 15:
			_check(near >= 6 and close >= 3 and walking >= 2, "sem movimento na partida")
			_check(cars >= 3 and moving > 0, "sem trânsito local")
			_check(g.life.stats.rodas > 0, "nenhuma conversa na praça")
		print("PARTIDA %ds %s %d ativos, %d corpos, %d a 20m, %d andando, %d rodas, %d/%d carros a 140m, %.2f ms + %.2f ms (agenda + trânsito), %s" % [sec, Clock.hhmm(), r.people.size(), near, close, walking, g.life.stats.rodas, cars, traffic.cars.size(), r.cost_ms, traffic.cost_ms, labels])
	get_tree().quit(0 if _fails == 0 else 1)
