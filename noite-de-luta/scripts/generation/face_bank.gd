extends RefCounted
## Banco de rostos dos retratos realistas (3.86). Guarda o índice das pessoas
## de referência, a malha comum e os campos de deslocamento das medidas.
## As imagens ficam em WebP dentro de poucos arquivos e só são abertas, na
## thread dos retratos, quando um atleta usa aquela pessoa.
## Tudo aqui é leitura. Uma trava protege a carga inicial.

const DIR := "res://data/retratos/"
const LADO := 1024.0

static var _lock := Mutex.new()
static var _loaded := false
static var people: Array = []
static var measures: Dictionary = {}
static var points := 0
static var tile := 768
static var canon := PackedVector2Array()
static var triangles := PackedInt32Array()
static var depth := PackedFloat32Array()
static var weights := PackedByteArray()
static var _shapes := PackedByteArray()
static var _fields: Array[PackedVector2Array] = []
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
	depth = (part.call("prof") as PackedByteArray).to_float32_array()
	weights = part.call("pesos")
	_shapes = part.call("formas")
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


## Caixa da camada (cabelo ou barba) em frações do quadro da cabeça.
static func rect_of(record: Array) -> Vector4:
	return Vector4(record[3], record[4], record[5], record[6]) / float(tile)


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
	return out


## Giro leve da cabeça usando a profundidade média, em radianos.
static func turn(shape_points: PackedVector2Array, yaw: float, roll: float) -> void:
	var c := cos(yaw)
	var s := sin(yaw)
	var center := Vector2(513.0, 800.0)
	var cr := cos(roll)
	var sr := sin(roll)
	for i in points:
		var p := shape_points[i]
		p.x = 513.0 + (p.x - 513.0) * c + (depth[i] + 90.0) * s
		var q := p - center
		shape_points[i] = center + Vector2(q.x * cr - q.y * sr, q.x * sr + q.y * cr)


## Pessoas mais velhas de cada sexo: emprestam só as rugas e o relevo da pele.
static func elders(fem: bool) -> Array:
	ready()
	var list := []
	for i in _by_sex[int(fem)]:
		if float(people[i].idade) >= 44.0:
			list.append(i)
	return list


static func tone_of(i: int) -> Vector3:
	var c: Array = people[i].cor
	return Vector3(c[0], c[1], c[2])


## Nível do mipmap com cerca de 24 pontos de lado: a luz larga do rosto.
static func low_level(side: int) -> float:
	return maxf(0.0, log(float(side) / 24.0) / log(2.0))


static func mesh_of(params: Dictionary) -> PackedVector2Array:
	var out := shape(params.parts, params.own, params.values)
	turn(out, params.pose.x, params.pose.y)
	return out
