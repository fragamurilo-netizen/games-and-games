extends "res://tools/career_diary_runner.gd"

func _snap(label: String) -> void:
	await _frames(6)
	_fit(label)
	if DisplayServer.get_name() != "headless":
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
	for i in 5600:
		if WorldEditorBase.ready():
			break
		await _frames(1)
	await _snap("academias")
	var page := UIManager.current()
	_check(page.get("_first") == "Fighting Nerds", "Busca de equipe")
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
