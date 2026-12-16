class_name CostaVerde
extends Node3D
## O mapa inteiro do estado de Costa Verde, carregado em células de 250 m em volta da câmera.
## Cada célula (relevo, vias, prédios gerados, plantas, postes, colisão) é montada numa thread
## (WorldCell.build) e só vira nó na thread principal, aos poucos, sem travar o jogo. Também
## cuida do mar (um plano que acompanha a câmera), dos rios e dos lagos. A fatia de Porto Aurora
## feita à mão continua no meio; o mapa gerado encosta nela.

const R_LOAD := 2            ## células carregadas em volta do foco (5 × 5 = 1,25 km)
const R_KEEP := 3            ## descarrega o que passar disso
const MAX_TASKS := 3
const SUB := 2               ## plantas divididas em 2 × 2 blocos por célula (corte por câmera)
const NO_SHADOW := ["capim", "capim_alto", "soja", "cana", "arbusto", "arbusto_seco", "rocha"]
const WATER_COLORS := {
	"barrento": [Color(0.55, 0.45, 0.30), Color(0.33, 0.25, 0.15)],
	"escuro": [Color(0.32, 0.22, 0.12), Color(0.07, 0.05, 0.04)],
	"poluido": [Color(0.42, 0.44, 0.33), Color(0.18, 0.2, 0.14)],
	"verde": [Color(0.32, 0.52, 0.42), Color(0.08, 0.2, 0.18)],
	"lago": [Color(0.3, 0.58, 0.6), Color(0.05, 0.2, 0.28)],
}

var data := WorldData.new()
var veg := Vegetation.new()
var focus := Vector3.ZERO
var ready_ok := false
var cells: Dictionary = {}           # Vector2i -> Cell
var _tasks: Dictionary = {}          # Vector2i -> id da tarefa
var _done: Array = []                # [Vector2i, WorldCell, Dictionary multimesh]
var _mutex := Mutex.new()
var m_terrain: ShaderMaterial
var m_road: ShaderMaterial
var m_facade: ShaderMaterial
var lamp_mesh: Mesh
var ocean: MeshInstance3D
var _shapes_trunk: Dictionary = {}   # raio em cm -> CylinderShape3D
var stats := {"cells": 0, "ms_build": 0.0, "ms_inst": 0.0}


class Cell:
	var key: Vector2i
	var root: Node3D
	var body: StaticBody3D
	var lights: Array = []


func setup(pa_terrain: Terrain, city_root: Node3D) -> bool:
	name = "CostaVerde"
	var t0 := Time.get_ticks_msec()
	if not data.load_all():
		return false
	data.pa_terrain = pa_terrain
	veg.load_defs()
	veg.build_meshes()
	_materials()
	lamp_mesh = ObjectBuilder.mesh_for("poste_luz", 0)
	# o mar da fatia vira o mar do estado inteiro
	if city_root:
		for nm in ["mar"]:
			var n := city_root.get_node_or_null(nm)
			if n:
				n.queue_free()
	_ocean()
	_rivers()
	_lakes()
	ready_ok = true
	print("[costa_verde] dados prontos em %d ms" % (Time.get_ticks_msec() - t0))
	return true


func _materials() -> void:
	m_terrain = ShaderMaterial.new()
	m_terrain.shader = load("res://assets/shaders/terrain_world.gdshader")
	m_terrain.set_shader_parameter("relevo_tex", ImageTexture.create_from_image(data.relevo_img))
	m_terrain.set_shader_parameter("world_rect", Vector4(data.x0, data.z0, data.res, 0.0))
	m_terrain.set_shader_parameter("world_size", Vector2(data.w, data.h))
	m_terrain.set_shader_parameter("sea_level", data.sea_level)
	m_road = ShaderMaterial.new()
	m_road.shader = load("res://assets/shaders/road.gdshader")
	m_facade = ShaderMaterial.new()
	m_facade.shader = load("res://assets/shaders/facade.gdshader")


# ------------------------------------------------------------------ água

func _water_mat(kind: String, flow := 0.0) -> ShaderMaterial:
	## Mar: water.gdshader. Rios e lagos: water_calm.gdshader (quase sem onda, correnteza).
	var m := ShaderMaterial.new()
	if not WATER_COLORS.has(kind):
		m.shader = load("res://assets/shaders/water.gdshader")
		return m
	m.shader = load("res://assets/shaders/water_calm.gdshader")
	var cc: Array = WATER_COLORS[kind]
	var muddy := kind in ["barrento", "escuro", "poluido"]
	m.set_shader_parameter("shallow", cc[0])
	m.set_shader_parameter("deep", cc[1])
	m.set_shader_parameter("depth_scale", 1.4 if muddy else 0.7)
	m.set_shader_parameter("murk", 0.8 if muddy else 0.0)
	m.set_shader_parameter("flow", flow)
	return m


func _ocean() -> void:
	ocean = MeshInstance3D.new()
	ocean.name = "mar"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1500, 1500)
	pm.subdivide_width = 150
	pm.subdivide_depth = 150
	ocean.mesh = pm
	ocean.material_override = _water_mat("mar")
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.position = Vector3(0, data.sea_level, 0)
	add_child(ocean)


func _rivers() -> void:
	var holder := Node3D.new()
	holder.name = "rios"
	add_child(holder)
	for r: Dictionary in data.meta.get("rios", []):
		var pts: Array = r["pts"]
		var mat := _water_mat(String(r.get("cor", "verde")), 0.6)
		var arcs := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			arcs.append(arcs[i - 1] + Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).length())
		var start := 0
		while start < pts.size() - 1:
			var end := mini(start + 40, pts.size() - 1)
			var g := GeoBuf.new()
			for i in range(start, end + 1):
				var p: Array = pts[i]
				var a: Array = pts[maxi(i - 1, 0)]
				var b: Array = pts[mini(i + 1, pts.size() - 1)]
				var t := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
				var nrm := Vector3(-t.y, 0, t.x)
				var hw := float(p[3]) * 0.5 + 1.5
				var y := maxf(float(p[2]), data.sea_level + 0.04) + 0.02
				var c := Vector3(float(p[0]), y, float(p[1]))
				g.vert(c - nrm * hw, Vector3.UP, Color.WHITE, Vector2(-hw, arcs[i]), Vector2.ZERO)
				g.vert(c + nrm * hw, Vector3.UP, Color.WHITE, Vector2(hw, arcs[i]), Vector2.ZERO)
			for k in end - start:
				var q := k * 2
				g.idx.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])
			var mi := MeshInstance3D.new()
			mi.mesh = g.to_mesh(mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
			start = end


func _lakes() -> void:
	var holder := Node3D.new()
	holder.name = "lagos"
	add_child(holder)
	var mat := _water_mat("lago")
	for l: Dictionary in data.meta.get("lagos", []):
		var poly := PackedVector2Array()
		for p: Array in l["pts"]:
			poly.append(Vector2(float(p[0]), float(p[1])))
		if poly.size() > 2 and poly[0].distance_to(poly[poly.size() - 1]) < 1.0:
			poly.remove_at(poly.size() - 1)
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			poly.reverse()
			tri = Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			push_warning("lago sem triângulos: %s" % l.get("nome", ""))
			continue
		var y := float(l["nivel"]) + 0.02
		var g := GeoBuf.new()
		for p in poly:
			g.vert(Vector3(p.x, y, p.y), Vector3.UP, Color.WHITE, p, Vector2.ZERO)
		for i in range(0, tri.size(), 3):
			# winding para cima
			var a := poly[tri[i]]
			var b := poly[tri[i + 1]]
			var c := poly[tri[i + 2]]
			if (b - a).cross(c - a) > 0.0:
				g.idx.append_array([tri[i], tri[i + 2], tri[i + 1]])
			else:
				g.idx.append_array([tri[i], tri[i + 1], tri[i + 2]])
		var mi := MeshInstance3D.new()
		mi.name = String(l.get("nome", "lago"))
		mi.mesh = g.to_mesh(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)


# ------------------------------------------------------------------ células

static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / WorldData.CELL)), int(floor(p.z / WorldData.CELL)))


func preload_around(p: Vector3, radius := 1) -> void:
	## Monta já (sem thread) as células em volta de p; usado no começo e no teletransporte.
	focus = p
	var c0 := cell_of(p)
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var k := c0 + Vector2i(dx, dz)
			if cells.has(k) or _tasks.has(k):
				continue
			var t := Time.get_ticks_usec()
			var wc := WorldCell.build(data, veg, k.x, k.y)
			var mm := _multimesh_buffers(wc)
			stats["ms_build"] += (Time.get_ticks_usec() - t) / 1000.0
			_instantiate(k, wc, mm)


func _process(_delta: float) -> void:
	if not ready_ok:
		return
	ocean.global_position = Vector3(snappedf(focus.x, 50.0), data.sea_level, snappedf(focus.z, 50.0))
	var c0 := cell_of(focus)
	# 1) pede as que faltam (mais perto primeiro)
	if _tasks.size() < MAX_TASKS:
		var want: Array = []
		for dz in range(-R_LOAD, R_LOAD + 1):
			for dx in range(-R_LOAD, R_LOAD + 1):
				var k := c0 + Vector2i(dx, dz)
				if not cells.has(k) and not _tasks.has(k) and _inside(k):
					want.append(k)
		want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c0).length_squared() < (b - c0).length_squared())
		for k: Vector2i in want:
			if _tasks.size() >= MAX_TASKS:
				break
			_tasks[k] = WorkerThreadPool.add_task(_build_task.bind(k), false, "celula")
	# 2) monta no máximo uma pronta por quadro
	var item: Array = []
	_mutex.lock()
	if not _done.is_empty():
		item = _done.pop_front()
	_mutex.unlock()
	if not item.is_empty():
		var k: Vector2i = item[0]
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
		_tasks.erase(k)
		if absi(k.x - c0.x) <= R_KEEP and absi(k.y - c0.y) <= R_KEEP and not cells.has(k):
			_instantiate(k, item[1], item[2])
	# 3) solta as longe
	for k: Vector2i in cells.keys():
		if absi(k.x - c0.x) > R_KEEP or absi(k.y - c0.y) > R_KEEP:
			_free_cell(k)


func _inside(k: Vector2i) -> bool:
	var x := k.x * WorldData.CELL
	var z := k.y * WorldData.CELL
	return x >= data.x0 and z >= data.z0 and x < data.x0 + data.w * data.res and z < data.z0 + data.h * data.res


func _build_task(k: Vector2i) -> void:
	var t := Time.get_ticks_usec()
	var wc := WorldCell.build(data, veg, k.x, k.y)
	var mm := _multimesh_buffers(wc)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	_mutex.lock()
	stats["ms_build"] += ms
	_done.append([k, wc, mm])
	_mutex.unlock()


func _multimesh_buffers(wc: WorldCell) -> Dictionary:
	## espécie -> [bloco] -> PackedFloat32Array (12 floats por planta), feito na thread
	var out := {}
	var sub_size := WorldData.CELL / SUB
	for sp: String in wc.plants:
		var groups := {}
		for xf: Transform3D in wc.plants[sp]:
			var si := clampi(int((xf.origin.x - wc.ox) / sub_size), 0, SUB - 1)
			var sj := clampi(int((xf.origin.z - wc.oz) / sub_size), 0, SUB - 1)
			var g := sj * SUB + si
			if not groups.has(g):
				groups[g] = PackedFloat32Array()
			var b := xf.basis
			var o := xf.origin
			(groups[g] as PackedFloat32Array).append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
		out[sp] = groups
	var lb := PackedFloat32Array()
	for xf: Transform3D in wc.lamps:
		var b := xf.basis
		var o := xf.origin
		lb.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
	out["__postes"] = {0: lb}
	return out


func _instantiate(k: Vector2i, wc: WorldCell, mm: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var c := Cell.new()
	c.key = k
	c.root = Node3D.new()
	c.root.name = "celula_%d_%d" % [k.x, k.y]
	add_child(c.root)
	# relevo
	var tr: Dictionary = wc.terrain
	if not (tr["i"] as PackedInt32Array).is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = tr["v"]
		arr[Mesh.ARRAY_NORMAL] = tr["n"]
		arr[Mesh.ARRAY_INDEX] = tr["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, m_terrain)
		_mesh(c.root, "relevo", am, true)
	if not wc.roads.is_empty():
		_mesh(c.root, "vias", wc.roads.to_mesh(m_road), false)
	if not wc.structs.is_empty():
		_mesh(c.root, "estruturas", wc.structs.to_mesh(m_facade), true)
	if not wc.facades.is_empty():
		_mesh(c.root, "predios", wc.facades.to_mesh(m_facade), true)
	# plantas
	for sp: String in mm:
		var mesh: Mesh = lamp_mesh if sp == "__postes" else veg.meshes.get(sp)
		if mesh == null:
			continue
		var groups: Dictionary = mm[sp]
		for g in groups:
			var buf: PackedFloat32Array = groups[g]
			if buf.is_empty():
				continue
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.mesh = mesh
			m.instance_count = buf.size() / 12
			m.buffer = buf
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = m
			if sp in NO_SHADOW:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.root.add_child(mmi)
	# colisão: relevo, prédios, troncos
	c.body = StaticBody3D.new()
	c.body.collision_layer = 1
	c.body.collision_mask = 0
	c.root.add_child(c.body)
	var cp := ConcavePolygonShape3D.new()
	cp.backface_collision = true
	cp.set_faces(tr["faces"])
	var cs := CollisionShape3D.new()
	cs.shape = cp
	c.body.add_child(cs)
	var owner_id := c.body.create_shape_owner(c.body)
	var first := true
	for bx: Array in wc.boxes:
		var bs := BoxShape3D.new()
		bs.size = bx[1]
		var oid := owner_id if first else c.body.create_shape_owner(c.body)
		first = false
		c.body.shape_owner_set_transform(oid, bx[0])
		c.body.shape_owner_add_shape(oid, bs)
	for tk: Array in wc.trunks:
		var r: float = tk[1]
		var key := int(round(r * 20.0))
		if not _shapes_trunk.has(key):
			var cy := CylinderShape3D.new()
			cy.radius = maxf(key / 20.0, 0.08)
			cy.height = 4.0
			_shapes_trunk[key] = cy
		var oid := owner_id if first else c.body.create_shape_owner(c.body)
		first = false
		c.body.shape_owner_set_transform(oid, Transform3D(Basis.IDENTITY, (tk[0] as Vector3) + Vector3(0, 2.0, 0)))
		c.body.shape_owner_add_shape(oid, _shapes_trunk[key])
	c.lights = wc.lights
	cells[k] = c
	stats["cells"] += 1
	stats["ms_inst"] += (Time.get_ticks_usec() - t0) / 1000.0


func _mesh(parent: Node3D, nm: String, mesh: Mesh, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _free_cell(k: Vector2i) -> void:
	var c: Cell = cells[k]
	cells.erase(k)
	c.root.queue_free()


func _exit_tree() -> void:
	for k in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.clear()


# ------------------------------------------------------------------ serviços

func lights_near(p: Vector3, radius: float) -> Array:
	var out: Array = []
	var r2 := radius * radius
	for c: Cell in cells.values():
		for l: Vector3 in c.lights:
			if Vector2(l.x - p.x, l.z - p.z).length_squared() < r2:
				out.append(l)
	return out


func place_name(p: Vector3) -> String:
	return data.place_name(p)


func ground_height(x: float, z: float) -> float:
	return data.height(x, z)


func in_handmade_slice(p: Vector3) -> bool:
	return data.pa_rect.has_point(Vector2(p.x, p.z))
