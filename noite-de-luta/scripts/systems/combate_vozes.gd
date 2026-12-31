extends RefCounted
## As três vozes do Combate. Cada peça foi escrita inteira por fora do código, em
## `data/world/vozes_combate.json` (30 de cada autor), e serve de régua para as próximas:
## - Lívia Sarmento, repórter: frase curta, número, nenhum elogio, e a última linha diz o que muda;
## - Nestor Pacheco, colunista: toma partido na primeira frase, fala com o leitor e fecha com um desafio;
## - Jair Nunes, ex-meio-médio (21-9): primeira pessoa, corpo e técnica, e fecha com um conselho.
##
## A peça declara quando serve: `caso` (resultado, previa, marcada...), `se` (fatos que precisam existir),
## `ou` (pelo menos um) e `nao` (fatos que a impedem). O texto usa os fatos de `combate_fatos.gd`:
##   {v}            o fato · {^v} com maiúscula no começo
##   {v:o|a}        concordância com a pessoa v
##   [[ a ~~ b ]]   sai a primeira opção com todos os fatos; se nenhuma tiver, o trecho some
##   {?zebra} {!x}  dentro de [[ ]]: só serve com (sem) o fato, sem escrever nada

const PATH := "res://data/world/vozes_combate.json"
const AUTHORS := {
	"livia": {"n": "Lívia Sarmento", "r": "Repórter"},
	"nestor": {"n": "Nestor Pacheco", "r": "Colunista"},
	"jair": {"n": "Jair Nunes", "r": "Ex-lutador"},
}
## Edições em que a mesma peça não volta (uma a mais do que as guardadas no site: quem lê o arquivo
## inteiro não acha dois textos iguais).
const REST := 13
## Quanto cada fato puxa a escolha: o mais raro conta a história.
const PULL := {"kos3_p": 26.0, "zebra": 22.0, "virada": 22.0, "terceira_p": 22.0, "seg": 24.0, "embalo_v": 18.0, "dividida": 18.0, "caiu_v": 17.0,
	"pernas": 16.0, "acertou_mais_p": 16.0, "quedas_v": 13.0, "desafiante": 13.0, "igual": 11.0, "um_golpe": 7.0, "minha_v": 6.0, "minha_p": 8.0,
	"ko": 3.0, "fin": 3.0, "dec": 2.0, "unanime": 1.0, "era_p": 4.0, "bateu": 3.0, "golpe": 2.0, "tit": 4.0,
	"novato_a": 28.0, "revanche": 22.0, "parado_a": 18.0, "curto": 16.0, "azarao_a": 15.0, "folga_a": 12.0, "minha_a": 9.0, "mesma_arma": 11.0,
	"rivais": 20.0, "motivo": 16.0, "alcance_a": 11.0, "alcance_o": 11.0, "mais_velho_a": 11.0, "mais_velho_o": 11.0,
	"parado_c": 20.0, "retro": 17.0, "prox_a": 15.0, "anterior": 12.0}

static var _pieces: Array = []
static var _slot: RegEx = null


static func pieces() -> Array:
	if _pieces.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_pieces = (data as Dictionary).get("pecas", [])
	return _pieces


static func name_of(author: String) -> String:
	return String((AUTHORS.get(author, {}) as Dictionary).get("n", ""))


static func role_of(author: String) -> String:
	return I18n.t(String((AUTHORS.get(author, {}) as Dictionary).get("r", "")))


static func fits(pc: Dictionary, d: Dictionary) -> bool:
	for k: String in pc.get("se", []):
		if not d.has(k):
			return false
	for k: String in pc.get("nao", []):
		if d.has(k):
			return false
	var any: Array = pc.get("ou", [])
	return any.is_empty() or any.any(func(k: String) -> bool: return d.has(k))


## Escreve a matéria do caso com os fatos `d`. `busy` conta as peças de cada autor já escolhidas nesta
## edição. Sem peça descansada que sirva, devolve {} (não se publica texto repetido), a não ser que
## `must` peça a menos recente mesmo assim (a luta de quem joga sempre sai).
static func write(w: GameWorld, kind: String, d: Dictionary, busy: Dictionary = {}, must: bool = false) -> Dictionary:
	if d.is_empty():
		return {}
	var seen: Dictionary = w.site.get("pecas", {})
	var best := {}
	var top := -INF
	for pc: Dictionary in pieces():
		if String(pc.caso) != kind or not fits(pc, d):
			continue
		var idle := w.week - int(seen.get(pc.id, -999))
		if idle < REST and not must:
			continue
		var s := 0.0
		for k: String in pc.get("se", []):
			s += float(PULL.get(k, 10.0))
		var side := 0.0
		for k: String in pc.get("ou", []):
			if d.has(k):
				side = maxf(side, float(PULL.get(k, 10.0)))
		s += side - 15.0 * int(busy.get(pc.por, 0))
		if idle < REST:
			s -= 60.0 + (REST - idle) * 4.0
		s += float(absi(hash([w.seed, w.week, pc.id, d.get("_ids", [])])) % 1000) * 0.016
		if s > top:
			top = s
			best = pc
	return render(w, best, d) if not best.is_empty() else {}


static func render(w: GameWorld, pc: Dictionary, d: Dictionary) -> Dictionary:
	var titles: Array = pc.t
	var pick := absi(hash([w.seed, w.week, pc.id, "t", d.get("_ids", [])])) % titles.size()
	var body: Array = []
	for t: String in (pc.p as Array) + [pc.f]:
		var text := fill(I18n.t(t), d)
		if text != "":
			body.append(text)
	return {"pc": String(pc.id), "by": String(pc.por), "t": fill(I18n.t(String(titles[pick])), d).trim_suffix("."), "l": fill(I18n.t(String(pc.l)), d), "p": body}


static func fill(text: String, d: Dictionary) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var a := text.find("[[", i)
		if a < 0:
			out += text.substr(i)
			break
		var z := text.find("]]", a)
		if z < 0:
			out += text.substr(i)
			break
		out += text.substr(i, a - i) + _first(text.substr(a + 2, z - a - 2), d)
		i = z + 2
	return once(tidy(_slots(out, d)), d)


## "Miller vinha de 11 vitórias. Miller tentou..." vira "Miller vinha de 11 vitórias. Tentou...": duas frases
## seguidas sobre a mesma pessoa não repetem o nome dela.
static func once(text: String, d: Dictionary) -> String:
	if I18n.lang == "en":
		return text  # Em inglês o verbo não anda sem sujeito.
	for x: String in ["v", "p", "a", "o", "c", "s"]:
		var n := String(d.get(x, ""))
		if n == "" or not text.contains(". " + n + " "):
			continue
		var out: Array = []
		var before := false
		for s: String in text.split(". "):
			var mine := s.begins_with(n + " ")
			var rest := s.substr(n.length() + 1)
			# Só corta quando o que vem depois do nome é verbo (minúscula, sem "e", "vs" ou vírgula).
			if mine and before and rest != "" and rest[0] == rest[0].to_lower() and not rest.begins_with("e ") and not rest.begins_with("y ") and not rest.begins_with("vs "):
				out.append(Pauta.cap(rest))
			else:
				out.append(s)
			before = mine
		text = ". ".join(out)
	return text


## A primeira opção em que nada falta.
static func _first(block: String, d: Dictionary) -> String:
	for opt: String in block.split("~~"):
		var ok := true
		for m: RegExMatch in _rx().search_all(opt):
			var mark := m.get_string(1)
			var key := m.get_string(2)
			if (mark == "!") == d.has(key):
				ok = false
				break
		if ok:
			return opt
	return ""


static func _rx() -> RegEx:
	if _slot == null:
		_slot = RegEx.create_from_string("\\{([\\^?!]?)([A-Za-z_0-9]+)(?::([^{}|]*)\\|([^{}]*))?\\}")
	return _slot


## Pedaços que são nome de gente, casa ou evento: não passam pela tradução ("Costa" é sobrenome).
const NAMES := ["dono", "fav", "azar", "fila_c", "desafiante", "anterior", "maior", "ultimo", "evento", "publico", "antiga", "nova", "destino", "texto"]


## O fato na língua do jogo. Os fatos nascem em português, um pedaço por vez.
static func _said(key: String, d: Dictionary) -> String:
	var v := String(d.get(key, ""))
	if I18n.is_pt() or v == "" or key.length() == 1 or key in NAMES or key.begins_with("casa_") or key.begins_with("tecnico_") or (key.begins_with("prox_") and not key.begins_with("prox_data_")):
		return v
	var en := I18n.lang == "en"
	if key == "ev" and d.has("evento"):
		return ("at " if en else "en ") + String(d.evento) if I18n.lang in ["en", "es"] else I18n.t(v)
	if key.begins_with("cartel_") and v == "cartel zerado":
		return "0-0"
	if key == "um_golpe":
		return _a_hit(v)
	if key == "como" and d.has("fin") and d.has("um_golpe"):
		return I18n.t("com %s no %dº round") % [_a_hit(String(d.um_golpe)), int(d.round_n)]
	if key == "vez_v":
		var two := v.split(" ", true, 1)
		return "%s %s" % [I18n.t(two[0]).trim_suffix("o") if two[0] in ["primeiro", "terceiro"] and I18n.lang == "es" else I18n.t(two[0]), I18n.t(two[1])]
	return I18n.t(v)


## "a right hook", "an elbow", "una patada alta", "un codazo".
static func _a_hit(pt: String) -> String:
	var whole := I18n.exact(pt)
	if whole != "":
		return whole
	var x := I18n.t(pt.trim_prefix("uma ").trim_prefix("um "))
	if I18n.lang == "en":
		return ("an " if x.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + x
	if I18n.lang == "es":
		var w0 := x.get_slice(" ", 0)
		return ("una " if w0 != "mata" and (w0.ends_with("a") or w0.ends_with("ión") or w0 == "llave") else "un ") + x
	return x


static func _slots(text: String, d: Dictionary) -> String:
	var out := ""
	var at := 0
	for m: RegExMatch in _rx().search_all(text):
		out += text.substr(at, m.get_start() - at)
		at = m.get_end()
		var mark := m.get_string(1)
		var key := m.get_string(2)
		if mark == "?" or mark == "!":
			continue
		if m.get_string(3) != "" or m.get_string(4) != "":
			out += m.get_string(4) if bool((d.get("_f", {}) as Dictionary).get(key, false)) else m.get_string(3)
			continue
		var v := _said(key, d)
		out += Pauta.cap(v) if mark == "^" else v
	return out + text.substr(at)


## Espaços que sobraram dos trechos que não saíram, "Jr.." e a maiúscula do começo das frases.
static func tidy(t: String) -> String:
	while t.contains("  "):
		t = t.replace("  ", " ")
	t = t.replace("..", ".").replace(" .", ".").replace(" ,", ",").replace(".”,", "”,").replace("cartel de cartel zerado", "cartel zerado").strip_edges()
	var out := ""
	var up := true
	for i in t.length():
		var c := t[i]
		out += c.to_upper() if up else c
		if c in [".", "?", "!"]:
			# "K. Silva" e "3.200" não abrem frase: só depois de um espaço.
			up = i + 1 < t.length() and t[i + 1] == " " and not _short(t, i)
		elif up and c != " " and c != "“" and c != "\"":
			up = false
	return out


## "Jr." e a letra solta de um nome abreviado não fecham frase.
static func _short(t: String, i: int) -> bool:
	var a := t.rfind(" ", i)
	var word := t.substr(a + 1, i - a - 1)
	return word in ["Jr", "Sr", "St", "Dr"] or (word.length() == 1 and word == word.to_upper())


## Os nomes de fatos que uma peça usa: [obrigatórios fora de [[ ]], todos] (para a prova).
static func needs(text: String) -> Array:
	var free: Array = []
	var all: Array = []
	var inside := RegEx.create_from_string("\\[\\[.*?\\]\\]")
	for m: RegExMatch in _rx().search_all(text):
		all.append(m.get_string(2))
	for m: RegExMatch in _rx().search_all(inside.sub(text, "", true)):
		free.append(m.get_string(2))
	return [free, all]
