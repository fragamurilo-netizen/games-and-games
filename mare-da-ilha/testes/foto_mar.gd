extends Node
## Fotos do mar: --pico=ID --out=DIR --cam=lado,tubo,praia,drone --t=segundos --hora=
func _ready() -> void:
	var a := {"pico": "pipeline", "out": "/tmp", "cam": "lado,frente,tubo,praia,drone", "t": "0", "hora": "", "tag": ""}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var t0 := Time.get_ticks_msec()
	var m := Mundo.new()
	add_child(m)
	var c := {"festa": true}
	if a["hora"] != "":
		c["hora"] = float(a["hora"])
	if a.has("chuva"):
		c["chuva"] = float(a["chuva"])
	m.montar(Dados.pico(a["pico"]), c)
	print("montou em ", Time.get_ticks_msec() - t0)
	# acha uma onda de série e espera ela abrir
	var mar := m.mar
	var alvo: Mar.Onda = null
	for i in 4000:
		mar.avancar(0.25)
		for o in mar.ondas:
			if o.serie and absf(mar.t - o.chegada - 6.0 - float(a["t"])) < 0.13:
				alvo = o
		if alvo != null:
			break
	var tr := mar.t - alvo.chegada
	# ponto onde o lábio está tocando
	var xb := 0.0
	for k in 200:
		var x := k * mar.lado
		if mar.estado(alvo, x).p < 1.0:
			xb = x
			break
	var l := mar.lado
	print("onda ", alvo.id, " tr ", tr, " xb ", xb, " zc ", alvo.zc, " H ", mar.estado(alvo, xb).H)
	if a.has("sem_spray"):
		m.spray.visible = false
	if a.has("dbg"):
		mar.mat.set_shader_parameter("dbg", float(a["dbg"]))
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 9000
	cam.near = 0.05
	cam.current = true
	for q: String in str(a["cam"]).split(","):
		var H := mar.estado(alvo, xb).H
		match q:
			"lado":
				cam.fov = 45; cam.position = Vector3(xb + l * 22, 1.6, alvo.zc + 10); cam.look_at(Vector3(xb, H * 0.35, alvo.zc))
			"mancha":
				cam.fov = 16; cam.position = Vector3(xb + l * (12.0 + H * 3.2), 1.0 + H * 0.60, alvo.zc + 4 + H * 1.5); cam.look_at(Vector3(xb - l * 5, H * 0.62, alvo.zc + 1.0))
			"impacto":
				cam.fov = 26; cam.position = Vector3(xb + l * 14, 2.6, alvo.zc + 14); cam.look_at(Vector3(xb - l * 8, H * 0.45, alvo.zc + 2))
			"cartao":
				cam.fov = 50; cam.position = Vector3(xb + l * (9.0 + H * 4.2), 1.0 + H * 0.55, alvo.zc + 3 + H * 1.4); cam.look_at(Vector3(xb - l * 6, H * 0.62, alvo.zc + 4 + H * 1.6))
			"cartaz":
				# o cartão do menu: a onda de um lado e a terra do lugar do outro
				cam.fov = float(a.get("fov", "60")); cam.position = Vector3(xb + l * (9.0 + H * 2.7), 1.0 + H * 0.55, alvo.zc + 4 + H * 1.6); cam.look_at(Vector3(xb - l * 14, 1.2 + H * 0.70, alvo.zc + H * 1.5 + float(a.get("terra", "8"))))
			"frente":
				cam.fov = 40; cam.position = Vector3(xb + l * 8, 2.2, alvo.zc + 24); cam.look_at(Vector3(xb + l * 4, H * 0.3, alvo.zc))
			"espuma":
				var x := -l * 14.0
				cam.fov = 60; cam.position = Vector3(x, 1.4, alvo.zc + H * 2.0 + 9.0); cam.look_at(Vector3(x + l * 3.0, H * 0.35, alvo.zc))
			"espuma_praia":
				var zs := mar.praia_z(0)
				cam.fov = 40; cam.position = Vector3(-l * 20, mar.chao(-l * 20, zs + 12) + 1.7, zs + 12); cam.look_at(Vector3(-l * 14, 1.4, alvo.zc))
			"tubo":
				var x := xb - l * 0.6
				var e := mar.estado(alvo, x)
				var pa := mar.ponto(alvo, x, 135.0, e)
				var pb := mar.ponto(alvo, x, 94.0, e)
				var c2 := pa.lerp(pb, 0.45)
				cam.fov = 86; cam.position = Vector3(x, c2.y - 0.1, c2.z); cam.look_at(cam.position + Vector3(l * 10, -0.4, 2.2))
			"praia":
				var zs := mar.praia_z(0)
				cam.fov = 14; cam.position = Vector3(20 * l, mar.chao(20 * l, zs + 24) + 1.9, zs + 24); cam.look_at(Vector3(xb + l * 4, 1.0, alvo.zc))
			"areia":
				var zs := mar.praia_z(0)
				cam.fov = 60; cam.position = Vector3(0, mar.chao(0, zs + 16) + 1.7, zs + 16); cam.look_at(Vector3(xb * 0.6, 0.0, alvo.zc))
			"cena":
				var x := l * 62.0
				var zs := mar.praia_z(x)
				cam.fov = 62; cam.position = Vector3(x, mar.chao(x, zs + 20) + 2.2, zs + 18); cam.look_at(Vector3(-l * 40, 5.0, zs + 40))
			"vila":
				var zs := mar.praia_z(0)
				cam.fov = 58; cam.position = Vector3(-l * 32, mar.chao(-l * 32, zs + 26) + 1.9, zs + 26); cam.look_at(Vector3(-l * 42, 5.0, zs + 60))
			"terra":
				cam.fov = 64; cam.position = Vector3(l * 40, 9.0, alvo.zc - 60); cam.look_at(Vector3(-l * 10, 26.0, 200))
			"fundo":
				cam.fov = 80; cam.position = Vector3(xb + l * 12, mar.altura_em(xb + l * 12, alvo.zc + 13) - 0.9, alvo.zc + 13); cam.look_at(Vector3(xb + l * 2, 0.9, alvo.zc))
			"canal":
				var x := l * minf(float(mar.pico.get("alcance", 100)), 150.0) * 0.62
				cam.fov = 52; cam.position = Vector3(x, 3.2, mar.z_pico + 6); cam.look_at(Vector3(-l * 30, 9.0, mar.z_pico + 120))
			"direita":
				cam.fov = 66; cam.position = Vector3(20, 6.0, mar.z_pico - 30); cam.look_at(Vector3(-260, 22.0, 0))
			"esquerda":
				cam.fov = 66; cam.position = Vector3(-20, 6.0, mar.z_pico - 30); cam.look_at(Vector3(300, 14.0, 40))
			"barcos":
				var x := l * (minf(float(mar.pico.get("alcance", 100)), 150.0) + 40.0)
				cam.fov = 58; cam.position = Vector3(x - l * 34, 3.5, mar.z_pico - 8); cam.look_at(Vector3(x, 1.0, mar.z_pico + 30))
			"alto":
				cam.fov = 40; cam.position = Vector3(-250, 62.0, 20); cam.look_at(Vector3(xb - 30, 4.0, alvo.zc))
			"drone":
				cam.fov = 60; cam.position = Vector3(xb + l * 20, 34, alvo.zc + 55); cam.look_at(Vector3(xb - l * 4, 0, alvo.zc - 14))
		mar.foco = Vector3(xb, 0, alvo.zc)
		mar.t -= 1.2
		for k in (14 if a.get("rapido", "0") == "0" else 4):
			mar.avancar(1.2 / (14 if a.get('rapido', '0') == '0' else 4))
			m.tempo.passo(0.1, cam, q == "fundo", 0.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s%s_%s.png" % [a["out"], a["pico"], a["tag"], q])
		print(q, " ", Time.get_ticks_msec() - t0)
	get_tree().quit()
