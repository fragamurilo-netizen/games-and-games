extends Node
## Verifica a posição efetiva de postes, árvores e semáforos em relação
## ao asfalto da célula de destino, inclusive ao cruzar uma divisa.
## godot --headless --path . -- --tool=obstaculos_test

var d := WorldData.new()
var checked := {}
var blocked := {}
var grids := {}


func _check(p: Vector3, kind: String, margin: float) -> void:
	checked[kind] = int(checked.get(kind, 0)) + 1
	var key := CostaVerde.cell_of(p)
	if not grids.has(key):
		var c := WorldCell.new()
		c.data = d
		c._build_road_grid(d.roads_in_cell(key.x, key.y))
		grids[key] = c
	var grid: WorldCell = grids[key]
	if grid._road_hw_at(Vector2(p.x, p.z), -1, margin, p.y) < 0:
		return
	blocked[kind] = int(blocked.get(kind, 0)) + 1
	if int(blocked[kind]) <= 4:
		print("  %s na pista em %s" % [kind, p])


func _ready() -> void:
	if not d.load_all():
		get_tree().quit(1)
		return
	var veg := Vegetation.new()
	veg.load_defs()
	WorldCell.prepare_services(d)
	var cells := {}
	for z in range(-5, -2):
		for x in range(2, 5):
			cells[Vector2i(x, z)] = true
	for i in range(13, d._vias_offs.size(), 1031):
		var rd := d.road(i)
		if int(rd.cls) <= 2:
			cells[CostaVerde.cell_of(rd.pts[0])] = true
	for key: Vector2i in cells:
		var cell := WorldCell.build(d, veg, key.x, key.y)
		for name: String in cell.poles:
			for xf: Transform3D in cell.poles[name]:
				_check(xf.origin, "postes" if name.begins_with("poste") else "objetos", 0.20)
		for xf: Transform3D in cell.lamps:
			_check(xf.origin, "luminárias", 0.15)
		for name: String in cell.plants:
			var radius := veg.collision_radius(name)
			if radius <= 0.0:
				continue
			for xf: Transform3D in cell.plants[name]:
				_check(xf.origin, "árvores", radius * xf.basis.x.length())
	var graph := StreetGraph.new()
	graph.build(d, Vector2i(2, -5), Vector2i(4, -3), d.pa_rect)
	var network := LaneNet.new()
	network.build(graph, {})
	var region := RegionSim.new()
	region.data = d
	var signals := SignalPoles.new()
	add_child(signals)
	signals.reset(network, region)
	for j: LaneNet.Junction in network.signals:
		signals._make(j)
		for post: Node3D in signals._roots[j.node].get_children():
			_check(post.global_position, "semáforos", 0.1)
	d.wilds.data = null
	region.free()
	signals.free()
	print("obstaculos_test em %d células, amostras %s, invasões %s" % [cells.size(), checked, blocked])
	get_tree().quit(0 if blocked.is_empty() else 1)
