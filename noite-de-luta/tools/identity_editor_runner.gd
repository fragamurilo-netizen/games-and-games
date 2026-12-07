extends Node
var out_dir := "build/editor-2.2"
func _ready() -> void:
	call_deferred("_run")
func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	while Portraits.pending() > 0 or PortraitView.async_pending > 0 or BodyView.pending > 0:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/" + name + ".png")
func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Career.new_career("Teste Visual", "", "BRA", "Recife", Color("b3262e"), Color("f1f0ec"), 250000.0, 2027)
	var f: Fighter = w.fighters.values()[20]
	f.team_id = w.user_team_id
	GameManager.start_career(w)
	UIManager.goto("team")
	UIManager.push("look", {"id": f.id})
	await _shot("01-cabelo")
	var screen := UIManager.current()
	screen.set("_tab", "rosto")
	screen.refresh()
	await _shot("02-rosto")
	screen.set("_tab", "corpo")
	screen.refresh()
	await _shot("03-corpo")
	var old_height := f.height_cm
	var old_look := f.look.duplicate(true)
	var old_reach := f.reach_cm
	var old_mass := f.natural_kg
	screen.call("_put", "height_cm", old_height + 5)
	screen.call("_put", "an_torso", 0.85)
	screen.call("_put", "an_shoulders", -0.65)
	screen.set("_tab", "roupa")
	screen.call("_put", "outfit", 5)
	screen.call("_put", "kit_color", 4)
	await _shot("04-roupa")
	screen.call("_save")
	GameManager.flush()
	var restored := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	assert(restored.height_cm == old_height + 5 and int(restored.look.outfit) == 5)
	# Confere o arquivo que o editor realmente gravou, além do roundtrip em memória.
	var save := FileAccess.open(GameManager.SAVE_PATH, FileAccess.READ)
	save.get_line()
	var disk := GameWorld.from_dict(JSON.parse_string(save.get_buffer(save.get_length()-save.get_position()).get_string_from_utf8()))
	save.close()
	var disk_f: Fighter = disk.fighters[f.id]
	assert(disk_f.height_cm == old_height+5 and int(disk_f.look.outfit)==5)
	screen.call("_restore")
	assert(f.height_cm == old_height and not f.look.has("an_torso"))
	await _shot("05-original")
	screen.call("_save")
	GameManager.flush()
	assert(f.look==old_look and f.reach_cm==old_reach and is_equal_approx(f.natural_kg,old_mass))
	save = FileAccess.open(GameManager.SAVE_PATH,FileAccess.READ)
	save.get_line()
	disk = GameWorld.from_dict(JSON.parse_string(save.get_buffer(save.get_length()-save.get_position()).get_string_from_utf8()))
	save.close()
	disk_f = disk.fighters[f.id]
	# O save conserva a precisão contratada de Fighter.to_dict (look a 0,001).
	restored = Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	assert(disk_f.height_cm==old_height and disk_f.look==restored.look)
	print("EDITOR salvar/restaurar e arquivo em disco OK; dados=",OS.get_user_data_dir())
	# A pré-carga de telas precisa ser recolhida antes de liberar a cena. Encerrar
	# com solicitações pendentes deixava 38 scripts órfãos no ResourceLoader.
	UIManager.goto("menu")
	for screen_name: String in UIManager.SCREENS:
		if UIManager._script_cache.has(screen_name):
			continue
		var path: String = UIManager.SCREENS[screen_name]
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path)
	while Portraits.pending()>0 or PortraitView.async_pending>0 or BodyView.pending>0:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	UIManager.stacks.clear()
	UIManager.stack.clear()
	UIManager.main = null
	GameManager.close_career()
	# Libera também os mundos auxiliares antes do encerramento do SceneTree.
	disk_f = null
	disk = null
	restored = null
	f = null
	w = null
	screen = null
	main = null
	await get_tree().process_frame
	get_tree().quit.call_deferred()
