extends RefCounted
## Retrato realista. Desde a 3.86 o rosto é uma malha com textura de foto: a
## pele, os olhos, o nariz e a boca podem vir de pessoas de referência
## diferentes (FaceBank) e se encaixam na mesma cabeça média; cabelo e barba são
## camadas próprias. O genoma da ficha move os pontos da malha, e o corpo vem
## de um banco de corpos comuns (BodyBank), não de um molde só.
## Os dados de cada atleta são calculados só quando entra na fila de Portraits.

const Bank := preload("res://scripts/generation/face_bank.gd")
const Bodies := preload("res://scripts/generation/body_bank.gd")
const Head := preload("res://scripts/ui/components/studio_head.gd")
const Dna := preload("res://scripts/generation/face_dna.gd")
const Motion := preload("res://scripts/generation/face_motion.gd")
# Escala em relação às medidas da cabeça e margem superior no quadrado.
# O estúdio usa a transformação inversa para compor com o corpo inteiro.
const FRAMING := Bodies.FRAMING
# Pessoas que já existiam nas pranchas antigas. O número delas é permanente:
# carreiras salvas continuam a apontar para o mesmo rosto.
const CLASSIC := 36
const LEGACY := 126
## Quem não tem `studio_cast` no save conserva o rosto sorteado entre as pessoas que existiam até a 4.21.
const BEFORE_5 := 165

enum { SHAVED, SHORT, BRUSHED, CURLY, BRAIDED, FAIR }

# Afinidade de cada origem de FaceGen com os grupos de aparência do banco.
const KIN := [
	{"euro": 1.0}, {"euro": 1.0, "medi": 0.5}, {"medi": 1.0, "euro": 0.6}, {"medi": 1.0}, {"lati": 1.0, "medi": 0.6}, {"lati": 1.0, "ocea": 0.55, "asia": 0.55},
	{"lati": 1.0, "afro": 0.6, "medi": 0.5}, {"afro": 1.0}, {"asia": 1.0}, {"suda": 1.0, "medi": 0.8}, {"afro": 1.0, "suda": 0.7, "medi": 0.5}, {"ocea": 1.0},
	{"ocea": 1.0, "asia": 0.7}, {"euro": 1.0}, {"medi": 0.9, "euro": 0.9}, {"euro": 1.0}, {"medi": 1.0, "euro": 0.4}, {"medi": 1.0, "lati": 0.5},
	{"asia": 1.0, "medi": 0.7}, {"afro": 1.0}, {"afro": 0.9, "ocea": 0.8}, {"afro": 1.0},
]


## Quem pode ser sorteado para um atleta novo. Pessoa ainda sem foto nova usa a de outra (`de`): serve a
## quem já a tem no save, não a quem está nascendo. Sem ninguém fotografado no grupo, valem todas.
static func sources(fem: bool, expanded := true) -> Array:
	var own := []
	var every := []
	for i: int in Bank.ids(fem):
		if expanded or i < CLASSIC:
			every.append(i)
			if not Bank.people[i].has("de"):
				own.append(i)
	return every if own.is_empty() else own


## A foto salva tem prioridade na ficha. Sem foto, a origem do
## atleta não deve impor uma cabeça desenhada ao corpo do estúdio.
static func eligible(f: Fighter, look: Dictionary, real: bool) -> bool:
	if look.get("drawn_portrait", 0) == 1:
		return false
	# Os perfis do elenco podem incluir medidas e a marca de edição
	# de fábrica. Usar os dados do rosto como entrada do modo Realista.
	if real:
		return true
	if look.has("geo") or look.has("scan") or look.has("scanb") or look.has("scanh"):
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


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _luma(c: Vector3) -> float:
	return c.dot(Vector3(0.299, 0.587, 0.114))


static func tone_of(i: int) -> Vector3:
	return Bank.tone_of(i)


## Claridade da pele da ficha na exposição do banco de fotos. A luz de estúdio é clara: a pele mais
## escura mede perto de 0,45 e a mais clara perto de 0,80.
static func photo_level(y: float) -> float:
	return 0.345 + 0.60 * clampf(y, 0.10, 0.78)


## Cor da pele da ficha na mesma exposição. O matiz segue o de peles fotografadas com a mesma claridade,
## com um pouco do subtom dele: a cor do desenho, usada direto, fica alaranjada.
static func photo_skin(c: Color) -> Vector3:
	var base := _rgb(c)
	var y := maxf(0.02, _luma(base))
	var goal := photo_level(y)
	const HUES := [Vector4(0.42, 1.300, 0.905, 0.780), Vector4(0.52, 1.290, 0.905, 0.800), Vector4(0.64, 1.250, 0.915, 0.835),
		Vector4(0.72, 1.205, 0.930, 0.865), Vector4(0.80, 1.165, 0.945, 0.885)]
	var hue := Vector3(HUES[0].y, HUES[0].z, HUES[0].w)
	for i in range(1, HUES.size()):
		var a: Vector4 = HUES[i - 1]
		var b: Vector4 = HUES[i]
		var t := clampf((goal - a.x) / (b.x - a.x), 0.0, 1.0)
		hue = hue.lerp(Vector3(b.y, b.z, b.w), t)
	hue = hue.lerp(base / y, 0.16)
	return hue * (goal / _luma(hue))


## A lista é local ao atleta. Tom, origem e idade têm o mesmo custo
## nos quatro sorteios de cada tentativa. As três parcelas ficam separadas
## em precisão dupla para manter a ordem das somas dos saves antigos.
class Casting:
	var goal: float
	var ids: PackedInt32Array
	var tones := PackedFloat64Array()
	var origins := PackedFloat64Array()
	var ages := PackedFloat64Array()


	func _pick(rng: RandomNumberGenerator, luck: float, avoid := -1) -> int:
		var first := ids[0]
		var best := INF
		for k in ids.size():
			var score := rng.randf() * luck
			score += tones[k]
			score += origins[k]
			score += ages[k]
			if ids[k] == avoid:
				score += 2.0
			if score < best:
				best = score
				first = ids[k]
		return first


	func draw(person: int) -> Vector4i:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([person, "estudio"])
		var base := _pick(rng, 5.0)
		var eye := _pick(rng, 5.5, base)
		var nose := _pick(rng, 5.5, base)
		var lips := _pick(rng, 5.5, base)
		return Vector4i(base, eye, nose, lips)


## Até a 4.19 a origem pesava menos. Andino, sul da Ásia e corno da África também
## tinham outra afinidade.
const OLD_KIN := {5: {"lati": 1.0, "ocea": 0.5, "asia": 0.3}, 9: {"suda": 1.0}, 10: {"afro": 1.0, "suda": 0.7}}


## `old`: a conta de antes da 4.20, para quem não tem `studio_cast` no save conservar o rosto já visto.
static func casting(f: Dictionary, expanded := true, old := false) -> Casting:
	var out := Casting.new()
	if old:
		for i: int in Bank.ids(bool(f.fem)):
			if i < (BEFORE_5 if expanded else CLASSIC):
				out.ids.append(i)
	else:
		out.ids = PackedInt32Array(sources(bool(f.fem), expanded))
	# Save sem `studio_cast`: as contas são as do banco antigo, com os tons antigos.
	out.goal = 0.098 + 0.675 * maxf(0.02, _luma(_rgb(f.skin))) if old else _luma(photo_skin(f.skin))
	var eth := clampi(int(f.get("eth", 1)), 0, KIN.size() - 1)
	var kin: Dictionary = OLD_KIN.get(eth, KIN[eth]) if old else KIN[eth]
	var kinship := PackedFloat64Array()
	var best := 0.05
	for i: int in out.ids:
		var near := 0.0
		for g: String in kin:
			near = maxf(near, float(kin[g]) * float(Bank.people[i].origem.get(g, 0.0)))
		kinship.append(near)
		best = maxf(best, near)
	for n in out.ids.size():
		var who: Dictionary = Bank.people[out.ids[n]]
		if old:
			out.tones.append(absf(float(who.get("tom0", 0.5)) - out.goal) * 15.0)
			out.origins.append(4.6 * (1.0 - kinship[n]))
			out.ages.append(maxf(0.0, float(who.idade) - 41.0) * 0.16)
			continue
		# A pele recebe o tom do atleta, então osso, olho, nariz e boca têm de ser de gente da mesma origem.
		# Medido contra o rosto mais parecido do banco: abaixo de 35% dele a peça praticamente não entra.
		var near := kinship[n] / best
		out.tones.append(absf(_luma(tone_of(out.ids[n])) - out.goal) * 7.0)
		out.origins.append(7.0 * (1.0 - near) + 5.0 * (1.0 - smoothstep(0.20, 0.45, near)))
		out.ages.append(maxf(0.0, float(who.idade) - 41.0) * 0.16)
	return out


## Cada região tem um sorteio independente. Cabelo e barba são camadas à parte
## e não limitam mais o rosto: olhos e nariz não mudam ao trocar o corte.
static func _parts(person: int, f: Dictionary, expanded := false) -> Vector4i:
	return casting(f, expanded, true).draw(person)


## Os nove bits de cada região cabem num inteiro de 64 e nos 53 bits do JSON.
## As reservas antigas, de seis e sete bits, continuam legíveis.
const EXTENDED := 1 << 28
const WIDE := 1 << 40


static func pack_parts(parts: Vector4i) -> int:
	return WIDE | parts.x | (parts.y << 9) | (parts.z << 18) | (parts.w << 27)


static func stored_parts(look: Dictionary, fem: bool) -> Vector4i:
	var code := int(look.get("studio_cast", -1))
	var invalid := Vector4i(-1, -1, -1, -1)
	if code < 0 or code >= WIDE * 2 or (code >= EXTENDED * 2 and code < WIDE) or (code >= 1 << 24 and code < EXTENDED):
		return invalid
	var bits := 9 if code & WIDE else (7 if code & EXTENDED else 6)
	var mask := (1 << bits) - 1
	var p := Vector4i.ZERO
	var ids := Bank.ids(fem)
	for i in 4:
		p[i] = (code >> (i * bits)) & mask
		if p[i] not in ids or (bits == 6 and p[i] >= 54) or (bits < 9 and p[i] >= LEGACY):
			return invalid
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


## Cabelo de máquina: escolhe entre os cortes rentes fotografados, pelo fio (crespo ou liso) e pela altura.
static func _clipped(person: int, f: Dictionary, cut: Dictionary) -> int:
	if float(cut.get("op", 0.6)) < 0.45:
		return -1
	var goal := 1.0 + 2.6 * smoothstep(0.55, 0.92, float(cut.get("op", 0.6)))
	var coily := int(f.get("eth", 1)) in [7, 10, 19, 20, 21]
	var choice := -1
	var best := INF
	for i in Bank.hairs.size():
		var h: Dictionary = Bank.hairs[i]
		if not h.has("rente"):
			continue
		var score := absf(float(h.rente) - goal) * 0.8 + (2.5 if coily != (h.tex == "crespo") else 0.0)
		score += absf(sqrt(_luma(_rgb(f.hair))) - sqrt(_luma(Vector3(h.cor[0], h.cor[1], h.cor[2])))) * 2.0
		score += float(hash([person, "maquina", i]) & 0xff) / 255.0 * 0.7
		if score < best:
			best = score
			choice = i
	return choice


## Corte de cabelo mais parecido com o da ficha. O catálogo do jogo descreve
## altura, laterais, franja, queda e textura; o banco mede o mesmo nas fotos.
static func _cap(person: int, f: Dictionary) -> int:
	var shade := clampf(f.hair.get_luminance(), 0.03, 0.75)
	var style := int(f.style)
	var cut: Dictionary = PortraitView.STYLE_P[style]
	if cut.is_empty() or style == FaceGen.H_BALD or cut.has("stubble"):
		return -1
	if cut.get("tx", "") == "dots":
		return _clipped(person, f, cut)
	var tp := float(cut.get("tp", 0.1))
	var fade := int(cut.get("fd", 0))
	var back := String(cut.get("bk", ""))
	var front := String(cut.get("fr", ""))
	var texture := String(cut.get("tx", ""))
	var want := "liso"
	if back in ["braids"] or texture in ["braid", "braid_zig"] or front in ["dutch", "braid_locks"]:
		want = "tranca"
	elif texture == "locs" or back == "dreads" or front == "locs_top":
		want = "locs"
	elif texture in ["coil", "waves"]:
		want = "crespo"
	elif texture == "curl":
		want = "cacho"
	elif texture == "wavy":
		want = "ondulado"
	var tag := ""
	if fade >= 3 and int(cut.get("sp", 0)) == 4:
		tag = "moicano"
	elif int(cut.get("sp", 0)) == 1:
		tag = "topo"
	elif back == "afro" or (tp >= 0.3 and texture == "coil" and fade == 0):
		tag = "afro"
	elif back in ["bun", "bun_low", "knot", "pony", "puff", "puffs2", "dread_bun"]:
		tag = "preso"
	elif back == "mullet":
		tag = "mullet"
	elif back in ["long", "long_short", "curly_long"]:
		tag = "longo"
	elif f.get("balding", false):
		tag = "ralo"
	var mass := 0.042 + 0.25 * minf(tp, 0.52)
	var sides := 0.31 if fade >= 2 else (0.38 if fade == 1 else 0.40 + 1.6 * minf(0.25, float(cut.get("sd", 0.05))))
	var bangs := 0.34 if front in ["fringe", "edgar", "crop", "curl_fringe", "curtain", "side_fringe_long"] else 0.0
	var drop := 0.22 if tag == "longo" or back in ["dreads", "braids"] else 0.0
	const RANK := {"liso": 0, "ondulado": 1, "cacho": 2, "crespo": 3, "tranca": 5, "locs": 6}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corte", style])
	var choice := -1
	var best := INF
	for i in Bank.hairs.size():
		var h: Dictionary = Bank.hairs[i]
		if h.has("rente") and mass > 0.075:
			continue
		var score := rng.randf() * 1.15
		score += absf(float(h.massa) - mass) * 26.0 + absf(float(h.lado) - sides) * 2.6
		score += absf(float(h.testa) - bangs) * 5.5 + absf(float(h.queda) - drop) * 4.0
		score += minf(4.0, 1.25 * absf(float(RANK[h.tex]) - float(RANK[want])))
		var mark := String(h.get("tipo", ""))
		if tag != "" and mark == tag:
			score -= 1.8
		elif mark in ["moicano", "topo", "ralo", "mullet", "afro"]:
			score += 2.4
		elif tag == "moicano":
			score += 1.0
		if tag != "moicano":
			score += 3.0 * smoothstep(0.45, 0.75, float(h.get("vazio", 0.0)))
		if bool(h.fem) != bool(f.fem):
			score += 2.4 if f.fem else 4.4
		# Fio preto tingido de loiro vira metal: preferir foto já clara.
		score += absf(sqrt(shade) - sqrt(_luma(Vector3(h.cor[0], h.cor[1], h.cor[2])))) * 4.2
		if score < best:
			best = score
			choice = i
	return choice


## Barba mais parecida com a da ficha: bigode, queixo, laterais e comprimento.
static func _whiskers(person: int, f: Dictionary) -> int:
	if f.fem or int(f.beard) <= 0 or int(f.beard) >= FaceGen.BEARD_PARTS.size():
		return -1
	var p: Dictionary = FaceGen.BEARD_PARTS[int(f.beard)]
	var lip := minf(1.0, float(p.get("mu", 0)) * 0.62)
	var chin := clampf(maxf(float(p.get("cn", 0.0)), float(p.get("jw", 0.0)) * 0.75), 0.0, 1.0)
	var cheek := clampf(maxf(float(p.get("ch", 0.0)), maxf(float(p.get("sd", 0.0)) * 0.55, float(p.get("jw", 0.0)) * 0.5)), 0.0, 1.0)
	var length := clampf(float(p.get("ln", 0.0)) * 2.7, 0.0, 1.0) * chin
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "barba", int(f.beard)])
	var choice := -1
	var best := INF
	for i in Bank.beards.size():
		var b: Dictionary = Bank.beards[i]
		var score := rng.randf() * 0.42
		# Sem bigode na ficha: o do doador é raspado no shader.
		score += absf(minf(1.0, float(b.bigode) * 1.7) - lip) * (1.9 if lip > 0.0 else 0.0) + absf(minf(1.0, float(b.queixo) * 1.8) - chin) * 1.6
		score += absf(minf(1.0, float(b.lado) * 2.2) - cheek) * 1.7 + absf(minf(1.0, float(b.baixo) * 1.25) - (0.25 * chin + 0.75 * length)) * 1.0
		if score < best:
			best = score
			choice = i
	return choice


## Deslocamentos da malha a partir das medidas da ficha. `gain` é maior no
## elenco real, em que as medidas vêm das fotos do próprio atleta.
static func _measures(a: Dictionary, f: Dictionary, dna: Dictionary, g: Dictionary, mass: float, fat: float, gain: float) -> Dictionary:
	var eye_y := (float(a.landmarks.x) - 0.377) / 0.0098
	var nose_y := (float(a.landmarks.y) - 0.506) / 0.0137
	var lip_y := (float(a.landmarks.z) - 0.596) / 0.0117
	var chin_y := (float(a.landmarks.w) - 0.752) / 0.0215
	var out := {
		"olho_larg": a.socket.x + 0.6 * dna.eyes, "olho_alt": a.socket.y + 0.5 * dna.lid, "olho_dist": a.socket.z + 0.7 * dna.spacing,
		"olho_incl": a.socket.w + 0.6 * dna.slant, "olho_y": eye_y, "canto": clampf(a.canthus.x * 1.4, -1.0, 1.0),
		"palpebra": 0.45 * float(bool(f.get("monolid", false))) + clampf(float(f.get("lid", 0.0)), 0.0, 0.8) + 0.35 * float(f.get("epicanthic", 0.0)) + 0.4 * a.canthus.y,
		"sobr_arco": a.arches.x, "sobr_esp": a.arches.y + 0.5 * dna.brow, "sobr_dist": a.arches.z + 0.5 * dna.brow_gap, "sobr_incl": a.arches.w,
		"sobr_y": clampf(a.canthus.w * 2.0, -1.0, 1.0) - 0.4 * a.canthus.z,
		"ponte_larg": a.septum.x, "nariz_larg": a.septum.y + 0.6 * dna.nose + 0.5 * clampf(float(f.get("nose_flare", 0.0)), -0.52, 0.59),
		"ponta": a.septum.z + 0.5 * dna.tip, "nariz_y": nose_y, "asa": clampf(a.septum.w * 3.0, -1.0, 1.0),
		"giba": clampf(float(f.get("nose_bump", 0.0)), 0.0, 1.0),
		"boca_larg": a.vermilion.x + 0.6 * dna.mouth, "labio_s": a.vermilion.y + 0.45 * dna.lips, "labio_i": a.vermilion.z + 0.45 * dna.lips,
		"arco_cup": a.lip_form.z, "boca_y": lip_y,
		"maxilar": a.mandible.x + 0.6 * dna.jaw + 0.5 * float(clampf(float(f.get("masseter", 0.74)) - 0.74, -0.4, 0.5)),
		"maxilar_y": a.mandible.y, "queixo_larg": a.mandible.z, "queixo_quad": a.mandible.w, "queixo_y": chin_y,
		"malar_larg": a.cheekbone.y + 0.5 * dna.cheek, "malar_y": a.cheekbone.x,
		"testa_larg": a.temples.x, "rosto_larg": 0.75 * dna.width, "rosto_alt": 0.7 * dna.length,
		"orelha_tam": a.temples.z + 0.5 * dna.ears, "orelha_fora": a.temples.w, "orelha_lobulo": _scale(f.get("lobe", 1.0), 0.85, 0.54),
	}
	for key: String in out:
		out[key] = clampf(float(out[key]) * gain, -1.7, 1.7)
	if f.fem:
		# Mandíbula e mento femininos: nas fotos oficiais o terço de baixo é mais curto e afila.
		for part: Array in [["maxilar", 0.42], ["queixo_larg", 0.30], ["queixo_y", 0.45], ["queixo_quad", 0.30]]:
			out[part[0]] = maxf(-1.7, float(out[part[0]]) - float(part[1]) * gain / 0.50)
	# Estes não têm par nas pessoas de referência: valem inteiros.
	out["desvio"] = clampf((float(f.get("nose_dx", 0.0)) + float(f.get("nose_dx_t", 0.0))) / 0.088, -1.0, 1.0)
	out["queixo_lado"] = clampf(float(a.jaw_plane.x) * 6.0 + 0.35 * dna.asym, -1.0, 1.0)
	out["bochecha"] = clampf(1.5 * (float(f.get("buccal", 0.9)) - 0.9) + 2.6 * (fat - (0.25 if f.fem else 0.17)), -0.9, 1.5)
	out["papada"] = clampf((fat - (0.29 if f.fem else 0.20)) * 3.4, 0.0, 1.0)
	out["sorriso"] = clampf(float(g.smile), -0.4, 0.8)
	out["meio_sorriso"] = clampf(float(g.smirk), -0.6, 0.6)
	out["aperto"] = clampf(float(g.squint), 0.0, 0.8)
	out["sobr_y"] = float(out["sobr_y"]) + clampf(float(g.brow_raise) - float(g.brow_in), -0.7, 0.8)
	out["pescoco"] = clampf(0.45 * dna.neck + 0.4 * dna.neck_width + (mass - 0.45) * 1.1 + 0.4 * clampf(float(f.get("trap", 0.0)), 0.0, 1.0), -1.0, 1.3)
	return out


## Pescoço, trapézio e ombro da foto vão ao encontro do peso do atleta.
static func _build(values: Dictionary, who: Dictionary, fem: bool, kg: float, muscle: float, dna: Dictionary) -> void:
	var weight := clampf(inverse_lerp(50.0, 75.0, kg) if fem else inverse_lerp(57.0, 120.0, kg), 0.0, 1.0)
	var girth := (lerpf(0.138, 0.158, weight) if fem else lerpf(0.164, 0.206, weight)) + (muscle - 0.55) * 0.016 + 0.006 * float(dna.get("neck_width", 0.0))
	values["pescoco"] = clampf((girth - float(who.porte)) / 0.0217 * 0.80, -1.3, 1.7)
	var drop := lerpf(0.128, 0.118, weight) if fem else lerpf(0.128, 0.092, weight)
	values["trapezio"] = clampf((float(who.ombro) - drop) / 0.030 * 0.70 + 0.25 * float(dna.get("slope", 0.0)), -1.0, 1.5)


## A pose existe só na tomada de imprensa. Nenhuma expressão fica no
## visual salvo do atleta, nem cria variantes de uma foto ou de um exame.
static func editorial_mood(spec: Dictionary) -> int:
	if not spec.has("press_mood") or not spec.get("procedural", false) or spec.get("roster", false) or spec.has("photo") or spec.has("scan"):
		return 0
	# O retrato de capa tem expressão neutra e luz de arena. A ficha
	# simples, sem pedido de imprensa, conserva a luz do estúdio.
	var mood := clampi(int(spec.press_mood), 0, 2)
	return 3 if mood == 0 and spec.has("press_side") else mood


## O que cada tomada pede do rosto, em controles de FaceMotion. A encarada junta raiva e foco; a coletiva, riso.
const PRESS := [{}, {"raiva": 0.78, "concentracao": 0.35}, {"riso": 0.72}, {"concentracao": 0.55}]


## Só números e cores. Executado no mesmo trabalhador da montagem clássica.
static func recipe(spec: Dictionary, current: Dictionary = {}) -> Dictionary:
	Bank.ready()
	var look: Dictionary = spec.look
	var person := int(look.get("semente", spec.seed))
	var age := int(spec.age)
	# A escolha de referências é fixa na idade adulta. O envelhecimento muda
	# pele e fios sem sortear uma mandíbula nova no aniversário.
	var f := current if age == 28 and not current.is_empty() else FaceGen.features(person, int(spec.eth), 28, look)
	f["eth"] = f.get("eth", int(spec.eth))
	var dna: Dictionary = f.dna
	var fem := bool(f.fem)
	var parts := stored_parts(look, fem)
	var roster := bool(spec.get("roster", false))
	# Atleta real medido nas fotos: a malha, os doadores e os fios são os dele.
	var scan := PortraitLikeness.recipe(String(spec.get("scan", "")))
	if not scan.is_empty() and Bank.sexes_match(scan.parts, fem):
		parts = scan.parts
	if parts.x < 0:
		parts = _parts(person, f, true)
	var grooming := current if not current.is_empty() else (f if age == 28 else FaceGen.features(person, int(spec.eth), age, look))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "luz"])
	var mature := clampf((age - 30.0) / 22.0, 0.0, 1.0)
	# O peso altera tecidos moles e a inserção dos trapézios, mantendo
	# o crânio e as partes da face. A escala delas vai de palha a pena.
	var kg := float(look.get("body_kg", 60.0 if fem else 79.0))
	var by_mass := inverse_lerp(51.0, 73.0, kg) if fem else inverse_lerp(60.0, 117.0, kg)
	var division := clampf(float(look.get("wt", by_mass)), 0.0, 1.0)
	var mass := lerpf(division, clampf(by_mass, 0.0, 1.0), 0.29) if look.has("body_kg") else division
	var muscle := clampf(float(f.get("muscle", 0.55)) + 0.12 * dna.delts, 0.0, 1.0)
	var fat := float(f.get("body_fat", 0.16))
	var chin := clampf(0.749 + 0.021 * float(dna.length) + 0.013 * float(dna.chin) + 0.006 * mature, 0.716, 0.797)
	var morphology := _anatomy(f, dna, chin)
	var pigment: Vector3 = photo_skin(grooming.skin)
	if scan.has("tone"):
		# Medido em fotos oficiais, com exposição mais baixa que a do banco.
		var seen := _luma(scan.tone)
		pigment = (scan.tone as Vector3) * ((0.24 + 0.82 * seen) / maxf(0.05, seen))
	var goal := _luma(pigment)
	var cap := _cap(person, grooming)
	var beard := _whiskers(person, grooming)
	# Até a 4.21 a medida do atleta real apontava a pessoa do banco que emprestava os fios.
	var scan_cap := Bank.hair_of(scan.cap) if scan.get("cap", -2) >= 0 else int(scan.get("cap", -2))
	var scan_beard := Bank.beard_of(scan.beard) if scan.get("beard", -2) >= 0 else int(scan.get("beard", -2))
	var cut: Dictionary = PortraitView.STYLE_P[int(grooming.style)]
	var bp: Dictionary = FaceGen.BEARD_PARTS[clampi(int(grooming.beard), 0, FaceGen.BEARD_PARTS.size() - 1)]
	# Corte ou barba trocados na carreira voltam a seguir a ficha. Quando a
	# ficha não diz qual é, vale o que se viu na foto.
	if not scan.is_empty():
		if scan_cap > -2 and not look.has("hs"):
			cap = scan_cap
			cut = {}
		elif scan_cap >= 0 and scan.hs == int(grooming.style):
			cap = scan_cap
		if scan_beard > -2 and not look.has("bd") and not fem:
			beard = scan_beard
			bp = {}
		elif scan_beard >= 0 and scan.bd == int(grooming.beard) and beard >= 0:
			beard = scan_beard
	# Couro raspado: sombra dos fios na pele, mais forte quanto maior a máquina.
	var stubble_scalp := 0.0
	if cap < 0:
		stubble_scalp = clampf(float(cut.get("op", 0.0)) * 0.80, 0.0, 0.70)
	elif not fem:
		# Lado sem fio na foto do corte: máquina baixa, não pele lisa.
		stubble_scalp = 0.34 * smoothstep(0.36, 0.60, float(Bank.hairs[cap].get("vazio", 0.0)))
	var stubble := beard >= 0 and int(bp.get("tx", 1)) == 0
	var density := clampf(float(grooming.get("beard_dens", 1.0)) * float(bp.get("op", 0.92)), 0.35, 1.0)
	if stubble:
		density *= 0.62
	var five := 0.0 if fem else clampf(0.55 * float(grooming.get("shadow", 0.2)), 0.0, 0.34) * (0.4 if beard >= 0 else 1.0)
	var beard_col := _rgb(grooming.beard_col)
	var brow_col := _rgb(grooming.brow_col)
	var hair_col := _rgb(grooming.hair)
	# Fio branco antes dos 36 é um ou outro na têmpora, não a cabeça inteira.
	var early := 1.0 - smoothstep(30.0, 42.0, float(age))
	if early > 0.0 and float(grooming.gray) > float(f.gray):
		hair_col = hair_col.lerp(_rgb(f.hair), 0.80 * early)
	if not scan.is_empty():
		if scan.has("hair") and cap == scan_cap:
			hair_col = scan.hair
			brow_col = brow_col.lerp(hair_col, 0.5)
		if scan.has("fuzz") and beard == scan_beard:
			beard_col = scan.fuzz
	# A sobrancelha da foto é escura na maioria das pessoas. Só troca de cor em quem é claro, ruivo ou grisalho.
	var brow_ink := 0.62 * smoothstep(0.14, 0.36, _luma(brow_col))
	var hair_mean := Vector3.ONE * 0.2
	if cap >= 0:
		var c: Array = Bank.hairs[cap].cor
		hair_mean = Vector3(c[0], c[1], c[2])
	var beard_from := Vector3.ONE * 0.12
	if beard >= 0:
		var c: Array = Bank.beards[beard].cor
		beard_from = Vector3(c[0], c[1], c[2])
	var recovery: Vector3i = spec.get("recovery", Vector3i.ZERO)
	var scar := Vector4.ZERO
	if f.get("scar", false):
		var point: Vector2 = f.get("scar_pos", Vector2.ZERO)
		scar = Vector4(float(f.get("scar_brow", 0.0)), point.x * 0.232, point.y * 0.21, 1.0)
	var mole: Vector2 = f.get("mole_pos", Vector2.ZERO)
	var lip := _rgb(grooming.get("lip_tint", Color.BLACK))
	var hues := HairShape.growth(hash([person, "subtom"]))
	# A cor da foto já é a de uma pessoa inteira. O tom da ficha puxa a pele para o lugar sem apagar esse matiz.
	var skin_photo := tone_of(parts.x)
	var own_hue := skin_photo * (_luma(pigment) / maxf(0.05, _luma(skin_photo)))
	pigment = own_hue.lerp(pigment, 0.45).lerp(skin_photo, 0.12 if not scan.is_empty() else 0.38)
	pigment += Vector3(0.007 * hues.x, 0.004 * hues.y, -0.007 * hues.x)
	var iris := _rgb(f.eye)
	# A cor da ficha é a do desenho, mais viva; na foto a íris fica na sombra da pálpebra.
	iris *= (0.04 + 0.60 * _luma(iris)) / maxf(0.03, _luma(iris))
	# Olho claro de verdade é acinzentado: a cor cheia da ficha parece lente.
	# Castanho é o contrário: escuro e quente.
	var pale := smoothstep(-0.02, 0.10, iris.z - 0.62 * iris.x)
	iris = iris.lerp(Vector3.ONE * _luma(iris) * 0.78, 0.45 * pale)
	iris = Bank.iris_of(parts.y).lerp(iris, 0.80)
	var values := _measures(morphology, f, dna, grooming, mass, fat, 0.92 if roster else 0.50)
	if not scan.is_empty():
		for key: String in scan.values:
			values[key] = scan.values[key]
	var own := 0.0 if not scan.is_empty() else (0.62 if roster else 1.0)
	if scan.is_empty():
		Dna.settle(values, parts, own, person, fem, 0.0 if roster else 0.55, int(look.get("parente", 0)))
	# Os anos além da foto do doador mudam a forma e a pele. A pessoa do banco não troca no aniversário.
	var years := Motion.ageing(float(age), float(Bank.people[parts.x].idade))
	values.merge(years.values, true)
	var wrinkled := Bank.map_for(years.map, fem, _luma(tone_of(parts.x)))
	var ink := {}
	for k in ["fem", "eth", "ink_seed", "body_tat", "tattoo", "age", "skin_i", "ink_options"]:
		if grooming.has(k):
			ink[k] = grooming[k]
	var params := {
		"ink": ink,
		"parts": parts, "cap": cap, "whiskers": beard,
		"values": values, "own": own,
		"pose": Vector2(rng.randf_range(-0.060, 0.060), rng.randf_range(-0.020, 0.020)),
		"pigment": pigment, "iris": iris, "hair": hair_col, "hair_mean": hair_mean, "beard_from": beard_from,
		"beard": Vector4(beard_col.x, beard_col.y, beard_col.z, density),
		"lip_shave": 1.0 if float(bp.get("mu", 1)) <= 0.0 else 0.0,
		"brow_tone": Vector4(brow_col.x, brow_col.y, brow_col.z, brow_ink),
		"lip_color": Vector4(lip.x, lip.y, lip.z, float(grooming.get("lip_tint_k", 0.0)) * lerpf(0.42, 0.85, smoothstep(0.2, 0.6, goal)) if fem else 0.0),
		"fuzz": Vector4(stubble_scalp, five, clampf(float(grooming.gray) * (1.0 - 0.65 * early) + 0.25 * mature, 0.0, 1.0), float(hash([person, "fios"]) % 997) / 997.0),
		"marks": Vector4(0.85 if f.get("freckles", false) else 0.0, 0.501 + mole.x * 0.225, 0.445 + 0.165 * mole.y if f.get("mole", false) else -1.0, 0.0),
		"scar_track": scar,
		"key_light": Vector4(rng.randf_range(-0.22, 0.22), rng.randf_range(0.985, 1.02), 0.0, 0.0),
		"lids": Vector4(clampf(float(f.get("under_line", 0.0)) * 0.6, 0.0, 1.0), clampf((float(grooming.skin_flush) - 0.72) * 1.6, -0.5, 1.0),
			clampf((float(grooming.skin_gloss) - 1.0) * 0.9, -0.6, 0.6), float(dna.density)),
		"years": Vector4(years.force if wrinkled >= 0 else 0.0, 0.0, 0.0, 0.0), "age_map": wrinkled, "fem": fem,
		"healing": Vector3(recovery),
		"garment": _rgb(spec.get("gear", Color("16161a"))), "trim": _rgb(spec.get("trim", Color("b52735"))),
		"physique": Vector4(mass, muscle, dna.cuts, fat),
	}
	# Apenas na composição de fictícios. A leve rotação usa a profundidade
	# da malha. A íris acompanha o olhar em direção ao outro canto do cartaz.
	if not roster and scan.is_empty():
		var mood := editorial_mood(spec)
		var express: Dictionary = Motion.resting(person)
		if mood > 0:
			express = Motion.mixed(PRESS[mood], express, 0.5)
		# A encarada recebe um recorte frio. Na coletiva, um painel
		# frontal mais aberto alcança também o lado de sombra.
		params.key_light.w = float(mood)
		var side := clampi(int(spec.get("press_side", 0)), -1, 1)
		# A câmera de ficha continua frontal. O atleta gira levemente a
		# cabeça, em torno do queixo, mantendo os olhos na lente.
		if side == 0:
			params.pose *= Vector2(0.62, 0.55)
		var gaze := -0.026 * float(params.pose.x)
		if side != 0:
			var turn := 0.143 if mood == 0 else (0.238 if mood == 1 else 0.216)
			var lean := 0.0 if mood == 0 else (-0.036 if mood == 1 else 0.029)
			params.pose = Vector2(turn * side + params.pose.x * 0.34, params.pose.y * 0.75 + lean * side)
			params.key_light.x += side * 0.16
			gaze = side * (0.0049 if mood == 2 else 0.0062)
		params["eye_focus"] = Vector2(gaze, 1.0)
		if spec.has("express"):
			express = spec.express
		act(params, express)
	params["body"] = Bodies.recipe(person, f, look, params, age)
	_build(values, Bank.people[parts.x], fem, kg, muscle, dna)
	return params


## Põe uma expressão na receita. Vale também para o retrato vivo, quadro a quadro.
static func act(params: Dictionary, express: Dictionary) -> void:
	var list := Motion.moves(express)
	params["moves"] = list
	var picked := Motion.maps_of(list, bool(params.fem), _luma(tone_of(params.parts.x)))
	params["brow_from"] = picked[0][0]
	params["mouth_from"] = picked[1][0]
	params.years.y = picked[0][1] if picked[0][0] >= 0 else 0.0
	params.years.z = picked[1][1] if picked[1][0] >= 0 else 0.0


## Imagens usadas por um retrato, decodificadas na thread da fila. Miniaturas
## recebem uma redução: abrir a textura cheia para 144 px só gasta memória.
static func load_pages(_fem: bool, params: Dictionary = {}, px := 512) -> Dictionary:
	if params.is_empty():
		return {}
	var side := Bank.tile if px > 256 else (512 if px > 144 else 320)
	var pages := {}
	var cache := {}
	var p: Vector4i = params.parts
	var names := ["base_map", "eyes_map", "nose_map", "mouth_map"]
	for i in 4:
		if not cache.has(p[i]):
			cache[p[i]] = Bank.image(Bank.people[p[i]].pele, side)
		pages[names[i]] = cache[p[i]]
	if params.cap >= 0:
		pages["hair_map"] = Bank.image(Bank.hairs[params.cap].img, side)
	for part: Array in [["age_map", params.get("age_map", -1), params.years.x], ["brow_map", params.get("brow_from", -1), params.years.y], ["smile_map", params.get("mouth_from", -1), params.years.z]]:
		var i := int(part[1])
		if i >= 0 and float(part[2]) > 0.003:
			if not cache.has("m%d" % i):
				cache["m%d" % i] = Bank.image(Bank.maps[i].img, side)
			pages[part[0]] = cache["m%d" % i]
	if params.whiskers >= 0:
		pages["beard_map"] = Bank.image(Bank.beards[params.whiskers].img, side)
	return pages


static func ink_for(params: Dictionary) -> Image:
	return Bodies.ink(params)


## Malha e materiais do retrato, para um SubViewport de `px` pixels.
static func draw_at(px: int, params: Dictionary, pages: Dictionary) -> Control:
	var view := Head.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.params = params
	view.pages = pages
	view.framing = FRAMING
	view.build(px)
	return view


static func mesh_of(params: Dictionary) -> PackedVector2Array:
	return Bank.mesh_of(params)
