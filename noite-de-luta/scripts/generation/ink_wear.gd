class_name InkWear
extends RefCounted
## Como um lutador gerado se tatua: um gosto (estilo e dois ou três temas puxados pela terra dele) e um jeito de ocupar o
## corpo, da peça única no antebraço à manga fechada, com peito, costas, perna, pescoço, mão e, raro, rosto e cabeça.
## Só no nascimento. O resultado são peças comuns do catálogo em `look.tinta`, que a ficha edita uma a uma.

## Estilos que convivem na mesma pele: o escolhido manda, os vizinhos completam.
const NEAR := {"real": ["grav", "chic", "letra"], "grav": ["real", "preto", "letra"], "chic": ["real", "letra", "grav"], "neo": ["trad", "real", "letra"],
	"trad": ["preto", "neo", "letra"], "jap": ["trad", "preto"], "trib": ["preto", "pont"], "pont": ["geo", "fina", "trib"], "geo": ["pont", "fina", "preto"],
	"fina": ["letra", "pont", "preto"], "preto": ["trad", "trib", "geo"]}
## Gosto de cada cultura: peso dos estilos e dos temas. O que não aparece vale 1.
const TASTE := {
	"geral": [{"real": 5, "grav": 4, "trad": 4, "fina": 4, "preto": 3, "pont": 2, "geo": 2, "neo": 2, "jap": 1.5, "trib": 1.5, "chic": 0.5}, {}],
	"brasil": [{"real": 7, "fina": 5, "chic": 2, "trib": 2, "grav": 3, "trad": 2, "jap": 2, "pont": 2}, {"religioso": 4, "família": 3, "brasil": 4, "letra": 2, "luta": 2}],
	"eua": [{"real": 5, "trad": 5, "grav": 3, "neo": 3, "preto": 3, "chic": 1.5}, {"clássico": 2, "religioso": 2, "bicho": 2, "família": 2, "caveira": 1.5}],
	"mexico": [{"chic": 7, "real": 6, "grav": 3, "fina": 2, "trad": 2}, {"mexicano": 6, "religioso": 4, "rosto": 3, "caveira": 2.5, "família": 3}],
	"latino": [{"real": 6, "chic": 3, "fina": 4, "grav": 3, "trad": 2}, {"religioso": 3, "família": 3, "bicho": 1.5}],
	"ilhas": [{"trad": 5, "grav": 4, "preto": 4, "real": 3, "geo": 3, "neo": 2}, {"clássico": 3, "nórdico": 2, "mar": 2, "guerreiro": 1.5}],
	"norte": [{"preto": 5, "grav": 5, "pont": 4, "geo": 3, "trad": 3, "trib": 2}, {"nórdico": 5, "mito": 4, "guerreiro": 2, "natureza": 2}],
	"leste": [{"grav": 5, "real": 5, "preto": 4, "pont": 3, "trad": 3, "trib": 2}, {"bicho": 2, "religioso": 2, "guerreiro": 2, "caveira": 1.5}],
	"asia": [{"jap": 7, "fina": 5, "preto": 2, "trad": 2}, {"oriental": 4, "japão": 4}],
	"pacifico": [{"trib": 9, "preto": 3, "pont": 1}, {"polinésio": 8, "mar": 3, "ornamento": 2}],
	"tailandia": [{"preto": 4, "jap": 3, "fina": 3, "pont": 3, "trad": 3}, {"bicho": 2, "luta": 3, "oriental": 2}],
	"africa": [{"fina": 4, "real": 4, "preto": 3, "grav": 2, "pont": 2}, {"religioso": 3, "família": 3, "bicho": 2}]}
const CULTURE := {"BRA": "brasil", "POR": "brasil", "USA": "eua", "CAN": "eua", "MEX": "mexico", "ENG": "ilhas", "IRL": "ilhas", "SCO": "ilhas",
	"WAL": "ilhas", "NIR": "ilhas", "AUS": "ilhas", "SWE": "norte", "NOR": "norte", "DEN": "norte", "ISL": "norte", "FIN": "norte", "GER": "norte", "NED": "norte",
	"JPN": "asia", "KOR": "asia", "CHN": "asia", "MNG": "asia", "THA": "tailandia"}
const BY_FACE := {FaceGen.E_PAC: "pacifico", FaceGen.E_MEL: "pacifico", FaceGen.E_SLV: "leste", FaceGen.E_BAL: "leste", FaceGen.E_LAT: "latino", FaceGen.E_AND: "latino",
	FaceGen.E_AFR: "africa", FaceGen.E_NIL: "africa", FaceGen.E_SAH: "africa", FaceGen.E_CEL: "ilhas"}
## Onde quase ninguém se tatua: a parte que continua tatuada.
const RARE := {FaceGen.E_CAU: 0.12, FaceGen.E_ARB: 0.15, FaceGen.E_NAF: 0.2, FaceGen.E_CAS: 0.3, FaceGen.E_EAS: 0.55, FaceGen.E_SAS: 0.5}
## Desenho de uma terra só: fora dela quase não aparece.
const LOCAL := {"brasil": ["brasil"], "mexicano": ["mexico", "latino"], "polinésio": ["pacifico"], "nórdico": ["norte", "ilhas", "leste"], "japão": ["asia"]}
## Língua das letras; inglês e latim correm o mundo.
const TONGUE := {"brasil": ["familia", "gratidao", "fe", "resiliencia", "guerreiro", "guerreira", "mae", "pai", "amor_mae", "nunca_desista", "so_os_fortes", "deus_fiel", "coragem",
	"abencoado", "sem_medo", "liberdade", "saudade", "raca", "vida_longa", "brasil", "favela", "filho_da_luta", "fe_esperanca", "maquina", "ate_o_fim", "luta", "amor"],
	"mexico": ["guerrero", "mi_vida", "sin_miedo", "hasta_final", "corazon", "la_familia"], "leste": ["sila", "chest", "semya", "volya"], "asia": ["him"], "-": ["sabr"]}
## Menor e maior tamanho, em centímetros, que um tatuador escolhe para cada lugar.
const SPAN := {"rosto": Vector2(1.8, 4.0), "cabeca": Vector2(8, 17), "nuca": Vector2(4, 11), "neck": Vector2(4.5, 10), "delt": Vector2(8, 16), "sleeve": Vector2(6, 15),
	"forearm": Vector2(5, 20), "mao": Vector2(5.5, 9.5), "clav": Vector2(6, 17), "chest": Vector2(24, 40), "pec": Vector2(7, 17), "sternum": Vector2(9, 23), "belly": Vector2(16, 32),
	"flank": Vector2(9, 30), "back": Vector2(22, 46), "thigh": Vector2(8, 28), "calf": Vector2(7, 22), "pe": Vector2(4, 9)}
## Peça única: o lugar e a vontade de pôr ali, homem e mulher.
const SPOTS := {"forearm": Vector2(10, 9), "delt": Vector2(9, 5), "pec": Vector2(6, 0), "clav": Vector2(2, 5), "flank": Vector2(3, 8), "calf": Vector2(4, 4), "thigh": Vector2(3, 7),
	"back": Vector2(2, 2), "nuca": Vector2(1.5, 5), "neck": Vector2(1.5, 1), "mao": Vector2(1, 1.5), "pe": Vector2(0.5, 3), "sleeve": Vector2(4, 4), "sternum": Vector2(1, 0), "belly": Vector2(1, 0)}

var _r := RandomNumberGenerator.new()
var _land := "geral"
var _fem := false
var _style := ""
var _themes := {}
var _used := {}
var _out := []
var _accent := 0


static func land(f: Fighter) -> String:
	if f.eth in [FaceGen.E_PAC, FaceGen.E_MEL]:
		return "pacifico"
	return String(CULTURE.get(f.nation, BY_FACE.get(f.eth, "geral")))


## Só no nascimento do atleta gerado: troca a quantidade sorteada (`tt`, 1 a 3) pelas peças.
static func design(f: Fighter, age: int) -> void:
	var n := clampi(int(f.look.get("tt", 0)), 0, 3)
	if n == 0 or f.look.has("ink") or f.look.has("tinta") or f.look.has("ed") or not f.vida.get("rep", {}).get("treino", false):
		return
	f.look.tt = 0
	var list := outfit(f.face_seed, n, land(f), f.is_female(), age, float(RARE.get(f.eth, 1.0)))
	if not list.is_empty():
		f.look.tinta = list


## As peças de uma pessoa: `n` vai de poucas (1) a corpo fechado (3).
static func outfit(seed_value: int, n: int, culture: String, fem: bool, age: int, custom := 1.0) -> Array:
	var w := InkWear.new()
	w._r.seed = hash([seed_value, "tatuador"])
	if w._r.randf() > custom:
		return []
	w._land = culture
	w._fem = fem
	w._taste()
	match n:
		1:
			w._singles(1 + int(w._r.randf() < 0.45) + int(w._r.randf() < 0.2))
		2:
			if w._r.randf() < 0.5:
				w._arm(w._side(), w._r.randf() < 0.45)
				w._singles(w._r.randi_range(0, 2))
			else:
				w._singles(w._r.randi_range(3, 6))
		3:
			w._heavy(age)
	return InkCatalog.clean(w._out)


func _side() -> int:
	return 1 if _r.randf() < 0.5 else -1


func _draw(weights: Dictionary) -> String:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var at := _r.randf() * total
	for k: String in weights:
		at -= float(weights[k])
		if at <= 0.0:
			return k
	return String(weights.keys().back()) if not weights.is_empty() else ""


func _taste() -> void:
	var t: Array = TASTE[_land]
	var styles: Dictionary = (t[0] as Dictionary).duplicate()
	if _fem:
		for k: String in {"fina": 3.0, "pont": 1.6, "trib": 0.6, "preto": 0.6, "chic": 0.7, "jap": 0.9}:
			styles[k] = float(styles.get(k, 1.0)) * float({"fina": 3.0, "pont": 1.6, "trib": 0.6, "preto": 0.6, "chic": 0.7, "jap": 0.9}[k])
	_style = _draw(styles)
	var themes := {}
	for card: Dictionary in InkCatalog.all():
		var liked := float((t[1] as Dictionary).get(card.tema, 1.0))
		if _fem:
			liked *= float({"flor": 4.0, "natureza": 1.6, "ornamento": 1.5, "caveira": 0.5, "máquina": 0.3, "guerreiro": 0.5}.get(card.tema, 1.0))
		if LOCAL.has(card.tema) and _land not in LOCAL[card.tema]:
			liked = 0.0
		themes[card.tema] = liked
	for i in _r.randi_range(2, 3):
		var k := _draw(themes)
		_themes[k] = 5.0
		themes.erase(k)
	# Um em cada sete usa uma cor de destaque.
	if _r.randf() < 0.14:
		_accent = [2, 2, 5, 3, 4][_r.randi() % 5]


func _speaks(id: String) -> bool:
	var word := id.trim_prefix("letra_").trim_prefix("dedos_")
	for k: String in TONGUE:
		if word in TONGUE[k]:
			return k == _land or (k == "mexico" and _land in ["latino", "eua"] and _r.randf() < (1.0 if _land == "latino" else 0.2))
	return true


## Palavra na língua da pessoa.
func _native(id: String) -> bool:
	return id.trim_prefix("letra_") in TONGUE.get("mexico" if _land == "latino" else _land, [])


## Um desenho para o lugar, no gosto da pessoa, sem repetir.
func _pick(zone: String, span: Vector2, band := 0, keep := "") -> Dictionary:
	var pool := {}
	for card: Dictionary in InkCatalog.for_zone(zone):
		var id := String(card.id)
		var wrap := bool(card.get("volta", false))
		if _used.has(id) or card.has("par") or (band == 0 and wrap) or (band > 0 and not (wrap and id.begins_with(keep))):
			continue
		var cm := float(card.cm)
		if not wrap and (cm > span.y * 1.8 or cm < span.x * 0.6):
			continue
		var style := String(card.estilo)
		var w := 12.0 if style == _style else (2.5 if style in NEAR.get(_style, []) else 0.25)
		w *= float(_themes.get(card.tema, 1.0))
		if style == "letra":
			w *= (1.4 if _native(id) else 0.4) if _speaks(id) else 0.0
		if LOCAL.has(card.tema) and _land not in LOCAL[card.tema]:
			w *= 0.02 if card.tema != "japão" else 0.25
		if _fem:
			w *= 3.0 if card.tema == "flor" else 1.0
			w *= 0.0 if id == "letra_guerreiro" else 1.0
		elif id in ["letra_guerreira", "labios"]:
			w = 0.0
		if w > 0.0:
			pool[id] = w
	return InkCatalog.find(_draw(pool)) if not pool.is_empty() else {}


func _put(zone: String, s: int, x := 0.0, y := 0.0, span := Vector2.ZERO, loose := 6.0) -> bool:
	if _out.size() >= InkCatalog.LIMIT - 2 or (_fem and zone in ["pec", "chest", "sternum"]):
		return false
	if span == Vector2.ZERO:
		span = SPAN[zone]
	var card := _pick(zone, span)
	if card.is_empty():
		return false
	_used[card.id] = true
	var written := String(card.estilo) == "letra"
	var pc := {"z": zone, "s": s, "m": card.id, "x": x, "y": y, "cm": clampf(float(card.cm) * _r.randf_range(0.88, 1.15), span.x, span.y)}
	if not written:
		pc.g = roundf(_r.randf_range(-loose, loose))
		pc.flip = s < 0 and _r.randf() < 0.7
	if _accent > 0 and not written and _r.randf() < 0.3:
		pc.tone = _accent
	_out.append(pc)
	return true


func _singles(count: int) -> void:
	var left := {}
	for zone: String in SPOTS:
		for s: int in ([1] if zone in InkCatalog.CENTRAL else [1, -1]):
			var w: float = (SPOTS[zone] as Vector2).y if _fem else (SPOTS[zone] as Vector2).x
			if w > 0.0 and not _taken(zone, s):
				left["%s %d" % [zone, s]] = w
	for i in count:
		if left.is_empty():
			return
		var k := _draw(left)
		left.erase(k)
		var zone := k.get_slice(" ", 0)
		var s := int(k.get_slice(" ", 1))
		match zone:
			"forearm":
				# A parte de dentro do antebraço é a mais escolhida.
				_put(zone, s, (-10.0 if _r.randf() < 0.55 else 0.0) * s, _r.randf_range(-2.0, 2.0))
			"sleeve":
				_put(zone, s, -9.0 * s, _r.randf_range(0.0, 3.0))
			"mao":
				_hand(s)
			"thigh":
				_put(zone, s, _r.randf_range(0.0, 8.0) * s, _r.randf_range(-3.0, 3.0))
			"calf":
				_put(zone, s, (_r.randf_range(4.0, 14.0)) * s, 0.0)
			"back":
				_put(zone, 1, 0.0, -2.0)
			_:
				_put(zone, s)


func _taken(zone: String, s: int) -> bool:
	for pc: Dictionary in _out:
		if pc.z == zone and int(pc.s) == s:
			return true
	return false


## Manga: fechada de uma vez, ou de retalhos com miudezas nos vãos. `whole` vai do ombro ao punho; senão, só meia.
func _arm(s: int, whole: bool) -> void:
	var low := not whole and _r.randf() < 0.4
	var zones := ["sleeve", "forearm"] if whole else (["forearm"] if low else ["sleeve"])
	if _r.randf() < {"trib": 0.8, "jap": 0.6, "real": 0.45, "preto": 0.5, "geo": 0.6, "pont": 0.5, "grav": 0.4, "chic": 0.4}.get(_style, 0.15):
		var done := false
		for zone: String in zones:
			var card := _pick(zone, SPAN[zone], 1, "fechada_")
			if card.is_empty():
				continue
			# O mesmo mural desce do braço ao antebraço.
			_out.append({"z": zone, "s": s, "m": card.id, "x": _r.randf_range(-9.0, 9.0), "y": 0.0, "cm": (InkCatalog.ROOM[zone] as Vector3).z})
			done = true
			if zones.size() == 2 and _r.randf() < 0.6:
				_out.append({"z": "forearm", "s": s, "m": card.id, "x": _r.randf_range(-9.0, 9.0), "y": 0.0, "cm": 27.0})
				_used[card.id] = true
				break
			_used[card.id] = true
		if done:
			if "sleeve" in zones:
				_put("delt", s, 0.0, -2.0, Vector2(11, 15))
			return
	if "sleeve" in zones:
		_put("delt", s, 0.0, 0.0, Vector2(11, 15))
		_put("sleeve", s, -11.0 * s, 1.0, Vector2(7, 11))
		_put("sleeve", s, 11.0 * s, 5.0, Vector2(6, 10))
		_put("sleeve", s, 1.0 * s, 9.0, Vector2(4, 7))
		_put("sleeve", s, -6.0 * s, 10.5, Vector2(3, 5), 20.0)
	if "forearm" in zones:
		_put("forearm", s, 1.0 * s, -3.0, Vector2(11, 16))
		_put("forearm", s, -11.0 * s, -2.0, Vector2(9, 15))
		_put("forearm", s, 9.0 * s, 5.0, Vector2(5, 8))
		_put("forearm", s, -4.0 * s, 8.5, Vector2(3, 5), 20.0)
		_put("forearm", s, 6.0 * s, -8.0, Vector2(3, 5), 20.0)
	if _r.randf() < 0.3:
		var zone: String = "forearm" if "forearm" in zones else "sleeve"
		var band := _pick(zone, SPAN[zone], 1, "faixa_")
		if not band.is_empty():
			_used[band.id] = true
			_out.append({"z": zone, "s": s, "m": band.id, "x": 0.0, "y": 11.0, "cm": float(band.cm)})


## Dorso da mão, ou peça presa aos dedos.
func _hand(s: int) -> void:
	if _r.randf() < 0.3:
		var pool := {}
		for card: Dictionary in InkCatalog.for_zone("mao"):
			if card.has("par") and not _used.has(card.id) and _speaks(card.id):
				pool[card.id] = 3.0 if card.estilo == _style else (0.5 if card.estilo == "letra" else 1.0)
		var id := _draw(pool)
		if id != "":
			_used[id] = true
			_out.append({"z": "mao", "s": s, "m": id, "x": 0.0, "y": 0.0, "cm": float(InkCatalog.find(id).cm)})
			return
	_put("mao", s, 0.0, 0.0)


func _heavy(age: int) -> void:
	var s := _side()
	_arm(s, true)
	if _r.randf() < 0.55:
		_arm(-s, _r.randf() < 0.7)
	else:
		_put("forearm", -s, -10.0 * -s, 0.0)
	if not _fem:
		if _r.randf() < 0.4:
			_put("chest", 1, 0.0, 0.0, Vector2.ZERO, 0.0)
		elif _r.randf() < 0.6:
			_put("pec", s)
			if _r.randf() < 0.5:
				_put("pec", -s)
			if _r.randf() < 0.35:
				_put("sternum", 1, 0.0, 0.0, Vector2.ZERO, 0.0)
		if _r.randf() < 0.25:
			_put("belly", 1, 0.0, 0.0, Vector2.ZERO, 0.0)
	if _r.randf() < 0.45:
		_put("back", 1, 0.0, -2.0, Vector2.ZERO, 0.0)
	if _r.randf() < (0.5 if _fem else 0.3):
		_put("flank", -s)
	for zone: String in ["thigh", "calf"]:
		for side: int in [s, -s]:
			if _r.randf() < 0.36:
				_put(zone, side, 6.0 * side, 0.0)
				if _r.randf() < 0.5:
					_put(zone, side, -9.0 * side, 4.0, Vector2(6, 11))
	if _r.randf() < 0.4:
		_put("neck", s)
		if _r.randf() < 0.3:
			_put("neck", -s)
	if _r.randf() < 0.18:
		_put("nuca", 1)
	if _r.randf() < 0.34:
		_hand(s)
		if _r.randf() < 0.45:
			_hand(-s)
	if _r.randf() < 0.1:
		_put("pe", s)
	# Rosto e cabeça são de poucos, e dos mais novos.
	if _r.randf() < (0.03 if _fem else 0.11) * (1.3 if age < 30 else 0.7):
		_face(s)


const FACE := ["mini_rosa", "mini_cereja", "mini_caveira", "mini_adaga", "mini_aranha", "mini_trevo", "letra_lucky", "letra_777", "cruz_linha", "raio", "estrela_cheia",
	"tres_estrelas", "coracao_cheio", "coracao_partido", "coroa_torta", "lua_cheia", "espada_naipe", "costura", "diamante_linha", "letra_fe", "letra_blessed"]


func _face(s: int) -> void:
	if _r.randf() < 0.65:
		var id: String = FACE[_r.randi() % FACE.size()]
		if _speaks(id) and not _used.has(id):
			_used[id] = true
			# Embaixo do canto do olho, ou na têmpora.
			var high := _r.randf() < 0.4
			_out.append({"z": "rosto", "s": s, "m": id, "x": (4.2 if high else 1.6) * s, "y": -4.6 if high else -1.2, "cm": clampf(float(InkCatalog.find(id).cm), 1.8, 3.6)})
	else:
		_put("cabeca", s, 0.0, 0.0, Vector2.ZERO, 0.0)
