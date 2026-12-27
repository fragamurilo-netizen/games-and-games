extends Node
## Regressão do cartão vazio. --out=DIR no Vulkan também captura a janela real.
var game: Node
var issues := 0
var checks := 0
var out := ""


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		issues += 1
		push_error(note)


func _frames() -> void:
	for i in 3:
		await get_tree().process_frame


func _click(button: Control) -> void:
	_check(button != null and button.is_visible_in_tree() and (not button is Button or not button.disabled), "Botão disponível")
	if button == null:
		return
	var p := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	get_viewport().push_input(motion,true)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = p
		get_viewport().push_input(event,true)
	game._process(0)
	await _frames()


func _bounds() -> void:
	var page: Control = game.agenda.page
	var rect := page.get_global_rect()
	var screen := get_viewport().get_visible_rect()
	print("Tela ",screen.size," · convite ",rect)
	_check(page.is_visible_in_tree() and rect.has_area() and screen.encloses(rect),"Cartão dentro da janela")
	var text_found := false
	for c: Control in page.find_children("*","Control",true,false):
		if c is Label or c is Button:
			if c is Label and game.sim.ai.dinner.invitation.text in c.text:
				text_found = true
			var r := c.get_global_rect()
			_check(c.is_visible_in_tree() and r.has_area() and rect.encloses(r) and screen.encloses(r),"Fora da tela %s em %s" % [c.text,r])
	_check(text_found,"Mensagem da pessoa que convidou")


func _invite() -> void:
	var sim: OfficeSim = game.sim
	sim._next_check = INF
	for i in 24:
		sim.tick(0.25)
	var e: Employee = sim.by_id.juliana
	sim.hour = 11
	if e.status != "presente":
		sim._arrive_office(e, true)
	e.estado.medo = 0
	e.estado.humor = 82
	e.estado.energia = 90
	e.estado.estresse = 5
	e.estado.simpatia = 88
	e.estado.respeito = 90
	e.mente.erase("abordagem")
	sim.bonds.state(e)
	var dinner := sim.ai.dinner
	_check(dinner._invite(e),"Convite da Juliana")
	game.hud._fill_feed()
	game._process(0)


func _capture(path: String) -> void:
	# Evita redesenhar o escritório nas esperas entre cliques, principalmente
	# com Vulkan por software. Cada imagem é renderizada pelo jogo completo.
	get_viewport().disable_3d = false
	for i in 3:
		await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(out.path_join(path)) == OK,"Captura " + path)
	get_viewport().disable_3d = true


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
			get_viewport().disable_3d = true
	game = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	var sim: OfficeSim = game.sim
	var dinner := sim.ai.dinner
	_invite()
	if not out.is_empty():
		while not game.boss_w.ready_body():
			game._process(0.01)
			await get_tree().process_frame
		game.rig.set_mode(CameraRig.Mode.TERCEIRA)
		game.rig.snap()
	await _frames()
	var agenda: CanvasLayer = game.agenda
	_check(dinner.host().apelido in game.hud._headline.text,"Convite no rádio corredor")
	await _click(game.hud._headline)
	_bounds()
	if DisplayServer.get_name() == "headless":
		for window_size: Vector2i in [Vector2i(1538,1353), Vector2i(2560,1080), Vector2i(1280,720)]:
			get_window().size = window_size
			await _frames()
			_bounds()
	var time := sim.abs_min
	game._process(2)
	_check(game.hud.modal_open() and sim.abs_min == time,"Relógio suspenso durante o convite")
	if not out.is_empty():
		await _capture("jantar.png")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	get_viewport().push_input(esc,true)
	game._process(0)
	await _frames()
	_check(agenda.ticket.visible and not agenda.page.visible and dinner.invitation.state == "pending","Fechar sem responder")
	game._process(1.5)
	_check(sim.abs_min > time,"Relógio voltou a correr")
	await _click(agenda.ticket)
	_bounds()
	await _click(agenda.page.find_child("Accept",true,false))
	_check(dinner.invitation.state == "accepted" and not agenda.page.visible,"Confirmação")
	await _click(agenda.ticket)
	_bounds()
	await _click(agenda.page.find_child("Keep",true,false))
	_check(dinner.invitation.state == "accepted" and not game.hud.modal_open(),"Manter a combinação")
	sim._end_day()
	game._process(0)
	await _frames()
	for id: String in ["GoToDinner","GoHome"]:
		var b := game.hud._modal_box.find_child(id,true,false) as Button
		_check(b != null and b.is_visible_in_tree() and game.hud._modal_scroll.get_global_rect().encloses(b.get_global_rect()),id + " visível no relatório")
	if not out.is_empty():
		await _capture("relatorio.png")
	await _click(game.hud._modal_box.find_child("GoHome",true,false))
	_check(dinner.invitation.state == "declined" and not game.hud.modal_open() and not agenda.ticket.visible and game.home_screen.visible,"Avisar e ir pra casa")
	if out.is_empty() and game.home_screen != null:
		for key: String in ["Decline","Cancel"]:
			game.home.sleep_until_morning()
			game.home_screen.done.emit()
			_invite()
			await _frames()
			await _click(agenda.ticket)
			if key == "Cancel":
				await _click(agenda.page.find_child("Accept",true,false))
				await _click(agenda.ticket)
			await _click(agenda.page.find_child(key,true,false))
			_check(dinner.invitation.state == "declined" and not game.hud.modal_open() and not agenda.ticket.visible,key)
			sim._end_day()
			await _frames()
			await _click(game.hud._modal_box.find_child("GoHome",true,false))
	game.queue_free()
	await _frames()
	print("Convite para jantar · verificações ",checks," · falhas ",issues)
	get_tree().quit(1 if issues else 0)
