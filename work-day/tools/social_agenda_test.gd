extends Node
var count := 0
var failed := 0
var game: Node
var sim: OfficeSim


func check(ok: bool, key: String) -> void:
	count += 1
	if not ok:
		push_error(key)
		failed += 1


func press(node: Node, key: String) -> bool:
	var b := node.find_child(key, true, false) as Button
	check(b != null and not b.disabled, key)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


func _ready() -> void:
	game = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	sim = game.sim
	sim._next_check = INF
	for i in 24:
		sim.tick(0.25)
	var e: Employee = sim.by_id.renata
	e.estado.medo = 0
	e.estado.estresse = 20
	e.estado.simpatia = 88
	e.estado.respeito = 86
	e.estado.bexiga = 10
	e.estado.fome = 5
	sim._release(e)
	e.mente.erase("abordagem")
	game._select(e.id)
	press(game.hud, "CallToOffice")
	for i in 170:
		game._process(0.6)
		if game.agenda.page.visible:
			break
	check(sim.visit.phase == "choose" and game.agenda.page.visible, "chamada chegou")
	if game.agenda.page.visible:
		var time := sim.abs_min
		game._process(2)
		check(time == sim.abs_min and game.hud.modal_open(), "pausa na cadeira")
		press(game.agenda, "Visit_joke")
		for i in 34:
			game._process(0.4)
		check(game.agenda.page.visible and sim.visit.choices.has("joke"), "resposta e nova rodada")
		press(game.agenda, "Visit_chat")
		check(game._chat_overlay != null and not game.agenda.page.visible, "conversa livre na sala")
		if game._chat_overlay != null:
			game._chat_overlay._send("Você está bem?")
			game._close_chat()
	else:
		sim.visit.finish()
	sim.hour = 11
	e.estado.estresse = 5
	e.estado.medo = 0
	e.estado.simpatia = 88
	e.estado.respeito = 90
	var dinner := sim.ai.dinner
	check(dinner._invite(e), "convite")
	game._process(0)
	check(game.agenda.ticket.visible, "aviso de jantar")
	game.agenda.ticket.pressed.emit()
	press(game.agenda,"Accept")
	check(dinner.invitation.get("state") == "accepted", "aceite")
	sim._end_day()
	if not press(game.hud, "GoToDinner") or game.dinner_visit == null:
		push_error("sem cena de jantar")
		get_tree().quit(1)
		return
	var scene: CanvasLayer = game.dinner_visit
	for i in 3:
		scene.advance()
	scene.choose(1)
	scene.leave()
	check(dinner.invitation.state == "complete" and e.mente.personal.dinner.visits == 1, "visita concluída uma vez")
	check(game.dinner_visit == null and game.home_screen.visible and game.home.hour >= 20, "volta para casa")
	game.home.sleep_until_morning()
	game.home_screen.done.emit()
	check(sim.day == 2 and not game.home_screen.visible and not game.hud.modal_open(), "expediente seguinte")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Visita, chat e jantar | verificações ", count, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)
