extends RefCounted
## Banco de rostos dos retratos realistas. Guarda o índice das pessoas de
## referência, a malha comum e os campos de deslocamento das medidas. Desde o
## FaceGen 5 cada pessoa é uma foto só, do alto da cabeça aos ombros, e cabelos
## e barbas são coleções à parte. As imagens ficam em WebP dentro de poucos
## arquivos e só são abertas, na thread dos retratos, quando alguém as usa.
## Tudo aqui é leitura. Uma trava protege a carga inicial.

const Motion := preload("res://scripts/generation/face_motion.gd")
const DIR := "res://data/retratos/"
const LADO := 1024.0
## Linha em que os lábios se encostam, do canto esquerdo ao direito.
const LIP_TOP := [191, 80, 81, 82, 13, 312, 311, 310, 415]
const LIP_LOW := [95, 88, 178, 87, 14, 317, 402, 318, 324]
## Fileiras dos lábios, de fora para dentro.
const LIP_ROWS := [
	[[185, 40, 39, 37, 0, 267, 269, 270, 409], [184, 74, 73, 72, 11, 302, 303, 304, 408], [183, 42, 41, 38, 12, 268, 271, 272, 407], [191, 80, 81, 82, 13, 312, 311, 310, 415]],
	[[146, 91, 181, 84, 17, 314, 405, 321, 375], [77, 90, 180, 85, 16, 315, 404, 320, 307], [96, 89, 179, 86, 15, 316, 403, 319, 325], [95, 88, 178, 87, 14, 317, 402, 318, 324]]]
const LID_TOP := [[246, 161, 160, 159, 158, 157, 173], [398, 384, 385, 386, 387, 388, 466]]
const LID_LOW := [[33, 7, 163, 144, 145, 153, 154, 155, 133], [362, 382, 381, 380, 374, 373, 390, 249, 263]]
## O contorno da boca aberta, com os cantos.
const MOUTH_TOP := [78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308]
const MOUTH_LOW := [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308]

static var _lock := Mutex.new()
static var _loaded := false
static var people: Array = []
static var hairs: Array = []
static var beards: Array = []
## Dobras medidas em pares de fotos: idade e expressão (FaceMotion).
static var maps: Array = []
static var _old_hair := PackedInt32Array()
static var _old_beard := PackedInt32Array()
## Canto e lado do quadro das texturas, em unidades da cabeça média (1024). Passa da cabeça para caber o ombro.
static var frame := Rect2(0.0, 0.0, 1024.0, 1024.0)
static var measures: Dictionary = {}
static var points := 0
static var tile := 768
static var canon := PackedVector2Array()
static var triangles := PackedInt32Array()
## Os primeiros triângulos são o globo do olho e o vão da boca: dobram de propósito quando a pálpebra fecha.
static var openings := 0
static var _around: Array[PackedInt32Array] = []
static var _rim: Dictionary = {}
static var depth := PackedFloat32Array()
static var weights := PackedByteArray()
## Quanto cada ponto acompanha o giro da cabeça: 1 no rosto, 0 no ombro.
static var follow := PackedFloat32Array()
static var _shapes := PackedByteArray()
static var _traits := PackedByteArray()
static var _traits_n := 0
static var _fields: Array[PackedVector2Array] = []
static var _lips: Dictionary = {}
static var _by_sex: Array = [PackedInt32Array(), PackedInt32Array()]
static var _masks: Array[Image] = []
static var _mask_tex: Array[ImageTexture] = []


static func ready() -> bool:
	if _loaded:
		return not people.is_empty()
	_lock.lock()
	if not _loaded:
		_open()
		_loaded = true
	_lock.unlock()
	return not people.is_empty()


static func _open() -> void:
	var text := FileAccess.get_file_as_string(DIR + "rostos.json")
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	var blob := FileAccess.get_file_as_bytes(DIR + "molde.bin")
	if data == null or blob.is_empty():
		push_error("Banco de rostos ausente")
		return
	var index: Dictionary = data
	points = int(index.pontos)
	tile = int(index.lado)
	var where: Dictionary = index.molde
	var part := func(key: String) -> PackedByteArray:
		return blob.slice(int(where[key][0]), int(where[key][0]) + int(where[key][1]))
	canon = (part.call("canon") as PackedByteArray).to_vector2_array()
	triangles = (part.call("tri") as PackedByteArray).to_int32_array()
	openings = int(index.get("vaos", 0))
	_around.resize(points)
	for t in range(0, triangles.size(), 3):
		for k in 3:
			for n in 2:
				var other := triangles[t + (k + n + 1) % 3]
				if not other in _around[triangles[t + k]]:
					_around[triangles[t + k]].append(other)
	for i: int in MOUTH_TOP + MOUTH_LOW + LID_TOP[0] + LID_TOP[1] + LID_LOW[0] + LID_LOW[1]:
		_rim[i] = true
	for rows: Array in LIP_ROWS:
		for row: Array in rows:
			for i: int in row:
				_rim[i] = true
	depth = (part.call("prof") as PackedByteArray).to_float32_array()
	weights = part.call("pesos")
	follow = (part.call("gira") as PackedByteArray).to_float32_array()
	frame = Rect2(index.quadro[0], index.quadro[1], index.quadro[2], index.quadro[2])
	hairs = index.cabelos
	beards = index.barbas
	maps = index.get("mapas", [])
	_old_hair = PackedInt32Array(index.cabelo_antigo)
	_old_beard = PackedInt32Array(index.barba_antiga)
	_shapes = part.call("formas")
	_traits = part.call("dna")
	_traits_n = int(index.dna)
	var scales := (part.call("escala") as PackedByteArray).to_float32_array()
	var raw: PackedByteArray = part.call("modos")
	for m in scales.size():
		var field := PackedVector2Array()
		field.resize(points)
		var at := m * points * 2
		for i in points:
			field[i] = Vector2(raw.decode_s8(at + i * 2), raw.decode_s8(at + i * 2 + 1)) * scales[m]
		_fields.append(field)
		measures[String(index.medidas[m])] = m
	for k in 3:
		var img := Image.new()
		img.load_webp_from_buffer(part.call("mascara%d" % (k + 1)))
		_masks.append(img)
	_find_lips()
	var list: Array = index.pessoas
	for i in list.size():
		var sex := int(bool(list[i].fem))
		var ids: PackedInt32Array = _by_sex[sex]
		ids.append(i)
		_by_sex[sex] = ids
	people = list


static func ids(fem: bool) -> PackedInt32Array:
	ready()
	return _by_sex[int(fem)]


## Os quatro doadores existem e são do mesmo sexo do atleta.
static func sexes_match(parts: Vector4i, fem: bool) -> bool:
	for i in 4:
		if parts[i] < 0 or parts[i] >= people.size() or bool(people[parts[i]].fem) != fem:
			return false
	return true


## Só na thread principal: as três máscaras são as mesmas em todos os retratos.
static func masks() -> Array[ImageTexture]:
	if _mask_tex.is_empty():
		for img in _masks:
			_mask_tex.append(ImageTexture.create_from_image(img))
	return _mask_tex


static func image(record: Array, side := 0, folder := "rostos") -> Image:
	var file := FileAccess.open("%s%s_%d.bin" % [DIR, folder, int(record[0])], FileAccess.READ)
	if file == null:
		return null
	file.seek(int(record[1]))
	var img := Image.new()
	if img.load_webp_from_buffer(file.get_buffer(int(record[2]))) != OK:
		return null
	if side > 0 and side < tile:
		var k := float(side) / tile
		img.resize(maxi(8, roundi(img.get_width() * k)), maxi(8, roundi(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return img


## Até a 4.21 o cabelo e a barba medidos de um atleta eram os da própria pessoa do banco.
static func hair_of(person: int) -> int:
	return _old_hair[person] if person >= 0 and person < _old_hair.size() else -1


static func beard_of(person: int) -> int:
	return _old_beard[person] if person >= 0 and person < _old_beard.size() else -1


## Lugar de um ponto da cabeça média na textura.
static func uv_of(p: Vector2) -> Vector2:
	return (p - frame.position) / frame.size


## Caixa da camada (cabelo ou barba) em frações da textura.
static func rect_of(record: Array) -> Vector4:
	return Vector4(record[3], record[4], record[5], record[6]) / float(tile)


## Medidas que uma pessoa de referência traz numa região (0 contorno, 1 olhos, 2 nariz, 3 boca), na ordem de FaceDna.names.
static func traits(person: int, region: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var at := (person * 4 + region) * _traits_n * 2
	if person < 0 or at + _traits_n * 2 > _traits.size():
		return out
	out.resize(_traits_n)
	for j in _traits_n:
		out[j] = _traits.decode_s16(at + j * 2) / 1024.0
	return out


static func field(measure: String) -> PackedVector2Array:
	return _fields[measures[measure]]


## O mapa de dobras de `mood` feito em gente do mesmo sexo e de pele parecida. -1 se não há.
static func map_for(mood: String, fem: bool, tone: float) -> int:
	var choice := -1
	var best := INF
	for i in maps.size():
		if maps[i].nome != mood:
			continue
		var score := absf(float(maps[i].tom) - tone) + (0.35 if bool(maps[i].fem) != fem else 0.0)
		if score < best:
			best = score
			choice = i
	return choice


static func _offset(person: int, i: int) -> Vector2:
	var at := (person * points + i) * 4
	return Vector2(_shapes.decode_s16(at), _shapes.decode_s16(at + 2)) / 32.0


## Forma final: média, mais o que cada doador tem de próprio na sua região,
## mais as medidas da ficha. `parts` = contorno, olhos, nariz e boca.
static func shape(parts: Vector4i, own: float, values: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points)
	for i in points:
		var a := weights[i * 3] / 255.0
		var b := weights[i * 3 + 1] / 255.0
		var c := weights[i * 3 + 2] / 255.0
		var d := _offset(parts.x, i) * maxf(0.0, 1.0 - a - b - c)
		if a > 0.004:
			d += _offset(parts.y, i) * a
		if b > 0.004:
			d += _offset(parts.z, i) * b
		if c > 0.004:
			d += _offset(parts.w, i) * c
		out[i] = canon[i] + d * own
	for key: String in values:
		var k := float(values[key])
		if absf(k) < 0.004 or not measures.has(key):
			continue
		var field := _fields[measures[key]]
		for i in points:
			out[i] += field[i] * k
	_seal(out)
	return out


## Todos os doadores estão de boca fechada: lábio fino e sorriso não podem
## abrir uma fresta, porque a textura não tem dentes para mostrar.
static func _seal(out: PackedVector2Array) -> void:
	var gaps := PackedFloat32Array()
	for k in LIP_TOP.size():
		gaps.append((out[LIP_LOW[k]].y - out[LIP_TOP[k]].y - 0.4) * 0.5)
	for i: int in _lips:
		var hold: Vector3 = _lips[i]
		var k := int(hold.x)
		out[i].y += lerpf(gaps[k], gaps[mini(k + 1, gaps.size() - 1)], hold.y) * hold.z


static func _find_lips() -> void:
	for i in points:
		var p := canon[i]
		var k := 0
		while k < LIP_TOP.size() - 2 and p.x > canon[LIP_TOP[k + 1]].x:
			k += 1
		var a := (canon[LIP_TOP[k]] + canon[LIP_LOW[k]]) * 0.5
		var b := (canon[LIP_TOP[k + 1]] + canon[LIP_LOW[k + 1]]) * 0.5
		var t := (p.x - a.x) / (b.x - a.x)
		var away := maxf(0.0, maxf(a.x - p.x if k == 0 else 0.0, p.x - b.x if k == LIP_TOP.size() - 2 else 0.0))
		var rise := p.y - lerpf(a.y, b.y, clampf(t, 0.0, 1.0))
		var hold := maxf(0.0, 1.0 - absf(rise) / 36.0) * maxf(0.0, 1.0 - away / 14.0)
		if hold <= 0.0:
			continue
		var top := i in LIP_TOP or (i not in LIP_LOW and rise < 0.0)
		_lips[i] = Vector3(k, clampf(t, 0.0, 1.0), hold if top else -hold)


## Giro leve da cabeça usando a profundidade média, em radianos. O ombro fica.
static func turn(shape_points: PackedVector2Array, yaw: float, roll: float) -> void:
	var c := cos(yaw)
	var s := sin(yaw)
	var center := Vector2(513.0, 800.0)
	var cr := cos(roll)
	var sr := sin(roll)
	for i in points:
		var k := follow[i]
		if k <= 0.0:
			continue
		var p := shape_points[i]
		var q := Vector2(513.0 + (p.x - 513.0) * c + (depth[i] + 90.0) * s, p.y) - center
		q = center + Vector2(q.x * cr - q.y * sr, q.x * sr + q.y * cr)
		shape_points[i] = p.lerp(q, k)


static func tone_of(i: int) -> Vector3:
	var c: Array = people[i].cor
	return Vector3(c[0], c[1], c[2])


static func iris_of(i: int) -> Vector3:
	var c: Array = people[i].olho
	return Vector3(c[0], c[1], c[2])


## Nível do mipmap com cerca de 24 pontos de lado: a luz larga do rosto.
static func low_level(side: int) -> float:
	return maxf(0.0, log(float(side) / 24.0) / log(2.0))


## Os pontos já incluem o giro e a assimetria. A ficha e o ensaio usam
## a mesma projeção da mandíbula sobre o pescoço, em unidades de cabeça.
static func anchor_head(params: Dictionary, mesh: PackedVector2Array) -> void:
	var chin := mesh[152]
	params["chin"] = chin / LADO
	params["neck"] = (mesh[487].x - mesh[486].x) * 0.5 / LADO
	params["jaw"] = Vector2((mesh[288].x - mesh[58].x) * 0.5, (mesh[288].y + mesh[58].y) * 0.5 - chin.y) / LADO
	params["jaw_left"] = _jaw_arc(mesh[149] - chin, mesh[172] - chin)
	params["jaw_right"] = _jaw_arc(mesh[378] - chin, mesh[397] - chin)


## Arco entre o mento e o ângulo mandibular. O ponto intermediário
## determina se o contorno é mais quadrado ou mais afilado.
static func _jaw_arc(inside: Vector2, corner: Vector2) -> Vector3:
	var width := maxf(0.10, absf(corner.x) / LADO)
	var height := maxf(0.03, -corner.y / LADO)
	var u := clampf(absf(inside.x) / LADO / width, 0.2, 0.85)
	var v := clampf(-inside.y / LADO / height, 0.02, 0.90)
	return Vector3(width, height, clampf(log(v) / log(u), 1.18, 3.4))


## A pessoa que fornece o olho e a que define a órbita podem ter
## proporções muito diferentes. Reduz apenas o excesso de abertura,
## preservando a inclinação dos cantos e a assimetria entre os lados.
static func _drape_lid(mesh: PackedVector2Array, axis: int, upper: int, lower: int, outer: int, inner: int) -> void:
	var width := maxf(50.0, mesh[outer].distance_to(mesh[inner]))
	var gap := mesh[lower].y - mesh[upper].y
	var travel := clampf((gap - 0.238 * width) * 0.58, 0.0, 7.5)
	if travel < 0.01:
		return
	var pivot := canon[axis]
	for i in 478:
		var d := canon[i] - pivot
		if absf(d.x) > 50.0 or absf(d.y) > 42.0:
			continue
		var weight := (1.0 - smoothstep(10.0, 50.0, absf(d.x))) * (1.0 - smoothstep(16.0, 42.0, absf(d.y)))
		var lift := 0.68 - smoothstep(-9.0, 14.0, d.y)
		mesh[i].y += travel * weight * lift


static func _rim_y(mesh: PackedVector2Array, line: Array, x: float) -> float:
	for k in line.size() - 1:
		var a := mesh[line[k]]
		var b := mesh[line[k + 1]]
		if x <= b.x or k == line.size() - 2:
			return lerpf(a.y, b.y, clampf((x - a.x) / maxf(0.5, b.x - a.x), 0.0, 1.0))
	return 0.0


## Fecha as pálpebras: a de cima desce até a linha dos cílios de baixo, seja qual for a abertura desta pessoa.
static func close_lids(mesh: PackedVector2Array, left: float, right: float) -> void:
	for eye in 2:
		var k := clampf(left if eye == 0 else right, 0.0, 1.0)
		var line: Array = LID_LOW[eye]
		if k > 0.0:
			for i: int in line.slice(1, -1):
				mesh[i].y += (_rim_y(mesh, [line[0], line[-1]], mesh[i].x) + 5.0 - mesh[i].y) * 0.22 * k
		for i: int in LID_TOP[eye]:
			var low := _rim_y(mesh, line, mesh[i].x)
			mesh[i].y += (low + 0.7 - mesh[i].y) * k
			# Em qualquer careta, a de cima encosta na de baixo e não passa dela.
			mesh[i].y = minf(mesh[i].y, low + 0.7)


## Espessura de cada lábio, coluna a coluna, para `keep_lips`.
static func lip_depth(mesh: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for rows: Array in LIP_ROWS:
		for k in 9:
			out.append(absf(mesh[rows[3][k]].y - mesh[rows[0][k]].y))
	return out


## Lábio esticado afina, mas não some nem vira do avesso: guarda metade da espessura e reparte as fileiras.
static func keep_lips(mesh: PackedVector2Array, was: PackedFloat32Array) -> void:
	for lip in 2:
		var rows: Array = LIP_ROWS[lip]
		var side := 1.0 if lip == 0 else -1.0
		for k in 9:
			var outer := mesh[rows[0][k]]
			var inner := mesh[rows[3][k]]
			var least := was[lip * 9 + k] * 0.52
			if (inner.y - outer.y) * side < least:
				inner.y = outer.y + least * side
				mesh[rows[3][k]] = inner
				for r in [1, 2]:
					mesh[rows[r][k]] = outer.lerp(inner, r / 3.0)


## Desfaz dobras da pele: onde um triângulo virou ou quase sumiu, os pontos dele voltam a andar com os vizinhos.
## Lábio e pálpebra não entram: a borda deles é o desenho da expressão.
static func unfold(mesh: PackedVector2Array) -> int:
	var left := 0
	for turn_ in 7:
		var bad := {}
		for t in range(openings * 3, triangles.size(), 3):
			var a := triangles[t]
			var b := triangles[t + 1]
			var c := triangles[t + 2]
			var before := (canon[b] - canon[a]).cross(canon[c] - canon[a])
			if absf(before) < 8.0:
				continue
			if (mesh[b] - mesh[a]).cross(mesh[c] - mesh[a]) / before < 0.14:
				bad[a] = true
				bad[b] = true
				bad[c] = true
		left = bad.size()
		if bad.is_empty():
			break
		var moved := {}
		for i: int in bad:
			if _rim.has(i) or follow[i] <= 0.0:
				continue
			var mean := Vector2.ZERO
			for n in _around[i]:
				mean += mesh[n] - canon[n]
			moved[i] = canon[i] + mean / _around[i].size()
		for i: int in moved:
			mesh[i] = mesh[i].lerp(moved[i], 0.7)
	return left


static func mesh_of(params: Dictionary) -> PackedVector2Array:
	var out := shape(params.parts, params.own, params.values)
	if params.has("eye_focus"):
		_drape_lid(out, 468, 159, 145, 33, 133)
		_drape_lid(out, 473, 386, 374, 263, 362)
		# O topo da hélice volta em direção à têmpora. Conservar
		# distância até o trago mesmo nos rostos estreitos.
		for top in [478, 481]:
			var side := -1.0 if top == 478 else 1.0
			var mid: Vector2 = out[top + 1]
			out[top].x = lerpf(out[top].x, mid.x - side * 17.0, 0.65)
			out[top].y = lerpf(out[top].y, mid.y - 43.0, 0.53)
	if params.has("moves"):
		Motion.apply(out, params.moves)
	unfold(out)
	turn(out, params.pose.x, params.pose.y)
	return out
