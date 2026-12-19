extends SceneTree
## A mesma pessoa nas duas vistas do cartão Físico em quatro perfis fictícios.
## godot --resolution 1600x942 --script res://tools/physical_sheet.gd -- --out=/tmp/fisico.png
## --one usa o espaço inteiro para um atleta. --index= escolhe a coluna.

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var out := "/tmp/fisico.png"
	var one := false
	var index := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg == "--one":
			one = true
		elif arg.begins_with("--index="):
			index = int(arg.substr(8))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	OS.low_processor_usage_mode = false
	AppSettings.reduce_motion = true
	AppSettings.no_rigs = false
	var bg := ColorRect.new()
	bg.color = Color("#18181B")
	bg.size = root.size
	root.add_child(bg)
	var w := GameWorld.new()
	w.rng.seed = 143
	for i in 4:
		var f := FighterGenerator.make(w, ["M77","M120","M61","F61"][i], 82, 29, false, ["BRA","NGA","JPN","BRA"][i])
		f.look.hs = [4, 121, 0, 13][i]
		f.look.bd = [2, 3, 0, 0][i]
		f.look.tt = [0, 2, 1, 0][i]
		f.base = ["boxe","wrestling","muay_thai","karate"][i]
		if one and i != index:
			continue
		var col := 0 if one else i % 2
		var row := 0 if one else i / 2
		var panel := Vector2(root.size) * (1.0 if one else 0.5)
		var origin := Vector2(col, row) * panel
		var h := panel.y * 0.9
		var v := BodyView.new()
		v.set_fighter(w, f)
		v.ref_cm = f.height_cm + 4
		v.shorts = Color("#101115")
		v.trim = Color("#D4AC53")
		v.kit_stripe = true
		v.kit_title = true
		v.position = origin + Vector2(panel.x * 0.05, panel.y * 0.09)
		v.size = Vector2(panel.x * 0.39, h)
		root.add_child(v)
		var stage: Variant = load("res://scripts/ui/components/fighter_stage.gd").profile(w, f)
		stage.entry = false
		stage.rigs[0].corner = v.trim
		stage.rigs[0].shorts = v.shorts
		stage.rigs[0].trim = v.trim
		stage.rigs[0].kit_stripe = true
		stage.rigs[0].kit_title = true
		stage.position = origin + Vector2(panel.x * 0.44, panel.y * 0.09)
		stage.size = Vector2(panel.x * 0.54, h)
		root.add_child(stage)
		for side in 2:
			var label := Label.new()
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.text = I18n.t("PESAGEM") if side == 0 else I18n.t("GUARDA")
			label.add_theme_font_size_override(&"font_size", maxi(12, int(panel.y * 0.035)))
			label.add_theme_color_override(&"font_color", Color("#BCBCBF"))
			label.position = origin + Vector2(panel.x * (0.05 if side == 0 else 0.44), panel.y * 0.018)
			label.size = Vector2(panel.x * (0.39 if side == 0 else 0.54), panel.y * 0.05)
			root.add_child(label)
	for i in 4:
		await process_frame
	var err := root.get_texture().get_image().save_png(out)
	print("Físico ", out, " ", err)
	quit(err)
