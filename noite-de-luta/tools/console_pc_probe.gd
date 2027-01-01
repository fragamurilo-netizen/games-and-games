extends SceneTree
## Em um perfil limpo. --pc liga a interface de computador na compilação do editor.
## godot --headless --resolution 1280x720 --script res://tools/console_pc_probe.gd -- --pc
var errors := 0
var checks := 0
var output := ""


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(detail)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for held in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = held
		root.push_input(ev, true)


func _pad(code: JoyButton) -> void:
	for held in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = code
		ev.pressed = held
		root.push_input(ev, true)


func _shot(tag: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output.path_join(tag + ".png")) == OK, tag)


func _run() -> void:
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--out="):
			output = opt.substr(6)
			DirAccess.make_dir_recursive_absolute(output)
	OS.low_processor_usage_mode = false
	AppSettings.load_settings()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	root.size = Vector2i(1280, 720)
	var main := load("res://scenes/main.tscn").instantiate() as Control
	root.add_child(main)
	await _wait(9)
	var ui := root.get_node("UIManager")
	await ui.screens_ready()
	var menu = ui.current()
	if not "_modes" in menu or menu._modes.size() < 6:
		push_error("Tela de PC ausente. Verifique --pc e a resolução.")
		quit(1)
		return
	var total: int = menu._modes.size()
	var quick := total - 6
	_check(menu._entries[0].has_focus(), "Foco na abertura")
	for i in total:
		if i > 0:
			if i % 2 == 1:
				_pad(JOY_BUTTON_DPAD_DOWN)
			else:
				_key(KEY_DOWN)
			await _wait(4)
		var row: Button = menu._entries[i]
		_check(row.has_focus() and menu._active == i, "Cartaz e foco do modo %d" % i)
		_check(row.get_global_rect().end.y <= main.size.y, "Modo %d dentro da janela" % i)
		_check(menu._duel.visible == (i == quick), "Atalho de exibição no modo %d" % i)
		await _shot("modo-%d" % i)
	for i in total - 1 - quick:
		_pad(JOY_BUTTON_DPAD_UP)
	await _wait(5)
	_check(menu._active == quick, "Retorno pela cruz do controle")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(5)
	_check(menu._cover == 1, "Capa seguinte")
	_key(KEY_Q)
	await _wait(6)
	_check(menu._cover == 0, "Capa anterior")
	_pad(JOY_BUTTON_Y)
	await _wait(5)
	var table = ui.current()
	if table.screen_name != "quick_fight":
		push_error("Y deve abrir a exibição")
		quit(1)
		return
	var limit := Time.get_ticks_msec() + 60000
	while not table._loaded and Time.get_ticks_msec() < limit:
		await process_frame
	await _wait(10)
	_check(table._loaded and table._division == "M77", "Carregou a dupla M77")
	if table._loaded:
		_check(table._pick[0].height_cm == 187 and table._pick[1].height_cm == 174, "Alturas da dupla")
		_check(table._pick[0].base == "boxe" and table._pick[1].base == "wrestling", "Estilos da dupla")
		_check(table._wheels[0].has_focus(), "Foco no córner vermelho")
		await _portraits()
		await _shot("duelo")
		_pad(JOY_BUTTON_A)
		await _wait(9)
		_check(table._ready_side[0] and table._wheels[1].has_focus(), "Confirmação passa para o lado azul")
		await _shot("confirmado")
	ui.back()
	await _wait(7)
	_check(ui.current() == menu and menu._entries[quick].has_focus(), "Recupera o foco ao voltar")
	await _portraits()
	print("Console PC | ", checks, " verificações | ", errors, " falhas")
	quit(1 if errors else 0)


## A montagem dos retratos continua fora da árvore da tela. Não encerrar
## o servidor de recursos enquanto ela ainda estiver carregando as imagens.
func _portraits() -> void:
	var portraits := root.get_node("Portraits")
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limit:
		if not HumanPortrait._running and HumanPortrait._queue.is_empty() and portraits.pending() == 0:
			break
		await process_frame
	await _wait(5)
