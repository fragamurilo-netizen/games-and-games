extends Node
## Joga sozinho e fotografa a sessão inteira (câmera, tela, regra). --modo= --rivais= --seg=1,5,9 --cam= --escola=0..7 --rapido=segundos simulados antes
func _ready() -> void:
	var a := {"modo": "bateria", "rivais": "italo,florence", "eu": "medina", "pico": "pipeline", "seg": "2,20,40", "cam": "0", "out": "/tmp/j", "hora": "9.5", "ia": "1", "quando": "", "tag": "", "escola": "", "dt": "0.025", "max": "90"}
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
	if a["escola"] != "":            # --escola=N abre a escola na lição N
		c.merge(Escola.CFG.duplicate(true), true)
	s.montar(c)
	if s.escola != null:
		s.escola.i = int(a["escola"])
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
	var vivo := false
	var cont := {}
	var volta := [0.0]          # sem gente no controle, volta de jet-ski ao pico depois de cada onda
	s.atletas[0].s.evento.connect(func(n2: String, d2: Dictionary) -> void:
		var ch := n2 + (" " + str(d2["motivo"]) if d2.has("motivo") else "")
		cont[ch] = int(cont.get(ch, 0)) + 1
		if n2 in ["fim", "voltou"]:
			volta[0] = 3.0)
	var n := 0
	# a água da areia roda na placa a cada passo: sem placa de verdade, só liga na hora da foto
	var rasa = s.mar.varrido
	if rasa != null:
		rasa.ligado = false
	while t < float(a["max"]) and k < alvos.size():
		var q0 := Time.get_ticks_usec()
		s._process(dt)
		if volta[0] > 0.0:
			volta[0] -= dt
			if volta[0] <= 0.0 and s.pilotos[0] != null:
				var p0: Piloto = s.pilotos[0]
				s.atletas[0].s.carona(Vector3(p0.x_pico(), 0, p0.pico_z())); p0.alvo = null
		us += Time.get_ticks_usec() - q0
		if n % 200 == 0:
			printerr("  %d s reais, t %.1f, %s" % [Time.get_ticks_msec() / 1000, t, Surfista.NOMES[(s.eu if s.eu != null else s.atletas[0].s).estado]])
		n += 1
		t += dt
		s.hud._process(dt)
		for tw in get_tree().get_processed_tweens():       # a cortina e os letreiros também andam no tempo simulado
			tw.custom_step(dt)
		if a["quando"] != "":      # do momento procurado em diante desenha todo quadro: os respingos vivem na placa de vídeo
			var ea := s.eu if s.eu != null else s.atletas[0].s
			vivo = vivo or (t > 1.0 and Surfista.NOMES[ea.estado] == a["quando"])
			if vivo and rasa != null:
				rasa.ligado = true
			if vivo:
				await get_tree().process_frame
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
			print("foto ", k, " t ", snappedf(t, 0.1), " estado ", Surfista.NOMES[s.atletas[0].s.estado], " fôlego ", snappedf(s.atletas[0].s.folego, 0.01), " escuro ", snappedf(s.mundo.tempo.escuro, 0.01), " câmera ", s.cam.global_position.snappedf(0.1), " atleta ", s.atletas[0].s.pos.snappedf(0.1), " água ", snappedf(s.mar.altura_em(s.cam.global_position.x, s.cam.global_position.z), 0.1))
			k += 1
	print("media por passo ", us / maxi(n, 1), " us (", n, " passos de ", dt, " s)  ", cont)
	get_tree().quit()
