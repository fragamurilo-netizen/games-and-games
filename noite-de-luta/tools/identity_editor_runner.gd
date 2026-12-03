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
	screen.call("_put", "height_cm", old_height + 5)
	screen.call("_put", "an_torso", 0.85)
	screen.call("_put", "an_shoulders", -0.65)
	screen.set("_tab", "roupa")
	screen.call("_put", "outfit", 5)
	screen.call("_put", "kit_color", 4)
	await _shot("04-roupa")
	screen.call("_save")
	var restored := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	assert(restored.height_cm == old_height + 5 and int(restored.look.outfit) == 5)
	screen.call("_restore")
	assert(f.height_cm == old_height and not f.look.has("an_torso"))
	await _shot("05-original")
	print("EDITOR salvar/restaurar OK")
	get_tree().quit()
