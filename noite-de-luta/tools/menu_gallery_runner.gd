extends "res://tools/career_diary_runner.gd"
## Execute com XDG_DATA_HOME temporário e vazio, via tools/design_shots.gd -- --runner=menu_gallery_runner.
## Aceita --pc e --tablet para capturar a mesma navegação em janelas diferentes.

func _shot_menu(key: String) -> void:
	await _frames(7)
	if key.begins_with("hub") and DisplayServer.get_name() != "headless":
		for i in 60:
			if Portraits.pending() == 0:
				break
			await _frames(1)
	_fit(key)
	var page := UIManager.current().scroll()
	var bars := page.get_v_scroll_bar()
	print(key, " ", UILayout.viewport, " altura=", bars.max_value, " área=", bars.page)
	if key.begins_with("menu"):
		_check(bars.max_value - bars.page < 2.0, "Menu sem rolagem " + key)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out_dir.path_join(key+".png")) == OK, key)


func _ready() -> void:
	if not _check(not GameManager.any_save(), "Use perfil de teste vazio"):
		get_tree().quit(1)
		return
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(6)
	await UIManager.screens_ready()
	await _shot_menu("menu")
	if main.desktop == null:
		for i in 5:
			await _tap("Próxima capa")
			await _shot_menu("menu%d" % (i + 2))
	await _tap("Carreira MMA")
	await _shot_menu("empresa")
	await _tap("Presidente")
	await _shot_menu("presidente")
	await _tap("Mundo real")
	await _shot_menu("presidente-real")
	UIManager.goto("menu")
	if "--curto" not in OS.get_cmdline_user_args():
		for role: String in ["empresario", "presidente"]:
			var w := _fixture(role)
			Tutorial.skip(w)
			GameManager.use_slot(1 if role == "empresario" else 2)
			GameManager.start_career(w)
			UIManager.goto("hub")
			await _shot_menu("hub-" + role)
			UIManager.push("secoes")
			await _shot_menu("secoes-" + role)
			var field := UIManager.current().find_children("*", "LineEdit", true, false)[0] as LineEdit
			for q: String in ["rank", "p4p", "cw", "ufc"]:
				field.text = q
				field.text_changed.emit(q)
				field.text_submitted.emit(q)
				await _shot_menu(q + "-" + role)
				var expected := String({"rank":"Rankings", "p4p":"Peso por peso", "cw":"Cage Warriors", "ufc":"UFC"}[q])
				_check(_action(expected) != null, "Busca encontra " + expected)
			if await _tap("UFC"):
				_check(UIManager.current().screen_name == "competicao" and UIManager.current().params.get("series") == "UFC", "Busca abre a organização certa")
			GameManager.close_career()
			UIManager.goto("menu")
			await _shot_menu("menu-" + role)
	main.queue_free()
	await _frames(2)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Galeria e navegação ", checks, " verificações, ", fails, " falhas")
	get_tree().quit(1 if fails else 0)
