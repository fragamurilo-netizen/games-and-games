extends RefCounted
## Reconhecimento local de intenções de trabalho. Normalização e pesos de
## c8dca6a (IntentParser); não encaminha ação, não chama a rede e não persiste texto.
const SOURCE := "res://data/ia/office_lexicon_work.json"
const LEVEL := 1.6
static var _rows: Array = []


static func classify(user_line: String) -> String:
	var norm := normalize(user_line.left(220))
	if norm.is_empty() or norm.split(" ", false).size() > 32:
		return ""
	var padded := " " + norm + " "
	# Um fragmento de citação, condição, tempo passado ou pedido composto não é instrução.
	for blocker: String in ["nao", "sem", "se", "ou", "ontem", "amanha", "depois", "disse", "dizia"]:
		if padded.contains(" " + blocker + " "):
			return ""
	for marker: String in ["\n", "\r", "\t", ":", "\"", "“", "”", "«", "»", ";", "(", ")"]:
		if user_line.contains(marker):
			return ""
	if _rows.is_empty():
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
		if not decoded is Array:
			return ""
		_rows = decoded
	var best := 0.0
	var second := 0.0
	var name := ""
	for row: Dictionary in _rows:
		var score := score_terms(norm, row.get("termos", {}))
		if score > best:
			second = best
			best = score
			name = str(row.get("id", ""))
		else:
			second = maxf(second, score)
	if best >= LEVEL and best - second >= 0.5:
		return name
	return ""


static func normalize(text: String) -> String:
	var t := text.to_lower()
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
		if ABBR.has(words[i]):
			words[i] = ABBR[words[i]]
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
