class_name NpcVoice
extends RefCounted
## O jeito de falar de cada pessoa: registro (formal, casual, grosso), tiques de linguagem,
## palavrão e prolixidade, tudo tirado da personalidade, da idade, do cargo e do tipo de empresa.
## Também expande a gramática de data/ia/falas_ia.json: "#parte#" sorteia de _partes, "{campo}"
## vira um dado da pessoa (time, pet, colega amigo, projeto...), "(a)" concorda com quem fala e
## "[o|a]" concorda com o chefe.

const DATA := "res://data/ia/falas_ia.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = j if j is Dictionary else {}
	return _data


static func profile(e: Employee, company_id: String) -> Dictionary:
	## Perfil fixo de fala, guardado em e.mente["voz"].
	if e.mente.has("voz"):
		return e.mente["voz"]
	var base := {"advocacia": 0.72, "agencia": 0.3, "atendimento": 0.38}
	var form := float(base.get(company_id, 0.45)) + (e.idade - 32) / 70.0 + (e.t("disciplina") - 0.5) * 0.3 \
		- (e.t("excessos") - 0.5) * 0.3 + (e.t("etica") - 0.5) * 0.15
	var cargo := e.cargo.to_lower()
	if cargo.contains("sóci") or cargo.contains("diretor") or cargo.contains("advogad") or cargo.contains("gerente"):
		form += 0.12
	if cargo.contains("estagi") or cargo.contains("operador") or cargo.contains("design"):
		form -= 0.1
	var h := absi(hash(e.id))
	var d := data()
	var tq: Array = []
	var pool_key := "tiques_formais" if form > 0.6 else ("tiques_jovens" if e.idade < 33 else "tiques_casuais")
	var pool: Array = (d.get("_tiques", {}) as Dictionary).get(pool_key, [])
	if not pool.is_empty():
		tq.append(pool[h % pool.size()])
		if e.t("sociabilidade") > 0.6:
			tq.append(pool[(h / 7) % pool.size()])
	var p := {
		"formalidade": clampf(form, 0.0, 1.0),
		"palavrao": clampf(e.t("temperamento") * 0.6 + e.t("excessos") * 0.5 - e.t("etica") * 0.25 - form * 0.3, 0.0, 1.0),
		"prolixo": clampf(e.t("sociabilidade") * 0.7 + (h % 10) / 30.0, 0.0, 1.0),
		"tiques": tq,
	}
	e.mente["voz"] = p
	return p


static func register_for(e: Employee, company_id: String, postura: Dictionary) -> String:
	var p := profile(e, company_id)
	var raiva := float(postura.get("raiva", 0.0))
	if raiva > 0.55 and (e.t("temperamento") > 0.5 or float(p["palavrao"]) > 0.45):
		return "grosso"
	if float(postura.get("medo", 0.0)) > 0.65 or float(p["formalidade"]) > 0.58:
		return "formal"
	return "casual"


static var _frx: RegEx
static var _brx: RegEx


static func _field_rx() -> RegEx:
	if _frx == null:
		_frx = RegEx.new()
		_frx.compile(r"\{([A-Za-z_]+)\}")
	return _frx


static func _has_fields(line: String, fields: Dictionary) -> bool:
	if "{" not in line:
		return true
	for m: RegExMatch in _field_rx().search_all(line):
		var value: Variant = fields.get(m.get_string(1))
		if value == null or str(value).strip_edges().is_empty():
			return false
	return true


# Se faltar uma informação, descarta a frase inteira. Jamais inventa um
# filho, uma tarefa ou uma queixa. O registro agressivo só entra por escolha.
static func _select(entry: Variant, reg: String, rng: RandomNumberGenerator, fields: Dictionary, previous: String) -> String:
	var pools: Array = []
	if entry is Array:
		pools.append(entry)
	elif entry is Dictionary:
		for r: String in [reg, "casual", "formal"]:
			if entry.has(r) and entry[r] not in pools:
				pools.append(entry[r])
	for pool: Array in pools:
		var candidates: Array[String] = []
		var repeat := ""
		for line: String in pool:
			if _has_fields(line, fields):
				if line == previous:
					repeat = line
				else:
					candidates.append(line)
		if not candidates.is_empty():
			return candidates[rng.randi() % candidates.size()]
		if repeat != "":
			return repeat
	return ""


static func pick(key: String, reg: String, rng: RandomNumberGenerator, fields: Dictionary = {}, previous := "") -> String:
	return _select(data().get(key), reg, rng, fields, previous)


static func realize(key: String, e: Employee, reg: String, fields: Dictionary, rng: RandomNumberGenerator, boss_fem := false) -> String:
	# A memória guarda só modelos do catálogo. Não grava o que o jogador
	# digitou e não considera um cacoete diferente uma nova resposta.
	var recent: Dictionary = e.mente.get("voice_last", {})
	var template := pick(key, reg, rng, fields, recent.get(key, ""))
	if template == "":
		return ""
	var text := finish(template, e, reg, fields, rng, boss_fem)
	if text == "":
		return ""
	recent[key] = template
	e.mente.voice_last = recent
	if reg == "casual" and key in data().get("_papo", []):
		return _casual(text, e, rng)
	return text


# Conversas com escolhas, horários, depoimentos e limites passam apenas
# pela concordância. A linguagem dessas falas já está definida no roteiro.
static func agree(t: String, e: Employee, boss_fem: bool) -> String:
	if "[" in t:
		if _brx == null:
			_brx = RegEx.new()
			_brx.compile(r"\[([^|\]]*)\|([^\]]*)\]")
		var m := _brx.search(t)
		while m != null:
			t = t.substr(0, m.get_start()) + (m.get_string(2) if boss_fem else m.get_string(1)) + t.substr(m.get_end())
			m = _brx.search(t)
	t = t.replace("senhor(a)", "senhora" if boss_fem else "senhor")
	return OfficeSim.gtext(t, e.sexo == "f")


static func finish(t: String, e: Employee, reg: String, fields: Dictionary, rng: RandomNumberGenerator, boss_fem := false, structured := false) -> String:
	for depth in (0 if structured else 3):
		if not t.contains("#"):
			break
		var parts := t.split("#")
		if parts.size() % 2 == 0:
			return ""
		for i in range(1, parts.size(), 2):
			var entry: Variant = data().get("_partes", {}).get(parts[i])
			parts[i] = _select(entry, reg, rng, fields, "")
			if parts[i].is_empty():
				return ""
		t = "".join(parts)
	if (not structured and "#" in t) or not _has_fields(t, fields):
		return ""
	t = agree(t, e, boss_fem)
	# Interpolar por último protege os nomes e a descrição da tarefa contra
	# uma segunda expansão da gramática, inclusive em texto livre.
	if "{" in t:
		var matches := _field_rx().search_all(t)
		matches.reverse()
		for m: RegExMatch in matches:
			t = t.left(m.get_start()) + str(fields[m.get_string(1)]).strip_edges() + t.substr(m.get_end())
	t = t.strip_edges()
	return t.left(1).to_upper() + t.substr(1) if t.length() > 1 else t


static func _casual(text: String, e: Employee, rng: RandomNumberGenerator) -> String:
	# Só frases declarativas curtas. Um "né?" fecha a frase, nunca é
	# seguido de ponto nem aparece antes de uma pergunta.
	if not text.ends_with(".") or text.count(".") != 1 or text.length() < 14 or text.length() > 75:
		return text
	for mark: String in ["?", "!", ",", "…", "(", ":", ";"]:
		if mark in text:
			return text
	var profile_data: Dictionary = e.mente.get("voz", {})
	var pool: Array = profile_data.get("tiques", [])
	if pool.is_empty() or rng.randf() >= 0.12 + float(profile_data.get("prolixo", 0.3)) * 0.15:
		return text
	var tic: String = pool[rng.randi() % pool.size()]
	if tic in ["né", "né?", "sabe?", "viu?"]:
		return text.trim_suffix(".") + ", " + tic.trim_suffix("?") + "?"
	if tic in ["olha", "pois é", "pra falar a verdade", "sério", "na verdade", "confesso"] and text.get_slice(" ", 0) in ["Eu", "Tô", "Hoje", "Já", "Acho", "Agora", "Vou", "Tem", "Fiquei", "Ainda", "Se", "Queria"]:
		return tic.left(1).to_upper() + tic.substr(1) + ", " + text.left(1).to_lower() + text.substr(1)
	return text
