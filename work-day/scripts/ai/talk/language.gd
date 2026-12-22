class_name Language
extends RefCounted
## Português para a conversa livre: conjugação dos verbos, léxico por sentido, correção de erro de
## digitação, separação de orações e o "quadro" de cada oração (ato, sujeito, verbo, objeto, tempo,
## polaridade, pessoas, dinheiro, hora). Tudo em memória, sem Internet e sem modelo de linguagem.
## Os dados ficam em data/ia/papo/ (verbos.json, palavras.json).

const DIR := "ia/papo/"
const ACCENTS := {"á": "a", "â": "a", "ã": "a", "à": "a", "ä": "a", "é": "e", "ê": "e", "è": "e", "í": "i", "ì": "i", "ó": "o", "ô": "o", "õ": "o", "ò": "o",
	"ú": "u", "ü": "u", "ù": "u", "ç": "c", "ñ": "n"}
## Só com acento são verbo: "é", "está", "dá". Sem acento, o contexto decide (Clause._lean).
const ACUTE := {"é": "ser", "está": "estar", "estás": "estar", "dá": "dar", "dê": "dar", "vê": "ver", "há": "haver", "lê": "ler", "pôr": "por", "têm": "ter", "vêm": "vir", "pára": "parar", "crê": "crer", "são": "ser", "dão": "dar", "vão": "ir"}
const PERSONS := ["1s", "2s", "3s", "1p", "3p"]

static var _ready := false
static var forms: Dictionary = {}        # forma sem acento -> [[infinitivo, tempo, pessoa], ...]
static var table: Dictionary = {}        # infinitivo -> {tempo -> [5 formas com acento] ou forma}
static var verb_class: Dictionary = {}   # infinitivo -> classe
static var nouns: Dictionary = {}        # palavra sem acento -> {w, cat, g, val}
static var spelled: Dictionary = {}      # palavra sem acento -> com acento
static var words: Dictionary = {}        # tudo que é conhecido (para corrigir digitação)
static var data: Dictionary = {}


# ------------------------------------------------------------------ preparo

static func boot() -> void:
	if _ready:
		return
	_ready = true
	data = DB._read(DIR + "palavras.json", {})
	data.funcao = {}
	for tag: String in data.funcao_grupos:
		for w: String in str(data.funcao_grupos[tag]).split(" ", false):
			data.funcao.get_or_add(w.trim_suffix("_").replace("_", " "), tag)
	var v: Dictionary = DB._read(DIR + "verbos.json", {})
	var accents: Dictionary = v.get("acentos", {})
	var swap := {}
	for k: String in ["e_i", "o_u", "u_o"]:
		for w: String in str(v[k]).split(" "):
			swap[w] = k
	for cls: String in v.classes:
		for inf: String in str(v.classes[cls]).split(" ", false):
			if not verb_class.has(inf):
				verb_class[inf] = cls
			if not table.has(inf):
				_conjugate(inf, str(accents.get(inf, inf)), v.irregulares.get(inf, {}), swap.get(inf, ""))
	for w: String in data.funcao:
		spelled[w] = w
	for w: String in str(data.funcao_acentos).split(" ", false):
		spelled[strip(w)] = w
	# As palavras do próprio jogo vêm primeiro: já têm a grafia mais comum de cada uma.
	for w: String in str(DB._read(DIR + "vocabulario.json", {"palavras": ""}).palavras).split(" ", false) + str(data.gerais).split(" ", false):
		var n := strip(w)
		spelled.get_or_add(n, w)
		words[n] = true
	for inf: String in table:
		_index(inf)
	for cat: String in data.categorias:
		for w: String in str(data.categorias[cat]).split(" ", false):
			_noun(w, cat)
	for side: String in ["bom", "ruim"]:
		for w: String in str(data.valor[side]).split(" ", false):
			var n := strip(w)
			var ends: Array = ["o", "a", "os", "as"] if w.ends_with("o") else [w.right(1), w.right(1) + "s"]
			for end: String in ends:
				spelled.get_or_add(n.left(-1) + strip(end), w.left(-1) + end)
				words[n.left(-1) + strip(end)] = true
	for group: String in ["funcao", "girias"]:
		for w: String in data[group]:
			words[w] = true
	for w: String in forms:
		words[w] = true
	for w: String in nouns:
		words[w] = true
	for w: String in spelled:
		words[w] = true


static func _noun(entry: String, cat: String) -> void:
	# "praia", "mapa:m", "pão_de_queijo"
	var g := ""
	var w := entry
	if ":" in entry:
		g = entry.get_slice(":", 1)
		w = entry.get_slice(":", 0)
	w = w.trim_suffix("_").replace("_", " ")
	var n := strip(w).replace("-", " ") if "-" in w else strip(w)
	if nouns.has(n):
		if not cat in nouns[n].cats:
			nouns[n].cats.append(cat)
		return
	nouns[n] = {"w": w, "cat": cat, "cats": [cat], "g": g if g != "" else gender(n)}
	spelled.get_or_add(n, w)
	if not " " in n:
		var pl := plural(n)
		if not nouns.has(pl):
			nouns[pl] = {"w": plural(w), "cat": cat, "cats": [cat], "g": nouns[n].g, "pl": n}


static func strip(text: String) -> String:
	var t := text.to_lower()
	for a: String in ACCENTS:
		if a in t:
			t = t.replace(a, ACCENTS[a])
	return t


static func gender(noun: String) -> String:
	var n := strip(noun).get_slice(" ", 0)
	for end: String in ["ema", "oma", "ama", "eta"]:
		if n.ends_with(end) and n in ["problema", "sistema", "tema", "cinema", "poema", "idioma", "programa", "planeta", "sintoma", "diploma", "drama", "grama"]:
			return "m"
	for end: String in ["a", "ao", "ade", "gem", "ude", "ez", "ice", "as", "oes", "ades", "gens"]:
		if n.ends_with(end):
			if end == "ao":
				return "f" if n.ends_with("cao") or n.ends_with("sao") or n.ends_with("tao") and n in ["questao", "gestao"] else "m"
			return "f"
	return "m"


static func plural(w: String) -> String:
	if w.ends_with("s") or w.ends_with("x"):
		return w
	if w.ends_with("ção") or w.ends_with("cao") or w.ends_with("são") or w.ends_with("sao"):
		return w.left(-2) + ("ões" if w.ends_with("ão") else "oes")
	if w.ends_with("m"):
		return w.left(-1) + "ns"
	if w.ends_with("r") or w.ends_with("z"):
		return w + "es"
	if w.ends_with("al"):
		return w.left(-1) + "is"
	if w.ends_with("el"):
		return w.left(-2) + ("eis" if w == strip(w) else "éis")
	return w + "s"


# ------------------------------------------------------------------ conjugação

static func _conjugate(inf: String, spelt: String, irr: Dictionary, swap: String) -> void:
	var t := {}
	var stem := spelt.left(-2) if inf != "por" and not inf.ends_with("por") else spelt.left(-1)
	var end := inf.right(2)
	if inf.ends_with("por"):
		end = "er"
	var soft := stem      # antes de e/i nos -ar
	var hard := stem      # antes de o/a nos -er/-ir
	if end == "ar":
		if stem.ends_with("c"):
			soft = stem.left(-1) + "qu"
		elif stem.ends_with("g"):
			soft = stem + "u"
		elif stem.ends_with("ç"):
			soft = stem.left(-1) + "c"
	else:
		if stem.ends_with("gu"):
			hard = stem.left(-1)
		elif stem.ends_with("g"):
			hard = stem.left(-1) + "j"
		elif stem.ends_with("c"):
			hard = stem.left(-1) + "ç"
	if swap == "e_i" or swap == "o_u":
		var from := "e" if swap == "e_i" else "o"
		var pos := hard.rfind(from)
		if pos >= 0:
			hard = hard.left(pos) + ("i" if from == "e" else "u") + hard.substr(pos + 1)
	var open := stem      # eu/ele do presente nos u->o
	if swap == "u_o":
		var pos := stem.rfind("u")
		open = stem.left(pos) + "o" + stem.substr(pos + 1)
	match end:
		"ar":
			var ear := stem.ends_with("e")
			var p := stem + "i" if ear else stem
			t.pres = [p + "o", p + "as", p + "a", stem + "amos", p + "am"]
			t.pret = [soft + "ei", stem + "aste", stem + "ou", stem + "amos", stem + "aram"]
			t.impf = [stem + "ava", stem + "avas", stem + "ava", stem + "ávamos", stem + "avam"]
			var sp := soft + "i" if ear else soft
			t.subj = [sp + "e", sp + "es", sp + "e", soft + "emos", sp + "em"]
			t.fsub = [stem + "ar", stem + "ares", stem + "ar", stem + "armos", stem + "arem"]
			t.isub = [stem + "asse", stem + "asses", stem + "asse", stem + "ássemos", stem + "assem"]
			t.ger = stem + "ando"
			t.part = stem + "ado"
		"er", "ir":
			var v := "e" if end == "er" else "i"
			var acc := "ê" if end == "er" else "í"
			t.pres = [hard + "o", open + "es", open + "e", stem + v + "mos", open + "em"]
			t.pret = [stem + "i", stem + v + "ste", stem + v + "u", stem + v + "mos", stem + v + "ram"]
			t.impf = [stem + "ia", stem + "ias", stem + "ia", stem + "íamos", stem + "iam"]
			t.subj = [hard + "a", hard + "as", hard + "a", hard + "amos", hard + "am"]
			t.fsub = [stem + v + "r", stem + v + "res", stem + v + "r", stem + v + "rmos", stem + v + "rem"]
			t.isub = [stem + v + "sse", stem + v + "sses", stem + v + "sse", stem + acc + "ssemos", stem + v + "ssem"]
			t.ger = stem + v + "ndo"
			t.part = stem + "ido"
	var f: String = irr.get("fut", spelt if inf != "por" else "por")
	t.fut = [f + "ei", f + "ás", f + "á", f + "emos", f + "ão"]
	t.cond = [f + "ia", f + "ias", f + "ia", f + "íamos", f + "iam"]
	for k: String in ["pres", "pret", "subj", "impf"]:
		if irr.has(k):
			t[k] = Array(str(irr[k]).split(" "))
	if irr.has("imp"):
		var i: String = irr.imp
		var tail := "sse" if not i.ends_with("s") else "se"
		t.isub = [i + tail, i + tail + "s", i + tail, i + tail.replace("se", "") + "semos", i + tail + "m"]
		t.fsub = [i + "r", i + "res", i + "r", i + "rmos", i + "rem"]
	for k: String in ["ger", "part"]:
		if irr.has(k):
			t[k] = irr[k]
	t.inf = spelt
	table[inf] = t


static func _index(inf: String) -> void:
	var t: Dictionary = table[inf]
	# A ordem importa: a primeira análise é a leitura mais comum.
	for tense: String in ["pres", "pret", "impf", "fut", "cond", "isub", "subj", "fsub"]:
		for i in 5:
			_form(t[tense][i], inf, tense, PERSONS[i])
	_form(t.ger, inf, "ger", "")
	_form(t.part, inf, "part", "")
	var p: String = t.part
	if p.ends_with("o"):
		for end: String in ["a", "os", "as"]:
			_form(p.left(-1) + end, inf, "part", "")
	_form(t.inf, inf, "inf", "")


static func _form(w: String, inf: String, tense: String, person: String) -> void:
	var n := strip(w)
	var list: Array = forms.get_or_add(n, [])
	list.append([inf, tense, person])
	if not spelled.has(n):
		spelled[n] = w


## Forma conjugada com acento: conj("comprar", "pret", "3s") -> "comprou".
static func conj(inf: String, tense: String, person := "") -> String:
	boot()
	if not table.has(inf):
		return inf
	var t: Dictionary = table[inf]
	if tense in ["ger", "part", "inf"]:
		return t[tense]
	return t[tense][maxi(0, PERSONS.find(person))]


# ------------------------------------------------------------------ palavras

static func _clean(raw: String) -> String:
	var n := strip(raw)
	var out := ""
	for i in n.length():
		var c := n.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57):
			out += n[i]
	return out


static func _squeeze(n: String) -> String:
	# "siiiim" -> "sim"; "nossaaa" -> "nossa"; mantém rr, ss e números.
	var out := ""
	for i in n.length():
		var c := n[i]
		if i >= 1 and c == n[i - 1] and not c.is_valid_int():
			if not c in ["r", "s", "e", "o"] or (i >= 2 and c == n[i - 2]) or i == n.length() - 1:
				continue
		out += c
	return out


const NEAR := {"a": "sqze", "b": "vn", "c": "xvs", "d": "sf", "e": "wri", "f": "dg", "g": "fhj", "h": "gj", "i": "uoey", "j": "hkg", "k": "jlc", "l": "ku",
	"m": "n", "n": "bm", "o": "ipu", "p": "o", "q": "wa", "r": "et", "s": "adzc", "t": "ry", "u": "yiol", "v": "cb", "w": "qe", "x": "zcs", "y": "tui", "z": "xsa"}


## Corrige um erro de digitação contra o vocabulário: letra trocada de lugar, dobrada, faltando ou
## vizinha no teclado (ou de mesmo som). Vazio se não achar; a primeira letra nunca muda.
static func fix(n: String) -> String:
	if n.length() < 4:
		return ""
	for i in range(1, n.length()):
		if i + 1 < n.length():
			var swap := n.left(i) + n[i + 1] + n[i] + n.substr(i + 2)
			if words.has(swap):
				return swap
		if n[i] == n[i - 1]:
			var cut := n.left(i) + n.substr(i + 1)
			if words.has(cut):
				return cut
	for i in range(1, n.length()):
		for c: String in NEAR.get(n[i], ""):
			var rep := n.left(i) + c + n.substr(i + 1)
			if words.has(rep):
				return rep
	for i in range(1, n.length() + 1):
		for c in "eaiosrntmdlcpuvgbfhqjxz":
			var ins := n.left(i) + c + n.substr(i)
			if words.has(ins) and (ins.length() > 5 or c in ["a", "e", "i", "o", "u"]):
				return ins
	if n.length() >= 6:
		for i in range(1, n.length()):
			var cut := n.left(i) + n.substr(i + 1)
			if words.has(cut):
				return cut
	return ""


## Verbo que não está na lista, reconhecido pela terminação ("exagerei", "googlando").
static func guess_verb(n: String) -> Array:
	const ENDS := [["ariamos", "ar", "cond", "1p"], ["ando", "ar", "ger", ""], ["endo", "er", "ger", ""], ["indo", "ir", "ger", ""], ["aram", "ar", "pret", "3p"], ["eram", "er", "pret", "3p"],
		["iram", "ir", "pret", "3p"], ["amos", "ar", "pres", "1p"], ["aria", "ar", "cond", "3s"], ["asse", "ar", "isub", "3s"], ["avam", "ar", "impf", "3p"],
		["ava", "ar", "impf", "3s"], ["ei", "ar", "pret", "1s"], ["ou", "ar", "pret", "3s"], ["eu", "er", "pret", "3s"], ["iu", "ir", "pret", "3s"], ["ar", "ar", "inf", ""], ["er", "er", "inf", ""], ["ir", "ir", "inf", ""]]
	for e: Array in ENDS:
		if n.ends_with(e[0]) and n.length() - str(e[0]).length() >= 3:
			var stem := n.left(-str(e[0]).length())
			if e[1] == "ar" and stem.ends_with("qu"):
				stem = stem.left(-2) + "c"
			elif e[1] == "ar" and stem.ends_with("gu"):
				stem = stem.left(-1)
			var inf: String = stem + str(e[1])
			# Verbo novo em português termina em -ar. "poker" e "laser" não são verbos.
			if e[1] != "ar" and not table.has(inf) and RegEx.create_from_string("^[^kwy]+(ec|sc|[eo]nd|ced|met|olv|uz|clu|tru|fer|vert|prim|sum|un|ib)[ei]r$").search(inf) == null:
				return []
			if not table.has(inf):
				_conjugate(inf, inf, {}, "")
				verb_class[inf] = "outro"
			return [[inf, e[2], e[3]]]
	return []


static func known(n: String) -> bool:
	return words.has(n) or n.is_valid_int()


## Troca gírias e frases feitas ("tô na merda", "manda a real") pelo que elas querem dizer.
static var _set: Dictionary = {}

static func idioms(text: String) -> String:
	boot()
	if _set.is_empty():
		for k: String in data.get("expressoes", {}):
			var key := strip(k).split(" ", false)
			_set.get_or_add(key[0], []).append([key, str(data.expressoes[k])])
		for k: String in _set:
			_set[k].sort_custom(func(a: Array, b: Array) -> bool: return a[0].size() > b[0].size())
	var words := text.split(" ", false)
	var bare: Array = []
	for w: String in words:
		bare.append(strip(w).trim_suffix(",").trim_suffix(".").trim_suffix("!").trim_suffix("?").trim_suffix("…"))
	var out := PackedStringArray()
	var i := 0
	while i < words.size():
		var hit := false
		for row: Array in _set.get(bare[i], []):
			var key: PackedStringArray = row[0]
			if i + key.size() > words.size():
				continue
			var same := true
			for j in key.size():
				if bare[i + j] != key[j] or j < key.size() - 1 and strip(words[i + j]) != bare[i + j]:
					same = false
					break
			if same:
				var last := words[i + key.size() - 1]
				var tail := ""
				while last != "" and last.right(1) in [",", ".", "!", "?", "…"]:
					tail = last.right(1) + tail
					last = last.left(-1)
				if row[1] != "" or tail != "":
					out.append(str(row[1]) + tail)
				i += key.size()
				hit = true
				break
		if not hit:
			out.append(words[i])
			i += 1
	return " ".join(out).replace(" ,", ",").strip_edges()


## Quebra o texto em palavras com leitura: [{raw, n, w, pos, ...}]. `names`: nome sem acento -> id.
static func tokens(text: String, names: Dictionary = {}) -> Array:
	boot()
	var out: Array = []
	var slang: Dictionary = data.girias
	var buf := text
	for title: String in ["Dr", "Dra", "Sr", "Sra", "dr", "dra", "sr", "sra"]:
		if title + "." in buf:
			buf = (" " + buf).replace(" " + title + ".", " " + title + " ").strip_edges()
	for p: String in [",", ".", "!", "?", ";", "\n", "…", "(", ")", "\""]:
		buf = buf.replace(p, " " + p + " ")
	buf = buf.replace(". . .", "…")
	for raw: String in buf.split(" ", false):
		if raw in [",", ".", "!", "?", ";", "\n", "…", "(", ")", "\""]:
			out.append({"raw": raw, "n": raw, "pos": "."})
			continue
		if raw.contains("$") or (raw.length() > 1 and raw[0].is_valid_int()):
			var money := raw.to_lower().replace("r$", "")
			var mil := money.ends_with("k") or money.ends_with("mil")
			var digits := ""
			for c in money:
				if c.is_valid_int() or c in [",", ".", ":", "h"]:
					digits += c
			if digits != "":
				out.append({"raw": raw, "n": digits, "pos": "num", "mil": mil, "real": raw.contains("$")})
				continue
		var n := _clean(raw)
		if raw.contains("-") and not nouns.has(n):
			# "segunda-feira", "meio-dia": o léxico guarda com espaço ou sem nada.
			var open := strip(raw).replace("-", " ").strip_edges()
			if n in ["meiodia", "meianoite"]:
				out.append({"raw": raw, "n": "12h" if n == "meiodia" else "0h", "pos": "num"})
				continue
			if nouns.has(open) or open.trim_suffix(" feira") != open:
				out.append({"raw": raw, "n": open.trim_suffix(" feira"), "pos": "s", "noun": nouns.get(open, nouns.get(open.trim_suffix(" feira"), {"w": raw, "cats": ["data"], "g": "f"}))})
				continue
			var bits := open.split(" ", false)
			if bits.size() == 2 and bits[1] in ["me", "te", "se", "lo", "la", "os", "as", "o", "a", "nos", "lhe"] and forms.has(bits[0]):
				out.append(_tag(bits[0], bits[0], names))
				out.append(_tag(bits[1] if not bits[1] in ["lo", "la", "o", "a"] else "ele", bits[1], names))
				continue
		if n == "":
			out.append({"raw": raw, "n": raw, "pos": "."})
			continue
		if not words.has(n) and not names.has(n) and not slang.has(n):
			var made := _derive(n, raw)
			if not made.is_empty():
				out.append(made)
				continue
			var sq := _squeeze(n)
			if words.has(sq) or slang.has(sq) or names.has(sq):
				n = sq
			elif is_laugh(n):
				out.append({"raw": raw, "n": "kkk", "pos": "riso"})
				continue
			else:
				var fixed := fix(n)
				if fixed != "":
					out.append(_tag(fixed, spelled.get(fixed, fixed), names, true))
					continue
				var guess := guess_verb(n)
				if not guess.is_empty():
					out.append({"raw": raw, "n": n, "pos": "v", "verb": guess, "guess": true})
					continue
		if slang.has(n) and not names.has(n):
			for w: String in str(slang[n]).split(" "):
				out.append(_tag(strip(w), w, names))
			continue
		out.append(_tag(n, raw, names))
	return out


## Palavra que não está na lista, mas nasce de uma que está: "rapidinho", "voador", "lindíssima",
## "reconhecimento", "comestível". Vazio se a base não existe.
static func _derive(n: String, raw: String) -> Dictionary:
	var out := {"raw": raw, "n": n, "pos": "s", "made": true}
	if n.length() < 5:
		return {}
	if n.ends_with("mente") and n.length() > 8:
		out.pos = "adv"
		return out
	for end: String in ["zinhos", "zinhas", "zinho", "zinha", "inhos", "inhas", "inho", "inha", "issimos", "issimas", "issimo", "issima", "zao", "zona", "ona", "aco", "aca", "ao"]:
		if not n.ends_with(end):
			continue
		var stem := n.left(-end.length())
		if stem.length() < 3:
			continue
		var fem := end.ends_with("a") or end.ends_with("as")
		for tail: String in ["", "a" if fem else "o", "o" if fem else "a", "e", "ca" if fem else "co"]:
			var base := stem + tail
			if stem.ends_with("qu") and tail in ["o", "a"]:
				base = stem.left(-2) + "c" + tail
			if base.length() < 3 or not words.has(base) or data.funcao.has(base) and not value(base) != 0:
				continue
			if nouns.has(base):
				out.noun = nouns[base].duplicate()
				out.noun.g = "f" if fem else "m"
			elif not value(base) != 0 and forms.has(base) and not spelled.has(base):
				continue
			if value(base) != 0:
				out.val = value(base)
				if not out.has("noun"):
					out.pos = "a"
			out.base = base
			return out
	for end: Array in [["dores", "m"], ["doras", "f"], ["dor", "m"], ["dora", "f"]]:
		if n.ends_with(end[0]):
			var root := n.left(-str(end[0]).length())
			if forms.has(root + "r") or table.has(root + "r"):
				out.noun = {"w": raw.to_lower(), "cat": "pessoa", "cats": ["pessoa"], "g": end[1]}
				return out
	for end: String in ["mentos", "mento", "coes", "cao", "vel", "veis", "agem", "ista", "istas"]:
		if n.ends_with(end):
			var root := n.left(-end.length())
			var ok := false
			for tail: String in ["r", "er", "ar", "ir", "a", "o", ""]:
				ok = ok or table.has(root + tail) or table.has(root.trim_suffix("i") + "er") or nouns.has(root + tail)
			if ok:
				out.noun = {"w": raw.to_lower(), "cat": "coisa", "cats": ["pessoa"] if end.begins_with("ista") else [], "g": "f" if end in ["coes", "cao", "agem"] else "m"}
				if end in ["vel", "veis"]:
					out.pos = "a"
				return out
	return {}


static func _tag(n: String, raw: String, names: Dictionary, fixed := false) -> Dictionary:
	var t := {"raw": raw, "n": n, "pos": "?", "fixed": fixed}
	var low := raw.to_lower()
	if ACUTE.has(low):
		t.pos = "v"
		t.lean = "v"
		t.verb = forms.get(n, []).filter(func(a: Array) -> bool: return a[0] == ACUTE[low])
		return t
	if low == "nós":
		t.pos = "ps"
		return t
	if names.has(n):
		t.pos = "nome"
		t.id = names[n]
	elif data.funcao.has(n):
		t.pos = data.funcao[n]
	elif n.is_valid_int():
		t.pos = "num"
	else:
		if nouns.has(n):
			t.pos = "s"
			t.noun = nouns[n]
		if forms.has(n):
			t.verb = forms[n]
			if t.pos != "s":
				t.pos = "v"
		if value(n) != 0:
			t.val = value(n)
			if t.pos == "?":
				t.pos = "a"
	return t


static func value(n: String) -> int:
	for form: String in [n, n.trim_suffix("s"), n.trim_suffix("a") + "o", n.trim_suffix("as") + "o"]:
		if _good().has(form):
			return 1
		if _bad().has(form):
			return -1
	return 0


static var _g: Dictionary = {}
static var _b: Dictionary = {}
static func _good() -> Dictionary:
	if _g.is_empty():
		for w: String in str(data.valor.bom).split(" ", false):
			_g[strip(w)] = true
	return _g


static func _bad() -> Dictionary:
	if _b.is_empty():
		for w: String in str(data.valor.ruim).split(" ", false):
			_b[strip(w)] = true
	return _b


static func is_laugh(n: String) -> bool:
	if n.length() < 2:
		return false
	var kinds := {}
	for c in n:
		kinds[c] = true
	if kinds.size() > 3:
		return false
	for k: String in kinds:
		if not k in ["k", "h", "a", "e", "u", "s", "r", "i"]:
			return false
	return n.count("k") >= 2 or n.count("h") >= 2 or n in ["rs", "rsrs", "rsrsrs"] or (n.length() >= 5 and n.count("s") == 0 and n.count("a") > 1)


## Forma com acento da palavra, para repetir o que o jogador disse sem erro.
static func spell(t: Dictionary) -> String:
	var raw := str(t.raw)
	if t.pos == "nome":
		return raw[0].to_upper() + raw.substr(1).to_lower()
	var low := raw.to_lower()
	if t.get("made", false) or t.n == "e" and t.get("lean", "") != "v":
		return low
	if low != strip(raw) and not t.get("fixed", false) or data.funcao.has(low):
		return spelled.get(low, low) if data.funcao.has(low) else low
	if t.get("lean", "") == "v" and t.has("verb") and t.pos != "s":
		var a: Array = t.verb[0]
		return conj(a[0], a[1], a[2]) if not t.get("guess", false) else low
	return str(spelled.get(t.n, low))
