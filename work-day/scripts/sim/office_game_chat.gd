class_name OfficeGameChat
extends RefCounted
## Chat do jogo com um funcionário. Pedidos práticos (café, agenda, projetos, mandar trabalhar)
## seguem os atalhos daqui; todo o resto vai para a conversa procedural (NpcAI/Dialogue), que
## responde pela personalidade, memória e relação de cada um. Tudo local, nada de Internet.

var _pc: ComputerSystem
var _target := ""
var _project := ""
var _requests := preload("res://scripts/sim/chat_requests.gd").new()
var _typed := ""
var _next: Array = []
var _work := preload("res://scripts/computer/chat_work.gd").new()
var _closed := false


func setup(pc: ComputerSystem, id: String) -> void:
	_pc = pc
	_target = id
	_closed = false
	_project = ""
	_requests.pending = ""
	_next.clear()
	_work.setup(pc, id)
	var history := pc.sim.social.player_chat_records(id)
	for i in range(history.size() - 1, -1, -1):
		if history[i].get("project", "") != "":
			_project = str(history[i]["project"])
			break


func history() -> Array:
	return _pc.sim.social.player_chat_records(_target)


func respond(typed: String) -> Dictionary:
	var s := _pc.sim
	_next = []
	_typed = typed.strip_edges().left(220)
	var target: Employee = s.by_id.get(_target)
	if _closed or not _pc.talkable(_target) or target == null or target.mente.has("casualty") or s.response.serving():
		_cancel()
		return _result("indisponivel", "Não dá para conversar daqui agora.", _closed)
	var text := IntentParser.normalize(_typed)
	if text == "":
		return _result("vazio", "Escreva uma frase curta.", false)
	if text in ["encerrar", "finalizar", "encerrar conversa", "finalizar conversa"]:
		_cancel()
		return _remember("encerrado", "Até mais. Vou retomar o expediente.", true)
	var wants_coffee := _word(text, "cafe") and _has(text, ["traz", "busc", "busqu", "peg", "cafe pra", "cafe para", "quero cafe", "pedir cafe"])
	var wants_update := _has(text, ["atualiz", "devolutiva", "status do projeto"])
	var wants_work := _has(text, ["volta ao trabalho", "voltar ao trabalho", "va trabalhar", "manda trabalhar"])
	var others := int(wants_coffee) + int(wants_update) + int(wants_work)
	var delivery := _has(text, ["delegar", "aprovar entrega", "cancelar entrega", "pedir ajustes", "revisar entrega"])
	if _requests.pending != "" and delivery:
		_requests.pending = ""
	var separate: bool = others > 0 or _requests.matches(text, _requests.data.agenda) or _requests.matches(text, _requests.data.visit) or _requests.matches(text, _requests.data.early)
	if text in ["quem assumiu", "quem assumiu a etapa", "quem assumiu esta etapa"]:
		return _result("consulta_delegacao", _pc.chat_delegation_status(_target, _project), false)
	if s.agency_flow.allows_delegation() and text in ["assuma este projeto", "assuma esta etapa", "assume este projeto", "assume esta etapa"]:
		if _project == "":
			return _result("falta_projeto", "De qual projeto? Digite ‘projetos’ e depois ‘projeto 1’ ou outro número da lista.", false)
		var outcome := _pc.chat_delegate(_target, _project)
		return _result("delegado" if outcome.ok else "delegacao_recusada", outcome.reply, false)
	if (_word(text, "rh") or text.contains("recursos humanos")) and _has(text, ["va ao", "va no", "va para", "vai ao", "vai no", "pode ir", "ir ao", "procure o", "procura o"]):
		var why := s.boss_act(_target, "mandar_rh")
		return _remember("rh", "Certo. Feche o chat e eu sigo para o RH." if why == "" else "Agora não vai dar. " + why, false, "Encaminhamento ao RH" if why == "" else "")
	var local := _requests.respond(_pc, target, text, others + int(delivery and separate))
	if not local.is_empty():
		_work.cancel()
		if local.intent in ["ambiguo", "negado", "indisponivel", "horario_invalido", "desistir"]:
			return local
		return _record_command(local)
	var interval := s.breaks.answer(target,text)
	if not interval.is_empty():
		_work.cancel()
		return _record_command(interval)
	var evening := s.bonds.dates.answer(target, text)
	if not evening.is_empty():
		_work.cancel()
		return _record_command(evening)
	var order: Dictionary = _work.respond(_typed, _project)
	if not order.is_empty():
		if order.get("project","") != "":
			_project = order.project
		if order.get("intent") in ["negado", "ambiguo"]:
			return order
		return _record_command(order)
	if wants_coffee:
		var why := s.boss_act(_target, "mandar_cafe")
		return _remember("cafe", "Pedido registrado. Feche o chat para continuar o expediente." if why == "" else "Café não solicitado. " + why, false, "Pedido de café" if why == "" else "")
	if wants_work:
		var why := s.boss_act(_target, "mandar_trabalhar")
		return _remember("supervisao", "Orientação encaminhada. A reação ocorre no expediente." if why == "" else "Não deu para orientar. " + why, false, "Ordem de trabalho" if why == "" else "")
	var number := _work.project_number(_typed) if _word(text, "projeto") else -1
	if number != -1:
		var rows := ProjectsModule.rows(s)
		if number < 1 or number > rows.size():
			return _result("falta_projeto", "Escolha um único número da lista de projetos.", false)
		_project = rows[number - 1].id
	if wants_update:
		if _project == "":
			return _result("falta_projeto", "Qual projeto? Digite ‘projetos’ e depois ‘projeto 1’ ou outro número da lista.", false)
		return _remember("projeto", _pc.chat_project_update(_target, _project))
	# "Prazo" também pode ser uma negociação de tarefa. Só selecionar projetos
	# se houver um pedido de lista, um número ou uma pergunta sobre a seleção.
	var project_query := text in ["projeto", "projetos"] or _has(text, ["quais projetos", "quais os projetos", "listar projetos", "lista de projetos", "meus projetos"])
	if project_query or number > 0 or (_project != "" and text in ["qual o prazo", "prazo", "andamento", "quanto falta", "como esta o andamento", "prazo do projeto"]):
		return _projects(text, number > 0)
	if text in ["retomar", "continuar", "lembra de mim", "papo anterior", "ultimo assunto"] and target.mente.get("dialogo", {}).get("topic", "") == "":
		return _resume()
	if text == "cafe":
		return _result("ajuda_cafe", "Para fazer um pedido, diga por exemplo ‘pode buscar café?’", false)
	if text in ["seu pet", "seu cachorro", "seu gato", "seu time", "seu filho", "sua familia"]:
		var key := "time" if text.contains("time") else ("estado_civil" if _has(text,["filho","familia"]) else "pet")
		if key in target.conhecidos:
			for fact: Array in target.life_facts():
				if fact[0] == key:
					return _remember("conhecido", s._life_line(target, key))
		return _result("pessoal", "Prefiro não falar disso aqui.", false)
	# conversa livre: a pessoa responde do jeito dela
	var turn := s.ai.chat(_target, typed.substr(0, 220))
	var line := str(turn.get("fala", ""))
	if line == "":
		return _result("nao_entendi", "Não entendi.", false)
	_next = turn.get("sug", []).duplicate()
	var out: Dictionary
	if turn.get("intencao", "") == "nada":
		out = _result("nao_entendi", line, bool(turn.get("fim", false)))
		out.choices = _next.duplicate()
	else:
		out = _remember(str(turn["intencao"]), line, target.gone() or bool(turn.get("fim", false)), str(turn.get("feedback", "")))
	out.merge({"emo": str(turn.get("emo", "")), "gesture": str(turn.get("gesto", "")), "act": str(turn.get("ato", "")), "scene": str(turn.get("cena", ""))}, true)
	return out


func suggestions() -> Array:
	var s := _pc.sim
	var e: Employee = s.by_id.get(_target)
	if e == null or e.gone():
		return []
	if not _next.is_empty():
		return _next.duplicate()
	if _work.pending():
		return _work.suggestions()
	var options := Dialogue.Continuity.suggestions(s, e).duplicate()
	if s.breaks.recent(e) and not e.mente.break_memory.resolved:
		options.push_front(s.breaks.data.chat.ask_prompt)
		options = options.slice(0,4)
	if e == s.bonds.dates.host() and s.bonds.dates.available():
		options.push_front(s.bonds.dates.data.check)
		return options.slice(0, 4)
	return options


func personal_suggestions(base: Array) -> Array:
	var s := _pc.sim
	var e: Employee = s.by_id.get(_target)
	if e == null or e.gone():
		return []
	var b := s.bonds.state(e)
	var dates := s.bonds.dates
	var lines: Dictionary = dates.data.personal
	var choices: Array = base.slice(0, 2)
	if e.recusou or b.stage in ["boundary","ended","report"]:
		choices.append(lines.respect if not b.has("respected") else base[-1])
	elif e == dates.host() and dates.available():
		choices.append_array([dates.data.check, dates.data.dismiss])
	elif b.offer != "" or e.mente.get("conversa",{}).get("tema","") != "":
		choices.append_array(base.slice(2))
	elif b.stage == "dated":
		choices.append_array([dates.data.check,lines.dated])
	elif b.stage == "together":
		choices.append_array([lines.couple,lines.ask])
	elif b.stage == "ambiguous":
		choices.append(lines.clarify)
	elif b.stage == "interest":
		choices.append(lines.ask)
	else:
		choices.append(base[2])
		choices.append(lines.friend if s.bonds.committed(e) else lines.intro)
	return choices


func opening() -> String:
	## A fala de quem veio até você puxar assunto, se ainda estiver esperando resposta.
	var ab: Dictionary = _pc.sim.ai.pending_approach(_target)
	if ab.get("dito", false):
		return str(ab.get("texto", ""))
	return _pc.sim.ai.greet(_target)


func _cancel() -> void:
	_requests.pending = ""
	_next = []
	_work.cancel()


func close() -> void:
	if _closed:
		return
	_closed = true
	_cancel()
	_pc.sim.ai.end_chat(_target)


func _record_command(command: Dictionary) -> Dictionary:
	_next = command.get("choices", []).duplicate()
	return _remember(command.intent, command.reply, command.get("end", false), command.get("effect", ""), command.get("project",""))


func _projects(text: String, selected: bool) -> Dictionary:
	var rows := ProjectsModule.rows(_pc.sim)
	if selected:
		_next = ["Atualize o projeto", "Delegar entrega", "Como vai a entrega?"]
		return _remember("projeto", _project_status(), false, "Projeto selecionado")
	if _has(text, ["prazo", "andamento", "quanto falta"]) and _project != "":
		return _remember("projeto", _project_status())
	var labels := PackedStringArray()
	for i in rows.size():
		labels.append("%d. %s" % [i + 1, rows[i]["title"]])
		_next.append("Projeto %d" % (i+1))
	return _result("lista_projetos", "\n".join(labels) if not labels.is_empty() else "Não há projetos em andamento.", false)


func _project_status() -> String:
	for p: Dictionary in ProjectsModule.rows(_pc.sim):
		if p["id"] == _project:
			return "%s · %s · %d%% entregue." % [p["title"], p["due"], roundi(float(p["progress"]) * 100.0)]
	return "O projeto que selecionamos não está mais ativo."


func _resume() -> Dictionary:
	var h := history()
	for i in range(h.size() - 1, -1, -1):
		var last: Dictionary = h[i]
		match str(last["intent"]):
			"projeto":
				_project = str(last["project"])
				return _result("retomar", "Falávamos do projeto. " + _project_status(), false)
			"agenda":
				return _result("retomar", "Falávamos de agenda. Agora são %s no escritório; posso agendar outro horário." % _pc.sim.clock_text(), false)
			"cafe":
				var order: Dictionary = _pc.sim.coffee_order
				if order.get("employee") != _target:
					return _result("retomar", "Falávamos de café, mas não tenho um pedido seu em andamento com esta pessoa.", false)
				return _result("retomar", "Sobre o café: " + str(order.get("state","sem pedido")).capitalize() + ".", false)
	return _result("retomar", "Ainda não temos um assunto de trabalho registrado para retomar.", false)


func _remember(intent: String, reply: String, close := false, effect := "", project := "") -> Dictionary:
	var s := _pc.sim
	s.social.remember_player_chat(_target, s.day, intent, reply, _project if intent == "projeto" else project, _typed, s.clock_text(), effect)
	s.save_social()
	var result := _result(intent, reply, close)
	result.effect = effect
	result.choices = _next.duplicate()
	return result


static func _result(intent: String, reply: String, close: bool) -> Dictionary:
	return {"intent": intent, "reply": reply, "end": close, "effect":"", "choices":[]}


static func _has(text: String, phrases: Array) -> bool:
	for phrase: String in phrases:
		if text.contains(phrase):
			return true
	return false


static func _word(text: String, word: String) -> bool:
	return (" " + text + " ").contains(" " + word + " ")
