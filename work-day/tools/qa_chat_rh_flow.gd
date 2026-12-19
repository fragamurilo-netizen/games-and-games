extends Node
var game: Node
var sim: OfficeSim
var person: Employee
var company := "agencia"
var phase := "flow"
var checks := 0
var failed := 0
func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="): company = a.trim_prefix("--empresa=")
		if a.begins_with("--phase="): phase = a.trim_prefix("--phase=")
	_run.call_deferred()
func ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failed += 1; printerr("CHAT_RH_FAIL ", label)
	return ok
func near() -> void:
	for off: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var p := sim.layout.cell_pos(sim.layout.to_cell(person.pos + off * 0.8))
		if not sim.layout.nav.is_point_solid(sim.layout.to_cell(p)) and sim.layout.room_at(p) == sim.layout.room_at(person.pos):
			sim.boss.pos = p
			return
func open() -> bool:
	near()
	game.hud.chat_request.emit(person.id)
	return ck(game._chat_overlay != null and game.speed == 0.0, "HUD abre chat real e pausa")
func send(text: String) -> String:
	var overlay: OfficeChatOverlay = game._chat_overlay
	overlay._input_line.text_submitted.emit(text)
	return str(overlay._list.get_child(-1).get_child(-1).text)
func close() -> void:
	game._chat_overlay._finish()
func until(condition: Callable, steps := 400) -> bool:
	for i in steps:
		if condition.call(): return true
		game._process(0.035)
	return condition.call()
func _run() -> void:
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(company)
	sim = game.sim
	game.hud.set_speed(4)
	sim._next_check = INF
	sim.rng.seed = 971
	if phase == "reopen":
		if not ck(FileAccess.file_exists("user://chat-rh-receipt.json"), "recibo da fase anterior existe"): return done()
		var receipt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://chat-rh-receipt.json"))
		person = sim.by_id[receipt.person]
		ck(sim.social.player_chat_records(person.id).any(func(r: Dictionary) -> bool: return r.intent == "rh"), "memória RH recuperada de outro processo")
		if not open(): return done()
		var reply := send("Retomar")
		ck(reply.begins_with("Falávamos do RH") and reply.contains("não comprova uma visita"), "recarga não inventa consulta concluída")
		ck(sim.boss.task.is_empty() and not person.doing("visitar_rh"), "retomar não duplica encaminhamento")
		ck(not JSON.stringify(sim.social.player_chat_records(person.id)).contains("canariobruto"), "texto digitado não armazenado")
		close()
		return done()
	for e: Employee in sim.staff:
		if e.status == "presente" and not e.ocupado_chefe and not sim.layout.room_at(e.pos).is_empty(): person = e; break
	if not ck(person != null, "personagem real no escritório"): return done()
	if not open(): return done()
	var task_before: Dictionary = sim.boss.task.duplicate(true)
	for phrase: String in ["Não vá ao RH", "Vá ao RH e busque café", "o que é RH?", "Ela disse que você pode ir ao RH", "pode ir ao RH amanhã?", "Se terminar o trabalho, vá ao RH", "Você já foi ao RH?", "Estou falando de RH"]:
		send(phrase)
		if not ck(sim.boss.task == task_before and not person.doing("visitar_rh"), "não executar contexto/condição: " + phrase):
			close(); return done()
	var now := sim.abs_min
	game._process(1.0)
	ck(sim.abs_min == now, "janela mantém pausa sem agendar ação oculta")
	if phase == "occupied":
		for station: Dictionary in sim.layout.slots_by_tag("rh"): sim.reserved[station.i] = "qa_busy"
	var reply := send("Pode ir ao RH, por favor?")
	if not ck(reply.contains("Encaminhamento comunicado") and sim.boss.task.get("acao") == "mandar_rh", "pedido digitado despacha ação verdadeira"):
		close(); return done()
	ck(reply.contains("vaga e caminho livre"), "resposta não garante atendimento antes da chegada")
	ck(send("Como está o RH?").contains("Feche o chat"), "status reconhece conversa pendente")
	var task_snapshot: Dictionary = sim.boss.task.duplicate(true)
	ck(send("Pode ir ao RH?").contains("Não pude aceitar") and sim.boss.task == task_snapshot, "pedido duplicado explica motivo e mantém ação")
	close()
	ck(game._chat_overlay == null and game.hud.speed_i == 4, "fechar retoma o expediente")
	if phase == "occupied":
		ck(until(func() -> bool: return not person.ocupado_chefe), "conversa conclui")
		if not open(): return done()
		ck(send("Como está o RH?").contains("RH está ocupado"), "status explica vaga ocupada do estado real")
		ck(not person.doing("visitar_rh"), "recusa não visita")
		close(); return done()
	if not ck(until(func() -> bool: return person.doing("visitar_rh") and person.phase == "fazendo"), "trajeto real chega ao RH"):
		return done()
	ck(sim._rh_at_station(person), "reserva e posição físicas coerentes")
	near()
	game.hud.chat_request.emit(person.id)
	ck(game._chat_overlay == null, "RH privado continua sem chat durante atendimento")
	ck(until(func() -> bool: return not person.doing("visitar_rh") and not OfficePerception._private_room(sim.layout, sim.layout.room_at(person.pos))), "termina atendimento e volta à área comum")
	if not open(): return done()
	ck(send("Como está o RH?").contains("concluiu o atendimento no RH"), "conclusão vem do registro real")
	ck(send("Retomar").contains("concluiu o atendimento no RH"), "retomar usa estado atual, não repete pedido")
	send("canariobruto, não entendi")
	close()
	sim.save_social()
	var f := FileAccess.open("user://chat-rh-receipt.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"person": person.id})); f.close()
	done()
func done() -> void:
	game.queue_free()
	report.call_deferred()
func report() -> void:
	print("CHAT_RH_RESULT ", JSON.stringify({"company": company, "phase": phase, "checks": checks, "failed": failed}))
	get_tree().quit(1 if failed else 0)
