extends Node
## Vídeo de um surfista (IA) pegando uma onda, quadro a quadro, com as câmeras do jogo.
## Rodar com --fixed-fps igual ao --fps: sem isso os respingos andam pelo relógio e piscam no vídeo.
## --eu= --pico= --cam=1,0,4 (corta de uma para a outra) --seg=segundos de cada câmera (um número ou um por câmera) --vel=velocidade --ini=segundos em pé antes de gravar
## --fps= --hora= --semente= --rivais= --hud=0|1 --min=segundos que a onda precisa durar --out=
func _ready() -> void:
	var a := {"eu": "medina", "pico": "pipeline", "cam": "1", "seg": "4", "vel": "1", "ini": "0.2", "fps": "24", "hora": "9.5", "semente": "7", "rivais": "italo", "hud": "0", "out": "/tmp/vs", "altura": "", "passo": "0.05", "so_mede": "0", "mapa": "", "segue": ""}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	seed(int(a["semente"]))
	Controle.registrar()
	var s := Sessao.new()
	add_child(s)
	var cond := {"hora": float(a["hora"]), "semente": int(a["semente"])}
	if a["altura"] != "":
		cond["altura"] = float(a["altura"])
	s.montar({"modo": "livre", "pico": a["pico"], "cond": cond, "rivais": Array(str(a["rivais"]).split(",", false)), "jogador": Dados.surfista(a["eu"])})
	s.set_process(false)
	s.rng.seed = int(a["semente"])
	var p := Piloto.new()
	p.ligar(s.eu, int(a["semente"]))
	s.pilotos[0] = p
	s.ctrl = null
	s.hud.oculta = a["hud"] == "0"
	var cams: Array = Array(str(a["cam"]).split(",")).map(func(q: String) -> int: return int(q))
	s.cam.modo = cams[0]
	var t := 0.0
	# o último segundo antes de gravar roda com imagem: os respingos vivem na placa e precisam nascer
	var antes := 1.0 if a["so_mede"] == "0" else 0.0
	while t < 240.0 and not (s.eu.estado == Surfista.SURFANDO and s.eu.t_estado > float(a["ini"]) - antes):
		s._process(float(a["passo"]))
		t += float(a["passo"])
	print("em pé aos ", snappedf(t, 0.1), " s")
	if a["so_mede"] == "1":
		var s_ini := s.eu.t_estado
		var t0 := t; var tubo := 0.0; var q := 0; var virado := 0
		var rel := [0]
		s.eu.evento.connect(func(nome: String, d: Dictionary) -> void: print("  %5.1f s  %s %s" % [rel[0] / 24.0 + s_ini, nome, str(d).left(90)]))
		var olhos: Array[Cinegrafista] = []; var ruim := []; var onde := []
		for m in 7:
			var c := Cinegrafista.new()
			add_child(c); c.ligar(s.mundo, s.eu_atleta() if s.has_method("eu_atleta") else s.cam.alvo); c.modo = m; c.set_meta("t", 0.0)
			olhos.append(c); ruim.append(0); onde.append("")
		while s.eu.estado == Surfista.SURFANDO or s.eu.estado == Surfista.VOANDO:
			s._process(1.0 / 24.0); t += 1.0 / 24.0
			tubo = maxf(tubo, s.eu.no_tubo); q += 1; rel[0] = q
			virado += 1 if s.eu.normal.y < -0.25 and s.eu.estado == Surfista.SURFANDO else 0
			if a["mapa"] != "" and str(q) in str(a["mapa"]).split(","):
				_mapa(s, q)
			for c in olhos:
				if q % 40 == 0:
					c.cortar()
				if a["segue"] == str(c.modo) and q % 6 == 0:
					print("quadro %d fase %.2f tubo %.2f cand %d  câmera %s" % [q, s.mundo.mar.estado(s.eu.onda, s.eu.pos.x).p if s.eu.onda != null else -9.0, s.eu.no_tubo, c._cand, str((c.global_position - c._centro()).snappedf(0.1))])
				c.passo(1.0 / 24.0)
				if not s.mundo.mar.livre_entre(c.global_position, c._centro() + Vector3(0, 0.25, 0), 14):
					ruim[c.modo] += 1
					onde[c.modo] += str(q) + " "
		for m in 7:
			print("  %-18s surfista tapado em %d de %d quadros  %s" % [Cinegrafista.NOMES[m], ruim[m], q, str(onde[m]).left(110)])
		var us := Time.get_ticks_usec()
		for i in 200:
			s.mundo.mar.livre_entre(s.cam.global_position, s.cam._centro())
		print("livre_entre custa ", (Time.get_ticks_usec() - us) / 200, " us; tapado")
		print("onda de ", snappedf(t - t0, 0.1), " s, de ponta-cabeça ", virado, " quadros, tubo ", snappedf(tubo, 0.1), " s, terminou ", Surfista.NOMES[s.eu.estado])
		get_tree().quit()
		return
	var dt := float(a["vel"]) / float(a["fps"])
	var n := 0
	var esc := get_viewport().scaling_3d_scale
	get_viewport().scaling_3d_scale = 0.25
	for i in int(antes / dt):
		s._process(dt)
		await get_tree().process_frame
	get_viewport().scaling_3d_scale = esc
	for k in cams.size():
		s.cam.modo = cams[k]
		s.cam.cortar()
		var segs := str(a["seg"]).split(",")
		for i in int(float(segs[mini(k, segs.size() - 1)]) * float(a["fps"])):
			s._process(dt)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [a["out"], n], 0.94)
			n += 1
	print(n, " quadros, terminou ", Surfista.NOMES[s.eu.estado])
	get_tree().quit()


## De quais direções dá para ver o surfista: linhas = altura do olhar, colunas = da frente da onda (0) até trás (180).
func _mapa(s: Sessao, q: int) -> void:
	var c := s.cam._centro()
	var sent := signf(s.eu.vel.x)
	print("quadro %d  fase %.2f  altura %.1f  coluna %.0f  no_tubo %.2f  vão %s  y %.2f" % [q, s.mundo.mar.estado(s.eu.onda, c.x).p, s.mundo.mar.estado(s.eu.onda, c.x).H, s.eu.col, s.eu.no_tubo, str(s.mundo.mar.vao(c)), c.y])
	for el in [35, 20, 10, 4, 0]:
		var l := "   el %2d  " % el
		for az in range(0, 181, 15):
			var r := 5.0
			var e := deg_to_rad(el); var z := deg_to_rad(az)
			l += "%4s" % ("." if s.mundo.mar.livre_entre(c + Vector3(sent * cos(z) * cos(e), sin(e), sin(z) * cos(e)) * r, c + Vector3(0, 0.25, 0), 10) else "x")
		print(l)
