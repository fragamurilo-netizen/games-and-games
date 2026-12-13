extends RefCounted
## Uma fileira é uma malha estática. Só os braços que reagem e as luzes
## dos celulares precisam ser reposicionados durante a transmissão.
const SHIRTS := [Color("#545D74"), Color("#DEDBCD"), Color("#742937"), Color("#2A3453"),
	Color("#7A8493"), Color("#2F544B"), Color("#A86C3D"), Color("#493752"), Color("#25282D")]
const SKINS := [Color("#CD976D"), Color("#9E694B"), Color("#DEAB88"), Color("#845039"), Color("#E8BEA6"), Color("#643F31")]
const HAIR := [Color("#211B1A"), Color("#18161A"), Color("#684139"), Color("#B29066"), Color("#857D78")]
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var mesh := ArrayMesh.new()
var phones: Array = []
var applause: Array = []
var count := 0
var _left := 0.0
var _right := 0.0


func _patch(at: Vector2, unit: float, coords: Array, upper: Color, lower: Color) -> void:
	var first := _points.size()
	for i in coords.size():
		var p: Vector2 = coords[i]
		_points.append(at + unit * p)
		_colors.append(upper.lerp(lower, clampf(p.y * 0.38 + 0.24, 0.0, 1.0)))
		if i > 1:
			_indices.append_array([first, first + i - 1, first + i])


func _oval(at: Vector2, width: float, height: float, lit: Color, shade: Color) -> void:
	var first := _points.size()
	_points.append(at + Vector2(width * 0.26, -height * 0.31))
	_colors.append(lit)
	for i in 10:
		var v := Vector2.from_angle(TAU * float(i) / 10.0)
		_points.append(at + v * Vector2(width, height))
		_colors.append(shade.lerp(lit, clampf(0.17 - v.y * 0.34, 0.0, 0.65)))
		_indices.append_array([first, first + 1 + i, first + 1 + (i + 1) % 10])


func _strip(a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var n := (b - a).normalized().orthogonal() * width * 0.5
	var i := _points.size()
	_points.append_array([a - n, a + n, b + n, b - n])
	_colors.append_array([col, col.darkened(0.34), col.darkened(0.32), col])
	_indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func _person(at: Vector2, u: float, lum: float, tint: Color, rng: RandomNumberGenerator, close: bool, aisle: bool) -> void:
	var x := Vector2.RIGHT * u
	var y := Vector2.DOWN * u
	var fog := Color("#101527")
	var skin: Color = SKINS[rng.randi() % SKINS.size()].lerp(fog, 1.0 - lum)
	var body: Color = SHIRTS[rng.randi() % SHIRTS.size()]
	body = (tint if rng.randf() < 0.13 else body).lerp(fog, 1.0 - lum * 0.79)
	var hair: Color = HAIR[rng.randi() % HAIR.size()].lerp(fog, 1.0 - lum)
	var rim := body.lerp(Color("#DDD4BB"), lum * 0.6)
	var long_hair := rng.randf() < 0.23
	var wide := rng.randf_range(1.15, 1.57)
	var turn := rng.randf_range(-0.26, 0.26)
	var head := at + x * turn
	var shadow := body.darkened(0.61)
	if long_hair:
		_oval(head + y * 0.5, u * 0.96, u * 1.46, hair, hair.darkened(0.6))
	_patch(at, u, [Vector2(-0.53, 0.77), Vector2(0.51, 0.77), Vector2(wide, 1.17),
		Vector2(wide + 0.23, 2.88), Vector2(-wide - 0.23, 2.88), Vector2(-wide, 1.17)], body.lightened(lum * 0.23), shadow)
	for side: float in [-1.0, 1.0]:
		_strip(at + x * side * 0.42 + y * 0.78, at + x * side * wide + y * 1.17, 0.105 * u, rim)
	_strip(at + y * 0.51, at + y * 1.03, u * 0.72, skin.darkened(0.41))
	_oval(head, u * 0.729, u * 0.946, skin.lightened(0.1 * lum), skin.darkened(0.64))
	if rng.randf() < 0.89 or long_hair:
		_oval(head - y * 0.612, u * 0.81, u * rng.randf_range(0.39, 0.72), hair.lerp(rim, 0.5), hair.darkened(0.43))
	if not long_hair and rng.randf() < 0.22:
		_oval(head + y * 0.55, u * 0.603, u * 0.44, hair, hair.darkened(0.44))
	if close:
		var face := head + x * turn
		_strip(face - x * 0.43, face + x * 0.41, u * 0.18, skin.darkened(0.48))
		_strip(face, face + y * 0.32, u * 0.143, skin.lightened(lum * 0.15))
		_strip(face - x * 0.17 + y * 0.54, face + x * 0.17 + y * 0.54, u * 0.11, skin.darkened(0.6))
		if rng.randf() < 0.21:
			_oval(head - y * 0.72, u * 0.832, u * 0.49, body.lightened(lum * 0.27), body)
			_strip(head - y * 0.39 - x * 0.6, face - y * 0.41 + x * 0.88, u * 0.12, body)
		if rng.randf() < 0.42:
			_strip(at - x * 0.76 + y * 1.53, at + x * 0.69 + y * 1.53, u * 0.21, rim)
	var which := rng.randf()
	if close and which < 0.22:
		applause.append([at, u, skin, body, rng.randf() * TAU])
	elif which < (0.50 if aisle else 0.32):
		var hand := at + x * rng.randf_range(0.9, 1.4) - y * rng.randf_range(0.16, 1.17)
		_strip(at + x * 1.11 + y * 1.41, hand, u * 0.36, skin.darkened(0.24))
		_oval(hand, u * 0.24, u * 0.328, skin, skin.darkened(0.3))
		var phone := hand - y * 0.32
		_strip(phone - y * 0.474, phone + y * 0.474, u * 0.53, Color("#101218"))
		var led := phone - y * 0.30
		_oval(led, u * 0.09, u * 0.087, Color.WHITE, Color("#7593C4"))
		phones.append([led, u, rng.randf() * 11.0])
	count += 1


func build(seed_v: int, span: float, level: float, unit: float, light: float, accent: Color, close: bool, aisle: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n := clampi(roundi(span / (unit * 3.17)), 4, 40)
	var pitch := span / n
	_left = -span * 0.092 - 4.0 * unit
	_right = span * 0.908 + 4.0 * unit
	var offset := rng.randf_range(0.0, 0.72)
	for i in n:
		var x := pitch * (i + offset + rng.randf_range(-0.07, 0.07)) - span * 0.092
		var y := level + rng.randf_range(-0.3, 0.3) * unit
		_person(Vector2(x, y), unit * rng.randf_range(0.90, 1.05), light, accent, rng, close, aisle)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_points.clear()
	_colors.clear()
	_indices.clear()


func draw(ci: CanvasItem, time: float, hype: float, flashes: bool, x0: float, x1: float) -> void:
	if _right < x0 or _left > x1:
		return
	ci.draw_mesh(mesh, null)
	if flashes:
		for p: Array in phones:
			var k := fposmod(time + float(p[2]), 10.0)
			if k < 0.058 + 0.062 * hype and p[0].x + p[1] > x0 and p[0].x - p[1] < x1:
				ci.draw_circle(p[0], float(p[1]) * 0.57, Color(0.7, 0.86, 1.0, 0.24))
				ci.draw_circle(p[0], float(p[1]) * 0.21, Color.WHITE)
	# Monta só as palmas em quadro em um lote por fileira, na mesma malha
	# temporária usada para construir os torcedores.
	var reach := smoothstep(0.1, 0.9, hype)
	for fan: Array in applause:
		var at: Vector2 = fan[0]
		var u: float = fan[1]
		if at.x + 2.0 * u < x0 or at.x - 2.0 * u > x1:
			continue
		var phase := time * 7.0 + float(fan[4])
		var gap := 0.16 + 0.39 * (1.0 + sin(phase)) + reach * 0.29
		for side: float in [-1.0, 1.0]:
			var palm := at + Vector2(side * gap, 1.43 - 2.96 * reach + 0.13 * cos(phase)) * u
			var elbow := at + Vector2(side * 1.52, 2.29 - 2.42 * reach) * u
			_strip(at + Vector2(side * 1.19, 1.32) * u, elbow, u * 0.53, fan[3])
			_strip(elbow, palm, u * 0.33, fan[2])
			_oval(palm, u * 0.26, u * 0.32, fan[2], fan[2].darkened(0.23))
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _indices, _points, _colors)
		_points.clear()
		_colors.clear()
		_indices.clear()
