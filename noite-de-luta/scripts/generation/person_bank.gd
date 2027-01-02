extends RefCounted
## Banco de pessoas inteiras (4.22): cada item é a foto de um adulto fictício no
## enquadramento da foto oficial, com o cabelo, a barba, o pescoço e os ombros
## dele. `gente.json` guarda o que se sabe de cada um, `gente_formas.bin` a
## posição dos pontos da malha e `gente_N.bin` as imagens em WebP.
## A malha é a mesma do FaceBank: qualquer marca, ferimento ou tatuagem usa as
## mesmas coordenadas. O número da pessoa é permanente, porque vai para os saves.

const Face := preload("res://scripts/generation/face_bank.gd")
const DIR := "res://data/retratos/"

## Pessoas que trabalham no evento (`ring_cast.gd`): fora do sorteio, para nenhuma lutadora ter o rosto de quem leva a placa.
## Quem já tem uma delas no save continua com ela.
const STAFF := [492, 750, 397, 245, 1030, 582, 1095, 247, 28, 376, 520, 392, 127, 228, 91, 464, 292, 409, 34]

static var _lock := Mutex.new()
static var _loaded := false
static var people: Array = []
static var tile := 640
static var _shapes := PackedByteArray()
static var _by_sex: Array = [PackedInt32Array(), PackedInt32Array()]
## Par de cada marco do outro lado do rosto, para a foto espelhada.
static var _twin := PackedInt32Array()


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
	if not Face.ready() or not FileAccess.file_exists(DIR + "gente.json"):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "gente.json"))
	if data is not Dictionary:
		push_error("Banco de pessoas ilegível")
		return
	tile = int(data.lado)
	_shapes = FileAccess.get_file_as_bytes(DIR + "gente_formas.bin")
	var list: Array = data.pessoas
	if _shapes.size() != list.size() * Face.points * 4:
		push_error("Formas do banco de pessoas não combinam com o índice")
		return
	for i in list.size():
		var who: Dictionary = list[i]
		who["tom"] = Vector3(who.tom[0], who.tom[1], who.tom[2])
		who["fio"] = Vector3(who.fio[0], who.fio[1], who.fio[2])
		# Claro e escuro de oito pontos do rosto: as bochechas e os olhos, depois o bigode, o queixo e a testa.
		var light: Array = who.get("sombras", [0, 0, 0, 0, 0, 0, 0, 0])
		who["sombra_lado"] = Vector4(light[0], light[1], light[2], light[3]) / 100.0
		who["sombra_boca"] = Vector4(light[4], light[5], light[6], light[7]) / 100.0
		# Contas prontas para o sorteio, que passa por centenas de pessoas por atleta.
		who["luz"] = (who.tom as Vector3).dot(Vector3(0.299, 0.587, 0.114))
		who["raiz"] = sqrt((who.fio as Vector3).dot(Vector3(0.299, 0.587, 0.114)))
		if bool(who.get("fora", false)) or i in STAFF:
			# Saiu do sorteio, mas continua no lugar para quem já a tem no save.
			continue
		var sex := int(bool(who.fem))
		var ids: PackedInt32Array = _by_sex[sex]
		ids.append(i)
		_by_sex[sex] = ids
	_pair()
	people = list


## Cada marco da malha média e o mais próximo do reflexo dele.
static func _pair() -> void:
	_twin.resize(Face.points)
	for i in Face.points:
		var goal := Vector2(1026.0 - Face.canon[i].x, Face.canon[i].y)
		var best := INF
		for k in Face.points:
			var d := Face.canon[k].distance_squared_to(goal)
			if d < best:
				best = d
				_twin[i] = k


static func twin(i: int) -> int:
	return _twin[i]


static func ids(fem: bool) -> PackedInt32Array:
	ready()
	return _by_sex[int(fem)]


static func has(i: int, fem: bool) -> bool:
	return ready() and i >= 0 and i < people.size() and bool(people[i].fem) == fem


## Pontos da malha desta pessoa, na régua de 1024 do FaceBank.
static func points_of(i: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(Face.points)
	var at := i * Face.points * 4
	for k in Face.points:
		out[k] = Vector2(_shapes.decode_s16(at), _shapes.decode_s16(at + 2)) / 16.0
		at += 4
	return out


static func image(record: Array, side := 0) -> Image:
	var file := FileAccess.open("%sgente_%d.bin" % [DIR, int(record[0])], FileAccess.READ)
	if file == null:
		return null
	file.seek(int(record[1]))
	var img := Image.new()
	if img.load_webp_from_buffer(file.get_buffer(int(record[2]))) != OK:
		return null
	if side > 0 and side < img.get_width():
		img.resize(side, side, Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return img


## Posição final de cada ponto: a da foto, mais o que a ficha tem de próprio.
static func warp(i: int, values: Dictionary) -> PackedVector2Array:
	var out := points_of(i)
	for key: String in values:
		var k := float(values[key])
		if absf(k) < 0.004 or not Face.measures.has(key):
			continue
		var field: PackedVector2Array = Face._fields[Face.measures[key]]
		for p in Face.points:
			out[p] += field[p] * k
	return out


## Quanto do ponto vem da segunda pessoa, nos rostos que juntam duas: tudo nos
## olhos, no nariz e na boca, nada no contorno.
## A boca só vem junto quando as duas barbas são iguais.
static func lend(i: int, mouth: bool) -> float:
	return minf(1.0, float(Face.weights[i * 3] + Face.weights[i * 3 + 1] + Face.weights[i * 3 + 2] * int(mouth)) / 255.0)


## A malha que o resto do jogo lê: na foto espelhada, cada marco volta para o
## lado certo do rosto.
static func mesh_of(params: Dictionary) -> PackedVector2Array:
	var who: Dictionary = params.pessoa
	var mesh := warp(int(who.id), params.values)
	if int(who.get("other", -1)) >= 0:
		# As duas fotos têm tamanho e altura próprios: os traços entram na régua
		# das pupilas de quem empresta a cabeça.
		var lent := points_of(int(who.other))
		var from := (lent[468] + lent[473]) * 0.5
		var to := (mesh[468] + mesh[473]) * 0.5
		var k := mesh[468].distance_to(mesh[473]) / maxf(1.0, lent[468].distance_to(lent[473]))
		for i in mesh.size():
			mesh[i] = mesh[i].lerp(to + (lent[i] - from) * k, 0.88 * lend(i, bool(who.mouth)))
	if not params.values.is_empty():
		Face._seal(mesh)
	if params.get("solta", false):
		Face._unfold(mesh)
	if not bool(who.flip):
		return mesh
	var out := PackedVector2Array()
	out.resize(mesh.size())
	for i in mesh.size():
		var p := mesh[_twin[i]]
		out[i] = Vector2(Face.LADO - p.x, p.y)
	return out
