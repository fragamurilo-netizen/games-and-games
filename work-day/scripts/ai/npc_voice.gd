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


static func pick(key: String, reg: String, rng: RandomNumberGenerator, fields: Dictionary = {}) -> String:
	var d := data()
	var entry: Variant = d.get(key, null)
	if entry == null:
		return ""
	var arr: Array = []
	if entry is Array:
		arr = entry
	elif entry is Dictionary:
		for r: String in [reg, "casual", "formal", "grosso"]:
			if (entry as Dictionary).has(r) and not (entry[r] as Array).is_empty():
				arr = entry[r]
				break
	if arr.is_empty():
		return ""
	# prefere frases cujos campos a pessoa tem (sem pet, nada de "sabia que aprendeu a abrir...")
	var ok: Array = []
	for line: Variant in arr:
		var good := true
		for m: RegExMatch in _field_rx().search_all(str(line)):
			if not fields.has(m.get_string(1)):
				good = false
				break
		if good:
			ok.append(line)
	if not ok.is_empty():
		arr = ok
	return str(arr[rng.randi() % arr.size()])


static var _frx: RegEx


static func _field_rx() -> RegEx:
	if _frx == null:
		_frx = RegEx.new()
		_frx.compile(r"\{([A-Za-z_]+)\}")
	return _frx


static func realize(key: String, e: Employee, reg: String, fields: Dictionary, rng: RandomNumberGenerator, boss_fem := false) -> String:
	var t := pick(key, reg, rng, fields)
	if t == "":
		return ""
	return finish(t, e, reg, fields, rng, boss_fem)


static func finish(t: String, e: Employee, reg: String, fields: Dictionary, rng: RandomNumberGenerator, boss_fem := false) -> String:
	# partes (até três níveis)
	for depth in 3:
		if not t.contains("#"):
			break
		var parts := t.split("#")
		var out := ""
		for i in parts.size():
			if i % 2 == 1:
				var sub := _part(parts[i], reg, rng)
				out += sub if sub != "" else parts[i]
			else:
				out += parts[i]
		t = out
	# campos
	for k: String in fields:
		t = t.replace("{" + k + "}", str(fields[k]))
	if t.contains("{"):
		# campo sem valor: some com a palavra e o espaço
		var rx := RegEx.new()
		rx.compile(r"\s?\{[A-Za-z_]+\}")
		t = rx.sub(t, "", true)
	# concordância com o chefe [o|a] e com quem fala (a)
	var rb := RegEx.new()
	rb.compile(r"\[([^|\]]*)\|([^\]]*)\]")
	var m := rb.search(t)
	while m != null:
		t = t.substr(0, m.get_start()) + (m.get_string(2) if boss_fem else m.get_string(1)) + t.substr(m.get_end())
		m = rb.search(t)
	t = t.replace("senhor(a)", "senhora" if boss_fem else "senhor")
	t = OfficeSim.gtext(t, e.sexo == "f")
	# tique de linguagem
	var p: Dictionary = e.mente.get("voz", {})
	var tq: Array = p.get("tiques", [])
	if not tq.is_empty() and rng.randf() < 0.18 + float(p.get("prolixo", 0.3)) * 0.3 and reg != "formal" and t.length() > 3:
		var tique := str(tq[rng.randi() % tq.size()])
		var first := t.left(1)
		const STARTERS := ["eu", "tô", "tá", "já", "não", "sim", "pode", "fala", "que", "é", "acho", "agora", "hoje", "vou",
			"tudo", "ah", "ai", "valeu", "obrigado", "obrigada", "beleza", "fechou", "se", "isso", "a", "o", "uma", "um", "mas", "então"]
		var w0 := t.substr(0, t.find(" ")).to_lower().trim_suffix(",").trim_suffix("!") if t.find(" ") > 0 else ""
		var starts_ok := w0 in STARTERS
		var ends_ok := t.ends_with(".") and not t.ends_with("...")
		if starts_ok and (rng.randf() < 0.5 or not ends_ok):
			t = tique.left(1).to_upper() + tique.substr(1) + ", " + first.to_lower() + t.substr(1)
		elif ends_ok:
			t = t.trim_suffix(".") + ", " + tique + "."
	t = t.strip_edges()
	if t.length() > 1 and t.left(1) != t.left(1).to_upper():
		t = t.left(1).to_upper() + t.substr(1)
	return t


static func _part(name: String, reg: String, rng: RandomNumberGenerator) -> String:
	var parts: Dictionary = data().get("_partes", {})
	var entry: Variant = parts.get(name, null)
	if entry == null:
		return ""
	var arr: Array = []
	if entry is Array:
		arr = entry
	else:
		for r: String in [reg, "casual", "formal", "grosso"]:
			if (entry as Dictionary).has(r):
				arr = entry[r]
				break
	return str(arr[rng.randi() % arr.size()]) if not arr.is_empty() else ""
