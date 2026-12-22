extends Node3D
## Cabelo e calção no vento, em passo fixo. --ids=a,b --caso=calmo|forte|corre|molhado|fundo --out= --ang= --n=quadros
func _ready() -> void:
	var a := {"ids": "gilmore,moore,picklum,florence", "caso": "forte", "out": "/tmp/v", "ang": "0", "n": "50", "perto": "0"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var ce := ProceduralSkyMaterial.new()
	ce.sky_top_color = Color(0.22, 0.42, 0.66); ce.sky_horizon_color = Color(0.72, 0.80, 0.86)
	ce.ground_bottom_color = Color(0.50, 0.42, 0.32); ce.ground_horizon_color = Color(0.72, 0.66, 0.56)
	var sk := Sky.new(); sk.sky_material = ce
	e.sky = sk; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 8.0; e.tonemap_exposure = 0.78
	we.environment = e
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-34, 46, 0); sol.light_energy = 1.25; sol.shadow_enabled = true
	add_child(sol)
	var cam := Camera3D.new()
	add_child(cam)
	var ids: Array = Array(str(a["ids"]).split(",", false))
	var cs: Array = []
	var casos: Array = Array(str(a["caso"]).split(",", false))
	for k in ids.size():
		var c := Corpo.new()
		add_child(c)
		c.montar(Dados.surfista(ids[k]))
		c.position = Vector3((k - (ids.size() - 1) * 0.5) * (1.05 if a["perto"] == "0" else 0.62), 0, 0)
		var an := HumanAnimator.new()
		an.setup(c.sk, c.medidas, 5 + k)
		cs.append([c, an, casos[k % casos.size()]])
	var h := 1.0 if a["perto"] == "0" else 1.52
	cam.fov = 30 if a["perto"] == "0" else 20
	var d := (ids.size() * 1.05 + 0.4) / (2.0 * tan(deg_to_rad(cam.fov * 0.5)) * float(get_window().size.x) / get_window().size.y) if a["perto"] == "0" else ids.size() * 0.62 / (2.0 * tan(deg_to_rad(10)) * float(get_window().size.x) / get_window().size.y)
	d = maxf(d, 3.6 if a["perto"] == "0" else 1.6)
	var ag := deg_to_rad(float(a["ang"]))
	cam.position = Vector3(sin(ag) * d, h + 0.1, cos(ag) * d); cam.look_at(Vector3(0, h - 0.03, 0))
	var dt := 1.0 / 60.0
	for q in int(a["n"]):
		for t: Array in cs:
			var c: Corpo = t[0]
			(t[1] as HumanAnimator).snap_pose("em_pe") if q == 0 else null
			(t[1] as HumanAnimator).update(dt)
			c.ar["vento"] = {"calmo": Vector3(0.6, 0, 0.2), "forte": Vector3(9, 0, 1.0), "molhado": Vector3(9, 0, 1.0), "fundo": Vector3.ZERO, "frente": Vector3(1.0, 0, -10)}.get(t[2], Vector3(9, 0, 1))
			var m := 1.0 if t[2] in ["molhado", "fundo"] else 0.0
			c.molhado(m, 0.0)
			c.ar["p"] = Vector3(0, 5.0 if t[2] == "fundo" else -1000.0, 0)
			c.ar["corrente"] = Vector3(0.5, 0.1, 0) if t[2] == "fundo" else Vector3.ZERO
			c.ventar(dt)
		await get_tree().process_frame
		if q == int(a["n"]) - 1:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a["out"], str(a["caso"]).replace(",", "_")], 0.92)
	get_tree().quit()
