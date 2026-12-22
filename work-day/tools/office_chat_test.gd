extends Node

func _contact(s: OfficeSim, e: Employee) -> void:
	var room := s.layout.room_center("O")
	e.pos = room
	e.status = "presente"
	e.estado["estresse"] = 20.0
	e.estado["simpatia"] = 80.0
	e.estado["medo"] = 80.0
	e.ocupado_chefe = false
	e.talking = false
	e.partner = null
	s.boss["pos"] = room + Vector3(0.3,0,0)
	s.hour = 10.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		var s := OfficeSim.new()
		s.setup(cid,"m",240,true)
		var e := s.staff[0]
		_contact(s,e)
		var guard := DeskInteractions.new()
		guard.setup(s,[],true)
		var pc := guard.pc
		var chat := OfficeGameChat.new()
		chat.setup(pc,e.id)
		var empty := pc.store.data.duplicate(true)
		var initial_mem := s.social.player_chat_records(e.id).size()
		assert(chat.respond("Pode buscar café e me lembre às 10:30?")["intent"] == "ambiguo")
		assert(chat.respond("Não busque café")["intent"] == "negado")
		assert(chat.respond("segredomarker teste fora do vocabulário")["intent"] in ["nao_entendi", "papo"])
		assert(pc.store.data == empty and s.coffee_order.is_empty() and s.boss["task"].is_empty())
		assert(s.social.player_chat_records(e.id).size() <= initial_mem + 1)
		assert(chat.respond("Seu pet?")["intent"] == "pessoal")
		assert(chat.respond("Projetos")["intent"] == "lista_projetos")
		var second: String = s.projects[1]["id"]
		assert(chat.respond("Projeto 2")["intent"] == "projeto")
		assert(chat._project == second)
		s.projects.reverse()
		assert(chat.respond("Quanto falta?")["reply"].contains(s.project_by_id(second)["nome"]))
		assert(chat.respond("Atualize o projeto")["reply"].contains("devolutiva do painel"))
		var message: Dictionary = pc.store.data["messages"][-1]
		assert(message["project"] == second and message["state"] == "confirmed" and message["to"] == ComputerSystem.BOSS)
		assert(chat.respond("Me lembre às 10:30")["reply"].contains("agendado"))
		assert(pc.store.data["agenda"].size() == 1)
		s.hour = 10.5005
		var log_size := s.log.size()
		pc.tick()
		pc.tick()
		assert(s.log.size() == log_size+1 and str(s.log[0]["texto"]).begins_with("Agenda:"))
		assert(chat.respond("Pode buscar café?")["reply"].contains("registrado"))
		assert(s._coffee_active() and s.coffee_order["employee"] == e.id)
		assert(s.boss_cancel_coffee())
		e.ocupado_chefe = false
		e.talking = false
		s.boss["task"] = {}
		assert(chat.respond("Voltar ao trabalho")["reply"].contains("encaminhada"))
		assert(s.boss["task"]["acao"] == "mandar_trabalhar")
		s.boss["task"] = {}
		s.boss["offsite"] = true
		assert(chat.respond("Me lembre às 11:00")["intent"] == "indisponivel")
		assert(pc.store.data["agenda"].size() == 1)
		s.boss["offsite"] = false
		s.boss["pos"] = s.layout.room_center("B")
		e.pos = s.boss["pos"]
		assert(chat.respond("oi")["intent"] == "indisponivel")
		s.next_day()
		_contact(s,e)
		assert(chat.respond("Projeto 2")["intent"] == "projeto")
		var selected := chat._project
		s.save_social()
		var restored := OfficeSim.new()
		restored.setup(cid,"m",240,true)
		var same: Employee = restored.by_id[e.id]
		_contact(restored,same)
		var new_guard := DeskInteractions.new()
		new_guard.setup(restored,[],true)
		var reopened := OfficeGameChat.new()
		reopened.setup(new_guard.pc,same.id)
		assert(reopened._project == selected and reopened.respond("Retomar")["reply"].begins_with("Falávamos do projeto"))
		assert(not JSON.stringify(reopened.history()).contains("segredomarker"))
		assert(reopened.respond("Encerrar")["end"])
		print("CHAT_PASS ",cid," contexto por ID, ambiguidade segura, modos partilhados, dias e recarga")

	var g: Node = load("res://scripts/game.gd").new()
	add_child(g)
	g._start("agencia")
	var target: Employee = g.sim.staff[0]
	_contact(g.sim,target)
	g.hud.set_speed(2)
	g.hud.chat_request.emit(target.id)
	assert(g._chat_overlay != null and g.speed == 0.0)
	var time: float = g.sim.abs_min
	g._process(1.0)
	assert(g.sim.abs_min == time)
	var overlay: OfficeChatOverlay = g._chat_overlay
	var messages := overlay._chat.history().size()
	var option: Button = overlay._suggestions.get_child(0)
	option.pressed.emit()
	assert(overlay._input_line.text == option.text and overlay._chat.history().size() == messages)
	overlay._input_line.text_submitted.emit("Como você está?")
	assert(overlay._suggestions.visible and overlay._chat.history().size() > 0)
	overlay._input_line.text_submitted.emit("oi")
	await get_tree().process_frame
	assert(g.get_viewport().gui_get_focus_owner() == g._chat_overlay._input_line)
	g._chat_overlay._finish()
	assert(g._chat_overlay == null and g.hud.speed_i == 2)
	print("CHAT_PASS UI real, campo focado e relógio restaurado")
	g.free()
	get_tree().quit()
