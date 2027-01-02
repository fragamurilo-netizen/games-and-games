extends RefCounted
## Motor das histórias das duas carreiras. Os textos moram em data/boxing/*.json; aqui fica
## só a regra: quando um acontecimento cabe, com que peso aparece e o que cada resposta muda.

static var _books := {}


static func book(role: String) -> Array:
	if not _books.has(role):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/boxing/vida_%s.json" % role))
		_books[role] = (raw as Dictionary).get("eventos", []) if raw is Dictionary else []
	return _books[role]


static func find(role: String, id: String) -> Dictionary:
	for e: Dictionary in book(role):
		if String(e.id) == id:
			return e
	return {}


## `facts` é o retrato da carreira naquela semana; `seen` guarda a última vez de cada história.
static func fits(e: Dictionary, facts: Dictionary, seen: Dictionary, week: int) -> bool:
	if seen.has(e.id):
		if bool(e.get("once", false)) or week - int(seen[e.id]) < int(e.get("cool", 60)):
			return false
	var when: Dictionary = e.get("when", {})
	for key: String in when:
		if not _holds(key, when[key], facts):
			return false
	return true


static func _holds(key: String, want: Variant, facts: Dictionary) -> bool:
	if key.begins_with("min_"):
		return float(facts.get(key.substr(4), 0)) >= float(want)
	if key.begins_with("max_"):
		return float(facts.get(key.substr(4), 0)) <= float(want)
	if key == "flag":
		return (facts.flags as Dictionary).has(want)
	if key == "no_flag":
		for f: String in (want if want is Array else [want]):
			if (facts.flags as Dictionary).has(f):
				return false
		return true
	if key == "any":
		for f: String in want:
			if bool(facts.get(f, false)):
				return true
		return false
	var now: Variant = facts.get(key, null)
	if want is Array:
		return want.has(now)
	if want is bool:
		return bool(now) == want
	return str(now) == str(want)


## Sorteia o acontecimento da semana. Histórias nunca vistas saem na frente das repetidas.
static func pick(role: String, facts: Dictionary, seen: Dictionary, week: int, rng: RandomNumberGenerator, tag: String = "") -> Dictionary:
	var pool: Array = []
	var weights: Array = []
	for e: Dictionary in book(role):
		if String(e.get("tag", "")) != tag or not fits(e, facts, seen, week):
			continue
		pool.append(e)
		weights.append(float(e.get("w", 1.0)) * (0.3 if seen.has(e.id) else 1.0))
	if pool.is_empty():
		return {}
	return pool[maxi(0, RngUtil.weighted_index(rng, weights))]


## Texto pronto para a tela. `words` troca {treinador}, {rival}…; `sexes` escolhe entre as duas
## formas de <t:ele/ela>, uma letra por pessoa da história. (A barra em pé é do I18n.)
static func say(text: String, words: Dictionary, sexes: Dictionary = {}) -> String:
	var s := I18n.t(text).format(words)
	var at := s.find("<")
	while at >= 0:
		var bar := s.find("/", at)
		var end := s.find(">", at)
		if bar < 0 or end < bar or s.substr(at + 2, 1) != ":":
			at = s.find("<", at + 1)
			continue
		var pick := s.substr(bar + 1, end - bar - 1) if bool(sexes.get(s.substr(at + 1, 1), false)) else s.substr(at + 3, bar - at - 3)
		s = s.substr(0, at) + pick + s.substr(end + 1)
		at = s.find("<", at + pick.length())
	return s


static func allowed(opt: Dictionary, facts: Dictionary) -> bool:
	for key: String in opt.get("when", {}):
		if not _holds(key, opt["when"][key], facts):
			return false
	# Conta no vermelho não tranca quem não precisa pagar nada.
	return not opt.has("need") or float(facts.get("money", 0)) >= float(opt["need"])


## Resolve a resposta: devolve {"fx": efeitos, "out": texto, "ok": deu certo?}.
static func resolve(opt: Dictionary, rng: RandomNumberGenerator, edge: float = 0.0) -> Dictionary:
	if opt.has("chance"):
		var good := rng.randf() < clampf(float(opt.chance) + edge, 0.03, 0.97)
		var branch: Dictionary = opt["ok"] if good else opt["bad"]
		var fx: Dictionary = (opt.get("fx", {}) as Dictionary).duplicate()
		for key: String in branch.get("fx", {}):
			fx[key] = float(fx.get(key, 0)) + float(branch.fx[key]) if fx.has(key) and branch.fx[key] is float else branch.fx[key]
		return {"fx": fx, "out": String(branch.out), "ok": good, "then": branch.get("then", opt.get("then", []))}
	return {"fx": opt.get("fx", {}), "out": String(opt.get("out", "")), "ok": true, "then": opt.get("then", [])}
