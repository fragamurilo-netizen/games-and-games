extends Node
## Joga sozinho e fotografa a sessão inteira (câmera, tela, regra). --modo= --rivais= --seg=1,5,9 --cam= --aula=0..7 --rapido=segundos simulados antes
func _ready() -> void:
	var a := {"modo": "bateria", "rivais": "italo,florence", "eu": "medina", "pico": "pipeline", "seg": "2,20,40", "cam": "0", "out": "/tmp/j", "hora": "9.5", "ia": "1", "quando": "", "tag": "", "aula": "", "dt": "0.025", "max": "90"}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	Controle.registrar()
	var s := Sessao.new()
	add_child(s)
	var c := {"modo": a["modo"], "pico": a["pico"], "cond": {"hora": float(a["hora"])}, "rivais": Array(str(a["rivais"]).split(",", false)), "tempo": 300.0, "titulo": "Bateria 3 · Pipeline"}
	if a["modo"] != "demo":
		c["jogador"] = Dados.surfista(a["eu"])
	if a["aula"] != "":            # --aula=N abre a escola na lição N
		c.merge(Aula.CFG.duplicate(true), true)
	s.montar(c)
	if s.aula != null:
		s.aula.i = int(a["aula"])
	s.set_process(false)
	if s.eu != null and a["ia"] == "1":
		var p := Piloto.new()
		p.ligar(s.eu, 5)
		s.pilotos[0] = p
		if s.bateria != null:
			s.bateria.gente[0]["piloto"] = p
			p.pode_ir = func(o: Mar.Onda) -> bool: return s.bateria.pode(0, o)
		s.ctrl = null
	s.cam.modo = int(a["cam"])
	var t := 0.0
	var dt := float(a["dt"])
	var alvos: Array = Array(str(a["seg"]).split(",")).map(func(q: String) -> float: return float(q))
	var k := 0
	var us := 0
	var n := 0
	while t < float(a["max"]) and k < alvos.size():
		var q0 := Time.get_ticks_usec()
		s._process(dt)
		us += Time.get_ticks_usec() - q0
		n += 1
		t += dt
		s.hud._process(dt)
		var ok: bool = t >= float(alvos[k])
		if a["quando"] != "":
			var e := s.eu if s.eu != null else s.atletas[0].s
			ok = t > 1.0 and (Surfista.NOMES[e.estado] == a["quando"] or (a["quando"] == "tubo" and e.no_tubo > 0.8)) and e.t_estado > float(alvos[k])
		if ok:
			for z in 3:
				s._process(0.002)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s%s_%d.jpg" % [a["out"], a["modo"], a["tag"], k], 0.9)
			print("foto ", k, " t ", snappedf(t, 0.1), " estado ", Surfista.NOMES[s.atletas[0].s.estado])
			k += 1
	print("media por passo ", us / maxi(n, 1), " us (", n, " passos de ", dt, " s)")
	get_tree().quit()
