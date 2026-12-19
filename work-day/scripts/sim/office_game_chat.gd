class_name OfficeGameChat
extends RefCounted
## Parser local e fechado de intenções; a conversa usa a memória deste interlocutor e fatos
## do jogo. Não inventa respostas livres, nunca executa texto, não consulta a Internet.

const WorkIntent = preload("res://scripts/ai/office_work_intent.gd")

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
	# Escrever no chat não é confirmar uma ordem composta, citada ou condicional.
	if text in ["quem assumiu","quem assumiu esta etapa"]:
		return _result("consulta_delegacao",_pc.chat_delegation_status(_target,_project),false)
	if _word(text,"delegar") or _word(text,"assuma"):
		var central_stage:bool=s.company.id=="atendimento" and text=="assuma esta etapa"
		if text not in ["delegar este projeto","assuma este projeto"] and not central_stage:
			return _result("confirmar_delegacao","Não alterei o projeto. Selecione um projeto e diga ‘assuma este projeto’, sem condição ou alternativa.",false)
		if _project=="":
			return _result("falta_projeto","Selecione primeiro o projeto da lista.",false)
		var outcome:=_pc.chat_delegate(_target,_project)
		# A operação viva é gravada no checkpoint do expediente, não como fato
		# independente no arquivo de histórico (que é compartilhado pela empresa).
		return _result("delegado" if outcome.ok else "delegacao_recusada",outcome.reply,false)
	var wants_coffee := _word(text, "cafe") and _has(text, ["traz", "busc", "busqu", "peg", "cafe pra", "cafe para", "quero cafe", "pedir cafe"])
	var wants_agenda := _has(text, ["agend", "lembrete", "me lembre", "me lembrar", "compromisso", "marcar", "marca", "calendario"])
	var wants_update := _has(text, ["atualiz", "devolutiva", "status do projeto"]) or _phrases(text, ["me manda um resumo", "me mande um resumo", "mande o resumo", "manda o resumo"])
	var project_question := _has(text, ["projet", "prazo", "andamento", "quanto falta"]) or _phrases(text, ["como esta o material", "como esta o trabalho do cliente"])
	var wants_work := _has(text, ["volta ao trabalho", "voltar ao trabalho", "va trabalhar", "manda trabalhar"])
	var mentions_rh := _word(text, "rh") or _phrase(text, "recursos humanos")
	var wants_rh := mentions_rh and _phrases(text, ["va ao rh", "va para o rh", "va no rh", "ir ao rh", "ir para o rh", "ir no rh", "encaminhar ao rh", "procure o rh", "va ao recursos humanos", "va para o recursos humanos", "procure recursos humanos", "procure o recursos humanos", "ir ao recursos humanos", "ir para recursos humanos", "encaminhar aos recursos humanos"])
	# Questions about past/current visits are observations, not another instruction.
	if mentions_rh and _phrases(text, ["ja foi", "ja terminou", "esta no", "como esta", "andamento do", "situacao do"]):
		wants_rh = false
	if int(wants_coffee) + int(wants_agenda) + int(wants_update) + int(wants_work) + int(wants_rh) > 1:
		return _result("ambiguo", "Entendi mais de um pedido. Qual você quer fazer agora? Café, RH, agenda, projeto ou supervisão, um por vez.", false)
	if (wants_coffee or wants_agenda or wants_update or wants_work or wants_rh) and (_word(text,"nao") or _word(text,"sem") or _has(text,["cancele","cancelar"])):
		return _result("negado", "Não executei ação. Use o botão de cancelamento do pedido em andamento, se for o caso.", false)
	if (wants_rh or wants_update) and (_word(text, "se") or _phrases(text, ["ela disse", "ele disse", "voce disse", "ontem", "amanha", "depois", "mais tarde"])):
		return _result("rh_confirmar", "Não encaminhei agora. Só entendo pedidos imediatos; confirme o pedido sem condição ou data futura.", false)
	# A seleção é estado da conversa: ambiguidade e negação não podem trocar o ID
	# e contaminar a próxima ordem curta ("me manda um resumo").
	if project_question and (_word(text, "nao") or _word(text, "sem") or _word(text, "ou") or _word(text, "se") or _phrases(text, ["amanha", "depois", "mais tarde"])):
		return _result("confirmar_projeto", "Não selecionei nem encaminhei projeto. Indique um projeto por vez, sem alternativa ou condição.", false)
	if project_question:
		var count := 0
		var parts := text.split(" ", false)
		for i in parts.size() - 1:
			if parts[i] == "projeto" and parts[i + 1].is_valid_int(): count += 1
		if count > 1:
			return _result("ambiguo", "Escolha um projeto por vez; a seleção anterior não mudou.", false)
	if wants_rh:
		var why := s.boss_act(_target, "mandar_rh")
		if why != "":
			return _remember("rh", "Não pude aceitar o encaminhamento: " + why)
		var reply := "Encaminhamento comunicado. Feche o chat para eu seguir ao RH; o atendimento depende de vaga e caminho livre."
		if not (s.boss.task as Dictionary).has("ate"):
			reply = "Encaminhamento solicitado, ainda não comunicado. Feche o chat para o chefe se aproximar; o atendimento depende de vaga e caminho livre."
		return _remember("rh", reply)
	if mentions_rh:
		return _result("situacao_rh", _rh_status(), false)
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
		if _word(text, "ou"):
			return _result("ambiguo", "Escolha um projeto antes de pedir a atualização.", false)
		var mentions := text.split(" ", false)
		var project_numbers: Array[int] = []
		for i in mentions.size() - 1:
			if mentions[i] == "projeto" and mentions[i + 1].is_valid_int():
				project_numbers.append(int(mentions[i + 1]) - 1)
		if project_numbers.size() > 1:
			return _result("ambiguo", "Peça a atualização de um projeto por vez.", false)
		if project_numbers.size() == 1:
			var rows := ProjectsModule.rows(s)
			var index := project_numbers[0]
			if index < 0 or index >= rows.size():
				return _result("falta_projeto", "Esse número não está na lista de projetos.", false)
			_project = str(rows[index].id)
		if _project == "":
			return _result("falta_projeto", "Qual projeto? Digite ‘projetos’ e depois ‘projeto 1’ ou outro número da lista.", false)
		return _remember("projeto", _pc.chat_project_update(_target, _project))
	if project_question:
		return _projects(text)
	if _has(text, ["retomar","continuar","lembra de mim","papo anterior","ultimo assunto"]):
		return _resume()
	if _word(text,"cafe"):
		return _result("ajuda_cafe", "Para fazer um pedido, diga por exemplo ‘pode buscar café?’", false)
	if _has(text, ["seu pet", "seu cachorro", "seu gato", "seu time", "seu filho", "sua familia"]):
		var key := "time" if text.contains("time") else ("estado_civil" if _has(text,["filho","familia"]) else "pet")
		if key in target.conhecidos:
			for fact: Array in target.life_facts():
				if fact[0] == key:
					return _remember("conhecido", str(fact[1]))
		return _result("pessoal", "Prefiro não falar disso aqui.", false)
	if _has(text, ["tchau", "ate logo", "encerrar", "finalizar"]):
		return _remember("encerrado", "Até mais. Vou retomar o expediente.", true)
	if _word(text,"oi") or _word(text,"ola") or _has(text, ["bom dia", "boa tarde", "como voce esta", "tudo bem"]):
		var doing := str(target.act.get("nome", "entre tarefas"))
		var reply := "Agora estou %s. Posso falar de trabalho ou retomar nossa conversa anterior." % doing
		if target.v("estresse") >= 0.72:
			reply = "O expediente está puxado. Prefiro um assunto breve agora."
		return _remember("conversa", reply)
	# Fallback sem efeito: a autoridade continua na sintaxe explícita e no ComputerSystem.
	match WorkIntent.classify(typed):
		"dar_tarefa":
			return _result("confirmar_delegacao", "Não alterei o projeto. Selecione um projeto e use ‘assuma este projeto’ para pedir a delegação.", false)
		"perguntar_trabalho", "pedir_opiniao":
			if _project != "" and not s.project_by_id(_project).is_empty():
				return _result("consulta_trabalho", _project_status(), false)
			return _result("consulta_trabalho", "Posso falar da minha etapa, do prazo e de quem está responsável. Diga ‘projetos’ para escolher um.", false)
		"agradecer":
			return _result("cortesia", "De nada.", false)
	return _result("nao_entendi", "Posso ajudar com agenda, projetos, café, RH ou retomar a conversa. Na Agência e na Central, selecione um projeto e diga ‘assuma este projeto’ para propor uma delegação.", false)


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
	return _result("lista_projetos", ("Qual projeto? Diga, por exemplo, ‘projeto 1’.\n" + "\n".join(labels)) if not labels.is_empty() else "Não há projetos em andamento.", false)


func _project_status() -> String:
	return _pc.project_brief(_project,_target)


func _resume() -> Dictionary:
	var h := history()
	for i in range(h.size() - 1, -1, -1):
		var last: Dictionary = h[i]
		match str(last["intent"]):
			"rh":
				return _result("retomar", "Falávamos do RH. " + _rh_status(), false)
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


func _rh_status() -> String:
	var s := _pc.sim
	var person: Employee = s.by_id.get(_target)
	if person != null and person.doing("visitar_rh"):
		return "Estou em atendimento no RH." if person.phase == "fazendo" else "Estou a caminho do RH."
	var task: Dictionary = s.boss.task
	if task.get("alvo", "") == _target and task.get("acao", "") == "mandar_rh":
		return "O encaminhamento está na conversa. Feche o chat para o expediente continuar." if task.has("ate") else "O chefe ainda vai comunicar o encaminhamento. Feche o chat para ele se aproximar."
	# Feed is newest first; do not infer completion from a persisted request.
	for row: Dictionary in s.log:
		if str(row.get("quem", "")) != _target or int(row.get("dia", -1)) != s.day:
			continue
		var line := str(row.get("texto", ""))
		if line.contains("concluiu o atendimento no RH") or line.contains("não foi ao RH") or line.contains("Encaminhamento ao RH não foi comunicado") or (line.contains("Atendimento de ") and line.contains("interrompido")) or (line.contains("Encaminhamento de ") and (line.contains("não iniciado") or line.contains("interrompido"))):
			return "Último registro neste expediente: " + line
	return "Não tenho atendimento de RH confirmado neste expediente. Para encaminhar, diga ‘pode ir ao RH?’. A conversa salva não comprova uma visita."


static func _phrase(text: String, phrase: String) -> bool:
	return (" " + text + " ").contains(" " + phrase + " ")


static func _phrases(text: String, phrases: Array) -> bool:
	for phrase: String in phrases:
		if _phrase(text, phrase):
			return true
	return false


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
