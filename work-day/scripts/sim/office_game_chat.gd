class_name OfficeGameChat
extends RefCounted
## Chat do jogo com um funcionário. Pedidos práticos (café, agenda, projetos, mandar trabalhar)
## seguem os atalhos daqui; todo o resto vai para a conversa procedural (NpcAI/Dialogue), que
## responde pela personalidade, memória e relação de cada um. Tudo local, nada de Internet.

var _pc: ComputerSystem
var _target := ""
var _project := ""
var _clock: RegEx


func setup(pc: ComputerSystem, id: String) -> void:
	_pc = pc
	_target = id
	_clock = RegEx.new()
	_clock.compile(r"\b([0-9]{1,2}):([0-9]{2})\b")
	var history := pc.sim.social.player_chat_records(id)
	for i in range(history.size() - 1, -1, -1):
		if history[i].get("project", "") != "":
			_project = str(history[i]["project"])
			break


func history() -> Array:
	return _pc.sim.social.player_chat_records(_target)


func respond(typed: String) -> Dictionary:
	var s := _pc.sim
	if not _pc.talkable(_target):
		return _result("indisponivel", "Não dá para conversar daqui agora.", false)
	var target: Employee = s.by_id.get(_target)
	var text := _clean(typed.substr(0, 220))
	if text == "":
		return _result("vazio", "Escreva uma frase curta.", false)
	var wants_coffee := _word(text, "cafe") and _has(text, ["traz", "busc", "busqu", "peg", "cafe pra", "cafe para", "quero cafe", "pedir cafe"])
	var wants_agenda := _has(text, ["agend", "lembrete", "me lembre", "me lembrar", "calendario"])
	var wants_update := _has(text, ["atualiz", "devolutiva", "status do projeto"])
	var wants_work := _has(text, ["volta ao trabalho", "voltar ao trabalho", "va trabalhar", "manda trabalhar"])
	if int(wants_coffee) + int(wants_agenda) + int(wants_update) + int(wants_work) > 1:
		return _result("ambiguo", "Entendi mais de um pedido. Qual você quer fazer agora? Café, agenda, projeto ou supervisão, um por vez.", false)
	if (wants_coffee or wants_agenda or wants_update or wants_work) and (_word(text,"nao") or _word(text,"sem") or _has(text,["cancele","cancelar"])):
		return _result("negado", "Não executei ação. Use o botão de cancelamento do pedido em andamento, se for o caso.", false)
	if wants_coffee:
		var why := s.boss_act(_target, "mandar_cafe")
		return _remember("cafe", "Pedido registrado. Feche o chat para continuar o expediente." if why == "" else "Café não solicitado: " + why)
	if wants_work:
		var why := s.boss_act(_target, "mandar_trabalhar")
		return _remember("supervisao", "Orientação encaminhada. A reação ocorre no expediente." if why == "" else "Não deu para orientar: " + why)
	if wants_agenda:
		var found := _clock.search(text)
		if found == null:
			return _remember("agenda", "Jornada prevista: %s–%s. Para criar lembrete, diga por exemplo ‘me lembre às 14:30’." %
				[DeskInteractions._fmt_hour(target.chegada_h), DeskInteractions._fmt_hour(target.saida_h)])
		var h := int(found.get_string(1))
		var m := int(found.get_string(2))
		if h >= 24 or m >= 60:
			return _result("horario_invalido", "Use horário de 00:00 a 23:59.", false)
		var label := "Retomar conversa de trabalho com " + target.apelido
		var row := _pc.chat_agenda_put(_target, label, h * 60 + m)
		return _remember("agenda", "Lembrete agendado às %02d:%02d no computador." % [h, m] if not row.is_empty() else "Não deu para agendar. Escolha um horário futuro ainda hoje.")
	if wants_update:
		if _project == "":
			return _result("falta_projeto", "Qual projeto? Digite ‘projetos’ e depois ‘projeto 1’ ou outro número da lista.", false)
		return _remember("projeto", _pc.chat_project_update(_target, _project))
	# "Prazo" também pode ser uma negociação de tarefa. Só selecionar projetos
	# se houver um pedido de lista, um número ou uma pergunta sobre a seleção.
	var project_query := text in ["projeto", "projetos"] or _has(text, ["quais projetos", "quais os projetos", "listar projetos", "lista de projetos", "meus projetos"])
	for word: String in text.split(" ", false):
		if word.is_valid_int() and text.contains("projeto " + word):
			project_query = true
	if project_query or (_project != "" and text in ["qual o prazo", "prazo", "andamento", "quanto falta", "como esta o andamento", "prazo do projeto"]):
		return _projects(text)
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
	if text in ["encerrar", "finalizar", "encerrar conversa", "finalizar conversa"]:
		return _remember("encerrado", "Até mais. Vou retomar o expediente.", true)
	# conversa livre: a pessoa responde do jeito dela
	var turn := s.ai.chat(_target, typed.substr(0, 220))
	var line := str(turn.get("fala", ""))
	if line == "":
		return _result("nao_entendi", "Não entendi.", false)
	if turn.get("intencao", "") == "nada":
		return _result("nao_entendi", line, bool(turn.get("fim", false)))
	if target.gone():
		return _remember(str(turn["intencao"]), line, true)
	return _remember(str(turn["intencao"]), line, bool(turn.get("fim", false)))


func suggestions() -> Array:
	var s := _pc.sim
	var e: Employee = s.by_id.get(_target)
	if e == null or e.gone():
		return []
	return Dialogue.Continuity.suggestions(s, e)


func opening() -> String:
	## A fala de quem veio até você puxar assunto, se ainda estiver esperando resposta.
	var ab: Dictionary = _pc.sim.ai.pending_approach(_target)
	return str(ab.get("texto", "")) if ab.get("dito", false) else ""


func close() -> void:
	_pc.sim.ai.end_chat(_target)


func _projects(text: String) -> Dictionary:
	var rows := ProjectsModule.rows(_pc.sim)
	var words := text.split(" ", false)
	var n := -1
	for i in words.size() - 1:
		if words[i] == "projeto" and words[i+1].is_valid_int():
			n = int(words[i+1]) - 1
			break
	if n >= 0:
		if n >= rows.size():
			return _result("falta_projeto", "Esse número não está na lista de projetos.", false)
		_project = rows[n]["id"]
		return _remember("projeto", _project_status())
	if _has(text, ["prazo", "andamento", "quanto falta"]) and _project != "":
		return _remember("projeto", _project_status())
	var labels := PackedStringArray()
	for i in rows.size():
		labels.append("%d. %s" % [i + 1, rows[i]["title"]])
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


func _remember(intent: String, reply: String, close := false) -> Dictionary:
	var s := _pc.sim
	s.social.remember_player_chat(_target, s.day, intent, reply, _project if intent == "projeto" else "")
	s.save_social()
	return _result(intent, reply, close)


static func _result(intent: String, reply: String, close: bool) -> Dictionary:
	return {"intent": intent, "reply": reply, "end": close}


static func _clean(text: String) -> String:
	var cooked := text.to_lower()
	for pair: Array in [["á","a"],["â","a"],["ã","a"],["à","a"],["é","e"],["ê","e"],["í","i"],["ó","o"],["ô","o"],["õ","o"],["ú","u"],["ç","c"]]:
		cooked = cooked.replace(pair[0],pair[1])
	for punctuation: String in [",",".","?","!",";", "\n","\t"]:
		cooked = cooked.replace(punctuation," ")
	return " ".join(cooked.split(" ",false))


static func _has(text: String, phrases: Array) -> bool:
	for phrase: String in phrases:
		if text.contains(phrase):
			return true
	return false


static func _word(text: String, word: String) -> bool:
	return (" " + text + " ").contains(" " + word + " ")
