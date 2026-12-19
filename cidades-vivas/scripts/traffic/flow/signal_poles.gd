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
var _heads: Dictionary = {}      # nó -> Array de [vizinho, lâmpada verde, amarela, vermelha]
var _roots: Dictionary = {}      # nó -> Node3D
var _t := 0.0
var _mat_pole: StandardMaterial3D
var _on: Array = []
var _off: Array = []
var _pole_mesh: CylinderMesh
var _head_mesh: BoxMesh
var _lamp_mesh: SphereMesh


func _init() -> void:
	_mat_pole = StandardMaterial3D.new()
	_mat_pole.albedo_color = Color(0.13, 0.14, 0.15)
	_mat_pole.roughness = 0.6
	for col: Color in [Color(0.15, 0.95, 0.35), Color(1.0, 0.78, 0.12), Color(1.0, 0.16, 0.12)]:
		var on := StandardMaterial3D.new()
		on.albedo_color = col
		on.emission_enabled = true
		on.emission = col
		on.emission_energy_multiplier = 3.2
		_on.append(on)
		var off := StandardMaterial3D.new()
		off.albedo_color = col.darkened(0.82)
		off.roughness = 0.4
		_off.append(off)
	_pole_mesh = CylinderMesh.new()
	_pole_mesh.top_radius = 0.06
	_pole_mesh.bottom_radius = 0.08
	_pole_mesh.height = 3.3
	_pole_mesh.radial_segments = 10
	_head_mesh = BoxMesh.new()
	_head_mesh.size = Vector3(0.3, 0.92, 0.24)
	_lamp_mesh = SphereMesh.new()
	_lamp_mesh.radius = 0.095
	_lamp_mesh.height = 0.19
	_lamp_mesh.radial_segments = 12
	_lamp_mesh.rings = 6


func reset(n: LaneNet, r: RegionSim) -> void:
	net = n
	region = r
	for k in _roots:
		(_roots[k] as Node3D).queue_free()
	_roots.clear()
	_heads.clear()
	_curbs.clear()
	_lots.clear()
	_t = 0.0


func update(time: float, focus: Vector3) -> void:
	if net == null:
		return
	_t -= 1.0 / 60.0
	if _t <= 0.0:
		_t = 0.7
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
		for h: Array in _heads[node]:
			var st := net.light(j, int(h[0]), time)
			for i in 3:
				var lamp: MeshInstance3D = h[1 + i]
				lamp.material_override = _on[i] if i == st else _off[i]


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
	var heads: Array = []
	var p := net.graph.pos[j.node]
	for m: int in j.arms:
		var out := net.dir(j.node, m)                 # do cruzamento para o braço
		var hw := net.graph.hw_of(j.node, m)
		var at := _base_position(p, out, j.radius, hw)
		if not at.is_finite():
			continue
		at.y = region._ground(Vector3(at.x, p.y + 1.0, at.z), false) if region else p.y
		var pole := Node3D.new()
		root.add_child(pole)
		pole.global_position = at
		pole.rotation.y = atan2(out.x, out.z)         # a frente (+Z) olha para quem chega
		var post := MeshInstance3D.new()
		post.mesh = _pole_mesh
		post.material_override = _mat_pole
		post.position = Vector3(0, 1.65, 0)
		pole.add_child(post)
		var head := MeshInstance3D.new()
		head.mesh = _head_mesh
		head.material_override = _mat_pole
		head.position = Vector3(0, 3.5, 0)
		pole.add_child(head)
		var lamps: Array = [m]
		for i in 3:
			var lamp := MeshInstance3D.new()
			lamp.mesh = _lamp_mesh
			lamp.position = Vector3(0, 3.5 - 0.29 + 0.29 * i, 0.12)   # verde embaixo, vermelho em cima
			lamp.material_override = _off[i]
			pole.add_child(lamp)
			lamps.append(lamp)
		heads.append(lamps)
	_heads[j.node] = heads
