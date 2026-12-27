extends RefCounted
## Só a conversa presencial guarda uma confirmação. Mudança de assunto,
## perda de contato e fechamento invalidam pedidos ainda não respondidos.
var data: Dictionary = DB._read("ia/chat_office.json", {})
var pending := ""
var _tomorrow := false
var _clock := RegEx.new()
var _delay := RegEx.new()


func _init() -> void:
	_clock.compile(r"\b(\d{1,2})(?::(\d{1,2})|h(\d{1,2})?)\b")
	_delay.compile(r"\b(?:daqui a|em|daqui) (\d{1,3}) (minutos?|min|horas?|h)\b")


static func matches(text: String, phrases: Array) -> bool:
	var words := " " + text + " "
	for fragment: String in phrases:
		if words.contains(" " + fragment + " "):
			return true
	return false


func denied(text: String) -> bool:
	return matches(text, data.negative) or matches(text, data.conditional)


func _turn(key: String, line: String, effect := "", choices := [], end := false) -> Dictionary:
	return {"intent":key, "reply":line, "end":end, "effect":effect, "choices":choices}


func _confirm(pc: ComputerSystem, e: Employee, key: String) -> Dictionary:
	var sim := pc.sim
	var why := sim.visit.available(e, key == "early")
	if why != "":
		return _turn("indisponivel", why)
	var index := absi((e.id + str(sim.day)).hash())
	if key == "visit":
		why = sim.visit.start(e.id)
		if why != "":
			return _turn("visita_recusada", e.fala if e.fala != "" else why, why)
		return _turn("visita", data.visit_line[index % data.visit_line.size()], "Cadeira reservada na direção", [], true)
	e.sai_cedo = true
	sim._go_home(e)
	e.add("satisfacao", 10)
	e.add("simpatia", 5)
	e.lembrar(sim.day, "A chefia autorizou minha saída antes do fim do turno.")
	sim._feed("%s recebeu autorização para sair mais cedo." % e.apelido, "info", e.id)
	return _turn("saida", data.early_line[index % data.early_line.size()], "Fim do turno de " + e.apelido, [], true)


func _agenda(pc: ComputerSystem, e: Employee, text: String) -> Dictionary:
	var times := _clock.search_all(text)
	var delay := _delay.search(text)
	var h := -1
	var m := 0
	var before := pending == "agenda"
	_tomorrow = matches(text, ["amanha"]) or (before and _tomorrow and not matches(text, ["hoje"]))
	if times.size() > 1 or (not times.is_empty() and delay):
		pending = "agenda"
		return _turn("agenda", data.doubled)
	if delay:
		var extra := int(delay.get_string(1))
		if delay.get_string(2).begins_with("h"):
			extra *= 60
		var minute := pc.minute_index() + extra
		h = minute / 60
		m = minute % 60
	elif not times.is_empty():
		var found: RegExMatch = times[0]
		h = int(found.get_string(1))
		m = int(found.get_string(2)) + int(found.get_string(3))
	elif text.contains("as ") or before:
		var parts := text.split(" ",false)
		for i in parts.size():
			if parts[i].is_valid_int() and (before or (i > 0 and parts[i-1] == "as")):
				h = int(parts[i])
				break
	if h < 0:
		if text in ["agenda", "calendario", "minha agenda", "sua agenda", "qual sua agenda", "como esta sua agenda"]:
			pending = ""
			return _turn("agenda", "Estou aqui das %s às %s." % [DeskInteractions._fmt_hour(e.chegada_h), DeskInteractions._fmt_hour(e.saida_h)], "", ["Me lembre daqui a 15 minutos"])
		pending = "agenda"
		return _turn("agenda", data.ask_clock, "", ["Daqui a 15 minutos", "Amanhã às 10h", "Cancelar"])
	pending = "agenda"
	if h > 23 or m > 59:
		return _turn("horario_invalido", "Esse horário não existe. Qual outro serve?")
	var clock := "%02d:%02d" % [h, m]
	var when := "amanhã" if _tomorrow else "hoje"
	var label := "Retomar conversa de trabalho com " + e.apelido
	var minute := h * 60 + m
	var day := pc.day_index() + int(_tomorrow)
	for entry: Dictionary in pc.store.data.agenda:
		if entry.actor == ComputerSystem.BOSS and entry.title == label and entry.minute == minute and entry.due_day == day:
			pending = ""
			return _turn("agenda", "Já está marcado para %s às %s." % [when, clock])
	if pc.chat_agenda_put(e.id, label, minute, _tomorrow).is_empty():
		return _turn("agenda", "Não consegui registrar esse horário. Tente outro mais tarde.", "", ["Daqui a 30 minutos", "Cancelar"])
	pending = ""
	return _turn("agenda", str(data.noted).format({"when":when,"time":clock}), "Agenda   /   %s   %s" % [when, clock])


func respond(pc: ComputerSystem, e: Employee, text: String, others: int) -> Dictionary:
	var call := matches(text, data.visit)
	var early := matches(text, data.early)
	var agenda := matches(text, data.agenda)
	var count := int(call) + int(early) + int(agenda)
	if pending != "" and text in data.negative:
		pending = ""
		return _turn("desistir", data.cancel)
	if count + others > 1:
		pending = ""
		return _turn("ambiguo", data.conflict)
	if (count + others > 0 or pending != "") and denied(text):
		pending = ""
		return _turn("negado", data.no)
	if text in data.confirm and pending in ["early","visit"]:
		var key := pending
		pending = ""
		return _confirm(pc, e, key)
	if agenda or (pending == "agenda" and others == 0 and not call and not early and (_clock.search(text) or _delay.search(text) or text.is_valid_int() or text.begins_with("as "))):
		return _agenda(pc, e, text)
	pending = ""
	if early or call:
		var why := pc.sim.visit.available(e, early)
		if why != "":
			return _turn("indisponivel", why)
		pending = "early" if early else "visit"
		return _turn("confirmar_" + pending, data["prompt_" + pending], "", ["Confirmar","Cancelar"])
	if matches(text, data.status):
		var label := str(e.act.get("nome","entre tarefas")).to_lower()
		var level := "Estou no meu limite." if e.v("estresse") >= 0.7 else "Ainda tenho um pouco de tempo."
		return _turn("ocupacao", "Agora estou %s. %s" % [label,level], "", ["Como vai a entrega?", "Precisa de ajuda?"])
	return {}
