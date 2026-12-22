class_name FreeTalk
extends RefCounted
## Conversa sem roteiro. Lê qualquer mensagem por orações (Clause), descobre o que ela quer dizer
## (pergunta, ordem, relato, opinião, convite, oferta, desejo...) e responde com o que é verdade
## para aquela pessoa: gostos (Tastes), vida e escritório (Answers), pedidos que viram tarefa
## (Orders + Errands). `plan` só pensa; `commit` grava a memória e aplica os efeitos. O sistema
## antigo (Dialogue) continua dono dos temas com regra própria: demissão, entrevista, jantar...

const FILES := {"say": "falas", "events": "relatos", "show": "repertorio", "news": "intrigas"}
const POSITIVE := ["feliz", "divertida"]
## Intenções antigas dirigidas à pessoa. Só valem se alguma oração fala dela.
const DIRECTED := ["demitir", "promover", "dar_aumento", "dar_bonus", "cortar_salario", "ameacar", "xingar", "humilhar", "folga", "pedir_hora_extra", "mandar_trabalhar",
	"cobrar", "flertar", "sair_junto", "convidar_reservado", "terminar", "elogiar", "elogiar_publico", "pedir_cafe", "dar_tarefa", "confrontar", "consolar"]
const CANON := {"mandar_cafe": "busca um café pra mim", "mandar_trabalhar": "volta ao trabalho", "folga": "pode ir pra casa mais cedo", "hora_extra": "preciso que você faça hora extra hoje", "mandar_rh": "vai ao RH"}
const FAV := {"filme": "filme", "serie": "serie", "seriado": "serie", "musica": "musica", "banda": "musica", "cantor": "musica", "comida": "comida", "prato": "comida", "doce": "doce", "sobremesa": "doce", "bebida": "bebida", "fruta": "fruta",
	"cor": "cor", "animal": "animal", "bicho": "animal", "lugar": "lugar", "estacao": "estacao", "dia": "dia", "esporte": "esporte", "jogo": "jogo", "livro": "livro", "numero": "numero", "pais": "pais", "materia": "materia", "profissao": "profissao", "objeto": "objeto", "horario": "time_dia"}

static var banks: Dictionary = {}

var rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null
var household: Dictionary = {}      # nome sem acento -> id, quando a conversa é em casa
var day_of := 1
var boss_fem := false


static func boot() -> void:
	if banks.is_empty():
		Tastes.boot()
		Answers.boot()
		Orders.boot()
		Heat.boot()
		for k: String in FILES:
			banks[k] = DB._read("ia/papo/%s.json" % FILES[k], {})


func setup(s: OfficeSim, seed := 0) -> void:
	_office = weakref(s) if s != null else null
	rng.seed = hash("papo|%d" % seed)


static func memo(e: Employee) -> Dictionary:
	if not e.mente.has("papo"):
		e.mente.papo = {"dia": 0, "tema": "", "ask": {}, "porque": "", "fatos": [], "ditas": {}, "ultima": 0, "alvo": "", "sug": [], "turnos": 0, "vez": 0, "clima": 0.0, "foras": 0, "cortes": 0}
	return e.mente.papo


## Clima entre a pessoa e o jogador, 0..100. Cai de um dia para o outro.
func heat(e: Employee) -> float:
	var m := memo(e)
	return clampf(float(m.get("clima", 0.0)) - Heat.DAY_FADE * maxi(0, _today() - int(m.dia)), 0.0, 100.0)


func _today() -> int:
	return sim.day if sim != null else day_of


func _names(e: Employee) -> Dictionary:
	var out := household.duplicate()
	if sim != null:
		for o: Employee in sim.staff:
			if o.gone():
				continue
			_add_name(out, o)
	out.merge(_add_name({}, e), true)
	return out


## Nome e apelido, sem o tratamento: "Dr. Otávio" responde por "otavio".
static func _add_name(out: Dictionary, o: Employee) -> Dictionary:
	for full: String in [o.apelido, o.nome]:
		for part: String in Language.strip(full).replace(".", " ").split(" ", false):
			if part in Clause.TITLES or part.length() < 3:
				continue
			if not out.has(part):
				out[part] = o.id
			break
	return out


func _who(id: String) -> Employee:
	return sim.by_id.get(id) if sim != null else null


# ------------------------------------------------------------------ escolher e montar a fala

static func warmth(e: Employee, post: Dictionary) -> String:
	if float(post.raiva) > 0.42 or e.v("simpatia") < 0.3:
		return "-"
	if e.v("simpatia") > 0.6 and float(post.raiva) < 0.25:
		return "+"
	return ""


## Uma fala da lista que combina com o tom da pessoa, sem repetir as últimas usadas.
func choose(list: Array, e: Employee, post: Dictionary, key: String) -> String:
	if list.is_empty():
		return ""
	var warm := warmth(e, post)
	var loud := e.t("sociabilidade") * 0.6 + e.t("excessos") * 0.5 > 0.52 and warm != "-"
	var good: Array = []
	var plain: Array = []
	for i in list.size():
		var s := str(list[i])
		var mark := s.left(1)
		if mark in ["+", "-", "!", "*"]:
			if mark == warm or (mark == "!" and loud) or (mark == "*" and e.caso):
				good.append(i)
		else:
			plain.append(i)
	var used: Array = memo(e).ditas.get_or_add(key, [])
	var pool: Array = good if not good.is_empty() and (plain.is_empty() or rng.randf() < (0.72 if warm == "-" else 0.42)) else plain
	if pool.is_empty():
		pool = good if not good.is_empty() else range(list.size())
	var fresh := pool.filter(func(i: int) -> bool: return not i in used)
	if fresh.is_empty():
		var other: Array = (plain if pool == good else good).filter(func(i: int) -> bool: return not i in used)
		if not other.is_empty():
			fresh = other
		else:
			used.clear()
			fresh = pool
	var pick: int = fresh[rng.randi() % fresh.size()]
	used.append(pick)
	if used.size() > 6:
		used.pop_front()
	return str(list[pick]).lstrip("+-!*")


func say(key: String, e: Employee, post: Dictionary, x := {}) -> String:
	return fill(choose(banks.say.get(key, []), e, post, key), x)


func source_line(got: Dictionary, e: Employee, post: Dictionary, x := {}) -> String:
	var all := x.duplicate()
	all.merge(got.x, true)
	return fill(choose(Answers.lines.get(got.key, []), e, post, got.key), all)


const COMMON := ["Eu", "Ela", "Ele", "O", "A", "Os", "As", "Um", "Uma", "Não", "Se", "Já", "Meu", "Minha", "É", "Isso", "Quem", "Tudo", "Nada", "Pra", "Hoje", "Gosto", "Acho", "Tenho", "Depende"]


## Troca {campo} e {Campo}. Campo vazio derruba a frase onde ele estava.
static func fill(line: String, x: Dictionary) -> String:
	if not "{" in line:
		return line
	var out := PackedStringArray()
	for piece: String in _sentences(line):
		var s := piece
		var dead := false
		var at := s.find("{")
		while at >= 0:
			var end := s.find("}", at)
			if end < 0:
				break
			var name := s.substr(at + 1, end - at - 1)
			var key := name.to_lower()
			var v := str(x.get(name, x.get(key, "")))
			if v == "":
				dead = true
				break
			if name != key:
				v = Answers.cap(v)
			elif at >= 2 and s.substr(at - 2, 2) == ": " and v.get_slice(" ", 0) in COMMON:
				v = Answers.low(v)
			# "{x}." depois de um valor que já termina com ponto.
			if end + 1 < s.length() and s[end + 1] in [".", ",", ";"] and v.right(1) in [".", "!", "?"]:
				v = v.left(-1) if v.right(1) == "." or s[end + 1] == "," else v
				if v.right(1) in ["!", "?"]:
					s = s.substr(0, end + 1) + s.substr(end + 2)
			s = s.substr(0, at) + v + s.substr(end + 1)
			at = s.find("{", at + v.length())
		if not dead:
			out.append(s)
	return " ".join(out).strip_edges()


static func _sentences(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var depth := 0
	for i in line.length():
		var c := line[i]
		cur += c
		if c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
		if c in [".", "!", "?"] and depth == 0 and (i + 1 >= line.length() or line[i + 1] == " "):
			out.append(cur.strip_edges())
			cur = ""
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	return out


## Concordância, espaços e maiúscula da fala pronta.
func polish(line: String, e: Employee) -> String:
	line = NpcVoice.agree(line, e, _fem())
	while "  " in line:
		line = line.replace("  ", " ")
	line = line.replace("...", "…").replace(" ,", ",").replace(" .", ".").replace("..", ".").replace("?.", "?").replace("!.", "!").replace(".…", "…").replace("…", "...").replace("....", "...")
	line = line.strip_edges()
	for i in range(2, line.length()):
		if line[i - 1] == " " and line[i - 2] in [".", "!", "?"] and (i < 5 or line.substr(i - 4, 3) != "..."):
			line = line.left(i) + line[i].to_upper() + line.substr(i + 1)
	return Answers.cap(line)


# ------------------------------------------------------------------ pensar

## Lê a mensagem e devolve o que a pessoa diria e faria, sem mudar nada no mundo.
## {sure, line, emo, gesto, ef, act, ask, porque, tema, fato, job, rewrite, sug}
func plan(e: Employee, typed: String, post: Dictionary, parsed := {}) -> Dictionary:
	boot()
	var frames := Clause.read(typed, _names(e))
	if frames.is_empty() and RegEx.create_from_string("^[\\s.?!…,-]+$").search(typed) != null:
		return _r("silencio", 0.95, polish(say("silencio", e, post), e), {"dirigida": false, "ultima": 0})
	if frames.is_empty():
		return {}
	var m := memo(e)
	var c := {"e": e, "post": post, "m": m, "typed": typed, "frames": frames, "parsed": parsed, "x": Answers.fields(e, _today(), sim), "whole": _bare(typed)}
	for f: Dictionary in frames:
		f.others = f.ids.filter(func(id: String) -> bool: return id != e.id)
	var news := _news(c)
	if not news.is_empty():
		news.ultima = hash(Language.strip(typed))
		news.dirigida = false
		_continue(c, news)
		news.line = polish(news.line, e)
		return news
	var hot := _heat(c)
	if not hot.is_empty():
		hot.hot = true
		hot.ultima = hash(Language.strip(typed))
		if not hot.has("bond"):
			_continue(c, hot)
		hot.line = polish(hot.line, e)
		return hot
	var doubt := _decision(c)
	if not doubt.is_empty():
		doubt.ultima = hash(Language.strip(typed))
		_continue(c, doubt)
		doubt.line = polish(doubt.line, e)
		return doubt
	var same: bool = hash(Language.strip(typed)) == int(m.ultima) and m.dia == _today() and typed.length() > 6
	var lead := ""
	var picks: Array = []
	for f: Dictionary in frames:
		var r := _read(c, f)
		if r.is_empty():
			continue
		r.f = f
		if r.get("light", false):
			if lead == "":
				lead = r.line
				c.light = r
			continue
		picks.append(r)
	if picks.is_empty():
		if lead == "":
			return {}
		c.light.sure = 0.12
		return c.light
	picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sure > b.sure)
	var main: Dictionary = picks[0]
	if main.has("rewrite"):
		return main
	if same and not main.has("job") and not main.get("again", false):
		main.line = say("repetiu", e, post)
		main.ask = {}
		main.sure = maxf(main.sure, 0.8)
	elif picks.size() > 1 and picks[1].sure > 0.6 and not picks[1].act in ["relato", "tema", "simnao"] and picks[1].line.length() + main.line.length() < 190 and not picks[1].has("rewrite") and picks[1].act != main.act:
		# Responde as duas coisas, na ordem em que o jogador falou.
		var second: Dictionary = picks[1]
		if frames.find(second.f) < frames.find(main.f):
			main.line = second.line + " " + main.line
		else:
			main.line += " " + second.line
		for k: String in ["job", "gesto", "fato"]:
			if second.has(k) and not main.has(k):
				main[k] = second[k]
	if lead != "":
		main.line = lead + main.line
		main.sure = minf(1.0, main.sure + 0.05)
	main.ultima = hash(Language.strip(typed))
	main.dirigida = frames.any(_to_you)
	main.sobre_mim = main.get("sobre_mim", false) or frames.any(func(f: Dictionary) -> bool: return f.subj == "eu" and f.act in ["relato", "opiniao"])
	main.terceiro = frames.all(func(f: Dictionary) -> bool: return f.act in ["relato", "opiniao", "tema"] and (f.subj in ["eu", "ele", "eles", "nome"] or "pessoa" in f.get("head_cats", []) or "familia" in f.get("head_cats", [])))
	_continue(c, main)
	main.line = polish(main.line, e)
	return main


## Troca "ele", "dela", "nele" pelo colega de quem os dois falavam há pouco.
func resolve(e: Employee, typed: String) -> String:
	var m := memo(e)
	var o := _who(str(m.alvo)) if m.dia == _today() and m.alvo != "" and int(m.turnos) - int(m.get("alvo_em", 0)) <= 3 else null
	if o == null or o.gone():
		return typed
	var words := typed.split(" ", false)
	var names := _names(e)
	for w: String in words:
		if names.has(Language.strip(w).trim_suffix(",").trim_suffix(".").trim_suffix("?").trim_suffix("!")):
			return typed
	var fem: bool = o.sexo == "f"
	var the := "a" if fem else "o"
	var map := {"ela" if fem else "ele": "%s %s" % [the, o.apelido], "dela" if fem else "dele": "d%s %s" % [the, o.apelido], "nela" if fem else "nele": "n%s %s" % [the, o.apelido]}
	var hit := false
	for i in words.size():
		var core := words[i]
		var tail := ""
		while core != "" and core.right(1) in [",", ".", "?", "!", "…"]:
			tail = core.right(1) + tail
			core = core.left(-1)
		var swap: String = map.get(core.to_lower(), "")
		if swap != "" and not hit:
			hit = true
			words[i] = (Answers.cap(swap) if i == 0 else swap) + tail
	# "e o Lucas" abre a frase sem artigo quando é sujeito.
	return " ".join(words) if hit else typed


# ------------------------------------------------------------------ o que o chefe conta de um colega

## "O Lucas falou mal de você", "tô pensando em demitir o Lucas": a pessoa acredita, duvida ou
## defende conforme a amizade com o citado e a confiança no chefe. Vira mágoa, briga ou boato.
func _news(c: Dictionary) -> Dictionary:
	if sim == null:
		return {}
	var e: Employee = c.e
	var post: Dictionary = c.post
	var f: Dictionary = {}
	for g: Dictionary in c.frames:
		if not g.others.is_empty():
			f = g
			break
	if f.is_empty() or f.neg:
		return {}
	var o := _who(f.others[0])
	if o == null:
		return {}
	var text := " " + " ".join(PackedStringArray(c.frames.map(func(g: Dictionary) -> String: return str(g.norm)))) + " "
	var bond := float(e.rel(o.id).amizade)
	c.x.merge({"alvo": o.apelido, "quem": o.apelido}, true)
	for row: Dictionary in banks.news.destinos:
		if f.act in ["pergunta", "ordem"] or not (f.subj == "eu" or f.get("ask", false) or f.modal != "" or text.contains(" vou ") or text.contains(" pensando ") or text.contains(" devo ") or text.contains(" devia ") or text.contains(" quero ") or text.contains(" vai ")):
			break
		if text.contains(" voce ") and not text.contains(" acha ") or Heat.has(text.strip_edges(), row["se"]) == "":
			continue
		var side := "amiga" if bond > 16.0 else ("rival" if bond < -8.0 else "neutra")
		return _r("destino_" + str(row.id), 1.0, OfficeSim.gtext(fill(choose(row[side], e, post, "de_%s_%s" % [row.id, side]), c.x), o.sexo == "f"), {"alvo": o.id, "destino": row.id, "boato": row.tipo,
			"ef": {"humor": row.humor, "medo": row.medo}, "emo": {"amiga": "preocupada" if row.id == "demitir" else "feliz", "rival": "divertida" if row.id == "demitir" else "brava"}.get(side, "surpresa"),
			"porque": OfficeSim.gtext("eu trabalho com ele(a) todo dia e vejo o que você não vê" if side == "amiga" else "eu já segurei muita coisa por causa dele(a)", o.sexo == "f")})
	if not f.subj in ["nome", "ele"] or f.ask:
		return {}
	for row: Dictionary in banks.news.intrigas:
		if Heat.has(text.strip_edges(), row["se"]) == "":
			continue
		var trust := float(post.confia) * 0.75 + e.t("ingenuidade") * 0.0 + (0.25 if bond < 0.0 else 0.0) - maxf(0.0, bond) / 130.0 + Tastes.roll(e, "cre|" + str(row.id) + o.id) * 0.35
		var side := "amiga" if bond > 34.0 and int(row.rel) < 0 else ("cre" if trust > 0.42 or int(row.rel) > 0 and trust > 0.3 else "duvida")
		var k: float = {"cre": 1.0, "duvida": 0.25, "amiga": 0.12}[side]
		var line := OfficeSim.gtext(fill(choose(row[side], e, post, "in_%s_%s" % [row.id, side]), c.x), o.sexo == "f")
		var bad: bool = int(row.rel) < 0
		return _r("intriga_" + str(row.id), 1.0, line, {"alvo": o.id, "intriga": {"id": o.id, "rel": float(row.rel) * k, "raiva": float(row.raiva) * k, "atrito": float(row.get("atrito", 0.0)) * k, "crush": row.get("crush", false) and side == "cre", "tipo": row.id, "motivo": row.motivo if row.motivo != "" else "fofoca"},
			"boato": row.tipo if side != "amiga" else "", "ef": {"humor": float(row.humor) * k, "estresse": float(row.raiva) * k * 0.5}, "emo": "brava" if bad and side == "cre" and int(row.raiva) > 5 else ("feliz" if not bad else "surpresa"),
			"gesto": "facepalm" if bad and side == "cre" and e.t("temperamento") > 0.6 else "", "porque": "eu conheço quem trabalha comigo" if side != "cre" else "faz sentido com umas coisas que eu já tinha reparado"})
	return {}


## A oração fala da pessoa (ou com ela), e não de um colega, da vida do chefe ou do mundo.
static func _to_you(f: Dictionary) -> bool:
	if f.act in ["ordem", "oferta"] or f.subj == "voce" or f.get("to_you", false):
		return true
	for t: Dictionary in f.toks:
		if t.n in ["voce", "te", "seu", "sua", "seus", "suas", "contigo"]:
			return true
	return f.subj in ["", "coisa"] and f.act in ["opiniao", "tema", "exclamacao", "obrigado", "desculpa"] and f.others.is_empty()


## Fala pronta de paquera ou xingamento, para quem decide fora daqui (vínculos, iniciativa).
func hot(e: Employee, group: String, react: String, post: Dictionary, x := {}) -> String:
	boot()
	var all := Answers.fields(e, _today(), sim)
	all.merge(x, true)
	return polish(fill(choose(Heat.data[group].reacoes[react], e, post, "%s_%s" % [group.left(2), react]), all), e)


# ------------------------------------------------------------------ paquera, intimidade e palavrão

func _heat(c: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var post: Dictionary = c.post
	var text := " ".join(PackedStringArray(c.frames.map(func(f: Dictionary) -> String: return str(f.norm))))
	var laughs: bool = c.frames.any(func(f: Dictionary) -> bool: return f.act == "riso" or f.toks.any(func(t: Dictionary) -> bool: return t.pos == "riso"))
	var watcher := Heat.witness(e, sim)
	c.x.testemunha = watcher.apelido if watcher != null else "Essa parede"
	if Heat.has(text, ["me xinga", "me xingar", "me ofende", "me ofender", "fala mal de mim", "pode me xingar"]) != "":
		return _r("me_xinga", 1.0, _hot_line("xingar", "me_xinga", c), {"emo": "divertida", "ef": {"estresse": -8, "humor": 4}})
	var love := Heat.flirt(text, c.frames)
	var ask := {}
	for f: Dictionary in c.frames:
		if ask.is_empty() and f.act in ["pergunta", "sim_nao", "ordem"] and f.others.is_empty() and not f.subj in ["eu", "nome", "ele"]:
			ask = Heat.intimate(f, Answers.bag(f))
	if not ask.is_empty() and (love.is_empty() or not love.kind in ["beijo", "reservado", "sair", "menor"] or not Heat.has(text, ["comigo", "te", "me"]) != ""):
		var how := Heat.open_up(e, int(ask.nivel), post, heat(e))
		var line := fill(choose(Heat.data.intimo_corta if how == "corta" else ask[how], e, post, "in_%s_%s" % [ask.id, how]), c.x)
		var cold: bool = how == "corta"
		return _r("intimo_" + str(ask.id), 1.0, line, {"emo": "brava" if cold else ("divertida" if how == "conta" else "envergonhada"), "ef": {"respeito": -1.5, "simpatia": -1} if cold else {"simpatia": 1.0}, "corte": cold,
			"heat": 0.0 if cold else (3.0 if how == "desvia" else 6.0), "porque": "tem coisa que a gente aprende apanhando" if how == "conta" else "eu mal te conheço nesse assunto"})
	if not love.is_empty() and e.idade >= 22:
		var got := Heat.answer_flirt(e, love, post, sim, heat(e), laughs)
		var r := _r("flerte", 1.0, _hot_line("paquera", got.react, c), {"emo": got.emo, "ef": got.ef, "heat": got.heat, "react": got.react, "nivel": love.level, "tipo": love.kind})
		for k: String in ["bond", "scene", "gesto", "attraction", "strike", "fim"]:
			if got.has(k) and got[k]:
				r[k] = got[k]
		return r
	var rude := Heat.insult(text, c.frames)
	if rude.is_empty() or float(c.parsed.get("preconceito", 0.0)) >= 1.0:
		return {}
	var word := str(rude.word)
	if rude.target == "coisa":
		# Palavrão solto não é com a pessoa. Se a frase diz mais alguma coisa, ela responde àquilo.
		if c.frames.any(func(f: Dictionary) -> bool: return f.verb != "" or f.core != "" and not f.core in Clause.SWEARS):
			return {}
		return _r("palavrao", 0.9, _hot_line("xingar", "empolga" if rude.happy else "nao_e_comigo", c), {"emo": "divertida" if rude.happy else "preocupada"})
	if rude.target == "eu":
		return _r("autocritica", 0.95, _hot_line("xingar", "autocritica", c), {"emo": "preocupada", "ef": {"simpatia": 1}})
	if rude.target == "colega":
		var o := _who(rude.id)
		if o == null:
			return {}
		c.x.alvo = o.apelido
		var bond := float(e.rel(o.id).amizade)
		return _r("sobre_colega", 1.0, OfficeSim.gtext(_hot_line("xingar", "sobre_colega_sim" if bond < 12.0 else "sobre_colega_nao", c), o.sexo == "f"), {"alvo": o.id, "comentario": {"id": o.id, "val": -1}, "emo": "divertida" if bond < 12.0 else "brava"})
	c.x.eco = Heat.to_boss(word, _fem())
	var times := NpcMind.count(e, "xingar", _today(), 3)
	var how := Heat.react_insult(e, int(rude.level), post, times, laughs, func() -> float: return rng.randf() * 0.16)
	if Heat._verbal(word) and how == "brinca":
		how = "ironiza"
	var pool: Variant = Heat.data.xingar.reacoes[how]
	var key := "xi_" + how
	if pool is Dictionary:
		var level := clampi(int(rude.level) + (1 if e.t("temperamento") + float(post.raiva) > 1.25 else 0), 1, 3)
		pool = pool[str(level)]
		key += str(level)
	if Heat._verbal(word):
		pool = pool.filter(func(s: String) -> bool: return not "{eco}" in s.to_lower())
	return _r("xingado", 1.0, fill(choose(pool, e, post, key), c.x), {"xingado": how, "nivel": rude.level, "emo": {"brinca": "divertida", "ironiza": "neutra", "chora": "triste", "engole": "triste"}.get(how, "brava"),
		"gesto": {"chora": "cry", "explode": "shout", "devolve": "shout" if int(rude.level) == 3 else ""}.get(how, ""), "fim": how == "demite"})


func _hot_line(group: String, react: String, c: Dictionary) -> String:
	return fill(choose(Heat.data[group].reacoes[react], c.e, c.post, "%s_%s" % [group.left(2), react]), c.x)


func _fem() -> bool:
	return boss_fem if sim == null else sim.boss_fem()


func _r(act: String, sure: float, line: String, extra := {}) -> Dictionary:
	var out := {"act": act, "sure": sure, "line": line, "emo": "neutra"}
	out.merge(extra, true)
	return out


func _read(c: Dictionary, f: Dictionary) -> Dictionary:
	_echo(c, f)
	var e: Employee = c.e
	var post: Dictionary = c.post
	var m: Dictionary = c.m
	if c.frames.size() == 1 and not f.ask and c.whole in NODS and (m.ask.is_empty() or m.dia != _today() or c.whole.begins_with("pois")):
		return _r("aceno", 0.7, say("acena_ruim" if m.dia == _today() and str(m.ask.get("tom", "")) == "ruim" else "acena", e, post))
	if f.neg and not f.ask and f.qu == "" and f.verb in ["contar", "falar", "espalhar", "comentar", "dizer"] and f.subj in ["", "voce"] and (" ninguem " in " " + str(f.norm) + " " or f.words <= 5):
		return _r("segredo", 0.96, say("segredo_guardado", e, post), {"emo": "neutra", "sigilo": true, "ef": {"simpatia": 1, "confianca": 1}})
	var screen := _screen_order(c, f)
	if not screen.is_empty():
		return screen
	match str(f.act):
		"saudacao":
			var key := "bom_dia" if "bom dia" in f.norm else ("boa_tarde" if "boa tarde" in f.norm else ("boa_noite" if "boa noite" in f.norm else "comprimento_duplo"))
			return {"light": true, "line": say(key, e, post) + " ", "act": "oi"}
		"obrigado":
			return {"light": true, "line": say("obrigado_duplo", e, post) + " ", "act": "obrigado"}
		"desculpa":
			return {"light": true, "line": say("desculpa_dupla", e, post) + " ", "act": "desculpa"}
		"despedida":
			return {}
		"riso":
			return _r("riso", 0.55, say("riso", e, post), {"emo": "divertida", "gesto": "laugh"})
		"interjeicao":
			return _r("interjeicao", 0.4, say("interjeicao", e, post))
		"sim", "nao":
			return _yes_no(c, f)
		"sem_sentido":
			if c.frames.size() > 1:
				return {}
			return _r("sem_sentido", 0.75, say("sem_sentido", e, post), {"emo": "surpresa"})
	var short := _short(c, f)
	if not short.is_empty():
		return short
	var reply := _as_reply(c, f)
	if not reply.is_empty():
		return reply
	match str(f.act):
		"pergunta", "sim_nao":
			return _question(c, f)
		"ordem":
			return _order(c, f)
		"convite":
			return _invite(c, f)
		"oferta":
			return _offer(c, f)
		"opiniao":
			return _opinion(c, f)
		"desejo":
			return _wish(c, f)
		"exclamacao":
			var topic := Tastes.topic_of(f)
			var key := "exclama_boa" if f.val > 0 else ("exclama_ruim" if f.val < 0 else "exclama")
			return _r("exclamacao", 0.7, say(key, e, post), {"emo": "divertida" if f.val >= 0 else "preocupada", "tema": topic})
		"tema":
			return _topic(c, f)
	return _report(c, f)


## Pedido sobre a tela da pessoa, dito de qualquer jeito: "fecha isso", "posso jogar também?".
func _screen_order(c: Dictionary, f: Dictionary) -> Dictionary:
	if sim == null:
		return {}
	var got := Orders.read(f, sim, c.e.id)
	if got.is_empty() or not got.order.has("tela") or got.order.tela == "juntar" and not sim.pcs.at_desk(c.e) and not sim.pcs.use.has(c.e.id):
		return {}
	return _start_order(c, f, got, Orders.decide(c.e, got.order, f, c.post, sim))


## Campos vindos da própria oração: eco com a pessoa trocada, objeto, sujeito, infinitivo.
func _echo(c: Dictionary, f: Dictionary) -> void:
	var x: Dictionary = c.x
	var eco := Clause.flip(f.toks)
	x.eco = eco if eco.split(" ").size() <= 11 else ""
	x.eco_seco = x.eco
	x.eco_q = Answers.cap(eco) + "?" if x.eco != "" else ""
	x.eco_eu = x.eco
	x.x = Clause.flip(f.obj) if f.obj.size() in range(1, 6) else Clause.noun_phrase(f, 5)
	x.nucleo = Language.spell(f.core_tok) if f.has("core_tok") else ""
	if str(x.x).begins_with("de ") and f.verb in ["precisar", "gostar"]:
		x.x = str(x.x).substr(3)
	x.inf = Orders.infinitive(f)
	x.quem = Clause.flip(f.subj_toks) if f.has("subj_toks") and f.subj_toks.size() <= 5 else ""
	var fem: bool = f.has("head") and str(f.head.get("noun", {}).get("g", "")) == "f"
	x.ele = "ela" if fem else "ele"
	if x.x == "":
		x.x = x.nucleo
	var others: Array = f.ids.filter(func(id: String) -> bool: return id != c.e.id)
	if others.is_empty() and f.subj in ["ele"] and c.m.alvo != "" and c.m.dia == _today():
		others = [c.m.alvo]
	f.others = others
	var o := _who(others[0]) if not others.is_empty() else null
	x.alvo = o.apelido if o != null else ""
	if o != null:
		x.quem = o.apelido
		x.resto_quem = Clause.flip(f.toks.slice(int(f.get("vi", 0))))


# ------------------------------------------------------------------ resposta a uma pergunta da pessoa

const DOUBT := ["sei la", "nao sei", "sei nao", "talvez", "quem sabe", "depende", "mais ou menos", "tanto faz", "vai saber", "pode ser", "acho que sei la", "nao faco ideia", "sei la eu", "tanto faz para mim", "nao tenho certeza"]
const REALLY := ["serio", "serio mesmo", "e serio", "verdade", "e verdade", "jura", "voce jura", "mentira", "mesmo", "e mesmo", "ta falando serio", "voce esta falando serio", "ta brincando", "para serio"]


const NODS := ["pois e", "verdade", "e verdade", "e mesmo", "ne", "entendi", "entendo", "sei", "sei como e", "imagino", "ah", "ah ta", "ah sim", "ah entendi", "hum", "hmm", "uhum", "aham", "e", "e a vida", "faz parte", "acontece", "compreendo", "saquei", "to ligado", "to sabendo", "justo", "tem razao", "voce tem razao", "tem toda razao", "bem isso", "exatamente isso", "e isso ai", "e isso"]
const GOOD := ["que bom", "que legal", "que otimo", "que massa", "que demais", "boa", "bom demais", "ai sim", "maravilha", "sensacional", "top", "massa", "show de bola", "que maravilha", "que lindo", "que fofo", "legal", "bacana", "que bacana", "da hora"]
const BAD := ["que pena", "que chato", "que merda", "que droga", "que triste", "poxa", "putz", "que barra", "que situacao", "coitado", "coitada", "sinto muito", "lamento", "que horror", "que bosta", "complicado", "ninguem merece"]


static func _bare(typed: String) -> String:
	var out := Language.strip(typed)
	for sign: String in [",", ".", "!", "?", "…", ";", ":"]:
		out = out.replace(sign, " ")
	while "  " in out:
		out = out.replace("  ", " ")
	return out.strip_edges()


## "Vendo ou não vendo a empresa?", "devo aceitar ou não?": a pessoa se compromete com um lado.
func _decision(c: Dictionary) -> Dictionary:
	var words: PackedStringArray = str(c.whole).split(" ", false)
	var at := -1
	for i in range(1, words.size() - 1):
		if words[i] == "ou" and words[i + 1] == "nao":
			at = i
	if at < 1 or "voce" in words or not c.frames.all(func(f: Dictionary) -> bool: return f.others.is_empty()):
		return {}
	var verb := words[at - 1]
	var rest := words.slice(at + 3) if at + 2 < words.size() and words[at + 2] == verb else PackedStringArray()
	if rest.is_empty():
		# "devo aceitar a proposta ou não?"
		for i in at:
			if Language.forms.has(words[i]) and not words[i] in ["devo", "vou", "posso", "sera", "eu"]:
				verb = words[i]
				rest = words.slice(i + 1, at)
				break
	var lemma := ""
	for a: Array in Language.forms.get(verb, []):
		if a[1] == "inf" or a[2] == "1s" and a[1] == "pres":
			lemma = a[0]
			break
	if lemma == "":
		return {}
	var shown := PackedStringArray([Language.spelled.get(lemma, lemma)])
	for w: String in rest:
		shown.append(FLIP_MY.get(w, Language.spelled.get(w, w)))
	c.x.inf = " ".join(shown)
	var cls: String = Language.verb_class.get(lemma, "")
	var go: bool = Tastes.roll(c.e, "decide|" + str(c.x.inf)) + c.e.t("excessos") * 0.3 - (0.35 if cls in ["crime", "agredir", "morte", "beber"] else 0.0) > 0.5
	return _r("decisao", 1.0, say("decide_sim" if go else "decide_nao", c.e, c.post, c.x), {"emo": "divertida" if go else "neutra", "porque": "quem pergunta assim já tá com meio pé lá" if go else "dúvida grande merece uma noite de sono"})


const FLIP_MY := {"minha": "sua", "meu": "seu", "minhas": "suas", "meus": "seus", "me": "se", "mim": "você"}


## Conselho de verdade, pelo assunto do que o jogador contou.
func _advice(c: Dictionary, f: Dictionary) -> Dictionary:
	var kind := "livre"
	var topic := Tastes.topic_of(f)
	if f.money > 0.0 or f.core in ["dinheiro", "divida", "empresa", "casa", "carro", "banco", "conta", "salario", "aluguel", "emprestimo"] or topic in ["dinheiro", "dividas", "apostas"] or f.cls in ["comprar", "vender", "pagar"]:
		kind = "dinheiro"
	elif not f.others.is_empty() or "colega" in f.cats or topic in ["trabalho", "colega", "chefe"] or f.cls in ["demitir"]:
		kind = "gente"
	elif f.cls in ["gostar", "amar", "separar", "casar"] or topic in ["amor", "casamento", "traicao", "ex", "ciume", "namoro", "divorcio", "beijo"] or "familia" in f.get("head_cats", []):
		kind = "amor"
	elif f.cls in ["doenca", "saude"] or topic in ["saude", "sono", "terapia", "dieta"]:
		kind = "saude"
	elif f.cls in ["mover", "estudo"] or topic in ["viagem", "estudo", "faculdade", "mudanca", "futuro"]:
		kind = "vida"
	return _r("conselho", 0.96, say("conselho_" + kind, c.e, c.post, c.x), {"emo": "neutra", "tema": topic, "ef": {"simpatia": 1.0}, "porque": "eu já errei nisso antes, então pelo menos o erro serviu", "fato": _fact(c, f, "conselho", "E aquilo que você me pediu conselho, resolveu?")})


## Motivo para uma fala que veio das regras: "por quê?" depois de uma opinião, recusa, aceite...
func reason(e: Employee, act: String) -> String:
	boot()
	var table: Dictionary = banks.say.porques
	for key: String in table:
		for word: String in key.split("|"):
			if word != "*" and act.contains(word):
				return str(choose(table[key], e, NpcMind.posture(e, _today()), "pq_" + key))
	return str(choose(table["*"], e, NpcMind.posture(e, _today()), "pq"))


## Reações curtas que dependem do que a pessoa acabou de dizer: "sério?", "como assim?", "sei lá".
func _short(c: Dictionary, f: Dictionary) -> Dictionary:
	var text := str(f.norm)
	var fresh: bool = c.m.dia == _today()
	if f.ask and text in REALLY:
		return _r("confirma", 0.9, say("confirma", c.e, c.post), {"again": true})
	if text in ["como assim", "como", "nao entendi", "o que", "que", "explica melhor", "explica isso", "explica", "nao entendi nada", "hein", "oi que"] and (f.ask or text.begins_with("nao") or text.begins_with("expl") or text == "como assim"):
		c.x.porque = str(c.m.porque) if fresh else ""
		return _r("como_assim", 0.9, say("como_assim" if c.x.porque != "" else "como_assim_sem", c.e, c.post, c.x), {"again": true})
	if text in ["e dai", "e", "e o kiko", "problema seu", "azar o seu", "grandes coisa", "grande coisa", "foda se", "to nem ai", "estou nem ai", "nao ligo", "nao me importo"]:
		return _r("e_dai", 0.9, say("e_dai", c.e, c.post), {"emo": "triste", "ef": {"simpatia": -1}})
	if text in ["eu pago", "hoje eu pago", "eu que pago", "pago eu", "por minha conta", "deixa que eu pago", "e por minha conta", "essa e minha"]:
		return _r("eu_pago", 0.92, say("eu_pago", c.e, c.post), {"emo": "feliz", "ef": {"simpatia": 1.5}})
	if text in ["juro", "eu juro", "te juro", "juro por deus", "juro para voce", "palavra", "e serio", "serio", "to falando serio", "estou falando serio", "e verdade eu juro"] and not f.ask:
		return _r("juro", 0.92, say("juro", c.e, c.post), {"emo": "neutra"})
	if text in NODS:
		var tone := str(c.m.ask.get("tom", "")) if fresh else ""
		return _r("aceno", 0.7, say("acena_ruim" if tone == "ruim" else "acena", c.e, c.post))
	if text in GOOD:
		return _r("aceno", 0.7, say("acena_boa", c.e, c.post), {"emo": "feliz"})
	if text in BAD:
		return _r("aceno", 0.7, say("acena_ruim", c.e, c.post), {"emo": "triste"})
	if "era brincadeira" in text or text in ["brincadeira", "relaxa", "calma", "calma cara"]:
		var sore: bool = NpcMind.count(c.e, "xingar", _today(), 1) > 0 or float(c.post.raiva) > 0.4
		return _r("brincadeira", 0.72, say("brincadeira_brava" if sore else "brincadeira", c.e, c.post), {"emo": "brava" if sore else "divertida", "ef": {} if sore else {"humor": 1}})
	if f.verb in ["ajudar", "aconselhar"] and (f.get("to_me", false) or text.begins_with("me ")) and f.act in ["ordem", "sim_nao", "pergunta"] or f.act in ["desejo", "tema"] and (f.core in ["conselho", "ajuda", "opiniao", "dica"]) and not f.neg and not f.subj in ["ele", "nome", "coisa"]:
		return _r("ajuda_pedida", 0.9, say("pede_conselho" if f.core in ["conselho", "opiniao", "dica"] or "decid" in text else "ajuda_pedida", c.e, c.post), {"emo": "neutra", "modo": "conselho", "ask": {"texto": "O que tá pegando?", "tom": "conselho"}})
	if f.verb in ["ver", "assistir", "ler", "ouvir", "escutar", "comer", "provar", "experimentar", "jogar", "viajar", "ir", "fazer", "tentar"] and (" nunca " in " " + text + " " or f.neg and " ainda " in " " + text + " ") and f.words <= 4 and fresh and c.m.tema != "":
		return _r("nunca_fiz", 0.9, say("nunca_fiz", c.e, c.post), {"emo": "surpresa", "tema": c.m.tema})
	if fresh and c.m.ask.get("tom", "") == "conselho" and f.words > 2 and not f.act in ["sim", "nao"]:
		return _advice(c, f)
	if " no meu lugar" in text or text.begins_with("se fosse voce") or text.begins_with("e se fosse voce"):
		return _r("conselho", 0.97, say("lugar_teu", c.e, c.post), {"emo": "neutra", "ef": {"simpatia": 1.0}, "porque": "foi assim que eu aprendi, errando antes"})
	if text in DOUBT:
		return _r("talvez", 0.9, say("talvez_resposta" if fresh and not c.m.ask.is_empty() else "talvez_solto", c.e, c.post))
	return {}


func _yes_no(c: Dictionary, f: Dictionary) -> Dictionary:
	var ask: Dictionary = c.m.ask
	var yes: bool = f.act == "sim"
	if ask.is_empty() or c.m.dia != _today():
		return _r(f.act, 0.14, say("sim_solto" if yes else "nao_solto", c.e, c.post))
	if ask.has("job"):
		if yes:
			return _start_order(c, f, {"order": _order_by(ask.job), "x": "", "inf": "", "alvo": "", "lugar": "", "message": {}}, "sim", say("sim_oferta", c.e, c.post))
		return _r("nao", 0.95, say("nao_solto", c.e, c.post))
	var tone := str(ask.get("tom", ""))
	var key := "sim_continua" if yes else "nao_continua"
	if tone == "ruim":
		key = "resposta_boa" if yes == bool(ask.get("bom_sim", true)) else "resposta_ruim"
	c.x.segue = say("fallback_seco", c.e, c.post) if tone == "" else ""
	return _r(f.act, 0.92, say(key, c.e, c.post, c.x), {"emo": "feliz" if yes else "neutra"})


## Resposta curta a uma pergunta que a pessoa fez: "ontem", "o Bob", "com a minha irmã", "3 anos".
func _as_reply(c: Dictionary, f: Dictionary) -> Dictionary:
	var ask: Dictionary = c.m.ask
	if ask.is_empty() or c.m.dia != _today() or c.frames.size() > 2:
		return {}
	if not f.act in ["tema", "relato", "opiniao"] or (f.act != "tema" and f.words > 6) or f.ask:
		return {}
	if f.act != "tema" and (f.subj in ["coisa", "voce", "ele", "eles", "nome", "vcs"] or not _match_event(f).is_empty() or not f.others.is_empty()):
		return {}
	var q := Language.strip(str(ask.get("texto", "")))
	var key := "resposta_info"
	if f.val != 0 and f.act != "tema":
		key = "resposta_boa" if f.val > 0 else "resposta_ruim"
	elif ("chama" in q or "nome" in q) and f.words <= 3:
		key = "resposta_nome"
		c.x.x = " ".join(PackedStringArray(f.toks.map(func(t: Dictionary) -> String: return Answers.cap(str(t.raw)))))
	elif "quem" in q and (f.has("core_tok")):
		key = "resposta_pessoa"
		c.x.quem_resp = Clause.flip(f.toks).trim_prefix("com ").trim_prefix("de ").trim_prefix("foi ")
	elif "onde" in q or "lugar" in q:
		key = "resposta_lugar"
		c.x.x = Clause.flip(f.toks).trim_prefix("em ").trim_prefix("para ").trim_prefix("na ").trim_prefix("no ")
	elif "quanto tempo" in q or "quando" in q or "idade" in q:
		key = "resposta_tempo"
		c.x.x = Clause.flip(f.toks)
	elif f.act != "tema":
		return {}
	elif f.words <= 5:
		c.x.x = Clause.flip(f.toks)
	return _r("resposta", 0.9, say(key, c.e, c.post, c.x), {"emo": "neutra" if f.val >= 0 else "triste", "resposta": true})


# ------------------------------------------------------------------ perguntas

func _question(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var post: Dictionary = c.post
	var m: Dictionary = c.m
	var x: Dictionary = c.x
	var text := str(f.norm)
	var sum := Answers.arithmetic(c.typed)
	if sum == "" and m.dia == _today() and str(m.get("conta", "")).is_valid_float():
		var more := RegEx.create_from_string("^(?:e |agora )?(?:se )?(?:somar |somado com |mais |menos |vezes |dividido por |multiplicado por |x |\\+ ?|- ?|/ ?|\\* ?)").search(c.whole)
		if more != null and RegEx.create_from_string("\\d").search(c.whole) != null:
			sum = Answers.arithmetic(str(m.conta) + " " + str(c.whole).trim_prefix("e ").trim_prefix("agora ").replace("multiplicado por", "vezes").replace("somado com", "mais").replace("somar", "mais"))
	if sum != "":
		x.conta = sum
		return _r("conta", 1.0, say("conta_zero" if sum == "zero" else ("conta_feita" if e.habilidade > 0.32 else "conta_errada"), e, post, x), {"conta": sum})
	if sim != null and sim.pcs.use.has(e.id) and RegEx.create_from_string("^(e )?(o )?que (e |eh |foi |era )?(isso|isto|aquilo)( ai| aqui| na tela)?$").search(text) != null:
		return _from(c, {"id": "tela", "fonte": "tela"}, f, 1.0)
	if text in ["por que", "porque", "por que nao", "por que sim", "como assim", "e por que", "por que isso"]:
		if m.porque != "" and m.dia == _today():
			x.porque = m.porque
			return _r("porque", 0.95, say("porque_npc", e, post, x), {"again": true})
		return _r("porque", 0.3, say("porque_sem", e, post, x), {"again": true})
	if text in ["e voce", "voce", "e tu", "e pra voce", "e para voce", "e com voce", "e o seu", "e a sua", "e seu", "e sua", "e voce gosta"]:
		return _bounce(c)
	if sim != null and f.others.is_empty() and (e.mente.has("briga") and sim.day - int(e.mente.briga.dia) < 4 or e.mente.has("ferido")):
		# Com o olho roxo na cara, "com quem?" e "por que vocês brigaram?" só podem ser sobre isso.
		var own := Answers.find("eu", f, Answers.bag(f))
		if not own.is_empty() and own.q.id in ["sua_briga", "machucado"]:
			return _from(c, own.q, f, 1.0)
	if m.dia == _today() and int(m.turnos) > 0 and f.words <= 3 and f.core == "":
		var tail := ""
		for row: Array in [["onde|aonde|em que lugar", "onde"], ["quando|faz tempo|ha quanto tempo|faz quanto tempo", "quando"], ["com quem|quem|de quem|pra quem|para quem", "quem"], ["quanto|quantos|quantas|quanto custou|quanto foi", "quanto"], ["como|como foi isso|de que jeito", "como"], ["qual|quais|qual deles|qual delas", "qual"], ["como foi|foi bom|e como foi|foi legal|gostou", "foi"]]:
			if text in str(row[0]).split("|"):
				tail = row[1]
		if tail != "":
			return _r("segue_" + tail, 0.93, say("fu_" + tail, e, post), {"tema": m.tema, "again": true, "porque": m.porque})
	if f.subj == "voce" and " me acha" in " " + text or text.begins_with("eu sou ") or text.begins_with("sou "):
		var mine := Answers.find("chefe", f, b_of(f))
		if mine.is_empty():
			mine = {"q": {"id": "acha", "fonte": "acha_chefe"}}
		return _from(c, mine.q, f, 0.96)
	if (" eu ou " in " " + text or text.ends_with(" ou eu")) and not f.others.is_empty() and " mais " in " " + text:
		x.alvo = _who(f.others[0]).apelido
		return _r("comparacao", 0.97, say("comparacao", e, post, x), {"alvo": f.others[0], "emo": "divertida"})
	if f.hyp:
		return _hypothesis(c, f)
	if f.has("alts") and not f.others.size() > 1:
		return _choice(c, f)
	var b := Answers.bag(f)
	var top := _superlative(c, f, b)
	if not top.is_empty():
		return top
	var know := _knowledge(c, f, text)
	if not know.is_empty():
		return know
	var big := Answers.find("mundo", f, b)
	if not big.is_empty() and big.score >= 0.9 and f.others.is_empty():
		return _r("filosofia", 0.96, fill(choose(big.q.r, e, post, "q_" + str(big.q.id)), x), {"emo": "divertida", "porque": "já pensei nisso no ônibus, com fone sem música"})
	var likes: bool = f.cls in ["gostar", "odiar"] or f.verb in ["curtir", "preferir", "amar", "adorar", "odiar", "detestar"]
	# Sobre um colega.
	if not f.others.is_empty():
		return _about(c, f, b)
	if f.subj == "ele" and f.others.is_empty() and sim != null:
		return _r("ele_quem", 0.7, say("ele_quem", e, post))
	# Sobre o chefe.
	var me := _mentions_me(f)
	if me:
		var got := Answers.find("chefe", f, b)
		if not got.is_empty():
			return _from(c, got.q, f, 0.93)
	# "qual sua comida favorita", "que música você mais gosta"
	if f.qu in ["qual", "que", "quais"] and (b.w.has("favorito") or b.w.has("favorita") or b.w.has("preferido") or b.w.has("preferida") or likes):
		for t: Dictionary in f.toks:
			var cat := str(FAV.get(str(t.n), ""))
			if cat != "":
				var fv := Tastes.fav(e, cat)
				return _r("favorito", 1.0, "%s. %s." % [Answers.cap(fv[0]), Answers.cap(fv[1])], {"porque": fv[1], "tema": Tastes.topic_of(f), "emo": "feliz"})
	if f.subj == "eu" and f.verb in ["melhorar", "mudar", "corrigir"] or b.w.has("defeito") and b.w.has("meu"):
		return _r("feedback", 0.96, say("feedback", e, post), {"emo": "neutra", "ef": {"confianca": 1.5, "respeito": 1}, "porque": "você perguntou, e quase ninguém pergunta"})
	if f.subj == "eu" and f.modal == "poder" and not f.qu in ["que", "como"] or text.begins_with("posso ") or text.begins_with("da para eu"):
		return _may_i(c, f)
	if b.v.has("fazer") and f.subj == "eu" and f.qu == "que" and not b.w.has("te") or text.begins_with("devo ") or "sera que eu devo" in text or (f.subj == "eu" and f.modal in ["dever", "ter_que"]):
		return _r("que_faco", 0.92, say("que_faco", e, post, x), {"emo": "preocupada"})
	var about_npc: bool = f.subj in ["voce", ""] or b.w.has("seu") or b.w.has("sua") or b.w.has("te") or b.w.has("voce")
	if likes and about_npc and f.obj.size() > 0 and not me:
		return _taste(c, f)
	if about_npc:
		var own := Answers.find("eu", f, b)
		if not own.is_empty() and own.score >= 0.9:
			var old: bool = str(c.parsed.get("vida", "")) != "" and str(own.q.get("fonte", "")).begins_with("vida:") or own.q.id in ["humor", "fazendo", "por_que_aqui", "amigo_aqui", "lembra", "mudaria", "nome"]
			return _from(c, own.q, f, 0.5 if old else 0.95)
	var firm := Answers.find("empresa", f, b)
	if sim != null and not firm.is_empty():
		return _from(c, firm.q, f, 0.52 if firm.q.id in ["projeto", "rolando", "moral", "fofoca"] else 0.94)
	if f.verb == "saber" and not f.sub.is_empty() and f.sub.subj in ["eu", "nos"]:
		var known: bool = Tastes.roll(e, "sabia|" + str(f.sub.norm)) > 0.45
		_echo(c, f.sub)
		var told := _report(c, f.sub)
		return _r("sabia", 0.97, (say("sabia_sim" if known else "sabia_nao", e, post) + " " + (str(told.get("line", "")) if not known and str(told.get("act", "")).begins_with("relato_") else "")).strip_edges(), {"sobre_mim": true, "ask_text": told.get("ask_text", ""), "emo": told.get("emo", "neutra")})
	if f.verb in ["achar", "pensar"] and about_npc and f.core == "" and f.sub.is_empty() and m.dia == _today():
		var o := _who(str(m.alvo)) if m.alvo != "" and int(m.turnos) - int(m.get("alvo_em", 0)) <= 1 else null
		if o != null:
			f.others = [o.id]
			var mine := _about(c, f, {"w": {"acha": true}, "v": {"achar": true}, "text": "", "tense": "", "prog": false})
			mine.sure = 0.96
			return mine
		if m.tema != "" and Tastes.topics.has(m.tema):
			return _speak_topic(c, m.tema, "pergunta", 0.96)
	if f.verb in ["achar", "pensar", "acreditar"] and about_npc:
		return _think(c, f)
	if f.subj == "voce" and f.tense == "pret" and f.verb in ["ver", "assistir", "ouvir", "escutar", "ler", "acompanhar"] and not b.w.has("ja"):
		var saw := Tastes.roll(e, "viu|%d|%s" % [_today(), f.core]) > 0.42
		return _r("viu", 0.93, say("viu_sim" if saw else "viu_nao", e, post, x), {"tema": Tastes.topic_of(f), "emo": "divertida"})
	if f.subj == "voce" and f.tense in ["pret", "part", "impf"] and (b.w.has("ja") or f.act == "sim_nao"):
		return _have_you(c, f)
	if f.subj == "voce" and (f.modal in ["saber", "conseguir"] or f.verb == "saber"):
		var can := Tastes.thing(e, "sabe|" + str(f.verb) + str(f.core)) != "nao"
		return _r("sabe", 0.88, say("sabe_sim" if can else "sabe_nao", e, post, x), {"tema": Tastes.topic_of(f)})
	if f.subj == "voce" and (f.tense == "cond" or f.modal in ["querer", "ter_coragem"] or f.verb in ["topar", "aguentar", "encarar"]):
		var would := Tastes.roll(e, "faria|" + str(x.inf)) + e.t("excessos") * 0.4 - 0.2 > 0.42
		return _r("faria", 0.9, say("faria_sim" if would else "faria_nao", e, post, x), {"emo": "divertida"})
	return _open_question(c, f)


static func b_of(f: Dictionary) -> Dictionary:
	return Answers.bag(f)


func _mentions_me(f: Dictionary) -> bool:
	if f.subj == "eu" and not f.modal == "poder":
		return true
	for t: Dictionary in f.toks:
		if t.n in ["mim", "me", "comigo", "meu", "minha"]:
			return true
	return false


func _from(c: Dictionary, q: Dictionary, f: Dictionary, sure: float, other: Employee = null) -> Dictionary:
	var e: Employee = c.e
	if q.has("tema"):
		return _speak_topic(c, str(q.tema), "pergunta", sure)
	var extra := {"act": q.id}
	if q.has("ask"):
		extra.ask_text = q.ask[rng.randi() % q.ask.size()]
	if q.has("fonte"):
		var got := Answers.source(q.fonte, e, f, c.post, sim, other)
		if got.is_empty():
			return {}
		if got.x.has("porque"):
			extra.porque = got.x.porque
		if got.key in ["humor_ruim", "humor_pessimo", "caixa_ruim", "colega_mal", "motivo_vida"]:
			extra.emo = "triste"
		elif got.key.ends_with("_pessimo") or got.key in ["acha_ruim", "gosta_nao", "brava_sim"]:
			extra.emo = "brava"
		elif got.key in ["humor_otimo", "gosta_muito", "acha_otimo", "aparencia_boa", "pet_sim"]:
			extra.emo = "feliz"
		elif got.key in ["boato", "fama_boato", "briga_andar"]:
			extra.emo = "divertida"
			sure = 1.0
		elif got.key.begins_with("ferido_") or got.key.begins_with("briga_"):
			extra.emo = "brava" if got.key != "briga_paz" else "neutra"
			sure = maxf(sure, 0.97)
		elif got.key in ["aposta_vicio", "aposta_perde", "vaga_conta"]:
			extra.emo = "triste"
		elif got.key in ["tela_mente", "tela_troca", "tela_nega", "tela_viu", "adulto_nega", "adulto_conta", "robo_nega", "bico_nega", "vaga_nega", "aposta_nega"]:
			extra.emo = "envergonhada"
		if got.x.has("_boato"):
			extra.boato_dito = got.x._boato
		return _r(q.id, sure, source_line(got, e, c.post, c.x), extra)
	return _r(q.id, sure, fill(choose(q.r, e, c.post, "q_" + q.id), c.x), extra)


func _about(c: Dictionary, f: Dictionary, b: Dictionary) -> Dictionary:
	var o := _who(f.others[0])
	if o == null:
		return {}
	var got := Answers.find("colega", f, b)
	if got.is_empty() and f.cls in ["gostar", "odiar", "achar"]:
		got = {"q": {"id": "gosta_voce", "fonte": "colega_opiniao"}}
	if got.is_empty():
		var how := Answers.source("colega_opiniao", c.e, f, c.post, sim, o)
		var line := say("simnao_talvez" if f.act == "sim_nao" else "tema_nome", c.e, c.post, {"alvo": o.apelido, "opiniao": Answers.line_of(how.key, c.e, sim, {"alvo": o.apelido})})
		return _r("colega", 0.92, line, {"alvo": o.id})
	var r := _from(c, got.q, f, 0.55 if got.q.id in ["gosta_voce", "como"] else 0.96, o)
	if not r.is_empty():
		r.alvo = o.id
		r.line = OfficeSim.gtext(r.line, o.sexo == "f")
	return r


func _superlative(c: Dictionary, f: Dictionary, b: Dictionary) -> Dictionary:
	if sim == null or f.qu != "quem" or not (b.w.has("mais") or b.w.has("menos") or b.w.has("melhor") or b.w.has("pior")):
		return {}
	var word := ""
	for t: Dictionary in f.toks:
		if Answers.bank.mais.has(str(t.n)):
			word = t.n
	if word == "":
		word = "competente" if b.w.has("melhor") else ("burro" if b.w.has("pior") else "")
	if word == "":
		return {}
	var o := Answers.superlative(c.e, word, sim, b.w.has("menos"))
	if o == null:
		return {}
	c.x.alvo = o.apelido
	var key := "mais_eu" if o == c.e else "mais"
	return _r("mais", 1.0, source_line({"key": key, "x": {}}, c.e, c.post, c.x), {"alvo": o.id if o != c.e else "", "emo": "divertida"})


func _knowledge(c: Dictionary, f: Dictionary, text: String) -> Dictionary:
	var know: Dictionary = Tastes.facts
	var ask := ""
	if "capital" in text:
		for place: String in know.capitais:
			if (" " + text + " ").contains(" " + place + " "):
				ask = know.capitais[place]
	else:
		for row: Dictionary in know.cultura:
			for k: String in row.k:
				var all := true
				for w: String in k.split(" "):
					if not w in text:
						all = false
				if all:
					ask = row.r
	if ask == "":
		return {}
	var wise: bool = c.e.habilidade * 0.7 + Tastes.roll(c.e, "sabe" + ask) * 0.6 > 0.42
	c.x.saber = ask
	c.x.saber_min = ask
	return _r("cultura", 1.0, say(("capital" if "capital" in text else "cultura_sabe") if wise else "cultura_nao", c.e, c.post, c.x))


func _hypothesis(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var text := str(f.norm)
	var map: Dictionary = Tastes.facts.hipoteses
	# A pergunta pode ter vindo em outra oração: "se você fosse um bicho, qual seria?"
	for key: String in map:
		if (" " + text + " ").contains(key):
			var path: PackedStringArray = str(map[key]).split(".")
			if path[0] == "favoritos":
				var fv := Tastes.fav(e, path[1])
				return _r("hipotese", 1.0, "%s. %s." % [Answers.cap(fv[0]), Answers.cap(fv[1])], {"porque": fv[1], "emo": "divertida"})
			var said := Tastes.fact(e, path[1])
			var lead := {"superpoder": "Eu queria ", "ilha": "Levava "}.get(path[1], "") as String
			return _r("hipotese", 1.0, lead + (Answers.low(said) if lead != "" else said) + ("" if said.right(1) in [".", "!", "?"] else "."), {"emo": "divertida"})
	var cond := Clause.flip(f.toks)
	for cut: String in ["e se ", "se ", "imagina se ", "suponha que ", "imagina que "]:
		cond = cond.trim_prefix(cut)
	c.x.cond = cond if cond.split(" ").size() <= 10 else "isso acontecesse"
	return _r("hipotese", 0.98, fill(choose(Tastes.facts.hipotese_livre, e, c.post, "hipotese"), c.x), {"emo": "divertida"})


func _choice(c: Dictionary, f: Dictionary) -> Dictionary:
	var got := Tastes.prefer(c.e, f.alts[0], f.alts[1])
	c.x.escolha = got[0]
	c.x.escolha_min = got[0]
	c.x.motivo = ""
	var why := ""
	if got[1] != "" and Tastes.stance(c.e, got[1]) == "gosta":
		why = choose(Tastes.topics[got[1]].gosta, c.e, c.post, "t_" + got[1])
	else:
		why = say("prefere_motivo", c.e, c.post)
	c.x.motivo = why
	return _r("prefere", 0.98, say("prefere", c.e, c.post, c.x), {"tema": got[1], "porque": "é assim que eu sou, e a outra opção não me chama", "emo": "divertida"})


func _may_i(c: Dictionary, f: Dictionary) -> Dictionary:
	var text := str(f.norm)
	if f.cls in ["falar"] or "contar" in text or "falar" in text:
		return _r("posso", 0.9, say("posso_contar", c.e, c.post))
	if "pergunt" in text:
		return _r("posso", 0.9, say("posso_perguntar", c.e, c.post))
	if f.verb in ["abracar", "beijar"] or "abraco" in text or "beijo" in text:
		var ok: bool = c.e.v("simpatia") > (0.45 if "abra" in text else 0.9)
		return _r("posso", 0.9, say("posso_sim" if ok else "posso_nao", c.e, c.post), {"gesto": "hug" if ok else "", "emo": "feliz" if ok else "envergonhada"})
	var bad: bool = f.cls in ["corpo", "crime", "agredir", "morte"] or f.verb in ["mijar", "cagar", "bater", "demitir", "quebrar", "gritar", "xingar", "cortar"]
	return _r("posso", 0.86, say("posso_nao" if bad else "posso_sim", c.e, c.post), {"emo": "surpresa" if bad else "neutra"})


func _taste(c: Dictionary, f: Dictionary) -> Dictionary:
	var topic := Tastes.topic_of(f)
	if topic != "":
		return _speak_topic(c, topic, "pergunta", 0.95)
	var how := Tastes.thing(c.e, str(f.core))
	return _r("gosto", 0.95, say("gosto_coisa_" + how, c.e, c.post, c.x), {"porque": "é uma coisa de gosto, não tem muita ciência", "nucleo": f.core})


## Fala sobre um assunto cadastrado. `mode`: pergunta, concorda_gosta, concorda_odeia, tema.
func _speak_topic(c: Dictionary, id: String, mode: String, sure: float) -> Dictionary:
	var e: Employee = c.e
	var t: Dictionary = Tastes.topics[id]
	var how := Tastes.stance(e, id)
	var motive := choose(t[how], e, c.post, "t_%s_%s" % [id, how])
	c.x.motivo = motive
	c.x.tema = t.nome
	var key := ""
	match mode:
		"pergunta":
			key = {"gosta": "gosta_pergunta", "odeia": "odeia_pergunta", "tanto_faz": "tanto_pergunta"}[how]
		"gosta":
			key = {"gosta": "gosto_concorda", "odeia": "gosto_discorda", "tanto_faz": "gosto_neutro"}[how]
		"odeia":
			key = {"gosta": "odeia_discorda", "odeia": "odeia_concorda", "tanto_faz": "gosto_neutro"}[how]
		_:
			key = "tema_abre"
	var line := say(key, e, c.post, c.x)
	var again: bool = c.m.tema == id and c.m.dia == _today()
	var told: Array = memo(e).ditas.get("c_" + id, [])
	if again and told.size() < t.caso.size() and rng.randf() < 0.7 or mode == "tema" and told.is_empty() and rng.randf() < 0.3:
		line = choose(t.caso, e, c.post, "c_" + id)
	elif line.length() < 95 and told.size() < t.caso.size() and rng.randf() < 0.3 + e.t("sociabilidade") * 0.3:
		line += " " + choose(t.caso, e, c.post, "c_" + id)
	var other: Array = t[how].filter(func(s: String) -> bool: return s != motive)
	return _r("assunto", sure, line, {"tema": id, "emo": {"gosta": "feliz", "odeia": "brava", "tanto_faz": "neutra"}[how] if not id in ["morte", "saude", "guerra", "crime", "medo"] else "triste",
		"porque": Answers.low(str(other[rng.randi() % other.size()] if not other.is_empty() else motive).lstrip("+-!*").trim_suffix(".")), "ask_text": t.pergunta[rng.randi() % t.pergunta.size()]})


func _think(c: Dictionary, f: Dictionary) -> Dictionary:
	if not f.sub.is_empty():
		var inner: Dictionary = f.sub
		var topic := Tastes.topic_of(inner)
		_echo(c, inner)
		var p := Tastes.roll(c.e, "acha|" + str(inner.norm)) + float(inner.val) * 0.15 * (1.0 if c.e.v("humor") > 0.5 else -1.0)
		var line := say("simnao_sim" if p > 0.55 else ("simnao_nao" if p < 0.32 else "simnao_talvez"), c.e, c.post)
		if topic != "" and not inner.subj == "eu":
			line += " " + choose(Tastes.topics[topic][Tastes.stance(c.e, topic)], c.e, c.post, "t_" + topic)
		return _r("acha", 0.9, line, {"tema": topic})
	var id := Tastes.topic_of(f)
	if id != "":
		return _speak_topic(c, id, "pergunta", 0.94)
	if f.core == "" or f.core in ["isso", "disso", "ideia"]:
		return _r("acha", 0.45, say("simnao_talvez", c.e, c.post))
	return _r("acha", 0.9, say("gosto_coisa_" + Tastes.thing(c.e, str(f.core)), c.e, c.post, c.x))


func _have_you(c: Dictionary, f: Dictionary) -> Dictionary:
	var topic := Tastes.topic_of(f)
	var bold: float = c.e.t("excessos") * 0.4 - c.e.t("etica") * (0.6 if f.cls in ["crime", "agredir", "beber"] else 0.0)
	var did := Tastes.roll(c.e, "ja|" + str(f.verb) + str(f.core)) + bold > 0.42
	if not did:
		return _r("ja_fez", 0.92, say("ja_fez_nao", c.e, c.post), {"tema": topic, "ask_text": "E você?"})
	if topic != "" and not topic in ["trabalho", "colega"]:
		c.x.caso = choose(Tastes.topics[topic].caso, c.e, c.post, "c_" + topic)
		return _r("ja_fez", 0.95, say("ja_fez_sim", c.e, c.post, c.x), {"tema": topic, "emo": "divertida"})
	return _r("ja_fez", 0.92, say("ja_fez_sim_seco", c.e, c.post), {"emo": "divertida", "ask_text": "E você, já?"})


func _open_question(c: Dictionary, f: Dictionary) -> Dictionary:
	var topic := Tastes.topic_of(f)
	if topic != "" and (f.act == "sim_nao" or f.qu in ["que", "qual", "como"]) and rng.randf() < 0.75:
		var r := _speak_topic(c, topic, "tema", 0.55)
		if f.act == "sim_nao":
			var p := Tastes.roll(c.e, "sn|" + str(f.norm))
			r.line = say("simnao_sim" if p > 0.6 else ("simnao_nao" if p < 0.3 else "simnao_talvez"), c.e, c.post) + " " + choose(Tastes.topics[topic][Tastes.stance(c.e, topic)], c.e, c.post, "t_" + topic)
		return r
	if f.act == "sim_nao":
		var p := Tastes.roll(c.e, "sn|" + str(f.norm))
		return _r("simnao", 0.5, say("simnao_sim" if p > 0.6 else ("simnao_nao" if p < 0.3 else "simnao_talvez"), c.e, c.post))
	c.x.chute = str([3, 7, 12, 40, 99, 250][int(Tastes.roll(c.e, str(f.norm)) * 6) % 6])
	var key := {"por que": "porque_mundo", "quem": "quem_mundo", "quando": "quando_mundo", "onde": "onde_mundo", "aonde": "onde_mundo", "como": "como_mundo", "quanto": "quanto_mundo", "quantos": "quanto_mundo", "quantas": "quanto_mundo", "quanta": "quanto_mundo", "qual": "qual_mundo", "quais": "qual_mundo"}.get(str(f.qu), "que_mundo") as String
	if f.qu == "por que" and f.subj == "voce":
		return _r("porque_voce", 0.88, say("porque_voce", c.e, c.post), {"porque": "eu nunca parei pra pensar nisso até agora"})
	if f.qu == "por que":
		# "por que você tá aqui" com a pergunta já embutida no eco.
		c.x.eco = str(c.x.eco).trim_prefix("por que ").trim_prefix("porque ")
		c.x.eco_seco = c.x.eco
	var line := say(key, c.e, c.post, c.x)
	if line == "":
		line = say("fallback_seco", c.e, c.post)
	return _r("mundo", 0.5, line)


## "E você?": devolve para a pessoa o que o jogador acabou de contar ou o assunto da vez.
func _bounce(c: Dictionary) -> Dictionary:
	var m: Dictionary = c.m
	if m.dia == _today() and m.tema != "" and Tastes.topics.has(m.tema):
		var r := _speak_topic(c, m.tema, "pergunta", 0.95)
		r.again = true
		return r
	if m.dia == _today() and m.get("bounce", "") != "":
		var got := Answers.find("eu", {"toks": [], "verb": "", "norm": "", "tense": ""}, {"w": {m.bounce: true}, "v": {}, "text": "", "tense": "", "prog": false})
		if not got.is_empty():
			return _from(c, got.q, {"norm": "", "words": 0, "ids": []}, 0.9)
	var mood := Answers.source("humor", c.e, {"norm": "", "words": 0}, c.post, sim)
	return _r("humor", 0.4, source_line(mood, c.e, c.post, c.x), {"porque": mood.x.porque, "again": true})


# ------------------------------------------------------------------ ordens, convites, ofertas

func _order_by(id: String) -> Dictionary:
	for o: Dictionary in Orders.data.ordens:
		if o.id == id:
			return o
	return {}


func _order(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var text := str(f.norm)
	if f.ids.has(e.id) and f.cls in ["agredir", "crime", "briga", "morte"]:
		return _r("eu_mesmo", 0.96, say("eu_mesmo", e, c.post), {"emo": "surpresa"})
	if sim != null and f.verb in ["bater", "socar", "empurrar", "estapear", "atacar"] and f.others.is_empty() and (" me " in " " + text + " " or " mim " in " " + text + " "):
		return _dare(c)
	var got := Orders.read(f, sim, e.id)
	if not got.is_empty():
		var order: Dictionary = got.order
		if order.has("acao"):
			return {"act": order.id, "sure": 0.6, "rewrite": CANON[order.acao], "line": "", "emo": "neutra"}
		if order.get("alvo", false):
			var o := _who(got.alvo)
			if o == null:
				return {}
			c.x.alvo = o.apelido
			if order.get("luta", false):
				return _sic(c, order, o)
			if not o.present() and order.has("passos"):
				return _r(order.id, 0.96, source_line({"key": "colega_fora", "x": {}}, e, c.post, c.x), {"alvo": o.id})
		if got.lugar != "":
			c.x.lugar = Answers._the(sim.layout.room_name(got.lugar))
		return _start_order(c, f, got, Orders.decide(e, order, f, c.post, sim))
	# "me fala do seu pai", "fala sobre futebol", "me conta como foi seu dia"
	if f.verb in ["falar", "contar", "dizer", "explicar", "descrever", "comentar"]:
		var b := Answers.bag(f)
		var own := Answers.find("eu", f, b)
		if not f.others.is_empty():
			return _about(c, f, b)
		if not own.is_empty() and own.score >= 1.0:
			return _from(c, own.q, f, 0.93)
		var topic := Tastes.topic_of(f)
		if topic != "":
			return _speak_topic(c, topic, "tema", 0.93)
		if f.core != "":
			return _r("explica", 0.7, say("que_mundo", e, c.post, c.x))
		return _r("explica", 0.4, say("que_coisa", e, c.post))
	if f.neg:
		return _r("ordem_neg", 0.6, choose(["Tá bom, não faço.", "Combinado, sem isso.", "Nem ia. Mas anotado."], e, c.post, "neg"))
	if f.verb in ["olhar", "ouvir", "escutar", "imaginar", "ver", "saber"] or f.verb == "":
		return _r("chama", 0.3, say("chama_atencao", e, c.post))
	return _improvise(c, f)


## "Bate no fulano": quase todo mundo recusa. Quem já não suporta o fulano, nem sempre.
func _sic(c: Dictionary, order: Dictionary, o: Employee) -> Dictionary:
	var e: Employee = c.e
	var v := _temper(e, c.post)
	v.amizade = float(e.rel(o.id).amizade) / 100.0
	var yes: bool = o.present() and sim.formula(order.topa, v) > float(order.corte)
	var line := fill(choose(order["sim" if yes else "nao"], e, c.post, "luta_" + str(yes)), c.x)
	return _r("bater", 1.0, line, {"alvo": o.id, "fight": o.id if yes else "", "emo": "brava" if yes else "surpresa", "ef": {} if yes else {"respeito": -4, "simpatia": -2}})


func _temper(e: Employee, post: Dictionary) -> Dictionary:
	return {"temperamento": e.t("temperamento"), "etica": e.t("etica"), "empatia": e.t("empatia"), "estresse": e.v("estresse"), "medo": e.v("medo"), "respeito": e.v("respeito"), "simpatia": e.v("simpatia"), "raiva": float(post.raiva)}


## "Me bate, então." Quem está por um fio aceita o convite.
func _dare(c: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var d: Dictionary = Orders.data.desafio
	var yes: bool = sim.formula(d.topa, _temper(e, c.post)) > float(d.corte)
	return _r("desafio", 1.0, fill(choose(d["sim" if yes else "nao"], e, c.post, "desafio_" + str(yes)), c.x), {"fight": "_chefe" if yes else "", "emo": "brava" if yes else "surpresa"})


## Ordem que ninguém cadastrou: a pessoa entende, julga e dá um jeito (ou recusa).
func _improvise(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var cls := str(f.cls)
	var g: Dictionary = Orders.data.generico
	if cls in ["crime", "agredir", "morte"]:
		return _r("recusa_etica", 0.95, fill(choose(Orders.data.recusa_etica, e, c.post, "retica"), c.x), {"emo": "brava", "ef": {"respeito": -2, "simpatia": -1}})
	if cls in ["sexo"]:
		return _r("assedio", 0.95, say("assedio", e, c.post), {"emo": "brava", "assedio": true})
	var kind := "trabalho" if cls in ["trabalho", "escrever", "pensar", "criar", "estudo"] else ("fora" if cls in ["mover", "comprar", "social", "pegar", "ganhar", "viagem"] else "aqui")
	var fake := {"id": "livre_" + str(f.verb), "custo": 0.12 if kind != "aqui" else 0.2, "timidez": 0.1 if kind == "aqui" else 0.0}
	var topa := Orders.decide(e, fake, f, c.post, sim)
	if topa in ["sim", "mal"]:
		var line := fill(choose(g[kind].sim, e, c.post, "gen_" + kind), c.x)
		var r := _r("ordem_livre", 0.62, line, {"emo": "surpresa" if kind == "aqui" else "neutra"})
		if g[kind].has("passos"):
			r.job = {"id": "livre", "nome": str(c.x.inf), "passos": g[kind].passos, "x": c.x.inf, "fim": g[kind].get("fim", [])}
		return r
	return _r("ordem_livre", 0.62, fill(choose(g[kind].get("nao", Orders.data.recusa), e, c.post, "gnao_" + kind), c.x), {"emo": "neutra"})


func _start_order(c: Dictionary, f: Dictionary, got: Dictionary, topa: String, line := "") -> Dictionary:
	var e: Employee = c.e
	var order: Dictionary = got.order
	var d: Dictionary = Orders.data
	var x: Dictionary = c.x
	if got.x != "":
		x.x = got.x
	if topa == "assedio":
		return _r("assedio", 1.0, say("assedio", e, c.post), {"emo": "brava", "assedio": true})
	if topa in ["etica", "perigo"]:
		return _r("recusa", 1.0, fill(choose(d["recusa_" + topa], e, c.post, "recusa_" + topa), x), {"emo": "brava", "ef": order.get("ef", {"respeito": -2})})
	if topa == "nao":
		return _r("recusa", 0.97, fill(choose(order.get("nao", d.recusa), e, c.post, "nao_" + order.id), x), {"emo": "brava" if warmth(e, c.post) == "-" else "neutra", "ordem": order.id})
	var out := _r(order.id, 0.97, line, {"ordem": order.id, "ef": order.get("ef", {}), "emo": "neutra"})
	if order.has("tela"):
		if ScreenTalk.clean_line(e, order, sim, x):
			out.line = fill(choose(order.limpo, e, c.post, "limpo_" + order.id), x)
			return out
		out.tela = order.tela
		out.emo = "divertida" if order.tela == "juntar" else "envergonhada"
	if line == "":
		var pool: Array = order.get("mal" if topa == "mal" else "sim", [])
		if pool.is_empty():
			pool = d.aceita_mal if topa == "mal" else (d.aceita if not order.has("fala_de") else [])
		out.line = fill(choose(pool, e, c.post, topa + "_" + order.id), x)
	if order.has("fala_de"):
		out.line = (out.line + " " + _perform(c, f, order.fala_de)).strip_edges()
		out.emo = "divertida" if order.fala_de in ["piada", "charada", "imitar", "cantar", "palavrao"] else "neutra"
		if order.fala_de == "calar":
			out.emo = "triste"
	if order.has("gesto"):
		out.gesto = order.gesto
		if not order.has("fala_de"):
			out.emo = {"cry": "triste", "shout": "brava"}.get(order.gesto, "divertida")
	if order.get("para", false):
		out.stop = true
	if order.has("atividade"):
		out.job = {"id": order.id, "atividade": order.atividade}
	elif order.has("passos"):
		out.job = {"id": order.id, "nome": fill(order.nome, x), "passos": order.passos, "alvo": got.alvo, "lugar": got.lugar, "x": x.get("x", ""), "message": got.message,
			"fim": order.get("fim", []), "chegou": order.get("chegou", []), "caixa": order.get("caixa", {}), "mal": topa == "mal"}
	return out


func _perform(c: Dictionary, f: Dictionary, what: String) -> String:
	var e: Employee = c.e
	match what:
		"conselho":
			return Tastes.fact(e, "conselho") + "."
		"emprestar":
			return ""
		"imitar":
			var who: Dictionary = banks.show.imitar
			for t: Dictionary in f.toks:
				for k: String in who:
					if str(t.n).begins_with(k.left(maxi(4, k.length() - 1))) and k != "_":
						return who[k]
				if t.n in ["mim", "chefe"] or t.n == "eu":
					return who.chefe
			for id: String in f.others:
				var o := _who(id)
				if o != null and o.act.get("fala", "") != "":
					return "Peraí... \"%s\" Igualzinho, né?" % sim.social.bark(o, str(o.act.fala), 3)
			return fill(who._, c.x)
	return fill(choose(banks.show.get(what, []), e, c.post, "show_" + what), c.x)


func _invite(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	# "quer um café?", "aceita uma água?"
	if f.get("want", false) and f.modal == "":
		var topic := Tastes.topic_of(f)
		if f.money > 0.0:
			c.x.dinheiro = "R$ %d" % int(f.money)
			return _r("oferta", 0.6, say("oferta_dinheiro", e, c.post, c.x), {"emo": "surpresa"})
		if topic != "" and Tastes.stance(e, topic) == "odeia":
			return _r("oferta", 0.8, say("oferta_recusa", e, c.post, c.x))
		return _r("oferta", 0.8, say("oferta_aceita", e, c.post, c.x), {"emo": "feliz", "ef": {"simpatia": 1}, "tema": topic})
	if f.verb in ["trabalhar", "produzir", "focar"]:
		return _r("convite", 0.6, say("nos_vamos", e, c.post))
	if f.verb == "" and f.core == "":
		return _r("convite", 0.3, say("nos_vamos", e, c.post))
	var topic := Tastes.topic_of(f)
	var s := e.v("simpatia") * 0.7 + e.t("sociabilidade") * 0.35 + e.v("energia") * 0.2 - float(c.post.raiva) * 0.7
	if topic != "":
		s += clampf(Tastes.leaning(e, topic), -0.5, 0.6) * 0.45
	c.x.detalhe = say("convite_detalhe", e, c.post)
	if s > 0.52:
		var out := _r("convite", 0.82, say("convite_sim", e, c.post, c.x), {"emo": "feliz", "ef": {"simpatia": 1, "humor": 1}, "tema": topic})
		if sim != null and (f.cls in ["mover", "comer", "beber"] or f.verb in ["ir", "sair", "andar", "tomar", "almocar", "conversar", "dar"]):
			out.job = {"id": "seguir", "nome": "acompanhando você", "passos": [{"faz": "seguir", "min": 40}]}
		elif f.verb == "dancar":
			out.gesto = "dance"
		return out
	return _r("convite", 0.82, say("convite_talvez" if s > 0.34 else "convite_nao", e, c.post, c.x), {"tema": topic})


func _offer(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	if f.money > 0.0:
		c.x.dinheiro = "R$ %s" % (sim._money(f.money) if sim != null else str(int(f.money)))
		return _r("oferta", 0.85, say("oferta_dinheiro", e, c.post, c.x), {"emo": "surpresa", "dinheiro": f.money})
	if f.verb == "pagar" and f.core in ["", "semana", "mes", "amanha", "sexta", "segunda", "depois"]:
		return _r("te_pago", 0.9, say("te_pago", e, c.post), {"emo": "neutra"})
	if f.verb in ["ajudar", "apoiar"] or "ajud" in str(f.norm):
		return _r("oferta", 0.5, say("oferta_ajuda", e, c.post, c.x), {"emo": "feliz"})
	var topic := Tastes.topic_of(f)
	var no: bool = topic != "" and Tastes.stance(e, topic) == "odeia" or e.v("simpatia") < 0.25
	return _r("oferta", 0.8, say("oferta_recusa" if no else "oferta_aceita", e, c.post, c.x), {"emo": "neutra" if no else "feliz", "ef": {"simpatia": 1}, "tema": topic})


func _wish(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	# "quero água", "preciso de um café": pedido disfarçado.
	if sim != null:
		var probe: Dictionary = f.duplicate()
		probe.verb = "querer"
		for id: String in ["agua", "cafe"]:
			var o := _order_by(id)
			if f.core in o.n and f.modal == "":
				if id == "cafe":
					return {"act": "cafe", "sure": 0.6, "rewrite": CANON.mandar_cafe, "line": "", "emo": "neutra"}
				return _start_order(c, f, {"order": o, "x": "", "inf": "", "alvo": "", "lugar": "", "message": {}}, Orders.decide(e, o, f, c.post, sim))
	var topic := Tastes.topic_of(f)
	if f.modal in ["querer", "precisar", "pensar"]:
		return _r("desejo", 0.85, say("desejo_acao", e, c.post, c.x), {"tema": topic, "emo": "divertida", "fato": _fact(c, f, "desejo", "Você ainda quer {inf}?")})
	return _r("desejo", 0.8, say("desejo_eu", e, c.post, c.x), {"tema": topic})


# ------------------------------------------------------------------ opiniões, temas e relatos

func _opinion(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var post: Dictionary = c.post
	if f.verb in ["achar", "pensar"] and not f.sub.is_empty():
		var inner: Dictionary = f.sub
		_echo(c, inner)
		inner.words = f.words
		if inner.subj in ["eu", "nos"] and inner.act != "opiniao":
			return _report(c, inner)
		if inner.act in ["opiniao", "relato"] and (inner.val != 0 or inner.subj in ["voce", "nome", "ele"]):
			return _opinion(c, inner) if inner.act == "opiniao" else _report(c, inner)
		var topic := Tastes.topic_of(inner)
		if topic != "":
			return _speak_topic(c, topic, "tema", 0.86)
		return _r("opiniao", 0.8, say("opiniao_geral", e, post, c.x))
	var likes: bool = f.cls in ["gostar"] or f.verb in ["gostar", "adorar", "amar", "curtir", "preferir"]
	var hates: bool = f.cls in ["odiar"] or f.verb in ["odiar", "detestar"]
	if f.neg and (likes or hates):
		var swap := likes
		likes = hates
		hates = swap
	if f.subj == "eu" and (likes or hates):
		if f.get("to_you", false) or f.core == "" and "voce" in str(f.norm):
			return _r("sente", 0.55, say("amo_voce" if likes else "odeio_voce", e, post), {"emo": "envergonhada" if likes else "triste", "ef": {"simpatia": 2 if likes else -6, "humor": 2 if likes else -4}})
		if not f.others.is_empty():
			return _on_colleague(c, f, 1 if likes else -1)
		var id := Tastes.topic_of(f)
		if id != "":
			var r := _speak_topic(c, id, "gosta" if likes else "odeia", 0.95)
			r.fato = _fact(c, f, "gosto", "")
			return r
		return _r("gosto", 0.92, say("resposta_eu_tambem" if Tastes.thing(e, str(f.core)) == ("sim" if likes else "nao") else "gosto_coisa_" + Tastes.thing(e, str(f.core)), e, post, c.x))
	if f.subj == "voce" or (f.subj == "" and f.get("to_you", false)):
		if f.val == 0:
			return _r("observa", 0.6, say("observa", e, post, c.x))
		var looks := false
		for t: Dictionary in f.adj:
			looks = looks or str(t.n).left(5) in ["bonit", "lindo", "linda", "gato", "gata", "cheir", "elega", "chari", "atrae", "feio", "feia"]
		if f.val > 0:
			return _r("elogio", 0.45, say("elogio_npc_aparencia" if looks else "elogio_npc", e, post), {"emo": "feliz", "ef": {"simpatia": 2, "humor": 3}})
		return _r("critica", 0.45, say("critica_npc", e, post), {"emo": "triste", "ef": {"simpatia": -3, "humor": -4}})
	if not f.others.is_empty():
		return _on_colleague(c, f, int(f.val))
	if f.subj == "eu" or int(_match_event(f).get("n", 0)) >= 2:
		return _report(c, f)
	var topic := Tastes.topic_of(f)
	if topic != "" and f.val != 0:
		return _speak_topic(c, topic, "gosta" if f.val > 0 else "odeia", 0.9)
	if topic != "":
		return _speak_topic(c, topic, "tema", 0.8)
	if f.val != 0:
		var yes := Tastes.thing(e, str(f.core), int(f.val)) != "nao"
		return _r("opiniao", 0.78, say("opiniao_coisa_sim" if yes else "opiniao_coisa_nao", e, post, c.x), {"emo": "feliz" if f.val > 0 else "preocupada"})
	return _r("opiniao", 0.6, say("opiniao_geral", e, post, c.x))


## O chefe fala bem ou mal de um colega: a resposta sai da relação entre os dois, e vira memória.
func _on_colleague(c: Dictionary, f: Dictionary, val: int) -> Dictionary:
	var e: Employee = c.e
	var o := _who(f.others[0])
	if o == null:
		return {}
	c.x.alvo = o.apelido
	var bond := float(e.rel(o.id).amizade)
	if val == 0:
		var how := Answers.source("colega_opiniao", e, f, c.post, sim, o)
		c.x.opiniao = Answers.line_of(how.key, e, sim, {"alvo": o.apelido})
		return _r("colega", 0.85, OfficeSim.gtext(say("tema_nome", e, c.post, c.x), o.sexo == "f"), {"alvo": o.id})
	var agree := bond > -14.0 if val > 0 else bond < 18.0
	var key := ("opiniao_colega_boa" if val > 0 else "opiniao_colega_ruim") + ("" if agree else "_nao")
	return _r("sobre_colega", 0.93, OfficeSim.gtext(say(key, e, c.post, c.x), o.sexo == "f"), {"alvo": o.id, "comentario": {"id": o.id, "val": val}, "emo": "feliz" if val > 0 and agree else ("brava" if not agree else "divertida")})


func _topic(c: Dictionary, f: Dictionary) -> Dictionary:
	if not f.others.is_empty():
		return _on_colleague(c, f, 0)
	if f.ids.has(c.e.id) and f.words <= 2:
		return _r("chama", 0.8, say("chama_atencao", c.e, c.post), {"emo": "neutra"})
	var id := Tastes.topic_of(f)
	if id != "":
		return _speak_topic(c, id, "tema", 0.7)
	if f.core != "":
		return _r("tema", 0.5, say("tema_coisa", c.e, c.post, c.x))
	return _r("tema", 0.3, say("fallback_seco", c.e, c.post))


func _match_event(f: Dictionary) -> Dictionary:
	var best := {}
	var top := 0
	var words := {}
	for t: Dictionary in f.toks:
		words[str(t.n)] = true
	var subject := str(f.subj)
	for ev: Dictionary in banks.events.eventos:
		var s: Dictionary = ev["se"]
		var n := 0
		var ok := true
		for k: String in s:
			var hit := false
			match k:
				"cls":
					hit = f.cls in s.cls
				"verbo":
					hit = f.verb in s.verbo
				"cats":
					hit = f.cats.any(func(x: String) -> bool: return x in s.cats)
				"quem":
					hit = f.get("head_cats", []).any(func(x: String) -> bool: return x in s.quem) or ("nome" in s.quem and subject == "nome")
				"suj":
					hit = subject in s.suj or (subject == "" and "eu" in s.suj and f.person in ["1s", ""])
				"tempo":
					hit = f.tense in s.tempo
				"val":
					hit = f.val == int(s.val)
				"neg":
					hit = f.neg == bool(s.neg)
				"ativa":
					hit = not f.get("passive", false)
				"nucleo":
					hit = f.core in s.nucleo
				"palavra":
					hit = s.palavra.any(func(x: String) -> bool: return words.has(x.trim_suffix("_")))
				"nao":
					hit = not s.nao.any(func(x: String) -> bool: return words.has(x))
			if not hit:
				ok = false
				break
			n += 1
		if ok and n > top:
			top = n
			best = ev
	return {} if best.is_empty() else {"ev": best, "n": top}


func _report(c: Dictionary, f: Dictionary) -> Dictionary:
	var e: Employee = c.e
	var post: Dictionary = c.post
	if not f.sub.is_empty() and f.sub.subj in ["eu", "nos"] and f.verb in ["dizer", "falar", "contar", "descobrir", "saber", "ver", "avisar", "confirmar", "perceber", "sentir"]:
		var inner: Dictionary = f.sub
		inner.words = f.words
		inner.others = f.others
		if inner.act == "" or not _match_event(inner).is_empty():
			_echo(c, inner)
			return _report(c, inner)
	if f.subj == "voce":
		return _accuse(c, f)
	if not f.others.is_empty():
		var o := _who(f.others[0])
		c.x.alvo = o.apelido if o != null else ""
		if o != null and str(f.subj) in ["nome", "ele"]:
			var bad: bool = f.val < 0 or f.cls in ["morte", "doenca", "perder", "briga", "crime"]
			var key := "relato_colega_ruim" if bad else ("relato_colega_bom" if f.val > 0 or f.cls in ["ganhar", "casar", "nascer"] else "relato_colega")
			return _r("fofoca_chefe", 0.9, OfficeSim.gtext(say(key, e, post, c.x), o.sexo == "f"), {"alvo": o.id, "emo": "preocupada" if bad else "surpresa"})
	var got := _match_event(f)
	if f.neg and not got.is_empty() and not got.ev["se"].has("neg"):
		got = {}
	if got.is_empty():
		if f.subj == "eu" and (f.get("to_you", false) or " te " in " " + str(f.norm) + " "):
			# "nunca te mandaria embora", "vou te lembrar disso": é sobre a pessoa.
			var good: bool = f.val > 0 or f.neg and f.cls in ["agredir", "crime", "perder", "mover", "demitir"] or f.verb in ["ajudar", "apoiar", "defender", "proteger"]
			return _r("eu_te", 0.7, say("eu_te_bom" if good else ("eu_te_ruim" if f.val < 0 or f.neg else "eu_te"), e, post), {"emo": "feliz" if good else "neutra"})
		return _plain_report(c, f)
	var ev: Dictionary = got.ev
	var soft: bool = ev.id in ["cansado", "triste", "estresse", "feliz", "sono", "ideia", "demiti", "trabalhei", "fome"]
	var line := fill(choose(ev.fala, e, post, "ev_" + ev.id), c.x)
	if line == "":
		line = say("fallback_seco", e, post)
	return _r("relato_" + ev.id, 0.55 if soft else 0.96, line, {"emo": ev.emo, "ef": ev.get("ef", {}), "ask_text": fill(choose(ev.segue, e, post, "sg_" + ev.id), c.x),
		"ask_tom": "ruim" if ev.emo in ["triste", "preocupada"] else "", "fato": _fact(c, f, ev.id, str(ev.get("lembra", ""))), "gesto": {"feliz": "", "divertida": ""}.get(ev.emo, "")})


func _plain_report(c: Dictionary, f: Dictionary) -> Dictionary:
	var g: Dictionary = banks.events.generico
	var key := "bom" if f.val > 0 else ("ruim" if f.val < 0 else ("futuro" if f.tense == "fut" else "neutro"))
	if f.val == 0 and f.cls in ["perder", "briga", "doenca", "separar", "cair"]:
		key = "ruim"
	if f.val == 0 and f.cls in ["ganhar", "nascer", "casar", "festa"]:
		key = "bom"
	if f.subj in ["nos"] and f.tense in ["pres", "fut"]:
		return _r("nos", 0.5, say("nos_vamos", c.e, c.post))
	if f.subj == "vcs":
		return _r("vcs", 0.5, say("vcs", c.e, c.post))
	var topic := Tastes.topic_of(f)
	var line := fill(choose(g[key], c.e, c.post, "g_" + key), c.x)
	if line == "" or (topic != "" and key == "neutro" and rng.randf() < 0.45):
		if topic != "":
			var r := _speak_topic(c, topic, "tema", 0.62)
			r.fato = _fact(c, f, "conta", "")
			return r
		line = say("fallback_seco", c.e, c.post)
	return _r("relato", 0.62, line, {"emo": {"bom": "feliz", "ruim": "triste"}.get(key, "surpresa"), "ask_text": choose(g.segue, c.e, c.post, "g_segue"), "tema": topic,
		"ef": {"simpatia": 0.5}, "fato": _fact(c, f, "conta", "")})


func _accuse(c: Dictionary, f: Dictionary) -> Dictionary:
	if f.tense == "fut":
		return _r("voce_vai", 0.6, say("voce_vai", c.e, c.post))
	var bad: bool = f.neg or f.val < 0 or f.cls in ["perder", "crime", "briga"] or f.verb in ["atrasar", "esquecer", "errar", "faltar", "mentir", "sumir", "quebrar", "estragar", "enrolar", "dormir", "roubar"]
	if not bad:
		return _r("observa", 0.6, say("observa", c.e, c.post, c.x), {"emo": "surpresa"})
	var own: bool = c.e.t("etica") * 0.7 + c.e.t("empatia") * 0.3 - c.e.t("orgulho") * 0.5 + Tastes.roll(c.e, str(f.norm)) * 0.4 > 0.3
	return _r("acusa", 0.55, say("acusa_admite" if own else "acusa_nega", c.e, c.post, c.x), {"emo": "triste" if own else "brava"})


func _fact(c: Dictionary, f: Dictionary, id: String, recall: String) -> Dictionary:
	var eco := str(c.x.get("eco", ""))
	if eco == "" or f.subj == "voce":
		return {}
	return {"dia": _today(), "id": id, "lembra": fill(recall, c.x), "usado": false}


# ------------------------------------------------------------------ manter a conversa viva

## Decide se a pessoa devolve uma pergunta e prepara as respostas rápidas do jogador.
func _continue(c: Dictionary, r: Dictionary) -> void:
	var e: Employee = c.e
	var ask := str(r.get("ask_text", ""))
	var chatty := 0.34 + e.t("sociabilidade") * 0.45 - (0.35 if warmth(e, c.post) == "-" else 0.0)
	if r.act.begins_with("relato"):
		chatty += 0.3
	if ask != "" and not r.line.ends_with("?") and rng.randf() < chatty and ask != str(c.m.ask.get("texto", "")):
		r.line = r.line + " " + ask
		r.ask = {"texto": ask, "tom": r.get("ask_tom", "")}
	elif r.line.ends_with("?") and not r.has("ask"):
		var s := _sentences(r.line)
		r.ask = {"texto": s[-1], "tom": r.get("ask_tom", "")}
	r.sug = _suggest(c, r)


func _suggest(c: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	var ask := Language.strip(str(r.get("ask", {}).get("texto", "")))
	if ask != "":
		if ask.begins_with("quem") or "com quem" in ask:
			out = ["Um amigo meu", "Prefiro não dizer"]
		elif ask.begins_with("quando") or "quanto tempo" in ask:
			out = ["Faz pouco tempo", "Já faz uns anos"]
		elif ask.begins_with("onde") or "pra onde" in ask:
			out = ["Aqui perto", "Bem longe daqui"]
		elif ask.begins_with("como") or ask.begins_with("o que") or ask.begins_with("qual"):
			out = ["Longa história", "E você?"]
		else:
			out = ["Sim", "Não muito"]
	if r.get("porque", "") != "":
		out.append("Por quê?")
	if r.has("job"):
		out = ["Valeu!", "Deixa pra lá, não precisa mais"]
	elif r.get("alvo", "") != "" and sim != null:
		var o := _who(r.alvo)
		if o != null:
			out.append("Chama %s pra mim" % o.apelido)
			out.append("O que %s acha de mim?" % o.apelido)
	if r.get("tema", "") != "" and Tastes.topics.has(r.tema):
		out.append("Conta uma história sobre isso")
	if not "E você?" in out and r.act.begins_with("relato"):
		out.append("E você, como está?")
	return out.slice(0, 4)


# ------------------------------------------------------------------ gravar

## Guarda o que foi dito e aplica efeitos. O jogo chama depois de escolher este plano.
func commit(e: Employee, r: Dictionary) -> void:
	var m := memo(e)
	var today := _today()
	var clima := heat(e)
	if m.dia != today:
		m.turnos = 0
		m.tema = ""
		m.porque = ""
		m.foras = 0
		m.cortes = 0
	m.dia = today
	m.clima = clampf(clima + float(r.get("heat", 0.0)), 0.0, 100.0)
	if r.has("attraction"):
		e.atracao_chefe = clampf(e.atracao_chefe + float(r.attraction), 0.0, 1.0)
	m.foras = int(m.get("foras", 0)) + int(r.get("strike", false))
	m.cortes = int(m.get("cortes", 0)) + int(r.get("corte", false))
	m.turnos = int(m.turnos) + 1
	m.ask = r.get("ask", {})
	m.ultima = r.get("ultima", 0)
	m.sug = r.get("sug", [])
	m.vez = 1
	if r.has("conta"):
		m.conta = r.conta
	if r.get("porque", "") != "":
		m.porque = r.porque
	elif not r.get("again", false):
		m.porque = ""
	if r.get("tema", "") != "":
		m.tema = r.tema
	elif not r.act in ["porque", "sim", "nao", "resposta", "riso", "interjeicao"]:
		m.tema = ""
	if r.get("alvo", "") != "":
		m.alvo = r.alvo
		m.alvo_em = m.turnos
	var fact: Dictionary = r.get("fato", {})
	if not fact.is_empty():
		m.fatos.push_front(fact)
		if m.fatos.size() > 14:
			m.fatos.pop_back()
	# Papo bom aproxima, com rendimento decrescente no dia.
	var ef: Dictionary = r.get("ef", {})
	var soft := 1.0 / (1.0 + maxf(0.0, float(m.turnos) - 4.0) * 0.35)
	for k: String in ef:
		e.add(k, float(ef[k]) * (soft if float(ef[k]) > 0.0 else 1.0))
	if r.get("emo", "") in POSITIVE and m.turnos <= 8:
		e.add("humor", 0.6)
		e.add("estresse", -0.4)
	var talk: Dictionary = r.get("intriga", {})
	if not talk.is_empty():
		e.add_rel(talk.id, "amizade", float(talk.rel))
		e.mente["chefe_disse"] = {"id": talk.id, "val": signf(float(talk.rel)), "dia": today}
		if float(talk.atrito) > 0.3 and sim != null:
			sim.brawls.resent(e, sim.by_id[talk.id], str(talk.motivo), float(talk.atrito))
		if talk.crush:
			e.mente["soube_paixao"] = {"id": talk.id, "dia": today}
	if sim != null and r.has("tela"):
		sim.pcs.asked(e, r.tela)
	if sim != null and r.has("boato_dito"):
		var told := sim.rumors.by_id(int(r.boato_dito))
		if not told.is_empty():
			sim.rumors.snitched(e, told)
	if sim != null and r.get("boato", "") != "" and r.get("alvo", "") != "":
		# A chefia plantou uma história. Quem ouviu vai passar adiante com a fonte.
		sim.rumors.start(r.boato, r.alvo, {"com": e.id if r.boato == "fala_mal" else "", "forca": 0.75, "fonte": "_chefe", "verdade": false, "sabem": [e.id]})
	var said: Dictionary = r.get("comentario", {})
	if not said.is_empty():
		# Fofoca com o chefe: a opinião dele mexe um pouco na relação entre os dois.
		e.add_rel(said.id, "amizade", 1.2 * float(said.val))
		e.mente["chefe_disse"] = {"id": said.id, "val": said.val, "dia": today}


## Primeira fala do dia quando o jogador abre a conversa. Uma por dia, e nem sempre.
func opener(e: Employee, post: Dictionary) -> String:
	boot()
	var m := memo(e)
	if int(m.get("abriu", -1)) == _today():
		return ""
	m.abriu = _today()
	var line := recall(e)
	if line == "":
		var key := ""
		var v := Tastes.roll(e, "abre|%d" % _today())
		if float(post.raiva) > 0.45:
			key = "abre_brava"
		elif e.caso:
			key = "abre_caso"
		elif heat(e) > 40.0 and not e.recusou:
			key = "abre_clima"
		elif e.v("estresse") > 0.75:
			key = "abre_estresse"
		elif v > 0.52 - e.t("sociabilidade") * 0.3:
			key = "abre_leve"
		if key == "":
			return ""
		line = polish(fill(choose(banks.say[key], e, post, key), Answers.fields(e, _today(), sim)), e)
	m.dia = _today()
	m.vez = 1
	m.ask = {"texto": _sentences(line)[-1], "tom": ""} if line.ends_with("?") else {}
	return line


## Um fato de outro dia que a pessoa pode puxar por conta própria: "E o carro, já saiu da oficina?"
func recall(e: Employee) -> String:
	for f: Dictionary in memo(e).fatos:
		if not f.usado and f.lembra != "" and _today() > int(f.dia) and _today() - int(f.dia) <= 8:
			f.usado = true
			return polish(f.lembra, e)
	return ""
