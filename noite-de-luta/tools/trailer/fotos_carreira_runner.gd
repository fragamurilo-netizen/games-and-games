extends "res://tools/trailer/luta_trailer_runner.gd"
## Uma foto por tela de uma carreira guardada, para escolher o que entra no vídeo.
## --save=ARQUIVO --telas=hub,titles,rankings,fighter:123 --lang=en


func _photo(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	var g := 0
	while Portraits.pending() > 0 and g < 900:
		await get_tree().process_frame
		g += 1
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.92)
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


func open_save(path: String) -> void:
	GameManager.close_career()
	var err := GameManager.import_from(path)
	if err != "":
		print("ERRO save: ", err)
	GameManager.load_save()
	GameManager.world.tut = {"on": false, "skipped": true, "tips_on": false}
	GameManager.world.pops.clear()


func open_screen(item: String) -> void:
	var key := item.get_slice(":", 0)
	var p := {}
	if ":" in item:
		p = {"id": int(item.get_slice(":", 1))}
	UIManager.goto("hub")
	if key != "hub":
		UIManager.push(key, p)


func boot() -> void:
	AppSettings.world_real = false
	AppSettings.lang = _arg("lang", "pt")
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 8:
		await get_tree().process_frame
	await UIManager.screens_ready()
	I18n.apply(_arg("lang", "pt"))
	UILayout.force_tablet = _has("tablet")


func _ready() -> void:
	await boot()
	open_save(_arg("save", ""))
	for item: String in _arg("telas", "hub").split(","):
		open_screen(item)
		await _photo(item.replace(":", "_"))
		var sc: ScrollContainer = UIManager.current().scroll()
		if sc != null and _has("rola"):
			sc.scroll_vertical = 760
			await _photo(item.replace(":", "_") + "_b")
	GameManager.close_career()
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
