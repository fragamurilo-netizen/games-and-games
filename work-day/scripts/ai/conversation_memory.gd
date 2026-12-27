extends RefCounted
## A pergunta em aberto dura uma conversa. O assunto, os combinados e as lembranças
## ficam com a pessoa. Nenhum texto livre digitado vira chave, fórmula ou dado salvo.
const Chat := preload("res://scripts/ai/chat_context.gd")
const DATA := "res://data/ia/dialogo_continuo.json"
const SUBJECTS := {"review": "a revisão", "aumento": "o aumento", "bonus": "o bônus"}
const HARM := ["xingar", "humilhar", "ameacar", "preconceito", "discriminacao"]
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func _memory(e: Employee) -> Dictionary:
	if not e.mente.has("dialogo"):
		e.mente["dialogo"] = {"topic": "", "question": "", "day": 0, "lines": {}, "last": ""}
	return e.mente.dialogo


static func _has(norm: String, group: String) -> bool:
	var padded := " " + norm + " "
	for phrase: String in data().vocabulario[group]:
		if padded.contains(" " + phrase + " "):
			return true
	return false


static func _word(norm: String, group: String) -> bool:
	return norm in data().vocabulario[group]


static func _line(e: Employee, key: String, fields: Dictionary = {}) -> String:
	var m := _memory(e)
	var pool: Array = data().estilos[e.mente.identity.style] if key == "style" else data().falas[key]
	# Ordem própria por pessoa. Percorre o conjunto inteiro antes de repetir.
	var i := int(m.lines.get(key, absi(hash(e.id + "|" + key)))) % pool.size()
	m.lines[key] = i + 1
	return str(pool[i]).format(fields)


static func _reply(e: Employee, key: String, question := "", fields: Dictionary = {}) -> Dictionary:
	var m := _memory(e)
	m.question = question
	m.last = key
	return {"id": key, "line": _line(e, key, fields)}


static func _when(s: OfficeSim, day: int, hour: float) -> String:
	var date := "hoje" if day == s.day else ("amanhã" if day == s.day + 1 else "o dia %d" % day)
	return "%s às %s" % [date, Dialogue._fmt_h(hour)]


static func _fields(s: OfficeSim, a: Dictionary) -> Dictionary:
	return {"assunto": SUBJECTS[a.kind], "quando": _when(s, a.day, a.hour)}


static func _due(s: OfficeSim, a: Dictionary) -> float:
	return (s.day - int(a.day)) * 24.0 + s.hour - float(a.hour)


static func _settle(s: OfficeSim, e: Employee, result: String) -> void:
	var m := _memory(e)
	var a: Dictionary = m.appointment
	a.status = result
	a.closed = s.day
	Chat.sync(s, e)
	var good := result in ["kept", "late"]
	var texts := {"missed": "A chefia deixou passar o prazo para %s.",
		"cancel": "A chefia cancelou o combinado sobre %s.",
		"kept": "A chefia cumpriu o combinado sobre %s.", "late": "A chefia resolveu com atraso o combinado sobre %s."}
	var points := float({"missed": -6, "cancel": -2, "kept": 5, "late": 2}[result])
	var note := str(texts[result]) % SUBJECTS[a.kind]
	e.add("simpatia", points)
	e.add("respeito", points * 0.65)
	e.add("estresse", -points * 0.8)
	e.lembrar(s.day, note)
	NpcMind.remember(e, s.day, s.abs_min, "acordo_" + result, points / 6.0, 1.3)
	s._feed("%s · %s" % [e.apelido, note], "bom" if good else "ruim", e.id)


static func check_time(s: OfficeSim, e: Employee) -> void:
	var a: Dictionary = e.mente.get("dialogo", {}).get("appointment", {})
	if a.get("status") == "pending" and _due(s, a) > 1.0:
		_settle(s, e, "missed")


static func action(s: OfficeSim, e: Employee, id: String) -> void:
	var a: Dictionary = e.mente.get("dialogo", {}).get("appointment", {})
	if id not in ["aumento", "bonus"] or a.get("kind") != id:
		return
	check_time(s, e)
	if a.status == "pending":
		_settle(s, e, "kept")
	elif a.status == "missed" and s.day - int(a.closed) <= 3:
		_settle(s, e, "late")


static func reminder(s: OfficeSim, e: Employee) -> Dictionary:
	var a: Dictionary = e.mente.get("dialogo", {}).get("appointment", {})
	if a.get("status") != "pending" or a.get("notified", false) or _due(s, a) < 0.0:
		return {}
	if s.boss.moving or s.boss.talking or not s.boss.task.is_empty() or e.v("bexiga") > 0.8:
		return {}
	var key := "due" if a.kind == "review" else "money_due"
	return {"id": "retorno", "tema": "abordagem.retorno", "line": _line(e, key, _fields(s, a))}


static func _recall(s: OfficeSim, e: Employee, a: Dictionary) -> Dictionary:
	var key := str(a.status)
	var pending := key == "pending"
	if pending:
		key = "waiting"
		if _due(s, a) >= 0.0:
			key = "due" if a.kind == "review" else "money_due"
	elif key == "missed":
		a.brought_up = true
		if a.kind != "review":
			key = "missed_money"
	return _reply(e, key, "return" if pending else "", _fields(s, a))


static func _time(s: OfficeSim, p: Dictionary) -> Dictionary:
	var text := str(p.norm)
	var hour := float(p.prazo_h)
	var day := s.day + (1 if text.contains("amanha") else 0)
	if hour >= 24.0:
		hour -= 24.0
	if (text.contains(":") or text.ends_with("h")) and hour < 0.0:
		return {"day": day, "hour": -1.0}
	if text.contains("depois do almoco") or text.ends_with("a tarde"):
		hour = 14.0
	elif text.contains("cedo") or text.ends_with("de manha"):
		hour = 10.0
	elif text.contains("mais tarde") or text.contains("daqui a pouco"):
		hour = snappedf(s.hour + 1.0, 0.25)
	elif text.ends_with("amanha"):
		hour = 10.0
	return {"day": day, "hour": hour}


static func _schedule(s: OfficeSim, e: Employee, p: Dictionary, kind: String, post: Dictionary) -> Dictionary:
	var m := _memory(e)
	var old: Dictionary = m.get("appointment", {})
	var date := _time(s, p)
	var fields := _fields(s, old) if not old.is_empty() else {}
	if old.get("status") == "pending" and old.get("moved", false):
		return _reply(e, "moved_once", "return")
	if old.get("status") == "pending" and old.kind != kind:
		return _reply(e, "busy", "return", fields)
	if old.get("closed") == s.day:
		return _recall(s, e, old)
	if float(date.hour) < 0.0 and not str(p.norm).contains(":") and not str(p.norm).ends_with("h"):
		m.kind = kind
		return _reply(e, "choose_time", "when")
	if float(date.hour) < 8.0 or float(date.hour) >= e.saida_h or _due(s, date) >= 0.0:
		m.kind = kind
		return _reply(e, "bad_clock", "when")
	date.merge({"kind": kind, "status": "pending", "moved": old.get("status") == "pending"})
	m.appointment = date
	m.topic = "promise"
	fields = _fields(s, date)
	var note := "Combinou com a chefia {assunto} para {quando}.".format(fields)
	e.lembrar(s.day, note)
	s._feed("%s · %s" % [e.apelido, note], "info", e.id)
	var key := "uncertain" if old.get("status") == "missed" else "hours"
	if kind != "review":
		key = "raise" if kind == "aumento" else "bonus"
	if post.confia < 0.35 and key == "hours":
		key = "waiting"
	return _reply(e, key, "return", fields)


static func _help(s: OfficeSim, e: Employee, pause: bool) -> Dictionary:
	var m := _memory(e)
	var a: Dictionary = m.get("appointment", {})
	if not pause and a.get("kind") == "review":
		if a.status == "pending":
			_settle(s, e, "kept")
		elif a.status == "missed" and s.day - int(a.closed) <= 3:
			_settle(s, e, "late")
			return _reply(e, "late")
	if m.get("helped") == s.day:
		return _reply(e, "already")
	m.helped = s.day
	if pause:
		m.pause_until = s.abs_min + 35.0
		e.lembrar(s.day, "A chefia liberou uma pausa.")
		return _reply(e, "break")
	e.acelera_ate = maxf(e.acelera_ate, s.abs_min + 45.0)
	e.add("estresse", -4)
	e.add("motivacao", 3)
	NpcMind.remember(e, s.day, s.abs_min, "orientou", 0.45)
	e.lembrar(s.day, "A chefia ajudou a definir a prioridade do trabalho.")
	return _reply(e, "help")


static func _task_name(task: Dictionary) -> String:
	# Não ecoar a ordem digitada inteira nem gravar trechos do jogador no histórico.
	var name := IntentParser.normalize(str(task.get("desc", "")))
	for item: String in ["a planilha", "o relatório", "a apresentação", "a proposta", "o contrato", "a petição", "a campanha", "o orçamento"]:
		if name.contains(IntentParser.normalize(item.substr(2))):
			return item
	return "a tarefa"


static func _work(s: OfficeSim, e: Employee, task: Dictionary) -> Dictionary:
	var m := _memory(e)
	m.topic = "task"
	if task.is_empty():
		if s.projects.is_empty():
			return _reply(e, "task_none")
		var project: Dictionary = s.projects[0]
		var key := "project_half" if float(project.feito) >= float(project.pontos) * 0.5 else "project"
		if int(project.prazo_dia) <= s.day:
			key = "project_risk"
		return _reply(e, key, "review")
	if task.feita:
		return _reply(e, "task_done", "review")
	var until := float(task.prazo_h) - 24.0 * (s.day - int(task.dia))
	if until < s.hour:
		return _reply(e, "task_late", "deadline")
	if until - s.hour < 1.5:
		return _reply(e, "task_question", "deadline", {"tarefa": _task_name(task)})
	var row := _reply(e, "task_still", "review")
	var part := float(task.feito) / maxf(float(task.pontos), 0.001)
	var progress := "Ainda estou no começo." if part < 0.25 else ("Já passei da metade." if part >= 0.5 else "Já avancei um pouco.")
	var due := _when(s, s.day + floori(until / 24.0), fmod(until, 24.0))
	row.line = "%s Combinei com você de entregar %s %s. " % [progress, _task_name(task), due] + row.line
	return row


static func _deadline(s: OfficeSim, e: Employee, p: Dictionary, task: Dictionary) -> Dictionary:
	if task.is_empty() or task.feita:
		return _reply(e, "task_none")
	var date := _time(s, p)
	if float(date.hour) < 0.0:
		return _reply(e, "task_move", "deadline")
	if float(date.hour) < 8.0 or float(date.hour) > e.saida_h or _due(s, date) >= 0.0:
		return _reply(e, "bad_clock", "deadline")
	task.prazo_h = float(date.hour) + 24.0 * (int(date.day) - int(task.dia))
	task.atrasada = false
	var when := _when(s, date.day, date.hour)
	e.lembrar(s.day, "Combinou novo prazo para " + when + ".")
	s._feed("%s combinou a entrega para %s." % [e.apelido, when], "info", e.id)
	return _reply(e, "task_new", "", {"quando": when})


static func _peer(s: OfficeSim, e: Employee, post: Dictionary) -> Dictionary:
	var id: String = _memory(e).peer
	var other: Employee = s.by_id.get(id)
	if other == null or other.gone():
		return _reply(e, "peer_gone")
	var fields := {"no_colega": ("na " if other.sexo == "f" else "no ") + other.apelido}
	Dialogue._person(fields, "colega", other)
	var help := s.social.recent_help(e.id, id, s.day)
	var tie: Dictionary = e.rel(id)
	var key := "peer_neutral"
	if float(post.confia) < 0.37:
		key = "peer_reserved"
	elif help in ["support", "review", "welcome"]:
		key = "peer_" + help
	elif float(tie.amizade) > 25 or float(tie.get("confianca", 0.0)) > 30:
		key = "peer_friend"
	elif float(tie.amizade) < -20:
		key = "peer_rival"
	return _reply(e, key, "", fields)


static func _life(s: OfficeSim, e: Employee, key: String, post: Dictionary) -> Dictionary:
	var m := _memory(e)
	m.topic = "life"
	m.life = key
	var known := key in e.conhecidos
	var private := key in ["estado_civil", "pet"]
	if not known and (post.medo > 0.65 or post.confia < (0.58 if private else 0.38)):
		return _reply(e, "life_private")
	if not e.vida.has(key) or (key == "pet" and e.vida.pet.is_empty()):
		return _reply(e, "life_none" if key == "pet" else "life_private")
	var answer := s._life_line(e, key)
	if answer == "":
		return _reply(e, "life_private")
	if known:
		return _reply(e, "life_recall", "", {"fato": answer})
	e.conhecidos.append(key)
	e.add("simpatia", 1.5)
	if key in ["musica", "comida", "cafe"] and not str(e.vida[key]).begins_with("não"):
		return _reply(e, "life_question", "taste", {"fato": answer})
	return {"id": "life", "line": answer}


static func _climate(s: OfficeSim, e: Employee) -> Dictionary:
	var m := _memory(e)
	var room := s.layout.room_at(e.pos)
	var degrees := s.climate.temperature(room)
	var key := "climate_comfort"
	if not s.climate.is_on(room):
		key = "climate_hot" if degrees >= 27.0 else "climate_warming"
	elif degrees >= 26.0:
		key = "climate_cooling"
	elif m.topic == "climate" and m.last in ["climate_hot","climate_cooling"]:
		key = "climate_recovered"
	m.topic = "climate"
	return _reply(e,key,"",{"graus":roundi(degrees)})


static func _mood(s: OfficeSim, e: Employee, post: Dictionary) -> Dictionary:
	var m := _memory(e)
	m.topic = "mood"
	var a: Dictionary = m.get("appointment", {})
	if a.get("status") == "missed" and not a.has("apology") and s.day - int(a.closed) <= 2 and not a.get("brought_up", false):
		a.brought_up = true
		m.topic = "promise"
		return _recall(s, e, a)
	var hurt := NpcMind.recent(e, s.day, HARM, 2)
	if not hurt.is_empty() and post.raiva > 0.36:
		return _reply(e, "public" if hurt.publico else "hurt", "hurt")
	if post.confia < 0.33 or post.medo > 0.74:
		return _reply(e, "guarded")
	if s.climate.sweat(e.id) > 0.5 and s.climate.temperature(s.layout.room_at(e.pos)) >= 27.0:
		return _climate(s,e)
	if e.v("fome") > 0.72:
		return _reply(e, "hungry", "pause")
	if e.v("energia") < 0.31:
		return _reply(e, "tired", "pause")
	var task: Dictionary = e.mente.get("tarefa", {})
	if not task.is_empty() and not task.feita and (task.atrasada or float(task.prazo_h) - (s.day - int(task.dia)) * 24.0 - s.hour < 1.5):
		return _work(s, e, task)
	if e.v("estresse") > 0.57 or e.v("humor") < 0.35:
		return _reply(e, "stress", "details")
	var key := "morning" if s.hour < 10.5 else ("evening" if s.hour >= 16.5 else "good")
	return _reply(e, key, "you")


static func resolve(s: OfficeSim, e: Employee, p: Dictionary, post: Dictionary, topic: String, intent: String) -> Dictionary:
	var pay_approach := topic == "abordagem.pedir_aumento" and intent == "dar_aumento"
	if (topic not in ["", "abordagem.retorno"] and not pay_approach) or not e.present() or not e.mente.has("identity"):
		return {}
	if float(p.grosseria) > 0.0 or float(p.explicito) > 0.0 or float(p.preconceito) > 0.0:
		return {}
	check_time(s, e)
	var text := str(p.norm)
	var m := _memory(e)
	var q := str(m.question) if m.day == s.day else ""
	if topic == "abordagem.retorno":
		q = "return"
	m.day = s.day
	m.question = ""
	if topic == "":
		if _word(text, "clima") or (m.topic == "climate" and text in ["e agora","melhorou","e ai melhorou","liguei o ar","desliguei o ar","e ai ta melhor"]):
			return _climate(s,e)
		var story := preload("res://scripts/ai/story_dialogue.gd").respond(s, e, text)
		if story != "":
			m.topic = "story"
			return {"id": "enredo", "line": story}
		var account := {} if text in IntentParser.chat_data().joke else s.ai.world.respond(e, text, post, m, q)
		if not account.is_empty():
			return account
		var invitation := s.ai.dinner.respond(e, text, m, q)
		if not invitation.is_empty():
			return invitation
		var plans := s.ai.life.respond(e, text, post, m, q)
		if not plans.is_empty():
			return plans
		var contact := Chat.respond(s, e, p, post, m, q)
		if not contact.is_empty():
			return contact
	var a: Dictionary = m.get("appointment", {})
	var task: Dictionary = e.mente.get("tarefa", {})
	var pending: bool = a.get("status") == "pending"
	var yes := _word(text, "aceitar")
	var no := _word(text, "recusar")
	var later: bool = _has(text, "depois") or text.contains(":") or text.ends_with("h") or (p.prazo_h >= 0.0 and not text.ends_with("hoje"))
	var asking: bool = p.pergunta or text.begins_with("qual ") or text.begins_with("quando ")
	var negated := _has(text, "negacao")
	var money := "aumento" if intent == "dar_aumento" else ("bonus" if intent == "dar_bonus" else "")
	if intent == "dar_tarefa" and not _has(text, "andamento") and not _has(text, "prazo") and not _has(text, "prometer"):
		return {}
	if intent in ["demitir", "xingar", "humilhar", "preconceito", "explicito", "ameacar", "despedir"]:
		return {}
	if _has(text, "cancelar") and not later and pending:
		_settle(s, e, "cancel")
		return _reply(e, "cancel")
	if (_has(text, "lembrar") and not _has(text, "andamento")) or (q == "return" and _word(text, "detalhar")):
		if not a.is_empty() and (pending or s.day - int(a.get("closed", 0)) <= 3):
			return _recall(s, e, a)
		match m.topic:
			"peer": return _peer(s, e, post)
			"mood": return _mood(s, e, post)
			"style": return _reply(e, "style", "review")
			"task": return _work(s, e, task)
			"life": return _life(s, e, m.life, post)
		return _reply(e, "no_memory")
	if intent == "pedir_desculpa" and a.get("status") == "missed" and s.day - int(a.closed) <= 3 and not a.has("apology"):
		a.apology = true
		NpcMind.remember(e, s.day, s.abs_min, "desculpa", 0.45)
		return _reply(e, "missed_apology")
	if q == "deadline" and yes:
		return _reply(e, "task_move", "deadline")
	if not negated and (_has(text, "prazo") or (q == "deadline" and later)):
		return _deadline(s, e, p, task)
	var explicit_promise := text.contains("prometo") and (money != "" or text.contains("ajudar") or text.contains("revisar"))
	var schedule_reply := q in ["review", "when", "return", "details", "pause"]
	if not negated and not (asking and money != "") and (explicit_promise or (later and (_has(text, "prometer") or schedule_reply))):
		var kind := money if money != "" else "review"
		if money == "" and q == "when":
			kind = m.get("kind", "review")
		elif money == "" and q == "return" and pending:
			kind = a.kind
		return _schedule(s, e, p, kind, post)
	if money != "" and (negated or asking or later or not _has(text, "confirmacao")):
		if pending and money == a.kind:
			return _recall(s, e, a)
		return _reply(e, "finance_no" if negated else "finance_question")
	if q == "return" and pending:
		if no:
			m.kind = a.kind
			return _reply(e, "deferral", "when")
		if yes:
			if _due(s, a) < 0.0:
				return _reply(e, "confirmed")
			if a.kind != "review":
				return _reply(e, "finance_wait")
			return _help(s, e, false)
	if text in ["quem e voce", "quem voce e", "se apresente", "qual seu nome", "qual e o seu nome", "qual e seu nome", "como voce se chama", "como se chama", "qual seu cargo", "qual e o seu cargo"]:
		m.topic = "style"
		return _reply(e, "intro", "intro")
	if q == "intro" and no:
		return _reply(e, "give_space")
	if q == "intro" and yes:
		return _reply(e, "why_work", "review")
	if q == "taste" and (yes or text in ["tambem", "eu tambem", "eu adoro", "adoro", "amo", "gosto", "tambem gosto"]):
		return _reply(e, "life_match")
	if q == "taste" and (no or text in ["nao gosto", "nao curto", "nem tanto", "nao muito"]):
		return _reply(e, "life_diff")
	if q == "hurt" and (yes or _has(text, "revisar")):
		return _reply(e, "acknowledge")
	if intent not in ["pedir_cafe", "perguntar_colega"] and p.vida != "" and (intent == "perguntar_vida" or asking):
		return _life(s, e, p.vida, post)
	if _has(text, "mal") and intent in ["nada", "perguntar_estado", "conversar", "recusar", "cumprimentar"]:
		m.topic = "listening"
		return _reply(e, "listen", "listen") if post.confia >= 0.45 else _reply(e, "listen_reserved")
	if q == "you" and (_has(text, "bem") or text == "bem" or yes):
		return _reply(e, "glad")
	if q == "listen" and yes:
		return _reply(e, "listen_more", "hear")
	if q in ["listen", "hear"] and no:
		return _reply(e, "give_space")
	if q in ["listen", "hear"] and intent in ["nada", "conversar", "explicar", "recusar"] and not asking:
		return _reply(e, "listen_end")
	if q in ["review", "details", "deadline", "pause"] and no:
		m.kind = "review"
		return _reply(e, "deferral", "when") if q != "deadline" else _reply(e, "decline")
	if q == "when" and no:
		return _reply(e, "decline")
	if q in ["review", "pause"] and yes:
		return _help(s, e, q == "pause")
	if (q == "details" and yes) or _has(text, "oferecer") or text in ["como posso te apoiar", "o que voce espera de mim"]:
		m.topic = "style"
		if post.confia < 0.31:
			return _reply(e, "guarded")
		if not task.is_empty() and not task.feita:
			return _work(s, e, task)
		return _reply(e, "style", "review")
	if not negated and _has(text, "revisar") and (pending or q in ["details", "review", "when"] or a.get("status") == "missed" or text.begins_with("vamos revisar")):
		if pending and a.kind != "review":
			return _reply(e, "finance_wait")
		return _help(s, e, false)
	if _word(text, "detalhar") and m.get("topic", "") != "":
		match m.topic:
			"peer": return _peer(s, e, post)
			"mood":
				if q == "hurt" or m.last == "guarded":
					return _reply(e, "public" if m.last == "public" else "guarded")
				if q == "pause":
					return _reply(e, "tired", "pause")
				m.topic = "style"
				return _reply(e, "style", "review")
			"life": return _life(s, e, m.life, post)
			"style": return _reply(e, "why_work", "review")
			"task": return _work(s, e, task)
			"promise": return _recall(s, e, a)
	if intent == "perguntar_colega" and p.alvo != "":
		m.topic = "peer"
		m.peer = p.alvo
		return {}
	if intent == "work_style":
		m.topic = "style"
		return {}
	if _has(text, "andamento") or (intent == "perguntar_trabalho" and not task.is_empty() and asking):
		return _work(s, e, task)
	if _word(text, "estado") or intent == "perguntar_estado" or (intent == "cumprimentar" and _has(text, "estado")):
		return _mood(s, e, post)
	if intent == "nada":
		return _reply(e, "clarify")
	return {}


static func suggestions(s: OfficeSim, e: Employee) -> Array:
	var m := _memory(e)
	var approach: String = e.mente.get("abordagem", {}).get("tipo", "")
	if approach != "":
		return ["Sim", "Agora não"] if approach == "retorno" else []
	if m.day == s.day and str(m.topic).begins_with("chat_"):
		return Chat.suggestions(m)
	if m.day != s.day or m.question == "" or m.topic == "dinner":
		var dinner := s.ai.dinner.suggestions(e)
		if not dinner.is_empty():
			return dinner
	if m.day == s.day and m.topic == "personal":
		return s.ai.life.suggestions(e, m)
	var choices := s.ai.world.suggestions(e, m)
	if not choices.is_empty() and m.topic == "world":
		return choices
	if s.has_meta(&"story_last") and e.id in s.get_meta(&"story_last").get("actors", []):
		if m.topic == "story" and e.mente.get("story_chat", {}).get("part") == 0 and m.day == s.day:
			return ["Por quê?", "Como você está?"]
		if (m.question == "" and m.topic != "story") or m.day != s.day:
			return ["O que você achou da reunião?", "Como você está?"]
	if m.day == s.day:
		match m.question:
			"you": return ["Estou bem", "Dia difícil"]
			"details": return ["Pode falar", "O que houve?"]
			"review": return ["Vamos revisar agora", "Amanhã às 10h"]
			"deadline": return ["Pode entregar amanhã às 11h", "Hoje não"]
			"listen", "pause", "intro", "taste": return ["Claro", "Prefiro não"]
			"return": return ["Sim", "Agora não"]
			"when": return ["Amanhã às 10h", "Deixa pra lá"]
			"hurt": return ["Desculpa, exagerei"]
	if m.get("appointment", {}).get("status") == "missed" and not m.appointment.has("apology"):
		return ["Desculpa, exagerei", "O que combinamos?"]
	if m.get("appointment", {}).get("status") == "pending":
		return ["O que combinamos?", "Como você está?"]
	if m.topic in ["peer", "style"] and m.day == s.day:
		return ["Por quê?", "Como posso ajudar?"]
	if choices.is_empty():
		choices = s.ai.life.suggestions(e, m)
	return choices if not choices.is_empty() else ["Como você está?", "Como posso ajudar?"]
