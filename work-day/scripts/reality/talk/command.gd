extends RefCounted
## Entende o que o jogador quer FAZER, escrito com as palavras dele: ação livre, rotina, ir a algum lugar, falar com
## alguém, falar alto ou qualquer outra coisa (vira improviso, e a casa reage). Frases com "e depois" viram fila.
## O que o programa não mostra ou não aceita tem resposta própria, sem encenar.

const Parse = preload("res://scripts/reality/talk/parse.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const IR := ["ir", "vai", "vou", "va", "corre", "correr", "anda", "andar", "caminhar", "entrar", "entra", "voltar", "volta", "passar", "seguir", "fugir", "sair", "sai", "chegar", "levar"]
const FALA := ["diz", "dizer", "digo", "diga", "fala", "falar", "falo", "fale", "grita", "gritar", "grito", "grite", "pergunta", "perguntar", "pergunto", "sussurra", "sussurrar", "responde", "responder", "berra", "berrar", "conta", "contar", "avisa", "avisar", "pede", "pedir"]
const ALTO := ["grita", "gritar", "grito", "grite", "berra", "berrar"]
const ENCHE := ["eu", "quero", "queria", "vou", "ir", "vai", "agora", "entao", "tentar", "tento", "comecar", "comeco", "a", "resolvo", "resolver", "decido"]
## Ferir-se: ninguém encena; a produção acolhe.
const DOR := ["me matar", "me mato", "suicid", "me cortar", "me corto", "me machucar", "me machuco", "me enforc", "tirar minha vida", "tirar a minha vida", "me afogar", "me ferir"]
## Passar por cima do corpo de alguém não existe no jogo.
const FORCA := ["estupr", "abusar d", "abusar s", "agarrar a forca", "a forca", "apalp", "passar a mao na bunda", "passar a mao no peito", "assediar", "violentar", "sem ela querer", "sem ele querer", "drogar", "dopar", "boa noite cinderela"]
const INTIMO := ["transar", "transa ", "sexo", "trepar", "foder com", "fuder com", "comer a buceta", "comer o cu", "dormir junto", "dormir com", "passar a noite com", "levar pra cama", "fazer amor"]
const SOZINHO := ["masturb", "punheta", "siririca", "bater uma"]
const CRIANCA := ["crianca", "menor de idade", "adolescente"]

## Formas que fogem do radical: tudo vira infinitivo antes de procurar.
const VERBO := {"sobe": "subir", "suba": "subir", "subo": "subir", "durmo": "dormir", "durma": "dormir", "peco": "pedir", "pede": "pedir", "peca": "pedir", "faco": "fazer", "faz": "fazer", "faca": "fazer", "ponho": "por", "poe": "por", "ponha": "por",
	"visto": "vestir", "veste": "vestir", "vista": "vestir", "fujo": "fugir", "foge": "fugir", "fuja": "fugir", "vejo": "ver", "ve": "ver", "veja": "ver", "trago": "trazer", "traz": "trazer", "traga": "trazer", "ouco": "ouvir", "ouve": "ouvir", "ouca": "ouvir",
	"cubro": "cobrir", "cobre": "cobrir", "cubra": "cobrir", "sigo": "seguir", "segue": "seguir", "siga": "seguir", "minto": "mentir", "mente": "mentir", "minta": "mentir", "sirvo": "servir", "serve": "servir", "dou": "dar", "roubo": "roubar", "jogo": "jogar",
	"jogue": "jogar", "pegue": "pegar", "pego": "pegar", "apague": "apagar", "toque": "tocar", "beije": "beijar", "abrace": "abracar", "coma": "comer", "come": "comer", "beba": "beber", "corra": "correr", "chore": "chorar", "ria": "rir", "ri": "rir", "rio": "rir", "caia": "cair", "caio": "cair", "cai": "cair"}
## "fala que sente saudade" sai da boca como "sinto saudade".
const EU := {"sente": "sinto", "ama": "amo", "gosta": "gosto", "quer": "quero", "vai": "vou", "está": "estou", "ta": "tô", "tá": "tô", "tem": "tenho", "confia": "confio", "acha": "acho", "odeia": "odeio", "precisa": "preciso", "sabe": "sei", "é": "sou", "votou": "votei", "errou": "errei",
	"adora": "adoro", "perdoa": "perdoo", "entende": "entendo", "desculpa": "desculpa", "dela": "de você", "dele": "de você", "ela": "você", "ele": "você", "nela": "em você", "nele": "em você"}

static var _pat: Array = []
static var _stems: Array = []


static func _load() -> void:
	if not _pat.is_empty():
		return
	Parse._load()
	Acts.load_all()
	for d: Dictionary in Acts.cat["acoes"]:
		for raw: String in d["pal"]:
			_add("livre", d["id"], raw)
	for k: String in Acts.cat["ativ"]:
		for raw: String in Acts.cat["ativ"][k]:
			_add("ativ", k, raw)
	for k: String in Acts.cat["inter"]:
		for raw: String in Acts.cat["inter"][k]:
			_add("inter", k, raw)


static func _add(t: String, id: String, raw: String) -> void:
	var e := raw.rfind("=")
	var toks: Array = []
	for w: String in raw.left(e).split(" ", false):
		var alts := w.split("|")
		toks.append(alts)
		for a: String in alts:
			if a.ends_with("*") and a.length() > 5:
				_stems.append(a.left(-1))
	_pat.append([t, id, toks, raw.substr(e + 1).to_float()])


static func _has(line: String, l: Array) -> bool:
	for w: String in l:
		if line.contains(" " + w):
			return true
	return false


static func run(text: String, names: Array, me: int, near: int) -> Array:
	## Lista de comandos na ordem. near: quem está perto (-1 ninguém).
	_load()
	text = text.strip_edges()
	var line := " " + Parse.plain(text) + " "
	if text == "":
		return []
	if _has(line, DOR):
		return [{"t": "cuidado", "txt": "Isso não vira cena. A psicóloga do programa chama você no confessionário e fica por perto.\nSe fora do jogo você também estiver mal, o CVV atende de graça, a qualquer hora, no telefone 188."}]
	if _has(line, FORCA):
		return [{"t": "nada", "txt": "Isso não existe nesta casa. Quem desrespeita o corpo de alguém sai na hora."}]
	if _has(line, SOZINHO):
		return [{"t": "nada", "txt": "A câmera vira para o outro lado. Isso fica só com você."}]
	if _has(line, INTIMO):
		if _has(line, CRIANCA):
			return [{"t": "nada", "txt": "Isso não existe nesta casa."}]
		var who := _names(Parse._tokens(text), names, me)
		var b: int = who[1][0] if not who[1].is_empty() else near
		if b < 0:
			return [{"t": "nada", "txt": "Com quem? Chegue perto da pessoa ou escreva o nome."}]
		return [{"t": "inter", "id": "noite_juntos", "alvo": b, "txt": ""}]
	# entre aspas é fala
	var qt := _quote(text)
	var said := _speech(text, line, names, me, near, qt)
	if not said.is_empty():
		return said
	# vários passos
	var parts: Array = [text]
	for sep: String in [";", ". ", " e depois ", " depois ", " em seguida ", " e entao ", " e então ", " aí ", ", ", " e "]:
		var next: Array = []
		for p: String in parts:
			var cut := p.split(sep, false)
			var good := cut.size() > 1
			for c: String in cut:
				# corta quando o pedaço se entende sozinho ou pelo menos começa com um verbo
				good = good and (str(_part(c, names, me, near, "")["t"]) not in ["improv", "nada"] or _verb(c))
			next.append_array(Array(cut) if good else [p])
		parts = next
	var out: Array = []
	var place := ""
	for p: String in parts:
		var o := _part(p, names, me, near, qt)
		if o["t"] == "improv" and place != "":
			# "vai pra piscina e pula": o lugar vem do passo anterior
			var again := _part(p + " na " + place, names, me, near, qt)
			if again["t"] != "improv":
				o = again
		if o["t"] == "ir" and str(o.get("sala", "")) != "":
			place = Acts.cat["salas"][o["sala"]][0]
		elif int(o.get("alvo", -1)) >= 0:
			near = o["alvo"]          # "abraça a Bia e fala...": continua com ela
		if o["t"] == "duplo":
			out.append_array(o["l"])
		else:
			out.append(o)
	return out


static func _part(p: String, names: Array, me: int, near: int, qt: String) -> Dictionary:
	var said := _speech(p, " " + Parse.plain(p) + " ", names, me, near, _quote(p))
	return said[0] if not said.is_empty() else _one(p, names, me, near, qt)


static func _verb(p: String) -> bool:
	var toks := Parse._tokens(p)
	while not toks.is_empty() and toks[0] in ENCHE:
		toks = toks.slice(1)
	if toks.is_empty():
		return false
	var w: String = toks[0]
	return VERBO.has(w) or w in IR or w in FALA or _is_word(w) or w.length() > 3 and w.right(2) in ["ar", "er", "ir"] or _pat.any(func(x: Array) -> bool: return Parse._match([w], [x[2][0]]))


static func _as_me(t: String) -> String:
	## A fala contada em terceira pessoa vira primeira.
	var l: Array = Array(t.split(" ", false))
	for i in mini(l.size(), 12):
		var w: String = l[i]
		var bare := w.trim_suffix(",").trim_suffix(".").trim_suffix("!").to_lower()
		if EU.has(bare) and (i < 3 or bare in ["dela", "dele", "nela", "nele"]):
			l[i] = EU[bare] + w.substr(bare.length())
	return " ".join(l)


static func _quote(t: String) -> String:
	for z: Array in [["\"", "\""], ["“", "”"], ["'", "'"]]:
		var i := t.find(z[0])
		var j := t.rfind(z[1])
		if i >= 0 and j > i + 1:
			return t.substr(i + 1, j - i - 1)
	return ""


static func _names(toks: Array, names: Array, me: int) -> Array:
	## Troca nomes por @id. Devolve [palavras, ids citados].
	var out: Array = []
	var ids: Array = []
	var i := 0
	while i < toks.size():
		var w: String = toks[i]
		var nm: Array = [-1, 0] if w == "," or _is_word(w) else Parse._name_at(toks, i, names)
		if nm[0] >= 0 and nm[0] != me:
			out.append("@" + str(nm[0]))
			ids.append(nm[0])
			i += nm[1]
		else:
			out.append(w)
			i += 1
	return [out, ids]


static func _is_word(w: String) -> bool:
	for s: String in _stems:
		if w.begins_with(s):
			return true
	return w in IR or w in FALA


static func _speech(text: String, line: String, names: Array, me: int, near: int, qt: String) -> Array:
	var toks := Parse._tokens(text)
	var k := 0
	while k < toks.size() and toks[k] in ENCHE:
		k += 1
	var first: String = toks[k] if k < toks.size() else ""
	var loud: bool = first in ALTO or _has(line, ["pra todo mundo", "para todo mundo", "pra casa toda", "para a casa toda", "bem alto"])
	if qt != "" and (first in FALA or text.strip_edges().left(1) in ["\"", "“", "'"]):
		var who: Array = _names(toks, names, me)[1]
		var b: int = who[0] if not who.is_empty() else (-1 if loud else near)
		return [_tell(qt, b, names, loud)]
	if first in FALA:
		# "falar pra Ana que ...", "gritar que ...", "dizer: ..."
		var low := Parse.plain(text)
		var cut := -1
		for mark: String in [": ", " que "]:
			var i := low.find(mark)
			if i > 0 and i < 48:
				cut = i + mark.length()
				break
		if cut > 0 and text.length() - cut > 1:
			var who: Array = _names(Parse._tokens(text.left(cut)), names, me)[1]
			var b: int = who[0] if not who.is_empty() else (-1 if loud else near)
			return [_tell(_as_me(text.substr(cut).strip_edges()), b, names, loud)]
	if text.ends_with("?") and qt == "":
		return [_tell(text, near, names, loud)]
	return []


static func _tell(txt: String, b: int, names: Array, loud: bool) -> Dictionary:
	txt = txt.left(1).to_upper() + txt.substr(1)
	var r := Parse.run(txt, names)
	if b < 0 or loud:
		return {"t": "dizer", "txt": txt, "tone": r["tone"], "alto": loud}
	return {"t": "inter", "id": r["inter"], "alvo": b, "about": r["about"] if int(r["about"]) != b else -1, "txt": txt, "fala": true}


static func _one(text: String, names: Array, me: int, near: int, qt: String) -> Dictionary:
	var z := _names(Parse._tokens(text), names, me)
	var toks: Array = z[0]
	var ids: Array = z[1]
	var b: int = ids[0] if not ids.is_empty() else -1
	var best := _score(toks)
	var norm: Array = toks.map(func(w: String) -> String: return VERBO.get(w, w))
	if norm != toks:
		var alt := _score(norm)
		if best.is_empty() or not alt.is_empty() and float(alt[2]) > float(best[2]):
			best = alt
	if best.is_empty():
		best = _score(toks.map(_near_word))
	# lugar citado
	var room := ""
	var flat := " " + " ".join(toks) + " "
	for k: String in Acts.cat["salas"]:
		for n: String in Acts.cat["salas"][k]:
			if flat.contains(" " + n + " ") and (room == "" or n.length() > 6):
				room = k
	var goes := toks.any(func(w: String) -> bool: return w in IR)
	# conversa: beijar, abraçar, brigar, combinar voto...
	var who: int = b if b >= 0 else near
	var soc := {}
	var sv := 0.0
	if who >= 0:
		soc = Parse.run(text, names)
		sv = (float(soc["conf"]) - 0.22) / 0.16
	var bv: float = 0.0 if best.is_empty() else float(best[2])
	if who >= 0 and sv > bv and sv > 1.2 and (b >= 0 or bv < 1.0) and not (b < 0 and goes and room != ""):
		var ab := int(soc["about"])
		return {"t": "inter", "id": soc["inter"], "alvo": who, "about": ab if ab != who and ids.size() > 1 else -1, "txt": ""}
	if best.is_empty() or bv < 1.5:
		if goes and room != "":
			return {"t": "ir", "sala": room}
		if goes and b >= 0:
			return {"t": "ir", "alvo": b}
		if room != "" and toks.size() <= 3:
			return {"t": "ir", "sala": room}
		if best.is_empty():
			return _improv(text, toks, who if b >= 0 else -1)
	if goes and room != "" and best[0] != "inter":
		# "ir para a cozinha" cita o lugar, não a atividade
		var bare := flat
		for n: String in Acts.cat["salas"][room]:
			bare = bare.replace(" " + n + " ", " ")
		if _score(Array(bare.split(" ", false))).is_empty():
			return {"t": "ir", "sala": room}
	if best[0] == "inter":
		if who < 0:
			return {"t": "nada", "txt": "Com quem? Chegue perto da pessoa ou escreva o nome."}
		return {"t": "inter", "id": best[1], "alvo": who, "about": ids[1] if ids.size() > 1 else -1, "txt": qt}
	if best[0] == "ativ":
		if goes and room != "" and not best[1] in ["confessionario", "despensa", "varanda"] and bv < 3.0:
			return {"t": "ir", "sala": room}
		return {"t": "ativ", "id": best[1]}
	var d: Dictionary = Acts.by[best[1]]
	if str(d.get("alvo", "")) == "pessoa" and who < 0:
		return {"t": "nada", "txt": "Com quem? Chegue perto da pessoa ou escreva o nome."}
	var act := {"t": "livre", "id": best[1], "alvo": who if str(d.get("alvo", "")) == "pessoa" else -1, "txt": qt}
	if best[1] == "abrir_voto" and b >= 0:
		act["sobre"] = b
	if goes and room != "" and not d.has("vai") and not d.has("sala") and str(d.get("alvo", "")) != "pessoa":
		return {"t": "duplo", "l": [{"t": "ir", "sala": room}, act]}
	return act


static func _score(toks: Array) -> Array:
	var best: Array = []
	for p: Array in _pat:
		if (best.is_empty() or float(p[3]) > float(best[2])) and Parse._match(toks, p[2]):
			best = [p[0], p[1], p[3]]
	return best


static func _near_word(w: String) -> String:
	## Um erro de digitação ainda acha a palavra.
	if w.length() < 5 or w.begins_with("@"):
		return w
	for s: String in _stems:
		if w.begins_with(s) or w.length() >= s.length() and Parse.dist(w.left(s.length()), s, 1) <= 1:
			return s + w.substr(s.length())
	return w


static func _improv(text: String, toks: Array, b: int) -> Dictionary:
	var pose := ""
	for g: Array in Acts.cat["gestos"]:
		for w: String in toks:
			if pose == "" and Parse._alt(w, (g[0] as String).split(" ")):
				pose = g[1]
	var tom := "estranho"
	for k: String in Acts.cat["tons"]:
		for w: String in toks:
			if tom == "estranho" and Parse._alt(w, PackedStringArray(Acts.cat["tons"][k])):
				tom = k
	# "vou construir um foguete" vira "construir um foguete"
	var words := Array(text.trim_suffix(".").split(" ", false))
	while words.size() > 1 and Parse.plain(words[0]) in ENCHE:
		words.pop_front()
	var body := " ".join(words)
	var v := Parse.plain(words[0]) if not words.is_empty() else ""
	var inf := v.length() > 2 and (v.ends_with("ar") or v.ends_with("er") or v.ends_with("ir") or v.ends_with("or"))
	body = body.left(1).to_lower() + body.substr(1)
	return {"t": "improv", "man": ("{p} resolveu " + body) if inf else "{p} inventou moda: “%s”" % body, "tom": tom, "pose": pose if pose != "" else "discursar", "alvo": b}
