extends "res://tools/career_diary_runner.gd"

func _snap(label: String) -> void:
	await _frames(6)
	_fit(label)
	if DisplayServer.get_name() != "headless":
		for i in 90:
			if Portraits.pending() == 0:
				break
			await _frames(1)
		await _frames(3)
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png")) == OK, label)


func _ready() -> void:
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	AppSettings.world_real = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(4)
	await UIManager.screens_ready()
	UIManager.push("academias", {"editor":true, "q":"nerds"})
	var deadline := Time.get_ticks_msec() + 180000
	while not WorldEditorBase.ready() and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.1).timeout
	if not _check(WorldEditorBase.ready(), "Preparo do elenco em segundo plano"):
		get_tree().quit(1)
		return
	await _snap("academias")
	var page := UIManager.current()
	if not _check(page.get("_first") == "Fighting Nerds", "Busca de equipe"):
		get_tree().quit(1)
		return
	page.call("_open", "Fighting Nerds")
	await _frames(8)
	page = UIManager.current()
	var club: Dictionary = page.get("_clubs")["Fighting Nerds"]
	var names := []
	for f: Fighter in club.active:
		names.append(f.display_name())
	_check("Carlos Prates" in names and "Caio Borralho" in names, "Atletas da equipe")
	print("Equipe ", names, "  passagens ", club.past.size())
	await _snap("fighting-nerds")
	var fighter := club.active[0] as Fighter
	page.call("_athlete", WorldEditorBase.world(), fighter)
	await _frames(10)
	_check(UIManager.current().screen_name == "world_editor" and UIManager.current().params.has("person"),"Abre a ficha do editor")
	await _snap("atleta")
	UIManager.back()
	await _frames(4)
	_check(UIManager.current().screen_name == "academias","Retorna à equipe")
	if await _tap("Passagens"):
		await _snap("passagens")
	print("Academias ", checks, " verificações, ", fails, " falhas")
	get_tree().quit(1 if fails else 0)
