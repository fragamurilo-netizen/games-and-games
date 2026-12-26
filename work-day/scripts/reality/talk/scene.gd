extends RefCounted
## Quem fala, com quem, sobre quem, quando: resolve lacunas e condições da gramática. Uma instância por fala.

const Gr = preload("res://scripts/reality/talk/grammar.gd")
const DIAS := ["segunda", "terça", "quarta", "quinta", "sexta", "sábado", "domingo"]
const REGIAO := {"BA": "ne", "PE": "ne", "CE": "ne", "MA": "ne", "PI": "ne", "RN": "ne", "PB": "ne", "AL": "ne", "SE": "ne", "PA": "n", "AM": "n", "RO": "n", "AC": "n", "AP": "n", "RR": "n", "TO": "n",
	"GO": "co", "DF": "co", "MT": "co", "MS": "co", "SP": "se", "RJ": "se", "MG": "se", "ES": "se", "PR": "sul", "SC": "sul", "RS": "sul"}
const TU := {"RS": 0.9, "SC": 0.5, "PA": 0.8, "MA": 0.8, "CE": 0.6, "PE": 0.6, "PI": 0.6, "PB": 0.5, "RN": 0.4, "AL": 0.4, "AM": 0.7, "RJ": 0.4, "AP": 0.6}
const CE := {"MG": 0.7, "GO": 0.6, "SP": 0.35, "ES": 0.4, "PR": 0.25, "MT": 0.3, "DF": 0.3}
const HOSTIL := {"xinga": 1, "critica": 1, "acusacao": 1, "provocacao": 1, "grito": 1, "rebate": 1, "ameaca": 1, "duvida": 1, "confronta_mentira": 1, "ironia": 1, "recusa_desculpa": 1, "rompe_alianca": 1}
const EMOS := {"felicidade": 1, "tristeza": 1, "ansiedade": 1, "raiva": 1, "medo": 1, "vergonha": 1, "culpa": 1, "esperanca": 1, "frustracao": 1, "solidao": 1, "saudade": 1, "tedio": 1, "entusiasmo": 1, "desconfianca": 1, "alivio": 1, "estresse": 1, "euforia": 1, "exaustao": 1}
const TOM_EMO := {"raiva": "raiva", "triste": "tristeza"}

var a: Variant = null
var b: Variant = null
var c: Variant = null
var p1: Variant = null
var p2: Variant = null
var topic := ""
var move := ""
var tone := ""
var mem: Dictionary = {}
var d: Dictionary = {}
var flags: Dictionary = {}
var vals: Dictionary = {}       # lacunas dadas por fora (evento, prova, lista...)
var now := -1.0
var voice := 0
var week0 := 0
var no_art := false
var must := ""                 # só valem frases com esta bandeira


static func val(o: Variant, k: String, def: Variant = null) -> Variant:
	if o == null:
		return def
	var v: Variant = o.get(k)
	return def if v == null else v


static func bio(o: Variant, k: String) -> String:
	var bb: Variant = val(o, "bio", {})
	return str((bb as Dictionary).get(k, "")) if bb is Dictionary else ""


static func nick(o: Variant) -> String:
	var n := str(val(o, "apelido", ""))
	return n if n != "" else str(val(o, "nome", "")).get_slice(" ", 0)


func set_speaker(p: Variant) -> void:
	a = p
	if p == null:
		return
	var uf := str(val(p, "uf", ""))
	var h: int = absi((nick(p) + uf).hash())
	var r := float(h % 1000) / 1000.0
	var vz: Dictionary = val(p, "voz", {})
	var formal := float(vz.get("formal", 0.3))
	voice = 0
	if formal < 0.75:
		if r < float(TU.get(uf, 0.0)):
			voice = 1
		elif r < float(CE.get(uf, 0.0)):
			voice = 2
	else:
		voice = 10
	no_art = REGIAO.get(uf, "") == "ne" and (h / 1000) % 2 == 0
	if now < 0.0:
		var lu := float(val(p, "last_upd", 0.0))
		if lu > 0.0:
			now = lu


func who(k: String) -> Variant:
	match k:
		"a": return a
		"b": return b
		"c": return c
		"1": return p1
		"2": return p2
	return null


func masc(k: String) -> bool:
	return str(val(who(k), "sexo", "m")) == "m"


func ok(p: RefCounted) -> bool:
	if must != "" and not p.conds.any(func(q: Array) -> bool: return q[1] == must and not q[3]):
		return false
	for q: Array in p.conds:
		var r := false
		match int(q[0]):
			0: r = num(q[1]) > q[2]
			1: r = num(q[1]) < q[2]
			2: r = str(d.get(q[1], "")) == q[2] or (q[1] == "uf" and str(val(a, "uf", "")) == q[2]) or (q[1] == "tone" and tone == q[2])
			3: r = flag(q[1])
			4: r = slot(q[1]) != ""
		if r == q[3]:
			return false
	return true


func num(k: String) -> float:
	var key := "#" + k
	if flags.has(key):
		return flags[key]
	var v := _num(k)
	flags[key] = v
	return v


func _num(k: String) -> float:
	match k:
		"aff_c": return rel(a, c, 0)
		"aff_b": return rel(a, b, 0)
		"admiracao": return rel(a, b, 3)
	var o: Variant = a
	if k.begins_with("t1."):
		o = p1
		k = k.substr(3)
	if o == null:
		return 0.5
	var tr: Dictionary = val(o, "traits", {})
	if EMOS.has(k):
		var e: float = o.emo_v(k) if o is Object and o.has_method("emo_v") else 0.0
		if TOM_EMO.get(tone, "") == k:
			e = maxf(e, 0.45)
		return e
	if tr.has(k):
		return tr[k]
	var vz: Dictionary = val(o, "voz", {})
	if vz.has(k):
		return float(vz[k])
	var sk: Dictionary = val(o, "skills", {})
	if sk.has(k):
		return sk[k]
	return 0.5


static func rel(x: Variant, y: Variant, ix: int) -> float:
	if x == null or y == null:
		return 0.0
	var r: Variant = val(x, "rel", [])
	var i := int(val(y, "id", -1))
	if r is Array and i >= 0 and i < r.size() and r[i] is PackedFloat32Array and (r[i] as PackedFloat32Array).size() > ix:
		return r[i][ix]
	return 0.0


func flag(k: String) -> bool:
	if flags.has(k):
		return flags[k]
	var v := _flag(k)
	flags[k] = v
	return v


func hour() -> float:
	if d.has("hora"):
		return float(d["hora"])
	return fmod(now, 1440.0) / 60.0 if now >= 0.0 else -1.0


func _flag(k: String) -> bool:
	match k:
		"b": return b != null
		"c": return c != null
		"1": return p1 != null
		"2": return p2 != null
		"f": return not masc("a")
		"m": return masc("a")
		"bf": return b != null and not masc("b")
		"bm": return b != null and masc("b")
		"amigo": return rel(a, b, 0) > 0.35
		"inimigo": return rel(a, b, 0) < -0.2
		"triste_b": return b is Object and b.has_method("emo_v") and b.emo_v("tristeza") > 0.4
		"manha": return hour() >= 5.0 and hour() < 12.0
		"tarde": return hour() >= 12.0 and hour() < 18.0
		"noite": return hour() >= 18.0 or (hour() >= 0.0 and hour() < 5.0)
		"madrugada": return hour() >= 0.0 and hour() < 5.0
		"timido": return num("extroversao") < 0.42
		"bebado": return float(val(a, "drunk", 0.0)) > 0.4
		"festa": return bool(d.get("festa", false)) or str(val(a, "room", "")) == "F"
		"fome": return bool(d.get("fome", false))
		"chuva": return bool(d.get("chuva", false))
		"saida": return bool(d.get("saida", false))
		"time": return slot("do_time") != ""
		"uf": return str(val(a, "uf", "")) != ""
		"ne", "n", "co", "se", "sul": return regiao() == k
		"taken": return bool(val(a, "taken", false)) or bio(a, "situacao").begins_with("namorando") or bio(a, "situacao").begins_with("casad")
		"filho":
			var s := bio(a, "situacao") + " " + bio(a, "familia")
			return ("com um filho" in s or "com dois filhos" in s or "com uma filha" in s or "com filhos" in s or "criou o filho" in bio(a, "conquista")) and "sem filhos" not in s
		"mae":
			var s := bio(a, "familia")
			return not ("perdeu a mãe" in s or "sem mãe" in s or "abrigo" in s or "pela avó" in s or "pelos avós" in s)
		"pai":
			var s := bio(a, "familia")
			return not ("perdeu o pai" in s or "sem pai" in s or "abrigo" in s or "mãe solo" in s or "pela avó" in s or "pelos avós" in s)
		"irmao":
			var s := bio(a, "familia")
			return not ("únic" in s or "abrigo" in s)
		"fez": return b != null and not mem.is_empty() and _q0() == int(val(b, "id", -2))
		"fiz": return a != null and not mem.is_empty() and _q0() == int(val(a, "id", -2))
		"fogo": return HOSTIL.has(move) or (move == "recorda" and float(mem.get("val", 0.0)) < -0.1)
		"doce": return not flag("fogo")
	return slot(k) != ""


func _q0() -> int:
	var q: Array = mem.get("quem", [])
	return int(q[0]) if not q.is_empty() else -1


func regiao() -> String:
	var u := str(val(a, "uf", ""))
	if REGIAO.has(u):
		return REGIAO[u]
	var r := str((val(a, "voz", {}) as Dictionary).get("regiao", "")).to_lower()
	if r.begins_with("nordeste"): return "ne"
	if r.begins_with("norte"): return "n"
	if r.begins_with("centro"): return "co"
	if r.begins_with("sudeste"): return "se"
	if r.begins_with("sul"): return "sul"
	return ""


func slot(k: String) -> String:
	if vals.has(k):
		return vals[k]
	var v := _slot(k)
	vals[k] = v
	return v


func _slot(k: String) -> String:
	var lo := k.to_lower()
	if lo != k:
		if k == "H1":
			return hash_name(slot("n1"))
		var v := slot(lo)
		if v == "":
			return ""
		if k in ["EV", "N1", "N2", "D1", "D2"]:
			return v.to_upper()
		return Gr.cap(v)
	match k:
		"a": return nick(a)
		"b": return nick(b)
		"c": return nick(c)
		"n1": return nick(p1)
		"n2": return nick(p2)
		"quando", "quando_n", "quando_de": return _when(k)
		"idade": return str(int(val(a, "idade", 0))) if a != null else ""
		"profissao": return str(val(a, "profissao", "")).to_lower()
		"b.profissao": return str(val(b, "profissao", "")).to_lower()
		"prof1": return str(val(p1, "profissao", "")).to_lower()
		"cidade": return str(val(a, "cidade", ""))
		"cidade1": return str(val(p1, "cidade", ""))
		"b.cidade": return str(val(b, "cidade", ""))
		"em_cidade": return _city(str(val(a, "cidade", "")), "em")
		"de_cidade": return _city(str(val(a, "cidade", "")), "de")
		"o_cidade": return _city(str(val(a, "cidade", "")), "")
		"b.em_cidade": return _city(str(val(b, "cidade", "")), "em")
		"sonho": return Gr.first_person(bio(a, k)) if bio(a, k) != "" else ""
		"sonho1": return bio(p1, "sonho")
		"medo":
			var m := bio(a, k)
			return Gr.first_person(m.trim_prefix("de "))
		"conquista", "frustracao", "inseguranca", "segredo", "motivo": return Gr.first_person(bio(a, k)).trim_suffix(".")
		"musica", "comida": return bio(a, k)
		"hobby":
			var h: Variant = (val(a, "bio", {}) as Dictionary).get("hobbies", []) if a != null else []
			return str(h[absi(str(topic + move).hash()) % h.size()]) if h is Array and not h.is_empty() else ""
		"time", "do_time", "pro_time":
			var t := bio(a, "time").trim_suffix(" e olhe lá")
			if t == "" or t.begins_with("nenhum") or t.begins_with("não"):
				return ""
			var art := t.begins_with("o ") or t.begins_with("a ") or t.begins_with("um ")
			if k == "time":
				return t if art else "o " + t
			if k == "do_time":
				return ("de " + t if t.begins_with("um ") else "d" + t) if art else "do " + t
			return ("pra" + t.substr(1) if t.begins_with("a ") else ("pr" + t if t.begins_with("o ") else "pra " + t)) if art else "pro " + t
	# artigos e pronomes: {oc} {dc} {nc} {pc} {elc} {delc} {nelc}, e o mesmo com 1 e 2
	var tail := k.right(1)
	var p: Variant = who(tail)
	if p == null:
		return ""
	var n := nick(p)
	var f := str(val(p, "sexo", "m")) == "f"
	match k.left(-1):
		"o": return n if no_art else ("a " if f else "o ") + n
		"d": return "de " + n if no_art else ("da " if f else "do ") + n
		"n", "no": return "em " + n if no_art else ("na " if f else "no ") + n
		"p", "pro": return ("para " if voice >= 10 else "pra ") + n if no_art else (("para a " if f else "para o ") if voice >= 10 else ("pra " if f else "pro ")) + n
		"com": return "com " + n if no_art else ("com a " if f else "com o ") + n
		"el", "e": return "ela" if f else "ele"
		"del": return "dela" if f else "dele"
		"nel": return "nela" if f else "nele"
	return ""


static func _city(x: String, prep: String) -> String:
	if x == "":
		return ""
	var art := "o " if x.begins_with("Rio ") or x == "Recife" else ""
	if prep == "":
		return art + x
	if art != "":
		return ("n" if prep == "em" else "d") + art + x
	return prep + " " + x


static func hash_name(x: String) -> String:
	var o := ""
	for ch: String in x:
		var i := "áàãâäéêíóôõöúüçÁÀÃÂÉÊÍÓÔÕÚÇ".find(ch)
		o += "aaaaaeeioooouucAAAAEEIOOOUC"[i] if i >= 0 else ch
	return o.replace(" ", "")


func _when(k: String) -> String:
	var t := float(mem.get("abs", -1.0))
	var dia := int(mem.get("dia", 0))
	if t >= 0.0:
		dia = int(t / 1440.0) + 1
	var today := int(now / 1440.0) + 1 if now >= 0.0 else int(d.get("dia", 0))
	var diff := today - dia
	var f := ""         # forma nominal: "ontem", "terça"
	var pre := ""       # preposição da forma adverbial
	var de := "de "
	if dia <= 0:
		return {"quando": "outro dia", "quando_n": "aquele dia", "quando_de": "daquele dia"}[k]
	if today <= 0 or diff < 0:
		f = "o dia %d" % dia
		return {"quando": "n" + f, "quando_n": f, "quando_de": "d" + f}[k]
	if diff == 0:
		return {"quando": "hoje", "quando_n": "hoje cedo", "quando_de": "de hoje"}[k]
	if diff == 1:
		f = "ontem"
	elif diff == 2:
		f = "anteontem"
	elif diff <= 6:
		var wi: int = (dia - 1 + week0) % 7
		f = DIAS[wi]
		pre = "no " if wi >= 5 else "na "
	elif diff <= 13:
		f = "semana passada"
		pre = "na "
		de = "da "
	else:
		return {"quando": "lá no dia %d" % dia, "quando_n": "o dia %d" % dia, "quando_de": "do dia %d" % dia}[k]
	match k:
		"quando": return pre + f
		"quando_n": return "a " + f if de == "da " else f
	return de + f
