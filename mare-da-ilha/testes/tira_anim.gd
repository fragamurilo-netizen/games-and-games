extends Node
## Tiras de animação, quadro a quadro, para julgar movimento: uma imagem por estado.
## --estado=surf,sobe,rema,senta,nado,boia,mergulho,ar,terra,corre --n=8 --passo=0.12 --lado=300 --cam=perfil|frente|costas --out=
var a := {"estado": "surf", "n": "8", "passo": "0", "lado": "320", "cam": "perfil", "out": "/tmp/tira", "id": "", "pico": "noronha", "cols": "8", "dist": "0", "tag": "", "facil": "0"}
var m: Mundo
var s: Surfista
var at: Atleta
var pil: Piloto
var cam: Camera3D
const PASSO := {"surf": 0.28, "sobe": 0.10, "rema": 0.16, "senta": 0.5, "nado": 0.13, "boia": 0.25, "mergulho": 0.20, "ar": 0.12, "terra": 0.10, "corre": 0.07, "fura": 0.2, "festa": 0.2, "tubo": 0.2}


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var L := int(a["lado"])
	get_window().size = Vector2i(L, L)
	m = Mundo.new()
	add_child(m)
	m.montar(Dados.pico(a["pico"]), {"hora": 15.0, "so_mar": true})
	var f := Dados.surfista(a["id"])
	var pr: Dictionary = f.get("prancha", {"comprimento": 1.83, "largura": 0.475, "volume": 28.0})
	s = Surfista.new(); add_child(s); s.montar(m.mar, f, pr)
	at = Atleta.new(); add_child(at); at.montar(s, f, pr)
	cam = Camera3D.new(); add_child(cam)
	cam.far = 9000; cam.near = 0.05; cam.current = true
	pil = Piloto.new(); pil.ligar(s, 3)
	s.dano.ligado = false
	for e: String in str(a["estado"]).split(","):
		await _tira(e, L)
	get_tree().quit()


func _anda(dt: float, piloto: bool, vis: bool) -> void:
	m.mar.foco = s.pos
	m.mar.avancar(dt)
	if piloto:
		pil.passo(dt)
	s.passo(dt)
	if vis:
		at.passo(dt)


func _tira(e: String, L: int) -> void:
	var mar := m.mar
	var dt := 1.0 / 120.0
	var livre := e in ["nado", "boia", "mergulho", "terra", "corre", "senta", "festa"]
	get_viewport().disable_3d = true
	s.cmd.andar = Vector2.ZERO
	s.cmd.correr = false
	if livre:
		var z := mar.praia_z(10)
		match e:
			"terra", "corre": s.por(Vector3(10, 0, z + mar.linha_alta + 0.5), Vector3(1, 0, 0), Surfista.TERRA)
			"senta", "festa": s.por(Vector3(-90 * mar.lado, 0, mar.z_pico - 70.0), Vector3(0, 0, -1), Surfista.SENTADO)
			"mergulho":
				s.por(Vector3(-90 * mar.lado, -2.5, mar.z_pico - 70.0), Vector3(1, 0, 0), Surfista.NADANDO)
			_: s.por(Vector3(-90 * mar.lado, 0, mar.z_pico - 70.0), Vector3(1, 0, 0), Surfista.NADANDO)
	else:
		s.por(Vector3(pil.x_pico(), 0, pil.pico_z()), Vector3(0, 0, -1), Surfista.SENTADO)
		pil.alvo = null
		for i in 120 * 200:
			_anda(dt, true, false)
			var ok := false
			match e:
				"surf": ok = s.estado == Surfista.SURFANDO and s.t_estado > float(a.get("espera", "1.0"))
				"tubo": ok = s.no_tubo > 0.6
				"sobe": ok = s.estado == Surfista.SUBINDO
				"rema": ok = s.estado == Surfista.REMANDO and s.remando_forca > 0.7 and i > 200
				"senta", "festa": ok = s.estado == Surfista.SENTADO and i > 200
				"ar": ok = s.estado == Surfista.VOANDO
				"fura": ok = s.estado == Surfista.FURANDO
			if ok:
				break
			if s.estado in [Surfista.TERRA, Surfista.NADANDO]:
				s.por(Vector3(pil.x_pico(), 0, pil.pico_z()), Vector3(0, 0, -1), Surfista.SENTADO)
				pil.alvo = null
	at.anima.reset()
	if e == "festa":
		at.anima.comemora = int(a.get("qual", "1")); at.anima.t_come = 0.0
	var N := int(a["n"])
	var cols := int(a["cols"])
	var folha := Image.create_empty(L * mini(N, cols), L * ceili(float(N) / cols), false, Image.FORMAT_RGB8)
	var ps := float(a["passo"]) if float(a["passo"]) > 0.0 else float(PASSO.get(e, 0.15))
	var pre := 0.6 if livre else 0.0
	var k := 0
	var tt := -pre
	while k < N:
		for j in roundi(ps / dt):
			if livre:
				s.cmd.andar = Vector2(1, 0) if e not in ["boia", "senta", "festa"] else Vector2.ZERO
				s.cmd.correr = e == "corre" or (e == "mergulho" and a["tag"].begins_with("g"))
				if e == "mergulho":
					s.cmd.mergulhar = m.mar.altura_em(s.pos.x, s.pos.z) - s.pos.y < 2.0
			_anda(dt, not livre, true)
			tt += dt
		if m.mar.varrido != null:
			m._anda_praia()
		Vento.tique()
		if tt < 0.0:
			continue
		var cor := at.corpo
		var alvo: Vector3 = cor.global_transform * cor._p[0].lerp(cor._p[2], 0.35) if not cor.solto else cor.pts[0]
		var fr := s.frente; fr.y = 0.0; fr = fr.normalized()
		var la := fr.cross(Vector3.UP)
		if la.z < 0.0: la = -la
		var dir := la
		match a["cam"]:
			"frente": dir = (fr + la * 0.35).normalized()
			"costas": dir = (-fr + la * 0.35).normalized()
			"cima": dir = (Vector3.UP * 2.0 + la).normalized()
		var d := float(a["dist"]) if float(a["dist"]) > 0.0 else (3.3 if e in ["surf", "sobe", "ar", "tubo", "terra", "corre", "senta", "festa"] else 3.6)
		cam.fov = 38
		cam.global_position = alvo + dir * d + Vector3(0, 0.35 if e != "mergulho" else 0.2, 0)
		if e in ["rema", "nado", "boia"]:
			cam.global_position.y = alvo.y + 1.2
		elif e != "mergulho":
			cam.global_position.y = maxf(cam.global_position.y, mar.altura_em(cam.global_position.x, cam.global_position.z) + 0.3)
		cam.look_at(alvo)
		if e == "mergulho" and not m.submerso:
			m.submergir(true)
		elif e != "mergulho" and m.submerso:
			m.submergir(false)
		get_viewport().disable_3d = false
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if im.get_width() != L:
			im.resize(L, L)
		folha.blit_rect(im, Rect2i(0, 0, L, L), Vector2i((k % cols) * L, (k / cols) * L))
		k += 1
	folha.save_jpg("%s/%s%s_%s.jpg" % [a["out"], a["tag"], e, a["cam"]], 0.9)
	print("foto %s/%s%s_%s.jpg" % [a["out"], a["tag"], e, a["cam"]])
