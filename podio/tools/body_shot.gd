extends Node
## Foto dos corpos dos atletas com uniformes diferentes.
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.6, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.78, 0.9)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 28, 0)
	key.light_energy = 1.9
	key.light_color = Color(1, 0.95, 0.87)
	key.shadow_enabled = true
	w.add_child(key)
	var g := func(s: String) -> Vector4i:
		var a := Vector4i(-1, -1, -1, 0)
		for i in mini(3, s.length()):
			var o := s.unicode_at(i)
			a[i] = o - 65 if o >= 65 else 26 + o - 48
		return a
	var ps: Array = [
		[{"sexo": "m", "idade": 24, "altura": 1.88, "musculo": 0.9, "gordura": 0.3, "etnia": {"african": 1.0}, "pele": "#5b3a28", "cabelo": "", "cabelo_cor": "#120c08", "barba": 0.6},
			{"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "top_pattern": 1, "top_col2": Color("#ffcf20"), "bot_leg": 0.32, "bot_col": Color("#0a8f3c"), "bib": 1.0, "number": g.call("214"), "code": g.call("JAM") + Vector4i(0, 0, 0, 1), "top_neck": Vector4(0.12, 0, 0.42, 0.72), "shoe_col": Color("#ffcf20")}],
		[{"sexo": "f", "idade": 23, "altura": 1.72, "musculo": 0.75, "gordura": 0.32, "pele": "#e2b08c", "cabelo": "rabo", "cabelo_cor": "#6b4020"},
			{"top_sleeve": -1.0, "top_hem": 0.55, "top_col": Color("#c0182c"), "top_neck": Vector4(0.14, 0, 0.42, 0.7), "bot_leg": 0.12, "bot_waist": 0.33, "bot_col": Color("#1a2a6c"), "sock": 0.15}],
		[{"sexo": "m", "idade": 27, "altura": 1.93, "musculo": 0.75, "gordura": 0.35, "pele": "#c98f64", "cabelo": "curto2", "folga_cima": 1.0, "folga_baixo": 1.0},
			{"top_sleeve": 0.38, "top_hem": -0.12, "top_col": Color("#ffd400"), "top_col2": Color("#0a8f3c"), "trim_col": Color("#0a8f3c"), "bot_leg": 0.42, "bot_waist": 0.3, "bot_col": Color("#1540a0"), "number": g.call("10") + Vector4i(0, 0, 0, 3), "text_col": Color("#0a7a34"), "sock": 0.8, "code": g.call("BRA") + Vector4i(0, 0, 0, 3)}],
		[{"sexo": "f", "idade": 21, "altura": 1.68, "musculo": 0.7, "gordura": 0.35, "pele": "#b87a50", "cabelo": "coque", "etnia": {"asian": 0.5, "caucasian": 0.5}, "tenis": false},
			{"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0f5fd0"), "top_col2": Color("#e8f4ff"), "top_pattern": 8, "top_neck": Vector4(0.2, 0, 0.42, 0.66), "bot_cut": 0.22, "bot_leg": 0.05, "bot_col": Color("#0f5fd0")}],
		[{"sexo": "m", "idade": 29, "altura": 1.8, "musculo": 1.0, "gordura": 0.7, "pele": "#eabf9c", "cabelo": "topete", "cabelo_cor": "#c89850", "barba": 0.9, "folga_cima": 1.6, "folga_baixo": 1.5, "tenis": false},
			{"top_sleeve": 0.85, "top_hem": -0.12, "top_neck": Vector4(0.42, 1.0, 0.5, 0.6), "top_col": Color("#f4f4f4"), "trim_col": Color("#dddddd"), "trim_w": 0.03, "bot_leg": 0.92, "bot_col": Color("#f4f4f4"), "belt": 1.0}],
	]
	var x := -1.7
	for p: Array in ps:
		var t0 := Time.get_ticks_msec()
		var r := AthleteBody.build(p[0])
		var b := AthleteBody.assemble(r, p[0])
		AthleteBody.dress(b, p[1])
		print(Time.get_ticks_msec() - t0, " ms")
		var sk: Skeleton3D = b["skeleton"]
		sk.position.x = x
		sk.rotation_degrees.y = 15
		x += 0.85
		w.add_child(sk)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.15, 5.2)
	cam.fov = 32
	cam.look_at(Vector3(0, 0.95, 0))
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/body.jpg", 0.9)
	cam.position = Vector3(-0.4, 1.6, 2.6)
	cam.look_at(Vector3(-0.4, 1.45, 0))
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/body2.jpg", 0.9)
	get_tree().quit()
