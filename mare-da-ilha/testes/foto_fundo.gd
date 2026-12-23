extends Node
## Mergulho em fotos: larga a prancha, desce e nada. --pico= --seg=2,5,9 --out= --olha=vira,sobe (rad) --perto=tartaruga|raia|cardume0..3|concha
func _ready() -> void:
	var a := {"pico": "noronha", "seg": "2,6", "out": "/tmp/f", "hora": "10.5", "olha": "0,-0.5", "perto": "", "dist": "3.2", "lado": "1.3", "tag": "", "eu": "medina"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	Controle.registrar()
	var s := Sessao.new()
	add_child(s)
	await s.montar({"modo": "livre", "pico": a["pico"], "cond": {"hora": float(a["hora"])}, "rivais": [], "jogador": Dados.surfista(a["eu"])})
	s.set_process(false)
	s.ctrl = null
	get_viewport().disable_3d = true           # a cortina de abertura corre com os quadros: espera ela sair
	for i in 40:
		await get_tree().process_frame
	get_viewport().disable_3d = false
	s.hud._fade = 0.0
	s._process(0.02)
	s.eu.frente = Vector3(0, 0, -1)
	s.eu.largar()
	s.cam.cortar(Cinegrafista.ATRAS)
	var o := str(a["olha"]).split(",")
	var t := 0.0
	var k := 0
	var al: Array = Array(str(a["seg"]).split(",")).map(func(q: String) -> float: return float(q))
	while k < al.size():
		s.cam.giro = Vector2(float(o[0]) * 0.02, 0.0) if t < 1.0 else Vector2.ZERO
		s.cam._inc = lerpf(s.cam._inc, float(o[1]) if t < 3.0 else -0.05, 0.04)
		if a["perto"] != "":
			var p := Vector3.ZERO
			var q: String = a["perto"]
			if q.begins_with("cardume"):
				var c: Dictionary = s.vida._cardumes[int(q.right(1))]
				var r: float = c["raio"]
				var an := (1.0 if int(c["i"]) % 2 == 0 else -1.0) * float(Vida.PEIXES[c["k"]][9]) * s.mar.t / r
				p = (c["centro"] as Vector3) + Vector3(cos(an) * r, 0, sin(an) * r)
			elif q == "concha":
				p = s.vida.conchas[0]["pos"] + Vector3(0, 0.4, 0)
			else:
				for b: Dictionary in s.vida._bichos:
					if b["k"] == q or q == "raia" and b["k"] == "manta":
						p = (b["no"] as Node3D).global_position
						s.eu.pos = p + (b["rumo"] as Vector3).rotated(Vector3.UP, 1.1) * 3.0
			var d := s.eu.pos - p
			d.y = 0.0
			if q.begins_with("cardume"):
				d = (p - (s.vida._cardumes[int(q.right(1))]["centro"] as Vector3))
			d = d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)
			s.eu.pos = p + d * float(a["dist"]) + Vector3(0, 0.3, 0) + d.cross(Vector3.UP) * float(a["lado"])
			s.cam._dir = -d
			s.cam._inc = -0.12
			s.eu.frente = -d
			s.eu.vel = Vector3.ZERO
			s.eu.t_estado = 1.0
		else:
			var m := s.cam.mira()
			s.eu.cmd.andar = Vector2(m.x, m.z)
			s.eu.cmd.vertical = m.y
		s.eu.folego = 0.8
		s._process(0.033)
		s.hud._process(0.033)
		t += 0.033
		if t >= float(al[k]):
			for z in 4:
				s._process(0.002)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s%s_%d.jpg" % [a["out"], a["pico"], a["tag"], k], 0.9)
			print("foto ", k, " estado ", Surfista.NOMES[s.eu.estado], " prof ", s.eu.prof, " pos ", s.eu.pos, " chao ", s.mar.chao(s.eu.pos.x, s.eu.pos.z), " chamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			k += 1
	get_tree().quit()
