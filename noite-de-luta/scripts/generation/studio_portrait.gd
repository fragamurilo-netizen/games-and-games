extends RefCounted
## Retrato de mídia esportiva. Cada parte usa o seu próprio sistema local de
## coordenadas. O rosto resulta do genoma, não de uma escolha entre 36 fotos.
## Os dados de cada atleta são calculados só quando entra na fila de Portraits.

const SHADER := preload("res://assets/portrait/studio/composite.gdshader")
const PAGES := [
	["res://assets/portrait/studio/m1.png", "res://assets/portrait/studio/m2.png"],
	["res://assets/portrait/studio/w1.png", "res://assets/portrait/studio/w2.png"],
]
const COUNT := 18
# Centro dos olhos x/y, meia distância interpupilar, alturas do nariz,
# boca e queixo, pigmentação, barba, cabelo, linha do cabelo, cor média
# das bochechas, topo e base do recorte e as duas larguras da testa
# 47 pixels acima das pupilas. Tudo em pixels na prancha de origem.
const LANDMARKS := [
	# Atletas masculinos
	[206, 161, 43, 220, 255, 324, 2, 0, 2, 68, "c89481", 5, 415, 109, 104],
	[628, 170, 41, 225, 260, 327, 3, 0, 1, 84, "d09c89", 5, 415, 123, 116],
	[1047, 155, 44, 211, 251, 322, 8, 1, 0, 0, "825b50", 16, 415, 101, 97],
	[208, 577, 44, 626, 667, 746, 4, 1, 3, 488, "c78d77", 421, 832, 123, 120],
	[630, 580, 44, 631, 667, 739, 5, 0, 3, 511, "c58d74", 422, 831, 129, 119],
	[1046, 578, 43, 632, 668, 746, 1, 2, 5, 492, "d29d8a", 422, 831, 119, 114],
	[210, 993, 45, 1049, 1087, 1195, 1, 2, 0, 0, "d29e94", 843, 1252, 115, 110],
	[623, 999, 46, 1049, 1091, 1184, 7, 1, 3, 902, "976758", 835, 1252, 128, 127],
	[1047, 993, 46, 1056, 1094, 1175, 3, 1, 1, 902, "cfa08e", 839, 1252, 125, 117],
	[217, 156, 40, 211, 247, 310, 1, 0, 5, 69, "cb978c", 9, 414, 98, 89],
	[630, 133, 41, 179, 217, 331, 3, 2, 0, 0, "cf9886", 19, 414, 96, 85],
	[1044, 150, 43, 199, 239, 322, 8, 2, 4, 50, "906050", 7, 414, 109, 102],
	[213, 578, 39, 630, 668, 747, 5, 0, 3, 490, "c38c79", 428, 832, 116, 110],
	[634, 587, 44, 641, 677, 746, 2, 1, 2, 519, "cb9a8e", 420, 832, 134, 127],
	[1054, 584, 42, 641, 677, 753, 3, 1, 1, 536, "d19f91", 422, 832, 124, 107],
	[221, 997, 44, 1051, 1091, 1166, 4, 0, 3, 900, "d29d8c", 848, 1253, 112, 108],
	[634, 987, 43, 1038, 1073, 1158, 2, 2, 0, 0, "cd9b8f", 852, 1253, 114, 98],
	[1049, 993, 43, 1044, 1077, 1168, 4, 1, 3, 902, "cf998a", 847, 1253, 115, 111],
	# Atletas femininas
	[214, 177, 42, 236, 270, 327, 2, 0, 2, 78, "c89580", 3, 408, 103, 104],
	[634, 175, 42, 237, 272, 329, 3, 0, 1, 127, "ca9a83", 10, 408, 111, 105],
	[1044, 174, 43, 228, 269, 326, 8, 0, 4, 77, "9a6b5b", 12, 408, 112, 105],
	[209, 594, 41, 645, 683, 743, 4, 0, 3, 505, "bd866d", 417, 826, 113, 108],
	[631, 593, 43, 650, 684, 741, 5, 0, 2, 507, "c6917a", 427, 826, 114, 112],
	[1047, 584, 41, 641, 677, 740, 1, 0, 5, 484, "d0a390", 418, 826, 109, 109],
	[217, 992, 42, 1046, 1081, 1150, 2, 0, 5, 900, "cc978b", 844, 1251, 116, 117],
	[629, 1014, 44, 1062, 1099, 1160, 6, 0, 3, 914, "be876b", 835, 1251, 153, 149],
	[1048, 992, 43, 1057, 1096, 1150, 3, 0, 4, 899, "d2a394", 844, 1250, 121, 115],
	[212, 161, 42, 221, 255, 316, 1, 0, 5, 63, "c48f76", 4, 414, 103, 100],
	[627, 167, 42, 225, 257, 317, 3, 0, 2, 71, "c4947e", 2, 413, 110, 107],
	[1049, 172, 42, 220, 259, 323, 8, 0, 3, 72, "986b5f", 1, 412, 132, 133],
	[222, 579, 41, 636, 670, 734, 5, 0, 4, 484, "bc8874", 429, 831, 117, 111],
	[631, 583, 43, 639, 673, 733, 2, 0, 1, 518, "cca090", 420, 831, 118, 116],
	[1045, 577, 42, 635, 671, 733, 3, 0, 1, 529, "c79a88", 424, 830, 131, 135],
	[218, 1011, 42, 1068, 1103, 1166, 4, 0, 3, 915, "c5937c", 845, 1252, 117, 126],
	[632, 1008, 42, 1064, 1100, 1155, 1, 0, 5, 914, "c6998a", 845, 1253, 114, 109],
	[1048, 1001, 41, 1056, 1092, 1156, 4, 0, 2, 915, "c49581", 841, 1252, 110, 109],
]

enum { CX, EYE_Y, IPD, NOSE, MOUTH, CHIN, SKIN, BEARD, HAIR, HAIRLINE, CHEEK, TOP, BOTTOM, TEMPLE_L, TEMPLE_R }
enum { SHAVED, SHORT, BRUSHED, CURLY, BRAIDED, FAIR }


## O desenho sob medida continua disponível para quem modelou o rosto,
## aplicou uma referência ou tem um estudo de aparência do elenco real.
static func eligible(f: Fighter, look: Dictionary, real: bool) -> bool:
	if real or look.get("drawn_portrait", 0) == 1 or look.has("geo") or look.has("scan") or look.has("scanb") or look.has("scanh"):
		return false
	if not look.has("ed"):
		return true
	if f.look0.is_empty() or f.look0.has("ed"):
		return false
	# Não trocar de identidade quando só se editou a roupa ou o corpo.
	for key in ["hs", "hc", "bd", "sk", "ey", "gr", "bt", "er", "sc", "marks", "fx", "dna", "semente",
			"base_visual", "hair_taper", "hair_tint", "beard_edge", "beard_silver", "stubble_tone",
			"cauliflower", "fm", "deviation", "fs", "es", "ns", "mt", "cn", "ex", "bw", "lp", "sd", "mk",
			"freckle", "het", "portrait_turn", "portrait_pitch", "portrait_roll", "drawn_portrait"]:
		if look.get(key) != f.look0.get(key):
			return false
	# As medidas contínuas são lidas do genoma pelo próprio estúdio.
	# Só opções exclusivas do desenho pedem a troca de renderizador.
	for axis: String in ["density", "volume", "growth", "brow", "brow_gap", "orbit"]:
		if look.get("an_" + axis) != f.look0.get("an_" + axis):
			return false
	return true


static func _hair(f: Dictionary) -> int:
	var style := int(f.style)
	if style in [FaceGen.H_BALD, FaceGen.H_BUZZ]:
		return SHAVED
	var cut: Dictionary = PortraitView.STYLE_P[style]
	if cut.get("tx") in ["braid", "braid_zig", "locs"] or cut.get("bk") in ["braids", "dreads"]:
		return BRAIDED
	if cut.get("tx") in ["curl", "coil"]:
		return CURLY
	if float(f.hair.v) > 0.48:
		return FAIR
	return SHORT if cut.get("fd", 0) > 0 or cut.get("tp", 0.0) < 0.1 else BRUSHED


## Cada região tem um sorteio independente. Pele e pelos aproximam o
## contorno. Olhos e nariz continuam os mesmos ao trocar corte ou barba.
static func _parts(person: int, f: Dictionary) -> Vector4i:
	var fem := bool(f.fem)
	var start := COUNT if fem else 0
	var family := _hair(f)
	var beard := 0
	if not fem and int(f.beard) > 0:
		var b := FaceGen.beard_parts(f)
		beard = 2 if float(b.get("jw", 0)) > 0.6 and float(b.get("op", 0)) > 0.68 else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "estudio"])
	var first := start
	var best := INF
	for i in range(start, start + COUNT):
		var r: Array = LANDMARKS[i]
		var score := rng.randf() * 3.7 + absf(float(r[SKIN]) - f.skin_i) * 0.59
		score += absi(r[BEARD] - beard) * 1.85
		if r[HAIR] == FAIR and float(f.hair.v) < 0.34:
			score += 0.83
		if r[HAIR] == family:
			score -= 0.67
		if (r[HAIR] == SHAVED) != (family == SHAVED):
			score += 1.13
		if score < best:
			best = score
			first = i
	var eye := _donor(start, f.skin_i, rng)
	var nose := _donor(start, f.skin_i, rng)
	var lips := _donor(start, f.skin_i, rng)
	if not fem:
		# O bigode precisa permanecer contínuo sobre os cantos da boca.
		lips = first if LANDMARKS[first][BEARD] > 0 else [0, 1, 4, 9, 12, 15][lips % 6]
	return Vector4i(first, eye, nose, lips)


## A luz de cílios e nariz tem grande contraste. Misturar fontes de
## exposição próxima evita saturar o brilho mesmo nos extremos da paleta.
static func _donor(start: int, shade: float, rng: RandomNumberGenerator) -> int:
	var index := start
	for i in 12:
		index = start + rng.randi_range(0, COUNT - 1)
		if absf(float(LANDMARKS[index][SKIN]) - clampf(shade, 1.0, 8.0)) < 3.4:
			break
	return index


## Encaixe na testa. Manter o corte inteiro quando uma franja cobre as
## sobrancelhas ou tranças e cachos descem até os ombros.
static func _scalp(person: int, first: int, f: Dictionary) -> int:
	const JOINED := [2, 5, 6, 9, 10, 11, 13, 14, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34]
	var family := _hair(f)
	# Um topo raspado aceita cabelo curto com degradê. No sentido
	# inverso sobrariam mechas soltas nas laterais da cabeça.
	if first in JOINED and (LANDMARKS[first][HAIR] != SHAVED or family == SHAVED):
		return first
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corte"])
	var start := COUNT if bool(f.fem) else 0
	var face: Array = LANDMARKS[first]
	var choice := first
	var best := INF
	for i in range(start, start + COUNT):
		var r: Array = LANDMARKS[i]
		if i in JOINED:
			continue
		var delta := absf(float(r[SKIN]) - f.skin_i)
		if delta > 3.9 or absf(float(face[SKIN]) - r[SKIN]) > 3.0:
			continue
		var width := absi(r[TEMPLE_L] + r[TEMPLE_R] - face[TEMPLE_L] - face[TEMPLE_R])
		var score := rng.randf() * 3.1 + delta * 0.3 + width * 0.018
		if r[HAIR] == family:
			score -= 1.1
		elif r[HAIR] == FAIR:
			score += 1.0
		if score < best:
			best = score
			choice = i
	return choice


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _patch(index: int, axis: int) -> Vector4:
	var r: Array = LANDMARKS[index]
	return Vector4(r[CX], r[axis], r[IPD], (index % COUNT) / 9)


## Só números e cores. Executado no mesmo trabalhador da montagem clássica.
static func recipe(spec: Dictionary) -> Dictionary:
	var look: Dictionary = spec.look
	var person := int(look.get("semente", spec.seed))
	var age := int(spec.age)
	# A escolha de fontes é fixa na idade adulta. O envelhecimento muda
	# pele e fios sem sortear uma mandíbula nova no aniversário.
	var f := FaceGen.features(person, int(spec.eth), 28, look)
	var dna: Dictionary = f.dna
	var parts := _parts(person, f)
	var r: Array = LANDMARKS[parts.x]
	var cap_id := _scalp(person, parts.x, f)
	var cap: Array = LANDMARKS[cap_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "luz"])
	var mature := clampf((age - 30.0) / 22.0, 0.0, 1.0)
	var chin := 0.72 + 0.022 * float(dna.length) + 0.014 * float(dna.chin) + 0.009 * mature
	if r[BEARD] == 2:
		chin += 0.032
	var recovery: Vector3i = spec.get("recovery", Vector3i.ZERO)
	# Pigmento de FaceGen convertido à exposição e ao balanço de branco do estúdio.
	var skin := _rgb(f.skin) * Vector3(0.81, 0.8, 0.83) + Vector3(0.105, 0.067, 0.064)
	skin = skin.lerp(_rgb(Color(r[CHEEK])), 0.23)
	return {
		"base": _patch(parts.x, EYE_Y),
		"crown": _patch(cap_id, EYE_Y),
		"hair_cut": Vector4(cap[TOP], cap[HAIRLINE], float(cap[TEMPLE_L]) / r[TEMPLE_L], float(cap[TEMPLE_R]) / r[TEMPLE_R]),
		"tint_hair": _rgb(Color(cap[CHEEK])),
		"orbit": _patch(parts.y, EYE_Y),
		"alar": _patch(parts.z, NOSE),
		"lips": _patch(parts.w, MOUTH),
		"tint_base": _rgb(Color(r[CHEEK])),
		"tint_eyes": _rgb(Color(LANDMARKS[parts.y][CHEEK])),
		"tint_nose": _rgb(Color(LANDMARKS[parts.z][CHEEK])),
		"tint_lips": _rgb(Color(LANDMARKS[parts.w][CHEEK])),
		"bounds": Vector4(r[TOP], r[BOTTOM] - 1, (parts.x % 3) * 418 + 7, (parts.x % 3 + 1) * 418 - 7),
		"profile": Vector3(r[NOSE], r[MOUTH], r[CHIN]),
		"landmarks": Vector4(0.37, 0.493 + 0.014 * dna.bridge, 0.58 + 0.014 * dna.chin + 0.008 * dna.bridge, chin),
		"skull": Vector4(dna.width, dna.jaw, dna.cheek, dna.ears),
		"gaze": Vector4(dna.eyes, dna.lid, dna.spacing, dna.slant),
		"features": Vector4(dna.nose, dna.tip, dna.mouth, dna.lips),
		"build": Vector4(dna.neck, dna.shoulders, dna.slope, dna.asym),
		"light": Vector4(rng.randf_range(-0.16, 0.16), rng.randf_range(0.83, 1.24), mature, clampf(float(f.gray) + 0.4 * mature, 0, 1)),
		"pigment": skin, "iris": _rgb(f.eye), "hair": _rgb(f.hair),
		"healing": Vector3(recovery),
	}


static func load_pages(fem: bool) -> Array:
	var pair: Array = PAGES[1 if fem else 0]
	return [load(pair[0]), load(pair[1])]


static func draw_at(px: int, params: Dictionary, pages: Array) -> ColorRect:
	var view := ColorRect.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"sheet_a", pages[0])
	m.set_shader_parameter(&"sheet_b", pages[1])
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	view.material = m
	return view
