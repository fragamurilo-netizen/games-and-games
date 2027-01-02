extends SceneTree
## Executar com dados de usuário isolados: godot --audio-driver Dummy --script res://tools/pc_test.gd -- --pc
## Com --out=PASTA no fim, grava as capturas da janela nessa pasta.

var _errors := 0
var _out := ""


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_errors += 1
		push_error(detail)
	else:
		print("OK  ", detail)


func _key(code: Key, alt: bool = false) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.alt_pressed = alt
		ev.pressed = down
		root.push_input(ev, true)


func _shot(label: String) -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := _out.path_join(label + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "Captura " + path)


func _start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	OS.low_processor_usage_mode = false
	AppSettings.load_settings()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui := root.get_node("UIManager")
	await _frames(8)
	await ui.screens_ready()
	_check(main.desktop != null, "Edição para PC")
	if main.desktop == null:
		quit(1)
		return
	await _shot("CagePulse-PC")
	_key(KEY_DOWN)
	await _frames(6)
	_check(ui.current().get("_selected") == 1, "Seta para baixo navega no menu")
	await _shot("Boxe-PC")
	_key(KEY_DOWN)
	await _frames(6)
	await _shot("Mundo-Real-PC")
	_key(KEY_UP)
	_key(KEY_UP)
	await _frames(3)
	ui.push("new_career", {"slot": 1})
	await _frames(8)
	await _shot("Nova-Carreira-PC")
	var role := ui.current().find_child("PCDefault", true, false) as Button
	_check(role != null, "Papel do empresário acessível pelo teclado")
	if role != null:
		role.emit_signal("pressed")
		await _frames(8)
		await _shot("Fundar-PC")
	if Promotions.licensed():
		var create: Variant = ui.current()
		create.call("_select_role")
		create.call("_change_role", "presidente")
		create.set("_setup_team", true)
		create.refresh()
		await _frames(6)
		_check(create.get("_real") == AppSettings.world_real, "Universo escolhido em Opções")
		await _shot("VANTA-PC")
		create.set("_real", true)
		create.refresh()
		await _frames(6)
		await _shot("UFC-PC")
	ui.back()
	await _frames(6)
	_key(KEY_F1)
	await _frames(4)
	_check(ui.has_modal(), "F1 abre os controles")
	await _shot("Controles-PC")
	_key(KEY_ESCAPE)
	await _frames(4)
	_check(not ui.has_modal(), "Esc fecha os controles")
	_key(KEY_F2)
	await _frames(6)
	_check(ui.current().screen_name == "settings", "F2 abre as opções")
	await _shot("Opcoes-PC")
	var page: ScrollContainer = ui.current().scroll()
	if page.get_v_scroll_bar().max_value <= page.get_v_scroll_bar().page:
		var gap := Control.new()
		gap.custom_minimum_size.y = 1800
		ui.current().content().add_child(gap)
		await _frames(4)
	_key(KEY_END)
	_check(page.scroll_vertical > 0, "End rola a lista")
	_key(KEY_HOME)
	_check(page.scroll_vertical == 0, "Home volta ao início")
	if DisplayServer.get_name() != "headless":
		var size := root.size
		root.size = Vector2i(960, 540)
		await _frames(6)
		await _shot("Opcoes-PC-960")
		_check(main.size.is_equal_approx(root.get_visible_rect().size), "Layout segue a janela")
		_key(KEY_F11)
		await _frames(6)
		_check(main.desktop.fullscreen(), "F11 abre tela cheia")
		_key(KEY_ENTER, true)
		await _frames(6)
		_check(not main.desktop.fullscreen(), "Alt + Enter volta à janela")
		root.size = size
		await _frames(6)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_XBUTTON1
	ev.pressed = true
	root.push_input(ev, true)
	await _frames(4)
	_check(ui.current().screen_name == "menu", "Botão lateral volta ao menu")
	var gm := root.get_node("GameManager")
	gm.world = Career.new_career("Equipe Nova Era", "NVE", "BRA", "Recife", Color.RED, Color.WHITE, 400000.0, 2027)
	gm.world_changed.emit()
	ui.goto("hub")
	await _frames(32)
	await _shot("Carreira-PC")
	_check(ui.current().get_script().resource_path == "res://scripts/ui/screens/hub_screen.gd", "Início do empresário")
	ui.push("hub", {"painel_completo": true})
	await _frames(5)
	_check(ui.current().get_script().resource_path == "res://scripts/ui/screens/hub_screen.gd", "Boletim completo da equipe")
	ui.back()
	await _frames(5)
	var field := LineEdit.new()
	main.add_child(field)
	field.grab_focus()
	_key(KEY_3)
	await _frames(3)
	_check(ui.area == "hub", "Digitar no campo mantém a área")
	field.queue_free()
	await _frames(3)
	_key(KEY_F1)
	_key(KEY_3)
	_check(ui.area == "hub", "Janela de controles bloqueia os números")
	_key(KEY_ESCAPE)
	await _frames(5)
	_key(KEY_3)
	await _frames(28)
	_check(ui.area == "rankings", "Tecla 3 abre rankings")
	await _shot("Ranking-PC")
	_key(KEY_1)
	await _frames(6)
	_check(ui.area == "hub", "Tecla 1 abre o início")
	_key(KEY_2)
	await _frames(12)
	await _shot("Equipe-PC")
	for athlete: Fighter in gm.world.fighters.values().slice(0, 6):
		athlete.team_id = gm.world.user_team_id
	ui.current().refresh()
	await _frames(10)
	_check(ui.current().find_child("PCDefault", true, false) != null, "Elenco com o primeiro atleta selecionado")
	await _shot("Elenco-PC")
	gm.world = Org.new_career("Liga Nova Era", "LNE", "BRA", Color.RED, Color.WHITE, 6000000.0, 2027, "Recife")
	ui.restart_career()
	await _frames(12)
	_check(ui.current().get_script().resource_path == "res://scripts/ui/screens/org_hub_screen.gd", "Início do presidente")
	await _shot("Presidente-PC")
	_key(KEY_I)
	await _frames(6)
	_check(ui.current().screen_name == "inbox", "Tecla I abre mensagens")
	await _shot("Caixa-PC")
	ui.back()
	await _frames(6)
	_key(KEY_2)
	await _frames(10)
	_check(ui.area == "events", "Tecla 2 abre os eventos da organização")
	await _shot("Eventos-PC")
	_key(KEY_1)
	await _frames(5)
	ui.push("hub", {"painel_completo": true})
	await _frames(6)
	_check(ui.current().get_script().resource_path == "res://scripts/ui/screens/org_hub_screen.gd", "Boletim completo da organização")
	ui.back()
	await _frames(6)
	ui.goto("menu")
	await _frames(8)
	gm.world = null
	print("PC, falhas: ", _errors)
	quit(0 if _errors == 0 else 1)
