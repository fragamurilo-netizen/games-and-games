extends RefCounted
## Retrato de mídia esportiva. Cada parte usa o seu próprio sistema local de
## coordenadas. O rosto resulta do genoma, não de uma escolha entre 36 fotos.
## Os dados de cada atleta são calculados só quando entra na fila de Portraits.

const SHADER := preload("res://assets/portrait/studio/composite.gdshader")
const TORSO := "res://assets/portrait/poses/athletic.png"
# Duas pranchas por sexo, uma de anatomia comum com níveis de detalhe.
static func texture_bytes(sets: int) -> int:
	return 0 if sets <= 0 else 1254 * 1254 * 4 * (2 * sets) + ceili(1254 * 1254 * 16.0 / 3.0)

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

# Meia largura em pixels na base do maxilar. Tranças e mechas que
# passam à frente do pescoço não entram na medida.
const NECK_HALF := [
	89, 92, 88, 103, 94, 94, 105, 109, 102,
	82, 99, 93, 104, 97, 97, 92, 103, 99,
	83, 77, 80, 82, 80, 79, 83, 84, 80,
	80, 79, 80, 85, 81, 81, 80, 79, 81,
]

# Medidas no centro da garganta, 22 a 42 px abaixo da ponta do
# queixo. A pele do ombro usa o mesmo balanço de branco da garganta.
const THROAT := [
	"936e5e","8f6852","42281d","986952","845943","af877e","8b6a5f","5e3c29","97725a",
	"a27d6d","9f7860","4f3125","8a5f49","926955","9a735d","996e59","9a7566","9c735f",
	"8f6e59","936f55","4f3220","916a50","886349","9f7d70","a27a68","815a41","805d45",
	"8b6a52","967053","4d3325","886148","9b7864","946e53","946f56","947566","89654d",
]
# Tranças que passam sobre o trapézio. Início à esquerda e à direita,
# distância ao eixo na base da ficha e meia largura do feixe.
const BRAIDS := {
	24: Vector4(105, 106, 122, 13),
	26: Vector4(106, 104, 126, 19),
	30: Vector4(110, 105, 121, 16),
	34: Vector4(104, 103, 121, 15),
}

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
	var cut: Dictionary = PortraitView.STYLE_P[style]
	if style in [FaceGen.H_BALD, FaceGen.H_BUZZ, 133] or cut.get("tx", "") == "dots":
		return SHAVED
	if cut.get("tx") in ["braid", "braid_zig", "locs"] or cut.get("bk") in ["braids", "dreads"]:
		return BRAIDED
	if cut.get("tx") in ["curl", "coil"]:
		return CURLY
	if float(f.hair.v) > 0.48:
		return FAIR
	return SHORT if cut.get("fd", 0) > 0 or cut.get("tp", 0.0) < 0.1 else BRUSHED


# Cobertura dos pelos em cada recorte, na ordem das duas pranchas masculinas.
# Mesmo vocabulário da pesagem e do octógono. O bigode isolado não substitui
# um rosto raspado, e as barbas cerradas preservam o volume na mandíbula.
const GROOM := [HairShape.BD_NONE, HairShape.BD_NONE, HairShape.BD_MUSTACHE,
	HairShape.BD_STUBBLE, HairShape.BD_NONE, HairShape.BD_MEDIUM,
	HairShape.BD_LONG, HairShape.BD_GOATEE, HairShape.BD_GOATEE,
	HairShape.BD_NONE, HairShape.BD_LONG, HairShape.BD_MEDIUM,
	HairShape.BD_NONE, HairShape.BD_MUSTACHE, HairShape.BD_STUBBLE,
	HairShape.BD_NONE, HairShape.BD_SHORT, HairShape.BD_GOATEE]


static func _beard_cost(target: int, crop: int) -> float:
	if target == crop:
		return 0.0
	if target <= HairShape.BD_STUBBLE:
		return 1.37 if crop <= HairShape.BD_STUBBLE else 12.0
	if target >= HairShape.BD_SHORT:
		if crop < HairShape.BD_SHORT:
			return 12.0
		# Uma barba média escura mantém mais volume numa foto de barba
		# longa do que ao baixar para o recorte rente à mandíbula.
		return 5.2 * (target - crop) if target > crop else 1.8 * (crop - target)
	if crop in [HairShape.BD_GOATEE, HairShape.BD_MUSTACHE]:
		return 3.6
	return 12.0


## Cada região tem um sorteio independente. Pele e pelos aproximam o
## contorno. Olhos e nariz continuam os mesmos ao trocar corte ou barba.
static func _parts(person: int, f: Dictionary) -> Vector4i:
	var fem := bool(f.fem)
	var start := COUNT if fem else 0
	var family := _hair(f)
	var beard := HairShape.beard_profile(int(f.beard)) if not fem else HairShape.BD_NONE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "estudio"])
	var first := start
	var best := INF
	for i in range(start, start + COUNT):
		var r: Array = LANDMARKS[i]
		var score := rng.randf() * 3.7 + absf(float(r[SKIN]) - f.skin_i) * 0.59
		if not fem:
			score += _beard_cost(beard, GROOM[i])
			if i in [5, 6] and float(f.beard_col.v) < 0.36:
				score += 4.1
		if r[HAIR] == FAIR and float(f.hair.v) < 0.34:
			score += 0.83
		if r[HAIR] == family:
			score -= 0.67
		if i in [13, 14, 19, 31, 32] and family == SHAVED:
			score += 12.0 # Franja cobre as sobrancelhas.
		if family == SHAVED and fem and i not in [18, 20, 28]:
			score += 10.0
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


## A trança de boxeadora tem cabelo liso na base. Ler só a textura
## descartava o penteado da testa e os dois feixes que saem da nuca.
static func _plaits(f: Dictionary) -> int:
	if not f.fem:
		return 0
	var cut: Dictionary = PortraitView.STYLE_P[int(f.style)]
	if cut.get("fr") == "dutch":
		return 1
	if cut.get("fr") == "braid_locks" or cut.get("bk") in ["braids", "dreads"]:
		return 2
	return 0


## Encaixe na testa. Manter o corte inteiro quando uma franja cobre as
## sobrancelhas ou tranças e cachos descem até os ombros.
static func _scalp(person: int, first: int, f: Dictionary) -> int:
	const JOINED := [2, 5, 6, 9, 10, 11, 13, 14, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34]
	var family := _hair(f)
	var plaits := _plaits(f)
	if plaits > 0:
		if float(f.hair.v) > 0.49:
			return 24 if plaits == 1 else 34
		return 30 if plaits == 1 else (20 if f.skin_i >= 6.5 else 26)
	# O corte da ficha prevalece sobre os pelos da base do rosto.
	# As quatro calotas sem cabelo estão nas duas pranchas masculinas.
	if family == SHAVED:
		if f.style != FaceGen.H_BALD and f.style != 133:
			return 8
		if LANDMARKS[first][HAIR] == SHAVED:
			return first
		return 2 if f.skin_i >= 5.5 else (6 if f.skin_i < 2.5 else 16)
	# Um topo raspado aceita cabelo curto com degradê. No sentido
	# inverso sobrariam mechas soltas nas laterais da cabeça.
	if first in JOINED and LANDMARKS[first][HAIR] != SHAVED and (f.fem or first in [13, 14] or LANDMARKS[first][HAIR] == family):
		return first
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corte"])
	var start := COUNT if bool(f.fem) else 0
	var face: Array = LANDMARKS[first]
	if not f.fem and family == BRAIDED:
		return 11
	var choice := first if face[HAIR] != SHAVED else 0
	var best := INF
	for i in range(start, start + COUNT):
		var r: Array = LANDMARKS[i]
		if i in JOINED or r[HAIR] == SHAVED:
			continue
		var delta := absf(float(r[SKIN]) - f.skin_i)
		if delta > 3.9 or absf(float(face[SKIN]) - r[SKIN]) > 3.0:
			continue
		var width := absi(r[TEMPLE_L] + r[TEMPLE_R] - face[TEMPLE_L] - face[TEMPLE_R])
		var score := rng.randf() * 3.1 + delta * 0.3 + width * 0.018
		if r[HAIR] == family:
			score -= 3.2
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


## Quatro índices de seis bits no save. Um pacote antigo ou um dado
## externo fora das pranchas válidas usa o sorteio original.
static func stored_parts(look: Dictionary, fem: bool) -> Vector4i:
	var code := int(look.get("studio_cast",-1))
	var p := Vector4i(code&63,(code>>6)&63,(code>>12)&63,(code>>18)&63)
	var start := COUNT if fem else 0
	for i in 4:
		if p[i] < start or p[i] >= start+COUNT:
			return Vector4i(-1,-1,-1,-1)
	return p


# Cada medida é contínua. As caudas se aproximam de ±1 suavemente
# para não produzir um grupo de pessoas no mesmo limite artificial.
static func _scale(value: float, pivot: float, spread: float) -> float:
	return tanh((value - pivot) / spread)


## Medidas individuais da ficha, em coordenadas do retrato. A distância
## entre os olhos, a raiz do nariz e a altura dos lábios têm pontos de
## apoio separados. Não há tabela de rostos por país ou etnia.
static func _anatomy(f: Dictionary, dna: Dictionary, chin: float) -> Dictionary:
	var orbital := _scale(f.orbital_set, 0.0, 0.033)
	var eye_y := 0.377 + 0.013 * _scale(f.eye_y, -0.02, 0.037) + 0.006 * orbital
	var nasal := _scale(f.nose_len, 0.297, 0.037)
	var nose_y := 0.506 + 0.012 * float(dna.bridge) + 0.015 * nasal + 0.26 * (eye_y - 0.377)
	nose_y = clampf(nose_y, eye_y + 0.106, eye_y + 0.156)
	var philtrum := _scale(float(f.mouth_y) - float(f.nose_len), 0.271, 0.043)
	var lip_y := nose_y + 0.091 + 0.009 * float(dna.chin) + 0.013 * philtrum - 0.005 * nasal
	lip_y = clampf(lip_y, maxf(0.565, nose_y + 0.074), minf(0.634, nose_y + 0.111))
	chin += 0.24 * (lip_y - 0.596) + 0.009 * _scale(f.get("chin_len", 0.0), 0.0, 0.069)
	chin = clampf(chin, maxf(lip_y + 0.118, 0.711), 0.804)
	return {
		"landmarks": Vector4(eye_y, nose_y, lip_y, chin),
		"socket": Vector4(_scale(f.eye_w, 0.252, 0.041), _scale(f.eye_h, 0.109, 0.032),
			_scale(f.eye_dx, 0.438, 0.052), _scale(f.eye_tilt, 0.012, 0.050)),
		"canthus": Vector4(f.orbital_axis, f.lid_bias, _scale(f.deep, 1.0, 0.39), f.brow_lift),
		"arches": Vector4(_scale(f.brow_arch, 0.027, 0.025), _scale(f.brow_t, 0.066, 0.022),
			_scale(f.brow_gap, 0.19, 0.037), _scale(f.brow_tilt, 0.006, 0.035)),
		"septum": Vector4(_scale(f.bridge_w, 0.071, 0.022), _scale(f.nose_w, 1.0, 0.302),
			_scale(f.nose_tip, 1.0, 0.281), f.alar_slope),
		"nasal_root": Vector4(f.nose_root, _scale(f.bridge, 0.97, 0.38),
			_scale(f.maxilla_span, 1.0, 0.141), _scale(f.maxilla_depth, 0.051, 0.031)),
		"vermilion": Vector4(_scale(f.mouth_w, 0.319, 0.072), _scale(f.lip_u, 0.044, 0.021),
			_scale(f.lip_l, 0.065, 0.026), _scale(f.lip_bow_span, 0.135, 0.027)),
		"lip_form": Vector4(f.lip_rest, _scale(f.lip_roll, 1.0, 0.186), _scale(f.bow, 0.6, 0.37), f.dimple),
		"mandible": Vector4(_scale(f.jaw, 0.792, 0.137), _scale(f.jaw_v, 0.555, 0.142),
			_scale(f.chin_span, 1.0, 0.166), _scale(f.chin_sq, 1.64, 0.49)),
		"jaw_plane": Vector4(f.jaw_shift, f.jaw_plane, _scale(f.chin_advance, 0.0, 0.051), float(f.chin_cleft)),
		"temples": Vector4(_scale(float(f.fw) / maxf(0.16, f.fh), 0.73, 0.082), f.temple_bias,
			_scale(f.ear, 1.0, 0.163), _scale(f.ear_out, 0.31, 0.38)),
		"cheekbone": Vector4(_scale(f.malar_height, 0.171, 0.024), _scale(f.malar_width, 1.0, 0.078),
			f.malar_tilt, _scale(f.malar_angle, 0.19, 0.125)),
	}


## Só números e cores. Executado no mesmo trabalhador da montagem clássica.
static func recipe(spec: Dictionary, current: Dictionary = {}) -> Dictionary:
	var look: Dictionary = spec.look
	var person := int(look.get("semente", spec.seed))
	var age := int(spec.age)
	# A escolha de fontes é fixa na idade adulta. O envelhecimento muda
	# pele e fios sem sortear uma mandíbula nova no aniversário.
	var f := current if age == 28 and not current.is_empty() else FaceGen.features(person, int(spec.eth), 28, look)
	var dna: Dictionary = f.dna
	var parts := stored_parts(look,bool(f.fem))
	if parts.x < 0:
		parts = _parts(person, f)
	var r: Array = LANDMARKS[parts.x]
	# Atualizar corte, cor dos fios e calvície na idade da ficha sem
	# substituir o contorno, os olhos ou o nariz ao fazer aniversário.
	var grooming := current if not current.is_empty() else (f if age == 28 else FaceGen.features(person, int(spec.eth), age, look))
	var cap_id := _scalp(person, parts.x, grooming)
	var cap: Array = LANDMARKS[cap_id]
	var style: Dictionary = PortraitView.STYLE_P[int(grooming.style)]
	var plaits := _plaits(grooming)
	# O recorte 20 mostra as raízes da trança nagô. O feixe abaixo da
	# orelha tem um mapa próprio e continua sobre o uniforme do atleta.
	var tail_id := 26 if cap_id == 20 and plaits > 0 else cap_id
	var tail: Array = LANDMARKS[tail_id]
	var braid: Vector4 = BRAIDS.get(tail_id, Vector4.ZERO)
	var streak := _rgb(Color(style.get("tone", "#000000"))) if style.has("twine") else Vector3.ZERO
	var lip_color := _rgb(grooming.get("lip_tint", Color.BLACK))
	var length := clampf(float(style.get("tl", style.get("lk", 0.92))), 0.71, 1.38)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "luz"])
	var mature := clampf((age - 30.0) / 22.0, 0.0, 1.0)
	# A altura do terço inferior acompanha o crânio. Barba e queixo não
	# alongam o pescoço. Os limites deixam espaço para ambos na foto.
	var chin := 0.749 + 0.021 * float(dna.length) + 0.013 * float(dna.chin) + 0.006 * mature
	if r[BEARD] == 2:
		chin += 0.027
	chin = clampf(chin, 0.716, 0.797)
	var fem := bool(f.fem)
	var trap := clampf(float(f.get("trap", 0.0)), 0.0, 1.0)
	# O peso altera tecidos moles e a inserção dos trapézios, mantendo
	# o crânio e as partes da face. A escala delas vai de palha a pena.
	var kg := float(look.get("body_kg", 60.0 if fem else 79.0))
	var by_mass := inverse_lerp(51.0, 73.0, kg) if fem else inverse_lerp(60.0, 117.0, kg)
	var division := clampf(float(look.get("wt", by_mass)), 0.0, 1.0)
	var mass := lerpf(division, clampf(by_mass, 0.0, 1.0), 0.29) if look.has("body_kg") else division
	var muscle := clampf(float(f.get("muscle", 0.55)) + 0.12 * dna.delts, 0.0, 1.0)
	var half_neck: float = (0.168 if fem else 0.207) * (1.0 + 0.038 * dna.neck + 0.066 * dna.neck_width
		+ 0.038 * dna.width + 0.034 * trap + (mass - 0.44) * (0.116 if fem else 0.174))
	var stretch := clampf(half_neck * 418.0 / float(NECK_HALF[parts.x]), 0.73, 1.105)
	var neck_profile := Vector4(stretch, stretch * NECK_HALF[parts.x] / 418.0, float(fem), trap)
	var recovery: Vector3i = spec.get("recovery", Vector3i.ZERO)
	# Pigmento de FaceGen convertido à exposição e ao balanço de branco do estúdio.
	var skin := _rgb(PortraitView.exposed_skin(grooming.skin))
	skin = skin * Vector3(0.969, 0.944, 0.947) + Vector3(0.024, 0.021, 0.016)
	skin = skin.lerp(_rgb(Color(r[CHEEK])), 0.067)
	# Os extremos da escala recebem o mesmo preenchimento neutro.
	skin = skin.lerp(Vector3(0.808, 0.612, 0.554), 0.503 * smoothstep(0.821, 0.928, skin.x))
	skin += Vector3(0.044, 0.032, 0.027) * (1.0 - smoothstep(0.315, 0.509, skin.x))
	# A forma do crânio é estável. Tecidos moles respondem ao porte
	# e à maturidade. Os pontos individuais não mudam entre as poses.
	var tissue := Vector4(
		clampf(float(f.get("masseter", 0.74)) - 0.74, -0.39, 0.51),
		clampf(float(f.get("buccal", 0.9)) - 0.90, -0.5, 0.63),
		clampf(float(f.get("cheek_pad", 0.78)) - 0.78, -0.4, 0.72),
		float(f.get("cheek_drop", 0.0)) + mature * 0.029)
	var mole: Vector2 = f.get("mole_pos", Vector2.ZERO)
	var complexion := Vector4(float(hash([person, "pele"]) % 3979) / 3979.0, float(bool(f.get("freckles", false))),
		mole.x * 0.267, 0.437 + 0.196 * mole.y if f.get("mole", false) else -1.0)
	var frame := Vector4(float(f.get("waist", 0.5)), float(f.get("hips", 0.5)),
		float(f.get("bust", 0.5)), float(f.get("chest_hair", 0.0)))
	var crop := 0 if fem else int(GROOM[parts.x])
	var beard := _rgb(grooming.beard_col)
	var follicle := HairShape.growth(int(grooming.get("hair_seed", person)))
	var morphology := _anatomy(f, dna, chin)
	var warmth := (complexion.x - 0.5) * 0.042
	skin += Vector3(warmth, -0.27 * warmth, -0.43 * warmth)
	# Saturação, subtom e reflexão de luz são independentes da forma.
	var hues := HairShape.growth(hash([person, "subtom"]))
	var luma := skin.dot(Vector3(0.299, 0.587, 0.114))
	skin = Vector3.ONE * luma + (skin - Vector3.ONE * luma) * (1.0 + 0.091 * hues.x)
	skin += Vector3(-0.004, 0.005, -0.008) * hues.y
	# O balanço do iluminador não deve somar amarelo ao subtom da
	# ficha. Suavizar o excesso de verde conservando a luminância.
	var yellow := smoothstep(0.065, 0.162, skin.y - skin.z) * (1.0 - smoothstep(0.088, 0.188, skin.x - skin.y))
	skin += Vector3(0.043, -0.033, 0.057) * yellow
	var brow_tone := _rgb(grooming.brow_col)
	var params := {
		"base": _patch(parts.x, EYE_Y),
		"crown": _patch(cap_id, EYE_Y),
		"shaved": _hair(grooming) == SHAVED,
		"clear_fringe": parts.x != cap_id and parts.x in [13, 14, 19, 31, 32],
		"helix": float({3: 0.416, 4: 0.404, 5: 0.405, 6: 0.394, 7: 0.428, 10: 0.412, 14: 0.401}.get(parts.x, 0.374)),
		"expression": Vector4(grooming.smile, grooming.smirk, grooming.squint, grooming.brow_raise - grooming.brow_in),
		"roots": follicle, "beard": Vector4(beard.x, beard.y, beard.z, crop),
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
		"skin_optics": Vector4(grooming.skin_gloss, grooming.skin_flush, grooming.skin_roughness, grooming.skin_transmission),
		"hues": hues, "brow_tone": Vector4(brow_tone.x, brow_tone.y, brow_tone.z, grooming.brow_dens),
		"neck_profile": neck_profile, "tissue": tissue, "complexion": complexion, "frame": frame,
		"physique": Vector4(mass, muscle, dna.cuts, float(f.get("body_fat", 0.16))),
		"garment": _rgb(spec.get("gear", Color("16161a"))),
		"trim": _rgb(spec.get("trim", Color("b52735"))),
		"surface": Vector4(dna.density, dna.volume, dna.growth, rng.randf()),
		"throat_color": _rgb(Color(THROAT[parts.x])),
		"braids": braid,
		"plait_root": Vector4(tail[CX], tail[CHIN], tail[BOTTOM] - 2, (tail_id % COUNT) / 9),
		"plait_trim": Vector4(streak.x, streak.y, streak.z, length),
		"lip_color": Vector4(lip_color.x, lip_color.y, lip_color.z, grooming.get("lip_tint_k", 0.0)),
		"collar_lift": float({3: 0.021, 6: 0.069, 7: 0.03, 12: 0.015}.get(parts.x, 0.0)),
		"sculpt": Vector4(dna.brow, dna.brow_gap, dna.orbit, float(f.get("cheekbone",0.0))),
		"skull": Vector4(dna.width, dna.jaw, dna.cheek, dna.ears),
		"gaze": Vector4(dna.eyes, dna.lid, dna.spacing, dna.slant),
		"features": Vector4(dna.nose, dna.tip, dna.mouth, dna.lips),
		"build": Vector4(dna.neck, dna.shoulders, dna.slope, dna.asym),
		"light": Vector4(rng.randf_range(-0.16, 0.16), rng.randf_range(0.83, 1.24), mature, clampf(float(f.gray) + 0.4 * mature, 0, 1)),
		"pigment": skin, "iris": _rgb(f.eye), "hair": _rgb(grooming.hair),
		"healing": Vector3(recovery),
	}
	params.merge(morphology)
	return params


static func load_pages(fem: bool) -> Array:
	var pair: Array = PAGES[1 if fem else 0]
	return [load(pair[0]), load(pair[1]), load(TORSO)]


static func draw_at(px: int, params: Dictionary, pages: Array) -> ColorRect:
	var view := ColorRect.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"sheet_a", pages[0])
	m.set_shader_parameter(&"sheet_b", pages[1])
	m.set_shader_parameter(&"torso_map", pages[2])
	# Na rara combinação com corte raspado feminino, reutilizar apenas
	# a testa acima das sobrancelhas. As demais regiões continuam femininas.
	if params.shaved and params.neck_profile.z > 0.5:
		m.set_shader_parameter(&"shaved_map", load(PAGES[0][int(params.crown.w)]))
	# Integra a área de cada pixel antes de formar o cache pequeno.
	var shrink := 418.0 / maxf(1.0, px)
	m.set_shader_parameter(&"sample_radius", 0.27 * sqrt(maxf(0.0, shrink * shrink - 1.0)))
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	view.material = m
	return view
