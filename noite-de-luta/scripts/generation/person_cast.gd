extends RefCounted
## Escolhe a pessoa fotografada (PersonBank) que mais se parece com a ficha do
## atleta: origem, tom de pele, corte e cor do cabelo, barba, idade e porte.
## Cada pessoa serve a um atleta só na carreira. A reserva fica em PortraitCast.

const People := preload("res://scripts/generation/person_bank.gd")

## Campo do visual salvo: número da pessoa vezes dois, mais um quando espelhada.
## Acima do bit 14 vem a segunda pessoa, mais um, de quem os traços do centro do
## rosto são emprestados quando a origem já não tem ninguém livre.
const FIELD := "gente"
const SECOND := 14

## Cortes que se confundem na foto, com o custo de trocar um pelo outro.
## Fora daqui a troca custa `FAR`.
const FAR := 5.0
const NEAR := {
	"careca": {"raspado": 1.1, "ralo": 1.6},
	"raspado": {"careca": 1.1, "curto": 1.2, "crespo": 1.6, "ralo": 1.5},
	"curto": {"raspado": 1.2, "social": 0.6, "topete": 0.9, "franja": 1.1, "ralo": 1.4, "crespo": 2.4},
	"social": {"curto": 0.6, "topete": 0.7, "franja": 1.3, "medio": 1.4},
	"topete": {"social": 0.7, "curto": 0.9, "franja": 1.0, "medio": 1.3, "moicano": 2.0, "cacho": 2.4},
	"franja": {"curto": 1.1, "topete": 1.0, "social": 1.3, "medio": 1.4, "cacho": 2.2},
	"medio": {"social": 1.4, "topete": 1.3, "franja": 1.4, "longo": 1.2, "mullet": 1.6, "preso": 2.2, "cacho_longo": 2.2},
	"longo": {"medio": 1.2, "preso": 1.4, "cacho_longo": 1.6, "mullet": 1.7},
	"preso": {"longo": 1.4, "medio": 2.0, "tranca": 2.0, "cacho_longo": 2.0},
	"mullet": {"medio": 1.4, "longo": 1.7, "topete": 1.9, "curto": 2.2, "moicano": 1.9},
	"moicano": {"topete": 1.6, "curto": 2.0, "raspado": 2.4, "mullet": 2.0},
	"ralo": {"raspado": 1.1, "careca": 1.4, "curto": 1.2},
	"cacho": {"cacho_medio": 0.8, "crespo": 1.3, "topete": 1.9, "franja": 1.9, "medio": 2.0},
	"cacho_medio": {"cacho": 0.8, "cacho_longo": 1.0, "afro": 1.6, "medio": 1.7},
	"cacho_longo": {"cacho_medio": 0.9, "longo": 1.6, "afro": 1.9, "preso": 1.8},
	"crespo": {"raspado": 1.3, "cacho": 1.4, "afro": 1.6, "twists": 1.3},
	"afro": {"crespo": 1.4, "cacho_medio": 1.6, "twists": 1.6},
	"twists": {"crespo": 1.3, "locs": 1.2, "afro": 1.6, "tranca": 1.9},
	"locs": {"twists": 1.3, "tranca": 1.6, "preso": 2.4},
	"tranca": {"locs": 1.7, "twists": 1.9, "preso": 1.6},
}
## Barbas, da mais curta para a mais longa, e as que não fecham o rosto.
const BEARD_NEAR := {
	"limpo": {"sombra": 0.9, "bigode": 2.2, "cavanhaque": 2.6},
	"sombra": {"limpo": 0.9, "curta": 1.0, "cavanhaque": 1.6, "bigode": 1.9},
	"curta": {"sombra": 1.0, "cheia": 0.9, "cavanhaque": 1.5, "sem_bigode": 1.7},
	"cheia": {"curta": 0.9, "longa": 0.9, "sem_bigode": 1.7},
	"longa": {"cheia": 0.9, "curta": 2.0, "sem_bigode": 2.0},
	"cavanhaque": {"sombra": 1.6, "curta": 1.4, "bigode": 1.4},
	"bigode": {"sombra": 1.7, "cavanhaque": 1.3, "limpo": 2.2},
	"sem_bigode": {"cheia": 1.4, "curta": 1.4, "longa": 1.8, "cavanhaque": 2.0},
}
## Vizinhança entre as origens de FaceGen, de 0 a 1. A própria vale 1.
const KIN := {
	0: {1: 0.9, 13: 0.8, 15: 0.9, 14: 0.5}, 1: {0: 0.9, 13: 0.75, 15: 0.8, 14: 0.75, 2: 0.7}, 2: {1: 0.65, 14: 0.75, 16: 0.65, 17: 0.55, 3: 0.55, 4: 0.55},
	3: {17: 0.9, 16: 0.75, 2: 0.6, 9: 0.4}, 4: {6: 0.6, 5: 0.65, 2: 0.55, 12: 0.35}, 5: {4: 0.75, 12: 0.4, 11: 0.4},
	6: {4: 0.6, 7: 0.45, 10: 0.5, 17: 0.45}, 7: {21: 0.85, 19: 0.75, 10: 0.45, 6: 0.4, 20: 0.4}, 8: {18: 0.6, 12: 0.5}, 9: {3: 0.5, 16: 0.4, 10: 0.35, 2: 0.3},
	10: {6: 0.6, 21: 0.6, 7: 0.55, 19: 0.55}, 11: {20: 0.5, 12: 0.6, 4: 0.4, 5: 0.4}, 12: {8: 0.6, 11: 0.6, 4: 0.35, 5: 0.35}, 13: {0: 0.8, 1: 0.8, 14: 0.7, 15: 0.6},
	14: {1: 0.8, 13: 0.75, 2: 0.8, 16: 0.65}, 15: {0: 0.95, 1: 0.8, 13: 0.55}, 16: {14: 0.7, 3: 0.7, 2: 0.65, 17: 0.55}, 17: {3: 0.9, 16: 0.6, 2: 0.6, 6: 0.4},
	18: {8: 0.65, 16: 0.4, 12: 0.4}, 19: {7: 0.85, 21: 0.8, 10: 0.5}, 20: {7: 0.6, 11: 0.6, 19: 0.45}, 21: {7: 0.9, 19: 0.8, 10: 0.5},
}


## Família do corte da ficha. Os mesmos nomes marcam as fotos do banco.
static func cut_kind(style: int, balding := false) -> String:
	var cut: Dictionary = PortraitView.STYLE_P[clampi(style, 0, PortraitView.STYLE_P.size() - 1)]
	if cut.is_empty() or style == FaceGen.H_BALD or cut.has("stubble"):
		return "careca"
	var tx := String(cut.get("tx", ""))
	var bk := String(cut.get("bk", ""))
	var fr := String(cut.get("fr", ""))
	var top := float(cut.get("tp", 0.1))
	if tx == "dots":
		return "raspado"
	if tx in ["braid", "braid_zig"] or bk == "braids" or fr in ["dutch", "braid_locks"]:
		return "tranca"
	if tx == "locs" or bk in ["dreads", "dread_bun"]:
		return "locs" if bk != "" else "twists"
	if fr in ["twists", "locs_top", "sponge"]:
		return "twists"
	if int(cut.get("sp", 0)) == 4:
		return "moicano"
	if bk in ["mullet", "rattail"]:
		return "mullet"
	if bk in ["bun", "bun_low", "knot", "pony", "puff", "puffs2"]:
		return "preso"
	if bk == "curly_long":
		return "cacho_longo"
	if bk in ["long", "long_short"]:
		return "cacho_longo" if tx == "curl" else "longo"
	if tx == "waves":
		return "raspado"
	if tx == "coil":
		return "afro" if bk in ["afro", "afro_curl"] or top >= 0.28 else "crespo"
	if tx == "curl":
		return "cacho_medio" if top >= 0.28 or float(cut.get("sb", 0.0)) >= 0.14 else "cacho"
	if balding:
		return "ralo"
	if float(cut.get("sb", 0.0)) >= 0.12 or fr == "curtain":
		return "medio"
	if fr in ["fringe", "crop", "edgar", "side_fringe", "side_fringe_long", "curl_fringe"]:
		return "franja"
	if fr in ["quiff", "pomp"] or int(cut.get("sp", 0)) in [2, 5] or top >= 0.16:
		return "topete"
	if fr == "part" or float(cut.get("gl", 0.0)) > 0.0 or top >= 0.12:
		return "social"
	return "curto"


static func beard_kind(beard: int) -> String:
	if beard <= 0 or beard >= FaceGen.BEARD_PARTS.size():
		return "limpo"
	var p: Dictionary = FaceGen.BEARD_PARTS[beard]
	var ln := float(p.get("ln", 0.0))
	var sides := maxf(float(p.get("sd", 0.0)), float(p.get("jw", 0.0)))
	if int(p.get("tx", 1)) == 0 or float(p.get("op", 0.9)) < 0.5:
		return "sombra"
	if sides < 0.5:
		return "cavanhaque" if float(p.get("cn", 0.0)) >= 0.45 or float(p.get("so", 0.0)) >= 0.6 else "bigode"
	if int(p.get("mu", 0)) == 0:
		return "sem_bigode"
	return "longa" if ln >= 0.30 else ("cheia" if ln >= 0.12 else "curta")


## O que a escolha compara. Vale para qualquer idade: o rosto é o dos 28 anos,
## como no resto do estúdio, para a pessoa não trocar no aniversário.
static func wish(f: Dictionary, age: int, kg: float) -> Dictionary:
	var cut := cut_kind(int(f.style), bool(f.get("balding", false)))
	var beard := "limpo" if f.fem else beard_kind(int(f.beard))
	return {"fem": bool(f.fem), "eth": int(f.get("eth", 1)), "cut": cut, "cuts": NEAR.get(cut, {}), "beard": beard, "beards": BEARD_NEAR.get(beard, {}),
		"root": sqrt(f.hair.get_luminance()), "age": float(age), "kg": kg, "span": 10.0 if f.fem else 14.0}


## Cortes e barbas que dizem ao desenho o que a foto mostra. O primeiro de cada
## família é o mais comum. Mulher e homem usam o mesmo catálogo.
const STYLE_FOR := {
	"careca": [FaceGen.H_BALD], "raspado": [FaceGen.H_BUZZ, FaceGen.H_BUZZ_FADE, FaceGen.H_BUZZ_HIGH], "curto": [FaceGen.H_CREW, FaceGen.H_SHORT, FaceGen.H_SKIN_FADE],
	"social": [FaceGen.H_PART, FaceGen.H_SLICK, FaceGen.H_IVY, FaceGen.H_CLASSIC], "topete": [FaceGen.H_QUIFF, FaceGen.H_TEXT_QUIFF, FaceGen.H_MESSY], "franja": [FaceGen.H_CROP, FaceGen.H_TEXT_FRINGE],
	"medio": [FaceGen.H_MIDPART, FaceGen.H_CURTAIN, FaceGen.H_FLOW], "longo": [FaceGen.H_LONG, FaceGen.H_SHOULDER], "preso": [FaceGen.H_BUN, FaceGen.H_BUN_UNDERCUT], "mullet": [FaceGen.H_MULLET],
	"moicano": [FaceGen.H_FAUX_HAWK], "ralo": [FaceGen.H_COMB_OVER], "cacho": [FaceGen.H_CURLY_FADE, FaceGen.H_CURLY], "cacho_medio": [FaceGen.H_MED_CURLS], "cacho_longo": [FaceGen.H_LONG_CURLY],
	"crespo": [FaceGen.H_SHORT_AFRO], "afro": [FaceGen.H_AFRO], "twists": [FaceGen.H_TWISTS, FaceGen.H_SHORT_LOCS], "locs": [FaceGen.H_DREADS], "tranca": [FaceGen.H_CORNROWS, FaceGen.H_FADE_ROWS],
}
const STYLE_FOR_WOMAN := {"preso": [FaceGen.H_PONYTAIL, FaceGen.H_LOW_BUN], "tranca": [FaceGen.H_BRAIDS, FaceGen.H_CORNROWS], "medio": [FaceGen.H_MIDPART]}
const BEARD_FOR := {"limpo": 0, "sombra": 1, "curta": 2, "cheia": 3, "longa": 9, "cavanhaque": 4, "bigode": 5, "sem_bigode": 6}
## Cor pedida na foto e as cores do catálogo que servem a ela, a principal na frente.
const HAIR_FOR := {
	"black": [0, 10, 14], "dark brown": [1, 14, 0], "brown": [2, 15, 1, 8], "light brown": [3, 16, 15], "dirty blonde": [4, 9, 16], "blonde": [5, 12, 17, 4],
	"bleached platinum blonde": [7, 19, 17], "ginger red": [6, 18, 8], "gray": [], "graying dark": [],
}

static var _groups: Dictionary = {}
static var _guard := Mutex.new()


static func first_of(code: int) -> int:
	return -1 if code < 0 else (code >> 1) & ((1 << (SECOND - 1)) - 1)


static func second_of(code: int) -> int:
	return -1 if code < 0 else (code >> SECOND) - 1


static func pack(id: int, flip: bool, other := -1) -> int:
	return id * 2 + int(flip) + ((other + 1) << SECOND)


## Pessoas do sorteio, por sexo e origem.
static func group(fem: bool, eth: int) -> PackedInt32Array:
	_guard.lock()
	if _groups.is_empty():
		for sex in 2:
			for e in FaceGen.ETH_COUNT:
				_groups[Vector2i(sex, e)] = PackedInt32Array()
			for id in People.ids(sex == 1):
				var key := Vector2i(sex, int(People.people[id].eth))
				var list: PackedInt32Array = _groups[key]
				list.append(id)
				_groups[key] = list
	var out: PackedInt32Array = _groups.get(Vector2i(int(fem), eth), PackedInt32Array())
	_guard.unlock()
	return out


static func _far(near: Dictionary, a: String, b: String) -> float:
	return 0.0 if a == b else float((near.get(a, {}) as Dictionary).get(b, FAR))


## Quanto custa dar esta pessoa a este atleta. O corte e a barba pesam menos,
## porque o desenho passa a seguir a foto; país, tom, idade e porte não mudam.
static func cost(want: Dictionary, who: Dictionary) -> float:
	var score := absf(float(who.luz) - float(want.tone)) * 15.0
	if who.nat != want.nat:
		score += 1.4
	var cut: String = who.corte
	if cut != want.cut:
		score += 0.55 * float(want.cuts.get(cut, FAR)) * float(want.get("firm", 1.0))
	var beard: String = who.barba
	if beard != want.beard:
		score += 0.55 * float(want.beards.get(beard, FAR)) * float(want.get("firm", 1.0))
	score += absf(float(want.root) - float(who.raiz)) * 3.0 * float(want.get("firm", 1.0))
	var gap := float(who.idade) - float(want.age)
	score += maxf(0.0, absf(gap) - 3.0) * (0.20 if gap > 0.0 else 0.10)
	# Peso pesado tem cara e pescoço de peso pesado: longe demais da balança, a foto desmente a ficha.
	var kg := absf(float(who.kg) - float(want.kg))
	return score + kg / float(want.span) + maxf(0.0, kg - 18.0) * 0.12


## Escolhe entre os livres. `used` tem o número de cada pessoa já entregue e
## `pairs` as combinações. Devolve -1 quando o banco não serve a este atleta.
static func choose(want: Dictionary, person: int, used: Dictionary, pairs: Dictionary) -> int:
	if not People.ready():
		return -1
	var eth := int(want.eth)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "gente"])
	var near: Array = (KIN.get(eth, {}) as Dictionary).keys()
	near.sort_custom(func(a: int, b: int) -> bool: return KIN[eth][a] > KIN[eth][b])
	var circles := [[eth]]
	var close := near.filter(func(e: int) -> bool: return float(KIN[eth][e]) >= 0.75)
	if not close.is_empty():
		circles.append(close)
	for circle: Array in circles:
		var best := -1
		var least := INF
		for e: int in circle:
			for id in group(want.fem, e):
				if used.has(id):
					continue
				var score := cost(want, People.people[id]) + rng.randf() * 0.8
				if score < least:
					least = score
					best = id
		# Um vizinho de outra origem só entra se o tom também combina.
		if best >= 0 and (e_same(circle, eth) or least < 6.0):
			return pack(best, rng.randf() < 0.5)
	return _pair(want, rng, used, pairs, [eth] + near)


static func e_same(circle: Array, eth: int) -> bool:
	return circle.size() == 1 and int(circle[0]) == eth


## Origem esgotada. O atleta recebe uma pessoa que não existe em outro lugar: a
## cabeça, o cabelo e os ombros de alguém com os olhos, o nariz e a boca de
## outro, os dois da mesma origem e com a pele próxima.
static func _pair(want: Dictionary, rng: RandomNumberGenerator, used: Dictionary, pairs: Dictionary, order: Array) -> int:
	var list := PackedInt32Array()
	for e: int in order:
		list.append_array(group(want.fem, e))
		# Outra origem só entra quando as combinações da própria acabam.
		var code := _blend(want, rng, used, pairs, list) if list.size() > 1 else -1
		if code >= 0:
			return code
	return -1


static func _blend(want: Dictionary, rng: RandomNumberGenerator, used: Dictionary, pairs: Dictionary, list: PackedInt32Array) -> int:
	# Quem já emprestou a cabeça muitas vezes espera a vez dos outros. Bastam as
	# melhores cabeças: comparar todos com todos custa caro no celular.
	var heads := []
	for a in list:
		heads.append([cost(want, People.people[a]) + 3.0 * int(used.get(a, 0)) + rng.randf(), a])
	heads.sort()
	var best := -1
	var least := INF
	for i in heads.size():
		var a := int(heads[i][1])
		if i >= 10 and best >= 0:
			break
		var who: Dictionary = People.people[a]
		var beards: Dictionary = BEARD_NEAR.get(who.barba, {})
		for b in list:
			if a == b or pairs.has(Vector2i(a, b)):
				continue
			var lent: Dictionary = People.people[b]
			var score: float = heads[i][0] + absf(float(lent.luz) - float(who.luz)) * 22.0 + 0.8 * int(pairs.get(b, 0)) + rng.randf()
			# Luz de lados opostos, ou bigode num rosto só, deixa uma mancha acesa em volta da boca e dos olhos.
			score += 9.0 * sqrt((lent.sombra_lado as Vector4).distance_squared_to(who.sombra_lado) + (lent.sombra_boca as Vector4).distance_squared_to(who.sombra_boca))
			if lent.barba != who.barba:
				score += 1.2 * float(beards.get(lent.barba, FAR))
			if score < least:
				least = score
				best = pack(a, int(used.get(a, 0)) % 2 == 1, b)
	return best


static func mark(used: Dictionary, pairs: Dictionary, code: int) -> void:
	var a := first_of(code)
	var b := second_of(code)
	if a < 0:
		return
	used[a] = int(used.get(a, 0)) + 1
	if b >= 0:
		pairs[Vector2i(a, b)] = true
		pairs[b] = int(pairs.get(b, 0)) + 1


## Até onde um corte ou uma barba ainda é vizinho do que a foto mostra.
const KEEP := 1.25


## O desenho 2D, o 3D e o texto da ficha passam a mostrar o corte, a barba e a
## cor de cabelo que se veem na foto.
static func dress(f: Fighter, face: Dictionary, person: int) -> void:
	var who: Dictionary = People.people[first_of(int(f.look[FIELD]))]
	var cut := String(who.corte)
	var style := int(face.style)
	# O personagem do mundo fictício fica com o cabelo e a barba do atleta quando a foto mostra algo vizinho.
	var firm := f.look.has(VisualIdentity.BORN)
	var kind := cut_kind(style, bool(face.get("balding", false)))
	if kind != cut and not (firm and float((NEAR.get(kind, {}) as Dictionary).get(cut, FAR)) <= KEEP):
		var list: Array = STYLE_FOR_WOMAN.get(cut, STYLE_FOR[cut]) if f.is_female() else STYLE_FOR[cut]
		style = int(list[posmod(hash([person, "corte"]), list.size())])
	f.look["hs"] = style
	if not f.is_female():
		var beard := int(face.beard)
		var grown := beard_kind(beard)
		var same := grown == String(who.barba) or (firm and float((BEARD_NEAR.get(grown, {}) as Dictionary).get(who.barba, FAR)) <= KEEP)
		f.look["bd"] = beard if same else int(BEARD_FOR[who.barba])
	var colors: Array = HAIR_FOR.get(who.cor, [])
	if not colors.is_empty() and int(face.hair_i) not in colors and not (firm and absf(float(who.raiz) - sqrt((face.hair as Color).get_luminance())) < 0.09):
		f.look["hc"] = int(colors[0])
