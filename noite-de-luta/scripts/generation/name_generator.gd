class_name NameGenerator
extends RefCounted
## Nomes coerentes por cultura (names.json) a partir da origem de cada país (nations.json), o
## mesmo sistema do Mais Uma Rodada: o lutador sorteia uma origem (cultura de nome + etnia, que
## vai para o rosto). Quem tem família de outra origem ganha nome misto. Nunca repete nome
## completo no mundo nem cria lutadores (ou jogadores) reais famosos.

const People := preload("res://scripts/generation/name_people.gd")
## Atletas de referência das provas de animação: com CAGEPULSE_ATLETAS=referencia, a mesma semente dá o mesmo
## par de sempre, ainda que as listas de nomes mudem. Só no Godot do editor; o jogo exportado nem olha.
static var pinned := OS.has_feature("editor") and OS.get_environment("CAGEPULSE_ATLETAS") == "referencia"

const MAX_TRIES := 60
const ENGLISH := ["USA", "CAN", "ENG", "SCO", "WAL", "NIR", "IRL", "AUS", "NZL"]
## Marca dos mundos criados com as listas de gente.json. Os de antes calculam na hora alguns nomes
## que não ficam no save (rivais do começo da carreira, treinadores, marcas no quadro da academia), e
## eles têm de continuar os mesmos.
const MARK := "_nomes"
const PARTICLES := {"Silva": "da ", "Santos": "dos ", "Lima": "de ", "Oliveira": "de ",
	"Almeida": "de ", "Costa": "da ", "Nascimento": "do ", "Souza": "de ", "Sousa": "de ",
	"Freitas": "de ", "Rocha": "da ", "Neves": "das ", "Cruz": "da ", "Jesus": "de ",
	"Conceição": "da ", "Assis": "de ", "Barros": "de ", "Melo": "de ", "Castro": "de "}

const FOLD := {"a":"ăạảấầẩẫậắằẳẵặ", "e":"ẹẻẽếềểễệə", "i":"ỉịĩ", "o":"ọỏốồổỗộơớờởỡợ", "u":"ụủũưứừửữự", "y":"ỳỵỷỹ"}
static var _fold_map: Dictionary = {}
static var _famous: Dictionary = {}
static var _eth_index: Dictionary = {}
static var _mixing: Dictionary = {}
static var _local_names: Dictionary = {}


static func _prepare() -> void:
	if not _eth_index.is_empty():
		return
	# Impede que perfis conhecidos reapareçam como estreantes, inclusive
	# no mundo inventado. Os índices contêm só chaves de nome.
	for path: String in ["fotos_ufc", "fotos_pfl", "retratos_reais"]:
		for key: String in DataDB._load("res://data/world/%s.json" % path):
			_famous[key.replace("-", " ")] = true
	for n: String in DataDB.names().get("famous", []) + DataDB.mma().get("famous", []):
		_famous[n if n.begins_with("#") else _key(n)] = true
	var eth: Array = DataDB.ethnicities()
	for i in eth.size():
		_eth_index[eth[i]] = i
	_mixing = DataDB.names().get("mixing", {})
	_local_names = DataDB._load("res://data/names/circuit_names.json")


static func ethnicity_index(key: String) -> int:
	_prepare()
	return int(_eth_index.get(key, 1))


## Origem de quem nasceu em `nation_code`: {"c": cultura de nome, "eth": índice da etnia}.
## Com família de outra origem, "c" vem como "país+família" (ou "país+família+m"). `fem`: usa o
## peso feminino da origem ("fw"), quando houver (lutadoras do Daguestão são raras).
## `elite_t` (0 a 1): perto do topo, a origem que forma campeão pesa mais (o Daguestão na Rússia).
static func pick_origin(rng: RandomNumberGenerator, nation_code: String, fem: bool = false, elite_t: float = 0.0) -> Dictionary:
	_prepare()
	var origins: Array = DataDB.origins(nation_code)
	if origins.is_empty():
		return {"c": "en", "eth": 1, "h": ""}
	var weights: Array = []
	for o in origins:
		var ow := float(o["w"]) * (float(o.get("fw", 1.0)) if fem else 1.0)
		if elite_t > 0.0 and o.has("elite") and not fem:
			ow *= pow(float(o["elite"]), 3.0 * elite_t)
		weights.append(ow)
	var o: Dictionary = origins[maxi(0, RngUtil.weighted_index(rng, weights))]
	var eth_key: Variant = RngUtil.weighted_key(rng, o["eth"])
	var c := String(o["c"])
	var fam := ""
	if o.has("h"):
		fam = String(RngUtil.weighted_key(rng, o["h"]))
	elif rng.randf() >= _keep_chance(c, String(eth_key)):
		fam = _heritage(rng, String(eth_key), nation_code)
	if fam != "" and fam != c:
		c += "+" + fam + ("+m" if String(eth_key) == "mix" else "")
	return {"c": c, "eth": int(_eth_index.get(eth_key, 1)), "h": fam}


static func _keep_chance(culture_id: String, eth_key: String) -> float:
	var coh: Dictionary = _mixing.get("coherent", {})
	if not coh.has(culture_id):
		return 1.0
	return float((coh[culture_id] as Dictionary).get(eth_key, 0.0))


static func _heritage(rng: RandomNumberGenerator, eth_key: String, nation_code: String) -> String:
	var t: Dictionary = (_mixing.get("heritage", {}) as Dictionary).get(eth_key, {})
	var w: Dictionary = t.get(nation_code, t.get("*", {}))
	if w.is_empty():
		return ""
	return String(RngUtil.weighted_key(rng, w))


static func _culture(culture_id: String) -> Dictionary:
	var cultures: Dictionary = DataDB.names()["cultures"]
	return cultures.get(culture_id, cultures["en"])


## Cultura de nome de quem tem família de outra origem ("país+família[+m]").
static func _blend(rng: RandomNumberGenerator, culture_id: String) -> Dictionary:
	var parts := culture_id.split("+")
	var local := _culture(parts[0])
	if parts.size() < 2:
		return local
	var fam := _culture(parts[1])
	var c := local.duplicate()
	var swap := 0.3 if parts.size() > 2 and parts[2] == "m" else 0.04
	var lf := clampf(float(fam.get("diaspora_first", 0.4)) + float(local.get("first_pull", 0.0)), 0.0, 0.95)
	var r := rng.randf()
	if r < swap:
		c["first"] = fam["first"]
		c["first_id"] = parts[1]
		c.erase("compound")
		return c
	c["last"] = fam["last"]
	c["last_id"] = parts[1]
	c["main_surname"] = fam.get("main_surname", "last")
	c["double_last_chance"] = fam.get("double_last_chance", 0.0)
	c.erase("suffixes")
	if not local.has("family_first") or not fam.has("family_first"):
		c["family_first"] = false
	if r >= swap + (1.0 - swap) * lf:
		c["first"] = fam["first"]
		c["first_id"] = parts[1]
		c.erase("compound")
	return c


## Cultura principal (a do país) de uma origem: "br+jp" → "br".
static func base_culture(culture_id: String) -> String:
	return culture_id.split("+")[0]


static func _key(value: String) -> String:
	# Distinguir as vogais vietnamitas mesmo sem alterar os vínculos
	# de fotos estáticas que usam outra convenção.
	if _fold_map.is_empty():
		for letter: String in FOLD:
			for ch in String(FOLD[letter]):
				_fold_map[ch] = letter
	var normalized := ""
	for ch in value.to_lower():
		normalized += String(_fold_map.get(ch, ch))
	return RealPhotos.slug(normalized, "").replace("-", " ")


## Onde se fala inglês o nome da família imigrante perde os acentos: Müller vira Mueller, Ćosić vira Cosic.
static func _plain(s: String, culture: String) -> String:
	s = s.replace("ß", "ss")
	if culture == "de":
		for pair: Array in [["ä", "ae"], ["ö", "oe"], ["ü", "ue"], ["Ä", "Ae"], ["Ö", "Oe"], ["Ü", "Ue"]]:
			s = s.replace(pair[0], pair[1])
	_key("")
	var out := ""
	for ch in s:
		var low := String(_fold_map.get(ch.to_lower(), RealPhotos.ACCENTS.get(ch.to_lower(), ch.to_lower())))
		out += low if ch == ch.to_lower() else low.capitalize()
	return out


static func _is_famous(first: String, main: String, last: String, used: Dictionary = {}) -> bool:
	var f := _key(first)
	var m := _key(main)
	var l := _key(last) if main != last else m
	if f == m or used.has(f + " " + m) or used.has(f + " " + l):
		return true
	for key: String in [f + " " + m, f + " " + l, m + " " + f, l + " " + f]:
		if _famous.has(key) or (Edition.store and _famous.has(veiled(key))):
			return true
	return false


## A edição da loja guarda os nomes a evitar só pelo resumo, sem escrever nenhum.
static func veiled(key: String) -> String:
	return "#%08x" % hash(key)


## Nome e sobrenome. `used` guarda os nomes completos já usados (é atualizado). Mulheres
## usam a lista feminina da cultura (data/names/fight_names.json › female). `avoid`: sobrenomes
## que já existem na categoria; o gerador foge deles enquanto der (é atualizado).
## `who`: o que se sabe da pessoa: "born" (ano), "eth" (índice da etnia), "region" ou "city", "seed"
## (semente já sorteada, para não gastar outra) e "old" (listas antigas, ver `recall`).
static func generate(rng_in: RandomNumberGenerator, culture_id: String, used: Dictionary, fem: bool = false, avoid: Variant = null, nation: String = "", who: Dictionary = {}) -> Dictionary:
	_prepare()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(who.seed) if who.has("seed") else rng_in.randi()
	if not who.get("old", false) and not pinned:
		var nm := _from_people(rng, culture_id, used, fem, avoid, nation, who)
		if not nm.is_empty():
			return nm
	elif who.get("bare", not who.is_empty() and not who.has("old")):
		nation = ""
	var c := _blend(rng, culture_id)
	var first := ""
	var last := ""
	var main := ""
	var full := ""
	var zipf := float(c.get("zipf", 1.0))
	var first_id := String(c.get("first_id", base_culture(culture_id)))
	var last_id := String(c.get("last_id", base_culture(culture_id)))
	var firsts: Array = DataDB.female_first(first_id) if fem else c["first"]
	var compounds: Array = DataDB.fight_names().get("female_compound", {}).get(first_id, []) if fem else c.get("compound", [])
	var chance := 0.14 if fem else float(c.get("compound_chance", 0.0))
	if fem and first_id == "vn":
		chance = 0.61
	var rule := String(FEM_SURNAME.get(last_id, "")) if fem else ""
	# Listas regionais só atuam na parte correspondente da origem.
	# Uma família imigrante mantém os próprios sobrenomes e prenomes.
	var region: Dictionary = _local_names.get(nation, {})
	var source := String(region.get("culture", ""))
	var local := not source.is_empty() and rng.randf() < 0.65
	if local and first_id == source:
		firsts = region.female if fem else region.male
		compounds = []
	var surnames: Array = region.last if local and last_id == source else c.last
	var accepted := false
	for _i in MAX_TRIES:
		if not compounds.is_empty() and rng.randf() < chance:
			first = RngUtil.pick(rng, compounds)
		else:
			first = _pick_list(rng, firsts, zipf)
		var s1: String = _pick_list(rng, surnames, zipf)
		# Flexionar antes da consulta. A lista de nomes usados guarda a forma
		# final (Sokolova), e o sobrenome pode ter outra origem que o nome.
		if rule != "":
			s1 = feminine_surname(s1, rule)
		last = s1
		main = s1
		if not fem and c.has("suffixes") and rng.randf() < float(c.get("suffix_chance", 0.0)) * 0.5:
			last = s1 + " " + String(RngUtil.pick(rng, c["suffixes"]))
		elif rng.randf() < float(c.get("double_last_chance", 0.0)):
			var s2: String = _pick_list(rng, surnames, zipf)
			if rule != "":
				s2 = feminine_surname(s2, rule)
			if s2 != s1:
				last = s1 + " " + s2
				main = s1 if String(c.get("main_surname", "last")) == "first" else s2
		# Partículas pertencem ao sobrenome completo, mas o bloqueio de
		# homônimos precisa também consultar a forma corrente sem partícula.
		if last_id in ["br", "pt"] and last == main and rng.randf() < 0.26:
			last = String(PARTICLES.get(main, "")) + main
		full = first + " " + last
		# Sobrenome repetido na categoria só quando a cultura tem poucos (Kim, Wang, Nguyen).
		var clash: bool = avoid is Dictionary and (avoid.has(last) or avoid.has(main)) and _i < MAX_TRIES - 20
		if c.get("family_first", false) and used.has(_key(last + " " + first)):
			continue
		if not clash and first != main and not used.has(full) and not used.has(first + " " + main) and not _is_famous(first, main, last, used):
			accepted = true
			break
	# Quando o sorteio insiste em nomes comuns de uma lista curta, percorra
	# combinações restantes antes de aceitar um homônimo.
	if not accepted:
		for given: String in firsts:
			for surname: String in c["last"]:
				var candidate := feminine_surname(surname, rule) if rule != "" else surname
				var key := given + " " + candidate
				if c.get("family_first", false) and used.has(_key(candidate + " " + given)):
					continue
				if given == candidate or used.has(key) or _is_famous(given, candidate, candidate, used):
					continue
				first = given
				main = candidate
				last = candidate
				full = key
				accepted = true
				break
			if accepted:
				break
	used[full] = true
	used[_key(full)] = true
	if nation != "":
		used[_key(first + " " + main)] = true
		if c.get("family_first", false):
			used[_key(last + " " + first)] = true
	if avoid is Dictionary:
		(avoid as Dictionary)[last] = true
		(avoid as Dictionary)[main] = true
	# China e Coreia: sobrenome antes do nome ("Zhang Wei"), como nas transmissões.
	return {"first": first, "last": last, "main": main, "family_first": bool(c.get("family_first", first_id == "hu" and last_id == "hu"))}


## Para os nomes que o jogo calcula na hora e não guarda: num mundo de antes das listas novas, `who`
## pede as antigas. `land`: quem chama já informava o país naquele tempo.
static func recall(w: GameWorld, who: Dictionary = {}, land := false) -> Dictionary:
	return who if w.event_counters.has(MARK) else {"old": true, "bare": not land}


## Nome tirado das listas por povo, década e região (gente.json). Vazio se a cultura não tem lista.
static func _from_people(rng: RandomNumberGenerator, culture_id: String, used: Dictionary, fem: bool, avoid: Variant, nation: String, who: Dictionary) -> Dictionary:
	var parts := culture_id.split("+")
	var guest := parts.size() > 1
	var eth := ""
	if who.has("eth"):
		var all: Array = DataDB.ethnicities()
		eth = String(all[clampi(int(who.eth), 0, all.size() - 1)])
	var region := String(who.get("region", ""))
	if region == "" and String(who.get("city", "")) != "":
		region = Bio.region_at(nation, String(who.city))
	var home := People.key_of(nation, parts[0])
	# Família que já tem lista própria com a do país ("us+afam").
	if guest and People.has(parts[0] + "+" + parts[1]):
		home = parts[0] + "+" + parts[1]
		guest = false
	# Lista que já fala do país inteiro, ou que tem grupo para aquele rosto: a família é dela.
	if guest and (home.ends_with(":*") or (home.contains(":") and People.knows(home, eth))):
		guest = false
	if home == "":
		return {}
	var local := People.group(rng, home, eth, region)
	var given := local
	var family := local
	if guest:
		var abroad := People.key_of(nation, parts[1], true)
		if abroad == "":
			return {}
		var theirs := People.group(rng, abroad, eth)
		var lc := _culture(parts[0])
		var fc := _culture(parts[1])
		var swap := 0.3 if parts.size() > 2 and parts[2] == "m" else 0.04
		var keep := clampf(float(fc.get("diaspora_first", 0.4)) + float(lc.get("first_pull", 0.0)), 0.0, 0.95)
		var r := rng.randf()
		if r < swap:
			given = theirs
		else:
			family = theirs
			if r >= swap + (1.0 - swap) * keep:
				given = theirs
	var born := int(who.get("born", 0))
	var firsts := People.firsts(rng, given, fem, born)
	var pairs := People.firsts(rng, given, fem, born, true)
	var lasts := People.lasts(family)
	var gc := _culture(String(given.c))
	var c := _culture(String(family.c))
	# Nomes compostos: os da lista ou, sem eles, os da cultura (José Luis, Juan Carlos).
	var english := nation in ENGLISH
	var kept := ["ie", "fr", "sn", "ml", "ci", "cm", "cd", "ga", "bf"] if nation == "CAN" else ["ie"]
	var plain_first := english and not String(given.id).contains(":") and not String(given.c) in kept
	var plain_last := english and not String(family.id).contains(":") and not String(family.c) in kept
	var twins: Array = []
	var chance := 0.14 if fem else float(gc.get("compound_chance", 0.0))
	if pairs.is_empty() and not String(given.id).contains(":") and not given.g.has("ff"):
		twins = DataDB.fight_names().get("female_compound", {}).get(String(given.c), []) if fem else gc.get("compound", [])
	var rule := String(family.g.get("fem", FEM_SURNAME.get(String(family.c), ""))) if fem else ""
	var front: bool = family.g.has("ff") and given.g.has("ff") and not (String(family.c) == "hu" and nation != "HUN" and nation != "")
	var first := ""
	var last := ""
	var main := ""
	var full := ""
	for i in MAX_TRIES * 4:
		if (not pairs.is_empty() or not twins.is_empty()) and rng.randf() < chance:
			first = People.draw(rng, pairs) if not pairs.is_empty() else String(RngUtil.pick(rng, twins))
		else:
			first = People.draw(rng, firsts)
		var s1 := feminine_surname(People.draw(rng, lasts), rule)
		last = s1
		main = s1
		if not fem and c.has("suffixes") and rng.randf() < float(c.get("suffix_chance", 0.0)) * 0.5:
			last = s1 + " " + String(RngUtil.pick(rng, c["suffixes"]))
		elif rng.randf() < float(c.get("double_last_chance", 0.0)):
			var s2 := feminine_surname(People.draw(rng, lasts), rule)
			if s2 != s1:
				last = s1 + " " + s2
				main = s1 if String(c.get("main_surname", "last")) == "first" else s2
		if String(family.c) in ["br", "pt"] and last == main and rng.randf() < 0.26:
			last = String(PARTICLES.get(main, "")) + main
		if plain_first:
			first = _plain(first, String(given.c))
		if plain_last:
			last = _plain(last, String(family.c))
			main = _plain(main, String(family.c))
		full = first + " " + last
		# Lista pequena já gasta: antes repetir um nome do que dar o de um lutador de verdade.
		if i >= MAX_TRIES * 3 and not _is_famous(first, main, last):
			break
		# Sobrenome repetido na categoria só quando a terra tem poucos (Kim, Wang, Nguyễn).
		if avoid is Dictionary and i < MAX_TRIES and (avoid.has(last) or avoid.has(main)):
			continue
		if used.has(full) or used.has(first + " " + main) or _echo(first, main) or _is_famous(first, main, last, used):
			continue
		if front and used.has(_key(last + " " + first)):
			continue
		break
	used[full] = true
	used[_key(full)] = true
	if nation != "":
		used[_key(first + " " + main)] = true
		if front:
			used[_key(last + " " + first)] = true
	if avoid is Dictionary:
		(avoid as Dictionary)[last] = true
		(avoid as Dictionary)[main] = true
	return {"first": first, "last": last, "main": main, "family_first": front}


## Nome que soa como eco: "Martin Martin", "Martin Martinez", "Henrique Henriques".
static func _echo(first: String, main: String) -> bool:
	var a := _key(first)
	var b := _key(main)
	return a == b or (mini(a.length(), b.length()) >= 4 and (a.begins_with(b) or b.begins_with(a)))


static func _pick_list(rng: RandomNumberGenerator, arr: Array, zipf: float) -> String:
	if arr.is_empty():
		return ""
	if zipf <= 1.0:
		return String(arr[rng.randi_range(0, arr.size() - 1)])
	return String(arr[mini(arr.size() - 1, int(floor(arr.size() * pow(rng.randf(), zipf))))])


## Culturas em que o sobrenome muda no feminino, e a regra de cada uma.
const FEM_SURNAME := {
	"ru": "ru", "east_slav": "ru", "ua": "ru", "kz": "ru", "uz": "ru", "kg": "ru", "tj": "ru", "az": "ru", "tatar": "ru",
	"dag": "ru", "chech": "ru", "cauc": "ru", "bg": "bg", "mk": "bg", "pl": "pl", "west_slav": "pl", "cz": "cz", "sk": "cz",
	"lt": "lt", "gr": "gr", "is": "is",
}


## O sobrenome da casa para um parente: a mãe de Ivan Sokolov é Sokolova e o pai de Anna Sokolova é
## Sokolov. Onde o sobrenome não muda, volta igual.
static func kin(last: String, culture_id: String, fem: bool) -> String:
	var parts := culture_id.split("+")
	var rule := String(FEM_SURNAME.get(parts[mini(1, parts.size() - 1)], ""))
	if rule == "":
		return last
	if fem:
		return feminine_surname(last, rule)
	for pair: Array in [["ova", "ov"], ["eva", "ev"], ["ina", "in"], ["tskaya", "tsky"], ["skaya", "sky"], ["ska", "ski"], ["cka", "cki"]]:
		if last.ends_with(pair[0]) and (rule in ["ru", "bg"] or (rule == "pl" and pair[1].ends_with("ki"))):
			return last.left(last.length() - pair[0].length()) + pair[1]
	return last


static func _cut(s: String, n: int) -> String:
	return s.substr(0, s.length() - n)


## O sobrenome de família na forma feminina (o que não flexiona volta igual: Shevchenko, Kovalchuk,
## Magomedova já pronta, Krejčí).
static func feminine_surname(s: String, rule: String) -> String:
	if s.length() < 3:
		return s
	match rule:
		"by":
			for pair: Array in [["ou", "ova"], ["eu", "eva"], ["au", "ava"], ["ski", "skaya"], ["in", "ina"], ["yn", "yna"]]:
				if s.ends_with(pair[0]):
					return _cut(s, pair[0].length()) + pair[1]
		"lv":
			for pair: Array in [["sons", "sone"], ["iņš", "iņa"], ["ņš", "ņa"], ["š", "a"], ["is", "e"], ["us", "us"], ["s", "a"]]:
				if s.ends_with(pair[0]):
					return _cut(s, pair[0].length()) + pair[1]
		"ru", "bg":
			if s.ends_with("tsky") or s.ends_with("tski"):
				return _cut(s, 1) + ("aya" if rule == "ru" else "a")
			if s.ends_with("skiy") or s.ends_with("skii") or s.ends_with("tskiy"):
				return _cut(s, 2) + "aya"
			if s.ends_with("skyi"):
				return _cut(s, 2) + "a"
			if s.ends_with("sky") or s.ends_with("ski"):
				return _cut(s, 1) + ("aya" if rule == "ru" else "a")
			if s.ends_with("uly"):
				return _cut(s, 3) + "kyzy"
			if s.ends_with("oy") and rule == "ru":
				return _cut(s, 2) + "aya"
			for suf: String in ["ov", "ev", "ëv", "yov", "in", "yn"]:
				if s.ends_with(suf):
					return s + "a"
		"pl":
			if s.ends_with("ski") or s.ends_with("cki") or s.ends_with("dzki"):
				return _cut(s, 1) + "a"
		"cz":
			if s == "Švec":
				return "Ševcová"
			if s == "Vaněk":
				return "Vaňková"
			if s.ends_with("ko") or s == "Szabó":
				return _cut(s, 1) + "ová"
			if s.ends_with("ý"):
				return _cut(s, 1) + "á"
			var last_ch := s.substr(s.length() - 1)
			if last_ch in ["í", "á", "é", "e", "ě", "i", "o", "u", "ú", "ů"]:
				return s
			if s.ends_with("a"):
				return _cut(s, 1) + "ová"
			if s.ends_with("ec") and s.length() > 4:
				return _cut(s, 2) + "cová"
			if s.ends_with("ek") and s.length() > 4:
				return _cut(s, 2) + "ková"
			return s + "ová"
		"lt":
			if s.ends_with("as"):
				return _cut(s, 2) + "aitė"
			if s.ends_with("is") or s.ends_with("ys"):
				return _cut(s, 2) + "ytė"
			if s.ends_with("us"):
				return _cut(s, 2) + "utė"
		"gr":
			if s.ends_with("os"):
				return _cut(s, 2) + "ou"
			if s.ends_with("is") or s.ends_with("as") or s.ends_with("es"):
				return _cut(s, 1)
		"is":
			if s.ends_with("son"):
				return _cut(s, 3) + "dóttir"
	return s
