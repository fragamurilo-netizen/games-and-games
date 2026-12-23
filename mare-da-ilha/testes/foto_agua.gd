extends Node
## Água de perto com alguém sentado na prancha: --pico= --hora= --out= --vento= --var=0,2,3,4 (valores de `dbg` no sombreador) --t=
func _ready() -> void:
	var a := {"pico": "saquarema", "hora": "9.5", "out": "/tmp/ag", "var": "0", "t": "3", "tag": "agua", "alt": "2.1", "longe": "4.6"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var pico := Dados.pico(a["pico"]).duplicate(true)
	(pico["cenario"] as Dictionary)["banhistas"] = 0
	var m := Mundo.new()
	add_child(m)
	m.montar(pico, {"hora": float(a["hora"])})
	m.set_process(false)
	var mar := m.mar
	var f := Dados.surfista("medina")
	var su := Surfista.new(); add_child(su); su.montar(mar, f, f["prancha"])
	var at := Atleta.new(); add_child(at); at.montar(su, f, f["prancha"])
	# mar calmo em volta: anda o relógio até não haver onda passando no pico
	mar.avancar(float(a["t"]))
	var p := Vector3(float(mar.lado) * -6.0, 0, -36.0)
	for i in 400:
		var perto := false
		for o in mar.ondas:
			if absf(mar.t - o.chegada) < 7.0:
				perto = true
		if not perto:
			break
		mar.avancar(0.5)
	p.y = mar.altura_em(p.x, p.z)
	su.por(p, Vector3(0, 0, -1), Surfista.SENTADO)
	get_viewport().disable_3d = true
	for i in 30:
		mar.avancar(0.0333)
		for h in 3:
			su.passo(0.0111)
		at.passo(0.0333)
	m.viver(0.03)
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 9000; cam.near = 0.05; cam.fov = 60; cam.current = true
	cam.position = su.pos + Vector3(0.0, float(a["alt"]), float(a["longe"]))
	cam.look_at(su.pos + Vector3(0, 0.7, 0))
	mar.foco = su.pos
	mar.avancar(0.0)
	get_viewport().disable_3d = false
	for v: String in str(a["var"]).split(","):
		mar.mat.set_shader_parameter("dbg", float(v))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a["out"], a["tag"], v])
		print("foto ", v, " ", Time.get_ticks_msec() / 1000)
	get_tree().quit()
