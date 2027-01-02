extends Node
var out_dir := "build/editor-2.2"
func _ready() -> void:
	call_deferred("_run")
func _shot(name: String) -> void:
	if "--corpo" in OS.get_cmdline_user_args() and name not in ["03-corpo", "03d-tatuagens", "03e-tinta", "03b-guarda"]:
		return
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
	UIManager.push("wardrobe", {"id": f.id, "tab": "cabelo"})
	await _shot("01-cabelo")
	var screen := UIManager.current()
	screen.set("_tab", "rosto")
	screen.refresh()
	await _shot("02-rosto")
	var old_height := f.height_cm
	var old_look := f.look.duplicate(true)
	var old_reach := f.reach_cm
	var old_mass := f.natural_kg
	screen.call("_set_view", "frente")
	var pose := {"portrait_turn": -0.9, "portrait_roll": 0.45, "portrait_pitch": 0.65}
	for key: String in pose:
		screen.call("_put", key, pose[key])
		assert(is_equal_approx(screen.get("_feat")[key], pose[key]))
	await _shot("02a-pose")
	screen.set("_face_area", "olhos")
	screen.call("_put", "an_brow", 0.55)
	await _shot("02b-olhos")
	screen.set("_face_area", "marcas")
	screen.call("_put", "marks", 2)
	screen.call("_put", "cauliflower", 0.82)
	screen.call("_put", "freckle", 1)
	screen.call("_set_view", "perfil")
	await _shot("02c-perfil")
	screen.set("_face_area", "centro")
	screen.call("_put", "deviation", -0.6)
	assert(is_equal_approx(float(screen.get("_feat").nose_dx), -0.0576))
	screen.set("_tab", "corpo")
	screen.call("_set_view", "todos")
	screen.refresh()
	await _shot("03-corpo")
	screen.call("_set_view", "corpo")
	for label: String in ["Leve", "Atlético", "Compacto", "Forte"]:
		screen.call("_apply_frame", label)
		await _shot("porte-" + label)
		screen.call("_undo_last")
	screen.call("_apply_frame", "Forte")
	assert(f.look.an_upper == 0.8 and f.natural_kg == old_mass)
	screen.call("_undo_last")
	assert(not f.look.has("an_upper") and f.look.marks == 2)
	screen.call("_apply_frame", "Atlético")
	screen.set("_body_area", "membros")
	screen.call("_set_view", "guarda")
	screen.refresh()
	await _shot("03b-guarda")
	screen.set("_body_area", "tinta")
	screen.call("_set_view", "todos")
	screen.call("_ink_set", 0)
	assert(RigInk.for_face(screen.get("_feat")).is_empty())
	screen.call("_set_ink_zone", "delt")
	screen.call("_ink_edit", "m", "scales")
	screen.call("_ink_edit", "tone", 5)
	screen.call("_ink_edit", "size", 1)
	assert(f.look.ink.delt_l.tone == 5)
	screen.call("_undo_last")
	assert(f.look.ink.delt_l.size == 2)
	screen.call("_set_ink_zone", "forearm")
	screen.call("_ink_edit", "m", "koi")
	screen.set("_ink_side", -1.0)
	screen.call("_set_ink_zone", "calf")
	screen.call("_ink_edit", "m", "fern")
	assert(RigInk.for_face(screen.get("_feat")).size() == 3)
	await _shot("03d-tatuagens")
	screen.call("_ink_edit", "m", "none")
	assert(RigInk.for_face(screen.get("_feat")).size() == 2)
	screen.call("_undo_last")
	screen.call("_set_ink_zone", "delt")
	screen.call("_set_view", "corpo")
	screen.scroll().scroll_vertical = 490
	await _shot("03e-tinta")
	screen.set("_body_area", "medidas")
	screen.call("_set_view", "corpo")
	screen.refresh()
	await _shot("03c-medidas")
	screen.call("_set_view", "todos")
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
	assert(restored.look.marks == 2 and is_equal_approx(restored.look.an_upper, 0.27))
	# Confere o arquivo que o editor realmente gravou, além do roundtrip em memória.
	var disk := GameWorld.from_dict(GameManager.read_file(GameManager.SAVE_PATH)["data"])
	var disk_f: Fighter = disk.fighters[f.id]
	assert(disk_f.height_cm == old_height+5 and int(disk_f.look.outfit)==5)
	assert(InkStudio.clean(disk_f.look.ink) == InkStudio.clean(f.look.ink))
	screen.call("_restore")
	assert(f.height_cm == old_height and not f.look.has("an_torso"))
	await _shot("05-original")
	screen.call("_save")
	GameManager.flush()
	assert(f.look==old_look and f.reach_cm==old_reach and is_equal_approx(f.natural_kg,old_mass))
	disk = GameWorld.from_dict(GameManager.read_file(GameManager.SAVE_PATH)["data"])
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
