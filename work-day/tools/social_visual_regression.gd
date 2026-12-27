extends Node
## Teste da camada visual: estado oficial primeiro, nenhum save ou player real.

var game: Node
var cid := "agencia"
var results: Array = []
var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	results.append({"ok": ok, "test": label})
	if not ok:
		_failed += 1
		push_error("SOCIAL_VISUAL_FAIL: " + label)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			cid = a.substr(10)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(cid)
	game.hud.set_speed(0)
	var sim: OfficeSim = game.sim
	sim.rng.seed = 33
	sim._next_check = INF
	var e: Employee = sim.staff[0]
	var w: Worker = game.workers[e.id]
	var boss: Worker = game.boss_w
	var deadline := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < deadline and (not boss.ready_body() or not w.ready_body()):
		game._process(1.0 / 60.0)
		await get_tree().create_timer(0.01).timeout
	if not boss.ready_body() or not w.ready_body():
		_check(false, "corpos")
		_finish()
		return
	e.moving = false
	var cue_event := {
		"id": "qa_visual_event", "titulo": "QA", "texto": "QA",
		"cue": {"actor": "a", "kind": "atento", "toward": "chefe"},
		"escolhas": [{"texto": "Fechar"}]
	}
	DB.events[cue_event["id"]] = cue_event
	var before := w.global_position
	var sim_before := e.pos
	var memory := e.memoria.size()
	sim._trigger(cue_event, {"a": e})
	for i in 30:
		game._process(1.0 / 60.0)
	_check(w.anim.social_cue == "atento" and w.anim.social_cue_weight > 0.9 and boss.anim.social_cue.is_empty(), "cue resolve apenas o papel oficial, em modal pausado")
	_check(e.pos == sim_before and before.distance_to(w.global_position) < 0.08 and e.memoria.size() == memory, "cue não move simulação nem cria memória")
	for child: Node in game.hud._modal_box.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			break
	for i in 48:
		game._process(1.0 / 60.0)
	_check(w.anim.social_cue.is_empty() and w.anim.social_cue_weight < 0.003, "fechar evento devolve a pose sem ficar preso")
	DB.events.erase(cue_event["id"])
	# A transferência vem de boss_act + tick e muda as malhas em todos os modos,
	# mesmo que o funcionário esteja atrás da câmera.
	sim.boss["pos"] = sim.layout.cell_pos(sim.layout.free_cell_near(sim.layout.to_cell(e.pos + Vector3(0.20, 0, 0))))
	e.estado["estresse"] = 20.0
	e.estado["medo"] = 70.0
	_check(sim.boss_act(e.id, "mandar_cafe") == "", "pedido real, sem injetar estado de posse")
	var queued := int(sim.coffee_order["id"])
	while sim.coffee_order.get("state") != "retornando" and sim.abs_min < 80.0:
		sim.tick(0.5)
	if sim.coffee_order.get("state") != "retornando":
		_check(false, "preparação concluída")
		_finish()
		return
	game.rig.set_mode(CameraRig.Mode.TERCEIRA)
	game._process(0.03)
	_check(w.anim.office_cup and not boss.anim.office_cup and w._office_visual._mug.visible, "terceira: mensageiro porta xícara única")
	game.rig.set_mode(CameraRig.Mode.PRIMEIRA)
	game._process(0.03)
	_check(w.anim.office_cup and not boss.anim.office_cup and not w._bubble.no_depth_test, "primeira: troca de câmera não muda dono, bolha com oclusão")
	sim.boss_walk_to(sim.layout.entrance_in)
	game.hud.set_speed(4)
	var deadline_min := sim.abs_min + 60.0
	while sim.coffee_order.get("state") != "entregue" and sim.abs_min < deadline_min:
		game._process(0.08)
		if game.hud.modal_open():
			_check(false, "não abre modal durante roteiro de café isolado")
			break
	var delivered: bool = sim.coffee_order.get("state") == "entregue" and sim.boss["coffee"].get("id") == queued
	_check(delivered, "entrega real a 20x e mesma identidade da xícara")
	if not delivered:
		print("SOCIAL_COFFEE_DIAGNOSTIC ", sim.coffee_order, " posição chefe=", sim.boss["pos"], " posição NPC=", e.pos, " tarefa chefe=", sim.boss["task"])
		_finish()
		return
	_check(boss.anim.office_cup and not w.anim.office_cup and not w._office_visual._mug.visible, "transferência trocou a xícara visual sem duplicar")
	var deliveries := 0
	for row: Dictionary in sim.log:
		if str(row["texto"]).contains(" entregou seu café."):
			deliveries += 1
	_check(deliveries == 1, "um registro de entrega")
	_check(sim.boss_drink_coffee() and not sim.boss_drink_coffee(), "consumo acontece uma vez")
	game._process(0.02)
	_check(boss.anim.office_cup_sip > 0.0 and boss.anim.office_cup, "gole visual usa o relógio de consumo")
	game._process(0.20)
	_check(not boss.anim.office_cup and not boss._office_visual._mug.visible, "xícara sai depois do gole")
	game.rig.set_mode(CameraRig.Mode.GERENCIAL)
	game._process(0.02)
	_check(w._bubble.no_depth_test, "gerencial restaura as falas no recorte")
	# O foco da conversa deve ser legível até se três âncoras coincidirem.
	var neighbor: Worker = game.workers[sim.staff[1].id]
	var cam: Camera3D = game.rig.cam
	Worker.view_cam = cam
	var center := cam.global_position - cam.global_basis.z * 5.0
	for speaker: Worker in [w, boss, neighbor]:
		speaker.visible = true
		speaker._bubble.visible = true
		speaker._bubble.text = "O que você achou da reunião de hoje?"
		speaker._bubble.global_position = center
	w.set_selected(true)
	boss._bubble.offset = Vector2.ZERO
	Worker.arrange_speech({neighbor.name: neighbor, w.name: w}, boss)
	_check(w._bubble.visible and boss._bubble.visible and boss._bubble.offset.y > 0.0, "resposta e fala do chefe em linhas separadas")
	_check(not neighbor._bubble.visible, "conversa de fundo não cobre a resposta")
	_finish()


func _finish() -> void:
	game.queue_free()
	await get_tree().process_frame
	print("SOCIAL_VISUAL_REPORT ", JSON.stringify({"company": cid, "checks": results.size(), "failed": _failed, "display": DisplayServer.get_name(), "details": results}))
	get_tree().quit(1 if _failed else 0)
