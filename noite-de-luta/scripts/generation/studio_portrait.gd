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
# Pessoas inteiras (4.22): a foto de um adulto fictício só para um atleta.
const People := preload("res://scripts/generation/person_bank.gd")
const Person := preload("res://scripts/ui/components/studio_person.gd")
const Choice := preload("res://scripts/generation/person_cast.gd")
const Likeness := preload("res://scripts/ui/fight2d/human_likeness.gd")
const Bold := preload("res://scripts/generation/bold_traits.gd")
# Escala em relação às medidas da cabeça e margem superior no quadrado.
# O estúdio usa a transformação inversa para compor com o corpo inteiro.
const FRAMING := Bodies.FRAMING
# Pessoas que já existiam nas pranchas antigas. O número delas é permanente:
# carreiras salvas continuam a apontar para o mesmo rosto.
const CLASSIC := 36
const LEGACY := 126

enum { SHAVED, SHORT, BRUSHED, CURLY, BRAIDED, FAIR }

# Afinidade de cada origem de FaceGen com os grupos de aparência do banco.
const KIN := [
	{"euro": 1.0}, {"euro": 1.0, "medi": 0.5}, {"medi": 1.0, "euro": 0.6}, {"medi": 1.0}, {"lati": 1.0, "medi": 0.6}, {"lati": 1.0, "ocea": 0.55, "asia": 0.55},
	{"lati": 1.0, "afro": 0.6, "medi": 0.5}, {"afro": 1.0}, {"asia": 1.0}, {"suda": 1.0, "medi": 0.8}, {"afro": 1.0, "suda": 0.7, "medi": 0.5}, {"ocea": 1.0},
	{"ocea": 1.0, "asia": 0.7}, {"euro": 1.0}, {"medi": 0.9, "euro": 0.9}, {"euro": 1.0}, {"medi": 1.0, "euro": 0.4}, {"medi": 1.0, "lati": 0.5},
	{"asia": 1.0, "medi": 0.7}, {"afro": 1.0}, {"afro": 0.9, "ocea": 0.8}, {"afro": 1.0},
]


static func sources(fem: bool, expanded := true) -> Array:
	var out := []
	for i: int in Bank.ids(fem):
		if expanded or i < CLASSIC:
			out.append(i)
	return out


## A foto salva tem prioridade na ficha. Sem foto, a origem do
## atleta não deve impor uma cabeça desenhada ao corpo do estúdio.
static func eligible(f: Fighter, look: Dictionary, real: bool) -> bool:
	# O rosto da Oficina diz como quer sair: foto, montagem ou desenho.
	if int(look.get("rosto", 0)) > 0:
		return int(look.rosto) != FaceDesign.DRAWN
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


## Cor da pele da ficha na exposição de uma foto de estúdio. A claridade vem do
## tom do atleta. O matiz segue o de peles fotografadas com a mesma claridade,
## com parte do subtom dele: a cor do desenho, usada direto, fica alaranjada.
static func photo_skin(c: Color) -> Vector3:
	var base := _rgb(c)
	var y := maxf(0.02, _luma(base))
	var goal := 0.098 + 0.675 * y
	const HUES := [Vector4(0.22, 1.370, 0.872, 0.690), Vector4(0.36, 1.360, 0.876, 0.690), Vector4(0.47, 1.350, 0.881, 0.690),
		Vector4(0.57, 1.300, 0.898, 0.742), Vector4(0.64, 1.260, 0.910, 0.780), Vector4(0.72, 1.205, 0.927, 0.845)]
	var hue := Vector3(HUES[0].y, HUES[0].z, HUES[0].w)
	for i in range(1, HUES.size()):
		var a: Vector4 = HUES[i - 1]
		var b: Vector4 = HUES[i]
		var t := clampf((goal - a.x) / (b.x - a.x), 0.0, 1.0)
		hue = hue.lerp(Vector3(b.y, b.z, b.w), t)
	hue = hue.lerp(base / y, 0.24)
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
	out.ids = Bank.ids(bool(f.fem)) if expanded else PackedInt32Array(sources(bool(f.fem), false))
	out.goal = _luma(photo_skin(f.skin))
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
			out.tones.append(absf(_luma(tone_of(out.ids[n])) - out.goal) * 15.0)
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


## Corte de cabelo mais parecido com o da ficha. O catálogo do jogo descreve
## altura, laterais, franja, queda e textura; o banco mede o mesmo nas fotos.
static func _cap(person: int, f: Dictionary, goal: float) -> int:
	var shade := clampf(f.hair.get_luminance(), 0.03, 0.75)
	var style := int(f.style)
	var ask := cut_goal(style, f.get("balding", false))
	if ask.is_empty():
		return -1
	var tag: String = ask.tag
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corte", style])
	var choice := -1
	var best := INF
	for i in Bank.people.size():
		var who: Dictionary = Bank.people[i]
		if not who.has("cabelo"):
			continue
		var h: Dictionary = who.cabeleira
		var score := rng.randf() * 1.15 + cut_gap(ask, h)
		if tag != "moicano":
			score += 3.0 * smoothstep(0.45, 0.75, float(h.get("vazio", 0.0)))
		if bool(who.fem) != bool(f.fem):
			score += 1.5 if f.fem else 3.4
		score += absf(_luma(tone_of(i)) - goal) * 2.6
		# Fio preto tingido de loiro vira metal: preferir foto já clara.
		score += absf(sqrt(shade) - sqrt(_luma(Vector3(h.cor[0], h.cor[1], h.cor[2])))) * 4.2
		if score < best:
			best = score
			choice = i
	return choice


const TEXTURES := {"liso": 0, "ondulado": 1, "cacho": 2, "crespo": 3, "tranca": 5, "locs": 6}


## O que um corte do catálogo pede de uma foto: massa no alto, laterais, franja, queda, textura e o tipo. {} para
## cabeça raspada.
static func cut_goal(style: int, balding := false) -> Dictionary:
	var cut: Dictionary = PortraitView.STYLE_P[style]
	if cut.is_empty() or style == FaceGen.H_BALD or cut.has("stubble") or cut.get("tx", "") == "dots":
		return {}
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
	elif balding:
		tag = "ralo"
	var mass := 0.042 + 0.25 * minf(tp, 0.52)
	var sides := 0.31 if fade >= 2 else (0.38 if fade == 1 else 0.40 + 1.6 * minf(0.25, float(cut.get("sd", 0.05))))
	var bangs := 0.34 if front in ["fringe", "edgar", "crop", "curl_fringe", "curtain", "side_fringe_long"] else 0.0
	var drop := 0.22 if tag == "longo" or back in ["dreads", "braids"] else 0.0
	return {"massa": mass, "lado": sides, "testa": bangs, "queda": drop, "tex": want, "tag": tag}


## Distância entre o que o corte pede (`cut_goal`) e o cabelo de uma foto do banco.
static func cut_gap(ask: Dictionary, h: Dictionary) -> float:
	var score := absf(float(h.massa) - float(ask.massa)) * 26.0 + absf(float(h.lado) - float(ask.lado)) * 2.6
	score += absf(float(h.testa) - float(ask.testa)) * 5.5 + absf(float(h.queda) - float(ask.queda)) * 4.0
	score += minf(4.0, 1.25 * absf(float(TEXTURES[h.tex]) - float(TEXTURES[ask.tex])))
	var mark := String(h.get("tipo", ""))
	if ask.tag != "" and mark == ask.tag:
		score -= 1.8
	elif mark in ["moicano", "topo", "ralo", "mullet", "afro"]:
		score += 2.4
	elif ask.tag == "moicano":
		score += 1.0
	return score


## Barba mais parecida com a da ficha: bigode, queixo, laterais e comprimento.
static func _whiskers(person: int, f: Dictionary) -> int:
	if f.fem or int(f.beard) <= 0 or int(f.beard) >= FaceGen.BEARD_PARTS.size():
		return -1
	var ask := beard_goal(int(f.beard))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "barba", int(f.beard)])
	var choice := -1
	var best := INF
	for i: int in Bank.ids(false):
		var who: Dictionary = Bank.people[i]
		if not who.has("barba"):
			continue
		var score := rng.randf() * 0.42 + beard_gap(ask, who.pelos)
		if score < best:
			best = score
			choice = i
	return choice


## O que uma barba do catálogo pede de uma foto: bigode, queixo, laterais e comprimento.
static func beard_goal(beard: int) -> Vector4:
	var p: Dictionary = FaceGen.BEARD_PARTS[beard]
	var chin := clampf(maxf(float(p.get("cn", 0.0)), float(p.get("jw", 0.0)) * 0.75), 0.0, 1.0)
	return Vector4(minf(1.0, float(p.get("mu", 0)) * 0.62), chin,
		clampf(maxf(float(p.get("ch", 0.0)), maxf(float(p.get("sd", 0.0)) * 0.55, float(p.get("jw", 0.0)) * 0.5)), 0.0, 1.0),
		clampf(float(p.get("ln", 0.0)) * 2.7, 0.0, 1.0) * chin)


static func beard_gap(ask: Vector4, b: Dictionary) -> float:
	# Sem bigode na ficha: o do doador é raspado no shader.
	var score := absf(minf(1.0, float(b.bigode) * 1.7) - ask.x) * (1.9 if ask.x > 0.0 else 0.0) + absf(minf(1.0, float(b.queixo) * 1.8) - ask.y) * 1.6
	return score + absf(minf(1.0, float(b.lado) * 2.2) - ask.z) * 1.7 + absf(minf(1.0, float(b.baixo) * 1.25) - (0.25 * ask.y + 0.75 * ask.w)) * 1.0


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


## A pose existe só na tomada de imprensa. Nenhuma expressão fica no
## visual salvo do atleta, nem cria variantes de uma foto ou de um exame.
static func editorial_mood(spec: Dictionary) -> int:
	if not spec.has("press_mood") or not spec.get("procedural", false) or spec.get("roster", false) or spec.has("photo") or spec.has("scan"):
		return 0
	# O retrato de capa tem expressão neutra e luz de arena. A ficha
	# simples, sem pedido de imprensa, conserva a luz do estúdio.
	var mood := clampi(int(spec.press_mood), 0, 2)
	return 3 if mood == 0 and spec.has("press_side") else mood


## Ativa grupos de músculos juntos. A arcada desce e converge no foco.
## Ao sorrir, o zigomático puxa as comissuras e também ergue a bochecha.
## O selamento dos lábios acontece na malha, depois destas contrações.
static func _expression(values: Dictionary, mood: int) -> void:
	if mood == 1:
		values.sobr_incl = minf(1.7, values.sobr_incl + 1.24)
		values.sobr_y = maxf(-1.7, values.sobr_y - 0.94)
		values.sobr_dist = maxf(-1.6, values.sobr_dist - 0.57)
		values.sorriso = -0.43 + 0.22 * values.sorriso
		values.labio_s = maxf(-1.52, values.labio_s - 0.22)
		values.labio_i = maxf(-1.52, values.labio_i - 0.16)
		values.aperto = minf(0.96, values.aperto + 0.54)
	elif mood == 2:
		values.sorriso = 1.89 + 0.28 * values.sorriso
		values.malar_y = minf(1.6, values.malar_y + 0.82)
		values.sobr_y = minf(1.7, values.sobr_y + 0.44)
		values.aperto = minf(0.85, values.aperto + 0.36)


## Só números e cores. Executado no mesmo trabalhador da montagem clássica.
## Uma linha por vez em cada conta. Na primeira passada por uma soma sem tipo, o motor grava no próprio script os tipos
## que viu e só depois a função que resolve: outra linha que chegue no meio chama um endereço errado e o jogo fecha.
static var _turn := Mutex.new()
static var _mesh_turn := Mutex.new()
static var _ink_turn := Mutex.new()


static func recipe(spec: Dictionary, current: Dictionary = {}) -> Dictionary:
	_turn.lock()
	var out := _recipe(spec, current)
	_turn.unlock()
	return out


static func _recipe(spec: Dictionary, current: Dictionary) -> Dictionary:
	Bank.ready()
	var look: Dictionary = spec.look
	# As réguas do criador entram no fim, por cima da cabeça pronta. Contadas também nos traços, valeriam em dobro.
	var ruler: Dictionary = {}
	if look.has(Sculpt.FACE):
		ruler = Sculpt.pull(look[Sculpt.FACE], Sculpt.FACE)
		look = look.duplicate()
		look.erase(Sculpt.FACE)
		current = {}
	var person := int(look.get("semente", spec.seed))
	var age := int(spec.age)
	# A escolha de referências é fixa na idade adulta. O envelhecimento muda
	# pele e fios sem sortear uma mandíbula nova no aniversário.
	var f := current if age == 28 and not current.is_empty() else FaceGen.features(person, int(spec.eth), 28, look)
	f["eth"] = f.get("eth", int(spec.eth))
	var dna: Dictionary = f.dna
	var fem := bool(f.fem)
	# Corte, barba e fios acompanham a cabeça, que pode ter vindo de outro atleta.
	var head := int(look.get("rosto_semente", person))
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
	var pigment: Vector3 = scan.tone if scan.has("tone") else photo_skin(grooming.skin)
	var goal := _luma(pigment)
	var cap := _cap(head, grooming, goal)
	var beard := _whiskers(head, grooming)
	# Montagem da Oficina: o cabelo e a barba também podem ser os da foto de alguém.
	if int(look.get("rosto_corte", -1)) in Bank.haired():
		cap = int(look.rosto_corte)
	if not fem and int(look.get("rosto_pelos", -1)) in Bank.bearded():
		beard = int(look.rosto_pelos)
	var cut: Dictionary = PortraitView.STYLE_P[int(grooming.style)]
	var bp: Dictionary = FaceGen.BEARD_PARTS[clampi(int(grooming.beard), 0, FaceGen.BEARD_PARTS.size() - 1)]
	# Corte ou barba trocados na carreira voltam a seguir a ficha. Quando a
	# ficha não diz qual é, vale o que se viu na foto.
	var fresh: bool = scan.has("novo")
	# Corte e barba que o atleta tem na foto, enquanto a ficha for a dele.
	var own_cut: bool = fresh and (not look.has("hs") or scan.hs == int(grooming.style))
	var own_beard: bool = fresh and not fem and (not look.has("bd") or scan.bd == int(grooming.beard))
	if fresh:
		if own_cut:
			cap = scan.cap
			cut = {}
		if own_beard:
			beard = scan.beard
			bp = {}
	elif not scan.is_empty():
		if scan.cap > -2 and not look.has("hs"):
			cap = scan.cap
			cut = {}
		elif scan.cap >= 0 and scan.hs == int(grooming.style):
			cap = scan.cap
		if scan.beard > -2 and not look.has("bd") and not fem:
			beard = scan.beard
			bp = {}
		elif scan.beard >= 0 and scan.bd == int(grooming.beard) and beard >= 0:
			beard = scan.beard
	# Couro raspado: sombra dos fios na pele, mais forte quanto maior a máquina.
	var stubble_scalp := 0.0
	if cap < 0:
		stubble_scalp = clampf(float(cut.get("op", 0.0)) * 0.92, 0.0, 0.86)
		if cut.is_empty() and not fem:
			stubble_scalp = 0.05 + 0.10 * float(hash([head, "careca"]) % 100) / 100.0
		if own_cut:
			stubble_scalp = scan.couro
	elif int(cut.get("fd", 0)) >= 1:
		# Lado passado na máquina: no moicano a pele raspada fica à mostra.
		stubble_scalp = 0.42 if String((Bank.people[cap].cabeleira as Dictionary).get("tipo", "")) == "moicano" else 0.20
	if cap >= 0:
		# Lado sem fio na foto do doador: máquina baixa no homem, cabelo preso rente
		# na mulher. Sem isto sobra um topete em cima de uma careca.
		var bare := smoothstep(0.36, 0.56, float((Bank.people[cap].cabeleira as Dictionary).get("vazio", 0.0)))
		stubble_scalp = maxf(stubble_scalp, bare * (0.93 if fem else 0.66))
	var stubble := beard >= 0 and int(bp.get("tx", 1)) == 0
	var density := clampf(float(grooming.get("beard_dens", 1.0)) * float(bp.get("op", 0.92)), 0.35, 1.0)
	if stubble:
		density *= 0.62
	if own_beard:
		density = scan.fio
	var five := 0.0 if fem else clampf(0.10 + 0.55 * float(grooming.get("shadow", 0.2)), 0.0, 0.42) * (0.5 if beard >= 0 else 1.0)
	if own_beard:
		five = scan.sombra
	var beard_col := _rgb(grooming.beard_col)
	var brow_col := _rgb(grooming.brow_col)
	var hair_col := _rgb(grooming.hair)
	# Fio branco antes dos 36 é um ou outro na têmpora, não a cabeça inteira.
	var early := 1.0 - smoothstep(30.0, 42.0, float(age))
	if early > 0.0 and float(grooming.gray) > float(f.gray):
		hair_col = hair_col.lerp(_rgb(f.hair), 0.80 * early)
	var brow_ink := clampf(float(grooming.brow_dens), 0.0, 1.0)
	if not scan.is_empty():
		# A sobrancelha do doador já é a escolhida: pintar por cima só pesa.
		brow_ink *= 0.35
		if scan.has("hair") and cap == scan.cap and (own_cut or not fresh):
			hair_col = scan.hair
			brow_col = brow_col.lerp(hair_col, 0.5)
		if scan.has("fuzz") and beard == scan.beard and (own_beard or not fresh):
			beard_col = scan.fuzz
	var hair_mean := Vector3.ONE * 0.2
	if cap >= 0:
		var c: Array = Bank.people[cap].cabeleira.cor
		hair_mean = Vector3(c[0], c[1], c[2])
	var elders: Array = Bank.elders(fem)
	var old := int(elders[person % elders.size()]) if not elders.is_empty() else parts.x
	var recovery: Vector3i = spec.get("recovery", Vector3i.ZERO)
	var scar := Vector4.ZERO
	if f.get("scar", false):
		var point: Vector2 = f.get("scar_pos", Vector2.ZERO)
		scar = Vector4(float(f.get("scar_brow", 0.0)), point.x * 0.232, point.y * 0.21, 1.0)
	var mole: Vector2 = f.get("mole_pos", Vector2.ZERO)
	var lip := _rgb(grooming.get("lip_tint", Color.BLACK))
	var hues := HairShape.growth(hash([head, "subtom"]))
	pigment += Vector3(0.007 * hues.x, 0.004 * hues.y, -0.007 * hues.x)
	var iris := _rgb(f.eye)
	# Olho claro de verdade é acinzentado: a cor cheia da ficha parece lente.
	iris = iris.lerp(Vector3.ONE * _luma(iris) * 0.78, 0.60)
	if scan.has("iris") and not look.has("ed"):
		iris = scan.iris
	var values := _measures(morphology, f, dna, grooming, mass, fat, 0.92 if roster or look.get("rosto_forte", 0) == 1 else 0.50)
	# Montagem da Oficina com os traços marcados: cada escolha aparece de verdade.
	var bold := {}
	if int(look.get("rosto_forte", 0)) == 1:
		bold = Bold.press(values, f, dna, float(look.get("fm", 0.0)))
	if not scan.is_empty():
		for key: String in scan.values:
			values[key] = scan.values[key]
	var ink := {}
	for k in ["fem", "eth", "ink_seed", "body_tat", "tattoo", "age", "skin_i", "ink_options", "ink_free"]:
		if grooming.has(k):
			ink[k] = grooming[k]
	var params := {
		"ink": ink,
		"parts": parts, "cap": cap, "whiskers": beard, "elder": old,
		"values": values, "own": 0.0 if not scan.is_empty() else (0.62 if roster else 0.94),
		"pose": Vector2(rng.randf_range(-0.085, 0.085), rng.randf_range(-0.022, 0.022)),
		"pigment": pigment, "iris": iris, "hair": hair_col, "hair_mean": hair_mean,
		"beard": Vector4(beard_col.x, beard_col.y, beard_col.z, density),
		"lip_shave": 1.0 if float(bp.get("mu", 1)) <= 0.0 else 0.0,
		"brow_tone": Vector4(brow_col.x, brow_col.y, brow_col.z, brow_ink),
		"lip_color": Vector4(lip.x, lip.y, lip.z, float(grooming.get("lip_tint_k", 0.0)) * lerpf(0.42, 0.85, smoothstep(0.2, 0.6, goal)) if fem else 0.0),
		"fuzz": Vector4(stubble_scalp, five, 0.0 if own_cut else clampf(float(grooming.gray) * (1.0 - 0.65 * early) + 0.25 * mature, 0.0, 1.0), float(hash([head, "fios"]) % 997) / 997.0),
		"marks": Vector4(0.85 if f.get("freckles", false) else 0.0, 0.501 + mole.x * 0.225, 0.445 + 0.165 * mole.y if f.get("mole", false) else -1.0, 0.95 * mature),
		"scar_track": scar,
		"optics": Vector4(grooming.skin_gloss, grooming.skin_flush, grooming.skin_roughness, grooming.skin_transmission),
		"key_light": Vector4(rng.randf_range(-0.22, 0.22), rng.randf_range(0.975, 1.03), rng.randf_range(-0.03, 0.06), 0.0),
		"lids": Vector4(clampf(float(f.get("under_line", 0.0)) * 0.8 + 0.5 * mature + float(bold.get("olheira", 0.0)), 0.0, 1.0), clampf(morphology.canthus.z, 0.0, 1.0),
			clampf(float(f.get("cauli", 0.0)), 0.0, 1.0), float(dna.density)),
		"healing": Vector3(recovery),
		"garment": _rgb(spec.get("gear", Color("16161a"))), "trim": _rgb(spec.get("trim", Color("b52735"))),
		"planes": Vector4(morphology.canthus.z, morphology.nasal_root.y, morphology.cheekbone.w, values.bochecha),
		"mentum": Vector4(morphology.mandible.z, morphology.jaw_plane.z, float(bold.get("furo", morphology.jaw_plane.w)), morphology.jaw_plane.y),
		"landmarks": morphology.landmarks, "physique": Vector4(mass, muscle, dna.cuts, fat), "solta": not bold.is_empty(),
	}
	var key := String(spec.get("scan", ""))
	if scan.has("novo") and Likeness.has(key):
		params["feicao"] = Likeness.points(key)
		params["tracos"] = key
	# Apenas na composição de fictícios. A leve rotação usa a profundidade
	# da malha. A íris acompanha o olhar em direção ao outro canto do cartaz.
	if not roster and scan.is_empty():
		var mood := editorial_mood(spec)
		_expression(values, mood)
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
		# Máquina baixa tem uma faixa de pigmento contínua. A opção
		# raspada rente continua mostrando a pele entre os fios.
		if cap < 0 and cut.get("tx", "") == "dots" and not cut.has("stubble"):
			params.fuzz.x = lerpf(0.82, 0.96, smoothstep(0.53, 0.93, float(cut.get("op", 0.6))))
	if not roster and scan.is_empty():
		_whole_person(params, look, fem, age, grooming, early)
		values = params.values
	if not ruler.is_empty():
		_rule(params, ruler)
	params["orientation"] = Vector4(params.pose.x, params.pose.y, values.get("sorriso", 0.0), values.get("aperto", 0.0))
	params["body"] = Bodies.recipe(person, f, look, params, age)
	# O pescoço da cabeça vai ao encontro do pescoço do corpo escolhido.
	if not params.body.is_empty() and not params.has("pessoa"):
		values["pescoco"] = clampf(lerpf(float(values.pescoco), (Bodies.neck_of(params.body) - 0.2295) / 0.028, 0.72), -2.2, 1.6)
	return params


## As réguas de rosto do criador (`Sculpt`), na montagem e na foto de uma pessoa. Puxam bem mais que o sorteio, então a
## malha passa pela conta que abre os triângulos virados (`solta`).
static func _rule(params: Dictionary, ruler: Dictionary) -> void:
	var values: Dictionary = params.values
	var ends: Dictionary = ruler.get("medida", {})
	if ends.has("olho_dist"):
		params["olhos_antes"] = float(values.get("olho_dist", 0.0))
	for key: String in ends:
		values[key] = lerpf(float(values.get(key, 0.0)), float(ends[key][0]), float(ends[key][1]))
	var marks: Dictionary = ruler.get("marca", {})
	params.lids.x = clampf(float(params.lids.x) + float(marks.get("olheira", 0.0)), 0.0, 1.0)
	params.mentum.z = clampf(float(params.mentum.z) + float(marks.get("furo", 0.0)), 0.0, 1.0)
	params["solta"] = true


## A cabeça 3D mede o retrato pela distância das pupilas. Aqui elas voltam, só para servir de régua, à distância de
## antes de o jogador afastar os olhos: pela de agora, chegar os olhos para perto aumentava a cabeça inteira.
static func ruler_mesh(params: Dictionary, mesh: PackedVector2Array) -> PackedVector2Array:
	if not params.has("olhos_antes") or mesh.size() <= 473:
		return mesh
	var before := params.duplicate()
	before.values = params.values.duplicate()
	before.values["olho_dist"] = params.olhos_antes
	var was := mesh_of(before)
	var mid := (mesh[468] + mesh[473]) * 0.5
	var k := was[468].distance_to(was[473]) / maxf(1.0, mesh[468].distance_to(mesh[473]))
	var out := mesh.duplicate()
	for id: int in [468, 473]:
		out[id] = mid + (mesh[id] - mid) * k
	return out


## Troca a montagem de doadores pela foto da pessoa reservada para o atleta.
## Rosto, corte, barba e luz são os dela. A ficha só acrescenta o que a carreira
## faz: idade, fios brancos, cicatriz, lesão, tatuagem e a expressão de imprensa.
static func _whole_person(params: Dictionary, look: Dictionary, fem: bool, age: int, grooming: Dictionary, early: float) -> void:
	var code := int(look.get(Choice.FIELD, -1))
	var id := Choice.first_of(code)
	if not People.has(id, fem):
		return
	var other := Choice.second_of(code)
	var who: Dictionary = People.people[id]
	var years := float(who.idade)
	var mature := clampf((age - maxf(30.0, years + 2.0)) / 24.0, 0.0, 1.0)
	if not People.has(other, fem):
		other = -1
	params["pessoa"] = {"id": id, "other": other, "mouth": other >= 0 and who.barba == People.people[other].barba, "flip": bool(code & 1), "tom": who.tom, "fio": who.fio, "tinta": Vector4.ZERO,
		"grisalho": {"gray": 0.0, "graying dark": 0.45}.get(who.cor, 1.0) * clampf(float(grooming.gray) * (1.0 - 0.65 * early) + 0.22 * mature, 0.0, 1.0)}
	if int(look.get("rosto", 0)) == FaceDesign.PHOTO:
		# Na Oficina dá para tingir o cabelo e mudar o tom de pele da pessoa escolhida.
		if int(look.get("tinge", 0)) == 1:
			var ink: Vector3 = params.hair
			params.pessoa.tinta = Vector4(ink.x, ink.y, ink.z, 0.92)
		if int(look.get("pele_propria", 0)) == 0:
			params.pigment = who.tom
	else:
		params.pigment = who.tom
	params.marks = Vector4(0.0, 0.0, -1.0, 0.92 * mature)
	params.pose = Vector2.ZERO
	params.erase("eye_focus")
	var mood := int(params.key_light.w)
	var values := {}
	if mood in [1, 2]:
		for key in ["sobr_incl", "sobr_y", "sobr_dist", "sorriso", "labio_s", "labio_i", "aperto", "malar_y"]:
			values[key] = 0.0
		_expression(values, mood)
		for key: String in values:
			values[key] = float(values[key]) * (0.62 if mood == 1 else 0.50)
	params.values = values


## Imagens usadas por um retrato, decodificadas na thread da fila. Miniaturas
## recebem uma redução: abrir a textura cheia para 144 px só gasta memória.
static func load_pages(_fem: bool, params: Dictionary = {}, px := 512) -> Dictionary:
	if params.is_empty():
		return {}
	var side := Bank.tile if px > 256 else (512 if px > 144 else 320)
	var pages := {}
	# Várias linhas abrem páginas ao mesmo tempo. Com tipo em cada conta, não há o que o motor gravar na primeira passada.
	var marks: Vector4 = params.marks
	var cap: int = params.get("cap", -1)
	var whiskers: int = params.get("whiskers", -1)
	if params.has("pessoa"):
		var who: Dictionary = People.people[params.pessoa.id]
		pages["base_map"] = People.image(who.foto, side)
		pages["parts_map"] = People.image(who.marca)
		if int(params.pessoa.other) >= 0:
			pages["second_map"] = People.image(People.people[params.pessoa.other].foto, side)
		if marks.w > 0.01:
			pages["age_map"] = Bank.image(Bank.people[params.elder].pele, side)
		return pages
	var cache := {}
	var p: Vector4i = params.parts
	var names := ["base_map", "eyes_map", "nose_map", "mouth_map"]
	for i in 4:
		if not cache.has(p[i]):
			cache[p[i]] = Bank.image(Bank.people[p[i]].pele, side)
		pages[names[i]] = cache[p[i]]
	if marks.w > 0.01:
		pages["age_map"] = Bank.image(Bank.people[params.elder].pele, side)
	if cap >= 0:
		pages["hair_map"] = Bank.image(Bank.people[cap].cabelo, side)
	if whiskers >= 0:
		pages["beard_map"] = Bank.image(Bank.people[whiskers].barba, side)
	if params.has("tracos"):
		pages["tracos"] = PortraitTraits.image(params.tracos)
	pages.merge(Bodies.pages(params.body, px))
	return pages


static func ink_for(params: Dictionary) -> Image:
	_ink_turn.lock()
	var out := Bodies.ink(params)
	_ink_turn.unlock()
	return out


## Tatuagens do rosto e da cabeça na cabeça média, para os shaders do rosto.
static func face_ink_for(params: Dictionary) -> Image:
	if (params.ink.get("ink_free", []) as Array).is_empty():
		return null
	_ink_turn.lock()
	var out := InkSkin.face_sheet(RigInk.for_face(params.ink), clampf(float(params.ink.get("skin_i", 3.0)) / 9.0, 0.0, 1.0))
	_ink_turn.unlock()
	return out


## Malha e materiais do retrato, para um SubViewport de `px` pixels.
static func draw_at(px: int, params: Dictionary, pages: Dictionary) -> Control:
	var view: Control = Person.new() if params.has("pessoa") else Head.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set(&"params", params)
	view.set(&"pages", pages)
	view.set(&"framing", FRAMING)
	view.call(&"build", px)
	return view


static func mesh_of(params: Dictionary) -> PackedVector2Array:
	_mesh_turn.lock()
	var out: PackedVector2Array = People.mesh_of(params) if params.has("pessoa") else Bank.mesh_of(params)
	_mesh_turn.unlock()
	return out
