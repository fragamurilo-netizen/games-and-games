extends Node3D
## O bairro lá embaixo: ruas com trânsito, calçadas, praças arborizadas, prédios baixos com
## terraços ocupados em volta e torres ao fundo. Tudo procedural, em meia dúzia de malhas.
const PITCH := 46.0
const ROAD := 11.0
const WALK := 2.6
const REACH := 6
const CARS := [Color("d9dadb"), Color("22262b"), Color("8d959c"), Color("b3261e"), Color("1f4f82"), Color("e9e4d6"), Color("f0b429"), Color("3f5a49")]

var _rng := RandomNumberGenerator.new()
var _center := Vector2.ZERO
var _first := Vector2.ZERO
var _y := 0.0
var _trees: Array[Transform3D] = []


func build(w: float, d: float, drop: float, seed: int, layer: int) -> void:
	name = "Cidade"
	_rng.seed = seed
	_center = Vector2(w, d) * 0.5
	_first = Vector2(maxf(w * 0.5 + 9.0, 27.0), maxf(d * 0.5 + 9.0, 21.0))
	_y = -drop - 0.5
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://assets/shaders/city_ground.gdshader")
	ground.set_shader_parameter("center", _center)
	ground.set_shader_parameter("first", _first)
	ground.set_shader_parameter("pitch", PITCH)
	ground.set_shader_parameter("road", ROAD)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	plane.material = ground
	floor_.mesh = plane
	floor_.position = Vector3(_center.x, _y, _center.y)
	_add(floor_, layer)
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://assets/shaders/skyline.gdshader")
	facade.set_shader_parameter("street_y", _y)
	var mb := MeshBatch.new()
	# O próprio prédio, do nosso andar até a rua.
	mb.box(Transform3D(Basis.IDENTITY, Vector3(_center.x, _y * 0.5 - 0.55, _center.y)), Vector3(w + 0.4, -_y - 0.9, d + 0.4), facade, Color(0.86, 0.9, 0.93))
	_street_trees(_first.x - ROAD * 0.5 - 1.4, _first.y - ROAD * 0.5 - 1.4, Vector2.ZERO)
	for i in range(-REACH, REACH + 1):
		for j in range(-REACH, REACH + 1):
			if i == 0 and j == 0:
				continue
			_block(mb, facade, i, j, drop)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	_add(mi, layer)
	_plant(layer)
	_traffic(layer)


func _add(n: GeometryInstance3D, layer: int) -> void:
	n.layers = layer
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Quadra i, j: [centro, meia largura] em cada eixo, já sem as ruas.
func _span(i: int, first: float) -> Vector2:
	if i == 0:
		return Vector2(0.0, first - ROAD * 0.5)
	return Vector2(signf(i) * (first + PITCH * (absi(i) - 0.5)), (PITCH - ROAD) * 0.5)


func _block(mb: MeshBatch, facade: Material, i: int, j: int, drop: float) -> void:
	var sx := _span(i, _first.x)
	var sz := _span(j, _first.y)
	var c := Vector2(sx.x, sz.x) + _center
	var half := Vector2(sx.y, sz.y) - Vector2.ONE * WALK
	var ring := maxi(absi(i), absi(j))
	if ring <= 3:
		_street_trees(sx.y - 1.3, sz.y - 1.3, Vector2(sx.x, sz.x))
	if ring <= 2 and _rng.randf() < 0.26:
		_park(mb, c, half)
		return
	# Perto do escritório os vizinhos ficam abaixo do nosso piso, para não tapar a vista.
	var top := drop * 0.62 if ring == 1 else (drop * 1.05 if ring == 2 else 92.0)
	var low := 7.0 if ring < 3 else 24.0
	var parts := 2 if maxf(half.x, half.y) > 14.0 else 1
	var long_x := half.x >= half.y
	for k in parts:
		var size := Vector2(half.x * 2.0 / (parts if long_x else 1), half.y * 2.0 / (1 if long_x else parts)) - Vector2.ONE * _rng.randf_range(1.0, 4.0)
		var at := c
		if parts == 2:
			at += (Vector2(half.x, 0) if long_x else Vector2(0, half.y)) * (k - 0.5)
		var h := roundf(_rng.randf_range(low, top) / 3.4) * 3.4
		_building(mb, facade, at, size, h, ring)


func _building(mb: MeshBatch, facade: Material, at: Vector2, size: Vector2, h: float, ring: int) -> void:
	var tint: Color = [Color(1, 0.98, 0.94), Color(0.98, 0.88, 0.75), Color(0.80, 0.87, 0.92), Color(0.93, 0.74, 0.63), Color(0.78, 0.82, 0.76), Color(0.96, 0.92, 0.84)][_rng.randi() % 6]
	mb.box(Transform3D(Basis.IDENTITY, Vector3(at.x, _y + h * 0.5, at.y)), Vector3(size.x, h, size.y), facade, tint, true)
	var y := _y + h
	var lid := Mats.painted([Color("8d8a83"), Color("a9a294"), Color("777c80"), Color("9b7460")][_rng.randi() % 4], 0.92)
	var trim := Mats.painted(Color("d8d2c4"), 0.8)
	mb.box_at(Vector3(at.x, y + 0.05, at.y), Vector3(size.x, 0.1, size.y), lid)
	if ring > 3:
		mb.box_at(Vector3(at.x, y + 1.4, at.y), Vector3(size.x * 0.4, 2.8, size.y * 0.4), trim)
		return
	# Platibanda e o que mora em cima do telhado.
	for s: float in [-1.0, 1.0]:
		mb.box_at(Vector3(at.x + s * (size.x * 0.5 - 0.15), y + 0.45, at.y), Vector3(0.3, 0.9, size.y), trim)
		mb.box_at(Vector3(at.x, y + 0.45, at.y + s * (size.y * 0.5 - 0.15)), Vector3(size.x, 0.9, 0.3), trim)
	var steel := Mats.painted(Color("c3c8cb"), 0.45, 0.4)
	var dark := Mats.painted(Color("33383c"), 0.7)
	var q := Vector2(size.x * 0.27, size.y * 0.25)
	mb.box_at(Vector3(at.x - q.x, y + 1.3, at.y - q.y), Vector3(3.4, 2.6, 3.0), trim)
	mb.box_at(Vector3(at.x - q.x, y + 1.0, at.y - q.y + 1.52), Vector3(0.9, 2.0, 0.05), dark)
	for k in 3:
		var p := Vector3(at.x + q.x + (k - 1) * 2.1, y + 0.65, at.y - q.y)
		mb.box_at(p, Vector3(1.5, 1.1, 1.2), steel)
		mb.cyl(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.58, 0)), 0.42, 0.42, 0.06, dark, Color.WHITE, 12)
	match _rng.randi() % 5:
		0:    # piscina e espreguiçadeiras
			var pool := Vector3(at.x + q.x * 0.5, y + 0.2, at.y + q.y)
			mb.box_at(pool - Vector3(0, 0.02, 0), Vector3(size.x * 0.52, 0.2, size.y * 0.4), Mats.painted(Color("b78b5d"), 0.8))
			mb.box_at(pool + Vector3(0, 0.09, 0), Vector3(size.x * 0.34, 0.05, size.y * 0.2), Mats.painted(Color("2bb3cf"), 0.05, 0.0, 1.0))
			for k in 4:
				mb.box_at(pool + Vector3((k - 1.5) * 1.5, 0.3, size.y * 0.15), Vector3(0.6, 0.22, 1.5), Mats.painted([Color("f4f1e8"), Color("ff8a5c")][k % 2], 0.8))
		1:    # horta e pergolado
			for k in 3:
				mb.box_at(Vector3(at.x + (k - 1) * size.x * 0.26, y + 0.3, at.y + q.y), Vector3(size.x * 0.19, 0.5, size.y * 0.28), Mats.painted(Color("5f8f45"), 0.95))
			_trees.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.5), Vector3(at.x, y, at.y + q.y * 1.4)))
		2:    # placas solares
			for k in 4:
				mb.box(Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(at.x + (k - 1.5) * size.x * 0.2, y + 0.75, at.y + q.y)), Vector3(size.x * 0.17, 0.07, size.y * 0.3), Mats.painted(Color("14263f"), 0.12, 0.2, 0.8))
		3:    # caixas d'água
			for k in 2:
				mb.cyl(Transform3D(Basis.IDENTITY, Vector3(at.x + k * 3.0, y + 1.5, at.y + q.y)), 1.15, 1.25, 1.9, Mats.painted(Color("3f7fb8"), 0.5), Color.WHITE, 16)
				mb.box_at(Vector3(at.x + k * 3.0, y + 0.3, at.y + q.y), Vector3(2.2, 0.6, 2.2), trim)
		4:    # heliponto
			mb.cyl(Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.4, at.y + q.y * 0.6)), minf(size.x, size.y) * 0.26, minf(size.x, size.y) * 0.26, 0.3, Mats.painted(Color("50575c"), 0.8), Color.WHITE, 28)
			for v: Array in [[-0.9, 0.0, 0.4, 2.6], [0.9, 0.0, 0.4, 2.6], [0.0, 0.0, 1.6, 0.4]]:
				mb.box_at(Vector3(at.x + v[0], y + 0.57, at.y + q.y * 0.6 + v[1]), Vector3(v[2], 0.02, v[3]), Mats.painted(Color("f3c23c"), 0.7))


func _park(mb: MeshBatch, c: Vector2, half: Vector2) -> void:
	var grass := Mats.painted(Color("426f28"), 0.96)
	var path := Mats.painted(Color("d2b98c"), 0.95)
	mb.box_at(Vector3(c.x, _y + 0.1, c.y), Vector3(half.x * 2, 0.2, half.y * 2), grass)
	for a: float in [0.6, -0.6]:
		mb.box(Transform3D(Basis(Vector3.UP, a), Vector3(c.x, _y + 0.21, c.y)), Vector3(half.x * 1.9, 0.03, 2.2), path)
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3(c.x, _y + 0.24, c.y)), 5.0, 5.0, 0.06, path, Color.WHITE, 28)
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3(c.x, _y + 0.5, c.y)), 2.7, 2.7, 0.6, Mats.painted(Color("cbc4b5"), 0.7), Color.WHITE, 28)
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3(c.x, _y + 0.81, c.y)), 2.4, 2.4, 0.03, Mats.painted(Color("35a7c4"), 0.05, 0.0, 1.0), Color.WHITE, 28)
	for k in 30:
		var p := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (half - Vector2.ONE * 1.5)
		if p.length() > 6.5:
			_tree(Vector3(c.x + p.x, _y + 0.2, c.y + p.y), _rng.randf_range(0.9, 1.6))


func _street_trees(hx: float, hz: float, offset: Vector2) -> void:
	var c := _center + offset
	for s: float in [-1.0, 1.0]:
		for k in range(-2, 3):
			if _rng.randf() < 0.75:
				_tree(Vector3(c.x + k * hx * 0.42, _y, c.y + s * hz), _rng.randf_range(0.6, 0.95))
			if _rng.randf() < 0.75:
				_tree(Vector3(c.x + s * hx, _y, c.y + k * hz * 0.42), _rng.randf_range(0.6, 0.95))


func _tree(at: Vector3, size: float) -> void:
	_trees.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.85, 1.2), size)), at))


func _plant(layer: int) -> void:
	var mb := MeshBatch.new()
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.roughness = 0.95
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), 0.2, 0.13, 2.4, leaf, Color("5b4330"), 6)
	for v: Array in [[0.0, 3.7, 0.0, 1.9], [1.05, 3.1, 0.35, 1.25], [-0.85, 3.2, 0.75, 1.3], [-0.2, 3.0, -1.0, 1.25], [0.35, 4.8, -0.1, 1.15]]:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(v[0], v[1], v[2])), Vector3(v[3], v[3] * 0.82, v[3]), leaf, Color("2f5c22").lerp(Color("6f9438"), (v[1] - 3.0) / 2.0), 5, 8)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mb.commit()
	mm.instance_count = _trees.size()
	for i in _trees.size():
		mm.set_instance_transform(i, _trees[i])
		var hue := _rng.randf()
		mm.set_instance_color(i, Color("d07fd0") if hue > 0.94 else (Color("ffd45a") if hue > 0.89 else Color.WHITE.lerp(Color(0.72, 0.85, 0.7), _rng.randf())))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	_add(n, layer)


func _car_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/shaders/city_car.gdshader")
	# [centro, tamanho, parte, estreitamento do topo]
	for v: Array in [[Vector3(0, 0.62, 0), Vector3(1.8, 0.62, 4.3), 0.0, 0.94], [Vector3(0, 1.17, -0.25), Vector3(1.6, 0.5, 2.3), 1.0, 0.74], [Vector3(0, 1.44, -0.25), Vector3(1.2, 0.05, 1.6), 0.0, 0.95],
			[Vector3(0.6, 0.66, 2.13), Vector3(0.36, 0.17, 0.08), 2.0, 1.0], [Vector3(-0.6, 0.66, 2.13), Vector3(0.36, 0.17, 0.08), 2.0, 1.0], [Vector3(0.6, 0.7, -2.13), Vector3(0.38, 0.15, 0.08), 3.0, 1.0],
			[Vector3(-0.6, 0.7, -2.13), Vector3(0.38, 0.15, 0.08), 3.0, 1.0], [Vector3(0, 0.27, 1.35), Vector3(1.78, 0.5, 0.6), 1.0, 1.0], [Vector3(0, 0.27, -1.35), Vector3(1.78, 0.5, 0.6), 1.0, 1.0]]:
		var h: Vector3 = v[1] * 0.5
		var pts: Array[Vector3] = []
		for y: float in [-1.0, 1.0]:
			var k: float = v[3] if y > 0.0 else 1.0
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(v[0] + Vector3(q.x * h.x * k, y * h.y, q.y * h.z * k))
		for f: Array in [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
			var n: Vector3 = (pts[f[1]] - pts[f[0]]).cross(pts[f[3]] - pts[f[0]]).normalized()
			if n.dot((pts[f[0]] + pts[f[2]]) * 0.5 - (v[0] as Vector3)) < 0.0:
				n = -n
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = pts[f[tri[0]]]
				var b: Vector3 = pts[f[tri[1]]]
				var c: Vector3 = pts[f[tri[2]]]
				var order := [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
				for p: Vector3 in order:
					st.set_normal(n)
					st.set_uv(Vector2(v[2], 0))
					st.add_vertex(p)
	st.set_material(paint)
	return st.commit()


func _traffic(layer: int) -> void:
	var rows: Array[Array] = []
	var run := 2.0 * PITCH * (REACH - 1)
	for axis in 2:
		var first := _first.x if axis == 0 else _first.y
		for k in range(-3, 3):
			var line := signf(k + 0.5) * (first + PITCH * (k if k >= 0 else -k - 1))
			for way: float in [-1.0, 1.0]:
				for n in _rng.randi_range(3, 6):
					var side := line + way * 2.6 * (-1.0 if axis == 1 else 1.0)
					var at := Vector3(_center.x + side, _y, _center.y) if axis == 0 else Vector3(_center.x, _y, _center.y + side)
					var yaw := (0.0 if way > 0 else PI) if axis == 0 else (PI * 0.5 if way > 0 else -PI * 0.5)
					rows.append([Transform3D(Basis(Vector3.UP, yaw), at), Color(7.0 + absi(k) * 0.9 + way, (n + _rng.randf() * 0.7) / 6.0, run, 0.0)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _car_mesh()
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_custom_data(i, rows[i][1])
		mm.set_instance_color(i, CARS[_rng.randi() % CARS.size()])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(_center.x - 400, _y - 1, _center.y - 400), Vector3(800, 5, 800))
	_add(n, layer)
