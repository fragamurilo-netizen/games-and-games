extends Node


const Editor = preload("res://scripts/reality/ui/editor.gd")
const Pad = preload("res://scripts/reality/ui/morph_pad.gd")
const Atelier = preload("res://scripts/reality/view/atelier.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
var checks := 0
var errors := 0
var folder := ""
var ed: Editor


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _settle() -> void:
	var deadline := Time.get_ticks_msec() + 45000
	while (ed._dirty >= 0 or ed._av._job != null or not ed._av.ready_body()) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(ed._av._job == null and ed._av.ready_body(), "Prazo de montagem do avatar")


func _snap(id: String) -> void:
	if folder == "": return
	await _settle()
	for i in 3: await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_jpg(folder.path_join(id + ".jpg"), 0.96) == OK, "Foto " + id)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): folder = a.trim_prefix("--out=")
	if folder != "": DirAccess.make_dir_recursive_absolute(folder)
	var gen := Cast.new()
	gen.rng = RandomNumberGenerator.new()
	gen.rng.seed = 583
	var card := Cast.card(gen._person("f", "anonimos", 1))
	ed = Editor.new()
	ed.open(card)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	await _settle()
	ed.show_tab("molde")
	var base := ed._coords(ed.looks, ed._axes())
	for child in ed._panel.get_children():
		if child is Pad:
			child.move(Vector2(0.32, -0.25))
			break
	check(ed._coords(ed.looks, ed._axes()).is_equal_approx(Vector2(0.32, -0.25)), "Arraste em dois eixos")
	ed.undo()
	check(ed._coords(ed.looks, ed._axes()).is_equal_approx(base), "Desfazer mesmo durante um arraste")
	ed.redo()
	check(ed._coords(ed.looks, ed._axes()).is_equal_approx(Vector2(0.32, -0.25)), "Refazer os dois genes")
	ed._compare(true)
	await _settle()
	check(ed._coords(ed._av.looks, ed._axes()) == base, "Comparar referência sem substituir ficha")
	ed._compare(false)
	await _settle()
	check(ed._av.looks.rosto == ed.looks.rosto, "Voltar à edição")
	for id: String in ed._pairs:
		ed._zone = id
		ed.show_tab("molde")
		check(ed._coords(ed.looks, ed._axes()).is_finite(), "Traços de " + id)
	ed._zone = "Crânio"
	ed.show_tab("molde")
	ed._focus = 1.0
	await _snap("Modelar")
	ed.show_tab("roupa")
	ed._focus = 0.0
	ed._apply_line("Orla")
	await _snap("Colecao")
	ed._reference_set()
	ed._current().titulo = "Ensaio na varanda"
	ed._current().atelie.volume = 0.91
	ed.touch()
	check(ed._reference.armario.casual[0].atelie.volume != 0.91, "Referência não muda durante a edição")
	var result: Dictionary = HM.dec(JSON.parse_string(JSON.stringify(HM._enc(ed.result()))))
	check(is_equal_approx(result.looks.armario.casual[0].atelie.volume, 0.91), "Recarregar medidas do figurino")
	check(result.looks.armario.casual[0].titulo == "Ensaio na varanda", "Nome do conjunto no armário")
	var old: Dictionary = result.looks.duplicate(true)
	old.erase("armario")
	old.erase("colecao")
	check(not Wardrobe.outfit(old, 42, "casual").has("atelie"), "Ficha antiga preserva estilo")
	check(not Wardrobe.outfit(result.looks, 42, "prova:2").has("atelie"), "Uniforme da prova não herda cortes")
	var extra := "--filme=1" in OS.get_cmdline_user_args()
	ed._pose = "andar"
	await _settle()
	if ed._av.anim != null:
		check((ed._av.anim.j.get("pano:cima", {}) as Dictionary).has("medida"), "Largura medida no corpo vestido")
		var motion := ed._av.anim
		var previous := Vector3.ZERO
		for i in 48:
			ed._av.tick({"warp": true, "pose": "andar", "passarela": 1.48, "provador": true}, 1.0 / 30.0, 1.0 / 30.0)
			var palm: Vector3 = motion.palm_at(motion._cur_rot, motion._cur_root, 1).origin
			check(palm.is_finite() and (i == 0 or previous.distance_to(palm) < 0.16), "Continuidade do braço no quadro %d" % i)
			previous = palm
	ed._pose = ""
	for key: String in Atelier.catalog().linhas:
		var item := Atelier.collection(key)
		result.looks.armario.casual.append(item)
		var index: int = result.looks.armario.casual.size() - 1
		var p := Wardrobe.outfit(result.looks, 42, "casual:%d" % index)
		check(p.atelie == item.atelie and p.blusa == item.blusa, "Coleção " + key)
		if folder != "" and key in ["Neon", "Pitanga", "Garoa", "Duna"]:
			ed._apply_line(key)
			ed._keep_scroll.call_deferred(645)
			if key == "Garoa":
				ed._pick_pose("andar")
				ed._poses_menu.select(Editor.POSES.keys().find("andar"))
			await _snap(key)
		if folder == "":
			if Body.available():
				for sex: String in ["f", "m"]:
					p.sexo = sex
					_verify_model(p, key)
			else: check(false, "MakeHuman indisponível")
	if extra and folder != "":
		for item: Array in [["Orla", "corpo", "andar"], ["Pitanga", "busto", "ouvir"], ["Neon", "corpo", "andar"], ["Duna", "rosto", "conversar"]]:
			ed._apply_line(item[0])
			ed._frame_mode = item[1]
			ed._pick_pose(item[2])
			ed._poses_menu.select(Editor.POSES.keys().find(item[2]))
			ed._keep_scroll.call_deferred(0)
			await _settle()
			ed._focus = 1.0 if item[1] == "rosto" else 0.0
			for i in 12: await get_tree().process_frame
			for i in 72:
				ed._yaw = 0.12 + 0.53 * sin((i / 72.0 - 0.5) * PI)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(folder.path_join("%s-%03d.jpg" % [item[0], i]), 0.96)
	ed.queue_free()
	await get_tree().process_frame
	print("Ateliê e modelagem • ", checks, " verificações • ", errors, " erros")
	get_tree().quit(0 if errors == 0 else 1)


func _verify_model(p: Dictionary, key: String) -> void:
	var valid := true
	var built := Body.build_arrays(p)
	for surface: Dictionary in built.surfaces:
		if not str(surface.get("card", "")).begins_with("pano:"): continue
		for pt: Vector3 in surface.arrays[Mesh.ARRAY_VERTEX]:
			if not pt.is_finite() or pt.length() > 3.0: valid = false
	# o recorte da linha tem de chegar ao desenho da peça vestida, a menos que ela seja de elastano (sem costura desenhada)
	for part: Array in [["pano:cima", int(p.atelie.pala)], ["pano:baixo", int(p.atelie.lateral)]]:
		if part[1] > 0 and (built.j as Dictionary).has(part[0]):
			valid = valid and int(built.j[part[0]].tipo) & int(Atelier.PANELS[part[1]]) != 0
	check(valid, "Recortes " + key + " " + p.sexo)
