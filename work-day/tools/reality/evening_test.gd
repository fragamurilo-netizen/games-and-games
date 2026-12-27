extends "res://tools/reality/summer_test.gd"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
	if folder != "": DirAccess.make_dir_recursive_absolute(folder)
	var gen := Cast.new()
	gen.rng = RandomNumberGenerator.new()
	gen.rng.seed = 583
	var card := Cast.card(gen._person("f", "anonimos", 1))
	var heights := Vector2(3, 0)
	var weights := Vector2(300, 0)
	for i in 300:
		var p := Wardrobe.random_looks("m" if i % 2 else "f", 22 + i % 42, gen.rng)
		var mass := Anatomy.kg(p)
		heights = Vector2(minf(p.altura, heights.x), maxf(p.altura, heights.y))
		weights = Vector2(minf(mass, weights.x), maxf(mass, weights.y))
	check(heights.y - heights.x > 0.34 and weights.y - weights.x > 53.0, "variação de porte")
	print("300 pessoas. Alturas em m ", heights, " e pesos estimados em kg ", weights)
	ed = Editor.new()
	ed.open(card)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	ed.show_tab("corpo")
	var sliders := {}
	for row: Node in ed._panel.get_children():
		if row.has_node("s") and row.get_child(0) is Label:
			sliders[row.get_child(0).text] = row.get_node("s")
	for field: String in ["Altura", "Peso estimado", "Músculo"]:
		check(sliders.has(field), field)
	if errors > 0:
		get_tree().quit(1)
		return
	sliders.Altura.value = 1.78
	sliders["Músculo"].value = 0.48
	sliders["Peso estimado"].value = 85.0
	check(absf(Anatomy.kg(ed.looks) - 85.0) < 0.11 and is_equal_approx(ed.looks.altura, 1.78), "ajuste de altura e peso")
	ed.looks.cabelo = "shag_cacheado"
	ed.looks.cabeca = ""
	ed._frame_mode = "corpo"
	ed._light("sol")
	ed.touch()
	await _settle()
	await _snap("Medidas")
	for outfit: Array in [["pijama", "Luar 03 / Lua nova / Puro", "Luar"], ["festa", "Lumea / Cenário / Trilha", "Festa"]]:
		ed._wear(outfit[0])
		ed._fashion_brand = outfit[1].get_slice(" / ", 0)
		ed._fashion_base = outfit[1].get_slice(" / ", 1)
		ed._apply_line(outfit[1])
		await _settle()
		check(ed._av.outfit_id == outfit[0], "ocasião " + outfit[0])
		await _snap(outfit[2])
	ed._pick_pose("balanco")
	ed._poses_menu.select(Editor.POSES.keys().find("balanco"))
	ed._yaw = -0.22
	for i in 9: await get_tree().process_frame
	check(ed._av.anim.dance_style == "balanco", "dança selecionada")
	if folder != "" and "--filme=1" in OS.get_cmdline_user_args():
		for i in 96:
			await RenderingServer.frame_post_draw
			var frame := get_viewport().get_texture().get_image()
			check(frame.save_jpg(folder.path_join("danca-%03d.jpg" % i), 0.96) == OK, "quadro")
	ed.queue_free()
	await get_tree().process_frame
	print("Medidas e noite • ", checks, " verificações • ", errors, " erros")
	get_tree().quit(0 if errors == 0 else 1)
