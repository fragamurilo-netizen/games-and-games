class_name HumanLikeness
extends RefCounted
## O rosto do atleta real na luta 3D. As fotos oficiais do UFC saem sempre do mesmo estúdio, com as mesmas luzes. Medindo
## essa luz uma vez para todos, cada foto vira a cor da pele, sem sombra nem reflexo pintados: a luz que aparece na luta é só
## a da arena. `semelhanca3d.bin` traz os números de cada atleta (nunca a foto): onde o rosto está na foto oficial, o tom, a
## correção da luz, a barba inteira até a orelha, onde é cabelo, o contorno dele, o corte e as cores.
## Com a foto no aparelho, a pele sai dela, no desenho de `face_clean.gdshader`. Sem ela, sai só dos números.
## Como medir de novo: tools/modelagem/semelhanca/LEIAME.md.

const FILE := "res://data/world/semelhanca3d.bin"
## Mapa da pele, no desdobramento de `HumanScan.face_uv`. Embaixo dele, no mesmo desenho, sai o mapa do cabelo pela metade.
const W := 448
const H := 640
const PHOTO := 512
const MASK := 128
const BEARD := Vector2i(56, 80)
const WIDE := Vector2i(28, 40)
const LIGHT := Vector2i(112, 160)
## Folga entre os dois desenhos da mesma folha: o alto da cabeça passa da borda do mapa.
const GAP := 24
## Diferença média (0 a 255) entre a foto do aparelho e a medida: acima disso é outra foto, e vale a leitura antiga.
const SAME := 7.0

const Cast := preload("res://scripts/generation/person_cast.gd")
const PhotoHair := preload("res://scripts/ui/fight2d/photo_hair.gd")
## Corte de cada atleta real, conferido foto por foto, no nome que `PhotoHair` usa. Na ordem do bloco `corte`.
const CUTS := ["careca", "raspado", "curto", "social", "topete", "franja", "crespo", "afro", "cacho", "tranca", "dread", "moicano", "longo", "preso", "mullet"]
## Íris, da preta à azul, na ordem do bloco `iris`.
const IRIS := [Color("#170F0B"), Color("#26180F"), Color("#382315"), Color("#4A3824"), Color("#433D2A"), Color("#40566A"), Color("#485259")]
## Barba, na ordem do bloco `barba_tipo`: tipo, bigode, mosca, queixo, mandíbula e comprimento. Onde ela nasce sai do mapa.
const BEARDS := [
	[HairShape.BD_NONE, 0, 0.0, 0.0, 0.0, 0.0], [HairShape.BD_STUBBLE, 1, 1.0, 1.0, 1.0, 0.0], [HairShape.BD_MUSTACHE, 3, 0.0, 0.0, 0.0, 0.04],
	[HairShape.BD_GOATEE, 1, 1.0, 1.0, 0.0, 0.06], [HairShape.BD_SHORT, 1, 1.0, 1.0, 1.0, 0.06], [HairShape.BD_MEDIUM, 1, 1.0, 1.0, 1.0, 0.155],
	[HairShape.BD_LONG, 1, 1.0, 1.0, 1.0, 0.32], [HairShape.BD_MEDIUM, 0, 0.0, 1.0, 1.0, 0.12]]

## Contornos no mapa de 478 pontos do rosto: lábios, olho de cada lado e sobrancelha de cada lado.
const RINGS := [61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291, 375, 321, 405, 314, 17, 84, 181, 91, 146,
	33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7,
	263, 466, 388, 387, 386, 385, 384, 398, 362, 382, 381, 380, 374, 373, 390, 249,
	70, 63, 105, 66, 107, 55, 65, 52, 53, 46, 300, 293, 334, 296, 336, 285, 295, 282, 283, 276]

static var _lock := Mutex.new()
static var _book := {}
static var _fan := PackedInt32Array()
static var _flat := PackedVector2Array()
static var _tex := {}


static func _open() -> Dictionary:
	_lock.lock()
	if _book.is_empty():
		_book = {"id": {}}
		var b := FileAccess.get_file_as_bytes(FILE) if FileAccess.file_exists(FILE) else PackedByteArray()
		if b.size() > 16 and b.slice(0, 4).get_string_from_ascii() == "CPL1":
			var head := b.decode_s32(4)
			var info: Dictionary = JSON.parse_string(b.slice(16, 16 + head).get_string_from_utf8())
			var ids := {}
			for name: String in info.nomes:
				ids[name] = ids.size()
			info.erase("nomes")
			_book = {"id": ids, "onde": info, "tudo": b.slice(16 + head, 16 + head + b.decode_s32(12)).decompress(b.decode_s32(8), FileAccess.COMPRESSION_ZSTD)}
	_lock.unlock()
	return _book


static func has(slug: String) -> bool:
	return slug != "" and _open().id.has(slug)


## Os bytes de um bloco; com `row`, só os da linha daquele atleta.
static func _bytes(name: String, row := -1) -> PackedByteArray:
	var b := _open()
	var at: Array = b.onde[name]
	var size: int = {"u1": 1, "i1": 1, "i2": 2, "f4": 4, "i4": 4}[at[0]]
	var shape: Array = at[1]
	for k in range(1, shape.size()):
		size *= int(shape[k])
	var from := int(at[2])
	if row < 0:
		return (b.tudo as PackedByteArray).slice(from, from + size * int(shape[0]))
	return (b.tudo as PackedByteArray).slice(from + row * size, from + (row + 1) * size)


## Soma das medidas: a média mais cada componente pelo peso do atleta.
static func _mix(name: String, row: int) -> PackedFloat32Array:
	var out := _bytes(name + "_media").to_float32_array()
	var unit := _bytes(name + "_peso").to_float32_array()
	var base := _bytes(name + "_base")
	var code := _bytes(name + "_cod", row)
	var fine: bool = _open().onde[name + "_cod"][0] == "i2"
	var n := out.size()
	for c in unit.size():
		var k := (code.decode_s16(c * 2) if fine else code.decode_s8(c)) * unit[c]
		if absf(k) < 1e-7:
			continue
		var at := c * n
		for i in n:
			var v := base[at + i]
			out[i] += (v if v < 128 else v - 256) * k
	return out


static func _unpack(values: PackedFloat32Array, size: Vector2i, channels: int) -> Image:
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF if channels == 1 else Image.FORMAT_RGBF, values.to_byte_array())


## Onde a foto oficial é cabelo, em MASK x MASK.
static func _hair_mask(row: int) -> Image:
	var at := _bytes("fio_de").to_int32_array()
	var b := _open()
	var from: int = int(b.onde.fio[2])
	var runs := (b.tudo as PackedByteArray).slice(from + at[row], from + at[row + 1])
	var out := PackedByteArray()
	out.resize(MASK * MASK)
	var i := 0
	for r in runs:
		var level := (r >> 6) * 85
		for k in (r & 63) + 1:
			out[i] = level
			i += 1
	return Image.create_from_data(MASK, MASK, false, Image.FORMAT_L8, out)


## A foto do aparelho é a mesma que foi medida?
static func _same(photo: Image, row: int) -> bool:
	var flat := Image.create(photo.get_width(), photo.get_height(), false, Image.FORMAT_RGBA8)
	flat.fill(Color("#8b8f96"))
	flat.blend_rect(photo, Rect2i(Vector2i.ZERO, photo.get_size()), Vector2i.ZERO)
	flat.convert(Image.FORMAT_RGBF)
	while flat.get_width() > 8:
		flat.shrink_x2()
	var seen := flat.get_data().to_float32_array()
	var want := _bytes("marca", row)
	var miss := 0.0
	for i in 64:
		miss += absf((seen[i * 3] * 0.3 + seen[i * 3 + 1] * 0.6 + seen[i * 3 + 2] * 0.1) * 255.0 - want[i])
	return miss / 64.0 < SAME


## Os triângulos da cabeça do molde abertos no mapa, do mais fundo para o mais de fora: o nariz passa por cima da narina.
static func _unfold() -> void:
	_lock.lock()
	if _fan.is_empty():
		var d := HumanData.get_one()
		var tri: PackedInt32Array = d.tris["head"]
		_flat.resize(d.pos.size())
		for i in d.pos.size():
			var p := d.pos[i]
			_flat[i] = Vector2((0.5 - atan2(p.z, p.x - 0.45) / 3.5) * W, (8.45 - p.y) / 2.5 * H)
		var order := []
		for t in range(0, tri.size(), 3):
			var ids := [d.rpos[tri[t]], d.rpos[tri[t + 1]], d.rpos[tri[t + 2]]]
			var a: Vector3 = d.pos[ids[0]]
			var b: Vector3 = d.pos[ids[1]]
			var c: Vector3 = d.pos[ids[2]]
			var wide := maxf(_flat[ids[0]].x, maxf(_flat[ids[1]].x, _flat[ids[2]].x)) - minf(_flat[ids[0]].x, minf(_flat[ids[1]].x, _flat[ids[2]].x))
			if a.y < 5.7 or maxf(a.x, maxf(b.x, c.x)) < 0.3 or wide > W * 0.3:
				continue
			var mid := (a + b + c) / 3.0
			order.append([Vector2(mid.x - 0.45, mid.z).length_squared(), ids])
		order.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var out := PackedInt32Array()
		for o: Array in order:
			out.append_array(PackedInt32Array(o[1]))
		_fan = out
	_lock.unlock()


## O corte, a barba e os olhos que se veem na foto oficial entram no lugar dos da ficha. Chamado depois de `_read_face`.
static func groom(r: Rig2D, slug: String, female: bool) -> void:
	var row: int = _open().id[slug]
	var label: String = CUTS[_bytes("corte", row)[0]]
	var cm := _bytes("cabelo_cm", row)
	var size := [cm[0] / 30.0 / 11.5, cm[1] / 30.0 / 11.5, cm[2] / 200.0]
	r.eye_col = IRIS[_bytes("iris", row)[0]]
	r.face["gray"] = 0.0
	if female and label in ["topete", "social", "franja", "curto"] and size[0] > 0.10:
		# Cabelo de mulher com a raiz puxada para trás: na luta ele vai preso.
		label = "preso"
	var base := r.hair_shape.duplicate()
	base.merge({"bald": false, "buzz": false, "ridge": false, "strands": false, "flat": false, "bun": HairShape.BUN_NONE, "rows": 0, "part": 0, "back": 0.0,
		"front": 0.0, "lift": 0.0, "flow": -1, "curly": false, "fiber": 0, "fd": 0, "op": 1.0, "dz": 0, "streak": 0.0}, true)
	base.erase("plaits")
	r.tie = 0
	# A ficha pode trazer trança no nome do penteado; o desenho preso sai só da foto.
	r.face["style"] = 1
	var own := {"texture": 3 if label in ["crespo", "afro", "tranca", "dread"] else 0, "fem": female, "hair_volume": r.face.get("hair_volume", 1.0)}
	match label:
		"careca":
			base.merge({"bald": true, "top": 0.0, "side": 0.0}, true)
		"raspado":
			base.merge(PhotoHair.CUTS.raspado, true)
			base.merge({"top": clampf(size[0], 0.022, 0.05), "side": clampf(size[1], 0.012, 0.035), "fd": int(cm[1] < 7)}, true)
		"moicano":
			base.merge({"ridge": true, "top": maxf(size[0], 0.12), "side": 0.012, "lift": 0.4}, true)
		"dread":
			base.merge({"strands": true, "curly": true, "fiber": 3, "top": 0.16, "side": 0.14, "back": 0.38}, true)
		"longo", "preso", "tranca", "cacho", "afro":
			r.tie = PhotoHair.tied("cacho_medio" if label == "cacho" and female and size[1] > 0.11 else label, female, int(r.face.get("ink_seed", 0))) if label != "longo" or female else 0
			if label == "preso" and not female:
				r.tie = 3
			if r.tie > 0:
				base = PhotoHair.gathered(base, label)
			elif label == "longo":
				# Solto na luta: o casco do crânio dele, com a franja e a altura da queda medidas na foto.
				base.merge({"top": maxf(size[0], 0.10), "side": maxf(size[1], 0.12), "back": 0.88, "curly": cm[1] > 84}, true)
			else:
				base = PhotoHair.fit(base, label, own, {}, size if label != "tranca" else [])
		"mullet":
			base = PhotoHair.fit(base, "franja" if size[2] > 0.45 else "curto", own, {}, [size[0], minf(size[1], 0.08), size[2]])
			base["back"] = 0.6
		_:
			base = PhotoHair.fit(base, label, own, {}, size)
			if label == "social":
				base.merge({"flow": 0, "part": 1, "lift": 0.25}, true)
	if not bool(base.get("buzz", false)) and not bool(base.bald) and r.tie == 0 and label in ["curto", "topete", "social", "franja", "crespo", "cacho"]:
		base["top"] = maxf(float(base.top), 0.045)
	r.hair_shape = base
	r.bald = bool(base.bald)
	r.crown_flex = 0.0 if r.bald or bool(base.buzz) else smoothstep(0.04, 0.51, float(base.top))
	r.tail_length = clampf(float(base.back) * 0.73, 0.0, 1.0)
	var bd: Array = BEARDS[0 if female else _bytes("barba_tipo", row)[0]]
	r.beard_kind = bd[0]
	r.has_beard = r.beard_kind >= HairShape.BD_GOATEE
	r.beard_recipe = {} if r.beard_kind == HairShape.BD_NONE else {"ch": 0.2, "sd": bd[4], "jw": bd[4], "cn": bd[3], "mu": bd[1], "so": bd[2], "nk": 0.15, "ln": bd[5],
		"op": 0.5 if r.beard_kind == HairShape.BD_STUBBLE else 0.96, "sh": 0.15, "pt": 0.0, "tx": int(r.beard_kind != HairShape.BD_STUBBLE)}
	r.beard_length = clampf(float(bd[5]) * 1.09, 0.0, 0.51) if r.has_beard else 0.0


## O corte, a barba e a cor de cabelo da foto nos índices do editor, para o personagem do mundo fictício. `look` traz o que
## a ficha já diz e continua valendo quando é do mesmo tipo.
static func catalogue(slug: String, female: bool, look: Dictionary) -> Dictionary:
	if not has(slug):
		return {}
	var row: int = _open().id[slug]
	var out := {}
	var cut: String = {"dread": "locs"}.get(CUTS[_bytes("corte", row)[0]], CUTS[_bytes("corte", row)[0]])
	if female and cut in ["topete", "social", "franja", "curto"] and _bytes("cabelo_cm", row)[0] / 30.0 / 11.5 > 0.10:
		cut = "preso"
	var kind := Cast.cut_kind(int(look.hs)) if look.has("hs") else ""
	if kind != cut and not (cut == "cacho" and kind.begins_with("cacho")) and not (cut == "dread" and kind == "twists") and not (cut == "curto" and kind in ["social", "topete"]):
		var list: Array = Cast.STYLE_FOR_WOMAN.get(cut, Cast.STYLE_FOR[cut]) if female else Cast.STYLE_FOR[cut]
		out["hs"] = int(list[posmod(hash([slug, "corte"]), list.size())])
	if not female:
		var beard: String = ["limpo", "sombra", "bigode", "cavanhaque", "curta", "cheia", "longa", "sem_bigode"][_bytes("barba_tipo", row)[0]]
		if not look.has("bd") or Cast.beard_kind(int(look.bd)) != beard:
			out["bd"] = int(Cast.BEARD_FOR[beard])
	var tone: Color = colors(row).get("cabelo", Color.TRANSPARENT)
	if tone.a > 0.0:
		var best := INF
		for i in FaceGen.HAIR_COLORS.size():
			var c := FaceGen.HAIR_COLORS[i]
			var far := pow(sqrt(c.r) - sqrt(tone.r), 2) + pow(sqrt(c.g) - sqrt(tone.g), 2) + pow(sqrt(c.b) - sqrt(tone.b), 2)
			if far < best:
				best = far
				out["hc"] = i
	return out


## Os 478 pontos do atleta, na régua das pupilas, e as pupilas na foto oficial.
static func points(slug: String) -> PackedVector2Array:
	var row: int = _open().id[slug]
	var raw := _mix("pontos", row)
	return raw.to_byte_array().to_vector2_array()


static func pupils(slug: String) -> PackedVector2Array:
	var b := _bytes("olhos", _open().id[slug])
	return PackedVector2Array([Vector2(b.decode_s16(0), b.decode_s16(2)) / 32.0, Vector2(b.decode_s16(4), b.decode_s16(6)) / 32.0])


## Roda em outra thread. A malha da cabeça deste atleta por cima da foto dele, pronta para o desenho. Vazio se não há
## medida ou se a foto do aparelho é outra.
static func lay(photo: Image, slug: String) -> Dictionary:
	if photo == null or not has(slug):
		return {}
	var row: int = _open().id[slug]
	var img := photo.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != PHOTO or img.get_height() != PHOTO or not _same(img, row):
		return {}
	img.premultiply_alpha()
	_unfold()
	var d := HumanData.get_one()
	var p := d.pos.duplicate()
	var j := d.joints.duplicate()
	var off := HumanScan.offsets(slug)
	if off.is_empty():
		off = (HumanScan._people().mean as PackedFloat32Array).to_byte_array().to_vector3_array()
	HumanScan.apply(d, p, j, off)
	var goal := points(slug)
	HumanPortrait.align(d, p, j, {"pontos": goal}, 0.0)
	var eye := (j[d.joint_id["l-eye"]] + j[d.joint_id["r-eye"]]) * 0.5
	var v := HumanPortrait.pose_in(HumanScan._on(HumanScan._load_mesh(), p), eye, goal)
	var turn := HumanPortrait._turn(v)
	var eyes := pupils(slug)
	var iod := eyes[0].distance_to(eyes[1])
	var mid := (eyes[0] + eyes[1]) * 0.5
	var normal := PackedVector3Array()
	normal.resize(p.size())
	for t in range(0, _fan.size(), 3):
		var a := _fan[t]
		var b := _fan[t + 1]
		var c := _fan[t + 2]
		var n := (p[c] - p[a]).cross(p[b] - p[a])
		normal[a] += n
		normal[b] += n
		normal[c] += n
	# Os quatro primeiros pontos são o fundo: o tom do atleta, sem confiança.
	var at := PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(0, H), Vector2(W, H)])
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var col := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
	var index := PackedInt32Array([0, 1, 2, 1, 3, 2])
	var place := PackedInt32Array()
	place.resize(p.size())
	for i in _fan:
		if place[i] == 0:
			place[i] = at.size()
			var x := turn * (p[i] - eye)
			var k := v[3] / (HumanPortrait.CAMERA - x.x)
			at.append(_flat[i])
			uv.append((Vector2(-x.z * k + v[4], -x.y * k + v[5]) * iod + mid) / PHOTO)
			var see := (Vector3(HumanPortrait.CAMERA, 0.0, 0.0) - x).normalized()
			col.append(Color(clampf((turn * normal[i]).normalized().dot(see), 0.0, 1.0), 0.0, 0.0))
		index.append(place[i])
	var mesh := []
	mesh.resize(Mesh.ARRAY_MAX)
	mesh[Mesh.ARRAY_VERTEX] = at
	mesh[Mesh.ARRAY_TEX_UV] = uv
	mesh[Mesh.ARRAY_COLOR] = col
	mesh[Mesh.ARRAY_INDEX] = index
	var wide := _unpack(_mix("larga", row), WIDE, 3)
	wide.resize(LIGHT.x, LIGHT.y, Image.INTERPOLATE_CUBIC)
	wide.convert(Image.FORMAT_RGBH)
	var hair := _hair_mask(row)
	hair.resize(PHOTO / 2, PHOTO / 2, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	var rings := PackedVector2Array()
	for id: int in RINGS:
		rings.append(goal[id])
	return {"malha": mesh, "foto": img, "larga": wide, "fio": hair, "barba": _beard(row), "contornos": rings, "regua": Vector3(mid.x, mid.y, iod), "matiz": _fibre_tint(row), "tom": _tone(row), "brilho": _bytes("brilho", row)[0] / 60.0}


## Cor do cabelo e da barba do atleta, a média e a do fio iluminado. A barba curta é fina demais na foto: o que se mede nela é
## a pele por baixo, e então vale a cor do cabelo, um pouco mais quente.
static func colors(row: int) -> Dictionary:
	var ink := _bytes("cores", row)
	var known := _bytes("tem", row)
	var label: String = CUTS[_bytes("corte", row)[0]]
	var kind := _bytes("barba_tipo", row)[0]
	var out := {}
	if known[0] > 0:
		out["cabelo"] = Color8(ink[0], ink[1], ink[2])
		out["fio_claro"] = Color8(ink[3], ink[4], ink[5])
	if known[1] > 0:
		out["barba"] = Color8(ink[6], ink[7], ink[8])
		out["barba_clara"] = Color8(ink[9], ink[10], ink[11])
	# Cabeça raspada e barba rala: o couro entra na média. Sem outra medida, o fio é escuro.
	var skin := _tone(row)
	var lum := skin.x * 0.3 + skin.y * 0.6 + skin.z * 0.1
	var shaved := label in ["careca", "raspado"]
	var from := Color(0.13, 0.10, 0.085)
	if out.has("cabelo") and not shaved:
		# Cabelo tingido (rosa, azul, verde) não diz a cor da barba.
		var h: Color = out.cabelo
		from = h if h.s < 0.14 or h.v < 0.26 or (h.h < 0.14 and h.s < 0.72) else Color(0.25, 0.18, 0.14)
	if kind < 5 or not out.has("barba"):
		if shaved and out.has("barba") and lum > 0.22:
			# Ruivo e loiro de cabeça raspada: o matiz da barba medida vale, a claridade é a do fio.
			var b: Color = out.barba
			if b.r - b.b > 0.30 and b.get_luminance() > 0.40:
				from = Color(b.r * 0.72, b.g * 0.70, b.b * 0.66)
		out["barba"] = Color(from.r * 1.10, from.g * 1.02, from.b * 0.96)
		out["barba_clara"] = (out.barba as Color).lightened(0.10)
	if shaved and not (out.has("cabelo") and (out.cabelo as Color).get_luminance() > 0.55 and lum > 0.30):
		out["cabelo"] = out.barba
		out["fio_claro"] = out.barba_clara
	for key: String in ["cabelo", "fio_claro", "barba", "barba_clara"]:
		if out.has(key):
			out[key] = _warm(out[key], key.begins_with("barba"))
	return out


## O contraluz do estúdio é azulado e manda no fio preto. Preto e castanho escuro de gente puxam de leve para o quente.
static func _warm(c: Color, beard: bool) -> Color:
	var y := c.r * 0.3 + c.g * 0.6 + c.b * 0.1
	if c.s > 0.14 and (c.h > 0.14 and c.h < 0.95) and not beard:
		return c
	var k := 1.0 - smoothstep(0.16, 0.34, y)
	return Color(maxf(c.r, lerpf(c.r, y * 1.12, k)), lerpf(c.g, y * 0.97, k), minf(c.b, lerpf(c.b, y * 0.86, k)))


static func _fibre_tint(row: int) -> Vector3:
	var c: Color = (colors(row).barba as Color).srgb_to_linear()
	var skin := _tone(row)
	var t := Vector3(log(maxf(c.r, 0.004) / skin.x), log(maxf(c.g, 0.004) / skin.y), log(maxf(c.b, 0.004) / skin.z))
	var y := t.x * 0.2126 + t.y * 0.7152 + t.z * 0.0722
	return ((t - Vector3.ONE * y) * 0.6).clamp(Vector3.ONE * -0.30, Vector3.ONE * 0.30)


## Tom da pele do atleta, linear.
static func _tone(row: int) -> Vector3:
	var b := _bytes("tom", row)
	var out := Vector3.ZERO
	for c in 3:
		out[c] = pow(b.decode_s16(c * 2) * 2.0 / 65535.0, 2.0)
	return out


## Na linha principal: desenha a pele e devolve a imagem em `then`.
static func draw(sheet: Dictionary, then: Callable) -> void:
	if _tex.is_empty():
		for name: String in ["luz_d", "luz_g", "sinais", "traco"]:
			var shape: Array = _open().onde[name][1]
			_tex[name] = ImageTexture.create_from_image(Image.create_from_data(int(shape[1]), int(shape[0]), false, Image.FORMAT_RGBA8, _bytes(name)))
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H + GAP + H / 2)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	(Engine.get_main_loop() as SceneTree).root.add_child(vp)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sheet.malha)
	var wear := {"photo": sheet.foto, "wide": sheet.larga, "locks": sheet.fio, "beard": sheet.barba}
	for name: String in wear:
		wear[name] = ImageTexture.create_from_image(wear[name])
	for half in 2:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://scripts/ui/fight2d/face_clean.gdshader")
		for name: String in wear:
			mat.set_shader_parameter(name, wear[name])
		mat.set_shader_parameter("light_d", _tex.luz_d)
		mat.set_shader_parameter("light_g", _tex.luz_g)
		mat.set_shader_parameter("marks", _tex.sinais)
		mat.set_shader_parameter("habit", _tex.traco)
		mat.set_shader_parameter("pigment", sheet.tom)
		mat.set_shader_parameter("gloss", sheet.brilho)
		mat.set_shader_parameter("rings", sheet.contornos)
		mat.set_shader_parameter("fibre_tint", sheet.matiz)
		mat.set_shader_parameter("ruler", sheet.regua)
		var c := Color(sheet.tom.x, sheet.tom.y, sheet.tom.z).linear_to_srgb()
		var lit := HumanDress.skin_seen(c)
		mat.set_shader_parameter("seen_top", HumanDress.SEEN_TOP)
		mat.set_shader_parameter("seen_force", HumanDress.SEEN_FORCE)
		mat.set_shader_parameter("seen_curve", HumanDress.SEEN_CURVE)
		mat.set_shader_parameter("seen_rest", HumanDress.SEEN_REST)
		mat.set_shader_parameter("seen_gain", Vector3(lit.r / maxf(c.r, 0.02), lit.g / maxf(c.g, 0.02), lit.b / maxf(c.b, 0.02)))
		mat.set_shader_parameter("fur", float(half))
		var item := MeshInstance2D.new()
		item.mesh = mesh
		item.material = mat
		if half == 1:
			item.scale = Vector2.ONE * 0.5
			item.position.y = H + GAP
		vp.add_child(item)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	then.call(img)


## Roda em outra thread. O pacote do rosto para `HumanPortrait.store`. `drawn` é o desenho acima; sem ele, a pele sai dos
## números.
static func build(slug: String, drawn: Image, photo: Image) -> Dictionary:
	var row: int = _open().id[slug]
	var tone := _tone(row)
	var out := {"puro": 1.0, "tom": Color(tone.x, tone.y, tone.z).linear_to_srgb(), "pontos": points(slug), "olhos": pupils(slug)}
	var map: Image
	var hair: Image
	if drawn != null:
		drawn.convert(Image.FORMAT_RGBA8)
		map = drawn.get_region(Rect2i(0, 0, W, H))
		hair = drawn.get_region(Rect2i(0, H + GAP, W / 2, H / 2))
		hair.convert(Image.FORMAT_R8)
	else:
		map = _plain(row, tone)
		out["sem_foto"] = 1.0
	map.generate_mipmaps()
	out["mapa"] = map
	out["pelo"] = _fur(row, hair)
	var line := PackedFloat32Array()
	for b in _bytes("franja", row):
		line.append(8.45 - b * 0.01)
	out["franja"] = line
	var reach := PackedFloat32Array()
	for b in _bytes("raio", row):
		reach.append(b * 0.01)
	out["raio"] = reach
	var size := _bytes("medidas", row).to_float32_array()
	out["queixo"] = size[0]
	var neck := _bytes("pescoco", row)[0]
	if neck > 0:
		out["pescoco"] = neck / 200.0
	out["olho"] = size[1]
	out["queda"] = Vector2(size[2], size[3])
	out["fios"] = size[4]
	out.merge(colors(row))
	if out.has("fio_claro"):
		out["fio_foto"] = out.fio_claro
	return out


## Sem foto no aparelho: o desenho largo do rosto, só dos números. O poro e o fio nascem no material.
static func _plain(row: int, tone: Vector3) -> Image:
	var spots := _bytes("pele_onde").to_int32_array()
	var light := _mix("pele_luz", row)
	var tint := _mix("pele_cor", row)
	var sure := _bytes("pele_vale")
	var half := LIGHT.x / 2
	var place := _bytes("cor_onde").to_int32_array()
	var px := PackedFloat32Array()
	px.resize(LIGHT.x * LIGHT.y * 4)
	var base := Color(tone.x, tone.y, tone.z).linear_to_srgb()
	for i in LIGHT.x * LIGHT.y:
		px[i * 4] = base.r
		px[i * 4 + 1] = base.g
		px[i * 4 + 2] = base.b
	for i in spots.size():
		var at := spots[i]
		var k := exp(light[i])
		var c := place[i] * 3
		var seen := Color(minf(1.0, tone.x * k * exp(tint[c])), minf(1.0, tone.y * k * exp(tint[c + 1])), minf(1.0, tone.z * k * exp(tint[c + 2]))).linear_to_srgb()
		px[at * 4] = seen.r
		px[at * 4 + 1] = seen.g
		px[at * 4 + 2] = seen.b
		px[at * 4 + 3] = sure[i] / 255.0
	var out := Image.create_from_data(LIGHT.x, LIGHT.y, false, Image.FORMAT_RGBAF, px.to_byte_array())
	out.resize(W, H, Image.INTERPOLATE_CUBIC)
	out.convert(Image.FORMAT_RGBA8)
	return out


## Onde o atleta tem barba, aberta em volta do rosto inteiro.
static func _beard(row: int) -> Image:
	var side := _mix("barba", row)
	var grid := PackedFloat32Array()
	grid.resize(BEARD.x * BEARD.y)
	for y in BEARD.y:
		for x in BEARD.x:
			grid[y * BEARD.x + x] = clampf(side[y * (BEARD.x / 2) + mini(x, BEARD.x - 1 - x)], 0.0, 1.0)
	return _unpack(grid, BEARD, 1)


## Barba (r), inteira até a orelha, e cabelo (g) no mapa do rosto, pela metade da medida.
static func _fur(row: int, hair: Image) -> Image:
	var beard := _beard(row)
	beard.resize(W / 2, H / 2, Image.INTERPOLATE_CUBIC)
	beard.convert(Image.FORMAT_R8)
	var a := beard.get_data()
	var b := hair.get_data() if hair != null else PackedByteArray()
	var px := PackedByteArray()
	px.resize(a.size() * 3)
	for i in a.size():
		px[i * 3] = a[i]
		if not b.is_empty():
			# Fio nasce no couro. A franja que cai na testa é fio comprido: pintada na pele, virava um remendo.
			var y := 8.45 - 2.5 * float(i / (W / 2)) / (H / 2)
			var side := absf(float(i % (W / 2)) / (W / 2) - 0.5)
			px[i * 3 + 1] = int(b[i] * maxf(smoothstep(7.78, 7.90, y), smoothstep(0.16, 0.20, side)))
	var out := Image.create_from_data(W / 2, H / 2, false, Image.FORMAT_RGB8, px)
	out.generate_mipmaps()
	return out
