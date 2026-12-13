extends SceneTree
## godot --path . --resolution 1800x900 --script res://tools/physique_sheet.gd -- --out=/tmp/porte.png [--fem] [--page=1]
## O mesmo atleta em três modelos, cada um com desenhos de estúdio. Todas as figuras usam a ficha.

class Guard extends Control:
	var rig: Rig2D
	func _draw() -> void:
		var unit := size.y / (8.16 * rig.height_k)
		var j := rig.joints(0.0, 0.0, unit)
		var left := INF
		var right := -INF
		for p: Variant in j.values():
			if p is Vector2:
				left = minf(left, p.x)
				right = maxf(right, p.x)
		var fit := minf(1.0, size.x / (right - left + unit * 0.9))
		rig.draw(self, size.x * 0.5 - 0.5 * (left + right) * fit, size.y - 8.0, unit * fit)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := "/tmp/porte.png"
	var page := 0
	var fem := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg.begins_with("--page="):
			page = clampi(int(arg.substr(7)), 0, 3 + VisualIdentity.BUILD_NAMES.size() / 3)
		elif arg == "--fem":
			fem = true
	var editor := load("res://scripts/ui/screens/look_screen.gd") as GDScript
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = (8 if page % 2 == 0 else 5) if not fem else (14 if page == 3 else 6)
	var f := FighterGenerator.make(w, "F57" if fem else "M77", 70.0, 0, false, "BRA")
	f.look.tt = 0
	f.look.outfit = 0
	f.look.kit_cut = 1
	if not fem and page == 2:
		f.look.chest_hair = 0.89
	var neutral := f.look.duplicate(true)
	var pieces := [
		{"delt_l":"wolf", "forearm_l":"fern", "calf_l":"scales", "neck_r":"star", "clav_l":"roman"},
		{"delt_l":"waves", "forearm_l":"koi", "thigh_l":"lotus", "neck_l":"rose", "flank_r":"palm", "chest":"eagle"},
		{"delt_l":"peony", "delt_r":"meander", "forearm_r":"compass", "calf_r":"snake", "thigh_l":"moth", "sternum":"sun", "neck_l":"leaves"}]
	var labels := ["Longilíneo","Tronco em V","Robusto", "Leve","Atlético","Compacto", "Definido","Forte","Peso-pesado", "Pernas fortes","Braços fortes","Tronco largo"]
	labels.append_array(VisualIdentity.BUILD_NAMES)
	var col := root.get_visible_rect().size.x / 3.0
	var h := root.get_visible_rect().size.y
	for i in 3:
		var frame: String = labels[i + page * 3]
		f.look = neutral.duplicate(true)
		var values: Dictionary = editor.frame_values(frame)
		for axis: String in values:
			f.look["an_" + axis] = values[axis]
		var ink := {}
		for key: String in pieces[i]:
			ink[key] = {"m":pieces[i][key]}
		f.look.ink = InkStudio.clean(ink)
		var bg := ColorRect.new()
		bg.position = Vector2(i * col, 0)
		bg.color = Color("#191C22") if i != 1 else Color("#24272E")
		bg.size = Vector2(col, h)
		root.add_child(bg)
		var text := Label.new()
		text.text = I18n.t(frame).to_upper()
		text.position = Vector2(22, 14)
		text.add_theme_color_override("font_color", Color.WHITE)
		text.add_theme_font_size_override("font_size", 27)
		text.add_theme_font_override("font", BrandLogo.font(850, 72))
		bg.add_child(text)
		var line := ColorRect.new()
		line.position = Vector2(22, 61)
		line.size = Vector2(72, 6)
		line.color = Color("#E41C28")
		bg.add_child(line)
		var portrait := PortraitView.new()
		portrait.position = Vector2(col - 278, 22)
		portrait.size = Vector2(252, 252)
		portrait.cutout = true
		portrait.set_face(f.face_seed, f.eth, w.age_of(f), f.look)
		bg.add_child(portrait)
		var body := BodyView.new()
		body.live = false
		body.position = Vector2(-0.025 * col, 278)
		body.size = Vector2(col * 0.49, h - 295)
		body.ref_cm = f.height_cm + 4
		body.set_fighter(w, f)
		bg.add_child(body)
		var pose := Guard.new()
		pose.rig = Rig2D.from_fighter(w, f, 1.0)
		pose.rig.pose = pose.rig.stance()
		pose.rig.pose.torso = 8.0
		pose.position = Vector2(col * 0.43, 277)
		pose.size = Vector2(col * 0.55, h - 295)
		bg.add_child(pose)
	for t in 4:
		await process_frame
	var error := root.get_texture().get_image().save_png(out)
	print("Folha de corpos ", out, " ", error_string(error))
	quit(error)
