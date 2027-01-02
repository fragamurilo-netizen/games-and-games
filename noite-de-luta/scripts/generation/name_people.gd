extends RefCounted
## Listas de nomes por país e cultura (data/names/gente.json, montado por tools/nomes/gera_gente.py).
##
## Cada chave ("BRA:br" não existe, cai em "br"; "ENG:waf_en" e "TAN:*" existem) tem um ou mais
## grupos: povo, religião ou região. O nome e o sobrenome saem do mesmo grupo, então ninguém junta
## prenome hauçá com sobrenome igbo. Os prenomes vêm separados por década de nascimento.

const FILE := "res://data/names/gente.json"
## Décadas das listas e o ano do meio de cada uma.
const DECADES := ["70", "80", "90", "00", "10"]
const FIRST_MIDDLE := 1975.0
## Quem não informa o nascimento é tratado como adulto de hoje.
const USUAL_BIRTH := 1997
## Cinco em cada seis brasileiros lutam pela região do próprio nome de família; o resto é de migrante.
const AT_HOME := 0.84
## Fora do Vietnã o nome perde os acentos e vem na ordem ocidental.
const ABROAD := {"vn": "vn_fora"}

static var _data: Dictionary = {}
static var _lists: Dictionary = {}
static var _lock := Mutex.new()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = DataDB._load(FILE).get("gente", {})
	return _data


static func has(key: String) -> bool:
	return data().has(key)


## A lista que vale para a cultura naquele país ("" quando não há nenhuma).
static func key_of(nation: String, culture: String, guest := false) -> String:
	var all := data()
	if all.has(nation + ":" + culture):
		return nation + ":" + culture
	if guest and ABROAD.has(culture) and nation != "" and nation != "VIE":
		return ABROAD[culture]
	# A lista geral do país não serve para quem tem a família de outro lugar.
	if not guest and all.has(nation + ":*"):
		return nation + ":*"
	return culture if all.has(culture) else ""


## Sorteia o grupo de quem nasceu ali: {"id", "g", "c"}. `eth`: a etnia do rosto; `region`: a da cidade.
static func group(rng: RandomNumberGenerator, key: String, eth := "", region := "") -> Dictionary:
	var all := data()
	var culture := key
	for _hop in 4:
		var list: Array = all.get(culture, [])
		var g := _choose(rng, list, eth, region)
		if g < 0:
			return {}
		var d: Dictionary = list[g]
		if not d.has("como"):
			return {"id": "%s/%d" % [culture, g], "g": d, "c": culture.get_slice(":", culture.get_slice_count(":") - 1)}
		culture = String(d.como)
		if d.has("n"):
			var at := int(d.n)
			d = (all[culture] as Array)[at]
			if not d.has("como"):
				return {"id": "%s/%d" % [culture, at], "g": d, "c": culture.get_slice(":", culture.get_slice_count(":") - 1)}
			culture = String(d.como)
	return {}


## A lista tem um grupo declarado para este rosto?
static func knows(key: String, eth: String) -> bool:
	return data().get(key, []).any(func(d: Dictionary) -> bool: return (d.get("eth", []) as Array).has(eth))


static func _choose(rng: RandomNumberGenerator, list: Array, eth: String, region: String) -> int:
	if list.size() < 2:
		return list.size() - 1
	var w: Array = []
	var marked := false
	var total := 0.0
	var here := 0.0
	for d: Dictionary in list:
		marked = marked or d.has("eth")
		total += float(d.w)
		if region != "" and String(d.get("r", "")) == region:
			here += float(d.w)
	for d: Dictionary in list:
		var x := float(d.w)
		if marked and eth != "" and d.has("eth") and not (d.eth as Array).has(eth):
			x = 0.0
		if here > 0.0:
			x = AT_HOME * x / here if String(d.get("r", "")) == region else (1.0 - AT_HOME) * x / maxf(1.0, total - here)
		w.append(x)
	# Rosto que nenhum grupo declara: fica com o primeiro, que é o da maioria.
	if w.max() <= 0.0:
		return 0
	return maxi(0, RngUtil.weighted_index(rng, w))


## Prenomes do grupo para quem nasceu naquele ano. Perto da virada, a década vizinha também vale.
static func firsts(rng: RandomNumberGenerator, pick: Dictionary, fem: bool, born := 0, compound := false) -> Array:
	var g: Dictionary = pick.g
	var head := ("c" if compound else "") + ("f" if fem else "m")
	var at := (float(born if born > 0 else USUAL_BIRTH) - FIRST_MIDDLE) / 10.0
	var d := clampi(int(floor(at + rng.randf())), 0, DECADES.size() - 1)
	var field := ""
	for step in DECADES.size():
		for side: int in [d - step, d + step]:
			if field == "" and side >= 0 and side < DECADES.size() and g.has(head + DECADES[side]):
				field = head + String(DECADES[side])
	if field == "" and g.has(head):
		field = head
	return _list(pick, field) if field != "" else []


static func lasts(pick: Dictionary) -> Array:
	return _list(pick, "l")


## [nomes, pesos somados], lido uma vez só.
static func _list(pick: Dictionary, field: String) -> Array:
	var id := String(pick.id) + field
	_lock.lock()
	if not _lists.has(id):
		var names := PackedStringArray()
		var sums := PackedInt32Array()
		var sum := 0
		for item: String in String(pick.g[field]).split(","):
			var cut := item.rfind(":")
			names.append(item.left(cut))
			sum += int(item.substr(cut + 1))
			sums.append(sum)
		_lists[id] = [names, sums]
	var out: Array = _lists[id]
	_lock.unlock()
	return out


static func draw(rng: RandomNumberGenerator, list: Array) -> String:
	var sums: PackedInt32Array = list[1]
	return (list[0] as PackedStringArray)[sums.bsearch(rng.randi_range(1, sums[sums.size() - 1]))]


## Todos os nomes e sobrenomes das listas, para quem precisa reconhecê-los num texto.
static func every() -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in data():
		for g: Dictionary in data()[key]:
			for field: String in g:
				if g[field] is String and not field in ["como", "r", "fem"]:
					for item: String in String(g[field]).split(","):
						out.append(item.left(item.rfind(":")))
	return out
