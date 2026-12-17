extends RefCounted
## Arquibancada em perspectiva. A fileira e a roupa de cada pessoa são
## montadas uma vez. Só quem participa do gesto ganha uma malha móvel.
const SHIRTS := [Color("#545D74"), Color("#DEDBCD"), Color("#742937"), Color("#2A3453"),
	Color("#7A8493"), Color("#2F544B"), Color("#A86C3D"), Color("#493752"), Color("#25282D"),
	Color("#141A26"), Color("#1E222C"), Color("#718AA0"), Color("#B49A83"), Color("#345D81")]
const SKINS := [Color("#CF9367"), Color("#986044"), Color("#DC9E76"), Color("#844E36"),
	Color("#ECBB9B"), Color("#623D32"), Color("#AA7853"), Color("#E3B089")]
const HAIR := [Color("#211B1A"), Color("#18161A"), Color("#684139"), Color("#B29066"),
	Color("#827671"), Color("#130F14"), Color("#462820"), Color("#251E21")]
const FOG := Color("#10172B")
const STEEL := Color("#AECAEB")
const BULB := Color("#FFE3C0")
const BLACK := Color("#070B15")
enum Gesture { PALMAS, PUNHO, VITORIA, GRITO, ONDA }


class Fan:
	var body: ArrayMesh
	var pivot: Vector2
	var pose := Transform2D.IDENTITY
	var u: float
	var side: float
	var width: float
	var gesture: int
	var phase: float
	var limit: float
	var tempo: float
	var arm: int
	var lips: Vector2


var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var mesh := ArrayMesh.new()
var phones := PackedVector3Array()
var applause: Array[Fan] = []
var count := 0
var _left := 0.0
var _right := 0.0
var _unit := 1.0
var _last := Vector2.INF
var _response := 0.0
var _delay := 0.0
var _active := false
var _pulses := PackedVector3Array()


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var i := _points.size()
	_points.append_array([a, b, c, d])
	_colors.append_array([ca, cb, cc, cd])
	_indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func _band(a: Vector2, b: Vector2, radius: float, col: Color, end: Color) -> void:
	var n := (b - a).normalized().orthogonal() * radius
	_quad(a + n, b + n, b - n, a - n, col, end, end.darkened(0.32), col.darkened(0.29))


## Leque com centro iluminado deslocado em direção à luz do octógono.
func _shape(peak: Vector2, color: Color, ring: Array, edges: Array) -> void:
	var i := _points.size()
	_points.append(peak)
	_points.append_array(ring)
	_colors.append(color)
	_colors.append_array(edges)
	for j in ring.size() - 1:
		_indices.append(i)
		_indices.append(i + 1 + j)
		_indices.append(i + 2 + j)
	_indices.append_array([i, i + ring.size(), i + 1])


func _finish(dst: ArrayMesh) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()


## Atrás, o recorte do cabelo e dos ombros basta. Evita gerar malhas
## de olhos, acessórios, dedos e costuras menores que um pixel.
func _distant(at: Vector2, x: Vector2, y: Vector2, skin: Color, hair: Color, cloth: Color, rim: Color, style: int) -> void:
	var neck := at + y * 0.69
	var left := at - x * 1.36 + y * 1.22
	var right := at + x * 1.39 + y * 1.16
	var shade := cloth.lerp(BLACK, 0.89)
	_shape(neck + y * 0.69, cloth, [neck, right, right + y * 1.82 + x * 0.29, left + y * 1.71 - x * 0.2, left],
		[cloth.darkened(0.54), rim, shade, shade, cloth])
	var h := at + x * 0.12
	var jaw := skin.darkened(0.59)
	var low := skin.darkened(0.29)
	_shape(h + x * 0.23 + y * 0.08, skin, [h - x * 0.7 - y * 0.38, h - x * 0.34 - y * 0.89,
		h + x * 0.36 - y * 0.91, h + x * 0.68 - y * 0.43, h + x * 0.62 + y * 0.34,
		h + x * 0.27 + y * 0.83, h - x * 0.17 + y * 0.81, h - x * 0.59 + y * 0.4],
		[jaw, low, skin, skin, low, low, jaw, jaw])
	if style > 0:
		var arc := h - y * (0.93 + 0.071 * (style % 4))
		_shape(arc + y * 0.33, hair, [h - x * 0.71 + y * 0.12, h - x * 0.7 - y * 0.68,
			arc - x * 0.29, arc + x * 0.32, h + x * 0.71 - y * 0.56, h + x * 0.19 - y * 0.39],
			[hair, hair, hair, hair.lerp(rim, 0.47), hair, jaw])
	_quad(h - x * 0.4 - y * 0.11, h + x * 0.5 - y * 0.12, h + x * 0.19 + y * 0.12, h - x * 0.29 + y * 0.07, jaw, low, low, jaw)


func _face(h: Vector2, x: Vector2, y: Vector2, skin: Color, hair: Color, cloth: Color, light: float, cut: int, beard: int, glasses: bool, detail: bool) -> void:
	var u := y.y
	var hot := skin.lerp(BULB, light * 0.34)
	var cheek := skin.darkened(0.28)
	var deep := skin.darkened(0.62)
	var edge := hair.lerp(STEEL, light * 0.38)
	var dark := hair.darkened(0.41)
	var brow := h + x * 0.116 - y * 0.103
	var chin := h + x * 0.09 + y * 0.865
	# Têmpora, maçã do rosto, maxilar e orelha do lado mais próximo.
	_quad(h - x * 0.78 - y * 0.09, h - x * 0.53 - y * 0.19, h - x * 0.49 + y * 0.41, h - x * 0.68 + y * 0.31, skin, deep, deep, cheek)
	_shape(brow + x * 0.24 + y * 0.21, hot, [h - x * 0.67 - y * 0.39, h - x * 0.51 - y * 0.75, h - x * 0.23 - y * 0.93,
		h + x * 0.34 - y * 0.88, h + x * 0.62 - y * 0.56, h + x * 0.695 - y * 0.14, h + x * 0.61 + y * 0.32,
		chin + x * 0.28 - y * 0.115, chin + x * 0.106, chin - x * 0.16, h - x * 0.48 + y * 0.61, h - x * 0.61 + y * 0.2],
		[deep, cheek, skin, hot, skin, skin, cheek, cheek, cheek, deep, deep, cheek])
	if cut > 0:
		var rise: float = [0.0, 0.03, 0.16, 0.24, 0.28, 0.17, 0.03, 0.18][cut]
		var arc := h - y * (0.96 + rise)
		var part := h + x * (0.51 if cut in [2, 5, 7] else -0.18) - y * (0.59 if cut < 3 else 0.41)
		_shape(arc + x * 0.27 + y * 0.25, hair, [h - x * 0.66 + y * 0.17, h - x * 0.736 - y * 0.33,
			arc - x * 0.575 + y * 0.216, arc - x * 0.25 + y * 0.03, arc + x * 0.12, arc + x * 0.542 + y * 0.15,
			h + x * 0.682 - y * (0.54 + rise), h + x * 0.678 - y * 0.19, part, h - x * 0.45 - y * 0.39],
			[dark, dark, hair, hair, edge, hair, hair, dark, dark, dark])
		if cut == 6:
			_shape(arc + y * 0.26, cloth, [h - x * 0.8 - y * 0.27, arc - x * 0.63, arc + x * 0.32, h + x * 0.74 - y * 0.44],
				[cloth.darkened(0.43), cloth, edge, cloth])
			_band(h - x * 0.54 - y * 0.34, h + x * 1.04 - y * 0.39, u * 0.085, cloth.darkened(0.6), cloth)
		elif cut == 4 or cut == 7:
			_band(h - x * 0.53 - y * 0.54, h - x * 0.73 + y * 1.08, u * 0.17, hair, dark)
		elif cut == 3:
			_band(arc - x * 0.51 + y * 0.32, arc + x * 0.59 + y * 0.08, u * 0.16, dark, hair.lerp(edge, 0.55))
	if beard > 0:
		var base := chin + y * (0.13 if beard == 2 else 0.02)
		var fuzz := dark.lerp(cheek, 0.41 if beard == 1 else 0.06)
		_shape(chin - y * 0.19, fuzz, [h - x * 0.58 + y * 0.21, h + x * 0.16 + y * 0.48,
			h + x * 0.58 + y * 0.31, base + x * 0.28 - y * 0.07, base - x * 0.18, h - x * 0.5 + y * 0.69],
			[deep, fuzz, cheek, fuzz, dark, dark])
	var socket := deep.lerp(cheek, 0.24)
	_band(brow - x * 0.53 - y * 0.04, brow - x * 0.1, u * 0.052, cheek, deep)
	_band(brow + x * 0.14, brow + x * 0.42 - y * 0.04, u * 0.047, deep, cheek)
	var nose := brow + x * 0.073 + y * 0.34
	_quad(brow - x * 0.04, brow + x * 0.055, nose + x * 0.055, nose - x * 0.16, cheek, skin, hot, deep)
	var lips := h + x * 0.154 + y * 0.516
	_band(lips - x * 0.196, lips + x * 0.166 - y * 0.022, u * 0.036, deep, socket)
	if detail:
		for side: float in [-1.0, 1.0]:
			var eye := brow + x * 0.265 * side + y * 0.104
			_quad(eye - x * 0.132, eye - y * 0.063, eye + x * 0.126, eye + y * 0.051, cheek, BLACK, skin, cheek)
		if glasses:
			var glint := STEEL.lerp(skin, 0.78)
			_band(brow - x * 0.54 + y * 0.068, brow + x * 0.49 + y * 0.06, u * 0.045, BLACK, socket)
			for s: float in [-1.0, 1.0]:
				var center := brow + x * s * 0.272 + y * 0.117
				_quad(center - x * 0.191 - y * 0.074, center + x * 0.155 - y * 0.074, center + x * 0.129 + y * 0.106, center - x * 0.152 + y * 0.087, glint, BLACK, deep, socket)
		elif cut == 2 or cut == 5:
			_band(h - x * 0.41 - y * 0.68, h + x * 0.36 - y * 0.87, u * 0.041, hair, edge)

## Painéis de tecido com gola, costura raglã, jaqueta ou estampa central.
func _shirt(at: Vector2, x: Vector2, y: Vector2, w: float, body: Color, rim: Color, skin: Color, style: int) -> void:
	var neck := at + y * 1.11
	var peak := neck + y * 0.41 + x * 0.29
	var shade := body.lerp(BLACK, 0.91)
	var shadow := body.darkened(0.41)
	var seam := body.lerp(rim, 0.38)
	var shoulder := at + x * w + y * 1.24
	var back := at - x * w + y * 1.29
	_shape(peak, body, [back, neck - x * 0.48 - y * 0.36, neck + x * 0.46 - y * 0.31,
		shoulder - x * 0.177 - y * 0.134, shoulder, shoulder + x * 0.24 + y * 0.74, at + x * w + y * 3.39, at - x * w + y * 3.28, back - x * 0.26 + y * 0.62],
		[shadow, body, seam, seam, rim, shadow, shade, shade, shadow])
	_quad(at - x * 0.41 + y * 0.38, at + x * 0.39 + y * 0.42, neck + x * 0.33, neck - x * 0.34,
		skin.darkened(0.64), skin.darkened(0.67), skin.darkened(0.39), skin.darkened(0.54))
	var tip := neck + y * (0.42 if style < 2 else 0.14)
	var collar := rim if style in [0, 2] else shade
	for s: float in [-1.0, 1.0]:
		var hem := neck + x * s * 0.51 - y * 0.28
		_band(hem, tip, y.y * 0.086, collar, shadow)
		if style in [0, 2, 3]:
			_band(hem, at + x * s * w + y * 1.28, y.y * 0.065, seam, rim)
		elif style == 1:
			_quad(hem, tip, at + x * s * 0.55 + y * 3.25, at + x * s * 0.9 + y * 1.56, rim, shadow, BLACK, shade)
		elif style == 4:
			_band(hem, neck + x * s * 0.14 + y * 0.76, y.y * 0.042, rim, seam)
	if style == 0:
		_band(peak - x * 0.86 + y * 0.24, peak + x * 0.43 + y * 0.21, y.y * 0.103, seam, rim)
	if style == 3:
		_band(peak + x * 0.21, peak + x * 0.17 + y * 0.36, y.y * 0.17, rim, seam)


func _phone(at: Vector2, x: Vector2, y: Vector2, skin: Color, shirt: Color, high: float, side: float, stamp: float) -> void:
	var u := y.y
	x *= side
	var palm := at + x * 1.12 - y * high
	var elbow := at + x * 1.39 + y * (1.55 - high * 0.9)
	_band(at + x * 1.04 + y * 1.29, elbow, u * 0.284, shirt, shirt.darkened(0.4))
	_band(elbow, palm + y * 0.04, u * 0.18, skin.darkened(0.54), skin)
	var lens := palm + x * 0.12 - y * 0.64
	var edge := palm - x * 0.27 - y * 0.79
	_quad(edge, edge + x * 0.53, edge + x * 0.53 + y * 0.97, edge + y * 0.97, STEEL.darkened(0.72), BLACK, BLACK, Color("#1F2431"))
	_band(palm - x * 0.27 + y * 0.03, palm + x * 0.12 + y * 0.07, u * 0.177, skin, skin.darkened(0.31))
	_band(palm - x * 0.28 - y * 0.17, palm + x * 0.088 - y * 0.11, u * 0.063, skin.lerp(BULB, 0.26), skin)
	_band(lens - x * 0.071, lens + x * 0.071, u * 0.068, STEEL, STEEL.darkened(0.35))
	phones.append(Vector3(lens.x, lens.y, stamp))


func _person(at: Vector2, u: float, light: float, tint: Color, rng: RandomNumberGenerator, close: bool, aisle: bool) -> void:
	var y := Vector2.DOWN * u
	var side := 1.0 if rng.randf() < 0.52 else -1.0
	var x := Vector2.RIGHT * (u * side)
	var skin: Color = FOG.lerp(SKINS[rng.randi() % SKINS.size()], light * 0.94)
	var hair: Color = FOG.lerp(HAIR[rng.randi() % HAIR.size()], light)
	var shirt: Color = tint if rng.randf() < 0.12 else SHIRTS[rng.randi() % SHIRTS.size()]
	shirt = FOG.lerp(shirt, light * 0.77)
	var rim := shirt.lerp(STEEL, light * 0.45)
	var cut := rng.randi_range(0, 8)
	if cut == 8:
		cut = 1
	var roll := rng.randf()
	var mobile := close and roll < (0.29 if aisle else 0.22)
	var filming := not mobile and roll > (0.66 if aisle else 0.85)
	count += 1
	if not close and not aisle:
		_distant(at, x, y, skin, hair, shirt, rim, cut)
		if filming:
			_phone(at, x, y, skin, shirt, rng.randf_range(0.02, 0.96), 1.0, rng.randf() * 13.0)
		return
	var wide := rng.randf_range(1.12, 1.51)
	var h := at + x * rng.randf_range(-0.15, 0.21)
	var long_hair := cut in [4, 7]
	var beard := (rng.randi_range(1, 2) if not long_hair and rng.randf() < 0.37 else 0)
	var style := rng.randi_range(0, 7)
	var gesture := rng.randi_range(0, 4)
	var fan: Fan
	var prev_v: PackedVector2Array
	var prev_c: PackedColorArray
	var prev_i: PackedInt32Array
	if mobile:
		# Separamos só os torcedores que gesticulam, o resto continua em um lote.
		prev_v = _points
		prev_i = _indices
		prev_c = _colors
		_points = PackedVector2Array()
		_colors = PackedColorArray()
		_indices = PackedInt32Array()
		fan = Fan.new()
		fan.body = ArrayMesh.new()
		fan.pivot = at
		fan.side = side
		fan.u = u
		fan.width = wide
		fan.gesture = gesture
		fan.phase = rng.randf() * TAU
		fan.limit = rng.randf_range(0.03, 0.46)
		fan.tempo = rng.randf_range(5.8, 9.7)
		applause.append(fan)
	if long_hair:
		var shade := hair.darkened(0.4)
		_shape(h, hair, [h - x * 0.87 - y * 0.12, h - y * 1.17, h + x * 0.84 - y * 0.34,
			h + x * 0.94 + y * 1.39, h - x * 0.98 + y * 1.48], [shade, hair, hair, shade, shade])
	_shirt(at, x, y, wide, shirt, rim, skin, style)
	var tilt := x * rng.randf_range(0.915, 1.086)
	var axis := y * (1.0 + h.distance_to(at) / u * 0.21) + x * clampf((h.x - at.x) * 0.56 / u, -0.09, 0.09)
	_face(h, tilt, axis, skin, hair, shirt, light, cut, beard, style == 5, aisle or light > 0.67)
	if mobile:
		fan.lips = h + tilt * 0.154 + axis * 0.516
		_finish(fan.body)
		_points = prev_v
		_colors = prev_c
		_indices = prev_i
		_rig(fan, shirt, skin)
	elif filming:
		_phone(at, x, y, skin, shirt, rng.randf_range(-0.1, 1.2), 1.0 if rng.randf() < 0.68 else -1.0, rng.randf() * 13.0)
	elif rng.randf() < 0.32:
		# Braço apoiado, mão no queixo ou braços cruzados.
		var elbow := at - x * 1.1 + y * 2.29
		var wrist := at + x * 0.71 + y * 2.18 if style < 3 else h - x * 0.47 + y * 0.77
		_band(elbow, wrist, u * 0.186, skin.darkened(0.55), skin.darkened(0.21))
		_band(wrist - y * 0.18, wrist + y * 0.19, u * 0.205, skin, skin.darkened(0.25))

## A cor e os índices dos braços não mudam. Só se deslocam ombro,
## cotovelo, punho e mão nos quadros em que avança a animação.
var _limbs := PackedVector2Array()
var _tones := PackedColorArray()
var _links := PackedInt32Array()
const ARM_SIZE := 14


func _rig(fan: Fan, sleeve: Color, skin: Color) -> void:
	fan.arm = _tones.size()
	var under := sleeve.darkened(0.42)
	var shade := skin.darkened(0.47)
	var palm := skin.lerp(BULB, 0.18)
	for arm in 2:
		var i := _tones.size()
		_tones.append_array([sleeve, under, under, sleeve, skin, shade, shade, skin, skin, palm, palm, skin, shade, shade])
		_links.append_array([i,i+1,i+2, i,i+2,i+3, i+4,i+5,i+6, i+4,i+6,i+7, i+8,i+9,i+10,
			i+8,i+10,i+11, i+8,i+11,i+12, i+8,i+12,i+13])

	var jaw := _tones.size()
	var lip := skin.darkened(0.45)
	_tones.append_array([lip, skin.lerp(BULB, 0.35), skin, lip, lip, BLACK, BLACK])
	_links.append_array([jaw+6,jaw,jaw+1, jaw+6,jaw+1,jaw+2, jaw+6,jaw+2,jaw+3,
		jaw+6,jaw+3,jaw+4, jaw+6,jaw+4,jaw+5, jaw+6,jaw+5,jaw])


func _arm(i: int, shoulder: Vector2, elbow: Vector2, wrist: Vector2, u: float) -> void:
	var arm := (elbow - shoulder).normalized()
	var n := arm.orthogonal() * (u * 0.31)
	var tip := elbow + arm * (u * 0.088)
	_limbs[i] = shoulder - n
	_limbs[i + 1] = shoulder + n
	_limbs[i + 2] = tip + n * 0.83
	_limbs[i + 3] = tip - n * 0.83
	var along := (wrist - elbow).normalized()
	var out := along.orthogonal()
	var cut := elbow - along * (u * 0.15)
	_limbs[i + 4] = cut - out * (u * 0.204)
	_limbs[i + 5] = cut + out * (u * 0.204)
	_limbs[i + 6] = wrist + out * (u * 0.149)
	_limbs[i + 7] = wrist - out * (u * 0.149)
	# Pulso estreito, polegar lateral e nós dos dedos na direção do gesto.
	var a := along * u
	var b := out * u
	_limbs[i + 8] = wrist - b * 0.14 - a * 0.08
	_limbs[i + 9] = wrist - b * 0.24 + a * 0.26
	_limbs[i + 10] = wrist - b * 0.14 + a * 0.48
	_limbs[i + 11] = wrist + b * 0.18 + a * 0.47
	_limbs[i + 12] = wrist + b * 0.244 + a * 0.18
	_limbs[i + 13] = wrist + b * 0.13 - a * 0.07


func _gesture(f: Fan, t: float) -> void:
	var up := smoothstep(f.limit, f.limit + 0.5, _response)
	var rhythm := f.tempo * t + f.phase
	var beat := sin(rhythm)
	var sway := sin(rhythm * 0.33)
	var lean := sway * (0.045 + 0.125 * up)
	var rise := up * (0.32 + 0.13 * beat + f.limit * 0.68)
	# O pivô fica nos quadris. O corpo estica ao se levantar, sem
	# abrir uma fresta entre a roupa e o assento.
	var shift := Vector2(lean, -(rise + sway * 0.042)) * f.u
	f.pose = Transform2D(Vector2.RIGHT, Vector2.DOWN - shift / (f.u * 3.28), Vector2.ZERO)
	f.pose.origin = f.pivot + shift - f.pose.basis_xform(f.pivot)
	var center := f.pivot + shift
	# A boca acompanha a cabeça e o grito. Afastar o maxilar só
	# quando a reação chega ao torcedor evita a careta permanente.
	var chin := f.pose * f.lips
	var j := f.arm + 2 * ARM_SIZE
	var opening := (0.008 + up * (0.097 + 0.041 * beat)) * f.u
	var width := 0.158 * f.u
	_limbs[j] = chin - Vector2(width, 0)
	_limbs[j + 1] = chin - Vector2(width * 0.64, opening * 0.63)
	_limbs[j + 2] = chin + Vector2(width * 0.64, -opening * 0.63)
	_limbs[j + 3] = chin + Vector2(width, 0)
	_limbs[j + 4] = chin + Vector2(width * 0.68, opening)
	_limbs[j + 5] = chin + Vector2(-width * 0.71, opening)
	_limbs[j + 6] = chin
	for arm in 2:
		var side := f.side if arm == 0 else -f.side
		var shoulder := center + Vector2(side * f.width * 0.84, 1.39) * f.u
		var curl := 0.5 + 0.5 * beat
		var height := 2.26 + sway * 0.12
		var gap := 0.47
		var reach := 0.0
		match f.gesture:
			Gesture.PALMAS:
				gap = 0.47 + curl * 0.62
				height = 1.52 - 2.62 * up + sway * 0.12
				reach = up
			Gesture.PUNHO:
				if arm == 0:
					reach = up * (0.72 + 0.28 * curl)
					height = 1.1 - reach * 2.54
					gap = 1.31 + sway * 0.19
			Gesture.VITORIA:
				reach = up
				height = 1.85 - up * (2.88 + curl * 0.26)
				gap = 0.9 + up * (0.81 + side * 0.16 * sway)
			Gesture.GRITO:
				reach = 0.23 * up
				gap = 0.58 + 0.19 * (1.0 - up)
				height = 1.68 - up * (0.94 + curl * 0.09)
			Gesture.ONDA:
				reach = up
				height = 1.82 - up * (2.67 + side * 0.16 * beat)
				gap = 0.91 + up * (0.22 + side * 0.62 * sway)
		var wrist := center + Vector2(side * gap, height) * f.u
		var elbow := center + Vector2(side * (1.37 + 0.16 * up + reach * 0.17), 2.48 - 2.38 * reach) * f.u
		_arm(f.arm + arm * ARM_SIZE, shoulder, elbow, wrist, f.u)


## Degraus na sombra, luzes de circulação e encostos entre silhuetas.
## A tira contínua fecha em si mesma nas panorâmicas da câmera.
func _deck(start: float, span: float, level: float, unit: float, light: float, accent: Color, aisle: bool) -> void:
	var top := Vector2(start, level + unit * 0.74)
	var across := Vector2.RIGHT * span
	var down := Vector2.DOWN * unit
	var shade := BLACK.lerp(FOG, light * 0.5)
	var fade := Color(shade, 0.0)
	_quad(top, top + across, top + across + down * 2.62, top + down * 2.62, fade, fade, shade, shade)
	var ledge := top + down * 2.26
	_quad(ledge, ledge + across, ledge + across + down * 0.42, ledge + down * 0.42, shade, shade, BLACK, BLACK)
	if (aisle and light < 0.46) or (not aisle and light < 0.37):
		var cool := STEEL.darkened(0.61)
		var c := cool.lerp(accent, 0.16).darkened(0.34)
		var rail := top - down * (1.0 if aisle else 1.64)
		_band(rail, rail + across, unit * 0.082, c, c)
		var bays := maxi(2, roundi(span / (unit * 14.0)))
		var gap := across / float(bays)
		for i in bays:
			var pos := rail + gap * (i + 0.43)
			_band(pos, pos + down * 2.16, unit * 0.064, c, shade)
			_band(pos + down * 0.18, pos + gap * 0.46 + down * 0.18, unit * 0.04, shade, cool)


func build(seed_v: int, span: float, level: float, unit: float, light: float, accent: Color, close: bool, aisle: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	if mesh.get_surface_count() > 0:
		mesh.clear_surfaces()
		count = 0
		phones.clear()
		applause.clear()
		_tones.clear()
		_links.clear()
		_pulses.clear()
		_last = Vector2.INF
		_response = 0.0
	var n := clampi(roundi(span / (unit * 3.17)), 4, 40)
	var pitch := span / n
	_unit = unit
	_delay = lerpf(0.24, 0.085, light)
	var start := -span * 0.092
	_left = start - 2.6 * unit
	_right = start + span + 2.6 * unit
	var offset := rng.randf_range(0.1, 0.84)
	var pool := rng.randf_range(-PI, PI)
	_deck(start, span, level, unit, light, accent, aisle)
	for i in n:
		var seat := i + offset + rng.randf_range(-0.086, 0.086)
		var x := pitch * seat + start
		var swell := cos(TAU * seat / n * 3.0 + pool)
		var y := level + (rng.randf_range(-0.46, 0.37) - 0.19 * swell) * unit
		var lum := clampf(light * (0.94 + 0.16 * swell + rng.randf_range(-0.07, 0.075)), 0.18, 0.95)
		_person(Vector2(x, y), unit * rng.randf_range(0.9, 1.09), lum, accent, rng, close, aisle)
	_finish(mesh)
	_limbs.resize(_tones.size())


## O palco desenha até duas cópias da mesma fileira ao girar. Calcula
## a resposta e cada pulso de celular uma vez para o mesmo instante.
func _prepare(time: float, hype: float, flashes: bool) -> void:
	if _last == Vector2(time, hype) and _active == flashes:
		return
	var dt := time - _last.x
	if dt < 0.0 or dt > 0.75 or (not flashes and hype == 0.0):
		_response = hype
	else:
		_response = lerpf(_response, hype, 1.0 - exp(-dt / _delay))
	_last = Vector2(time, hype)
	_active = flashes
	for fan in applause:
		_gesture(fan, time)
	_pulses.clear()
	if flashes:
		for p in phones:
			var age := fposmod(time + p.z, 11.0)
			var hold := 0.073 + hype * 0.088
			if age < hold:
				_pulses.append(Vector3(p.x, p.y, 1.0 - smoothstep(0.012, hold, age)))


func draw(ci: CanvasItem, time: float, hype: float, flashes: bool, x0: float, x1: float) -> void:
	if _right < x0 or _left > x1:
		return
	ci.draw_mesh(mesh, null)
	if applause.is_empty() and phones.is_empty():
		return
	_prepare(time, hype, flashes)
	var draw_arms := false
	for fan in applause:
		var x := fan.pivot.x
		if x + 2.45 * fan.u < x0 or x - 2.45 * fan.u > x1:
			continue
		ci.draw_mesh(fan.body, null, fan.pose)
		draw_arms = true
	if draw_arms:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _links, _limbs, _tones)
	for p in _pulses:
		if p.x + _unit < x0 or p.x - _unit > x1:
			continue
		var led := Vector2(p.x, p.y)
		ci.draw_circle(led, _unit * 0.74, Color(STEEL, 0.125 * p.z))
		ci.draw_circle(led, _unit * 0.21, Color(Color.WHITE, p.z))
