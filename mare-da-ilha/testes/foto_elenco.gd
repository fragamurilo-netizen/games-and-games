extends Node
## Fichas do elenco: rosto e corpo inteiro. --ids=a,b --out= --modo=rosto|corpo|retrato --ang=graus --cartao=penteado --ganho=1.8
## retrato: quadrado do circuito, vai para assets/telas/rosto_<id>.jpg
func _ready() -> void:
	var a := {"ids": "", "out": "/tmp/e", "modo": "rosto", "m": "0", "ang": "0", "perto": "0", "cartao": ""}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var we := WorldEnvironment.new()
	var e := Environment.new()
	# luz de fim de tarde na praia: céu de verdade em volta, sol de lado e um rebatedor fraco
	var ce := ProceduralSkyMaterial.new()
	ce.sky_top_color = Color(0.22, 0.42, 0.66); ce.sky_horizon_color = Color(0.72, 0.80, 0.86)
	ce.ground_bottom_color = Color(0.50, 0.42, 0.32); ce.ground_horizon_color = Color(0.72, 0.66, 0.56)
	ce.sky_curve = 0.25
	var sk := Sky.new(); sk.sky_material = ce
	e.sky = sk
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 8.0
	e.tonemap_exposure = 0.78
	e.ssao_enabled = true
	we.environment = e
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-34, 46, 0)
	sol.light_energy = 1.25
	sol.light_color = Color(1, 0.95, 0.88)
	sol.shadow_enabled = true
	add_child(sol)
	var reb := DirectionalLight3D.new()      # rebatedor: a areia clara devolve luz por baixo
	reb.rotation_degrees = Vector3(28, -120, 0)
	reb.light_energy = 0.22
	reb.light_color = Color(1.0, 0.9, 0.78)
	add_child(reb)
	var cam := Camera3D.new()
	add_child(cam)
	HumanBuilder.warm_up()
	var ids: Array = Array(str(a["ids"]).split(",", false))
	if ids.is_empty():
		ids = Dados.surfistas.map(func(s: Dictionary) -> String: return s["id"])
	for id: String in ids:
		var f := Dados.surfista(id).duplicate(true)
		if a.has("ganho"):                    # exagera os números do rosto, para provar antes de gravar na ficha
			for g: String in f["rosto"]:
				if f["rosto"][g] is float:
					f["rosto"][g] = float(f["rosto"][g]) * float(a["ganho"])
		if a["cartao"] != "":
			f["cartao"] = a["cartao"]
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
			cam.fov = 17 if a["perto"] == "0" else 13
			var an2 := deg_to_rad(18.0 + float(a["ang"]))
			cam.position = Vector3(sin(an2) * 1.15, h - 0.08, 0.03 + cos(an2) * 1.15); cam.look_at(Vector3(0, h - 0.135, 0.03))
		elif a["modo"] == "retrato":
			cam.fov = 14
			cam.environment = _estudio(e)
			var cb := c.sk.global_transform * c.sk.get_bone_global_pose(HumanBuilder.CABECA).origin + Vector3(0, 0.085, 0.02)
			var an3 := deg_to_rad(24.0 + float(a["ang"]))
			cam.position = cb + Vector3(sin(an3) * 1.6, 0.02, cos(an3) * 1.6); cam.look_at(cb + Vector3(0, -0.012, 0))
		else:
			cam.fov = 30; cam.position = Vector3(1.3, h * 0.6, 3.6); cam.look_at(Vector3(0, h * 0.50, 0))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [a["out"], a["modo"], id], 0.92)
		c.queue_free()
	get_tree().quit()


## Fundo liso cor de mar atrás do retrato, com a mesma luz.
func _estudio(e: Environment) -> Environment:
	var q := e.duplicate() as Environment
	q.background_mode = Environment.BG_COLOR
	q.background_color = Color(0.055, 0.17, 0.21)
	return q
