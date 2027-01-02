extends RefCounted
## Banco de rostos dos retratos realistas (3.86). Guarda o índice das pessoas
## de referência, a malha comum e os campos de deslocamento das medidas.
## As imagens ficam em WebP dentro de poucos arquivos e só são abertas, na
## thread dos retratos, quando um atleta usa aquela pessoa.
## Tudo aqui é leitura. Uma trava protege a carga inicial.

const DIR := "res://data/retratos/"
const LADO := 1024.0
## Linha em que os lábios se encostam, do canto esquerdo ao direito.
const LIP_TOP := [191, 80, 81, 82, 13, 312, 311, 310, 415]
const LIP_LOW := [95, 88, 178, 87, 14, 317, 402, 318, 324]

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
static var _lips: Dictionary = {}
static var _by_sex: Array = [PackedInt32Array(), PackedInt32Array()]
## Quem tem o cabelo e quem tem a barba recortados, para emprestar a outra cabeça.
static var _haired := PackedInt32Array()
static var _bearded := PackedInt32Array()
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
	_find_lips()
	var list: Array = index.pessoas
	for i in list.size():
		var sex := int(bool(list[i].fem))
		var ids: PackedInt32Array = _by_sex[sex]
		ids.append(i)
		_by_sex[sex] = ids
		if (list[i] as Dictionary).has("cabelo"):
			_haired.append(i)
		if (list[i] as Dictionary).has("barba"):
			_bearded.append(i)
	people = list


static func ids(fem: bool) -> PackedInt32Array:
	ready()
	return _by_sex[int(fem)]


static func haired() -> PackedInt32Array:
	ready()
	return _haired


static func bearded() -> PackedInt32Array:
	ready()
	return _bearded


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


## O alto e o baixo do anel da íris ficam na pele, rente à pálpebra, e cada doador tem os dele num lugar. Com a
## pálpebra mexida, os triângulos em volta se cruzavam e cortavam a íris num degrau. Aqui cada um desses pontos
## acompanha os quatro vizinhos de pele, com o peso que tem no rosto médio.
const RING := {472: [145, 153, 22, 23], 470: [159, 158, 28, 27], 477: [374, 380, 252, 253], 475: [386, 385, 258, 257]}
static var _ring := {}
static var _ringed := false


## Os retratos saem de várias linhas de execução ao mesmo tempo. Sem a trava, uma lia a tabela enquanto outra a trocava,
## e o jogo fechava sozinho.
static func _find_ring() -> void:
	var found := {}
	for i: int in RING:
		# Coordenadas de valor médio: devolvem o próprio ponto quando os vizinhos estão no lugar.
		var around: Array = RING[i]
		var pull := PackedFloat32Array()
		var total := 0.0
		for k in 4:
			var to := canon[around[k]] - canon[i]
			var w := 0.0
			for step in [1, 3]:
				w += tan(absf(to.angle_to(canon[around[(k + step) % 4]] - canon[i])) * 0.5)
			pull.append(w / maxf(0.01, to.length()))
			total += pull[k]
		for k in 4:
			pull[k] /= total
		found[i] = pull
	_ring = found


static func _seat_iris(out: PackedVector2Array) -> void:
	if not _ringed:
		_lock.lock()
		if not _ringed:
			_find_ring()
			_ringed = true
		_lock.unlock()
	for i: int in RING:
		var at := Vector2.ZERO
		for k in 4:
			at += out[RING[i][k]] * float(_ring[i][k])
		out[i] = at


## Pálpebras que quase se encontram: a íris e as duas pontas dela ficam dentro da fresta.
const SLITS := [[[468, 469, 471], [161, 160, 159, 158, 157], [163, 144, 145, 153, 154]], [[473, 474, 476], [384, 385, 386, 387, 388], [381, 380, 374, 373, 390]]]
## Triângulos de pele do meio do rosto, os vizinhos de cada ponto e o lado para o qual cada um olha.
static var _skin := PackedInt32Array()
static var _skinned := false
static var _near := {}


static func _level_at(out: PackedVector2Array, line: Array, x: float) -> float:
	for k in line.size() - 1:
		var b := out[line[k + 1]]
		if x <= b.x or k == line.size() - 2:
			var a := out[line[k]]
			return lerpf(a.y, b.y, clampf((x - a.x) / maxf(0.5, b.x - a.x), 0.0, 1.0))
	return out[line[0]].y


static func _find_skin() -> void:
	var near := {}
	var found := PackedInt32Array()
	for t in range(0, triangles.size(), 3):
		var three := [triangles[t], triangles[t + 1], triangles[t + 2]]
		for a: int in three:
			for b: int in three:
				if a != b:
					near.get_or_add(a, {})[b] = true
		var mid := (canon[three[0]] + canon[three[1]] + canon[three[2]]) / 3.0
		var size := absf((canon[three[1]] - canon[three[0]]).cross(canon[three[2]] - canon[three[0]]))
		# Ficam de fora a orelha, o encontro dos lábios e o escuro das narinas, que já nascem dobrados.
		var nostril := mid.y > 532.0 and mid.y < 560.0 and absf(mid.x - 513.0) < 76.0 and size < 260.0
		var seam := mid.y > 614.0 and mid.y < 634.0 and size < 30.0
		if mid.x > 305.0 and mid.x < 715.0 and size >= 12.0 and not nostril and not seam:
			found.append(t)
	for a: int in near:
		_near[a] = PackedInt32Array((near[a] as Dictionary).keys())
	_skin = found


## Traço puxado demais dobra a malha sobre ela mesma (lábio de baixo cheio num queixo curto), e a dobra aparece como
## uma mancha. Os pontos do triângulo virado vão para perto de onde os vizinhos foram, até ele abrir.
static func _unfold(out: PackedVector2Array) -> void:
	if not _skinned:
		_lock.lock()
		if not _skinned:
			_find_skin()
			_skinned = true
		_lock.unlock()
	for side: Array in SLITS:
		for i: int in side[0]:
			var top := _level_at(out, side[1], out[i].x)
			var room := maxf(1.0, _level_at(out, side[2], out[i].x) - top)
			out[i].y = clampf(out[i].y, top + 0.22 * room, top + 0.78 * room)
	for step in 30:
		var turned := {}
		for t in _skin:
			var a := triangles[t]
			var b := triangles[t + 1]
			var c := triangles[t + 2]
			var was := (canon[b] - canon[a]).cross(canon[c] - canon[a])
			if (out[b] - out[a]).cross(out[c] - out[a]) * signf(was) < 0.08 * absf(was):
				turned[a] = true
				turned[b] = true
				turned[c] = true
		if turned.is_empty():
			return
		if step >= 8:
			# A dobra teimosa precisa de mais espaço: os vizinhos cedem também.
			for i: int in turned.keys():
				for k in _near[i]:
					turned[k] = true
		var was_at := out.duplicate()
		for i: int in turned:
			var to := Vector2.ZERO
			for k in _near[i]:
				to += was_at[k] - canon[k]
			out[i] = was_at[i].lerp(canon[i] + to / _near[i].size(), 0.6)


## Contorno do rosto no mapa de 478 pontos: puxa o crânio, a orelha e o pescoço, que a medida não alcança.
const OVAL := [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234,
	127, 162, 21, 54, 103, 67, 109]


## Leva a malha aos pontos medidos no rosto do atleta. A escala e o lugar da cabeça no quadro continuam os do retrato.
static func _follow(out: PackedVector2Array, seen: PackedVector2Array) -> void:
	var mid := Vector2.ZERO
	var at := Vector2.ZERO
	for i in 468:
		mid += seen[i]
		at += out[i]
	mid /= 468.0
	at /= 468.0
	var up := 0.0
	var size := 0.0
	for i in 468:
		up += (seen[i] - mid).dot(out[i] - at)
		size += (seen[i] - mid).length_squared()
	var k := up / maxf(1e-6, size)
	var pull := PackedVector2Array()
	pull.resize(out.size())
	for i in 478:
		pull[i] = (seen[i] - mid) * k + at - out[i]
	for i in range(478, out.size()):
		var total := 0.00001
		for o: int in OVAL:
			var w := 1.0 / (300.0 + canon[i].distance_squared_to(canon[o]))
			w *= w * 300.0
			total += w
			pull[i] += pull[o] * w
		pull[i] /= total
	for i in out.size():
		out[i] += pull[i]
	_seal(out)


static func mesh_of(params: Dictionary) -> PackedVector2Array:
	var out := shape(params.parts, params.own, params.values)
	if params.has("feicao"):
		_follow(out, params.feicao)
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
	_seat_iris(out)
	if params.get("solta", false):
		_unfold(out)
	turn(out, params.pose.x, params.pose.y)
	return out
