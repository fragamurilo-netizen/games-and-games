extends Node
## Testa o controle da peça de improviso do início até a reação.
var failed := 0


func check(ok: bool, title: String) -> void:
	if not ok:
		failed += 1
		push_error(title)


func _ready() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	var sim: OfficeSim = game.sim
	var ui: CanvasLayer = game.improv
	sim._next_check = INF
	for j in 240:
		sim.tick(0.5)
	game.hud.set_speed(2)
	game._process(0.0)
	var screen := get_viewport().get_visible_rect()
	check(screen.encloses(ui.ticket.get_global_rect()) and not ui.ticket.get_global_rect().intersects(game.hud._badge.get_global_rect()), "megafone na tela")
	check(game.hud.over_ui(ui.ticket.get_global_rect().get_center()), "não caminha ao abrir o comando")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_I
	ui._input(key)
	check(ui.panel.visible and game.hud.speed_i == 0 and game.hud.modal_open(), "I pausa e abre")
	if not ui.panel.visible:
		get_tree().quit(1)
		return
	var clock := sim.abs_min
	game._process(0.08)
	check(sim.abs_min == clock and not game.story.ticket.visible, "expediente e história pausados")
	var funds := sim.money
	var area := get_viewport().get_visible_rect()
	for b: Button in ui._list:
		b.pressed.emit()
		await get_tree().process_frame
		for choice: Button in ui._choices:
			choice.pressed.emit()
			for item: Control in [choice, ui._title, ui._go, ui._description, ui._warning, ui._scope, ui._terms]:
				check(area.encloses(item.get_global_rect()), "dentro da tela " + str(item.name))
		check(not ui._description.get_global_rect().intersects(ui._method.get_global_rect()), "descrição " + b.text)
		check(not ui._scope.get_global_rect().intersects(ui._terms.get_global_rect()), "participantes " + b.text)
	check(sim.boss.task.is_empty() and sim.money == funds, "prévia sem custo")
	key.keycode = KEY_ESCAPE
	ui._input(key)
	check(not game.hud.modal_open() and game.hud.speed_i == 2, "Esc restaura velocidade")
	ui.ticket.pressed.emit()
	ui._sheet.get_node("Idea_bonus").pressed.emit()
	ui._go.pressed.emit()
	check(sim.boss.moving, "a caminho da equipe")
	game._unhandled_input(key)
	check(sim.money == funds and sim.boss.task.is_empty(), "cancelar antes de chegar preserva o caixa")
	for j in 3:
		game._process(0.75)
	ui.ticket.pressed.emit()
	ui._sheet.get_node("Idea_announcement").pressed.emit()
	ui._line.text = "Sexta-feira começa agora!"
	ui._choices[1].pressed.emit()
	check(not ui._go.disabled and ui._choice == 1 and ui._line.visible, "anúncio disponível")
	ui._go.pressed.emit()
	check(not ui.panel.visible and game.hud.speed_i == 1, "inicia em 1x")
	check(sim.boss.task.get("message") == "Sexta-feira começa agora!", "texto livre recebido")
	for j in 90:
		if not sim.improv.active.is_empty():
			break
		game._process(0.75)
		game.rig._process(0.75)
	ui.step()
	check(ui._countdown > 0 and not sim.improv.active.is_empty(), "tempo restante")
	for j in 90:
		if sim.improv.active.is_empty():
			break
		game._process(0.75)
		game.rig._process(0.75)
	ui.step()
	check(ui._countdown == -1 and sim.improv.last.get("id") == "announcement", "resultado")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Interface de improviso | falhas ", failed)
	get_tree().quit(0 if failed == 0 else 1)
