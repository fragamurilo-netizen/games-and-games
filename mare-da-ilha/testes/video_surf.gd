extends Node
## Vídeo de um surfista (IA) pegando uma onda, quadro a quadro, com as câmeras do jogo.
## --eu= --pico= --cam=1,0,4 (corta de uma para a outra) --seg=segundos de cada câmera --vel=velocidade --ini=segundos em pé antes de gravar
## --fps= --hora= --semente= --rivais= --hud=0|1 --min=segundos que a onda precisa durar --out=
func _ready() -> void:
	var a := {"eu": "medina", "pico": "pipeline", "cam": "1", "seg": "4", "vel": "1", "ini": "0.2", "fps": "24", "hora": "9.5", "semente": "7", "rivais": "italo", "hud": "0", "out": "/tmp/vs", "altura": "", "passo": "0.05", "so_mede": "0"}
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
	while t < 240.0 and not (s.eu.estado == Surfista.SURFANDO and s.eu.t_estado > float(a["ini"])):
		s._process(float(a["passo"]))
		t += float(a["passo"])
	print("em pé aos ", snappedf(t, 0.1), " s")
	if a["so_mede"] == "1":
		var t0 := t; var tubo := 0.0
		while s.eu.estado == Surfista.SURFANDO or s.eu.estado == Surfista.VOANDO:
			s._process(1.0 / 24.0); t += 1.0 / 24.0
			tubo = maxf(tubo, s.eu.no_tubo)
		print("onda de ", snappedf(t - t0, 0.1), " s, tubo ", snappedf(tubo, 0.1), " s, terminou ", Surfista.NOMES[s.eu.estado])
		get_tree().quit()
		return
	var dt := float(a["vel"]) / float(a["fps"])
	var n := 0
	for k in cams.size():
		s.cam.modo = cams[k]
		s.cam.cortar()
		for i in int(float(a["seg"]) * float(a["fps"])):
			s._process(dt)
			for z in (3 if i == 0 else 1):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [a["out"], n], 0.94)
			n += 1
	print(n, " quadros, terminou ", Surfista.NOMES[s.eu.estado])
	get_tree().quit()
