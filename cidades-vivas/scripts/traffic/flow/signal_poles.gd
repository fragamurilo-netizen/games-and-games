class_name SignalPoles
extends Node3D
## Os semáforos que se veem na rua: um poste com três luzes para cada chegada de cada cruzamento
## com semáforo da LaneNet, do lado direito de quem chega, virado para o motorista. Só existem
## perto do jogador; as luzes acendem conforme a fase que os carros estão obedecendo.

const RANGE := 240.0

var net: LaneNet
var region: RegionSim
var _curbs: Dictionary = {}      # grade de vias das células com semáforo ativo
var _lots: Dictionary = {}
var _heads: Dictionary = {}      # nó -> {vizinho: luz ativa}
var _roots: Dictionary = {}
var _next_scan := 0.0
var _last_focus := Vector3.INF

# A mesma peça atende tanto Porto Aurora quanto a malha regional. A face
# frontal olha para +Z. A lente superior repete a cor para a câmera inclinada.
const COLORS := [Color(0.04, 0.96, 0.42), Color(1.0, 0.69, 0.03), Color(1.0, 0.065, 0.045)]
const REACH := 2.55
const HEIGHT := 5.68
static var _posts: Dictionary = {}
static var _lenses: Array[ArrayMesh] = []


static func _model(side: int) -> ArrayMesh:
	if _posts.has(side):
		return _posts[side]
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.metallic = 0.3
	metal.roughness = 0.53
	var steel := Color("#52606a")
	var dark := Color("#191e25")
	var edge := Color("#e5e4d9")
	var b := MeshBatch.new()
	var x := -REACH * side
	b.cyl(Transform3D.IDENTITY, 0.19, 0.14, 0.36, metal, steel, 12)
	b.cyl(Transform3D.IDENTITY, 0.104, 0.073, HEIGHT, metal, steel, 12)
	for y: float in [0.48, 0.64]:
		b.cyl(Transform3D(Basis.IDENTITY, Vector3.UP * y), 0.108, 0.108, 0.08, metal, Color("#f8b42a"), 12)
	# Braço em balanço e mão francesa. A carcaça fica acima dos veículos.
	b.cyl(Transform3D(Basis(Vector3.BACK, side * PI * 0.5), Vector3.UP * HEIGHT), 0.085, 0.066, REACH, metal, steel, 12)
	b.tube(PackedVector3Array([Vector3.UP * (HEIGHT - 0.78), Vector3(x * 0.46, HEIGHT, 0)]), PackedFloat32Array([0.045, 0.045]), metal, steel, 8)
	var base := Vector3(x, HEIGHT, 0)
	b.rbox(Transform3D(Basis.IDENTITY, base), Vector3(0.64, 1.46, 0.28), 0.075, metal, dark)
	b.rbox(Transform3D(Basis.IDENTITY, base + Vector3.BACK * 0.135), Vector3(0.60, 1.42, 0.05), 0.024, metal, edge)
	b.rbox(Transform3D(Basis.IDENTITY, base + Vector3.BACK * 0.17), Vector3(0.53, 1.35, 0.075), 0.035, metal, dark)
	for i in 3:
		var center := base + Vector3(0, (i - 1) * 0.43, 0.204)
		b.sphere(Transform3D(Basis.IDENTITY, center), Vector3(0.175, 0.175, 0.06), metal, COLORS[i].darkened(0.77), 6, 14)
		b.box_at(center + Vector3(0, 0.19, 0.05), Vector3(0.4, 0.032, 0.145), metal, dark)
	_posts[side] = b.commit()
	return _posts[side]


static func make_head(parent: Node3D, at: Vector3, yaw: float, side := 1) -> MeshInstance3D:
	if _lenses.is_empty():
		for i in 3:
			var material := Mats.emissive(COLORS[i], 3.7)
			var lit := MeshBatch.new()
			var front := Vector3(0, (i - 1) * 0.43, 0.215)
			lit.sphere(Transform3D(Basis.IDENTITY, front), Vector3(0.18, 0.18, 0.085), material, Color.WHITE, 6, 14)
			lit.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.74, 0.02)), Vector3(0.53, 0.075, 0.26), 0.034, material)
			_lenses.append(lit.commit())
	var post := MeshInstance3D.new()
	post.mesh = _model(side)
	post.position = at
	post.rotation.y = yaw
	parent.add_child(post)
	var active := MeshInstance3D.new()
	active.position = Vector3(-REACH * side, HEIGHT, 0)
	active.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.add_child(active)
	return active


static func set_light(active: MeshInstance3D, phase: int) -> void:
	if active.mesh != _lenses[phase]:
		active.mesh = _lenses[phase]


func reset(n: LaneNet, r: RegionSim) -> void:
	net = n
	region = r
	for k in _roots:
		(_roots[k] as Node3D).queue_free()
	_roots.clear()
	_heads.clear()
	_curbs.clear()
	_lots.clear()
	_next_scan = 0.0
	_last_focus = Vector3.INF


func update(time: float, focus: Vector3) -> void:
	if net == null:
		return
	if time >= _next_scan or focus.distance_squared_to(_last_focus) > 30.0 * 30.0:
		_next_scan = time + 0.7
		_last_focus = focus
		for j: LaneNet.Junction in net.signals:
			var d := net.graph.pos[j.node].distance_to(focus)
			if d < RANGE and not _roots.has(j.node):
				_make(j)
			elif d > RANGE + 40.0 and _roots.has(j.node):
				(_roots[j.node] as Node3D).queue_free()
				_roots.erase(j.node)
				_heads.erase(j.node)
	for node in _heads:
		var j: LaneNet.Junction = net.junctions[node]
		var heads: Dictionary = _heads[node]
		for arm: int in heads:
			set_light(heads[arm], net.light(j, arm, time))


func _base_position(center: Vector3, out: Vector3, radius: float, hw: float) -> Vector3:
	# O braço da interseção pode ser oblíquo, ou estar junto de outra via.
	# Testar o pé do poste contra a malha original e manter a face para o motorista.
	var right := LaneNet.right_of(-out)
	if not region or not region.data:
		return center + out * (radius + 0.6) + right * (hw + 0.9)
	var data := region.data
	for side: float in [1.0, -1.0]:
		for advance: float in [0.6, 2.2, 4.0, 6.0, 8.0, 11.0]:
			for offset: float in [0.9, 1.65, 2.2]:
				var at := center + out * (radius + advance) + right * side * (hw + offset)
				var key := CostaVerde.cell_of(at)
				if not _curbs.has(key):
					var grid := WorldCell.new()
					grid.data = data
					grid._build_road_grid(data.roads_in_cell(key.x, key.y))
					_curbs[key] = grid
				var cell: WorldCell = _curbs[key]
				if cell._road_hw_at(Vector2(at.x, at.z), -1, 0.45) >= 0.0:
					continue
				var clear := true
				for lot: Dictionary in data._cached_buildings(key.x, key.y, _lots):
					if data._in_footprint(lot, at.x, at.z, 0.35):
						clear = false
						break
				if clear:
					return at
	return Vector3.INF


func _make(j: LaneNet.Junction) -> void:
	var root := Node3D.new()
	add_child(root)
	_roots[j.node] = root
	var heads := {}
	var p := net.graph.pos[j.node]
	for m: int in j.arms:
		var out := net.dir(j.node, m)
		var hw := net.graph.hw_of(j.node, m)
		var at := _base_position(p, out, j.radius, hw)
		if not at.is_finite():
			continue
		at.y = region._ground(Vector3(at.x, p.y + 1.0, at.z), false) if region else p.y
		# Se a esquina direita está ocupada, o braço sai da esquerda para a pista.
		var side := 1 if (at - p).dot(LaneNet.right_of(-out)) >= 0 else -1
		heads[m] = make_head(root, at, atan2(out.x, out.z), side)
	_heads[j.node] = heads
