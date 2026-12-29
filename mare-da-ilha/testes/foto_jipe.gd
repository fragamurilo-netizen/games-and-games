extends Node
## Fotos do jipe andando: --pico=ID --hora= --out=DIR --qualidade=N --cena=areia|agua|estrada|vaga
## Uma ou mais cenas por abertura, separadas por vírgula. Anda alguns segundos de verdade antes de cada foto.
var m: Mundo
var j: Jipe
var at: Atleta
var su: Surfista
var cam: Camera3D

func _ready() -> void:
	var a := {"pico": "noronha", "out": "/tmp", "cena": "areia", "hora": ""}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	if a.has("qualidade"):
		Perfil.d["qualidade"] = int(a["qualidade"])
	if a["cena"] == "jogo":
		await _no_jogo(a)
		return
	var pico := Dados.pico(a["pico"]).duplicate(true)
	(pico["cenario"] as Dictionary)["banhistas"] = int(a.get("gente", "0"))
	m = Mundo.new(); add_child(m)
	m.montar(pico, {"hora": float(a["hora"])} if a["hora"] != "" else {})
	cam = Camera3D.new(); add_child(cam); cam.far = 9000; cam.near = 0.05; cam.current = true
	m.set_process(false)
	get_viewport().disable_3d = true
	j = m.cenario.jipes[0]
	j.freio_mao = false
	var f := Dados.surfista("")
	var pr: Dictionary = f.get("prancha", {"comprimento": 1.83, "largura": 0.475, "volume": 28.0})
	su = Surfista.new(); add_child(su); su.montar(m.mar, f, pr)
	at = Atleta.new(); add_child(at); at.montar(su, f, pr)
	for i in 160:
		m.mar.avancar(0.05)
	for c in str(a["cena"]).split(","):
		var lado := float(m.mar.lado)
		var vaga := m.cenario.vaga
		j.modo = Jipe.JOGADOR; j.freio_mao = false; at.carona = j
		match c:
			"vaga":
				j.modo = Jipe.PARADO; at.carona = null; at.visible = false
				await _anda(0.5, 0.0, 0.0)
				await _foto(a, c, vaga + Vector3(-3.6, 1.5, -4.6), vaga + Vector3(0.2, 0.7, 0), 52)
				at.visible = true
			"estrada":
				var b: Jipe = m.cenario.jipes[-1]
				await _anda(4.0, 0.0, 0.0, b)
				var fr := Vector3(sin(b.rumo), 0, cos(b.rumo)); var l := Vector3(fr.z, 0, -fr.x)
				await _foto(a, c, b.pos + fr * 6.0 + l * 3.4 + Vector3(0, 1.5, 0), b.pos + Vector3(0, 0.9, 0), 50)
			"agua":
				var z := m.mar.praia_z(20.0 * lado) - 0.5
				j.por(20.0 * lado, z, PI * 0.5)
				await _anda(3.5, 0.6, 0.0)
				await _foto(a, c, j.pos + Vector3(4.6, 1.3, 3.4), j.pos + Vector3(0, 0.8, 0), 55)
			_:
				j.por(-12.0, m.mar.praia_z(-12.0) + m.mar.linha_alta + 3.0, PI * 0.5)
				await _anda(3.6, 0.7, 0.0)
				await _anda(1.6, 0.4, 0.8)
				var fr := Vector3(sin(j.rumo), 0, cos(j.rumo)); var l := Vector3(fr.z, 0, -fr.x)
				await _foto(a, "atras", j.pos - fr * 6.5 + Vector3(0, 2.4, 0), j.pos + fr * 2.0 + Vector3(0, 0.9, 0), 62)
				await _foto(a, "frente", j.pos + fr * 4.6 + l * 2.8 + Vector3(0, 1.3, 0), j.pos + Vector3(0, 0.95, 0), 50)
				await _foto(a, "motorista", j.pos + l * 2.3 + fr * 1.7 + Vector3(0, 1.75, 0), j.transform * (Jipe.BANCO + Vector3(0, 0.75, 0.1)), 48)
				await _foto(a, "rastro", j.pos - fr * 2.6 + l * 1.9 + Vector3(0, 1.3, 0), j.pos - fr * 4.8 - l * 0.4, 58)
	get_tree().quit()


## O jogo inteiro, com placar e câmera de jogador: entra no jipe pela tecla e dirige pelas teclas.
func _no_jogo(a: Dictionary) -> void:
	get_viewport().scaling_3d_scale = 0.25
	var g := Jogo.new(); add_child(g)
	await get_tree().process_frame
	await g.jogar({"modo": "livre", "pico": a["pico"], "cond": {}, "rivais": [], "comeca": "praia"})
	var se := g.se
	var jp: Jipe = se.mundo.cenario.jipes[0]
	se.eu.por(jp.porta(), Vector3(0, 0, 1), Surfista.TERRA)
	var passos := [[0.5, "a_pe"], [0.8, "entrou"], [2.5, "dirigindo"], [0.3, "olhos"]]
	for p: Array in passos:
		match p[1]:
			"entrou": g._usar()
			"dirigindo": Input.action_press("cima")
			"olhos":
				se.cam.modo = Cinegrafista.PRIMEIRA
		for k in int(float(p[0]) * 25.0):
			await get_tree().process_frame
		get_viewport().scaling_3d_scale = 1.0
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var f := "%s/jipe_jogo_%s.png" % [a["out"], p[1]]
		get_viewport().get_texture().get_image().save_png(f)
		print("foto ", f)
		get_viewport().scaling_3d_scale = 0.25
	Input.action_release("cima")
	get_tree().quit()


func _anda(seg: float, acel: float, vira: float, olha: Jipe = null) -> void:
	var o := j if olha == null else olha
	var t := 0.0
	while t < seg:
		cam.position = o.pos + Vector3(0, 2.5, 5.0)
		m.mar.foco = o.pos
		m.mar.avancar(0.04)
		if j.modo == Jipe.JOGADOR:
			j.acelera = acel; j.vira = vira
			j.passo(0.04)
		su.estado = Surfista.TERRA; su.na_mao = true
		su.pos = j.pos
		at.passo(0.04)
		m._anda_praia()
		m.viver(0.04)
		m.mar.varrido.passo()
		t += 0.04
		if seg - t < 0.6:                        # poeira só nasce com o desenho ligado
			get_viewport().scaling_3d_scale = 0.25; get_viewport().disable_3d = false
		await get_tree().process_frame
	get_viewport().scaling_3d_scale = 1.0; get_viewport().disable_3d = true
	print("jipe: areia ", m.areia.ligado, " centro ", m.areia.centro, " pos ", o.pos, " fila ", m.areia._fila.size())
	print("jipe: vel %.1f arf %.2f rol %.2f alt %.2f solo %s fundo %.2f" % [o.vel.length(), o._arf, o._rol, o.pos.y - o.chao(o.pos.x, o.pos.z), o.solo, o.fundo])


func _foto(a: Dictionary, nome: String, de: Vector3, para: Vector3, fv: float) -> void:
	cam.fov = fv; cam.position = de
	cam.position.y = maxf(de.y, m.mar.chao(de.x, de.z) + 0.5)
	cam.look_at(para)
	get_viewport().disable_3d = false
	m.viver(0.0)
	for k in 4:
		m.tempo.passo(0.02, cam, false, 0.0)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var f := "%s/jipe_%s_%s%s.png" % [a["out"], a["pico"], nome, str(a.get("tag", ""))]
	get_viewport().get_texture().get_image().save_png(f)
	print("foto ", f)
	get_viewport().disable_3d = true
