extends Node
## Exercises the real HUD button and Game simulation; uses isolated saves.
var game: Node
var sim: OfficeSim
var person: Employee
var company := "agencia"
var test_case := "move"
var checks := 0
var failed := 0

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="): company = arg.trim_prefix("--empresa=")
		if arg.begins_with("--case="): test_case = arg.trim_prefix("--case=")
	_run.call_deferred()

func _ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		printerr("RH_FAIL ", label)
	return ok

func _find_button(root: Node, title: String) -> Button:
	if root is Button and root.text == title:
		return root
	for child: Node in root.get_children():
		var result := _find_button(child, title)
		if result != null: return result
	return null

func _find_log(fragment: String) -> int:
	var count := 0
	for row: Dictionary in sim.log:
		if row.quem == person.id and str(row.texto).contains(fragment): count += 1
	return count

func _until(observed: Callable, steps := 200) -> bool:
	for i in steps:
		if observed.call(): return true
		game._process(0.035)
	return observed.call()

func _run() -> void:
	game = (load("res://scripts/game.gd") as Script).new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(company)
	sim = game.sim
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "Game e casas montados normalmente"):
		return _done()
	game.hud.set_speed(0)
	sim._next_check = INF
	sim.rng.seed = 971
	for e: Employee in sim.staff:
		if e.status == "presente" and not e.ocupado_chefe and not sim.layout.room_at(e.pos).is_empty():
			person = e
			break
	if not _ck(person != null, "funcionário real presente"):
		return _done()
	var stands: Array = sim.layout.slots_by_tag("rh")
	if not _ck(stands.size() >= 2, "posições reais de RH"):
		return _done()
	# Arrange only the initial boss position and targeted fault. No synthetic assignment, travel or completion.
	var near := person.pos
	var found := false
	for off: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var p := sim.layout.cell_pos(sim.layout.to_cell(person.pos + off * 0.8))
		if not sim.layout.nav.is_point_solid(sim.layout.to_cell(p)) and sim.layout.room_at(p) == sim.layout.room_at(person.pos):
			near = p
			found = true
			break
	if not _ck(found and near.distance_to(person.pos) < 1.6, "chefe perto do interlocutor no mesmo cômodo"):
		return _done()
	sim.boss["pos"] = sim.layout.entrance_in if test_case == "cancel" else near
	if test_case == "cancel" and not _ck((sim.boss.pos as Vector3).distance_to(person.pos) > 1.8, "encaminhamento começa à distância"):
		return _done()
	if test_case == "occupied":
		for s: Dictionary in stands: sim.reserved[s.i] = "qa_busy"
	var inaccessible := -1
	if test_case in ["blocked", "alternate"]:
		stands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return person.pos.distance_squared_to(a.approach) < person.pos.distance_squared_to(b.approach))
		var isolate: Array = stands if test_case == "blocked" else [stands[0]]
		inaccessible = int(stands[0].i)
		# Disconnect a tiny cell island at the chosen destinations.
		for s: Dictionary in isolate:
			var center := sim.layout.free_cell_near(sim.layout.to_cell(s.approach))
			for i in [-1, 0, 1]:
				for j in [-1, 0, 1]:
					var cell := center + Vector2i(i, j)
					if (i != 0 or j != 0) and sim.layout.nav.is_in_boundsv(cell): sim.layout.nav.set_point_solid(cell, true)
		for s: Dictionary in isolate:
			_ck(not sim._service_reachable(person.pos, s.approach), "fixture desconecta o destino selecionado")
		if test_case == "alternate":
			_ck(sim._service_reachable(person.pos, stands[1].approach), "vaga alternativa continua navegável")
	game.hud.select_request.emit(person.id)
	var action := _find_button(game.hud._panel_box, "Encaminhar ao RH")
	if not _ck(action != null and not action.disabled, "botão Encaminhar ao RH disponível"):
		return _done()
	action.pressed.emit()
	var task: Dictionary = sim.boss.task
	var desk := _find_button(game.hud, "Voltar pra sua mesa")
	if not _ck(desk != null, "botão real de retorno à mesa"):
		return _done()
	if test_case == "cancel":
		_ck(task.get("acao") == "mandar_rh" and not task.has("ate") and not person.ocupado_chefe, "ordem ainda não comunicada")
		desk.pressed.emit()
		_ck(_find_log("não foi comunicado") == 1 and not person.doing("visitar_rh"), "cancelamento não ouvido tem motivo e não despacha")
		return _done()
	if not _ck(task.get("depois") == "visitar_rh" and person.ocupado_chefe, "ordem aceita na conversa real"):
		return _done()
	if test_case == "move":
		desk.pressed.emit()
		_ck(person.doing("visitar_rh") and not person.ocupado_chefe and sim.boss.moving, "voltar à mesa encerra conversa sem perder o encaminhamento")
	game.hud.set_speed(4)
	if test_case in ["occupied", "blocked"]:
		_ck(_until(func() -> bool: return not person.ocupado_chefe, 100), "guarda libera NPC quando não há vaga")
		_ck(not person.doing("visitar_rh") and not stands.any(func(s: Dictionary) -> bool: return sim.reserved.get(s.i) == person.id), "sem rota falsa nem reserva fantasma")
		_ck(_find_log("está ocupado" if test_case == "occupied" else "sem caminho livre") == 1, "recusa explica o motivo específico")
		_ck(_find_log("concluiu o atendimento no RH") == 0, "recusa não produz conclusão")
		return _done()
	if not _ck(_until(func() -> bool: return person.doing("visitar_rh") and person.phase == "fazendo"), "chegou a pé e começou atendimento"):
		return _done()
	var spot: Dictionary = person.slot
	_ck(sim.layout.room_at(person.pos) == spot.room and person.pos.distance_to(spot.pos) < 0.04, "atendimento no alvo físico da planta")
	_ck(sim.reserved.get(spot.i) == person.id, "posição reservada ao atendido")
	if test_case == "alternate":
		_ck(spot.i != inaccessible, "foi à vaga alternativa navegável, não à mais próxima bloqueada")
	_ck(sim.can_act(person, "mandar_trabalhar").contains("atendimento no RH"), "outra ordem não interrompe um atendimento ativo")
	if test_case == "closing":
		sim.hour = float(sim._cfg_t.get("fecha", 20.0))
		game._process(0.035)
		_ck(sim.day_over and not person.doing("visitar_rh") and not sim.reserved.has(spot.i), "fim de turno libera atendimento e reserva")
		_ck(_find_log("interrompido: o expediente acabou") == 1, "fim de expediente explica interrupção")
		_ck(_find_log("concluiu o atendimento no RH") == 0, "fim de expediente não registra conclusão falsa")
		return _done()
	_ck(_until(func() -> bool: return not person.doing("visitar_rh")), "ciclo termina e NPC volta à rotina")
	_ck(sim.reserved.get(spot.i) != person.id and not person.ocupado_chefe, "atendimento libera a reserva e o personagem")
	_ck(_find_log("concluiu o atendimento no RH") == 1, "uma conclusão, sem repetição")
	_done()

func _done() -> void:
	game.queue_free()
	_report.call_deferred()

func _report() -> void:
	print("RH_FLOW_RESULT ", JSON.stringify({"company": company, "case": test_case, "checks": checks, "failed": failed}))
	get_tree().quit(1 if failed else 0)
