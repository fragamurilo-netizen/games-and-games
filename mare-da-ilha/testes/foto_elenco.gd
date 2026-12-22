extends Node
## Fichas do elenco: rosto e corpo inteiro. --ids=a,b --out= --modo=rosto|corpo
func _ready() -> void:
	var a := {"ids": "", "out": "/tmp/e", "modo": "rosto", "m": "0"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.32, 0.42, 0.5)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.72, 0.85)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	we.environment = e
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-38, 38, 0)
	sol.light_energy = 1.25
	sol.light_color = Color(1, 0.95, 0.88)
	sol.shadow_enabled = true
	add_child(sol)
	var cam := Camera3D.new()
	add_child(cam)
	var ids: Array = Array(str(a["ids"]).split(",", false))
	if ids.is_empty():
		ids = Dados.surfistas.map(func(s: Dictionary) -> String: return s["id"])
	for id: String in ids:
		var f := Dados.surfista(id)
		var c := Corpo.new()
		add_child(c)
		var t0 := Time.get_ticks_msec()
		c.montar(f)
		print(id, " ", Time.get_ticks_msec() - t0, " ms")
		var an := HumanAnimator.new()
		an.setup(c.sk, c.medidas, 5)
		an.snap_pose("em_pe")
		an.update(0.4)
		c.molhado(float(a["m"]), 0.0)
		var h := c.alt
		if a["modo"] == "rosto":
			cam.fov = 24; cam.position = Vector3(0.32, h - 0.09, 0.95); cam.look_at(Vector3(0, h - 0.13, 0.03))
		else:
			cam.fov = 30; cam.position = Vector3(1.3, h * 0.6, 3.6); cam.look_at(Vector3(0, h * 0.50, 0))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [a["out"], a["modo"], id], 0.92)
		c.queue_free()
	get_tree().quit()
