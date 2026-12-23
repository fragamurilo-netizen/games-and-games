extends Node
## Tubarão em três situações: de perfil debaixo d'água, ronda com a barbatana e investida. --pico=jbay
func _ready() -> void:
	var a := {"pico": "jbay", "out": "/tmp/t", "cam": "perfil,ronda,alto", "hora": "9.5"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	Controle.registrar()
	var s := Sessao.new()
	add_child(s)
	s.montar({"modo": "livre", "pico": a["pico"], "cond": {"hora": float(a["hora"])}, "rivais": [], "jogador": Dados.surfista("medina")})
	s.set_process(false)
	s.ctrl = null
	get_viewport().disable_3d = true           # a cortina de abertura corre com os quadros: espera ela sair
	for i in 40:
		await get_tree().process_frame
	get_viewport().disable_3d = false
	s.hud._fade = 0.0
	s.cam_externa = func(_d: float) -> void: pass
	var tb := s.tubarao
	tb.chamar(true)
	tb.interesse = 0.5
	for i in 160:
		s._process(0.05)
	for q: String in str(a["cam"]).split(","):
		s.mundo.submergir(false)
		var c := s.cam
		var p := tb.global_position
		var r := tb.global_basis
		var ag := s.mar.altura_em(p.x, p.z)
		match q:
			"perfil":
				c.fov = 55; c.global_position = p + r.x * 4.2 + r.z * 1.2 + Vector3(0, -0.5, 0); c.look_at(p + r.z * 0.3)
			"frente":
				c.fov = 50; c.global_position = p + r.x * 1.4 + r.z * 4.4 + Vector3(0, -0.5, 0); c.look_at(p + r.z * 0.8)
			"ronda":
				var d := (s.eu.pos - p).normalized()
				c.fov = 42; c.global_position = p - d * 7.0 + Vector3(0, ag - p.y + 1.1, 0); c.look_at(s.eu.pos.lerp(p, 0.6) + Vector3(0, 0.2, 0))
			"alto":
				c.fov = 50; c.global_position = s.eu.pos.lerp(p, 0.5) + Vector3(3, 13, 5); c.look_at(s.eu.pos.lerp(p, 0.5))
		s.mar.foco = c.global_position
		var sub: bool = c.global_position.y < s.mar.altura_em(c.global_position.x, c.global_position.z)
		s.hud.oculta = true
		for i in 5:
			s.mar.avancar(0.004)
			s.mundo.tempo.passo(0.004, c, sub, 0.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a["out"], q], 0.92)
		print("foto ", q)
	get_tree().quit()
