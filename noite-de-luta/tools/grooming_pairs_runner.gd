extends Node
## Compara o mesmo atleta no retrato desenhado, na pesagem e de perfil.
## godot --script res://tools/design_shots.gd -- --runner=grooming_pairs_runner --out=/tmp/perfis
const SAMPLES := [
	["M61", "BRA", 4, 2, "boxe"], ["M84", "NGA", 121, 3, "muay_thai"], ["M120", "USA", 1, 24, "wrestling"],
	["F52", "JPN", 354, 0, "karate"], ["F57", "BRA", 335, 0, "boxe"], ["F66", "USA", 356, 0, "muay_thai"]
]
const STEP := Vector2(754, 526)
var out_dir := ""
var _errors := 0

func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		push_error(message)

func _label(parent: Node, at: Vector2, text: String, px: int, color: Color) -> void:
	var label := Label.new()
	label.position = at
	label.text = text
	label.add_theme_font_size_override(&"font_size", px)
	label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)

func _ready() -> void:
	AppSettings.no_rigs = false
	AppSettings.reduce_motion = true
	var w := GameWorld.new()
	w.rng.seed = 143
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(STEP * Vector2(3,2))
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var portraits := []
	for i in SAMPLES.size():
		var data: Array = SAMPLES[i]
		var panel := ColorRect.new()
		panel.color = Color("181c22") if i % 2 == 0 else Color("101318")
		panel.size = STEP
		panel.position = STEP * Vector2(i%3, i/3)
		viewport.add_child(panel)
		var f := FighterGenerator.make(w, data[0], 81.0, 24 + i * 2, false, data[1])
		f.look.hs = data[2]
		f.look.bd = data[3]
		f.base = data[4]
		var spec := Portraits.spec_of(w, f, "2d")
		_check(not spec.has("procedural") and not spec.has("photo"), "Preferência 2D")
		var portrait := Portrait.new().setup(spec, 278)
		portrait.position = Vector2(26, 103)
		portrait.size = Vector2(278,278)
		panel.add_child(portrait)
		portraits.append(portrait)
		var weight := BodyView.new()
		weight.set_fighter(w, f)
		weight.ref_cm = f.height_cm + 5
		weight.position = Vector2(312, 43)
		weight.size = Vector2(188,453)
		panel.add_child(weight)
		var stage := FighterStage.profile(w, f)
		stage.position = Vector2(510, 43)
		stage.size = Vector2(236,453)
		stage.entry = false
		panel.add_child(stage)
		var rig: Rig2D = stage.rigs[0]
		_check(int(rig.face.style) == int(spec.look.hs), "Corte divergente")
		_check(int(rig.face.beard) == int(spec.look.bd), "Barba divergente")
		_check(bool(rig.fem) == f.is_female() and bool(spec.look.fem) == f.is_female(), "Modelo divergente")
		_label(panel, Vector2(28,48), "%s  /  %s" % [data[0], Styles.short(f.base).to_upper()], 19, Color("E6C281"))
		_label(panel, Vector2(28,396), FaceGen.HAIR_STYLES[f.look.hs], 17, Color("E4E8ED"))
		if not f.is_female():
			_label(panel, Vector2(28,422), FaceGen.BEARDS[f.look.bd], 16, Color("9BA8B8"))
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec()-start < 120000:
		await get_tree().process_frame
	_check(not Portraits.pending(), "Fila pendente")
	await get_tree().create_timer(0.3).timeout
	for p: Portrait in portraits:
		_check(p._tex != null and not p._tex.has_meta(&"photograph"), "Retrato 2D ausente")
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	_check(image.save_png(out_dir.path_join("perfis.png")) == OK, "Arquivo da galeria")
	print("Seis atletas em retrato, pesagem e guarda, %d falhas" % _errors)
	get_tree().quit(0 if _errors == 0 else 1)
