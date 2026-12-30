extends "res://tools/studio_portrait_runner.gd"
## Exercita a mesma fila, os cortes e a câmera usados na imprensa.
## godot --script res://tools/design_shots.gd -- --runner=portrait_editorial_runner --out=/tmp/imprensa

const PX := 368
const GAP := 10
const TOP := 58
const FIXTURES := [1, 9, 7, 2]
const LABELS := ["Ficha", "Encarada", "Coletiva", "Capa"]
const TITLE := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i((PX + GAP) * LABELS.size() + GAP, (PX + GAP) * FIXTURES.size() + TOP)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("10141d")
	bg.size = vp.size
	vp.add_child(bg)
	for col in LABELS.size():
		var label := Label.new()
		label.text = LABELS[col].to_upper()
		label.add_theme_font_override(&"font", TITLE)
		label.add_theme_font_size_override(&"font_size", 28)
		label.add_theme_color_override(&"font_color", Color("ff755b") if col else Color("f4f5f7"))
		label.position = Vector2(GAP + (PX + GAP) * col, 0)
		label.size = Vector2(PX, TOP)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vp.add_child(label)
	var views: Array[Portrait] = []
	for row in FIXTURES.size():
		var f := _fixture(FIXTURES[row], row % 2 != 0)
		var before := f.look.duplicate(true)
		var spec := Portraits.spec_of(null, f, "realista")
		_verify(spec)
		for col in LABELS.size():
			var shot := spec.duplicate()
			shot.press_side = 0 if col == 0 else (1 if row % 2 == 0 else -1)
			if col == 2:
				shot.press_side = -shot.press_side
			elif col == 3:
				shot.press_side = 0 if row % 2 == 0 else -shot.press_side
			if col != 0:
				shot.press_mood = col % 3
			var mat := ColorRect.new()
			mat.color = Color("333e4a")
			mat.position = Vector2(GAP + (PX + GAP) * col, TOP + (PX + GAP) * row)
			mat.size = Vector2.ONE * PX
			vp.add_child(mat)
			var view := Portrait.new().setup(shot, PX)
			view.cutout = true
			view.size = mat.size
			mat.add_child(view)
			views.append(view)
			_check(view._key == Portraits.key_of(shot, Portraits.bucket_for(PX)), "Câmera pedida")
		_check(f.look == before, "Visual salvo permaneceu intacto")
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 90000:
		await get_tree().process_frame
	_check(Portraits.pending() == 0, "Fila drenada")
	for view in views:
		_check(view._tex != null, "Textura entregue")
	await get_tree().create_timer(0.32).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var frame := vp.get_texture().get_image()
	for row in FIXTURES.size():
		var prints := {}
		for col in LABELS.size():
			var xy := Vector2i(GAP + (PX + GAP) * col, TOP + (PX + GAP) * row)
			var face := frame.get_region(Rect2i(xy + Vector2i(85, 88), Vector2i(198, 160)))
			prints[hash(face.get_data())] = true
		_check(prints.size() == LABELS.size(), "O rosto mudou de expressão na tela")
	_check(frame.save_png(out_dir.path_join("expressoes.png")) == OK, "Prancha")
	print("Tomadas de imprensa %d, falhas %d" % [views.size(), failures])
	get_tree().quit(int(failures > 0))


func _verify(spec: Dictionary) -> void:
	var front := spec.duplicate()
	front.press_side = 0
	_check(Portraits.key_of(spec, 2) == Portraits.key_of(front, 2), "Reuso da textura frontal")
	var original := Studio.recipe(spec)
	var neutral := Studio.mesh_of(original)
	front.press_mood = 0
	_check(Portraits.key_of(front, 2) != Portraits.key_of(spec, 2), "Luz da capa frontal")
	for key in ["roster", "scan", "photo"]:
		var locked := spec.duplicate()
		locked[key] = true if key == "roster" else "teste"
		var k := Portraits.key_of(locked, 2)
		locked.press_mood = 2
		_check(Portraits.key_of(locked, 2) == k and Studio.editorial_mood(locked) == 0, "Expressão bloqueada para " + key)
	for mood in [1, 2]:
		var shot := spec.duplicate()
		shot.press_mood = mood
		var params := Studio.recipe(shot)
		var mesh := Studio.mesh_of(params)
		_check(Portraits.key_of(spec, 2) != Portraits.key_of(shot, 2), "Expressão no cache")
		_check(Portraits.key_v(spec, 2, 109) == Portraits.key_v(shot, 2, 109), "Cache antigo")
		for key in ["parts", "cap", "whiskers", "body", "iris", "pigment", "ink", "pose"]:
			_check(params[key] == original[key], "Atributo estável " + key)
		if mood == 1:
			_check(mesh[107].y > neutral[107].y and mesh[336].y > neutral[336].y, "Contração das arcadas")
		else:
			_check(mesh[61].y < neutral[61].y and mesh[291].y < neutral[291].y, "Elevação dos cantos da boca")
	_check(Studio.mesh_of(Studio.recipe(spec)) == neutral, "Retorno à ficha")
