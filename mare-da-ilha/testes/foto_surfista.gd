extends Node
## Fotos do surfista na onda: --estado=surf|tubo|rema|senta|terra|nado|ar|queda --cam=lado,frente,tras --n=quadros --out= --id=
var a := {"estado": "surf", "cam": "frente", "out": "/tmp/s", "n": "3", "passo": "0.35", "id": "", "hora": "15", "pico": "pipeline", "dist": "4.5", "rapido": "0", "alt": "0.4"}
var m: Mundo
var s: Surfista
var at: Atleta
var pil: Piloto
var cam: Camera3D
var vis := false
var _volta := 0.0
var _tique := 0.0

func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	m = Mundo.new()
	add_child(m)
	m.montar(Dados.pico(a["pico"]), {"hora": float(a["hora"])})
	m.mar.set_process(false)
	var f := Dados.surfista(a["id"])
	var pr: Dictionary = f.get("prancha", {"comprimento": 1.83, "largura": 0.475, "volume": 28.0})
	s = Surfista.new()
	add_child(s)
	s.montar(m.mar, f, pr)
	at = Atleta.new()
	add_child(at)
	at.montar(s, f, pr)
	cam = Camera3D.new()
	add_child(cam)
	cam.far = 9000; cam.near = 0.05; cam.fov = 40; cam.current = true
	pil = Piloto.new()
	pil.ligar(s, 3)
	await _vai()
	get_tree().quit()


func _anda(dt: float, piloto := true) -> void:
	m.mar.foco = s.pos
	m.mar.avancar(dt)
	if piloto:
		pil.passo(dt)
	s.passo(dt)
	if _volta > 0.0:
		_volta -= dt
		if _volta <= 0.0:
			s.carona(Vector3(pil.x_pico(), 0, pil.pico_z())); pil.alvo = null
	if vis:
		at.passo(dt)
		_tique += dt
		if _tique > 1.0 / 61.0:
			_tique = 0.0
			Vento.tique()          # o vento anda junto mesmo sem desenhar o quadro


func _vai() -> void:
	var mar := m.mar
	var dt := 1.0 / 120.0
	s.dano.ligado = false
	s.evento.connect(func(n: String, _d: Dictionary) -> void:
		if n in ["fim", "voltou"]: _volta = 3.0)
	s.por(Vector3(pil.x_pico(), 0, pil.pico_z()), Vector3(0, 0, -1), Surfista.SENTADO)
	var quer: String = a["estado"]
	var ok := false
	for i in 120 * 160:
		_anda(dt)
		match quer:
			"surf": ok = s.estado == Surfista.SURFANDO and s.t_estado > 1.2
			"curva": ok = s.estado == Surfista.SURFANDO and s.t_estado > 1.0 and absf(s.rolagem) > 0.7 and s.vel_rel > 7.0
			"tubo": ok = s.no_tubo > 0.8
			"rema": ok = s.estado == Surfista.REMANDO and s.remando_forca > 0.7 and i > 200
			"sobe": ok = s.estado == Surfista.SUBINDO
			"senta": ok = s.estado == Surfista.SENTADO and i > 200
			"ar": ok = s.estado == Surfista.VOANDO and s.t_ar > 0.12
			"queda": ok = s.estado == Surfista.CAINDO and s.t_estado > 0.1
			"terra":
				s.por(Vector3(10, 0, mar.praia_z(10) + 6.0), Vector3(1, 0, 0.1), Surfista.TERRA)
				ok = true
			"nado":
				s.por(Vector3(10, 0, -4), Vector3(1, 0, 0.1), Surfista.NADANDO)
				s.cmd.andar = Vector2(1, 0)
				ok = true
		if ok:
			print("pronto em ", i / 120, "s estado ", Surfista.NOMES[s.estado], " pos ", s.pos, " v ", s.vel.length(), " rol ", s.rolagem, " comp ", s.compressao)
			break
	if not ok:
		print("nao achou ", quer)
	vis = true
	for i in 30:
		_anda(dt, quer not in ["terra", "nado"])
	var n := int(a["n"])
	for k in n:
		for j in roundi(float(a["passo"]) / dt):
			_anda(dt, quer not in ["terra", "nado"])
			if quer == "terra":
				s.cmd.andar = Vector2(1, 0.1)
		var alvo := at.corpo.global_transform * (at.corpo._p[2]) if not at.corpo.solto else at.corpo.pts[1]
		var d := float(a["dist"])
		for q: String in str(a["cam"]).split(","):
			var fr := s.frente; fr.y = 0; fr = fr.normalized()
			var dir := Vector3(0, 0, 1)
			match q:
				"frente": dir = (fr * 0.9 + Vector3(0, 0, 0.8)).normalized()
				"lado": dir = Vector3(0, 0, 1)
				"tras": dir = (-fr * 0.9 + Vector3(0, 0, 0.7)).normalized()
				"rosto": dir = at.corpo.global_transform.basis * (at.corpo._g[4] * Vector3(0.25, 0.05, 1))
			var dd := d
			if q == "rosto":
				alvo = at.corpo.global_transform * (at.corpo._p[4] + Vector3(0, 0.06, 0)); dd = 0.9
			cam.global_position = alvo + dir * dd + Vector3(0, float(a["alt"]) if q != "rosto" else 0.0, 0)
			var y := mar.altura_em(cam.global_position.x, cam.global_position.z) + 0.25
			cam.global_position.y = maxf(cam.global_position.y, y)
			cam.look_at(alvo + Vector3(0, -0.15 if q != "rosto" else 0.0, 0))
			mar.foco = s.pos
			for z in 4:
				_anda(0.0001, false)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%s_%02d.jpg" % [a["out"], quer, q, k], 0.92)
			print(k, " ", q, " ", Surfista.NOMES[s.estado], " rol %.2f comp %.2f alt %.2f v %.1f tubo %.2f" % [s.rolagem, s.compressao, s.altura_parede, s.vel.length(), s.no_tubo])
