class_name Orders
extends RefCounted
## Entende um pedido em texto livre ("chama a Bia pra mim", "avisa o Beto que a reunião mudou",
## "vai lá na copa e me traz uma água") e decide se a pessoa topa. Conteúdo em
## data/ia/papo/ordens.json; o corpo da tarefa roda em scripts/sim/errands.gd.

static var data: Dictionary = {}
static var _phrases: Array = []      # [frase, ordem], da mais longa para a mais curta

const TELL := ["avisar", "falar", "dizer", "contar", "perguntar", "agradecer", "elogiar", "xingar", "cumprimentar", "parabenizar", "abracar", "beijar", "cobrar", "ameacar", "pedir", "mandar", "passar", "dar", "entregar"]


static func boot() -> void:
	if not data.is_empty():
		return
	Language.boot()
	data = DB._read("ia/papo/ordens.json", {})
	data.ordens.append_array(DB._read("ia/papo/telas.json", {}).ordens)
	for o: Dictionary in data.ordens:
		for p: String in o.get("frases", []):
			_phrases.append([p, o])
	_phrases.sort_custom(func(a: Array, b: Array) -> bool: return a[0].length() > b[0].length())


## Ordem reconhecida numa oração: {order, x, inf, alvo, lugar, message} ou {}.
static func read(f: Dictionary, sim: OfficeSim, me: String) -> Dictionary:
	boot()
	if f.get("neg", false) and f.act == "ordem":
		return {}
	var others: Array = f.ids.filter(func(id: String) -> bool: return id != me)
	var text := " " + str(f.norm) + " "
	var out := {"x": thing(f), "inf": infinitive(f), "alvo": others[0] if not others.is_empty() else "", "lugar": "", "message": {}, "f": f}
	for row: Array in _phrases:
		if text.contains(" " + row[0] + " "):
			if row[1].get("alvo", false) and out.alvo == "":
				continue
			out.order = row[1]
			return out
	var verb := str(f.verb)
	# "pede ajuda ao Bob" é sobre o trabalho da própria pessoa: a revisão entre colegas cuida disso.
	if verb == "" or verb == "pedir" and (text.contains(" ajuda ") or text.contains(" opiniao ") or text.contains(" apoio ")):
		return {}
	var best := {}
	var top := 0.0
	for o: Dictionary in data.ordens:
		var s := 0.0
		if not verb in o.get("v", []):
			continue
		if o.get("alvo", false):
			if out.alvo == "":
				continue
			if o.get("mensagem", false):
				# "fala pro Beto que...": precisa de um destinatário depois do verbo.
				s = 2.2 if verb in ["avisar", "falar", "dizer", "contar", "perguntar", "agradecer", "elogiar", "xingar", "cumprimentar", "parabenizar", "cobrar", "ameacar"] else 1.4
				if verb in ["mandar", "pedir"] and _comes(f):
					s = 1.0
			else:
				s = 2.0
				if o.id == "chamar" and verb in ["mandar", "pedir"] and not _comes(f):
					s = 0.0
				if o.id == "chamar" and verb in ["buscar", "trazer"] and f.get("core_tok", {}).get("pos", "") != "nome":
					s = 0.0
		elif o.get("n", []).has(f.core) or _any(f, o.get("n", [])):
			s = 2.0
		elif not (o.get("c", []) as Array).is_empty() and _shares(f, o.c):
			s = 1.6
		elif o.get("so_v", false):
			s = 1.2 if f.obj.is_empty() or f.core == "" else 0.9
		elif o.id == "ligar" and not f.obj.is_empty():
			s = 1.0
		if s > top:
			top = s
			best = o
	if best.is_empty():
		return {}
	if best.get("lugar", false):
		out.lugar = place_in(text, sim)
		if out.lugar == "":
			return {}
	if best.id == "ligar" and out.alvo != "":
		return {}
	out.order = best
	if best.get("mensagem", false):
		out.message = message(f, out.alvo)
	return out


## O que foi pedido, sem o "pra mim" nem o "pra galera".
static func thing(f: Dictionary) -> String:
	var short: Dictionary = f.duplicate()
	for i in range(1, f.obj.size()):
		if f.obj[i].n in ["para", "a", "ao", "aos", "comigo"]:
			short.obj = f.obj.slice(0, i)
			break
	return Clause.noun_phrase(short, 5)


## "manda o Beto vir aqui" é chamar; "manda um abraço pro Beto" é recado.
static func _comes(f: Dictionary) -> bool:
	for t: Dictionary in f.toks:
		if t.n in ["vir", "venha", "vem", "aqui", "ca", "subir", "descer", "entrar"] or (t.n == "sala" and "minha" in f.norm):
			return true
	return false


static func _any(f: Dictionary, list: Array) -> bool:
	for t: Dictionary in f.toks.slice(int(f.get("rest", 0))):
		if t.n in list or str(t.n).trim_suffix("s") in list:
			return true
	return false


static func _shares(f: Dictionary, cats: Array) -> bool:
	for t: Dictionary in f.obj:
		for c: String in t.get("noun", {}).get("cats", []):
			if c in cats:
				return true
	return false


static func place_in(text: String, sim: OfficeSim) -> String:
	if sim == null:
		return ""
	for w: String in Answers.PLACES:
		if text.contains(w):
			var r := Answers.place(sim, Answers.PLACES[w])
			if r != "":
				return r
	for r: String in sim.layout.rooms:
		if text.contains(Language.strip(sim.layout.room_name(r))):
			return r
	return ""


## Infinitivo com o complemento: "plantar uma árvore". Serve para ordem que ninguém previu.
static func infinitive(f: Dictionary) -> String:
	if f.verb == "":
		return ""
	var inf := str(Language.conj(f.verb, "inf"))
	if inf == "":
		inf = f.verb
	var tail := Clause.flip(f.obj) if f.obj.size() <= 8 else Clause.noun_phrase(f, 5)
	return (inf + " " + tail).strip_edges()


## O recado dentro da ordem: {kind: diz|pergunta|gesto, text (como o chefe diria à pessoa), quote}.
static func message(f: Dictionary, target: String) -> Dictionary:
	var toks: Array = f.toks
	var verb := str(f.verb)
	var cut := -1
	var kind := "pergunta" if verb == "perguntar" else "diz"
	var seen := false
	for i in toks.size():
		var t: Dictionary = toks[i]
		if t.get("id", "") == target:
			seen = true
			continue
		if seen and (t.n in ["que", "se", "para"] or t.pos == "qu"):
			cut = i + (0 if t.pos == "qu" and t.n != "que" else 1)
			break
	var body: Array = toks.slice(cut) if cut > 0 else []
	if body.is_empty():
		var gift := {"elogiar": "você tá mandando muito bem", "agradecer": "obrigado pelo seu trabalho", "parabenizar": "parabéns pelo trabalho", "xingar": "você é um incompetente",
			"cobrar": "cadê aquela entrega?", "ameacar": "melhora ou vai ter consequência", "cumprimentar": "bom dia", "abracar": "um abraço", "beijar": "um beijo", "avisar": "o chefe quer falar com você"}
		if gift.has(verb):
			return {"kind": verb, "text": gift[verb], "quote": gift[verb]}
		if verb in ["dar", "mandar", "entregar", "passar"] and f.core in ["abraco", "beijo", "parabens", "bronca", "recado", "oi", "elogio"]:
			var said: String = {"abraco": "um abraço do chefe", "beijo": "um beijo do chefe", "parabens": "parabéns pelo trabalho", "bronca": "você precisa melhorar", "recado": "o chefe quer falar com você", "oi": "o chefe mandou um oi", "elogio": "você tá mandando muito bem"}[f.core]
			return {"kind": f.core, "text": said, "quote": said}
		return {"kind": "falar", "text": "o chefe quer falar com você", "quote": "o chefe quer falar com você"}
	# "que ele tá demitido" -> "você tá demitido"; "se ela gosta de mim" -> "você gosta de mim?"
	var out := PackedStringArray()
	for i in body.size():
		var t: Dictionary = body[i]
		if t.pos == "." or t.pos == "riso":
			continue
		if t.n in ["ele", "ela"] or t.get("id", "") == target:
			if t.get("id", "") == target and not out.is_empty() and out[-1] in ["o", "a"]:
				out.remove_at(out.size() - 1)
			out.append("você")
		elif t.n in ["dele", "dela"]:
			out.append("seu")
		else:
			out.append(Language.spell(t))
	var said := " ".join(out).strip_edges()
	if cut > 0 and toks[cut - 1].n == "para" and not body[0].pos in ["ps"]:
		said = "é pra você " + said
	return {"kind": kind, "text": said + ("?" if kind == "pergunta" else ""), "quote": said}


# ------------------------------------------------------------------ topa ou não

## "sim", "mal" (vai contrariado), "nao", "etica", "perigo", "assedio" ou "ocupado".
static func decide(e: Employee, order: Dictionary, f: Dictionary, post: Dictionary, sim: OfficeSim = null) -> String:
	boot()
	if order.has("recusa"):
		return order.recusa
	var a: Dictionary = data.aceite
	var s := float(a.base) + e.v("respeito") * float(a.respeito) + e.v("medo") * float(a.medo) + e.v("simpatia") * float(a.simpatia) + e.t("lealdade") * float(a.lealdade) \
		+ e.v("humor") * float(a.humor) + float(post.raiva) * float(a.raiva) + e.v("estresse") * float(a.estresse) + e.t("orgulho") * float(a.orgulho)
	s += float(a.educado) if f.get("polite", false) or "por favor" in str(f.norm) else 0.0
	s -= float(order.get("custo", 0.1))
	s -= e.t("etica") * float(order.get("etica", 0.0))
	s -= float(order.get("timidez", 0.0)) * (1.0 - e.t("sociabilidade") * 0.7 - e.t("excessos") * 0.5)
	s -= float(order.get("humilha", 0.0)) * (0.5 + e.t("orgulho"))
	s -= float(order.get("contato", 0.0)) * (0.8 - e.v("simpatia"))
	# Um grão fixo por dia: a pessoa não muda de ideia porque você repetiu a frase.
	s += (Tastes.roll(e, "topa|%s|%d" % [order.get("id", ""), sim.day if sim != null else 0]) - 0.5) * 0.16
	var cut := float(a.corte)
	if s >= cut + float(a.margem):
		return "sim"
	if s >= cut:
		return "mal" if order.has("mal") or order.has("passos") else "sim"
	if float(order.get("etica", 0.0)) > 0.5:
		return "etica"
	return "nao"
