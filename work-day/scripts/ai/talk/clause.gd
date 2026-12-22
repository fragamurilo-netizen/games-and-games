class_name Clause
extends RefCounted
## Quadro de sentido de cada oração do jogador. `read(texto, nomes)` separa a mensagem em orações e
## devolve, para cada uma, um dicionário com: act (pergunta, sim_nao, ordem, convite, oferta,
## relato, opiniao, desejo, saudacao, despedida, obrigado, desculpa, riso, sim, nao, interjeicao,
## sem_sentido), qu, subj (eu, voce, nos, vcs, ele, eles, nome, coisa, isso), verb, cls, tense, neg,
## modal, obj (texto), core (núcleo do objeto), cats, adj, val (-1..1), ids, money, num, hour, when.

const FEELING := ["estar", "ficar", "sentir", "andar", "continuar"]
const MODAL := {"querer": "querer", "poder": "poder", "precisar": "precisar", "dever": "dever", "conseguir": "conseguir", "tentar": "tentar",
	"parar": "parar", "comecar": "comecar", "voltar": "voltar", "gostar": "gostar", "adorar": "gostar", "odiar": "odiar", "detestar": "odiar",
	"acabar": "acabar", "saber": "saber", "pretender": "querer", "planejar": "querer", "preferir": "preferir", "deixar": "deixar", "mandar": "mandar", "pensar": "pensar", "continuar": "continuar", "merecer": "merecer", "costumar": "costumar"}
const WEEK := ["segunda", "terca", "quarta", "quinta", "sexta", "sabado", "domingo"]
const UNITS := {"um": 1, "uma": 1, "dois": 2, "duas": 2, "tres": 3, "quatro": 4, "cinco": 5, "seis": 6, "sete": 7, "oito": 8, "nove": 9, "dez": 10,
	"onze": 11, "doze": 12, "treze": 13, "quatorze": 14, "catorze": 14, "quinze": 15, "dezesseis": 16, "dezessete": 17, "dezoito": 18, "dezenove": 19,
	"vinte": 20, "trinta": 30, "quarenta": 40, "cinquenta": 50, "sessenta": 60, "setenta": 70, "oitenta": 80, "noventa": 90, "cem": 100, "cento": 100,
	"duzentos": 200, "trezentos": 300, "quatrocentos": 400, "quinhentos": 500, "seiscentos": 600, "setecentos": 700, "oitocentos": 800, "novecentos": 900}
## Palavrão solto no meio da frase é só ênfase: não vira nome nem verbo.
const SWEARS := ["caralho", "porra", "cacete", "krl", "pqp", "carai", "crl", "poha", "karai", "merda", "bosta", "caceta", "puts"]
const TITLES := ["doutor", "doutora", "dona", "seu", "dr", "dra", "sr", "sra", "senhor", "senhora"]
const HELLO := ["oi", "ola", "opa", "e ai", "eai", "bom dia", "boa tarde", "boa noite", "salve", "fala ai", "coe", "hey", "alo", "oie", "oii"]
const BYE := ["tchau", "ate mais", "ate logo", "ate amanha", "falou", "fui", "adeus", "ate ja", "ate depois", "bom descanso", "ate segunda", "boa sorte", "ate"]
const THANKS := ["obrigado", "obrigada", "valeu", "agradeco", "brigadao", "obrigadao", "muito obrigado", "grato", "grata", "tmj", "tamo junto"]
const SORRY := ["desculpa", "desculpe", "perdao", "foi mal", "me perdoa", "sinto muito", "me desculpa", "mil desculpas", "mal ai", "peco desculpas", "peco desculpa", "me desculpe", "me perdoe"]
const YES := ["sim", "claro", "com certeza", "certeza", "isso", "exato", "exatamente", "pode ser", "aham", "uhum", "ok", "okay", "beleza", "ta", "fechado", "combinado", "positivo", "bora", "topo", "aceito", "quero", "pode", "sem duvida", "verdade", "ta bom", "ta certo", "certo", "concordo", "de acordo", "obvio", "logico", "demorou", "partiu", "show", "ta ok", "um pouco", "mais ou menos", "acho que sim", "tambem", "eu tambem", "muito", "bastante", "sempre", "as vezes", "ja", "e sim", "eh sim", "faz sentido", "esta bom", "esta", "esta certo", "quero sim", "gosto", "gosto sim", "adoro"]
const NO := ["nao", "de jeito nenhum", "negativo", "nunca", "jamais", "nem pensar", "nem ferrando", "nem a pau", "discordo", "nao concordo", "nada", "claro que nao", "acho que nao", "nao quero", "hoje nao", "agora nao", "nao mesmo", "nem um pouco", "deixa", "deixa pra la", "nao gosto", "nao posso", "ainda nao", "nenhum", "nenhuma", "nao tenho", "nem", "deixa para la", "que nada", "para nada"]


# ------------------------------------------------------------------ mensagem -> orações

static func read(text: String, names: Dictionary = {}) -> Array:
	Language.boot()
	var toks := _merge(Language.tokens(Language.idioms(text), names))
	var out: Array = []
	var cur: Array = []
	var pieces: Array = []       # [tokens, pontuação final]
	for t: Dictionary in toks:
		if t.pos == "." and t.raw in [".", "!", "?", ";", "\n", "…"]:
			if not cur.is_empty():
				pieces.append([cur, t.raw])
			elif not pieces.is_empty() and t.raw == "?":
				pieces[-1][1] = "?"
			cur = []
		else:
			cur.append(t)
	if not cur.is_empty():
		pieces.append([cur, ""])
	for p: Array in pieces:
		var parts := _split(p[0])
		for i in parts.size():
			var mark: String = p[1] if i == parts.size() - 1 else ("?" if p[1] == "?" and parts.size() == 1 else ",")
			var f := frame(parts[i], mark)
			if not f.is_empty():
				out.append(f)
	return out


## Junta locuções ("a gente", "por que", "fim de semana", "dor de cabeça") num token só.
static func _merge(toks: Array) -> Array:
	var out: Array = []
	var i := 0
	while i < toks.size():
		var t: Dictionary = toks[i]
		var n := str(t.n)
		var next := str(toks[i + 1].n) if i + 1 < toks.size() else ""
		var third := str(toks[i + 2].n) if i + 2 < toks.size() else ""
		var joined := {}
		if n in TITLES and i + 1 < toks.size() and toks[i + 1].has("id"):
			i += 1      # "Dr. Otávio" e "seu Sérgio" são a pessoa
			continue
		if n == "a" and next == "gente":
			joined = {"n": "a gente", "pos": "ps", "len": 2}
		elif n == "por" and next == "que":
			joined = {"n": "por que", "pos": "qu", "len": 2}
		elif n == "o" and next == "que":
			joined = {"n": "o que", "pos": "qu", "len": 2}
		elif n == "puta" and (next == "merda" or next == "que" and third == "pariu" or next == "vida"):
			joined = {"n": "puta que pariu" if next == "que" else "puta " + next, "pos": "int", "len": 3 if next == "que" else 2, "swear": true}
		elif n in SWEARS and (i == 0 or not toks[i - 1].pos in ["det", "poss", "prep"] and not str(toks[i - 1].n) in ["e", "que", "um", "uma", "muito", "o", "a"]) and not next in ["de", "do", "da"]:
			joined = {"n": n, "pos": "int", "len": 1, "raw": t.raw, "swear": true}
		elif n == "voces" or (n == "voce" and next == "e" and third == "eu"):
			joined = {"n": "voces", "pos": "ps", "len": 1}
		elif t.pos != ".":
			for size in [4, 3, 2]:
				if i + size > toks.size():
					continue
				var parts := PackedStringArray()
				var raws := PackedStringArray()
				for j in size:
					parts.append(str(toks[i + j].n))
					raws.append(str(toks[i + j].raw))
				var key := " ".join(parts)
				if Language.nouns.has(key):
					joined = {"n": key, "pos": "s", "noun": Language.nouns[key], "len": size, "raw": " ".join(raws)}
					break
		if joined.is_empty():
			out.append(t)
			i += 1
		else:
			if not joined.has("raw"):
				joined.raw = joined.n
			out.append(joined)
			i += int(joined.len)
	return out


static func _has_verb(toks: Array) -> bool:
	for t: Dictionary in toks:
		if t.has("verb") and (t.pos == "v" or t.get("lean", "") == "v"):
			return true
	return false


static func _split(toks: Array) -> Array:
	_lean(toks)
	var out: Array = []
	var cur: Array = []
	for i in toks.size():
		var t: Dictionary = toks[i]
		var cut := false
		var skip := false
		if t.raw == ",":
			skip = true
			var left := _flat(cur)
			cut = _has_verb(cur) and _has_verb(toks.slice(i + 1)) or left in HELLO or left in YES or left in NO or left in SORRY or left in THANKS or (cur.size() <= 2 and _is_int(cur))
			if cut and not cur.is_empty() and str(cur[0].n) in ["se", "quando", "enquanto"]:
				cut = false
		elif t.pos == "conj" and i > 0 and i + 1 < toks.size() and _has_verb(cur):
			var after: Array = toks.slice(i + 1)
			var n1: Dictionary = toks[i + 1]
			if t.n in ["mas", "porem", "contudo", "pois", "entao"] and _has_verb(after):
				cut = true
			elif t.n == "porque" and _has_verb(after):
				cut = true
			elif t.n in ["e", "ou"] and _has_verb(after) and (n1.pos in ["ps", "po", "nome", "qu"] or n1.get("lean", "") == "v" or n1.pos == "v" or n1.n == "nao" or n1.pos in ["det", "poss"] and _verb_soon(after)):
				cut = not (str(cur[0].n) in ["se", "quando"])
			skip = cut
		if cut:
			if not cur.is_empty():
				out.append(cur)
			cur = []
			if skip:
				if t.n in ["mas", "porque", "pois"]:
					cur.append(t)
				continue
		if skip and not cut:
			continue
		cur.append(t)
	if not cur.is_empty():
		out.append(cur)
	return out


static func _verb_soon(toks: Array) -> bool:
	for i in mini(4, toks.size()):
		if toks[i].pos == "v" or toks[i].get("lean", "") == "v":
			return true
	return false


static func _is_int(toks: Array) -> bool:
	if toks.size() == 1 and toks[0].n in ["nossa", "gente", "senhor", "jesus", "deus", "credo", "socorro", "misericordia"]:
		return true
	return not toks.is_empty() and toks.all(func(t: Dictionary) -> bool: return t.pos in ["int", "riso", "nome"])


static func _flat(toks: Array) -> String:
	var p := PackedStringArray()
	for t: Dictionary in toks:
		if t.pos != ".":
			p.append(str(t.n))
	return " ".join(p)


## Palavras que podem ser nome ou verbo ("jogo", "fala", "para") ganham `lean` pelo contexto.
static func _lean(toks: Array) -> void:
	for i in toks.size():
		var t: Dictionary = toks[i]
		if t.has("lean") or not (Language.forms.has(t.n) or t.has("verb") or t.n == "e"):
			continue
		var prev: Dictionary = toks[i - 1] if i > 0 else {}
		var next: Dictionary = toks[i + 1] if i + 1 < toks.size() else {}
		if t.n in ["e", "esta", "da", "ha", "nos", "como"]:
			_plain(t, prev, next)
			continue
		var pp := str(prev.get("pos", ""))
		var np := str(next.get("pos", ""))
		if t.n == "para":
			t.verb = Language.forms.para
			t.lean = "v" if (i == 0 and (next.is_empty() or next.n in ["de", "com", "ai", "agora", "ja", ",", "tudo"])) else "prep"
			if t.lean == "v":
				t.pos = "v"
			continue
		if t.n in ["como", "sobre", "ate", "era", "foram", "se", "so", "mas", "a", "pela", "pelo", "nos", "este", "esse", "mais", "entre", "logo", "cedo", "tarde", "caso", "falha", "segundo", "mesmo", "muda"] and t.pos != "s" and t.n != "era" and t.n != "foram":
			continue
		if t.pos == "s":
			t.verb = Language.forms[t.n]
			var asv: bool = pp in ["ps", "po"] or prev.get("n", "") in ["nao", "ja", "sempre", "nunca", "tambem", "so", "que", "nome"] or pp == "nome"
			var first: bool = prev.is_empty() or pp in [".", "int", "conj"] or prev.get("n", "") in ["entao", "agora", "favor"]
			if first and not asv:
				var ana: Array = t.verb[0]
				if np in ["det", "po", "poss", "nome", "adv", "prep", "qu"] and not next.get("n", "") in ["de", "do", "da", "dos", "das"]:
					asv = true
				elif next.is_empty() and ana[1] in ["pres"] and ana[2] == "3s" and not t.n in ["casa", "conta", "festa", "comida", "bebida", "janta", "loja", "pasta"]:
					asv = true
				elif np == "s" and ana[2] == "1s" and next.get("val", 0) == 0:
					asv = true
			t.lean = "v" if asv and pp not in ["det", "poss", "prep"] else "s"
		elif t.pos == "v":
			if pp in ["det", "poss"] and not t.verb[0][1] in ["part", "inf"] and prev.get("n", "") not in ["o", "a", "isso", "tudo", "isto", "aquilo", "todos", "todas", "os", "as", "seu"]:
				t.lean = "s"
			elif prev.get("n", "") in ["o", "um", "meu", "seu", "do", "no"] and t.verb[0][1] == "pres" and t.verb[0][2] in ["1s", "3s"] and not np in ["po"]:
				t.lean = "s"
			else:
				t.lean = "v"


## Homógrafos digitados sem acento: "vc e chato", "ele esta bravo", "da pra ver", "ha dois dias".
static func _plain(t: Dictionary, prev: Dictionary, next: Dictionary) -> void:
	var pn := str(prev.get("n", ""))
	var pp := str(prev.get("pos", ""))
	var nn := str(next.get("n", ""))
	var np := str(next.get("pos", ""))
	var verb := ""
	match t.n:
		"e":
			var quality: bool = next.has("val") or nn in ["um", "uma", "muito", "tao", "mais", "meio", "bem", "bastante", "demais", "o", "a", "meu", "minha", "de", "do", "da", "que"]
			if pp == "ps" and nn != "" and not np in ["ps", "nome"] or pn in ["isso", "isto", "aquilo", "nao", "que", "quem", "qual"] and nn != "eu" and nn != "voce" or pp in ["s", "nome"] and next.has("val"):
				verb = "ser" if quality or pp == "ps" or pn in ["isso", "isto", "nao", "qual", "quem"] else ""
		"esta":
			if pp in ["ps", "nome", "s"] or pn in ["nao", "ja", "que", "isso", "como", "ainda", "tudo", "onde", "quem", "nunca", "sempre"] or prev.is_empty() and (next.has("val") or np in ["v", "prep"] or nn in ["tudo", "tao", "muito"]):
				verb = "estar"
		"da":
			if pp == "ps" or nn in ["para", "um", "uma", "tempo"] and (prev.is_empty() or pn in ["nao", "que", "ja", "so"]):
				verb = "dar"
		"ha":
			if np in ["num", "det", "adv"] or nn in ["dois", "tres", "muito"]:
				verb = "haver"
		"como":
			if pn == "eu" and np != "ps":
				verb = "comer"
		"nos":
			if next.has("verb") and next.verb.any(func(a: Array) -> bool: return a[2] == "1p"):
				t.pos = "ps"
			else:
				t.pos = "po" if np == "v" else "prep"
			t.lean = "n"
			return
	t.lean = "n"
	if verb != "":
		t.pos = "v"
		t.lean = "v"
		t.verb = Language.forms.get(t.n, []).filter(func(a: Array) -> bool: return a[0] == verb)
		if t.verb.is_empty():
			t.verb = [[verb, "pres", "3s"]]


# ------------------------------------------------------------------ oração -> quadro

static func frame(toks: Array, mark := "") -> Dictionary:
	var f := {"act": "", "qu": "", "subj": "", "verb": "", "cls": "", "tense": "", "neg": false, "modal": "", "obj": [], "core": "", "cats": [],
		"adj": [], "val": 0, "ids": [], "money": 0.0, "num": -1.0, "hour": -1.0, "when": "", "mark": mark, "toks": toks, "sub": {}, "person": "",
		"link": "", "names": [], "wish": false, "hyp": false, "int": []}
	while not toks.is_empty() and toks[0].n in ["mas", "e", "porque", "pois", "entao", "ai", "tipo", "olha", "bom", "assim", "ah", "ne", ","] and toks.size() > 1 and not (toks[0].n == "e" and toks[1].n in ["ai", "voce", "ele", "ela", "o", "a", "se", "os", "agora", "depois", "dai", "eu", "nos", "sobre"]) and not (toks[0].n == "bom" and toks[1].n in ["dia", "descanso", "trabalho", "almoco"]) and not (toks[0].n == "ai" and toks[1].n in ["que"]):
		if f.link == "":
			f.link = toks[0].n
		toks = toks.slice(1)
	if toks.size() > 2 and toks[0].n == "sera" and toks[1].n == "que":
		toks = toks.slice(2)
		mark = "?"
		f.mark = "?"
		f.doubt = true
	while toks.size() > 1 and toks[-1].n in ["ne", "certo", "viu", "sabe", "hein", "entendeu", "sacou", "ta", "ok"] and mark in ["?", ""] and _has_verb(toks.slice(0, -1)):
		toks = toks.slice(0, -1)
		f.tag = true
		f.mark = ""
	f.toks = toks
	f.norm = _flat(toks)
	f.raw = " ".join(PackedStringArray(toks.map(func(t: Dictionary) -> String: return str(t.raw))))
	if f.norm == "":
		return {}
	_scan(f, toks)
	_verb(f, toks)
	_object(f)
	_act(f)
	return f


static func _scan(f: Dictionary, toks: Array) -> void:
	var words := 0
	var strange := 0
	for i in toks.size():
		var t: Dictionary = toks[i]
		var n := str(t.n)
		var next := str(toks[i + 1].n) if i + 1 < toks.size() else ""
		if t.pos != ".":
			words += 1
			if t.pos == "?":
				strange += 1
		if t.has("id") and not t.id in f.ids:
			f.ids.append(t.id)
			f.names.append(Language.spell(t))
		if t.pos == "int":
			f.int.append(n)
		if n in ["nao", "nunca", "jamais", "nem", "ninguem"]:
			f.neg = true
		if t.has("val") and t.get("lean", "") != "v":
			f.adj.append(t)
		if n in ["hoje", "ontem", "amanha", "agora", "anteontem"]:
			f.when = n
		elif n in WEEK or n.trim_suffix(" feira") in WEEK:
			f.when = n
		elif n in ["semana", "mes", "ano"] and next in ["que", "passada", "passado"]:
			f.when = n + (" que vem" if next == "que" else " passada")
		if t.pos == "num":
			var num := _number(t)
			if next in ["mil", "k"]:
				num *= 1000.0
			var after := next if next != "mil" else (str(toks[i + 2].n) if i + 2 < toks.size() else "")
			if t.get("real", false) or after in ["reais", "real", "conto", "contos", "pila", "pilas", "dinheiros", "pratas", "mangos"]:
				f.money = num
			elif "h" in n or ":" in n or after in ["horas", "hora"] or (i > 0 and str(toks[i - 1].n) in ["as", "ate"] and num <= 24):
				f.hour = num
			if f.num < 0:
				f.num = num
		elif UNITS.has(n) and not (n in ["um", "uma"] and not next in ["real", "mil"]):
			var v := float(UNITS[n])
			var j := i + 1
			while j < toks.size() and (toks[j].n == "e" or UNITS.has(toks[j].n)):
				v += float(UNITS.get(toks[j].n, 0))
				j += 1
			var unit := str(toks[j].n) if j < toks.size() else ""
			if unit == "mil":
				v *= 1000.0
				unit = str(toks[j + 1].n) if j + 1 < toks.size() else ""
			if f.num < 0:
				f.num = v
				if unit in ["reais", "real", "conto", "contos", "pila"]:
					f.money = v
				elif unit in ["horas", "hora"] or (i > 0 and str(toks[i - 1].n) in ["as"]):
					f.hour = v
		elif n == "mil" and f.num < 0:
			f.num = 1000.0
			if next in ["reais", "contos", "conto"]:
				f.money = 1000.0
	for t: Dictionary in f.adj:
		f.val += int(t.val)
	f.val = clampi(f.val, -1, 1) if not f.adj.is_empty() else 0
	if f.val != 0 and _neg_adj(toks):
		f.val = -f.val
	f.strange = float(strange) / maxf(1.0, words)
	f.words = words


static func _neg_adj(toks: Array) -> bool:
	# "não é ruim", "não tá legal", "nada bom"
	var seen := false
	for t: Dictionary in toks:
		if t.n in ["nao", "nada", "nunca", "nem", "pouco"]:
			seen = true
		elif t.has("val"):
			return seen
	return false


static func _number(t: Dictionary) -> float:
	var n := str(t.n)
	if "h" in n or ":" in n:
		var p := n.replace("h", ":").split(":", false)
		return float(p[0]) + (float(p[1]) / 60.0 if p.size() > 1 else 0.0)
	if "," in n:
		n = n.replace(".", "").replace(",", ".")
	elif n.count(".") >= 1 and n.get_slice(".", n.count(".")).length() == 3:
		n = n.replace(".", "")
	return float(n) * (1000.0 if t.get("mil", false) else 1.0)


static func _best(list: Array, prefer: Array) -> Array:
	for p: String in prefer:
		for a: Array in list:
			if a[2] == p:
				return a
	return list[0]


static func _verb(f: Dictionary, toks: Array) -> void:
	# Sujeito: pronome, nome ou expressão antes do primeiro verbo.
	var vi := -1
	for i in toks.size():
		if toks[i].get("lean", "") == "v" and toks[i].has("verb"):
			vi = i
			break
	var before: Array = toks.slice(0, vi) if vi >= 0 else toks
	for i in before.size():
		var t: Dictionary = before[i]
		if t.pos == "qu" and f.qu == "":
			f.qu = "que" if t.n == "o que" else t.n
		elif t.n == "que" and i == 0:
			f.qu = "que"
		if t.pos == "ps":
			f.subj = {"eu": "eu", "voce": "voce", "ele": "ele", "ela": "ele", "nos": "nos", "a gente": "nos", "eles": "eles", "elas": "eles", "voces": "vcs"}.get(t.n, "")
	if f.qu == "":
		for i in toks.size():
			if toks[i].pos == "qu" and (i == 0 or toks[i - 1].pos in ["prep", ".", "conj", "int", "v"] or f.mark == "?"):
				f.qu = "que" if toks[i].n == "o que" else toks[i].n
				break
	if vi < 0:
		if f.subj == "" and not f.ids.is_empty():
			f.subj = "nome"
		f.rest = 0
		return
	if f.subj == "":
		var np := before.filter(func(t: Dictionary) -> bool: return t.pos in ["s", "nome"] or t.n in ["isso", "aquilo", "isto", "tudo", "nada", "ninguem", "alguem", "todos", "todo mundo"] or (t.pos == "?" and t.get("lean", "") != "v"))
		# "o preço do café subiu": o núcleo é o primeiro; "bom dia Thiago traz" não tem sujeito.
		if not np.is_empty() and f.qu == "":
			var head: Dictionary = np[0]
			f.subj = "nome" if head.pos == "nome" else ("isso" if head.n in ["isso", "aquilo", "isto", "tudo"] else "coisa")
			f.head = head
			f.subj_toks = before
	var person := {"eu": "1s", "voce": "3s", "ele": "3s", "nome": "3s", "coisa": "3s", "isso": "3s", "nos": "1p", "eles": "3p", "vcs": "3p"}.get(f.subj, "") as String
	var prefer: Array = [person] if person != "" else ["1s", "3s"]
	if f.subj == "nos":
		prefer.append("3s")
	var a := _best(toks[vi].verb, prefer)
	# "foi": ir ou ser; "vi": ver/vir; decidimos pelo que vem depois.
	if toks[vi].n in ["fui", "foi", "foram", "fomos"]:
		var nx: Dictionary = toks[vi + 1] if vi + 1 < toks.size() else {}
		a = a.duplicate()
		var go: bool = nx.get("n", "") in ["para", "ao", "a", "em", "no", "na", "la", "embora", "pro", "comigo", "com", "sozinho", "ontem"] or f.qu in ["onde", "aonde"] or nx.get("pos", "") == "v" and nx.get("verb", [["", "", ""]])[0][1] == "inf"
		a[0] = "ir" if go else "ser"
	f.verb = a[0]
	f.tense = a[1]
	f.person = a[2]
	f.vi = vi
	var i := vi + 1
	# Locuções: vai fazer, tá fazendo, quer fazer, tem que fazer, acabou de fazer.
	while i < toks.size():
		var t: Dictionary = toks[i]
		if t.pos in ["adv", "po"] and i + 1 < toks.size() and (toks[i + 1].get("lean", "") == "v" or toks[i + 1].n in ["que", "de"]) and not t.n in ["bem", "mal"]:
			i += 1
			continue
		if (t.n in ["que", "de", "a", "para"] or t.n == "em" and f.verb == "pensar") and i + 1 < toks.size() and toks[i + 1].get("lean", "") == "v" and toks[i + 1].verb.any(func(x: Array) -> bool: return x[1] == "inf"):
			if f.verb in ["ter", "haver"] and t.n in ["que", "de"]:
				f.modal = "ter_que"
			elif MODAL.has(f.verb):
				f.modal = MODAL[f.verb]
			else:
				break
			i += 1
			_take(f, toks[i], "inf")
			i += 1
			continue
		if t.get("lean", "") == "v":
			var kinds: Array = t.verb.map(func(x: Array) -> String: return x[1])
			if "inf" in kinds and (f.verb == "ir" or MODAL.has(f.verb)):
				if f.verb == "ir":
					f.tense = "fut" if f.tense == "pres" else ("cond" if f.tense == "impf" else f.tense)
				else:
					f.modal = MODAL[f.verb]
				_take(f, t, "inf")
				i += 1
				continue
			if "ger" in kinds and f.verb in ["estar", "ficar", "andar", "continuar", "viver", "ir"]:
				f.prog = true
				_take(f, t, "ger")
				i += 1
				continue
			if "part" in kinds and f.verb in ["ter", "haver", "ser", "estar"] and not t.has("val"):
				if f.verb in ["ter", "haver"]:
					f.tense = "pret"
				f.passive = f.verb == "ser"
				_take(f, t, "part")
				i += 1
				continue
		break
	f.rest = i
	if f.subj == "":
		f.subj = {"1s": "eu", "1p": "nos", "3p": "eles", "2s": "voce"}.get(f.person, "")
	# "já viajou pra fora?", "sabe nadar?": pergunta sem sujeito é para quem ouve.
	if f.subj == "" and f.mark == "?" and f.person == "3s" and not f.verb in ["ser", "ter", "haver", "chover", "dar", "fazer", "custar", "existir", "acontecer", "parecer", "valer", "doer", "faltar", "importar"]:
		f.subj = "voce"
		f.implied = true
	f.cls = Language.verb_class.get(f.verb, "")
	# "acho que o Thiago é chato": a opinião mora na oração de dentro.
	if i < toks.size() and toks[i].n == "que" and f.verb in ["achar", "pensar", "acreditar", "dizer", "falar", "saber", "ouvir", "querer", "esperar", "jurar", "prometer", "sentir", "descobrir", "ver", "parecer", "contar", "imaginar", "perceber", "avisar", "precisar", "lembrar", "odiar", "gostar", "adorar"]:
		var inner := toks.slice(i + 1)
		if _has_verb(inner):
			f.sub = frame(inner, "")
			f.rest = toks.size()


static func _take(f: Dictionary, t: Dictionary, kind: String) -> void:
	for a: Array in t.verb:
		if a[1] == kind:
			f.verb = a[0]
			f.vform = kind
			return


## Objeto: o que vem depois do verbo (ou a frase toda, sem verbo).
static func _object(f: Dictionary) -> void:
	var toks: Array = f.toks
	var obj: Array = toks.slice(int(f.rest))
	while not obj.is_empty() and (obj[0].pos in ["po"] or obj[0].n in ["ne", "ai", "la", ","] and obj.size() > 1):
		if obj[0].n in ["me", "comigo", "mim"]:
			f.to_me = true
		elif obj[0].n in ["te", "contigo"]:
			f.to_you = true
		obj = obj.slice(1)
	for t: Dictionary in toks.slice(0, int(f.rest)):
		if t.n == "me":
			f.to_me = true
		elif t.n == "te":
			f.to_you = true
	for t: Dictionary in toks:
		if t.n in ["comigo", "mim"]:
			f.to_me = true
		elif t.n in ["contigo", "te"]:
			f.to_you = true
	while not obj.is_empty() and (obj[-1].n in ["hoje", "ontem", "amanha", "agora", "ne", "viu", "ai", "aqui", "la", "tambem", "demais", "ja", "cara", "mano", "chefe", "entao", ","] or obj[-1].pos in ["int", "riso"]):
		obj = obj.slice(0, -1)
	f.obj = obj
	var core := {}
	for t: Dictionary in obj:
		if t.n in ["maior", "menor", "melhor", "pior", "maiores", "menores"]:
			continue
		if t.pos == "nome" or (t.pos == "s" and t.get("lean", "s") != "v") or t.pos == "?" or t.get("lean", "") == "s":
			if t.has("val") and t.pos == "?":
				continue
			core = t
			break
	if core.is_empty() and f.verb == "":
		for t: Dictionary in toks:
			if t.pos in ["s", "?", "nome"]:
				core = t
				break
	if core.is_empty() and f.has("head"):
		core = f.head
	if not core.is_empty():
		f.core = core.n
		f.core_tok = core
		f.cats = core.get("noun", {}).get("cats", [])
		if core.pos == "nome":
			f.cats = ["nome"]
	if f.has("head") and f.head.has("noun"):
		f.head_cats = f.head.noun.cats
	# "praia ou montanha": as duas opções, na ordem em que apareceram.
	for i in range(1, toks.size() - 1):
		if toks[i].n == "ou":
			var a := _side(toks.slice(0, i), true)
			var b := _side(toks.slice(i + 1), false)
			if a != "" and b != "":
				f.alts = [a, b]
			break


static func _side(toks: Array, left: bool) -> String:
	var cut: Array = []
	var seq := range(toks.size() - 1, -1, -1) if left else range(toks.size())
	for i: int in seq:
		var t: Dictionary = toks[i]
		if t.pos in [".", "ps", "qu", "conj"] or t.get("lean", "") == "v" and not t.verb[0][1] == "inf" or t.n in ["e", "melhor", "mais"]:
			break
		if left:
			cut.push_front(t)
		else:
			cut.append(t)
	while not cut.is_empty() and cut[0].pos in ["prep", "po"]:
		cut.pop_front()
	return flip(cut) if cut.size() <= 5 else ""


static func _starts(text: String, list: Array) -> String:
	for s: String in list:
		if text == s or text.begins_with(s + " "):
			return s
	return ""


static func _act(f: Dictionary) -> void:
	var text := str(f.norm)
	var toks: Array = f.toks
	var v := str(f.verb)
	f.ask = f.mark == "?"
	if f.toks.all(func(t: Dictionary) -> bool: return t.pos in ["riso", "."]):
		f.act = "riso"
		return
	if text in YES:
		f.act = "sim"
	if text in NO:
		f.act = "nao"
	if f.act != "" and not f.ask:
		return
	f.act = ""
	if _starts(text, SORRY) != "":
		f.act = "desculpa"
		return
	if _starts(text, THANKS) != "" and not f.ask:
		f.act = "obrigado"
		return
	var hi := _starts(text, HELLO)
	if hi != "" and (f.words <= 4 or v == "") and not (hi in ["fala ai"] and f.words > 3):
		f.act = "saudacao"
		return
	if text in BYE or (_starts(text, BYE) != "" and f.words <= 4 and v in ["", "ir", "falar", "ser"]):
		f.act = "despedida"
		return
	if f.strange >= 0.67 and f.words <= 4 and v == "" and not _wordish(toks):
		f.act = "sem_sentido"
		return
	if v == "" and _is_int(toks):
		f.act = "interjeicao"
		return
	if toks[0].n in ["se", "caso"] and f.words > 3:
		f.hyp = true
	if text.begins_with("e se ") or text.begins_with("imagina se ") or text.begins_with("suponha "):
		f.hyp = true
	# Convite: vamos, bora, que tal, topa, partiu.
	if toks[0].n in ["bora", "vamos", "partiu", "vamo", "simbora"] or text.begins_with("que tal") or toks[0].n in ["topa", "aceita", "anima"] or (f.subj == "nos" and f.modal == "poder"):
		f.act = "convite"
		if toks[0].n in ["bora", "vamos", "partiu", "vamo", "que", "topa", "aceita", "anima", "simbora"]:
			_after_invite(f, toks)
		return
	# Oferta: "te dou 800", "eu pago", "quer 500 reais?"
	if f.subj == "eu" and v in ["dar", "pagar", "oferecer", "emprestar", "aumentar", "doar", "comprar", "trazer"] and (f.get("to_you", false) or f.money > 0 or "voce" in text) and f.tense in ["pres", "fut", "cond"] and not f.neg:
		f.act = "oferta"
		return
	if (f.wish or v in ["querer", "aceitar", "topar"] or f.modal == "querer") and f.subj in ["", "voce"] and (f.ask or f.person == "3s"):
		if f.modal == "querer" or not f.obj.is_empty():
			f.act = "convite"
			f.want = true
			return
	# Pergunta com palavra interrogativa, com "?" ou de jeito indireto.
	if f.qu != "" and not (f.qu in ["como", "quando", "que"] and not f.ask and v != "" and f.words > 6 and not toks[0].pos == "qu"):
		if f.qu == "que" and toks[0].n == "que" and not f.ask and (f.val != 0 or v == ""):
			f.act = "exclamacao"
			return
		f.act = "pergunta"
		return
	if f.ask:
		if f.subj in ["", "voce"] and f.modal == "poder" or f.subj == "" and v == "dar" and text.begins_with("da para"):
			f.act = "ordem"
			f.polite = true
			if v == "dar":
				_after_invite(f, toks, 2)
			return
		if (f.subj == "" or f.get("implied", false)) and f.person == "3s" and _imperative(f) and f.tense in ["pres", "subj"] and (f.get("to_me", false) or "por favor" in text):
			f.act = "ordem"
			f.polite = true
			return
		f.act = "sim_nao"
		return
	if f.subj in ["voce", ""] and f.person in ["3s", ""] and v in ["gostar", "achar", "preferir", "conhecer", "lembrar", "morar", "torcer"] and f.val == 0 and f.tense == "pres" and f.subj == "voce" and not f.neg:
		f.act = "sim_nao"
		return
	# "quero que você busque um café", "preciso que você venha"
	if f.subj == "eu" and v in ["querer", "precisar", "gostar", "mandar"] and not f.sub.is_empty() and f.sub.subj in ["voce", ""]:
		var inner: Dictionary = f.sub
		for k: String in ["verb", "cls", "obj", "core", "cats", "ids", "names", "neg", "core_tok"]:
			if inner.has(k):
				f[k] = inner[k]
		f.act = "ordem"
		return
	if f.subj == "eu" and f.modal in ["querer", "precisar", "pensar"] and f.tense in ["pres", "impf", "cond"] or v in ["querer", "precisar", "desejar"] and f.subj == "eu":
		f.act = "desejo"
		return
	if f.subj == "voce" and f.modal in ["precisar", "ter_que", "dever", "poder"] and f.tense in ["pres", "cond", "impf"] or (f.subj == "voce" and f.tense == "fut" and f.cls != "" and f.val == 0):
		f.act = "ordem"
		f.firm = f.modal != "poder"
		return
	if f.subj == "" and (_imperative(f) or f.tense == "fut" and toks[0].n in ["vai", "va"] and f.cls != "" and not f.cls in ["natureza", "ser", "estar"]):
		f.act = "ordem"
		return
	if v == "":
		if f.val != 0:
			f.act = "opiniao"
		else:
			f.act = "tema"
		return
	if v in ["ser", "estar", "parecer", "ficar", "ter", "achar"] and (f.val != 0 or v in ["ser", "parecer", "achar"]) or f.cls in ["gostar", "odiar", "achar"]:
		f.act = "opiniao"
		if f.subj == "eu" and v in ["estar", "ficar", "ser", "sentir"]:
			f.act = "relato"
		return
	f.act = "relato"


static func _wordish(toks: Array) -> bool:
	# Palavra desconhecida mas com cara de português: vogal a cada três letras.
	for t: Dictionary in toks:
		if t.pos != "?":
			return true
		var run := 0
		var vowels := 0
		for c in str(t.n):
			if c in ["a", "e", "i", "o", "u", "y"]:
				run = 0
				vowels += 1
			else:
				run += 1
				if run >= 4:
					return false
		if vowels == 0 or float(vowels) / str(t.n).length() <= 0.25:
			return false
	return true


static func _imperative(f: Dictionary) -> bool:
	if f.verb in ["ser", "ter", "haver", "chover", "parecer", "custar", "acontecer", "doer", "faltar", "existir", "bastar", "valer", "importar"]:
		return false
	if f.verb == "estar" or f.get("prog", false):
		return false
	return f.tense in ["pres", "subj"] and f.person in ["3s", "2s"] or f.tense == "inf"


static func _after_invite(f: Dictionary, toks: Array, from := 1) -> void:
	var rest := toks.slice(from)
	while not rest.is_empty() and rest[0].n in ["tal", "a", "para", "que", "nos", "a gente", "voce", "ai", "la"]:
		rest = rest.slice(1)
	if rest.is_empty():
		f.verb = ""
		return
	var g := {"act": "", "qu": "", "subj": "nos", "verb": "", "cls": "", "tense": "", "neg": false, "modal": "", "obj": [], "core": "", "cats": [], "adj": [], "val": 0,
		"ids": f.ids, "money": 0.0, "num": -1.0, "hour": -1.0, "when": "", "mark": "", "toks": rest, "sub": {}, "person": "", "rest": 0, "names": f.names, "int": []}
	_verb(g, rest)
	_object(g)
	for k: String in ["verb", "cls", "obj", "core", "cats", "core_tok"]:
		if g.has(k):
			f[k] = g[k]


# ------------------------------------------------------------------ texto a partir do quadro

const FLIP := {"eu": "você", "me": "te", "mim": "você", "comigo": "com você", "meu": "seu", "minha": "sua", "meus": "seus", "minhas": "suas",
	"nos": "vocês", "a gente": "vocês", "nosso": "seu", "nossa": "sua", "conosco": "com vocês",
	"voce": "eu", "te": "me", "contigo": "comigo", "seu": "meu", "sua": "minha", "seus": "meus", "suas": "minhas", "voces": "a gente"}


## Repete um trecho trocando quem fala: "meu carro quebrou" -> "seu carro quebrou";
## "você viu o jogo" -> "eu vi o jogo".
static func flip(toks: Array, subj := "") -> String:
	var out := PackedStringArray()
	var who := subj
	while toks.size() > 1 and toks[0].pos == "conj" and toks[0].get("lean", "") != "v" and toks[0].n in ["e", "mas", "pois", "porque", "entao"]:
		toks = toks.slice(1)
	# "e se a gente fugir?": somos nós dois. "a gente comprou uma casa": é ele e a família.
	var both: bool = not toks.is_empty() and (toks[0].n in ["se", "vamos", "bora", "imagina", "suponha"] or toks.any(func(t: Dictionary) -> bool: return t.n in ["comigo", "voce", "contigo"]))
	for i in toks.size():
		var t: Dictionary = toks[i]
		if t.pos in [".", "riso", "int"]:
			continue
		var n := str(t.n)
		if n == "voce" and i > 0 and toks[i - 1].pos == "prep":
			out.append("mim")
			continue
		if both and n in ["a gente", "nos"]:
			who = "ele"
			out.append("a gente")
			continue
		if t.pos == "ps":
			who = n
		elif t.pos in ["s", "nome"] and t.get("lean", "") != "v" and (i == 0 or toks[i - 1].pos in ["det", "poss", "conj"]) and i + 1 < toks.size() and toks[i + 1].get("lean", "") == "v":
			who = "ele"
		if t.get("lean", "") == "v" and t.has("verb"):
			var a := _best(t.verb, ["3s"] if who in ["voce", "ele"] else (["3p"] if who == "voces" else ["1s", "1p", "3s"]))
			if a[1] in ["inf", "ger", "part"]:
				out.append(Language.spell(t))
				continue
			var to: String = "3s" if who == "voces" else {"1s": "3s", "1p": "3p", "3s": "1s" if who == "voce" else "3s"}.get(a[2], a[2])      # "vocês brigaram" → "a gente brigou"
			out.append(Language.conj(a[0], a[1], to))
			if who == "voce":
				who = "voce"
			continue
		out.append(FLIP.get(n, Language.spell(t)))
	return " ".join(out).strip_edges()


## O objeto como frase curta: no máximo `limit` palavras, sem preposição pendurada.
static func noun_phrase(f: Dictionary, limit := 6) -> String:
	var obj: Array = f.obj
	if obj.is_empty():
		return ""
	var cut: Array = []
	for t: Dictionary in obj:
		if cut.size() >= limit or t.pos in ["conj", "qu"] and not cut.is_empty():
			break
		cut.append(t)
	while not cut.is_empty() and cut[-1].pos in ["prep", "det", "poss", "conj", "adv"]:
		cut.pop_back()
	return flip(cut)
