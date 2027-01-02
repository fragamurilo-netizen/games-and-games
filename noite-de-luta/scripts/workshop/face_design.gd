class_name FaceDesign
extends RefCounted
## O rosto de um atleta numa ficha que dá para guardar, misturar e levar para outro. São três jeitos: a foto
## inteira de uma pessoa fictícia do banco (PersonBank), a montagem com a cabeça, os olhos, o nariz e a boca de
## gente diferente (FaceBank) e o desenho do jogo. As réguas do criador (`Sculpt`, aqui com `r_` na frente) valem nos
## três. Os traços de lista, só na montagem e no desenho. Quem é foto e troca de corte ou de barba vira montagem:
## o cabelo da foto não sai dela.
##
## Aplicado, mora no visual do atleta. `rosto` diz o jeito (PHOTO, BUILT, DRAWN) e os outros campos são os
## mesmos que o editor clássico mexe: o retrato, o desenho 2D e a cabeça da luta 3D leem de um lugar só. O corpo
## continua o dele, mesmo quando a cabeça veio de outro (`rosto_semente`).

const People := preload("res://scripts/generation/person_bank.gd")
const Heads := preload("res://scripts/generation/face_bank.gd")
const Cast := preload("res://scripts/generation/person_cast.gd")
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Casting := preload("res://scripts/generation/portrait_cast.gd")

const PHOTO := 1
const BUILT := 2
const DRAWN := 3
const MODES := {"foto": PHOTO, "montagem": BUILT, "desenho": DRAWN}
const OPEN := ["montagem", "desenho"]
const DONORS := ["cabeca", "olhos", "nariz", "boca"]
const AXES := ["width", "length", "jaw", "chin", "cheek", "asym", "eyes", "spacing", "lid", "slant", "orbit", "brow", "brow_gap",
	"nose", "bridge", "tip", "mouth", "lips", "density", "volume", "growth", "ears"]
## Escolhas de lista e réguas com o mesmo nome no visual do atleta.
const PICKS := ["fs", "cn", "ex", "es", "bw", "ey", "het", "ns", "mt", "hs", "hc", "hair_taper", "hair_tint", "er", "marks"]
const SLIDES := ["sk", "fm", "bt", "deviation", "gris", "cauliflower"]
const HIS := ["bd", "beard_edge", "beard_silver", "stubble_tone"]
const HERS := ["lp", "mk", "sd"]
const RULE := "r_"
## O nome do grupo das réguas na tabela e o da ficha, quando não é o mesmo.
const RULE_GROUP := {"Rosto": "Formato"}
## O que a semente da cabeça já dá sozinha. Igual ao dela, o campo fica solto: o rosto copiado envelhece e se
## acomoda como o de quem ele veio, sem virar "traço escolhido à mão".
const FREE := ["fs", "cn", "ex", "es", "bw", "ey", "het", "ns", "mt", "er", "hc", "bt", "deviation", "freckle", "gris", "cauliflower", "marks", "lp", "mk", "sd"]
## Os traços que o retrato de estúdio tira do rosto dos 28 anos.
const BONES := ["fs", "cn", "es", "ey", "het", "ns", "mt", "er", "deviation", "freckle", "marks"]
## O que a foto de um atleta real mediu. Outro rosto não herda nada disto.
const MEASURED := ["fx", "fxf", "geo", "tm", "pm", "ps", "molde", "m3d", "scan", "scanb", "scanh", "sc", "sl", "gr"]
## Origem do banco de cabeças e a mais próxima das do gerador de rostos.
const ROOTS := {"euro": 1, "medi": 2, "lati": 4, "afro": 7, "asia": 8, "suda": 9, "ocea": 11}

static var _fields: Array = []
static var _tiles := {}


static func _crowd() -> int:
	return People.people.size() if People.ready() else 0


static func _heads() -> int:
	return Heads.people.size() if Heads.ready() else 0


static func _photo(d: Dictionary) -> bool:
	return d.get("tipo") == "foto"


static func _skin_open(d: Dictionary) -> bool:
	return not _photo(d) or bool(d.get("pele_propria", false))


static func _dye_open(d: Dictionary) -> bool:
	return not _photo(d) or bool(d.get("tinge", false))


static func _list(names: Array) -> Array:
	return range(names.size()).map(func(i: int) -> Array: return [i, names[i]])


static func fields() -> Array:
	if _fields.is_empty():
		_fields = _who() + _shape() + _eyes() + _nose() + _mouth() + _chin() + _ears() + _skin() + _hair() + _beard() + _paint()
	return _fields


## As réguas deste grupo, na ordem da tabela.
static func _rules(group: String) -> Array:
	var out := []
	for row: Array in Sculpt.FACE_ROWS:
		if RULE_GROUP.get(row[2], row[2]) == group:
			out.append(DesignSpec.num(RULE + String(row[0]), row[1], -1.0, 1.0, 0.0, group, "", 0.01))
	return out


static func _who() -> Array:
	var D := DesignSpec
	var g := "Pessoa"
	var out := [
		D.always(D.pick("tipo", "Jeito", [["foto", "Foto"], ["montagem", "Montagem"], ["desenho", "Desenho"]], "foto", g)),
		D.loose(D.always(D.pick("sexo", "Atleta", [["m", "Homem"], ["f", "Mulher"]], "m", g))),
		D.when(D.always(D.person("pessoa", "Pessoa", "gente", _crowd, 0, g)), "tipo", ["foto"]),
		D.when(D.flag("espelho", "Foto espelhada", false, g), "tipo", ["foto"]),
		D.when(D.person("outra", "Olhos, nariz e boca de", "gente", _crowd, -1, g), "tipo", ["foto"]),
	]
	out[4]["vazio"] = "Da mesma pessoa"
	for it: Array in [["cabeca", "Cabeça"], ["olhos", "Olhos"], ["nariz", "Nariz"], ["boca", "Boca"]]:
		out.append(D.when(D.always(D.person(it[0], it[1], "rostos", _heads, 0, g)), "tipo", ["montagem"]))
	# A semente dá o que nenhuma linha mostra: assimetrias, poros, fios, o desenho fino da orelha.
	for it: Array in [["rosto_semente", 0.0, 4294967295.0, 77123.0], ["base_visual", 0.0, FaceGen.ETH_COUNT - 1.0, 1.0], ["regiao", 0.0, 2.0, 0.0]]:
		var f := D.num(it[0], "", it[1], it[2], it[3], g, "", 1.0)
		f["fixo"] = true
		out.append(f)
	return out


static func _axis(k: String, title: String, group: String) -> Dictionary:
	return _free(DesignSpec.num("an_" + k, title, -1.0, 1.0, 0.0, group, "", 0.01))


## Os eixos com que o atleta nasceu. As réguas cobrem todos com folga: eles vão na cópia e não têm linha na tela.
static func _born(names: Array, group: String) -> Array:
	return names.map(func(k: String) -> Dictionary:
		var f := _axis(k, "", group)
		f["fixo"] = true
		return f)


static func _free(f: Dictionary) -> Dictionary:
	return DesignSpec.when(f, "tipo", OPEN)


## Grade com o próprio rosto em cada opção.
static func _faces(f: Dictionary) -> Dictionary:
	f["retrato"] = true
	return _free(f)


static func _colors(f: Dictionary, draw: Callable) -> Dictionary:
	f["mini"] = draw
	f["nomes"] = true
	return f


static func _shape() -> Array:
	var D := DesignSpec
	var g := "Formato"
	return [D.when(D.always(D.flag("forte", "Traços marcados", true, g, "Ligado, cada traço e cada régua mexem mais no retrato.")), "tipo", ["montagem"]),
		_faces(D.pick("fs", "Formato", _list(FaceGen.FACE_SHAPES), 0, g))] + _rules(g) + [
		_free(D.num("fm", "Massa do rosto", -1.0, 1.0, 0.0, g, "", 0.01)), _axis("asym", "Assimetria", g),
		_faces(D.pick("ex", "Expressão", _list(FaceGen.EXPRESSIONS), 0, g)), _free(D.num("bt", "Beleza", 0.0, 1.0, 0.6, g, "", 0.01))] + _born(["width", "length", "cheek"], g)


static func _eyes() -> Array:
	var D := DesignSpec
	var g := "Olhos"
	return [_faces(D.pick("es", "Olhos", _list(FaceGen.EYE_SHAPES), 0, g)), _free(_colors(D.pick("ey", "Cor dos olhos", _list(FaceGen.EYE_NAMES), 1, g), _iris)),
		_drawn(D.pick("het", "Um olho de cada cor", [[0, "Não"], [1, "Mais claro"], [2, "Azul"]], 0, g)),
		_faces(D.pick("bw", "Sobrancelha", _list(FaceGen.BROW_TYPES), 0, g))] + _rules(g) + _born(["eyes", "spacing", "lid", "slant", "orbit", "brow", "brow_gap"], g)


static func _nose() -> Array:
	var g := "Nariz"
	var bent := _free(DesignSpec.num("deviation", "", -1.0, 1.0, 0.0, g, "", 0.01))
	bent["fixo"] = true
	return [_faces(DesignSpec.pick("ns", "Nariz", _list(FaceGen.NOSE_TYPES), 0, g))] + _rules(g) + _born(["nose", "bridge", "tip"], g) + [bent]


static func _mouth() -> Array:
	return [_faces(DesignSpec.pick("mt", "Boca", _list(FaceGen.MOUTH_TYPES), 0, "Boca"))] + _rules("Boca") + _born(["mouth", "lips"], "Boca")


static func _chin() -> Array:
	return [_faces(DesignSpec.pick("cn", "Queixo", _list(FaceGen.CHIN_TYPES), 0, "Queixo"))] + _rules("Queixo") + _born(["jaw", "chin"], "Queixo")


static func _ears() -> Array:
	var D := DesignSpec
	var g := "Orelhas"
	return [_faces(D.pick("er", "Orelhas", _list(FaceGen.EAR_TYPES), 0, g)), D.num("cauliflower", "Orelha de lutador", 0.0, 1.0, 0.0, g, "", 0.01)] + _rules(g) + _born(["ears"], g)


## Como o cabelo comprido vai preso para a luta (`Rig2D.tie`).
const TIES := [[-1, "Como ele costuma"], [0, "Solto"], [5, "Rabo baixo"], [3, "Coque baixo"], [4, "Coque alto"], [2, "Uma trança"], [1, "Duas tranças"]]


static func _hair() -> Array:
	var D := DesignSpec
	var g := "Cabelo"
	var cuts := range(FaceGen.HAIR_STYLES.size()).map(func(i: int) -> Array: return [i, FaceGen.HAIR_STYLES[i]])
	var lent := D.when(D.person("corte_de", "Cabelo de", "rostos", _heads, -1, g), "tipo", ["montagem"])
	lent["vazio"] = "Do penteado"
	var cut := D.always(D.pick("hs", "Penteado", cuts, FaceGen.H_CREW, g))
	cut["corte"] = "cabelo"
	var tie := D.seen(_free(D.pick("placa", "Na luta", TIES, -1, g)), func(d: Dictionary) -> bool: return GroomCatalog.hair(int(d.get("hs", 0))).comprimento in ["medio", "longo"])
	return [cut, tie, lent, D.when(D.flag("tinge", "Pintar o cabelo", false, g), "tipo", ["foto"]),
		D.seen(_colors(D.always(D.pick("hc", "Cor do cabelo", _list(FaceGen.HAIR_COLOR_NAMES), 1, g)), _lock), _dye_open),
		_free(D.pick("hair_tint", "Luzes", _list(FaceGen.HAIR_TINT), 0, g)), _free(D.pick("hair_taper", "Degradê", _list(FaceGen.HAIR_TAPER), 0, g)),
		_axis("density", "Densidade", g), _axis("volume", "Volume", g), D.num("gris", "Fios brancos", 0.0, 1.0, 0.0, g, "", 0.01)]


static func _beard() -> Array:
	var D := DesignSpec
	var g := "Barba"
	var beards := range(FaceGen.BEARDS.size()).map(func(i: int) -> Array: return [i, FaceGen.BEARDS[i]])
	var lent := D.when(D.person("barba_de", "Barba de", "rostos", _heads, -1, g), "tipo", ["montagem"])
	lent["vazio"] = "Da lista"
	var cut := D.always(D.pick("bd", "Barba", beards, 0, g))
	cut["corte"] = "barba"
	return [cut, lent, _free(_colors(D.pick("stubble_tone", "Cor da barba", [[-1, "Do cabelo"]] + _list(FaceGen.HAIR_COLOR_NAMES), -1, g), _lock)),
		_free(D.num("an_growth", "Crescimento", -1.0, 1.0, 0.0, g, "", 0.01)), _drawn(D.pick("beard_edge", "Contorno", _list(FaceGen.BEARD_EDGE), 0, g)),
		_drawn(D.pick("beard_silver", "Fios brancos", _list(FaceGen.BEARD_SILVER), 0, g))].map(func(f: Dictionary) -> Dictionary: return D.when(f, "sexo", ["m"]))


static func _paint() -> Array:
	var D := DesignSpec
	var g := "Maquiagem"
	return [_colors(D.pick("lp", "Batom", _list(FaceGen.LIP_NAMES), 0, g), _lip), D.pick("mk", "Maquiagem", _list(FaceGen.MAKEUP_NAMES), 1, g),
		_drawn(_colors(D.pick("sd", "Sombra dos olhos", _list(FaceGen.SHADOW_NAMES), 0, g), _shade))].map(func(f: Dictionary) -> Dictionary: return D.when(_free(f) if f.k != "sd" else f, "sexo", ["f"]))


## O que só o desenho do jogo mostra: o retrato de estúdio não tem esse detalhe.
static func _drawn(f: Dictionary) -> Dictionary:
	f["so"] = [["tipo", ["desenho"]]] + f.get("so", []).filter(func(rule: Array) -> bool: return rule[0] != "tipo")
	return f


## O corte e a barba do catálogo mais parecidos com os de uma pessoa do banco: é o que a luta 3D usa.
static func cut_like(head: int) -> int:
	var h: Dictionary = Heads.people[head].cabeleira
	var best := FaceGen.H_CREW
	var least := INF
	for i in FaceGen.HAIR_STYLES.size():
		var ask := Studio.cut_goal(i)
		var gap := Studio.cut_gap(ask, h) if not ask.is_empty() else INF
		if gap < least:
			least = gap
			best = i
	return best


static func beard_like(head: int) -> int:
	var best := 2
	var least := INF
	for i in range(1, FaceGen.BEARDS.size()):
		var gap := Studio.beard_gap(Studio.beard_goal(i), Heads.people[head].pelos)
		if gap < least:
			least = gap
			best = i
	return best


static func _skin() -> Array:
	var D := DesignSpec
	var g := "Pele"
	return [D.when(D.flag("pele_propria", "Mudar o tom de pele", false, g), "tipo", ["foto"]),
		D.seen(D.always(D.num("sk", "Tom de pele", FaceGen.SKIN_MIN, FaceGen.SKIN_MAX, 3.0, g, "", 0.01)), _skin_open), _free(D.flag("freckle", "Sardas", false, g)),
		D.pick("marks", "Cicatriz", [[0, "Sem"], [1, "Sobrancelha esquerda"], [2, "Sobrancelha direita"], [3, "Maçã do rosto"]], 0, g)]


# --- Amostras de cor ---------------------------------------------------------------------------

static func _svg(key: String, body: String) -> Texture2D:
	if not _tiles.has(key):
		var img := Image.new()
		if img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">%s</svg>' % body, 1.0) != OK:
			return null
		_tiles[key] = ImageTexture.create_from_image(img)
	return _tiles[key]


static func _iris(v: Variant) -> Texture2D:
	var c: Color = FaceGen.EYE_COLORS[int(v)]
	var ring := c.darkened(0.55).to_html(false)
	return _svg("iris%d" % v, '<path d="M4 48Q48 8 92 48Q48 88 4 48Z" fill="#eee9e2"/><circle cx="48" cy="48" r="22" fill="#%s"/><circle cx="48" cy="48" r="18" fill="#%s"/><circle cx="48" cy="48" r="8.5" fill="#0b0a0a"/><circle cx="55" cy="41" r="4" fill="#fff"/>' % [ring, c.to_html(false)])


## Uma mecha: três faixas da mesma cor, da sombra à luz.
static func _lock(v: Variant) -> Texture2D:
	if int(v) < 0:
		return _svg("mecha", '<path d="M20 48H76" stroke="#8d8a86" stroke-width="5" fill="none"/>')
	var c: Color = FaceGen.HAIR_COLORS[int(v)]
	return _svg("mecha%d" % v, '<g fill="none" stroke-linecap="round" stroke-width="15"><path d="M26 10Q12 48 30 88" stroke="#%s"/><path d="M48 8Q36 48 52 88" stroke="#%s"/><path d="M70 10Q60 48 74 86" stroke="#%s"/></g>' % [
		c.darkened(0.3).to_html(false), c.to_html(false), c.lightened(0.16).to_html(false)])


static func _dot(key: String, c: Color) -> Texture2D:
	return _svg(key, '<circle cx="48" cy="48" r="32" fill="#%s"/>' % c.to_html(false))


static func _lip(v: Variant) -> Texture2D:
	return _dot("batom%d" % v, FaceGen.LIP_COLORS[int(v)])


static func _shade(v: Variant) -> Texture2D:
	return _dot("sombra%d" % v, FaceGen.SHADOW_COLORS[int(v)])


# --- Limpar ------------------------------------------------------------------------------------

static func clean(raw: Variant) -> Dictionary:
	var d := DesignSpec.clean(fields(), raw)
	if d.is_empty():
		return d
	_mend(d)
	return DesignSpec.trim(fields(), d)


static func full(raw: Variant) -> Dictionary:
	return DesignSpec.full(fields(), raw)


## Uma ficha de fora pode vir pela metade, ou com a foto de uma mulher num homem. O que falta sai da pessoa ou da
## cabeça escolhida: basta o número dela para a ficha ficar inteira.
static func _mend(d: Dictionary) -> void:
	if not d.has("tipo"):
		d["tipo"] = "foto" if d.has("pessoa") else ("montagem" if d.has("cabeca") else "desenho")
	if not d.has("sexo"):
		var id := int(d.get("pessoa", -1))
		var head := int(d.get("cabeca", -1))
		var her := id >= 0 and id < _crowd() and bool(People.people[id].fem) if _photo(d) else head >= 0 and head < _heads() and bool(Heads.people[head].fem)
		d["sexo"] = "f" if her else "m"
	var fem: bool = d.sexo == "f"
	if _photo(d):
		if not People.has(int(d.get("pessoa", -1)), fem):
			d["pessoa"] = _first(People.ids(fem))
		if int(d.get("outra", -1)) >= 0 and (not People.has(int(d.outra), fem) or int(d.outra) == int(d.pessoa)):
			d["outra"] = -1
	elif d.tipo == "montagem":
		for k: String in DONORS:
			if int(d.get(k, -1)) not in Heads.ids(fem):
				d[k] = int(d.get("cabeca", -1)) if k != "cabeca" else _first(Heads.ids(fem))
		if int(d.get("corte_de", -1)) not in Heads.haired():
			d["corte_de"] = -1
		if fem or int(d.get("barba_de", -1)) not in Heads.bearded():
			d["barba_de"] = -1
	for k: String in (HIS + ["an_growth"] if fem else HERS):
		if d.has(k):
			d[k] = DesignSpec.field(fields(), k).ini
	if _photo(d):
		_follow(d, false)
		return
	if not d.has("base_visual"):
		d["base_visual"] = root_of(int(d.cabeca)) if d.tipo == "montagem" else 1
	if not d.has("sk"):
		d["sk"] = skin_near(Heads.tone_of(int(d.cabeca))) if d.tipo == "montagem" and _heads() > 0 else 3.0
	if not d.has("hs"):
		d["hs"] = FaceGen.H_PONYTAIL if fem else FaceGen.H_CREW
	if not d.has("hc"):
		d["hc"] = 1
	if not fem and not d.has("bd"):
		d["bd"] = 0


static func _first(ids: PackedInt32Array) -> int:
	return ids[0] if not ids.is_empty() else 0


## A origem do gerador que mais se parece com a desta cabeça do banco.
static func root_of(head: int) -> int:
	if head < 0 or head >= _heads():
		return 1
	var best := 1
	var most := 0.0
	var from: Dictionary = Heads.people[head].origem
	for k: String in from:
		if float(from[k]) > most and ROOTS.has(k):
			most = from[k]
			best = ROOTS[k]
	return best


## O valor do tom de pele do jogo que mais se aproxima do tom medido na foto.
static func skin_near(tone: Vector3) -> float:
	var goal := Studio._luma(tone)
	var best := 3.0
	var least := INF
	for i in 121:
		var v := FaceGen.SKIN_MIN + i * 0.1
		var gap := absf(Studio._luma(Studio.photo_skin(FaceGen.skin_at(v))) - goal)
		if gap < least:
			least = gap
			best = v
	return snappedf(best, 0.05)


## O desenho, a luta 3D sem retrato e o texto da ficha dizem o mesmo corte, a mesma barba e as mesmas cores da foto.
## `all`: a pessoa acabou de trocar; sem ele, só o que a ficha não diz.
static func _follow(d: Dictionary, all: bool) -> void:
	if _crowd() == 0:
		return
	var id := int(d.pessoa)
	var who: Dictionary = People.people[id]
	var fem := bool(who.fem)
	if all or not d.has("base_visual"):
		d["base_visual"] = int(who.eth)
	if not d.has("hs") or all and Cast.cut_kind(int(d.hs)) != String(who.corte):
		var styles: Array = Cast.STYLE_FOR_WOMAN.get(who.corte, Cast.STYLE_FOR[who.corte]) if fem else Cast.STYLE_FOR[who.corte]
		d["hs"] = int(styles[posmod(hash([id, "corte"]), styles.size())])
	if not fem and (not d.has("bd") or all and Cast.beard_kind(int(d.bd)) != String(who.barba)):
		d["bd"] = int(Cast.BEARD_FOR[who.barba])
	var colors: Array = Cast.HAIR_FOR.get(who.cor, [])
	if not d.has("hc") or all and not bool(d.get("tinge", false)) and not colors.is_empty() and int(d.hc) not in colors:
		d["hc"] = int(colors[0]) if not colors.is_empty() else 1
	if not d.has("sk") or all and not bool(d.get("pele_propria", false)):
		d["sk"] = skin_near(who.tom)


## Quatro cabeças do banco para começar a montagem: a primeira do tom e da origem pedidos, as outras perto dela.
static func _donors(fem: bool, tone: Vector3, eth: int, rng: RandomNumberGenerator = null) -> Array:
	var goal := Studio._luma(tone)
	var kin: Dictionary = Studio.KIN[clampi(eth, 0, Studio.KIN.size() - 1)]
	var rows := []
	for i in Heads.ids(fem):
		var near := 0.0
		for k: String in kin:
			near = maxf(near, float(kin[k]) * float(Heads.people[i].origem.get(k, 0.0)))
		rows.append([absf(Studio._luma(Heads.tone_of(i)) - goal) * 9.0 + 3.0 * (1.0 - near) + (rng.randf() * 1.6 if rng != null else 0.0), i])
	rows.sort()
	return [rows[0][1], rows[mini(1, rows.size() - 1)][1], rows[mini(2, rows.size() - 1)][1], rows[mini(3, rows.size() - 1)][1]] if rng != null else [rows[0][1], rows[0][1], rows[0][1], rows[0][1]]


## Acerta o resto da ficha inteira quando o campo `k` acabou de mudar no editor.
static func settle(d: Dictionary, k := "") -> void:
	var fem: bool = d.sexo == "f"
	if k in ["hs", "bd"] and _photo(d):
		d["tipo"] = "montagem"
		settle(d, "tipo")
	if k == "sexo":
		for rule: String in d.keys():
			if rule.begins_with(RULE):
				d[rule] = 0.0
		var eth := int(d.base_visual)
		d["pessoa"] = _like(fem, eth, d)
		for other: String in ["outra", "corte_de", "barba_de"]:
			d[other] = -1
		var heads := _donors(fem, Studio.photo_skin(FaceGen.skin_at(float(d.sk))), eth)
		for i in 4:
			d[DONORS[i]] = heads[i]
		if not _photo(d):
			d["hs"] = FaceGen.H_PONYTAIL if fem else FaceGen.H_CREW
	elif k == "tipo" and d.tipo == "montagem" and not _joined(d, fem):
		# Vindo de uma foto, a montagem começa por alguém parecido com ela.
		var heads := _donors(fem, Studio.photo_skin(FaceGen.skin_at(float(d.sk))), int(d.base_visual))
		for i in 4:
			d[DONORS[i]] = heads[i]
	elif k == "cabeca":
		d["base_visual"] = root_of(int(d.cabeca))
		d["sk"] = skin_near(Heads.tone_of(int(d.cabeca)))
	elif k == "hs":
		d["corte_de"] = -1
	elif k == "bd":
		d["barba_de"] = -1
	elif k == "corte_de" and int(d.corte_de) >= 0:
		d["hs"] = cut_like(int(d.corte_de))
	elif k == "barba_de" and int(d.barba_de) >= 0:
		d["bd"] = beard_like(int(d.barba_de))
	_mend(d)
	if _photo(d) and k in ["pessoa", "sexo", "tipo", "tinge", "pele_propria"]:
		_follow(d, true)


## Estas quatro cabeças já são uma montagem de alguém deste sexo, e não a ficha de partida.
static func _joined(d: Dictionary, fem: bool) -> bool:
	var ids := Heads.ids(fem)
	var start := int(DesignSpec.field(fields(), "cabeca").ini)
	return DONORS.all(func(k: String) -> bool: return int(d[k]) in ids) and DONORS.any(func(k: String) -> bool: return int(d[k]) != start)


static func _like(fem: bool, eth: int, d: Dictionary) -> int:
	var goal := Studio._luma(Studio.photo_skin(FaceGen.skin_at(float(d.sk))))
	var best := _first(People.ids(fem))
	var least := INF
	for i in People.ids(fem):
		var who: Dictionary = People.people[i]
		var gap := absf(float(who.luz) - goal) * 15.0 + (0.0 if int(who.eth) == eth else 2.0)
		if gap < least:
			least = gap
			best = i
	return best


# --- No atleta ---------------------------------------------------------------------------------

static func touched(f: Fighter) -> bool:
	return f != null and int(f.look.get("rosto", 0)) > 0


## O jogador mexeu no rosto dele: trocou, arrumou ou andou alguma régua.
static func has_own(f: Fighter) -> bool:
	return touched(f) or not f.look0.is_empty() and _keys().any(func(k: String) -> bool: return not _alike(f.look.get(k), f.look0.get(k)))


## Os campos do visual que esta ficha escreve.
static func look_of(d: Dictionary) -> Dictionary:
	var mode := int(MODES[d.tipo])
	var out := {"rosto": mode, "rosto_semente": int(d.rosto_semente), "base_visual": int(d.base_visual), "rosto_regiao": int(d.regiao),
		"tinge": int(bool(d.tinge)), "pele_propria": int(bool(d.pele_propria)), "freckle": int(bool(d.freckle))}
	for k: String in PICKS + (HERS if d.sexo == "f" else ["bd", "beard_edge", "beard_silver"]):
		out[k] = int(d[k])
	if d.sexo != "f" and int(d.stubble_tone) >= 0:
		out["stubble_tone"] = int(d.stubble_tone)
	if int(d.placa) >= 0:
		out["placa"] = int(d.placa)
	for k: String in SLIDES:
		out[k] = snappedf(float(d[k]), 0.001)
	for axis: String in AXES:
		out["an_" + axis] = snappedf(float(d["an_" + axis]), 0.001)
	if mode == PHOTO:
		out[Cast.FIELD] = Cast.pack(int(d.pessoa), bool(d.espelho), int(d.outra))
	elif mode == BUILT:
		out[Cast.FIELD] = -1
		out["studio_cast"] = Studio.pack_parts(Vector4i(int(d.cabeca), int(d.olhos), int(d.nariz), int(d.boca)))
		out["rosto_forte"] = int(bool(d.forte))
		for it: Array in [["corte_de", "rosto_corte"], ["barba_de", "rosto_pelos"]]:
			if int(d[it[0]]) >= 0:
				out[it[1]] = int(d[it[0]])
	return out


## Tira do visual o que a semente da cabeça já daria sozinha.
static func _loosen(d: Dictionary, look: Dictionary) -> Dictionary:
	var held := {}
	for k: String in FREE:
		if look.has(k):
			held[k] = look[k]
			look.erase(k)
	# Um traço puxa o outro no sorteio: o que saiu do lugar fica escrito.
	while not held.is_empty():
		var now := _seen_in(d, look, 28)
		var moved := held.keys().filter(func(k: String) -> bool: return not _even(now[k], held[k]))
		if moved.is_empty():
			break
		for k: String in moved:
			look[k] = held[k]
			held.erase(k)
	return look


static func _even(a: Variant, b: Variant) -> bool:
	return absf(float(a) - float(b)) < 0.011


## Os traços desta cabeça com este visual e nesta idade.
static func _seen_in(d: Dictionary, look: Dictionary, age: int) -> Dictionary:
	var fem: bool = d.sexo == "f"
	var whole := look.duplicate()
	whole.erase(Sculpt.FACE)
	whole["fem"] = int(fem)
	return _read(FaceGen.features(int(d.rosto_semente), int(d.base_visual), age, whole), age, fem)


static func _keys() -> Array:
	var out := ["rosto", "rosto_semente", "base_visual", "rosto_regiao", "tinge", "pele_propria", "freckle", "rosto_corte", "rosto_pelos", "rosto_forte", "placa", Cast.FIELD, "studio_cast", Sculpt.FACE]
	return out + PICKS + SLIDES + HIS + HERS + MEASURED + AXES.map(func(a: String) -> String: return "an_" + a)


static func put_on(f: Fighter, raw: Dictionary) -> void:
	var d := clean(raw)
	if d.is_empty():
		_give_back(f)
		return
	d = full(d)
	if (d.sexo == "f") != f.is_female():
		d["sexo"] = f.sex
		settle(d, "sexo")
	if f.look0.is_empty():
		f.look0 = f.look.duplicate(true)
		f.look0["o"] = 1
		f.look0["measurements"] = [f.height_cm, f.reach_cm, f.natural_kg]
	for k: String in MEASURED + FREE + ["stubble_tone", "placa", "rosto_corte", "rosto_pelos", "rosto_forte"]:
		f.look.erase(k)
	f.look.merge(_loosen(d, look_of(d)), true)
	nudge(f, d)
	f.look["ed"] = 1
	VisualIdentity.sync(f)


static func rules(d: Dictionary) -> Dictionary:
	var out := {}
	for row: Array in Sculpt.FACE_ROWS:
		out[row[0]] = d.get(RULE + String(row[0]), 0.0)
	return Sculpt.clean(out, Sculpt.FACE)


## Só as réguas, para a cabeça acompanhar o dedo. Vale depois de um `put_on` em que o resto da ficha era o mesmo.
static func nudge(f: Fighter, d: Dictionary) -> void:
	var rule := rules(d)
	if rule.is_empty():
		f.look.erase(Sculpt.FACE)
	else:
		f.look[Sculpt.FACE] = rule


## O que se arruma em quem tem foto de verdade sem trocar o rosto medido nela.
const GROOMED := ["hs", "placa", "hc", "hair_taper", "hair_tint", "gris", "bd", "beard_edge", "beard_silver", "stubble_tone", "marks", "cauliflower", "corte_de", "barba_de"]


## Leva ao atleta só o que mudou da ficha `was` para a `d`; `from` é ele antes disso. Quem só andou nas réguas continua
## com a cabeça com que nasceu, e o atleta real continua com o rosto medido na foto enquanto a mudança for de arrumar. O
## resto vira a ficha inteira.
static func retouch(f: Fighter, from: Fighter, was: Dictionary, d: Dictionary, w: GameWorld) -> void:
	_lay(f, from.look)
	var moved := d.keys().filter(func(k: String) -> bool: return not DesignSpec.same(d[k], was.get(k)))
	if moved.is_empty():
		VisualIdentity.sync(f)
		calm(f)
		return
	var groomed := moved.filter(func(k: String) -> bool: return not k.begins_with(RULE))
	var real := RealPhotos.real_identity(from, w) and not touched(from)
	if not groomed.is_empty() and not (real and groomed.all(func(k: String) -> bool: return k in GROOMED)):
		put_on(f, d)
		return
	BodyDesign.keep_birth(f)
	var whole := look_of(d)
	for k: String in groomed:
		if not whole.has(k):
			continue
		f.look[k] = whole[k]
		if RealPhotos.eligible(f, w):
			var chosen: Array = f.look0.get("portrait_keys", [])
			if k not in chosen:
				f.look0["portrait_keys"] = chosen + [k]
	nudge(f, d)
	f.look["ed"] = 1
	VisualIdentity.sync(f)


## Põe no atleta o rosto que está em `look`, sem mexer no corpo nem na roupa.
static func _lay(f: Fighter, look: Dictionary) -> void:
	for k: String in _keys():
		if look.has(k):
			f.look[k] = look[k].duplicate(true) if look[k] is Dictionary or look[k] is Array else look[k]
		else:
			f.look.erase(k)


## O rosto volta a ser o de antes; o que o jogador mudou no corpo e na roupa fica.
static func _give_back(f: Fighter) -> void:
	if f.look0.is_empty():
		return
	_lay(f, f.look0)
	var chosen: Array = f.look0.get("portrait_keys", [])
	if not chosen.is_empty():
		f.look0["portrait_keys"] = chosen.filter(func(k: String) -> bool: return k not in _keys())
	VisualIdentity.sync(f)
	calm(f)


## Sem mais nada do jogador no visual, a cópia de quando ele era como nasceu sai do save.
static func calm(f: Fighter) -> void:
	var was := f.look0
	if was.is_empty():
		return
	var plain := was.duplicate(true)
	for k: String in ["o", "measurements", "portrait_keys"]:
		plain.erase(k)
	for k: String in ["body_h", "body_kg", "fem"]:
		if f.look.has(k):
			plain[k] = f.look[k]
	var now := f.look.duplicate(true)
	if not plain.has("ed"):
		now.erase("ed")
	# O save devolve os números como decimais: comparar os valores, não os tipos.
	if _alike(now, plain) and _alike(was.get("measurements"), [f.height_cm, f.reach_cm, f.natural_kg]):
		f.look = plain
		f.look0 = {}


static func _alike(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k: Variant) -> bool: return b.has(k) and _alike(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _alike(a[i], b[i]))
	return DesignSpec.same(a, b)


## A pessoa escolhida sai do sorteio dos próximos estreantes desta carreira.
static func reserve(w: GameWorld, f: Fighter) -> void:
	if w != null and w.has_meta(Casting.KEY) and f.look.has(Cast.FIELD):
		var index: Dictionary = w.get_meta(Casting.KEY)
		Cast.mark(index.faces, index.blends, int(f.look[Cast.FIELD]))


## Os traços de um rosto do gerador nos campos da ficha.
static func _read(x: Dictionary, age: int, fem: bool) -> Dictionary:
	var d := {"fs": int(x.face_shape), "cn": int(x.chin_type), "ex": int(x.expr), "es": int(x.eye_shape), "bw": int(x.brow_type), "ey": int(x.eye_i), "het": int(x.get("hetero", 0)),
		"ns": int(x.nose_type), "mt": int(x.mouth_type), "er": int(x.ear_type), "hs": int(x.style), "hc": int(x.hair_i), "sk": float(x.skin_i), "bt": float(x.beauty),
		"deviation": clampf((float(x.get("nose_dx", 0.0)) + float(x.get("nose_dx_t", 0.0))) / 0.096, -1.0, 1.0), "freckle": bool(x.get("freckles", false)),
		"gris": clampf(float(x.get("gray", 0.0)) - maxf(0.0, age - 40.0) * 0.045, 0.0, 1.0), "cauliflower": clampf(float(x.get("cauli", 0.0)), 0.0, 1.0),
		"marks": 1 if float(x.get("scar_brow", 0.0)) < 0.0 else (2 if x.has("scar_brow") else (3 if x.get("scar", false) else 0))}
	if fem:
		d.merge({"lp": int(x.get("lip_i", 0)), "mk": int(x.get("makeup", 1)), "sd": int(x.get("shadow_i", 0))})
	else:
		d["bd"] = int(x.beard)
	return d


## O rosto que o atleta tem hoje, traduzido para a ficha.
static func taken_from(f: Fighter, w: GameWorld) -> Dictionary:
	var look := RealPhotos.portrait_look(f, w).duplicate()
	# As réguas entram depois dos traços: lidos já com elas, contariam duas vezes.
	var rule := Sculpt.clean(look.get(Sculpt.FACE), Sculpt.FACE)
	look.erase(Sculpt.FACE)
	var age := w.age_of(f) if w != null else 28
	var x := FaceGen.features(f.face_seed, f.eth, age, look)
	var fem := f.is_female()
	var dna: Dictionary = x.dna
	var person := int(look.get("semente", f.face_seed))
	var code := int(look.get(Cast.FIELD, -1))
	var id := Cast.first_of(code)
	var mode := int(look.get("rosto", 0))
	var real := RealPhotos.real_identity(f, w)
	if mode == 0:
		mode = DRAWN
		if real or Studio.eligible(f, look, false):
			mode = BUILT if real or not People.has(id, fem) else PHOTO
	var d := _read(x, age, fem)
	var grown := FaceGen.features(person, f.eth, 28, look)
	if mode != DRAWN:
		# O retrato de estúdio tira os ossos do rosto dos 28 anos; só o que é de arrumar acompanha a idade.
		var bones := _read(grown, 28, fem)
		for k: String in BONES:
			d[k] = bones[k]
	d.merge({"sexo": "f" if fem else "m", "rosto_semente": int(look.get("rosto_semente", person)), "base_visual": int(look.get("base_visual", f.eth)), "regiao": region_of(look),
		"fm": float(look.get("fm", 0.0)), "hair_taper": int(look.get("hair_taper", 0)), "hair_tint": int(look.get("hair_tint", 0)), "placa": int(look.get("placa", -1))})
	if not fem:
		d.merge({"beard_edge": int(look.get("beard_edge", 0)), "beard_silver": int(look.get("beard_silver", 0)), "stubble_tone": int(look.get("stubble_tone", -1))})
	for axis: String in AXES:
		d["an_" + axis] = float(dna[axis])
	# Traço que é da idade (o nariz que quebrou, o cabelo que clareou) volta ao dos 28 anos: quem recebe o rosto
	# envelhece nele.
	var sheet := full(d)
	var fresh := look_of(sheet)
	for k: String in FREE:
		if not d.has(k) or not fresh.has(k):
			continue
		var bare := fresh.duplicate()
		bare.erase(k)
		if _even(d[k], _seen_in(sheet, bare, age)[k]):
			d[k] = _seen_in(sheet, bare, 28)[k]
	for k: String in rule:
		d[RULE + k] = rule[k]
	d["tipo"] = ["", "foto", "montagem", "desenho"][mode]
	if People.has(id, fem):
		d["pessoa"] = id
		d["espelho"] = bool(code & 1)
		var other := Cast.second_of(code)
		if People.has(other, fem):
			d["outra"] = other
	else:
		d["pessoa"] = _like(fem, int(d.base_visual), d)
	d["tinge"] = int(look.get("tinge", 0)) == 1
	d["pele_propria"] = int(look.get("pele_propria", 0)) == 1
	var parts := Studio.stored_parts(look, fem)
	if real:
		var known: Vector4i = PortraitLikeness.recipe(RealPhotos.likeness_key(f, w)).get("parts", Vector4i(-1, -1, -1, -1))
		parts = known if known.x >= 0 else parts
	if parts.x < 0:
		# As cabeças de quem nunca teve reserva saem do rosto dos 28 anos, como no retrato.
		grown["eth"] = grown.get("eth", f.eth)
		grown["fem"] = fem
		parts = Studio._parts(person, grown, true)
	for i in 4:
		d[DONORS[i]] = parts[i]
	if int(look.get("rosto", 0)) > 0:
		d["corte_de"] = int(look.get("rosto_corte", -1))
		d["barba_de"] = int(look.get("rosto_pelos", -1))
		d["forte"] = int(look.get("rosto_forte", 0)) == 1 if mode == BUILT else true
	elif mode == BUILT:
		# O corte e a barba que o retrato dele escolheu, para a cópia não sortear outros.
		var plain := look.duplicate()
		plain["fem"] = int(fem)
		var shot := Studio.recipe({"seed": f.face_seed, "eth": f.eth, "age": age, "look": plain, "roster": real, "scan": PortraitLikeness.key_for(f, w) if real else ""})
		d["corte_de"] = int(shot.cap)
		d["barba_de"] = int(shot.whiskers)
		d["forte"] = real
		if int(shot.cap) < 0 and not Studio.cut_goal(int(d.hs)).is_empty():
			d["hs"] = FaceGen.H_BALD
	return clean(d)


## Traços de região que o gerador soma por cultura (FaceGen._regional): 1 Cáucaso, 2 leste da Ásia.
static func region_of(look: Dictionary) -> int:
	if look.has("rosto_regiao"):
		return int(look.rosto_regiao)
	for c: String in String(look.get("cu", "")).split("+"):
		if c in FaceGen.CAUCASUS_CU:
			return 1
		if c in FaceGen.EAST_ASIA_CU:
			return 2
	return 0


## O atleta de amostra com este rosto, para a miniatura da lista e das grades.
static func model(data: Dictionary) -> Fighter:
	var f := Workshop.sample(String(data.get("sexo", "m")))
	put_on(f, data if not data.is_empty() else {"tipo": "foto", "pessoa": _first(People.ids(false))})
	return f


# --- Sortear -----------------------------------------------------------------------------------

static func shuffle(group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var d := now.duplicate(true)
	var fem: bool = d.sexo == "f"
	match group:
		"Pessoa":
			var ids := People.ids(fem)
			if _photo(d):
				d["pessoa"] = ids[rng.randi() % ids.size()]
				d["espelho"] = rng.randf() < 0.5
				d["outra"] = -1
				_follow(d, true)
				if rng.randf() < 0.3:
					d["outra"] = _match(int(d.pessoa), rng)
			else:
				var who: Dictionary = People.people[ids[rng.randi() % ids.size()]]
				var heads := _donors(fem, who.tom, int(who.eth), rng)
				for i in 4:
					d[DONORS[i]] = heads[i]
				d["base_visual"] = int(who.eth)
				d["sk"] = skin_near(who.tom)
				d["rosto_semente"] = rng.randi()
				if d.tipo == "desenho":
					for g: String in ["Formato", "Olhos", "Nariz", "Boca", "Queixo"]:
						d = shuffle(g, rng, d)
		"Cabelo":
			_style(d, fem, rng)
		"Barba":
			d["bd"] = 0 if rng.randf() < 0.15 else rng.randi() % FaceGen.BEARDS.size()
			d["an_growth"] = snappedf(clampf(rng.randfn(0.0, 0.4), -1.0, 1.0), 0.01)
			d["stubble_tone"] = -1
			settle(d, "bd")
		"Pele":
			d["marks"] = rng.randi_range(1, 3) if rng.randf() < 0.45 else 0
			if not _photo(d):
				d["freckle"] = rng.randf() < 0.2
		_:
			if group == "Formato" and not _photo(d):
				d["rosto_semente"] = rng.randi()
			for f: Dictionary in fields():
				if f.grupo != group or bool(f.get("fixo", false)) or not DesignSpec.visible(f, d):
					continue
				if String(f.k).begins_with(RULE):
					# Uma régua ou outra foge do comum: todas no meio do caminho dariam sempre a mesma cara.
					d[f.k] = DesignSpec.value(f, clampf(rng.randfn(0.0, 0.5 if rng.randf() < 0.3 else 0.14), -1.0, 1.0))
				elif f.k == "cauliflower":
					d[f.k] = snappedf(rng.randf(), 0.01) if rng.randf() < 0.4 else 0.0
				elif f.tipo == "num":
					d[f.k] = DesignSpec.value(f, clampf(rng.randfn(float(f.ini), 0.4 * float(f.max)), f.min, f.max))
				elif f.k == "het":
					d[f.k] = rng.randi_range(1, 2) if rng.randf() < 0.04 else 0
				elif f.k == "ey":
					d[f.k] = rng.randi() % 12 if float(d.sk) < 4.0 else [0, 1, 2, 6, 7, 8][rng.randi() % 6]
				elif f.k == "ex":
					d[f.k] = rng.randi() % 14 if rng.randf() < 0.5 else 0
				elif f.tipo == "lista":
					d[f.k] = f.ops[rng.randi() % (f.ops as Array).size()][0]
	settle(d)
	return d


## Alguém de tom e luz parecidos para emprestar os olhos, o nariz e a boca.
static func _match(id: int, rng: RandomNumberGenerator) -> int:
	var who: Dictionary = People.people[id]
	var best := -1
	var least := INF
	for _n in 60:
		var ids := People.ids(bool(who.fem))
		var other := ids[rng.randi() % ids.size()]
		var lent: Dictionary = People.people[other]
		var gap := absf(float(lent.luz) - float(who.luz)) * 22.0 + 9.0 * (lent.sombra_lado as Vector4).distance_to(who.sombra_lado) + (2.0 if lent.barba != who.barba else 0.0)
		if other != id and gap < least:
			least = gap
			best = other
	return best


## Metade das vezes, um corte de 2026/27; na outra, um da família que o gerador usa.
static func _style(d: Dictionary, fem: bool, rng: RandomNumberGenerator) -> void:
	if _photo(d):
		d["tinge"] = rng.randf() < 0.6
		if d.tinge:
			d["hc"] = rng.randi() % FaceGen.HAIR_COLORS.size()
		return
	if rng.randf() < 0.5:
		var fresh := range(GroomCatalog.hair_count()).filter(func(i: int) -> bool:
			var it := GroomCatalog.hair(i)
			return it.atual and it.sexo in ["", "f" if fem else "m"])
		d["hs"] = int(fresh[rng.randi() % fresh.size()])
	elif fem:
		var pool: Dictionary = FaceGen.FEM_STYLE_W[rng.randi() % FaceGen.FEM_STYLE_W.size()]
		var keys := pool.keys().filter(func(k: int) -> bool: return float(pool[k]) >= 0.5)
		d["hs"] = int(keys[rng.randi() % keys.size()])
	else:
		var kinds: Array = Cast.STYLE_FOR.keys()
		var some: Array = Cast.STYLE_FOR[kinds[rng.randi() % kinds.size()]]
		d["hs"] = int(some[rng.randi() % some.size()])
	d["corte_de"] = -1
	d["hc"] = rng.randi() % FaceGen.HAIR_COLORS.size() if rng.randf() < 0.35 else [0, 0, 1, 1, 2, 3, 14, 15][rng.randi() % 8]
	d["hair_tint"] = rng.randi_range(2, 6) if rng.randf() < 0.12 else 0
	d["hair_taper"] = rng.randi() % FaceGen.HAIR_TAPER.size() if not fem and rng.randf() < 0.4 else 0
	d["an_density"] = snappedf(clampf(rng.randfn(0.1, 0.35), -1.0, 1.0), 0.01)
	d["an_volume"] = snappedf(clampf(rng.randfn(0.0, 0.4), -1.0, 1.0), 0.01)
	d["gris"] = snappedf(rng.randf_range(0.2, 0.9), 0.01) if rng.randf() < 0.15 else 0.0


# --- Prontos -----------------------------------------------------------------------------------

## Gente do banco, que não é ninguém de verdade, e montagens que mostram o que dá para misturar.
static func presets() -> Array:
	var who := func(key: String, title: String, sex: String, id: int) -> Array: return [key, title, {"tipo": "foto", "sexo": sex, "pessoa": id}]
	return [
		["guerra", "Velho de guerra", {"tipo": "montagem", "sexo": "m", "cabeca": 109, "olhos": 54, "nariz": 61, "boca": 80, "ns": 30, "bw": 9, "fs": 13, "cauliflower": 1.0, "marks": 1, "gris": 0.55, "hs": 84, "hc": 2, "bd": 41, "ey": 10, "r_desvio": 0.6, "r_giba": 0.5, "r_olheira": 0.5}],
		who.call("gigante", "Gigante barbudo", "m", 1494), who.call("rabo_ruivo", "Rabo de cavalo ruivo", "f", 267), who.call("dreads", "Dreads soltos", "m", 719),
		["granito", "Queixo de granito", {"tipo": "montagem", "sexo": "m", "cabeca": 13, "olhos": 62, "nariz": 17, "boca": 77, "fs": 10, "cn": 6, "bw": 6, "ns": 7, "hs": 17, "hc": 1, "bd": 10, "ey": 1, "r_maxilar": 0.6, "r_queixo_larg": 0.5, "r_queixo_frente": 0.4, "r_furo": 0.7}],
		who.call("trancas", "Tranças longas", "f", 178), who.call("careca", "Careca de barba cheia", "m", 1198), who.call("nuca", "Cabelo na nuca", "m", 769),
		["felina", "Olhar felino", {"tipo": "montagem", "sexo": "f", "cabeca": 120, "olhos": 48, "nariz": 120, "boca": 48, "es": 12, "bw": 2, "fs": 12, "mt": 11, "hc": 1, "ey": 2, "r_olho_incl": 0.5, "r_malar_larg": 0.4, "r_sobr_incl": 0.4}],
		who.call("cachos_longos", "Cachos no ombro", "m", 174), who.call("chanel", "Chanel loiro", "f", 1019), who.call("ruivo", "Ruivo de cachos", "m", 24),
		who.call("coque", "Coque loiro", "m", 491), who.call("raspada", "Cabeça raspada", "f", 225), who.call("afro", "Black power", "m", 653),
		["claros", "Olhos claros", {"tipo": "montagem", "sexo": "m", "cabeca": 75, "olhos": 58, "nariz": 75, "boca": 75, "ey": 3, "es": 14, "fs": 12, "hs": 121, "hc": 0, "bd": 36}],
		who.call("cacheada", "Cachos cor de cobre", "f", 754), who.call("cavanhaque", "Cavanhaque", "m", 1358), who.call("lisa", "Cabelo liso solto", "f", 744),
		who.call("novato", "Novato", "m", 1414), who.call("mullet", "Mullet de cachos", "m", 446), who.call("platinada", "Platinado curto", "f", 80),
		["pedra", "Rosto de pedra", {"tipo": "montagem", "sexo": "f", "cabeca": 50, "olhos": 64, "nariz": 24, "boca": 121, "fs": 13, "cn": 8, "ns": 29, "bw": 9, "es": 2, "marks": 2, "cauliflower": 0.5, "hc": 2, "ey": 9}],
		who.call("veterano", "Veterano", "m", 365)]
