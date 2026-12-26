extends RefCounted
## Gramática das falas: frases com lacunas, alternativas e condições, lidas de data/reality/falas/.
##
## Notação de uma frase:
##   [cond cond x2] texto        condições (todas têm de valer) e peso
##   {b} {oc} {quando}           lacuna; com inicial maiúscula, o valor sai com maiúscula
##   {o/a}                       concordância com quem fala; {b:o/a} {c:o/a} {1:o/a} com outra pessoa
##   (um|dois|)                  alternativa sorteada
##   <lista>                     expande outra lista (recursivo)
## Condições: nome>.5 e nome<.5 (emoção, traço, voz, aff_c...), bandeiras (amigo, noite, c...), !negação, chave=valor.

const DIR := "res://data/reality/falas/"

class Phrase:
	var raw := ""
	var conds: Array = []        # [tipo, nome, valor, negada]
	var weight := 1.0
	var id := 0
	var vars: Dictionary = {}    # classe de voz -> operações

class Pool:
	var items: Array[Phrase] = []
	var cum := PackedFloat32Array()
	var total := 0.0

static var pools: Dictionary = {}
static var prime: Dictionary = {}
static var _loaded := false
static var _re: Dictionary = {}
static var missing := 0            # listas que não deram nada (o teste cobra zero)


static func rx(p: String) -> RegEx:
	if not _re.has(p):
		var r := RegEx.new()
		r.compile("(*UCP)" + p)
		_re[p] = r
	return _re[p]


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	for f: String in ["assuntos_familia_a_relacionamento", "assuntos_passado_a_pessoa", "assuntos_publico_a_tarefas", "convivio_e_conflito", "romance_fofoca_alianca",
			"voto_e_casa", "adulto", "formas", "memoria", "vocabulario", "confessionario", "redes_e_edicao", "apresentador", "apresentador_humor", "reacoes_curtas"]:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + f + ".json"))
		if not d is Dictionary:
			push_error("falas: JSON inválido " + f)
			continue
		for k: String in d:
			var pool: Pool = pools.get(k, Pool.new())
			for raw: String in d[k]:
				var ph := _head(raw)
				pool.total += ph.weight
				pool.items.append(ph)
				pool.cum.append(pool.total)
			pools[k] = pool
	prime = JSON.parse_string(FileAccess.get_file_as_string(DIR + "primeira_pessoa.json"))


static func _head(raw: String) -> Phrase:
	var p := Phrase.new()
	p.id = raw.hash()
	var t := raw
	if raw.begins_with("["):
		var e := raw.find("]")
		for c: String in raw.substr(1, e - 1).split(" ", false):
			var m := rx("^x(\\d+)$").search(c)
			if m != null:
				p.weight = float(m.get_string(1))
				continue
			var neg := c.begins_with("!")
			if neg:
				c = c.substr(1)
			var gt := c.find(">")
			var lt := c.find("<")
			var eq := c.find("=")
			if gt > 0:
				p.conds.append([0, c.left(gt), c.substr(gt + 1).to_float(), neg])
			elif lt > 0:
				p.conds.append([1, c.left(lt), c.substr(lt + 1).to_float(), neg])
			elif eq > 0:
				p.conds.append([2, c.left(eq), c.substr(eq + 1), neg])
			else:
				p.conds.append([3, c, 0.0, neg])
		if p.weight == 1.0:
			p.weight = 1.0 + 0.7 * mini(2, p.conds.size())
		t = raw.substr(e + 1).strip_edges()
	# lacunas viram exigência: sem o valor, a frase não entra
	for m: RegExMatch in rx("\\{([^{}/]+)\\}").search_all(t):
		p.conds.append([4, m.get_string(1), 0.0, false])
	for m: RegExMatch in rx("\\{(b|c|1|2):").search_all(t):
		p.conds.append([3, m.get_string(1), 0.0, false])
	var low := t.to_lower()
	for w: Array in [["mãe", "mae"], ["meu pai", "pai"], ["meu irmão", "irmao"], ["meu filho", "filho"]]:
		if low.contains(w[0]):
			p.conds.append([3, w[1], 0.0, false])
	p.raw = t
	return p


# ------------------------------------------------------------------ escolha

static func pick(key: String, s: RefCounted, used: Dictionary, rng: RandomNumberGenerator) -> Phrase:
	var pool: Pool = pools.get(key)
	if pool == null or pool.items.is_empty():
		return null
	var n := pool.items.size()
	var best: Phrase = null
	var bv := INF
	var found := 0
	for k in 22:
		var i := pool.cum.bsearch(rng.randf() * pool.total)
		var p: Phrase = pool.items[mini(i, n - 1)]
		var u: float = used.get(p.id, 0.0)
		if u >= bv or not s.ok(p):
			continue
		bv = u
		best = p
		found += 1
		if u == 0.0 or found >= 4:
			break
	if best == null:
		var off := rng.randi() % n
		for k in n:
			var p: Phrase = pool.items[(k + off) % n]
			var u: float = used.get(p.id, 0.0)
			if u < bv and s.ok(p):
				bv = u
				best = p
	return best


static func render(p: Phrase, s: RefCounted, used: Dictionary, rng: RandomNumberGenerator, depth := 0) -> String:
	var vc: int = s.voice
	if not p.vars.has(vc):
		p.vars[vc] = _compile(_voiced(p.raw, vc))
	return _run(p.vars[vc], s, used, rng, depth)


static func _run(ops: Array, s: RefCounted, used: Dictionary, rng: RandomNumberGenerator, depth: int) -> String:
	var out := ""
	for op: Variant in ops:
		if op is String:
			out += op
			continue
		match int(op[0]):
			0: out += op[2] if s.masc(op[1]) else op[3]
			1: out += s.slot(op[1])
			2:
				if depth < 5:
					var q := pick(op[1], s, used, rng)
					if q != null:
						out += render(q, s, used, rng, depth + 1)
					else:
						missing += 1
			3: out += _run(op[1][rng.randi() % op[1].size()], s, used, rng, depth)
	return out


static func _compile(t: String) -> Array:
	var ops: Array = []
	var lit := ""
	var i := 0
	while i < t.length():
		var ch := t[i]
		if ch == "{":
			var e := t.find("}", i)
			var tok := t.substr(i + 1, e - i - 1)
			if lit != "":
				ops.append(lit)
				lit = ""
			if "/" in tok:
				var who := "a"
				var c := tok.find(":")
				if c == 1:
					who = tok[0]
					tok = tok.substr(2)
				ops.append([0, who, tok.get_slice("/", 0), tok.get_slice("/", 1)])
			else:
				ops.append([1, tok])
			i = e + 1
		elif ch == "<" and t.find(">", i) > 0:
			var e := t.find(">", i)
			if lit != "":
				ops.append(lit)
				lit = ""
			ops.append([2, t.substr(i + 1, e - i - 1)])
			i = e + 1
		elif ch == "(":
			var e := t.find(")", i)
			var body := t.substr(i + 1, e - i - 1)
			if "|" in body:
				if lit != "":
					ops.append(lit)
					lit = ""
				var alts: Array = []
				for a: String in body.split("|"):
					alts.append(_compile(a))
				ops.append([3, alts])
			else:
				lit += t.substr(i, e - i + 1)
			i = e + 1
		else:
			lit += ch
			i += 1
	if lit != "":
		ops.append(lit)
	return ops


# ------------------------------------------------------------------ voz: você, tu, cê e formalidade

static func _voiced(t: String, vc: int) -> String:
	## vc: unidade = pronome (0 você, 1 tu, 2 cê); dezena = formal.
	var L := "(?![a-zçáéíóúâêôãõ])"
	var P := "(?<![a-zçáéíóúâêôãõA-Z{:])"
	if vc % 10 == 1 and (t.contains("ocê") or t.contains("seu") or t.contains("sua") or t.contains("Seu") or t.contains("Sua")):
		t = rx("(?i)" + P + "com você" + L).sub(t, "contigo", true)
		t = rx(P + "(pra|de|em|por|sem|para) você" + L + "(?! (não |nunca |já |se |me |te )?[a-zç]+[aeiô]r" + L + ")(?! (não|nunca|já|que) )").sub(t, "$1 ti", true)
		t = rx(P + "você" + L).sub(t, "tu", true)
		t = rx(P + "Você" + L).sub(t, "Tu", true)
		if not rx("(?i)(cada um|todo mundo|ninguém|quem )").search(t) and not t.contains("(") or t.contains("{b}"):
			for w: Array in [["seus", "teus"], ["suas", "tuas"], ["seu", "teu"], ["sua", "tua"], ["Seu", "Teu"], ["Sua", "Tua"], ["Seus", "Teus"], ["Suas", "Tuas"]]:
				if t.contains(w[0]):
					t = rx(P + w[0] + L).sub(t, w[1], true)
	elif vc % 10 == 2 and t.contains("ocê"):
		t = rx("^Você (?=[a-zç{])").sub(t, "Cê ")
		t = rx("([.!?] )Você (?=[a-zç])").sub(t, "$1Cê ", true)
		t = rx(P + "(que|se|quando|onde|como|porque|e) você (?=[a-zç])").sub(t, "$1 cê ", true)
	if vc >= 10:
		for w: Array in [["tô", "estou"], ["tá", "está"], ["tava", "estava"], ["tavam", "estavam"], ["Tô", "Estou"], ["Tá", "Está"], ["Tava", "Estava"], ["vamo", "vamos"], ["Vamo", "Vamos"],
				["pra", "para"], ["Pra", "Para"], ["pro", "para o"], ["pros", "para os"], ["pera", "espera"], ["Pera", "Espera"], ["peraí", "espere aí"], ["Peraí", "Espere aí"], ["Tamo", "Estamos"], ["Bora", "Vamos"], ["bora", "vamos"]]:
			if t.contains(w[0]):
				t = rx(P + w[0] + L).sub(t, w[1], true)
		t = rx(P + "tão ([a-zç]+ndo)" + L).sub(t, "estão $1", true)
		t = rx(P + "Tão ([a-zç]+ndo)" + L).sub(t, "Estão $1", true)
	return t


# ------------------------------------------------------------------ acabamento

const UP := "abcdefghijklmnopqrstuvwxyzáàâãéêíóôõúç"

static func cap(t: String) -> String:
	if t == "":
		return t
	return t[0].to_upper() + t.substr(1)


static func uncap(t: String) -> String:
	if t.length() < 2 or t[1] != t[1].to_lower() or t[0] == t[0].to_lower():
		return t
	return t[0].to_lower() + t.substr(1)


static func finish(t: String, capital := true) -> String:
	t = t.strip_edges()
	while t.contains("  "):
		t = t.replace("  ", " ")
	if t.contains(" ,"):
		t = t.replace(" ,", ",")
	if t.contains(" ."):
		t = t.replace(" . ", ". ").replace(" .", ".")
	if t.contains(".."):
		t = t.replace("....", "...").replace("?..", "?").replace("!..", "!")
		if t.ends_with("..") and not t.ends_with("..."):
			t = t.left(-1)
	if not capital:
		return t
	if t.begins_with("\"") or t.begins_with("("):
		t = t.left(1) + (cap(t.substr(1)) if t[0] == "\"" else t.substr(1))
	else:
		t = cap(t)
	for m: String in [". ", "! ", "? "]:
		var i := t.find(m)
		while i >= 0:
			if i + 2 < t.length() and (i == 0 or t[i - 1] != ".") and UP.contains(t[i + 2]):
				t = t.left(i + 2) + t[i + 2].to_upper() + t.substr(i + 3)
			i = t.find(m, i + 2)
	return t


static func first_person(x: String) -> String:
	## As fichas são escritas em terceira pessoa ("largou a faculdade"); na boca da pessoa vira primeira.
	var t := x
	for r: Array in prime["frases"]:
		t = t.replace(r[0], r[1])
	var vb: Dictionary = prime["verbos"]
	var words := t.split(" ")
	var head := true
	for i in words.size():
		var w := words[i]
		var bare := w.trim_suffix(",")
		if head:
			var n := bare
			if vb.has(bare):
				n = vb[bare]
			elif bare.length() > 3 and bare.ends_with("gou"):
				n = bare.left(-2) + "uei"
			elif bare.length() > 3 and bare.ends_with("cou"):
				n = bare.left(-3) + "quei"
			elif bare.length() > 3 and bare.ends_with("ou"):
				n = bare.left(-2) + "ei"
			elif bare.length() > 3 and (bare.ends_with("eu") or bare.ends_with("iu")) and bare != "meu":
				n = bare.left(-2) + "i"
			words[i] = n + ("," if w.ends_with(",") else "")
		head = bare in ["e", "mas", "não", "já", "nunca", "se", "me", "quase"] or w.ends_with(",")
	return " ".join(words)
