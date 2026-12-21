class_name IntentParser
extends RefCounted
## Entende o que o jogador digitou, sem Internet e sem modelo de linguagem: normaliza o texto,
## soma os termos de cada intenção de data/ia/intencoes.json e mede o tom (grosseria, cortesia,
## carinho, conteúdo explícito, grito, pressa). Também acha colegas citados pelo nome, horário de
## prazo e o assunto da vida pessoal. O resultado é um dicionário simples que o Dialogue usa.

const DATA := "res://data/ia/intencoes.json"

static var _data: Dictionary = {}
static var _chat: Dictionary = {}
static var _clock: RegEx
static var _hour: RegEx


static func data() -> Dictionary:
	if _data.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = j if j is Dictionary else {}
		_clock = RegEx.new()
		_clock.compile(r"\b([0-9]{1,2})(?:h|:)([0-9]{2})?\b")
		_hour = RegEx.new()
		_hour.compile(r"\bas ([0-9]{1,2})\b")
	return _data


static func chat_data() -> Dictionary:
	if _chat.is_empty():
		_chat = DB._read("ia/conversa_livre.json", {})
	return _chat


static func normalize(text: String) -> String:
	var t := text.to_lower()
	var rules := chat_data()
	if not t.is_empty() and not t.is_valid_ascii_identifier():
		for symbol: String in rules.symbols:
			t = t.replace(symbol, rules.symbols[symbol])
	const PAIRS := [["á", "a"], ["â", "a"], ["ã", "a"], ["à", "a"], ["é", "e"], ["ê", "e"], ["í", "i"], ["ó", "o"],
		["ô", "o"], ["õ", "o"], ["ú", "u"], ["ü", "u"], ["ç", "c"]]
	for p: Array in PAIRS:
		t = t.replace(p[0], p[1])
	var out := ""
	for i in t.length():
		var c := t[i]
		var code := c.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or c == ":":
			out += c
		else:
			out += " "
	# abreviações de chat
	var words := out.split(" ", false)
	const ABBR := {"vc": "voce", "vcs": "voces", "ce": "voce", "pq": "porque", "q": "que", "tb": "tambem", "tbm": "tambem",
		"blz": "beleza", "msm": "mesmo", "hj": "hoje", "amanha": "amanha", "obg": "obrigado", "vlw": "valeu", "td": "tudo",
		"tds": "todos", "mto": "muito", "mt": "muito", "pra": "pra", "pro": "pro", "cmg": "comigo", "ctg": "contigo",
		"dps": "depois", "agr": "agora", "nd": "nada", "n": "nao", "s": "sim", "eh": "e", "to": "to", "tá": "ta"}
	for i in words.size():
		var word: String = words[i]
		if word.length() > 2 and not word.is_valid_int():
			var reduced := ""
			var run := 0
			for c: String in word:
				run = run + 1 if reduced.ends_with(c) else 1
				if run <= 2 or c.is_valid_int() or (c == "k" and run == 3):
					reduced += c
				elif run == 3 and c != "k":
					reduced = reduced.left(-1)
			word = reduced
		words[i] = ABBR.get(word, rules.shortcuts.get(word, word))
	return " ".join(words)


static func score_terms(norm: String, terms: Dictionary) -> float:
	## Soma o peso dos termos que aparecem. "x*" casa com palavra que começa com x.
	var padded := " " + norm + " "
	var words := norm.split(" ", false)
	var total := 0.0
	for term: String in terms:
		var w := float(terms[term])
		if term.ends_with("*"):
			var stem := term.left(term.length() - 1)
			if stem.contains(" "):
				if padded.contains(" " + stem):
					total += w
			else:
				for word: String in words:
					if word.begins_with(stem):
						total += w
						break
		elif padded.contains(" " + term + " "):
			total += w
	return total


static func parse(text: String, staff: Array = [], tema := "", self_id := "") -> Dictionary:
	## {intencao, confianca, ranking, grosseria, cortesia, carinho, explicito, preconceito, grito,
	##  pressa, pergunta, alvo (id de colega citado), vida (assunto pessoal), prazo_h, texto, norm}
	var d := data()
	var norm := normalize(text)
	var lex: Dictionary = d.get("lexicos", {})
	var out := {"texto": text, "norm": norm, "intencao": "nada", "confianca": 0.0, "ranking": [],
		"grosseria": score_terms(norm, lex.get("insulto", {})), "cortesia": score_terms(norm, lex.get("cortesia", {})),
		"carinho": score_terms(norm, lex.get("carinho", {})), "explicito": score_terms(norm, lex.get("explicito", {})),
		"preconceito": score_terms(norm, lex.get("preconceito", {})), "pressa": score_terms(norm, lex.get("pressa", {})),
		"reservado": score_terms(norm, lex.get("reservado", {})), "pergunta": text.contains("?"),
		"grito": _shout(text), "alvo": "", "vida": "", "prazo_h": -1.0}
	# colega citado pelo nome ou apelido
	for o: Variant in staff:
		var oid: String = o.id if o is Object else str(o.get("id", ""))
		if oid == self_id:
			continue
		var ap: String = o.apelido if o is Object else str(o.get("apelido", ""))
		var nm: String = o.nome if o is Object else str(o.get("nome", ""))
		for cand: String in [ap, nm.split(" ")[0]]:
			var n := normalize(cand)
			if n.length() >= 3 and (" " + norm + " ").contains(" " + n + " "):
				out["alvo"] = oid
				break
		if out["alvo"] != "":
			break
	for k: String in (d.get("temas_vida", {}) as Dictionary):
		if (" " + norm).contains(" " + k):
			out["vida"] = str(d["temas_vida"][k])
			break
	out["prazo_h"] = _deadline(norm)
	# intenções
	var ranking: Array = []
	for it: Dictionary in d.get("intencoes", []):
		var ctx: Array = it.get("contexto", [])
		if not ctx.is_empty() and not _tema_in(tema, ctx):
			continue
		var s := score_terms(norm, it.get("termos", {}))
		match str(it["id"]):
			"xingar":
				s = float(out["grosseria"]) * 0.9
			"perguntar_colega":
				s = s + 1.4 if out["alvo"] != "" else 0.0
			"pedir_opiniao":
				if out["alvo"] != "":
					s -= 1.8
			"perguntar_vida":
				if out["vida"] != "":
					s += 0.8
			"flertar":
				s += float(out["carinho"]) * 0.6
			"convidar_reservado":
				s += float(out["reservado"]) * 0.8
		if tema != "" and not ctx.is_empty():
			s += 0.6     # dentro de uma entrevista, pergunta de entrevista ganha
		if s > 0.0:
			ranking.append([s, str(it["id"])])
	ranking.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	out["ranking"] = ranking
	if not ranking.is_empty():
		out["intencao"] = ranking[0][1]
		out["confianca"] = clampf(float(ranking[0][0]) / 3.0, 0.0, 1.0)
	elif float(out["explicito"]) > 0.0:
		out["intencao"] = "flertar"
	# "sim"/"não" curtos dentro de uma conversa com tema valem mais do que qualquer palavra solta
	if tema != "" and norm.split(" ", false).size() <= 3:
		for r: Array in ranking:
			if r[1] in ["aceitar", "recusar"]:
				out["intencao"] = r[1]
				break
	return out


static func _tema_in(tema: String, ctx: Array) -> bool:
	for c: String in ctx:
		if tema == c or tema.begins_with(c + "."):
			return true
	return false


static func _shout(text: String) -> bool:
	var letters := 0
	var upper := 0
	for i in text.length():
		var c := text[i]
		if c.to_lower() != c.to_upper():
			letters += 1
			if c == c.to_upper():
				upper += 1
	return text.contains("!!") or (letters >= 6 and float(upper) / letters > 0.7)


static func _deadline(norm: String) -> float:
	## Hora do prazo citado ("até as 15h", "15:30", "amanhã"). Amanhã = 24 + 12.
	data()
	var tomorrow := norm.contains("amanha")
	var extra := 24.0 if tomorrow else 0.0
	var m := _clock.search(norm)
	if m != null:
		var h := int(m.get_string(1))
		var mi := int(m.get_string(2)) if m.get_string(2) != "" else 0
		if h <= 23 and mi < 60:
			return extra + h + mi / 60.0
		return -1.0
	m = _hour.search(norm)
	if m != null and int(m.get_string(1)) <= 23:
		var h2 := int(m.get_string(1))
		return extra + float(h2 + 12 if h2 < 7 else h2)
	if tomorrow:
		return 36.0
	if norm.contains("fim do dia") or norm.contains("hoje"):
		return 17.5
	return -1.0
