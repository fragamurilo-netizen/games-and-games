extends Node
## Compara o mesmo grupo do teste athlete_identity_sheet em duas versões.
## Rode em cada revisão com godot --script res://tools/design_shots.gd --
## --runner=portrait_light_runner --out=PASTA. Na segunda, passe ainda
## --antes=PASTA_ANTERIOR/retratos.png para gravar a prancha dupla.

const Samples := preload("res://tools/athlete_identity_sheet.gd")
const PICKS := [2, 8, 15, 10]
const PX := 412
const MARGIN := 20
const GAP := 12
const BAR := 62
const ROW := Vector2i(MARGIN * 2 + PX * 4 + GAP * 3, BAR + PX + MARGIN)
const FontTitle := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const FontName := preload("res://assets/fonts/Barlow-SemiBold.ttf")
var out_dir := ""


func _label(vp: SubViewport, text: String, x: int, w: int, color: Color, title := false) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", FontTitle if title else FontName)
	label.add_theme_font_size_override(&"font_size", 27 if title else 20)
	label.add_theme_color_override(&"font_color", color)
	label.position = Vector2(x, 0)
	label.size = Vector2(w, BAR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if title else HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vp.add_child(label)


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = ROW
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("101217")
	bg.size = ROW
	vp.add_child(bg)
	var w := GameWorld.new()
	w.rng.seed = 816257
	var list: Array[Fighter] = []
	for i in 24:
		list.append(FighterGenerator.make(w, Samples.DIVISIONS[i % 12], 76.0, 21 + i * 7 % 17))
	var views: Array[Portrait] = []
	for k in PICKS.size():
		var f := list[PICKS[k] - 1]
		var spec := Portraits.spec_of(w, f, "realista")
		var view := Portrait.new().setup(spec, PX)
		var x := MARGIN + (PX + GAP) * k
		view.position = Vector2(x, BAR)
		view.size = Vector2.ONE * PX
		vp.add_child(view)
		views.append(view)
		_label(vp, f.display_name(), x, PX, Color("d9dee7"))
	var version := String(ProjectSettings.get_setting("application/config/version"))
	_label(vp, "CAGEPULSE   /   " + version, MARGIN, PX, Color("ff735a"), true)
	var start := Time.get_ticks_msec()
	while Portraits.pending() and Time.get_ticks_msec() - start < 60000:
		await get_tree().process_frame
	for view in views:
		if view._tex == null or view._tex.has_meta(&"photograph"):
			push_error("Retrato de estúdio ausente")
			get_tree().quit(1)
			return
	await get_tree().create_timer(0.32).timeout
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var err := img.save_png(out_dir.path_join("retratos.png"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--antes=") and err == OK:
			var old := Image.load_from_file(arg.trim_prefix("--antes="))
			if old == null or old.get_size() != ROW:
				push_error("Tamanho incorreto na prancha anterior")
				get_tree().quit(1)
				return
			old.convert(img.get_format())
			var sheet := Image.create(ROW.x, ROW.y * 2, false, img.get_format())
			sheet.blit_rect(old, Rect2i(Vector2i.ZERO, ROW), Vector2i.ZERO)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, ROW), Vector2i(0, ROW.y))
			err = sheet.save_png(out_dir.path_join("comparacao.png"))
	print("Quatro perfis em %s, retorno %d" % [version, err])
	get_tree().quit(int(err != OK))
