extends Node
## godot --headless --path . -- --tool=traffic_lights_test
## Examina as fases e os postes físicos nas cinco cidades e na área inicial.

var failures := 0
var checks := 0
var cfg: Dictionary
var data := WorldData.new()


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures < 7:
			printerr("FALHA: ", label)
		failures += 1


func _local() -> void:
	var world := Node3D.new()
	add_child(world)
	var city := CityBuilder._begin(DB.cities["porto_aurora"], world)
	CityBuilder._build_signals(city)
	var tr := Traffic.new()
	tr.city = city
	tr.net = city.net
	var count := {}
	for h: Dictionary in city.signal_heads:
		count[h.inter] = int(count.get(h.inter, 0)) + 1
	for it: RoadNet.Inter in city.net.inters:
		if not it.lights:
			_check(not count.has(it.id), "sinal sem controle correspondente")
			continue
		var arrivals := {}
		for eid in it.conns:
			var connector: RoadNet.Edge = city.net.edges[eid]
			var entry: RoadNet.Edge = city.net.edges[connector.prev[0]]
			arrivals[[entry.road, entry.direction]] = true
		_check(count.get(it.id, 0) == arrivals.size(), "faltou sinal na área inicial")
	_check(not city.signal_heads.is_empty(), "área inicial sem semáforos")
	for k in int(tr.net.cycle() * 2):
		tr.time = k * 0.5
		tr._update_signals()
		for h: Dictionary in city.signal_heads:
			var it: RoadNet.Inter = tr.net.inters[h.inter]
			var expected := tr.net.signal_state(it, h.axis, tr.time)
			_lens(h.lens, expected)
			_check(expected == LaneNet.RED or tr.net.signal_state(it, 1 - h.axis, tr.time) == LaneNet.RED, "sinais incompatíveis na área inicial")
	tr.free()
	print("Área inicial — %d cruzamentos, %d sinais de aproximação" % [city.net.inters.size(), city.signal_heads.size()])
	world.free()


func _lens(active: MeshInstance3D, phase: int) -> void:
	_check(active.is_visible_in_tree() and active.mesh != null, "lente apagada")
	var lit := active.mesh.surface_get_material(0) as StandardMaterial3D
	_check(lit.emission_enabled and lit.emission.is_equal_approx(SignalPoles.COLORS[phase]), "lente fora de fase")
	var bounds := active.mesh.get_aabb()
	_check(bounds.end.y > 0.73 and bounds.size.x >= 0.5, "repetidor superior ausente")
	_check(bounds.position.y < (phase - 1) * 0.43 - 0.12, "lente frontal ausente")


func _region(city: Dictionary) -> void:
	var ref: Array = DB.cities["porto_aurora"]["spawn_jogador"] if int(city.ordem) == 1 else city.c
	var at := CostaVerde.cell_of(Vector3(ref[0], 0, ref[1]))
	var graph := StreetGraph.new()
	graph.build(data, at - Vector2i.ONE, at + Vector2i.ONE, data.pa_rect)
	var network := LaneNet.new()
	network.build(graph, cfg)
	var region := RegionSim.new()
	region.data = data
	var poles := SignalPoles.new()
	add_child(poles)
	poles.reset(network, region)
	var approaches := 0
	var missing := 0
	var secondary := network.g_main + network.t_yellow + network.t_allred
	var phases := [0.2, network.g_main + 0.2, secondary - 0.2, secondary + 0.2,
		secondary + network.g_side + 0.2, network.cycle() - 0.2]
	for j: LaneNet.Junction in network.signals:
		var center := graph.pos[j.node]
		var t0 := network.cycle() - j.offset
		var opened := {}
		for t: float in phases:
			poles.update(t0 + t, center)
			if not poles._heads.has(j.node):
				_check(false, "não carregou sinais em " + city.nome)
				break
			var heads: Dictionary = poles._heads[j.node]
			var axis := -1
			for m: int in j.arms:
				var phase := network.light(j, m, t0 + t)
				if phase != LaneNet.RED:
					_check(axis < 0 or axis == j.axis[m], "abriu eixos conflitantes")
					axis = j.axis[m]
				var expected_walk: bool = (j.axis[m] == 1 and t < network.g_main) or (j.axis[m] == 0 and t >= secondary and t < secondary + network.g_side)
				_check(network.pedestrian_green(j, m, t0 + t, 1.5) == expected_walk, "pedestre liberado na fase errada")
				opened[[j.axis[m], phase]] = true
				if heads.has(m):
					_lens(heads[m], phase)
		_check(opened.size() == 6, "alguma fase não ocorreu")
		var count := (poles._heads.get(j.node, {}) as Dictionary).size()
		approaches += count
		missing += j.arms.size() - count
		_check(count == j.arms.size(), "sem poste em %s %s" % [city.nome, center])
	print("%s — %d cruzamentos, %d regulados, %d postes, %d ausentes" % [city.nome, network.junctions.size(), network.signals.size(), approaches, missing])
	_check(not network.signals.is_empty(), "nenhum semáforo em " + city.nome)
	poles.update(network.cycle() * 3.0, Vector3(500000, 0, 500000))
	_check(poles._heads.is_empty() and poles._roots.is_empty(), "postes distantes ficaram carregados")
	poles.free()
	region.free()


func _run() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	if not data.load_all():
		get_tree().quit(1)
		return
	_local()
	for city: Dictionary in data.meta.cidades:
		if not city.vila:
			_region(city)
	data.wilds.data = null
	print("Semáforos: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
