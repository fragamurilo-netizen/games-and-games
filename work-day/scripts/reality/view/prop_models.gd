extends RefCounted


const FINISH := preload("res://assets/shaders/reality_prop.gdshader")
const Z := Basis(Vector3.RIGHT, PI / 2)
const X := Basis(Vector3.FORWARD, PI / 2)
const ZERO := Vector3.ZERO
const INOX := Color("c5ced2")
const PRETO := Color("26282e")
const MARFIM := Color("f6f0df")
const COBRE := Color("ba774b")
const OCEANO := Color("126074")
var distant := false
var b := MeshBatch.new()
var enamel := _finish(0.24)
var metal := _finish(0.24, 0.76, 1)
var matte := _finish(0.61)
var wood := _finish(0.58, 0.0, 2)
var fiber := _finish(0.87, 0.0, 3)
var rubber := _finish(0.82, 0.0, 5)

static func _finish(r: float, m := 0.0, style := 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("gloss", r)
	mat.set_shader_parameter("metal", m)
	mat.set_shader_parameter("style", style)
	return mat

func _glass(tint: Color) -> Material:
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = tint
	g.roughness = 0.075
	g.metallic_specular = 0.83
	g.rim_enabled = true
	g.rim = 0.4
	return g

func _box(p: Vector3, size: Vector3, r: float, mat: Material, color: Color, rot := Basis.IDENTITY) -> void:
	b.rbox(Transform3D(rot, p), size, r, mat, color, 1 if distant else 2)

func _oval(p: Vector3, size: Vector3, mat: Material, color: Color, rot := Basis.IDENTITY) -> void:
	b.sphere(Transform3D(rot, p), size, mat, color, 3 if distant else 5, 7 if distant else 12)

func _cyl(p: Vector3, radius: float, length: float, mat: Material, color: Color, rot := Basis.IDENTITY, sides := 32) -> void:
	b.cyl(Transform3D(rot, p - rot.y * length * 0.5), radius, radius, length, mat, color, mini(sides, 12) if distant else sides)


func _turn(profile: Array, mat: Material, col: Color, rot := Basis.IDENTITY, center := ZERO, seg := 40) -> void:
	if distant: seg = mini(14, seg)
	var s := b._s(mat)
	var base: int = s.v.size()
	for i in range(0, profile.size(), 2):
		var prev := maxi(i - 2, 0)
		var next := mini(i + 2, profile.size() - 2)
		var slope := Vector2(profile[next + 1] - profile[prev + 1], profile[prev] - profile[next]).normalized()
		for k in seg:
			var a := TAU * k / seg
			var axis := Vector3(cos(a), 0, sin(a))
			var n := rot * (axis * slope.x + Vector3.UP * slope.y)
			var point := axis * float(profile[i]) + Vector3.UP * float(profile[i + 1])
			b._vert(s, center + rot * point, n, col)
		for k in seg:
			var j := base + (i / 2) * seg + k
			var n: Vector3 = s.n[j]
			if i == 0:
				continue
			var q := base + (i / 2) * seg + (k + 1) % seg
			if profile[i] > 0:
				b._tri_idx(s, j, q, j - seg, n)
			if profile[i - 2] > 0:
				b._tri_idx(s, q, q - seg, j - seg, n)

func _rim(p: Vector3, radius: float, gauge: float, mat: Material, col: Color, rot := Basis.IDENTITY) -> void:
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	var count := 14 if distant else 40
	for k in count + 1:
		var a := TAU * k / count
		points.append(p + rot * Vector3(cos(a), 0, sin(a)) * radius)
		widths.append(gauge)
	b.tube(points, widths, mat, col, 4 if distant else 7)

func _liquid(id: String, ice := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_bebida.gdshader")
	var params := Vector4(-0.042, 0.034, 0.048, 0.034)
	var col := Color("e88324")
	if id == "taca":
		params = Vector4(0.009, 0.044, 0.082, 0.033)
		col = Color("841332")
	elif id == "caipirinha":
		params = Vector4(-0.036, 0.028, 0.042, 0.034)
		col = Color("c4d975")
	m.set_shader_parameter("fundo", params.x)
	m.set_shader_parameter("linha", params.y)
	m.set_shader_parameter("topo", params.z)
	m.set_shader_parameter("raio", params.w)
	m.set_shader_parameter("cor", Color("e7f6ff") if ice else col)
	m.set_shader_parameter("gelo", ice)
	m.set_shader_parameter("taca", id == "taca")
	return m


func _drink(id: String) -> void:
	var glass := _glass(Color(0.77, 0.94, 1, 0.18))
	var edge := _glass(Color(0.83, 0.96, 1, 0.47))
	if id == "taca":
		_turn([0, -71, 28, -71, 33, -70, 32, -68, 14, -66, 5, -63, 3, -57, 3, -4, 4, 2, 9, 5, 25, 11, 32, 19, 36, 33, 35, 50, 31, 72, 29, 84, 27.9, 84, 30, 72, 34, 50, 34.8, 33, 31, 20, 24, 13, 9, 8, 0, 8], glass, Color.WHITE)
		_turn([0, 9, 10, 9, 23, 14, 30, 20, 34.4, 33, 34.4, 45, 32, 44, 0, 44], _liquid(id), Color.WHITE)
		_rim(Vector3(0, 84, 0), 28.6, 0.74, edge, Color.WHITE)
		_rim(Vector3(0, -69, 0), 32, 1, edge, Color.WHITE)
		return
	var lime := id == "caipirinha"
	var top := 44.0 if lime else 50.0
	var base := 31 if lime else 26
	_turn([0, -top, base - 3, -top, base, -top + 2, base + 0.6, -top + 7, 35, top - 2, 35, top, 33.4, top, 33.4, top - 2, base - 1, -top + 10, base - 4, -top + 7, 0, -top + 7], glass, Color.WHITE)
	_rim(Vector3.UP * top, 34.2, 0.95, edge, Color.WHITE)
	_rim(Vector3.UP * (5 - top), base, 1.3, edge, Color.WHITE)
	_turn([0, 8 - top, base - 3, 8 - top, base - 1.6, 11 - top, 32, top - 15, 31, top - 16, 0, top - 16],
		_liquid(id), Color.WHITE)
	var ice := _liquid(id, true)
	for k in 6:
		var a := k * 2.4
		_box(Vector3(cos(a) * 17, top - 25 + k * 2.6, sin(a) * 17), Vector3(16, 15, 16), 3, ice, Color.WHITE, Basis.from_euler(Vector3(0.5 * k, a, 0.3)))
	if lime:
		var tilt := Basis(Vector3.BACK, 0.22)
		_cyl(Vector3(-12, 30, 0), 2.6, 130, enamel, Color("e35438"), tilt, 12)
		_cyl(Vector3(-12, 30, 0) + tilt.y * 65, 1.83, 0.4, matte, PRETO, tilt, 12)
		var pos := Vector3(28, 43, 5)
		var slice := Basis(Vector3.UP, 0.25) * Z
		_cyl(pos, 19, 4, matte, Color("65942c"), slice)
		_cyl(pos, 17.2, 4.25, enamel, Color("d6e67d"), slice)
		for k in 9:
			var a := TAU * k / 9
			var radius := slice * Vector3(cos(a), 0, sin(a))
			_box(pos + radius * 8, Vector3(16, 4.45, 0.72), 0.18, matte, MARFIM, slice * Basis(Vector3.UP, -a))
		_cyl(pos, 2, 4.6, matte, MARFIM, slice)

func _can() -> void:
	_turn([0, -58, 20, -58, 24, -61, 26, -61, 28, -58, 32, -53, 32.5, -50, 32.5, 49, 32, 52, 27, 57, 26, 60, 0, 60], metal, INOX)
	_turn([27, -59, 32.4, -53, 32.7, -50, 32.7, 49, 32.3, 52, 27, 57], _finish(0.29, 0.32, 4), Color("efa524"))
	_rim(Vector3.UP * 60.7, 26.2, 1.1, metal, INOX)
	_rim(Vector3.UP * 60.1, 23, 0.44, metal, Color("6a7074"))
	_oval(Vector3(0, 60.1, 11), Vector3(9, 0.5, 8), matte, PRETO)
	_box(Vector3(0, 61, -4), Vector3(13, 1.2, 20), 0.5, metal, INOX)
	_oval(Vector3(0, 61.6, -8), Vector3(4, 0.16, 5), metal, Color("69717a"))
	_cyl(Vector3(0, 61.7, 1), 2, 1, metal, INOX)
	if distant: return
	var drops := _glass(Color(0.82, 0.93, 1, 0.45))
	for k in 44:
		var a := 2.4 * k
		_oval(Vector3(cos(a) * 32.6, 44 * sin(k * 3.7), sin(a) * 32.6), Vector3(0.6, 1.1, 0.6) * (0.7 + 0.31 * cos(k)), drops, Color.WHITE)

func _plate() -> void:
	_turn([0, -5, 55, -5, 58, -10, 62, -10, 64, -6, 75, -4, 87, 1, 114, 7, 121, 9, 122, 11, 120, 13, 113, 12, 85, 6, 79, 4, 68, 3, 0, 3], enamel, MARFIM, Basis.IDENTITY, ZERO, 64)
	_rim(Vector3.UP * 12.3, 117, 0.97, enamel, OCEANO)
	_rim(Vector3.UP * 11.5, 111, 0.6, metal, COBRE)

func _pan() -> void:
	_turn([0, -21, 92, -21, 102, -20, 108, -17, 115, -7, 120, 12, 125, 21, 125, 23, 122, 23, 118, 14, 111, -5, 106, -13, 99, -16, 93, -17, 0, -17], matte, PRETO)
	_cyl(Vector3.DOWN * 21, 94, 3, metal, INOX)
	_rim(Vector3.UP * 22.6, 124, 1.6, metal, INOX)
	_box(Vector3(0, 4, -133), Vector3(28, 13, 45), 4, metal, INOX)
	_box(Vector3(0, 13, -210), Vector3(28, 19, 150), 8, matte, PRETO, Basis(Vector3.RIGHT, 0.1))
	_rim(Vector3(0, 20, -282), 9, 3.3, metal, INOX)
	for side: float in [-1.0, 1.0]:
		_oval(Vector3(side * 8, 4, -114), Vector3(3, 3, 2), metal, INOX)
	_cyl(Vector3(0, -15, 0), 96, 4, enamel, Color("a9501e"))
	for k in range(0, 40, 3 if distant else 1):
		var a := k * 2.4
		var p := Vector3(cos(a) * 13.5 * sqrt(k), -7 + 4 * sin(k), sin(a) * 13.5 * sqrt(k))
		var spin := Basis.from_euler(Vector3(sin(a) * 0.35, a, cos(a) * 0.24))
		match k % 4:
			0:
				_oval(p, Vector3(11, 10, 11), enamel, Color("cd381c"), spin)
				_oval(p + Vector3.UP * 9, Vector3(4, 1, 3), matte, Color("58703a"), spin)
			1: _box(p, Vector3(18, 12, 23), 3.5, rubber, Color("d09056"), spin)
			2:
				_cyl(p, 14, 7, matte, Color("587138"), spin)
				_cyl(p + spin.y * 3.5, 12, 1, enamel, Color("e7cf83"), spin)
			_: _oval(p, Vector3(9, 2.3, 18), matte, Color("648137"), spin)

func _utensil(id: String) -> void:
	if id == "garfo":
		_box(Vector3(0, 0, 22), Vector3(10, 4.6, 81), 2.1, metal, INOX)
		_box(Vector3(0, 0, 62), Vector3(6, 3, 25), 1, metal, INOX)
		_box(Vector3(0, 1, 78), Vector3(22, 3.4, 17), 1.6, metal, INOX, Basis(Vector3.RIGHT, -0.12))
		for i in 4:
			var x := (i - 1.5) * 6.2
			b.tube(PackedVector3Array([Vector3(x, 1, 81), Vector3(x, 0, 93), Vector3(x, 1, 106), Vector3(x, 4, 119)]), PackedFloat32Array([1.52, 1.36, 1.12, 0.34]), metal, INOX, 8)
		for i in 3:
			_box(Vector3(0, 2.27, -10 + i * 3), Vector3(6, 0.45, 0.87), 0.2, metal, COBRE)
	elif id == "espatula":
		_box(Vector3(0, 0, 65), Vector3(17, 14, 190), 6, wood, COBRE)
		_rim(Vector3(0, 0, -30), 5.6, 2.1, metal, INOX)
		_box(Vector3(0, 0, 156), Vector3(18, 15, 7), 3, metal, INOX)
		_box(Vector3(0, 0, 170), Vector3(48, 7.2, 26), 3.3, wood, COBRE)
		_box(Vector3(0, 0, 235), Vector3(48, 5, 16), 2.4, wood, COBRE)
		for i in 4:
			_box(Vector3((i - 1.5) * 13.4, 0, 205), Vector3(8, 6, 53), 2.8, wood, COBRE)
	elif id == "comida":
		_box(ZERO, Vector3(20, 15, 18), 3.1, rubber, Color("ae683b"), Basis(Vector3.UP, 0.6))
		for i in 5:
			_oval(Vector3(6 * cos(i), 7, 6 * sin(i)), Vector3(2, 1.2, 4), matte, MARFIM if i % 2 else Color("6d883e"), Basis(Vector3.UP, i))

func _clean(id: String) -> void:
	if id == "vassoura":
		_cyl(Vector3(0, 0, 600), 11, 1190, metal, OCEANO, Z, 16)
		_cyl(Vector3(0, 0, 65), 13, 125, rubber, PRETO, Z, 16)
		_rim(ZERO, 10, 4, matte, OCEANO)
		_cyl(Vector3(0, 0, 1168), 16, 51, matte, PRETO, Z, 16)
		_box(Vector3(0, 0, 1195), Vector3(300, 49, 32), 12, enamel, OCEANO)
		if distant:
			_box(Vector3(0, 0, 1236), Vector3(309, 44, 58), 4, fiber, MARFIM)
			return
		for i in 36:
			for j in 5:
				var x := (i - 17.5) * 8
				var y := (j - 2) * 8
				var turn := Basis(Vector3.UP, x * 0.001) * Basis(Vector3.RIGHT, -y * 0.005) * Z
				_cyl(Vector3(x * 1.03, y, 1236), 3.98, 58 + 3 * sin(i + j), fiber, MARFIM if i % 4 else Color("d58b37"), turn, 6)
	elif id == "esponja":
		_box(Vector3(0, 14, 0), Vector3(95, 22, 60), 5, rubber, Color("f1c13a"))
		_box(Vector3(0, -1, 0), Vector3(95, 8, 60), 3, fiber, Color("227653"))
		if distant: return
		for i in 63:
			_oval(Vector3(40 * cos(2.4 * i), 25, 23 * sin(i * 3.9)), Vector3(1, 0.15, 1.2) * (0.68 + 0.3 * cos(i)), rubber, Color("d6972b"))
	else:
		_box(Vector3(0, 0, 59), Vector3(10, 6, 150), 2.8, enamel, OCEANO)
		_box(Vector3(0, 0, 24), Vector3(13, 8, 76), 3.9, matte, MARFIM)
		for i in 8:
			_box(Vector3(0, 4, i * 5), Vector3(8, 1.1, 2.0), 0.5, rubber, OCEANO)
		for i in 9:
			for j in 4:
				var h := 9.2 + 1.6 * cos(i * 1.6)
				_cyl(Vector3(j * 2.25 - 3.375, h / 2 + 2, 111 + i * 2.4), 1.03, h, fiber, MARFIM if i % 3 else Color("65cee4"), Basis.IDENTITY, 7)

func _weight() -> void:
	_cyl(ZERO, 13, 155, metal, INOX, Z)
	for k in range(0, 21, 4 if distant else 1):
		_cyl(Vector3(0, 0, (k - 10) * 4.4), 13.3, 1.6, metal, Color("848e94"), Z, 18)
	for side: float in [-1.0, 1.0]:
		var axis := Basis(Vector3.RIGHT, side * PI / 2)
		_turn([0, 58, 32, 58, 41, 61, 45, 66, 45, 101, 41, 106, 32, 109, 0, 109], rubber, PRETO, axis, ZERO, 10)
		_cyl(axis.y * 59, 20, 8, metal, INOX, axis)
		_cyl(axis.y * 109, 28, 2, matte, Color("434952"), axis)
		_rim(axis.y * 110, 26, 1.4, enamel, Color("fe7b32"), axis)
		_cyl(axis.y * 111, 9, 3, metal, INOX, axis, 6)

func _audio() -> void:
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	for k in 37:
		var angle := PI * k / 36.0
		points.append(Vector3(98 * cos(angle), 55 + 121 * sin(angle), 0))
		widths.append(5.3 + 5.5 * sin(angle))
	b.tube(points, widths, rubber, PRETO, 12)
	for side: float in [-1.0, 1.0]:
		var axis := Basis(Vector3.FORWARD, side * PI / 2)
		var p := Vector3(0, 30, 4)
		_cyl(p + axis.y * 81, 29, 4, fiber, PRETO, axis)
		_box(Vector3(98 * side, 57, 0), Vector3(13, 44, 18), 5, metal, INOX)
		_turn([0, 81, 36, 81, 40, 84, 40, 96, 36, 104, 29, 108, 0, 108], matte, PRETO, axis, p)
		_rim(p + axis.y * 79, 30, 9.8, rubber, Color("393438"), axis)
		_rim(p + axis.y * 104, 33, 2, metal, COBRE, axis)
		_cyl(p + axis.y * 108, 26, 2, metal, Color("596273"), axis)
		for k in 4:
			_box(p + axis.y * 110 + Vector3(0, 0, (k - 1.5) * 6), Vector3(1, 26 - absf(k - 1.5) * 10, 3), 0.4, metal, COBRE)

func _cards() -> void:
	for k in 5:
		var fan := Basis(Vector3.BACK, deg_to_rad((2 - k) * 13.0))
		var p := fan * Vector3(0, 43, 0) + Vector3(0, -30, k * 1.25)
		var ink := Color("a32232") if k % 2 else PRETO
		_box(p, Vector3(56, 86, 0.85), 0.39, matte, MARFIM, fan)
		_box(p - fan.z * 0.42, Vector3(51, 81, 0.19), 0.075, matte, OCEANO, fan)
		for i in 5:
			_box(p + fan * Vector3(0, (i - 2) * 14, -0.55), Vector3(9, 9, 0.15), 0.06, matte, COBRE, fan * Basis(Vector3.BACK, PI / 4))
		for at: Vector3 in [Vector3(-21, 34, 0.45), Vector3(21, -34, 0.45), Vector3(0, 0, 0.45)]:
			var size := 10.0 if at.x == 0 else 3.3
			_box(p + fan * at, Vector3(size, size, 0.15), 0.05, matte, ink, fan * Basis(Vector3.BACK, PI / 4))
			if k % 2 == 0:
				for s: float in [-1.0, 1.0]:
					_cyl(p + fan * (at + Vector3(0.35 * s, 0.34, 0) * size), size * 0.46, 0.18, matte, ink, fan * Z, 12)

func _linen() -> void:
	for layer in 3:
		var rows := []
		var color: Color = [MARFIM, OCEANO, Color("e8744f")][layer]
		var spin := Basis(Vector3.UP, layer * 0.31 - 0.2)
		for j in 26:
			var row := PackedVector3Array()
			var x := (j - 12.5) * 7.8
			var h := 7 * sin(x * 0.073) + 3 * sin(0.17 * x + layer) + layer * 28 - 20
			for k in 30:
				var a := TAU * k / 30.0
				var z := 76 * signf(cos(a)) * pow(absf(cos(a)), 0.44)
				var y := 14 * signf(sin(a)) * pow(absf(sin(a)), 0.54)
				row.append(spin * Vector3(x, h + y + 4 * sin(z * 0.07 + x * 0.04), z))
			rows.append(row)
			if not distant and (j == 1 or j == 24):
				var edge := row.duplicate()
				edge.append(row[0])
				var rr := PackedFloat32Array()
				rr.resize(edge.size())
				rr.fill(1.65)
				b.tube(edge, rr, fiber, color.darkened(0.27), 6)
		b.loft(rows, fiber, true, true, color)

func _case() -> void:
	_box(ZERO, Vector3(300, 200, 220), 14, matte, Color("e65b1c"))
	_box(Vector3(0, 75, 0), Vector3(304, 53, 224), 8, matte, MARFIM)
	_box(Vector3(0, 48, 0), Vector3(301, 6, 221), 2, matte, PRETO)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_box(Vector3(s * 140, -90, t * 100), Vector3(24, 24, 24), 6, metal, INOX)
			_box(Vector3(s * 88, 48, t * 112), Vector3(29, 51, 6), 2, metal, INOX)
			_box(Vector3(s * 88, 46, t * 117), Vector3(20, 21, 6), 2, matte, PRETO)
		_box(Vector3(s * 50, 110, 0), Vector3(13, 27, 18), 4, metal, INOX)
	_box(Vector3(0, 126, 0), Vector3(114, 18, 24), 7, rubber, PRETO)

func _paper(dir: float) -> void:
	var p := Vector3(0, -75, 22)
	var axis := Basis(Vector3.FORWARD, dir * PI / 2)
	_cyl(p + axis.y * 12, 3.8, 56, matte, MARFIM, axis, 16)
	_cyl(p - axis.y * 28, 3.9, 24, rubber, Color("c48b54"), axis, 16)
	_cyl(p - axis.y * 17, 3.94, 0.8, metal, COBRE, axis, 16)
	_cyl(p + axis.y * 43, 3.64, 6, rubber, Color("666769"), axis, 16)
	_cyl(p + axis.y * 41, 3.8, 2, enamel, Color("db4c22"), axis, 16)


func _kitchen(id: String) -> void:
	match id:
		"maca":
			_turn([0, -25, 16, -30, 27, -22, 33, -7, 35, 12, 31, 24, 18, 32, 7, 25, 0, 20], enamel, Color("c9281e"))
			_cyl(Vector3(0, 29, 0), 1.8, 19, wood, Color("6c4629"), Basis(Vector3.BACK, 0.19), 9)
			_oval(Vector3(8, 33, 0), Vector3(11, 1.8, 5), matte, Color("498623"), Basis(Vector3.BACK, 0.22))
		"faca":
			_box(ZERO, Vector3(22, 24, 105), 9, wood, Color("683823"))
			_box(Vector3(0, 0, 50), Vector3(21, 24, 10), 3, metal, INOX)
			for i in 3:
				_cyl(Vector3(0, 0, i * 30 - 30), 3, 22.5, metal, COBRE, X, 14)
			var lo := _finish(0.12, 0.88, 1)
			var pts := [[54, 15], [91, 15], [134, 14], [172, 11], [195, 4], [210, -4], [222, -10]]
			for s in [-1, 1]:
				for i in pts.size() - 1:
					var a: Array = pts[i]
					var c: Array = pts[i + 1]
					var f := Vector3(s, 0, 0)
					var top1 := Vector3(s * 1.8, 18, a[0])
					var top2 := Vector3(s * 1.8, 18, c[0])
					var edge1 := Vector3(s * 1.1, -a[1] + 2, a[0])
					var edge2 := Vector3(s * 1.1, -c[1] + 2, c[0])
					b.quad(top1, top2, edge2, edge1, f, metal, INOX)
					b.quad(edge1, edge2, Vector3(0, -c[1], c[0]), Vector3(0, -a[1], a[0]), f, lo, MARFIM)
			_box(Vector3(0, 17, 138), Vector3(3.7, 2, 169), 0.6, metal, INOX)
		"tabua":
			_box(Vector3.DOWN * 10, Vector3(394, 20, 251), 8, wood, Color("bd8250"))
			for i in 11:
				var x := (i - 5) * 34.0
				_box(Vector3(x, -0.4, 0), Vector3(33.8, 1.2, 224), 0.4, wood, Color("e0ad70").darkened(0.046 * (i % 3)))
			for s in [-1, 1]:
				_box(Vector3(0, 0, 110 * s), Vector3(366, 1.0, 4), 0.47, wood, Color("7e502b"))
				_box(Vector3(181 * s, 0, 0), Vector3(4, 1.0, 221), 0.47, wood, Color("7e502b"))
			for i in 3:
				var p := Vector3(-117 + i * 29, 14, 60 + i % 2 * 18)
				_oval(p, Vector3(14, 14, 16), enamel, Color("dc3318"))
				for k in 4:
					var a := PI * k / 4.0
					_oval(p + Vector3.UP * 13, Vector3(2, 1.8, 8), matte, Color("4d7720"), Basis(Vector3.UP, a))
		"pepino":
			_turn([0, -47, 17, -47, 20, -44, 22, -20, 23, 43, 21, 47, 0, 47], enamel, Color("49882a"), X)
			_cyl(Vector3(47, 0, 0), 20, 1, matte, Color("c2db76"), X)
		"fatia":
			_cyl(ZERO, 22, 8, matte, Color("47842b"), X, 30)
			_cyl(ZERO, 19.7, 8.6, enamel, Color("c7e284"), X, 30)
			_cyl(ZERO, 12, 8.85, enamel, Color("e9ecab"), X, 19)
			for k in 6:
				var a := k * PI / 3.0
				_oval(Vector3(0, cos(a) * 7.0, sin(a) * 7.0), Vector3(4.8, 3.3, 1.6), matte, Color("f4e8b2"), Basis(Vector3.RIGHT, a))
		"espuma":
			var foam := _glass(Color(0.85, 0.98, 1.0, 0.65))
			for i in (7 if distant else 26):
				var a := i * 2.4
				var d := 31.0 + 8.0 * cos(1.3 * i)
				var p := Vector3(cos(a) * d * 1.55, 1.2, sin(a) * d)
				_oval(p, Vector3.ONE * (3 + 2 * sin(i * 3.74)), foam, Color.WHITE)
		"garfada":
			for i in 5:
				var rot := Basis.from_euler(Vector3(0.3 * i, 2.4 * i, 0.65))
				_rim(Vector3(0, -3 + i * 1.5, 0), 7.7 - i * 0.52, 1.2, matte, Color("efba57"), rot)
			_oval(ZERO, Vector3(6.8, 6.1, 7.8), enamel, Color("bf4223"))


func _beauty(id: String) -> void:
	var gold := Color("d99d61")
	var lacquer := Color("582b46")
	match id:
		"pincel":
			_turn([0, -57, 4, -56, 5.7, -51, 6.8, 19, 6, 49, 0, 50], enamel, lacquer, Z)
			_turn([0, 42, 7, 42, 7, 47, 7.5, 48, 8.1, 71, 8, 73, 0, 73], metal, gold, Z)
			_rim(Vector3.BACK * 49, 7.3, 0.64, metal, INOX, Z)
			_turn([0, 72, 8, 72, 11, 82, 13, 93, 10, 99, 5, 102, 0, 103], fiber, Color("bd795d"), Z)
			if not distant:
				for i in 33:
					var a := i * 2.4
					var d := Vector3(cos(a), sin(a), 0)
					var end := Vector3.BACK * (96 + 3 * sin(i)) + d * 12
					b.tube(PackedVector3Array([d * 7.8 + Vector3.BACK * 72, end]), PackedFloat32Array([0.7, 0.5]), fiber, Color("e1a87e"), 4)
		"estojo":
			_turn([0, -9, 44, -9, 47, -6, 47, 3, 44, 6, 0, 6], enamel, lacquer)
			_rim(Vector3.UP * 5, 44, 1.3, metal, gold)
			for s in [-1, 1]:
				for i in [-1, 1]:
					_cyl(Vector3(s * 15, 6, i * 15), 13.5, 2, metal, gold)
					_cyl(Vector3(s * 15, 7, i * 15), 12, 2, matte, [Color("81342a"), Color("d89881"), Color("b27962"), Color("b2586e")][(s + 1) + (i + 1) / 2])
			var hinge := Basis(Vector3.RIGHT, 1.72)
			var lid := hinge.z * (-45) + Vector3.BACK * 45
			_cyl(lid, 46, 6, enamel, lacquer, hinge)
			_cyl(lid - hinge.y * 3, 42, 1.8, metal, INOX, hinge)
			_rim(lid - hinge.y * 4, 42, 1.2, metal, gold, hinge)
			_cyl(Vector3(0, 4, 44), 4, 45, metal, gold, X)
		"pente":
			_box(Vector3(0, 0, 15), Vector3(21, 14, 122), 6, wood, COBRE)
			_oval(Vector3.BACK * 105, Vector3(33, 12, 52), enamel, lacquer)
			_oval(Vector3(0, 7, 105), Vector3(28, 10, 47), rubber, PRETO)
			for k in (15 if distant else 59):
				var a := k * 2.4
				var d := sqrt((k + 1) / 60.0)
				var p := Vector3(24 * cos(a) * d, 18 - 4 * d, 105 + 42 * sin(a) * d)
				_cyl(p, 1.25, 17, matte, PRETO, Basis.IDENTITY, 5)
				_oval(p + Vector3.UP * 8.5, Vector3.ONE * 1.8, enamel, gold)


func build(id: String, far_view := false) -> ArrayMesh:
	distant = far_view
	match id:
		"taco", "assadeira", "bolo", "fatia_bolo", "migalha", "jarra", "pegar_cafe", "controle", "regador", "mantimentos", "gota": _objects(id)
		"protetor", "toalha": _pool(id)
		"taca", "caipirinha", "copo": _drink(id)
		"lata": _can()
		"prato", "pf0", "pf1", "pf2", "pf3": _plate()
		"frigideira": _pan()
		"faca", "maca", "tabua", "fatia", "pepino", "espuma", "garfada": _kitchen(id)
		"pente", "pincel", "estojo": _beauty(id)
		"comida", "garfo", "espatula": _utensil(id)
		"vassoura", "esponja", "escova": _clean(id)
		"halter": _weight()
		"fone": _audio()
		"roupa": _linen()
		"caixa": _case()
		"cartas": _cards()
		"cigarro", "cigarro_d": _paper(1.0 if id == "cigarro" else -1.0)
		_: return null
	var final := MeshBatch.new()
	final.append_mesh(Transform3D(Basis().scaled(Vector3.ONE * 0.001), ZERO), b.commit())
	return final.commit()


func _objects(id: String) -> void:
	match id:
		"taco":
			_turn([0, -461, 15, -461, 16, -448, 14, 82, 12, 156, 6, 927, 0, 927], wood, Color("e0b171"), Z, ZERO, 20)
			_cyl(Vector3(0, 0, -455), 16.7, 15, rubber, PRETO, Z)
			_turn([16.7, -434, 15.0, -216, 14.3, 119], enamel, OCEANO, Z, ZERO, 20)
			for k in [-428, -410, -208, -180, 74, 101, 116]:
				_cyl(Vector3(0, 0, k), 15.5 - 0.004 * k, 6.5, metal, COBRE, Z)
			_cyl(Vector3(0, 0, 939), 6.2, 25, enamel, MARFIM, Z)
			_cyl(Vector3(0, 0, 955.5), 6.3, 9, rubber, Color("3182ad"), Z)
		"assadeira", "bolo":
			_turn([0, -22, 119, -22, 128, -17, 133, 24, 131, 29, 126, 29, 121, -13, 0, -13], metal, PRETO)
			_rim(Vector3(0, 27, 0), 131, 3.5, metal, INOX)
			for side in [-1, 1]:
				_box(Vector3(145 * side, 19, 0), Vector3(56, 16, 88), 7, rubber, Color("ad3a23"))
			if id == "assadeira":
				_cyl(ZERO, 123, 23, matte, Color("edc66b"))
				_cyl(Vector3.UP * 12, 122, 2, enamel, Color("f5d98c"))
			else:
				_turn([0, -12, 120, -12, 125, 31, 114, 48, 89, 54, 0, 58], matte, Color("bd6320"))
				_oval(Vector3(0, 48, 0), Vector3(107, 15, 107), matte, Color("eaa956"))
				for k in 24:
					_oval(Vector3(85 * sin(k), 57, 85 * cos(k)), Vector3(5, 4, 4), matte, MARFIM)
		"fatia_bolo":
			_plate()
			_box(Vector3.UP * 28, Vector3(89, 49, 107), 8, matte, Color("db9040"))
			_box(Vector3.UP * 51, Vector3(90, 14, 109), 6, matte, Color("8f411c"))
			for k in 12:
				_oval(Vector3(33 * sin(k), 59, 39 * cos(k * 2.1)), Vector3(4, 2, 3), matte, MARFIM)
		"migalha":
			_box(ZERO, Vector3(22, 20, 19), 5, matte, Color("db9040"))
		"pegar_cafe":
			_turn([0, -50, 25, -50, 32, -43, 36, 48, 35, 50, 33, 50, 31, 47, 28, -39, 0, -40], enamel, MARFIM)
			_rim(Vector3.UP * 40, 35.9, 1.0, enamel, OCEANO)
			_rim(Vector3(46, 3, 0), 25, 5, enamel, MARFIM, Z)
			_cyl(Vector3.UP * 33, 31, 3, enamel, Color("371a0c"))
			_rim(Vector3.UP * 34, 29, 2, enamel, Color("b47032"))
		"controle":
			_box(ZERO, Vector3(48, 22, 156), 9, rubber, PRETO)
			_box(Vector3(0, 0, 76), Vector3(32, 10, 5), 2, enamel, Color("711619"))
			_cyl(Vector3(0, 12, 10), 15, 4, metal, INOX)
			_cyl(Vector3(0, 15, 10), 10, 3, rubber, PRETO)
			for row in 4:
				for col in 3:
					_cyl(Vector3(13 * (col - 1), 11, 60 - 13 * row - (26 if row == 3 else 0)), 4.8, 4, rubber, Color("e43c4e") if row + col == 0 else MARFIM, Basis.IDENTITY, 10)
		"jarra", "regador":
			var watering := id == "regador"
			var color := OCEANO if watering else INOX
			_turn([0, -118, 75, -118, 81, -113, 85, -98, 83, 56, 64, 90, 60, 91, 69, 57, 71, -101, 0, -101], enamel if watering else metal, color)
			_rim(Vector3.UP * 90, 62, 5, metal, COBRE)
			_rim(Vector3.UP * -100, 83, 4, rubber, PRETO)
			var arc := PackedVector3Array([Vector3(0, 56, -72), Vector3(0, 58, -113), Vector3(0, 42, -134), Vector3(0, -53, -129), Vector3(0, -68, -81)])
			b.tube(arc, PackedFloat32Array([14, 13, 13, 12, 13]), rubber, PRETO, 10)
			if watering:
				var tip := Vector3(0, 69, 244)
				var tube := PackedVector3Array([Vector3(0, -65, 52), Vector3(0, -31, 118), tip])
				b.tube(tube, PackedFloat32Array([28, 22, 14]), metal, COBRE, 12)
				_turn([14, -18, 27, 2, 30, 15, 0, 15], metal, INOX, Basis(Vector3.RIGHT, 0.9), tip)
			else:
				_cyl(Vector3.UP * 89, 59, 7, rubber, PRETO)
				_cyl(Vector3.UP * 98, 17, 17, rubber, PRETO)
				_box(Vector3(0, 79, 74), Vector3(32, 21, 41), 6, metal, INOX)
		"gota":
			_oval(ZERO, Vector3(3.2, 9, 3.2), enamel, Color("93dcea"))
		"mantimentos":
			_box(ZERO, Vector3(305, 184, 205), 11, wood, Color("ad7a3f"))
			_box(Vector3.UP * 90, Vector3(310, 24, 210), 4, wood, Color("e2b180"))
			for k in 6:
				var x := 96.0 * (k % 3 - 1)
				var z := 45.0 if k > 2 else -45.0
				if k % 2:
					_cyl(Vector3(x, 116, z), 37, 77, metal, INOX)
					_cyl(Vector3(x, 115, z), 37.5, 55, matte, OCEANO)
				else:
					_box(Vector3(x, 135, z), Vector3(75, 90, 68), 6, matte, Color("d94826"))
					_box(Vector3(x, 164, z), Vector3(76, 19, 69), 4, matte, MARFIM)


func _pool(id: String) -> void:
	if id == "protetor":
		_turn([0, -62, 23, -62, 25, -58, 26, 18, 24, 41, 15, 49, 14, 54, 0, 55], matte, Color("f39529"), Basis.IDENTITY, ZERO, 26)
		_cyl(Vector3.UP * 59, 16, 15, enamel, MARFIM)
		_rim(Vector3.UP * 59, 16, 0.9, enamel, OCEANO)
		_box(Vector3(0, 68, -10), Vector3(14, 2, 9), 1, rubber, PRETO)
		for side in [-1, 1]:
			_box(Vector3(0, -8, 25 * side), Vector3(23, 61, 3), 1.5, matte, MARFIM)
			_cyl(Vector3(0, 9, 27 * side), 7, 1, enamel, Color("e3521e"), Z, 14)
			for k in 3:
				_box(Vector3(0, -5 - k * 6, 27 * side), Vector3(16 - k * 3, 2.8, 1), 0.45, enamel, OCEANO)
		return
	var steps := 12 if distant else 26
	var rows := []
	for k in range(steps + 1):
		var f := (2.0 * k / steps) - 1.0
		var x := 151.0 * f
		var curve := -38.0 * pow(absf(f), 3.1)
		var rise := 4.0 * cos(7.0 * f) - 26.0 * pow(f, 4)
		var edge := PackedVector3Array()
		for j in 24:
			var angle := TAU * j / 24.0
			var y := signf(sin(angle)) * pow(absf(sin(angle)), 0.55) * 53.0
			var z := 15.0 * cos(angle) + 3.7 * sin(y * 0.16 + f * 1.5) + 3.2 * cos(14.0 * f)
			edge.append(Vector3(x, y + rise, curve + z))
		rows.append(edge)
		if k in [1, 3, steps - 1, steps - 3]:
			var rim := edge.duplicate()
			rim.append(rim[0])
			var gauge := PackedFloat32Array()
			gauge.resize(rim.size())
			gauge.fill(3.2 if k in [1, steps - 1] else 1.7)
			b.tube(rim, gauge, fiber, OCEANO, 6)
	b.loft(rows, fiber, true, true, Color("f7f4e5"))
