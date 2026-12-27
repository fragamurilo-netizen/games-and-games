extends RefCounted
## Fala de VIGIADOS: conversa, confessionário, texto do jogador, redes, edição e apresentador.
## Conteúdo em data/reality/falas/*.json (notação explicada em grammar.gd). Uma instância por temporada.

const Gr = preload("res://scripts/reality/talk/grammar.gd")
const Scene = preload("res://scripts/reality/talk/scene.gd")
const Parse = preload("res://scripts/reality/talk/parse.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")

const WINDOW := 600             # quantas falas para trás uma frase idêntica é evitada
## Em que movimentos a lembrança entra, e com que chance.
const MEM := {"recorda": 0.94, "critica": 0.45, "acusacao": 0.6, "provocacao": 0.35, "grito": 0.35, "rebate": 0.3, "ameaca": 0.3, "duvida": 0.3, "confronta_mentira": 0.5, "ironia": 0.2,
	"desabafo": 0.35, "agradece": 0.4, "elogio": 0.3, "papo": 0.3, "saudacao": 0.12, "flerte": 0.3, "fofoca": 0.4, "combina_voto": 0.3, "estrategia": 0.3, "recusa_alianca": 0.25, "rompe_alianca": 0.4, "recusa_desculpa": 0.35, "defende_terceiro": 0.15}
## Família de cada movimento: que aberturas, caudas e muletas combinam.
const FAM := {"xinga": "", "aparta": "", "chamego": "", "papo": "papo", "historia": "", "resposta": "resposta", "pergunta": "", "desabafo": "desabafo", "fofoca": "fofoca", "combina_voto": "combina_voto", "estrategia": "estrategia", "conselho": "",
	"critica": "", "rebate": "briga", "acusacao": "briga", "grito": "briga", "ameaca": "", "confronta_mentira": "briga", "defesa_propria": "briga", "flerte": "flerte", "concorda": "", "discorda": "", "duvida": "",
	"defende_terceiro": "", "reage_fofoca": "", "promete": "", "recorda": "", "piada": "", "provocacao": "", "convite_danca": "", "lamenta": "", "pede_desculpa": "", "propoe_alianca": "", "elogio": "", "muda_assunto": ""}

const MEM_ONLY := {"agradece": ["consolo", "defesa", "salvo", "elogio", "abraco", "perdao", "cozinhou", "mutirao", "desculpa", "segredo", "comida_pouca", "poder"], "elogio": ["prova_venceu", "prova_perdeu", "lider", "cozinhou", "mutirao", "defesa", "consolo", "roda_verdade", "piada"],
	"flerte": ["flerte", "beijo", "danca", "casal", "abraco"]}
## Movimentos em que a lembrança é sobre o terceiro, não sobre quem ouve.
const ABOUT_C := ["fofoca", "estrategia", "combina_voto", "desabafo"]
const REG_OK := {"papo": 1, "historia": 1, "resposta": 1, "fofoca": 1, "reage_fofoca": 1, "critica": 1, "rebate": 1, "discorda": 1, "duvida": 1, "piada": 1, "convite_danca": 1, "elogio": 1, "estrategia": 1, "lamenta": 1, "concorda": 1, "conselho": 1, "pergunta": 1, "muda_assunto": 1}
const HOT := ["xinga", "critica", "rebate", "acusacao", "grito", "confronta_mentira", "ameaca", "defesa_propria", "discorda"]
## Se a frase já começa assim, não ganha outra abertura.
const STARTS := {"ah": 1, "olha": 1, "ó": 1, "ei": 1, "oi": 1, "ai": 1, "nossa": 1, "gente": 1, "então": 1, "é": 1, "ih": 1, "hum": 1, "eita": 1, "rapaz": 1, "tá": 1, "não": 1, "sim": 1, "sabe": 1, "ué": 1, "opa": 1, "pera": 1, "peraí": 1, "enfim": 1, "hahaha": 1, "engraçado": 1, "mentira": 1, "para": 1, "meu": 1, "fala": 1, "jura": 1, "poxa": 1, "falando": 1, "obrigado": 1, "obrigada": 1, "quer": 1, "escuta": 1, "chega": 1, "beleza": 1, "calma": 1, "mano": 1, "cara": 1, "pô": 1, "uau": 1, "bom": 1, "boa": 1, "lembra": 1, "tô": 1, "aí": 1, "mãe": 1, "olhe": 1, "epa": 1, "licença": 1, "senta": 1, "vem": 1, "posso": 1, "deixa": 1, "fechado": 1, "exatamente": 1, "verdade": 1, "sério": 1, "e": 1, "mas": 1, "isso": 1, "ou": 1, "pois": 1, "agora": 1, "quando": 1, "vou": 1, "tem": 1, "imagina": 1}
## Que tipo de opinião cada lembrança pede no confessionário.
const OPINA := {"ferido": ["agressao", "bebida_cara", "briga", "provocacao", "critica", "acusacao", "voto_contra", "indicacao", "exclusao", "castigo", "mentira", "mentira_descoberta", "promessa_quebrada", "fofoca", "rompimento", "roda_verdade", "louca_suja"],
	"afeto": ["separou", "consolo", "desabafo", "abraco", "elogio", "defesa", "perdao", "pazes", "desculpa", "conversa", "piada", "segredo", "salvo", "cozinhou", "mutirao", "chegada"], "romance": ["noite_juntos", "flerte", "beijo", "casal", "danca"], "fim": ["fora", "termino"],
	"jogo": ["combinou_voto", "alianca", "promessa", "voto", "poder", "imune", "lider", "prova_venceu"], "triste": ["prova_perdeu", "choro", "saudade", "eliminacao", "desistencia", "paredao", "comida_pouca", "telefone"]}
## Coisas que a casa toda viu: na boca de quem não participou ainda valem como fato próprio.
const PUBLIC := ["eliminacao", "desistencia", "volta", "lider", "prova_venceu", "poder", "telefone", "bebedeira", "quarto_secreto"]
const GROUPS := {"conflito": ["briga", "provocacao", "critica", "acusacao", "rompimento", "exclusao", "roda_verdade", "louca_suja", "termino", "fora"], "romance": ["flerte", "beijo", "casal", "danca"],
	"jogo": ["voto", "voto_contra", "combinou_voto", "alianca", "promessa", "promessa_quebrada", "indicacao", "paredao", "poder", "mentira", "mentira_descoberta", "imune", "fofoca"],
	"emocao": ["desabafo", "consolo", "choro", "saudade", "perdao", "pazes", "desculpa", "abraco", "telefone", "segredo", "defesa"], "prova": ["lider", "prova_venceu", "prova_perdeu"], "festa": ["festa", "bebedeira"], "humor": ["piada", "castigo", "cozinhou"], "eliminacao": ["eliminacao", "desistencia"]}
const EV_BAD := ["mentira", "mentira_descoberta", "promessa_quebrada", "provocacao", "exclusao", "fofoca", "louca_suja", "briga", "acusacao", "critica", "bebedeira"]
const EV_GOOD := ["lider", "prova_venceu", "defesa", "consolo", "volta", "salvo", "campeao", "cozinhou", "mutirao", "perdao", "imune", "piada"]
const F_NAMES := ["raquel", "ingrid", "simone", "michele", "kethlen", "thaís", "tatiane", "jamile", "adriele", "maitê", "elaine", "aline", "yasmin", "alice", "beatriz", "isabel", "carmen", "ester", "ruth", "liz", "karen", "vivian", "jaqueline", "nicole", "rose", "cibele", "solange", "miriam", "taís", "inês", "agnes", "iris", "dirce", "ivone", "marlene", "irene", "gisele", "rayane", "suellen", "evelyn", "stephanie", "monique", "viviane", "liliane", "cristiane", "daiane", "eliane", "luciane", "giovane", "esther"]
const M_NAMES := ["cauã", "josué", "luca", "joshua", "nikita", "ubirajara", "juca", "gianluca", "cauê", "jean-luca"]

var used: Dictionary = {}       # id da frase -> última vez
var recent: Dictionary = {}     # fala pronta -> última vez
var serial := 0
var sexes: Dictionary = {}      # apelido -> sexo (aprende com quem passa por aqui)
var week0 := 0                  # dia da semana do dia 1 (0 = segunda)
var programa := "Vigiados"


func _init() -> void:
	Gr.load_all()
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/regras.json")) if FileAccess.file_exists("res://data/reality/regras.json") else null
	if r is Dictionary:
		programa = str(r.get("programa", "Vigiados")).capitalize()


func set_cast(people: Array) -> void:
	## Opcional: ensina o sexo de cada nome de uma vez, para o texto que só recebe nomes.
	for p: Variant in people:
		_learn(p)


func to_dict() -> Dictionary:
	var u := {}
	for k: int in used:
		u[str(k)] = used[k]
	var r := {}
	for k: int in recent:
		if serial - int(recent[k]) < WINDOW:
			r[str(k)] = recent[k]
	return {"used": u, "recent": r, "serial": serial, "sexes": sexes.duplicate()}


func from_dict(d: Dictionary) -> void:
	used.clear()
	recent.clear()
	for k: Variant in d.get("used", {}):
		used[int(k)] = int(d["used"][k])
	for k: Variant in d.get("recent", {}):
		recent[int(k)] = int(d["recent"][k])
	serial = int(d.get("serial", 0))
	sexes = (d.get("sexes", {}) as Dictionary).duplicate()


# ------------------------------------------------------------------ conversa

func line(move: String, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var a: Variant = ctx.get("a")
	var s := Scene.new()
	s.move = move
	s.b = ctx.get("b")
	s.c = ctx.get("c")
	if s.c != null and (s.c == a or s.c == s.b):
		s.c = null
	s.topic = str(ctx.get("topic", ""))
	s.tone = str(ctx.get("tone", ""))
	var m: Variant = ctx.get("mem", {})
	s.mem = m if m is Dictionary else {}
	var dd: Variant = ctx.get("d", {})
	s.d = dd if dd is Dictionary else {}
	s.week0 = week0
	if s.d.has("dia") and s.d.has("hora"):
		s.now = (float(s.d["dia"]) - 1.0) * 1440.0 + float(s.d["hora"]) * 60.0
	else:
		s.now = float(ctx.get("abs", ctx.get("now", -1.0)))
	s.set_speaker(a)
	s.flags["first"] = bool(ctx.get("first", false)) and int(s.d.get("dia", 1)) <= 1
	s.flags["group"] = bool(ctx.get("group", false))
	_learn(a)
	_learn(s.b)
	_learn(s.c)
	var keys := _keys(move, s, bool(ctx.get("first", false)), rng)
	var out := ""
	for k in 6:
		var p: Gr.Phrase = null
		var from := ""
		for key: String in keys:
			# em briga, lembrança boa só entra como cobrança
			s.must = "fogo" if key.begins_with("mem.") and Scene.HOSTIL.has(move) and float(s.mem.get("val", 0.0)) > 0.0 else ""
			p = Gr.pick(key, s, used, rng)
			s.must = ""
			if p != null:
				from = key
				break
		if p == null:
			return "Hum."
		serial += 1
		used[p.id] = serial
		var core := Gr.render(p, s, used, rng)
		if from.begins_with(move) or from.begins_with("mem.") or from.begins_with("mc."):
			core = _style(core, move, s, rng)
		out = Gr.finish(core)
		var h := out.hash()
		if out != "" and serial - int(recent.get(h, -WINDOW * 2)) > WINDOW:
			recent[h] = serial
			break
		if k == 2:
			keys.append(move)
			keys.reverse()
	if recent.size() > WINDOW * 4:
		for h: int in recent.keys():
			if serial - int(recent[h]) > WINDOW:
				recent.erase(h)
	return out


func _keys(move: String, s: RefCounted, first: bool, rng: RandomNumberGenerator) -> Array:
	var keys: Array = []
	var tp := str(s.mem.get("tipo", ""))
	# lembrança ruim não abre papo amigável, lembrança boa não alimenta briga
	var mv := float(s.mem.get("val", 0.0))
	if move in ["papo", "saudacao", "elogio", "agradece", "flerte"] and mv < 0.0 or MEM_ONLY.has(move) and not tp in MEM_ONLY[move]:
		tp = ""
	if tp != "" and MEM.has(move) and rng.randf() < float(MEM[move]) * (1.3 if first else 1.0):
		var q: Array = s.mem.get("quem", [])
		if s.b != null and not move in ABOUT_C and int(Scene.val(s.b, "id", -1)) in q:
			keys.append("mem." + tp)
		elif s.c != null and (move in ABOUT_C or move in ["recorda", "papo"]) and int(Scene.val(s.c, "id", -1)) in q:
			keys.append("mc." + tp)
	var form := str(s.d.get("form", ""))
	if form != "" and rng.randf() < 0.8:
		form = form.trim_prefix("o ").trim_prefix("a ")
		if Gr.pools.has(move + "@" + form):
			keys.append(move + "@" + form)
	if s.topic != "" and rng.randf() < 0.88 and Gr.pools.has(move + "." + s.topic):
		keys.append(move + "." + s.topic)
	keys.append(move)
	keys.append("resposta")
	return keys


func _style(core: String, move: String, s: RefCounted, rng: RandomNumberGenerator) -> String:
	## Última camada: como ESTA pessoa diria. No máximo uma abertura e um fecho.
	if not FAM.has(move) or core.begins_with("(") or core.length() > 105:
		return core
	var words := core.count(" ") + 1
	var vz: Dictionary = Scene.val(s.a, "voz", {})
	var verb := float(vz.get("verboso", 0.5))
	var gir := float(vz.get("giria", 0.5))
	var fam: String = FAM[move]
	var vicio := str(vz.get("vicio", ""))
	var bord := str(vz.get("bordao", ""))
	var hot := move in HOT
	var r := rng.randf()
	var w0 := core.get_slice(" ", 0).trim_suffix(",").trim_suffix(".").trim_suffix("!").trim_suffix("?").trim_suffix("...").to_lower()
	var opened := false
	if not STARTS.has(w0) and words < 17 and core[0] != "\"":
		var o := ""
		if fam != "" and r < 0.16:
			o = _sub("abre." + fam, s, rng)
		elif r < 0.16 + 0.12 * gir and REG_OK.has(move):
			o = _sub("op_reg", s, rng)
		elif r < 0.33 and vicio in ["tipo", "assim", "mano", "cara", "então", "olha", "gente"] and not hot:
			o = vicio + ","
		elif r < 0.38 and hot:
			o = _sub("op_bravo", s, rng)
			if (core.contains("orra") or core.contains("uta que") or core.contains("merda")) and not o.begins_with("A") and not o.begins_with("E"):
				o = ""
		elif r < 0.37 and (s.num("ansiedade") > 0.5 or s.num("autoconfianca") < 0.35):
			o = _sub("op_calmo", s, rng)
		elif r < 0.385 and bord in ["deixa eu te contar", "eu vou te falar uma coisa", "na moral", "aí é que tá"] and not hot:
			o = bord + (":" if bord.begins_with("deixa") or bord.begins_with("eu vou") else ",")
		if o != "":
			opened = true
			core = o + " " + (_low(core) if o.ends_with(",") or o.ends_with(":") else core)
	r = rng.randf()
	if fam != "" and r < 0.05 + 0.16 * verb and words < 15 and (words > 3 or fam != "resposta") and not core.ends_with("..."):
		var t := _sub("cauda." + fam, s, rng)
		if t != "" and not (core.ends_with("?") and t.ends_with("?")):
			return core + " " + t
	r = rng.randf()
	if words >= 4 and words < 18 and core.ends_with(".") and not core.ends_with("..."):
		var last := core.substr(maxi(core.rfind(". "), maxi(core.rfind("? "), core.rfind("! "))) + 1).strip_edges()
		var n := last.count(" ") + 1
		var bn: String = s.slot("b") if s.b != null else "\u0001"
		var tail := last.get_slice(" ", last.count(" ")).trim_suffix(".").to_lower()
		if n >= 4 and not last.ends_with(bn + ".") and not tail in ["né", "viu", "sabe", "cara", "mano", "hein", "tá", "ué", "não", "sim"] and not last.begins_with("(") and last.substr(last.rfind(",") + 1).count(" ") > 2:
			var e := ""
			if vicio in ["né", "sabe", "viu", "cara", "mano"] and r < 0.13:
				e = vicio
			elif r < 0.09 and not opened:
				e = _sub("fim_reg", s, rng)
			elif r < 0.05 + 0.09 * gir and not opened:
				e = _sub("fim_voc", s, rng)
			if e != "":
				return core.left(-1) + ", " + e + ("?" if e in ["né", "sabe", "viu", "visse", "tá ligado"] else ".")
	if words < 14 and r > 0.985 and bord != "" and core.ends_with(".") and not bord in ["deixa eu te contar", "eu vou te falar uma coisa", "aí é que tá"]:
		return core + " " + Gr.cap(bord) + ("?" if bord == "tá ligado" else ".")
	# emoção que quebra a frase
	if words > 4 and r > 0.955 and core.get_slice(" ", 0) in ["Eu", "Não", "Você", "Tu", "Cê"] and (s.num("tristeza") > 0.5 or s.num("ansiedade") > 0.55 or s.num("vergonha") > 0.45) and not opened:
		return core.get_slice(" ", 0) + "... " + Gr.uncap(core)
	return core


func _low(t: String) -> String:
	return t if sexes.has(t.get_slice(" ", 0).trim_suffix(",").trim_suffix(".")) else Gr.uncap(t)


func _sub(key: String, s: RefCounted, rng: RandomNumberGenerator) -> String:
	var p: Gr.Phrase = Gr.pick(key, s, used, rng)
	if p == null:
		return ""
	serial += 1
	used[p.id] = serial
	return Gr.render(p, s, used, rng)


# ------------------------------------------------------------------ gente que só vem pelo nome

func _learn(p: Variant) -> void:
	if p == null:
		return
	var n := Scene.nick(p)
	if n != "" and not sexes.has(n):
		sexes[n] = str(Scene.val(p, "sexo", _guess(n)))


func _guess(n: String) -> String:
	if sexes.has(n):
		return sexes[n]
	var x := n.get_slice(" ", 0).to_lower()
	if x in M_NAMES:
		return "m"
	return "f" if x in F_NAMES or x.ends_with("a") or x.ends_with("á") else "m"


func _person(nome: String, id := -1) -> Dictionary:
	return {"apelido": nome, "sexo": _guess(nome), "id": id}


func _names_of(ev: Dictionary, names: Array) -> Array:
	## Pessoas do acontecimento. names é a lista de apelidos por id (o elenco inteiro).
	var out: Array = []
	var q: Array = ev.get("quem", [])
	var own: Array = ev.get("nomes", [])
	for i in q.size():
		var id := int(q[i])
		if i < own.size():
			out.append(_person(str(own[i]), id))
		elif id >= 0 and id < names.size():
			out.append(_person(str(names[id]), id))
	return out


static func list(l: Array) -> String:
	if l.size() < 2:
		return str(l[0]) if l.size() == 1 else ""
	return ", ".join(l.slice(0, -1).map(func(x: Variant) -> String: return str(x))) + " e " + str(l[-1])


func _one(key: String, s: RefCounted, rng: RandomNumberGenerator, capital := true) -> String:
	return Gr.finish(_sub(key, s, rng), capital)


# ------------------------------------------------------------------ confessionário

func _fact_scene(p: Variant, f: Dictionary) -> RefCounted:
	var s := Scene.new()
	s.mem = f
	s.week0 = week0
	s.now = float(f.get("now", -1.0))
	s.set_speaker(p)
	s.no_art = false
	var pid := int(Scene.val(p, "id", -1))
	var q: Array = f.get("quem", [])
	var nm: Array = f.get("nomes", [])
	var oth: Array = []
	if q.size() <= 4:
		for i in mini(q.size(), nm.size()):
			if int(q[i]) != pid:
				oth.append(_person(str(nm[i]), int(q[i])))
	if not oth.is_empty():
		s.p1 = oth[0]
	if oth.size() > 1:
		s.p2 = oth[1]
	s.flags["so"] = oth.is_empty()
	s.flags["viu"] = not oth.is_empty() and not pid in q and not str(f.get("tipo", "")) in PUBLIC and oth.size() > 1
	return s


func confession(p: Variant, facts: Array, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	_learn(p)
	var base := Scene.new()
	base.week0 = week0
	base.set_speaker(p)
	var want := clampi(3 + int(roundf(base.num("verboso") * 2.4 + rng.randf() * 1.2 - 0.3)), 3, 6)
	if rng.randf() < 0.62:
		out.append(_one("conf.abre", base, rng))
	if facts.is_empty():
		while out.size() < want - 1:
			out.append(_one("conf.vazio", base, rng))
	var fi := 0
	var done := {}
	for f: Dictionary in facts:
		if out.size() > want - 2 or fi >= 3:
			break
		var tp := str(f.get("tipo", ""))
		if done.has(tp):
			continue
		var s := _fact_scene(p, f)
		var t := ""
		if s.flag("viu"):
			s.vals["ev"] = _clause(f, [s.p1, s.p2], rng)
			t = _sub("conf.viu", s, rng)
		else:
			t = _sub("conf.f." + tp, s, rng) if Gr.pools.has("conf.f." + tp) else ""
			if t == "" and (s.p1 != null or fi == 0 and f == facts[-1]):
				t = _sub("conf.f.*", s, rng)
		if t == "":
			continue
		done[tp] = true
		if fi > 0 and rng.randf() < 0.45:
			var l := _sub("conf.liga", s, rng)
			t = l + " " + (_low(t) if l.ends_with(":") or l.ends_with("...") else t)
		out.append(Gr.finish(t))
		fi += 1
		if out.size() > want - 2:
			break
		var op := _opinion(p, tp, f, s)
		var aff := Scene.rel(p, s.p1, 0)
		if s.p1 != null and op in ["ferido", "afeto", "jogo"] and rng.randf() < 0.36 and (aff < -0.12 and op != "afeto" or aff > 0.3 and op != "ferido"):
			out.append(_one("conf.pessoa_ruim" if aff < 0.0 else "conf.pessoa_boa", s, rng))
		else:
			out.append(_one("conf.op_" + op, s, rng))
	while out.size() < maxi(2, want - 2):
		out.append(_one("conf.vazio", base, rng))
	out.append(_one("conf.fecho", base, rng))
	return out


func _opinion(p: Variant, tp: String, f: Dictionary, s: RefCounted) -> String:
	if s.flag("viu"):
		return "neutro"
	var q: Array = f.get("quem", [])
	var mine := not q.is_empty() and int(q[0]) == int(Scene.val(p, "id", -1))
	if mine and tp in ["lider", "prova_venceu", "imune"] or s.p1 == null and tp in ["salvo", "imune", "volta", "prova_venceu", "lider"]:
		return "vitoria"
	for k: String in OPINA:
		if tp in OPINA[k]:
			if k == "ferido" and mine:
				return "neutro" if tp == "roda_verdade" else "culpa"
			return k
	return "neutro"


func question(p: Variant, facts: Array, rng: RandomNumberGenerator) -> String:
	_learn(p)
	var l: Array = []
	for f: Dictionary in facts:
		var s := _fact_scene(p, f)
		if not s.flag("viu"):
			l.append([f, s])
	if l.is_empty() or rng.randf() < 0.1:
		var g := Scene.new()
		g.set_speaker(p)
		g.voice = 0
		return _one("perg.geral", g, rng)
	var it: Array = l[mini(int(absf(rng.randfn(0.0, 0.8))), l.size() - 1)]
	var sc: RefCounted = it[1]
	sc.voice = 0
	var t := _sub("perg." + str(it[0].get("tipo", "")), sc, rng) if rng.randf() < 0.85 else ""
	if t == "":
		t = _sub("perg.*", sc, rng)
	if t == "":
		t = _sub("perg.geral", sc, rng)
	return Gr.finish(t)


# ------------------------------------------------------------------ redes, manchete e resumo

func _clause(ev: Dictionary, who: Array, rng: RandomNumberGenerator) -> String:
	var s := Scene.new()
	s.mem = ev
	s.d = ev.get("d", {}) if ev.get("d", {}) is Dictionary else {}
	if who.size() > 0:
		s.p1 = who[0]
	if who.size() > 1:
		s.p2 = who[1]
	s.flags["muitos"] = who.size() > 4
	s.flags["so0"] = who.is_empty()
	s.vals["lista"] = list(who.map(func(p: Variant) -> String: return "" if p == null else ("a " if p["sexo"] == "f" else "o ") + str(p["apelido"]))) if who.size() > 0 and who.size() < 7 else ""
	var key := "ev." + str(ev.get("tipo", ""))
	var t := _sub(key, s, rng) if Gr.pools.has(key) else ""
	return t if t != "" else _sub("ev.*", s, rng)


func _frame(ev: Dictionary, who: Array, star: int, rng: RandomNumberGenerator) -> RefCounted:
	var s := Scene.new()
	var tp := str(ev.get("tipo", ""))
	s.vals["ev"] = _clause(ev, who, rng)
	if not who.is_empty() and who.size() < 7:
		s.p1 = who[star]
		if who.size() > 1:
			s.p2 = who[1 - star] if star < 2 else who[0]
	for g: String in GROUPS:
		s.flags[g] = tp in GROUPS[g]
	s.flags["mau"] = tp in EV_BAD and star == 0
	s.flags["bom"] = tp in EV_GOOD and star == 0
	var h := fmod(float(ev.get("abs", 1200.0)), 1440.0) / 60.0
	s.vals["hora"] = "de madrugada" if h < 5.5 else ("logo cedo" if h < 9.0 else ("no meio da manhã" if h < 12.0 else ("no começo da tarde" if h < 15.0 else ("no fim da tarde" if h < 18.5 else ("à noite" if h < 22.0 else "tarde da noite")))))
	s.vals["nesta_parte"] = "nesta madrugada" if h < 5.5 else ("nesta manhã" if h < 12.0 else ("nesta tarde" if h < 18.5 else "nesta noite"))
	return s


func post(ev: Dictionary, profile: Variant, names: Array, rng: RandomNumberGenerator) -> String:
	if ev.get("d", {}).get("marco") == "palco": return ev.d.chamada
	if _ready_line(ev) != "":
		Acts.load_all()
		var l: Array = Acts.cat["posts"].get(str(ev["tipo"]).trim_prefix("livre_"), Acts.cat["posts"]["neutro"])
		return str(l[rng.randi() % l.size()]).replace("{t}", _ready_line(ev).trim_suffix("."))
	var tp := str(profile.get("tipo", profile.get("perfil", "casual"))) if profile is Dictionary else str(profile)
	var who := _names_of(ev, names)
	if who.size() >= 2 and ev.get("d", {}).has("marco"):
		var duo := [who[0].apelido, who[1].apelido]
		match ev.d.marco:
			"encontro":
				if tp in ["noticia", "notícia"] and not ev.d.lembranca:
					return "%s convidou %s para %s." % [duo[0], duo[1], ev.d.programa]
				return "%s pra %s: “%s”" % [duo[0], duo[1], ev.d.fala]
			"versao":
				if tp in ["noticia", "notícia"]: return "%s foi atrás de %s e ouviu “%s”" % [duo[0], duo[1], ev.d.fala]
				if ev.d.resposta == "recua": return "%s perguntou e %s voltou atrás. E agora?" % duo
				return "Na conversa de %s com %s teve um “%s” 👀" % [duo[0], duo[1], ev.d.fala]
			"reparo":
				if tp in ["noticia", "notícia"]: return "%s cumpriu o que disse e voltou a ajudar %s." % duo
				return ["Foi só um gesto, mas olha a diferença entre %s e %s agora.", "Será que %s tá fazendo isso por %s ou pela câmera?", "Até que enfim %s fez alguma coisa por %s."][rng.randi_range(0, 2)] % duo
			"recaida": return "De novo, %s? E pensar que %s deu outra chance." % duo
			"troca": return "%s lembrou de quem ajudou e retribuiu o favor de %s." % duo
			"chance": return "Será que %s e %s vão se entender dessa vez?" % duo
	var star := 0
	if profile is Dictionary and profile.has("quem"):
		for i in who.size():
			if int(who[i]["id"]) == int(profile["quem"]):
				star = i
	elif who.size() == 2 and rng.randf() < 0.35:
		star = 1
	if not Gr.pools.has("p." + tp):
		tp = {"fã": "fa", "notícia": "noticia"}.get(tp, "casual")
	var t := ""
	for k in 5:
		var s := _frame(ev, who, star, rng)
		t = _again(_one("p." + tp, s, rng, false), s)
		var h := t.hash()
		if t != "" and serial - int(recent.get(h, -WINDOW * 2)) > WINDOW:
			recent[h] = serial
			break
	return t


static func _again(t: String, s: RefCounted) -> String:
	## "Bia segurou até onde deu. A Bia chorou." vira "... Ela chorou."
	var ev: String = s.vals.get("ev", "")
	if s.p1 == null or ev == "":
		return t
	for p: Variant in [s.p1, s.p2]:
		if p == null:
			continue
		var n := Scene.nick(p)
		var f := str(p["sexo"]) == "f"
		var head := ("a " if f else "o ") + n + " "
		if not ev.begins_with(head) or ev.begins_with(head + "e "):
			continue
		var i := t.to_lower().find(ev.to_lower())
		if i > 0 and not (s.p1 != null and s.p2 != null and t.left(i).contains(Scene.nick(s.p1)) and t.left(i).contains(Scene.nick(s.p2))) and not t[i - 1] in "\"" and t.left(i).contains(n):
			var up := t[i] != t[i].to_lower()
			return t.left(i) + (("Ela" if f else "Ele") if up else ("ela" if f else "ele")) + t.substr(i + head.length() - 1)
	return t


static func _ready_line(ev: Dictionary) -> String:
	## Ação livre já vem com a frase pronta, porque é única.
	return str(ev["d"].get("manchete", "")) if ev.get("d") is Dictionary else ""


func headline(ev: Dictionary, names: Array, rng: RandomNumberGenerator) -> String:
	if ev.get("d", {}).get("marco") == "palco": return ev.d.chamada
	if _ready_line(ev) != "":
		return _ready_line(ev)
	return _one("manchete", _frame(ev, _names_of(ev, names), 0, rng), rng)


func recap(ev: Dictionary, names: Array, rng: RandomNumberGenerator) -> String:
	if ev.get("d", {}).get("marco") == "palco": return ev.d.chamada
	if _ready_line(ev) != "":
		return _ready_line(ev).trim_suffix(".") + "."
	var s := _frame(ev, _names_of(ev, names), 0, rng)
	return _again(_one("recap", s, rng), s)


# ------------------------------------------------------------------ apresentador

func _pres(d: Dictionary) -> RefCounted:
	var s := Scene.new()
	s.d = d
	var l: Array = d.get("lista", d.get("nomes", []))
	for k: Array in [["p", "p1"], ["a", "p1"], ["b", "p2"], ["p2", "p2"], ["alvo", "p2"]]:
		var v: Variant = d.get(k[0])
		if v is Object or v is Dictionary:
			_learn(v)
			if s.get(k[1]) == null:
				s.set(k[1], v)
		elif v is String and v != "" and s.get(k[1]) == null:
			s.set(k[1], _person(v))
	if s.p1 == null and str(d.get("nome", "")) != "":
		s.p1 = {"apelido": str(d["nome"]).get_slice(" ", 0), "sexo": str(d.get("sexo", _guess(str(d["nome"])))), "id": int(d.get("id", -1)), "cidade": d.get("cidade", ""), "profissao": d.get("profissao", ""), "bio": d.get("bio", {}), "traits": d.get("traits", {})}
	if s.p1 == null and l.size() == 1:
		s.p1 = _person(str(l[0]))
	s.vals["lista"] = list(l)
	s.vals["programa"] = programa
	s.vals["prova"] = str(d.get("prova", "resistência"))
	s.vals["premio"] = str(d.get("premio", "a liderança"))
	s.vals["dia"] = str(int(d["dia"])) if d.has("dia") else ""
	s.vals["dias"] = str(int(d.get("dias", d["dia"] if d.has("dia") else 0))) if d.has("dia") or d.has("dias") else ""
	s.vals["n"] = str(int(d["n"])) if d.has("n") else ""
	s.vals["pct"] = ""
	if d.has("pct"):
		var x := float(d["pct"])
		s.vals["pct"] = ("%.1f" % (x * 100.0 if x <= 1.0 else x)).replace(".", ",") + "%"
	return s


func presenter(kind: String, d: Dictionary, rng: RandomNumberGenerator) -> String:
	var s := _pres(d)
	match kind:
		"abertura": return Gr.finish(_sub("ap.abertura", s, rng) + " " + _sub("ap.abertura2", s, rng))
		"prova": return Gr.finish(_sub("ap.prova", s, rng) + " " + _sub("ap.prova2", s, rng))
		"eliminacao", "eliminado", "discurso": return _farewell(s, d, rng)
		"campeao":
			var t := [_sub("ca.abre", s, rng), _sub("ca.meio", s, rng), _sub("ca.meio", s, rng), _sub("ca.anuncio", s, rng), _sub("ca.fecho", s, rng)]
			return Gr.finish(" ".join(t.filter(func(x: String) -> bool: return x != "")))
	var key := "ap." + kind
	if kind.begins_with("zoa."):
		var z := _sub(key, s, rng) if Gr.pools.has(key) else ""
		return Gr.finish(z if z != "" else _sub("ap.zoa.*", s, rng))
	var r := _sub(key, s, rng) if Gr.pools.has(key) else ""
	return Gr.finish(r if r != "" else _sub("ap.*", s, rng))


func _farewell(s: RefCounted, d: Dictionary, rng: RandomNumberGenerator) -> String:
	## Discurso de 6 a 10 frases. Monta algumas versões e fica com a mais pessoal que cabe no tempo.
	var best := ""
	var bv := -99.0
	for k in 26:
		var r := _farewell_try(s, d, rng)
		if float(r[1]) > bv:
			bv = r[1]
			best = r[0]
		if bv >= 2.8 or k > 9 and bv >= 1.0:
			break
	return best


func _farewell_try(s: RefCounted, d: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pid := int(Scene.val(s.p1, "id", -1))
	var bits: Array[String] = []
	var real := 0
	var seen := {}
	var facts: Array = (d.get("fatos", d.get("facts", [])) as Array).duplicate()
	for i in range(facts.size() - 1, 0, -1):
		if rng.randf() < 0.4:
			var x: Variant = facts[i]
			facts[i] = facts[i - 1]
			facts[i - 1] = x
	for f: Dictionary in facts:
		if bits.size() >= 2:
			break
		var tp := str(f.get("tipo", ""))
		var q: Array = f.get("quem", [])
		if seen.has(tp) or not Gr.pools.has("el.fato." + tp) or not q.is_empty() and q.size() < 5 and not pid in q:
			continue
		# atos têm autor: só entram na história de quem fez (ou de quem sofreu)
		if tp in ["exclusao", "voto_contra"]:
			if q.size() > 1 and int(q[1]) != pid:
				continue
		elif not tp in ["briga", "beijo", "casal", "alianca", "pazes", "paredao", "festa", "termino"] and not q.is_empty() and int(q[0]) != pid:
			continue
		seen[tp] = true
		var fs := _pres(d)
		fs.p2 = null
		var nm: Array = f.get("nomes", [])
		for i in mini(q.size(), nm.size()):
			if int(q[i]) != pid and fs.p2 == null and q.size() < 5:
				fs.p2 = _person(str(nm[i]), int(q[i]))
		var t := _sub("el.fato." + tp, fs, rng)
		if t != "":
			bits.append(t)
			real += 1
	while bits.size() < 2:
		bits.append(_sub("el.fato.*", s, rng))
	var pl := _sub("el.placar", s, rng)
	var an := _sub("el.anuncio", s, rng)
	var tail := [_sub("el.virada", s, rng), pl + " " + (Gr.cap(an) if pl.ends_with(".") else an), _sub("el.fecho", s, rng)]
	var opening := _sub("el.abre", s, rng)
	var n := sentences(" ".join([opening] + bits + tail))
	var opt := {}
	var order := ["origem", "traco"] if rng.randf() < 0.5 else ["traco", "origem"]
	order.append("tema")
	for k: String in order:
		var t := _sub("el." + k, s, rng)
		var m := sentences(t)
		if t != "" and n + m <= 10:
			opt[k] = t
			n += m
	var all: Array = [opening]
	for k: String in ["tema", "origem"]:
		if opt.has(k):
			all.append(opt[k])
	if not opt.has("origem") and not bits[0].begins_with("Quando"):
		bits[0] = ["Quem sai hoje ", "A pessoa que sai hoje ", "Eu tô falando de alguém que "][rng.randi() % 3] + Gr.uncap(bits[0])
	all.append_array(bits)
	if opt.has("traco"):
		all.append(opt["traco"])
	var pts := real * 0.6 + opt.size() + (1.0 if opt.has("origem") else 0.0) - maxf(0.0, n - 10) * 3.0
	return [Gr.finish(" ".join(all + tail)), pts]


static func sentences(t: String) -> int:
	return Gr.rx("[.!?]+(\\s|$)").search_all(t).size()


# ------------------------------------------------------------------ texto do jogador

func parse(text: String, names: Array) -> Dictionary:
	return Parse.run(text, names)
