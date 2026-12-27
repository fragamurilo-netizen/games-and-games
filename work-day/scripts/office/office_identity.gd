extends RefCounted
## Instalações fixas de cada planta. A face interna do vidro fica em z = 0,01;
## perfis vão até 0,035 e a faixa bloqueada na navegação até 0,25 m.
## As peças entram no lote de paredes, os revestimentos no lote de pisos.

var batch: MeshBatch
var colors: Array[Color] = []
var wood: Material
var paint := Mats.surface("pintura_painel", 1)
var trim := Mats.surface("latao_escovado", 1)
var felt := Mats.surface("feltro_painel", 1)


static func _color(hex: String) -> Color:
	# As cores dos vértices multiplicam o albedo já em espaço linear.
	return Color(hex).srgb_to_linear()


func build(layout: OfficeLayout, mb: MeshBatch, spec: Dictionary) -> void:
	if spec.is_empty():
		return
	batch = mb
	wood = Mats.surface(spec.wood, 1)
	for hex: String in spec.colors:
		colors.append(_color(hex))
	for p: Array in spec.partitions:
		var span := float(p[3])
		for wall: Dictionary in layout.walls:
			if wall.kind != "vidro" or wall.a.y != p[2] or wall.b.y != p[2]:
				continue
			if p[1] - span * 0.5 < wall.a.x or p[1] + span * 0.5 > wall.b.x:
				continue
			var face := Basis.IDENTITY if wall.right == "O" else Basis(Vector3.UP, PI)
			var xf := Transform3D(face, Vector3(p[1], 0.0, p[2]))
			match p[0]:
				"prints": _prints(xf, span)
				"garden": _garden(xf, span)
				"library": _library(xf, span)
				"seal": _seal(xf, span)
				"voice": _voice(xf, span)
			break


func _box(xf: Transform3D, x: float, y: float, z: float, w: float, h: float, d: float, mat: Material, color := Color.WHITE) -> void:
	batch.box(xf.translated_local(Vector3(x, y, z)), Vector3(w, h, d), mat, color)


func _disc(xf: Transform3D, pos: Vector3, r: float, depth: float, mat: Material, color := Color.WHITE, sides := 32) -> void:
	batch.cyl(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos), r, r, depth, mat, color, sides)


func _rail(xf: Transform3D, w: float, y: float) -> void:
	_box(xf, 0, y, 0.041, w, 0.052, 0.057, paint, colors[0])
	for side: float in [-1, 1]:
		_disc(xf, Vector3((w * 0.5 - 0.045) * side, y, 0.069), 0.013, 0.005, trim, Color.WHITE, 8)


func _prints(xf: Transform3D, width: float) -> void:
	# Tríptico da campanha Orla. As ondas continuam entre as três molduras.
	_rail(xf, width, 1.26)
	_rail(xf, width, 2.16)
	var pitch := width * 0.316
	var half := pitch * 0.43
	for i in 3:
		var frame := xf.translated_local(Vector3((i - 1) * pitch, 1.71, 0.0))
		_box(frame, 0, 0, 0.095, 2.0 * half + 0.07, 1.25, 0.058, wood)
		_box(frame, 0, 0, 0.126, 2.0 * half, 1.18, 0.01, paint, colors[[4, 3, 1][i]])
		_disc(frame, Vector3(half * (i - 1) * 0.38, 0.2 - absf(i - 1.0) * 0.11, 0.131), [0.19, 0.295, 0.22][i], 0.006, paint, colors[[1, 2, 4][i]])
		for band in 3:
			var profile := PackedVector2Array([Vector2(-half, -0.59)])
			for j in 17:
				var t := j / 16.0
				var y := -0.06 - band * 0.177 + 0.113 * sin((i + t) * 3.9 + band * 0.89)
				profile.append(Vector2(lerpf(-half, half, t), y))
			profile.append(Vector2(half, -0.59))
			var at := frame.translated_local(Vector3(0, 0, 0.141 + band * 0.006))
			batch.extrude(at, profile, 0.006, paint, colors[[0, 3, 2][band]])


func _garden(xf: Transform3D, width: float) -> void:
	# Jardineira presa nos perfis, com folhas curvas de dupla face.
	_rail(xf, width, 0.54)
	_box(xf, 0, 0.54, 0.143, width - 0.08, 0.25, 0.18, wood)
	_box(xf, 0, 0.63, 0.144, width - 0.05, 0.08, 0.192, paint, colors[0])
	_box(xf, 0, 0.67, 0.145, width - 0.08, 0.006, 0.144, Mats.surface("terra_vaso_escura", 1))
	var count := int(width / 0.122)
	var shades := [_color("#2a593f"), _color("#75a05d"), _color("#498261"), _color("#9ab85f")]
	for plant in count:
		var x := (width - 0.32) * (plant / float(count - 1) - 0.5)
		for j in 5:
			var h := 0.16 + 0.17 * sin(plant * 3.31 + j * 0.53) ** 2
			var root := Vector3(x, 0.665, 0.14)
			var tip := Vector3((j - 2) * 0.074, h, sin(plant + j * 2.8) * 0.09)
			var mid := root + tip * 0.55 + Vector3.UP * 0.065
			var side := Vector3(0.041, 0, 0.018 * cos(j * 1.8))
			var n := xf.basis * side.cross(tip).normalized()
			batch.quad(xf * root, xf * (mid + side), xf * (root + tip), xf * (mid - side), n, paint, shades[(plant + j) % 4])


func _library(xf: Transform3D, width: float) -> void:
	# Estantes de consulta no peitoril. Lombadas agrupadas por coleção e
	# frisos de latão nos volumes, com intervalos reservados aos aparadores.
	_box(xf, 0, 0.49, 0.061, width, 0.95, 0.06, wood)
	for side: float in [-1.0, 1.0]:
		_box(xf, (width * 0.5 - 0.022) * side, 0.51, 0.139, 0.044, 0.92, 0.192, wood)
	for y: float in [0.088, 0.49, 0.927]:
		_box(xf, 0, y, 0.138, width + 0.022, 0.056, 0.207, wood)
		_box(xf, 0, y + 0.006, 0.243, width, 0.008, 0.005, trim)
	for row in 2:
		var n := floori((width - 0.16) / 0.081)
		for i in n:
			var x := (i - (n - 1) * 0.5) * 0.081
			var y := 0.116 + row * 0.402
			var h := 0.25 + 0.016 * ((i / 5 + row * 3) % 5)
			if i % 10 == 9:
				_box(xf, x, y + 0.102, 0.15, 0.014, 0.204, 0.124, trim)
				continue
			var z := 0.145 + cos(i * 7.4) * 0.009
			var col := colors[(i / 5 + row) % 4]
			_box(xf, x, y + h * 0.5, z, 0.077, h, 0.135, felt, col)
			for line: float in [0.035, h - 0.06]:
				_box(xf, x, y + line, z + 0.068, 0.073, 0.009, 0.003, trim)


func _seal(xf: Transform3D, width: float) -> void:
	# Lambril com medalhão em baixo-relevo e os dois pratos da balança.
	_box(xf, 0, 0.43, 0.073, width, 0.86, 0.104, wood)
	for i in 3:
		var x := (i - 1.0) * width / 3.0
		_box(xf, x, 0.43, 0.128, width / 3.0 - 0.08, 0.66, 0.018, trim)
		_box(xf, x, 0.43, 0.139, width / 3.0 - 0.108, 0.63, 0.014, felt, colors[0])
	_box(xf, 0, 0.86, 0.108, width + 0.04, 0.058, 0.152, wood)
	_rail(xf, 1.01, 1.56)
	_rail(xf, 1.01, 1.9)
	_disc(xf, Vector3(0, 1.73, 0.064), 0.574, 0.05, wood, Color.WHITE, 48)
	_disc(xf, Vector3(0, 1.73, 0.11), 0.532, 0.014, trim, Color.WHITE, 48)
	_disc(xf, Vector3(0, 1.73, 0.122), 0.502, 0.012, felt, colors[0], 48)
	_box(xf, 0, 1.73, 0.145, 0.047, 0.62, 0.022, trim)
	_box(xf, 0, 1.9, 0.149, 0.66, 0.04, 0.026, trim)
	_box(xf, 0, 1.434, 0.15, 0.33, 0.035, 0.034, trim)
	_disc(xf, Vector3(0, 1.93, 0.16), 0.065, 0.023, trim)
	for side: float in [-1, 1]:
		var x := side * 0.268
		for chain: float in [-1, 1]:
			var axis := Basis(Vector3.BACK, chain * 0.395)
			batch.box(xf * Transform3D(axis, Vector3(x + chain * 0.058, 1.762, 0.155)), Vector3(0.013, 0.305, 0.012), trim)
		var dish := PackedVector2Array([Vector2(-0.144, 0), Vector2(-0.087, -0.072), Vector2(0.087, -0.072), Vector2(0.144, 0)])
		batch.extrude(xf.translated_local(Vector3(x, 1.63, 0.157)), dish, 0.036, trim)


func _voice(xf: Transform3D, width: float) -> void:
	# Painel acústico de feltro sextavado, com forma de onda em relevo.
	for y: float in [1.27, 1.72, 2.17]:
		_rail(xf, width, y)
	var radius := width / 16.4
	for i in 10:
		var x := (i - 4.5) * radius * 1.56
		for row in 3:
			var y := 1.72 + (row - 1 + (i % 2 - 0.5) * 0.5) * 1.8 * radius
			var depth := 0.063 + 0.012 * sin(i * 1.77 + row * 2.83)
			var index := 0 if row == 1 or (i + row) % 4 > 0 else 3
			_disc(xf, Vector3(x, y, 0.055), radius, depth, felt, colors[index], 6)
	for i in 47:
		var t := (i - 23.0) / 23.0
		var h := 0.074 + (1.0 - absf(t)) * (0.14 + 0.58 * sin(t * 11.0 + 0.8) ** 2)
		var color := colors[2 if absf(t) < 0.07 else (4 if i % 3 else 1)]
		_box(xf, t * width * 0.425, 1.72, 0.136, 0.044, h, 0.062, paint, color)


static func weave(mb: MeshBatch, layout: OfficeLayout, spec: Dictionary, contact: Texture2D) -> void:
	if spec.is_empty():
		return
	# As fibras compartilham a oclusão do piso. Os frisos têm 2 mm de relevo
	# e continuam abaixo do plano de contato dos pés e das cadeiras.
	var cloth: ShaderMaterial = Mats.surface("tapete_ilhado").duplicate()
	cloth.set_shader_parameter("floor_contact", contact)
	cloth.set_shader_parameter("floor_span", Vector2(layout.W, layout.D))
	var rug: Dictionary = spec.rug
	var w := float(rug.size[0])
	var d := float(rug.size[1])
	var field := _color(rug.field)
	var edge := _color(rug.edge)
	var woven := _color(rug.woven)
	for i in spec.islands.size():
		var at: Array = spec.islands[i]
		var mid := Vector3(at[0], 0, at[1])
		mb.box_at(mid + Vector3.UP * 0.002, Vector3(w, 0.005, d), cloth, field)
		var accent := edge
		if rug.style == "zone":
			accent = _color(spec.rows[i])
		for side: float in [-1, 1]:
			var x := (w * 0.5 - 0.088) * side
			var z := (d * 0.5 - 0.088) * side
			var broad := 0.097 if rug.style == "zone" else 0.036
			mb.box_at(mid + Vector3(x, 0.005, 0), Vector3(broad, 0.002, d - 0.12), cloth, accent)
			mb.box_at(mid + Vector3(0, 0.005, z), Vector3(w - 0.176 - broad, 0.002, 0.025), cloth, woven)
			if rug.style == "classic":
				mb.box_at(mid + Vector3(x * 0.942, 0.005, 0), Vector3(0.021, 0.002, d - 0.32), cloth, woven)
				mb.box_at(mid + Vector3(0, 0.005, z - side * 0.072), Vector3(w - 0.32, 0.002, 0.024), cloth, accent)
				for sx: float in [-1, 1]:
					mb.box_at(mid + Vector3(sx * (w * 0.5 - 0.26), 0.005, z - side * 0.17), Vector3(0.093, 0.002, 0.093), cloth, accent, PI * 0.25)
			if rug.style == "offset":
				for j in 3:
					var length := 0.28 + j * 0.19
					var corner := Vector3(x - side * (0.1 + length * 0.5), 0.005, z - side * (0.084 + j * 0.072))
					mb.box_at(mid + corner, Vector3(length, 0.002, 0.036), cloth, accent if j == 0 else woven)


static func reception(mb: MeshBatch, xf: Transform3D, spec: Dictionary) -> void:
	if spec.is_empty():
		return
	var profile := Mats.surface("pintura_painel")
	var brass := Mats.surface("latao_escovado")
	var color := _color(spec.colors[0])
	var accent := _color(spec.colors[2])
	mb.box(xf.translated_local(Vector3(0, 0.078, -0.368)), Vector3(2.5, 0.156, 0.028), profile, color)
	mb.box(xf.translated_local(Vector3(0, 0.163, -0.368)), Vector3(2.5, 0.012, 0.028), brass)
	for side: float in [-1, 1]:
		for i in 9:
			var x := (1.2 - i * 0.062) * side
			mb.box(xf.translated_local(Vector3(x, 0.618, -0.375)), Vector3(0.038, 0.89, 0.042), profile, color if i < 8 else accent)


static func end_caps(mb: MeshBatch, f: Dictionary, spec: Dictionary) -> void:
	if not spec.has("rows"):
		return
	var xf: Transform3D = f.xf
	for row in spec.islands.size():
		var at: Array = spec.islands[row]
		if absf(xf.origin.z - at[1]) > 0.6:
			continue
		var tone := _color(spec.rows[row])
		var profile := Mats.surface("pintura_painel")
		mb.box(xf.translated_local(Vector3(0, 1.277, -0.41)), Vector3(1.158, 0.016, 0.041), profile, tone)
		if absf(xf.origin.x - at[0]) < 2.95:
			return
		var side := signf(xf.origin.x - at[0]) * xf.basis.x.x
		mb.box(xf.translated_local(Vector3(side * 0.619, 1.081, -0.06)), Vector3(0.016, 0.27, 0.689), profile, tone)
		for i in row + 1:
			var z: float = (i - row * 0.5) * 0.079 - 0.06
			mb.box(xf.translated_local(Vector3(side * 0.63, 1.081, z)), Vector3(0.009, 0.155, 0.039), profile)
		return
