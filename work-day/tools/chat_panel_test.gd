extends Node
## O histórico, os atalhos e as escolhas usam o mesmo painel da partida.
var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	get_window().size = Vector2i(1280,720)
	for company: String in ["agencia","advocacia","atendimento"]:
		await _exercise(company)
	print("Painel de conversa | ",checks," verificações | ",failed," falhas")
	get_tree().quit(1 if failed else 0)


func _key(chat: OfficeChatOverlay, code: Key, alt := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	key.alt_pressed = alt
	chat._input(key)


func _open(pc: ComputerSystem,e: Employee) -> OfficeChatOverlay:
	var overlay := OfficeChatOverlay.new()
	add_child(overlay)
	overlay.open_chat(pc,e)
	return overlay


func _exit(chat: OfficeChatOverlay) -> void:
	_key(chat,KEY_ESCAPE)
	_check(not chat.visible,"Esc devolve o controle")
	chat.queue_free()
	await get_tree().process_frame


func _settle() -> void:
	for frame in 4:
		await get_tree().process_frame


func _exercise(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid,"m",240)
	var e := sim.staff[0]
	e.status = "presente"
	e.chegada_h = 8.0
	e.mente.erase("abordagem")
	e.estado.medo = 0
	e.estado.estresse = 20
	e.estado.simpatia = 88
	e.pos = sim.layout.room_center("O")
	sim.boss.pos = e.pos + Vector3.RIGHT*0.6
	sim.hour = 10.0
	var desk := DeskInteractions.new()
	desk.setup(sim,[])
	var chat := _open(desk.pc,e)
	await _settle()
	_check(get_viewport().gui_get_focus_owner()==chat._input_line,"Foco inicial")
	var before := chat._chat.history().size()
	_key(chat,KEY_TAB)
	_check(chat._mode==1,"Tab muda de assunto")
	chat._tabs.get_child(3).pressed.emit()
	_key(chat,KEY_2,true)
	_check(chat._input_line.text.contains("15 minutos") and chat._back.visible and chat._chat.history().size()==before,"Alt + 2 é editável")
	chat._back.pressed.emit()
	_check(chat._suggestions.visible and chat._input_line.text.is_empty(),"Voltar às opções")
	chat._back.pressed.emit()
	_check(chat._input_line.text.contains("15 minutos"),"Restaurar rascunho abandonado")
	chat._back.pressed.emit()
	chat._suggestions.get_child(1).pressed.emit()
	chat._submit.pressed.emit()
	await _settle()
	_check(chat._mode==0 and chat._input_line.has_focus() and not desk.pc.store.data.agenda.is_empty(),"Agendar e voltar às respostas")
	_check(chat._chat.history().size()==before+1 and not chat._chat.history()[-1].get("effect","").is_empty(),"Efeito registrado")
	var effect := str(chat._chat.history().back().get("effect",""))
	var copies := 0
	for label: Label in chat._list.find_children("*","Label",true,false):
		copies += int(label.text==effect)
	_check(copies==1,"Efeito exibido uma vez")
	chat._input_line.text = "rascunho"
	_key(chat,KEY_UP)
	_check(chat._input_line.text.contains("15 minutos"),"Subir na conversa")
	_key(chat,KEY_DOWN)
	_check(chat._input_line.text=="rascunho","Restaurar a frase em edição")
	chat._send("Projetos")
	await _settle()
	_check(chat._suggestions.get_child(0).text=="Projeto 1","Opções dos projetos")
	chat._suggestions.get_child(0).pressed.emit()
	chat._submit.pressed.emit()
	await _settle()
	_check(chat._suggestions.get_child(1).text=="Delegar entrega","Opções da entrega")
	chat._suggestions.get_child(1).pressed.emit()
	chat._submit.pressed.emit()
	_check(chat._suggestions.get_child(0).text=="Confirmar" and not chat._delivery.visible,"Delegação em espera")
	_key(chat,KEY_1,true)
	chat._submit.pressed.emit()
	_check(chat._delivery.visible and chat._delivery.text.contains("Prazo dia") and desk.pc.chat_deliveries(e.id).size()==1,"Entrega confirmada com prazo")
	if cid == "agencia":
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				await _settle()
				await RenderingServer.frame_post_draw
				_check(get_viewport().get_texture().get_image().save_png(arg.substr(6)) == OK,"Captura do painel")
	chat._send("Cancelar entrega")
	chat._send("Confirmar")
	_check(not chat._delivery.visible,"Entrega cancelada")
	for i in chat._tabs.get_child_count():
		chat._tabs.get_child(i).pressed.emit()
		await _settle()
		_check(get_viewport().get_visible_rect().encloses(chat._panel.get_global_rect()),"Painel visível")
		_check(chat._scroll.size.y>200 and chat._scroll.get_v_scroll_bar().value>=chat._scroll.get_v_scroll_bar().max_value-chat._scroll.get_v_scroll_bar().page-3,"Última linha visível "+str(i))
		_check(chat.cover_fraction()<0.45,"Espaço para a câmera")
	chat._send("Como está sua carga?")
	chat._send("O que combinamos?")
	for phrase: String in ["Projetos","Projeto 1","Quanto falta?","Agenda","Me lembre daqui a 45 minutos"]:
		chat._send(phrase)
	await _settle()
	_check(chat._archive.visible,"Histórico navegável")
	chat._archive.pressed.emit()
	_check(chat._scroll.scroll_vertical==0,"Voltar ao começo")
	chat._archive.pressed.emit()
	await _settle()
	_check(chat._stick and chat._scroll.scroll_vertical>0,"Última resposta")
	await _exit(chat)
	chat = _open(desk.pc,e)
	await _settle()
	_check(chat._list.get_child_count()>=4,"Histórico ao reabrir")
	chat._send("Venha à minha sala")
	_check(chat._suggestions.get_child(0).text=="Confirmar" and sim.visit.guest.is_empty(),"Convite aguarda confirmação")
	chat._send("Cancelar")
	_check(sim.visit.guest.is_empty() and not chat._ended,"Cancelar não chama à sala")
	sim.boss.offsite = true
	chat._send("Pode sair mais cedo hoje")
	_check(chat._ended and not e.sai_cedo and not chat._entry.visible,"Interrupção")
	await _exit(chat)
	sim.boss.offsite = false
	chat = _open(desk.pc,e)
	chat._send("Venha à minha sala")
	chat._send("Confirmar")
	_check(chat._ended and not chat._entry.visible and sim.visit.guest==e.id,"Chamado encerra conversa")
	await _exit(chat)
