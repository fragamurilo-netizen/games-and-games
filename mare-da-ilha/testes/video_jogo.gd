extends Node
## Vídeo do jogo no controle fácil, quadro a quadro, com a tela de jogo. --cena=onda|mergulho --seg=12 --fps=24 --out=DIR --pico=
## --prontidao=1 só acha o começo da onda (não grava)
func _ready() -> void:
	var a := {"cena": "onda", "seg": "12", "fps": "24", "out": "/tmp/vj", "pico": "noronha", "eu": "medina", "hora": "10.0", "alt": "", "cam": "0", "ini": "0", "sem": "4"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	seed(7)
	Controle.registrar()
	Perfil.d["tutorial"] = true
	Perfil.d["tubarao"] = false
	Perfil.d["lenta_auto"] = false
	var s := Sessao.new()
	add_child(s)
	var cd := {"hora": float(a["hora"]), "semente": int(a["sem"])}
	if a["alt"] != "":
		cd["altura"] = float(a["alt"])
	await s.montar({"modo": "livre", "pico": a["pico"], "cond": cd, "rivais": [], "jogador": Dados.surfista(a["eu"])})
	s.set_process(false)
	s.hud.set_process(false)
	s.hud._fade = 0.0
	s.cam.modo = int(a["cam"])
	var c := s.ctrl
	c.facil.piloto.rng.seed = 5
	c.ativo = true
	var dt := 1.0 / float(a["fps"])
	var ini := int(a["ini"])
	var n := int(float(a["seg"]) * float(a["fps"]))
	if a["cena"] == "onda":
		await get_tree().process_frame
		c.facil.quer_onda = true
		var g := 0
		s.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED if s.get_viewport() is SubViewport else 0
		while s.eu.estado != Surfista.SUBINDO and g < 9000:
			s._process(dt)
			g += 1
		print("onda em ", g, " quadros, t ", s.mar.t)
	else:
		s._process(dt)
		s.eu.largar()
	for k in ini + n:
		var t := k * dt
		_dedos(a["cena"], s, t)
		s._process(dt)
		s.hud._t += dt
		# a tela conta o tempo por quadro desenhado; aqui é por quadro gravado
		s.hud._process(dt)
		if k < ini:
			continue
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [a["out"], k], 0.92)
		if k % 24 == 0:
			print("quadro ", k, " ", Surfista.NOMES[s.eu.estado], " ", snappedf(Time.get_ticks_msec() / 1000.0, 0.1))
	get_tree().quit()


func _tecla(acao: String, sim: bool) -> void:
	if sim and not Input.is_action_pressed(acao):
		Input.action_press(acao)
	elif not sim and Input.is_action_pressed(acao):
		Input.action_release(acao)


func _dedos(cena: String, s: Sessao, t: float) -> void:
	if cena == "onda":
		_tecla("baixo", t > 1.0 and t < 1.7 or t > 4.4 and t < 5.1 or t > 7.8 and t < 8.5)
		_tecla("levanta", t > 1.7 and t < 1.85 or t > 5.1 and t < 6.6 or t > 8.5 and t < 8.65)
		_tecla("tubo", t > 10.0 and t < 14.0)
	else:
		_tecla("cima", t > 0.4)
		var alvo := Vector3.ZERO
		var foco: Dictionary = s.vida._bichos[0] if t < 6.5 else (s.vida._bichos[1] if s.vida._bichos.size() > 1 and t < 12.0 else {})
		if not foco.is_empty():
			alvo = (foco["no"] as Node3D).global_position
		else:
			alvo = s.vida._cardumes[0]["centro"]
		var d := (alvo + Vector3(0, 0.6, 0) - s.eu.pos)
		_tecla("tubo", d.length() > 6.0)
		if d.length() < 2.6:
			_tecla("cima", false)
		var q := s.cam._dir.signed_angle_to(Vector3(d.x, 0, d.z).normalized(), Vector3.UP)
		s.cam.giro = Vector2(clampf(q, -0.035, 0.035), clampf(atan2(d.y, Vector2(d.x, d.z).length()) - s.cam._inc, -0.02, 0.02))
