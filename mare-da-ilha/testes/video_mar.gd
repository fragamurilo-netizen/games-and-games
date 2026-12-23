extends Node
## Vídeo do mar, quadro a quadro: --tomada=drone|lado|frente|tubo|areia --seg=6 --fps=30 --out=DIR --ini=0 --fim=-1 --vel=1
var a := {"pico": "pipeline", "out": "/tmp/v", "tomada": "lado", "seg": "6", "fps": "30", "hora": "", "vel": "1", "t": "-1.5", "x": "6", "ini": "0", "fim": "-1", "pula": "1", "q": "0.93"}
var mar: Mar
var alvo: Mar.Onda


## Onde o lábio toca a água nesta onda (contínuo).
func _toque(p_alvo := 1.0) -> float:
	var l := float(mar.lado)
	var k := 0.0      # o pico abre em x = 0 e corre para os dois lados
	if mar.estado(alvo, 0.0).p < p_alvo:
		return 0.0
	while k < 260.0:
		if mar.estado(alvo, k * l).p < p_alvo:
			var lo := k - 1.0; var hi := k
			for i in 12:
				var m := (lo + hi) * 0.5
				if mar.estado(alvo, m * l).p < p_alvo: hi = m
				else: lo = m
			return hi * l
		k += 1.0
	return k * l


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var m := Mundo.new()
	add_child(m)
	var c := {}
	if a["hora"] != "":
		c["hora"] = float(a["hora"])
	for k: String in ["altura", "vento", "nuvens"]:
		if a.has(k):
			c[k] = float(a[k])
	m.montar(Dados.pico(a["pico"]), c)
	mar = m.mar
	get_viewport().scaling_3d_scale = 0.1
	# primeira onda de série do sorteio fixo, no instante em que o lábio toca a água em x = x_ini
	for i in 4000:
		mar.avancar(0.25)
		for o in mar.ondas:
			if o.serie and mar.t - o.chegada > -8.0 and mar.t - o.chegada < -7.0:
				alvo = o
		if alvo != null:
			break
	for i in 400:
		if _toque() * mar.lado > float(a["x"]):
			break
		mar.avancar(0.05)
	print("onda H ", mar.estado(alvo, 0.0).H, " quebrou em ", mar.t - alvo.chegada, " toque ", _toque())
	var l := float(mar.lado)
	var dt := float(a["vel"]) / float(a["fps"])
	var n := int(float(a["seg"]) * float(a["fps"]))
	var ini := int(a["ini"]); var fim := int(a["fim"]) if int(a["fim"]) > 0 else n
	mar.t += float(a["t"]) + ini * dt
	# aquece as partículas até o quadro inicial
	var aq := 45
	mar.t -= aq * dt
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 9000; cam.near = 0.05; cam.current = true
	DirAccess.make_dir_recursive_absolute(a["out"])
	var x0 := 0.0
	var t0 := Time.get_ticks_msec()
	# primeira passada: obriga a placa a compilar tudo que aparece com a onda quebrada
	mar.t += aq * dt; mar.foco = Vector3(_toque(), 0, alvo.zc)
	cam.position = Vector3(_toque() + l * 14, 2, alvo.zc + 9); cam.look_at(Vector3(_toque(), 1, alvo.zc))
	for i in 40:
		mar.avancar(0.0)
		await get_tree().process_frame
	for i in int(a.get("espera", "6")) * 10:
		OS.delay_msec(100)
	for i in 3:
		await get_tree().process_frame
	mar.t -= aq * dt
	for k in range(ini - aq, fim):
		mar.avancar(dt)
		var s := k * dt
		var xb := _toque()
		var H := maxf(mar.estado(alvo, xb).H, 1.0)
		mar.foco = Vector3(xb, 0, alvo.zc)
		match a["tomada"]:
			"lado":   # fotógrafo dentro da água, no canal, com lente de 35 mm
				cam.fov = 46; cam.position = Vector3(xb + l * 13.5, 1.15 + 0.12 * sin(s * 1.3), alvo.zc + 9.0); cam.look_at(Vector3(xb + l * 0.5, H * 0.34, alvo.zc + 1.8))
			"frente": # na cara da onda, lente de 85 mm vista da praia
				cam.fov = 11; cam.position = Vector3(l * 26, 3.4, 16); cam.look_at(Vector3(xb + l * 5, H * 0.12, alvo.zc))
			"baixo":  # olhando o lábio cair de perto
				cam.fov = 62; cam.position = Vector3(xb + l * 6.0, 0.7, alvo.zc + 7.5); cam.look_at(Vector3(xb - l * 0.5, H * 0.32, alvo.zc + 1.0))
			"tubo":
				var x := _toque(1.10) - l * 0.2
				var e := mar.estado(alvo, x)
				var c2 := mar.ponto(alvo, x, 135.0, e).lerp(mar.ponto(alvo, x, 94.0, e), 0.45)
				cam.fov = 80; cam.position = Vector3(x, c2.y - 0.1, c2.z); cam.look_at(cam.position + Vector3(l * 10, -0.4 + 0.2 * sin(s * 1.7), 2.0))
			"dia":    # o dia passando: da tarde ao anoitecer
				m.luz(lerpf(float(a.get("de", "16.4")), float(a.get("ate", "18.7")), clampf(float(k - ini) / maxf(n, 1), 0.0, 1.0)))
				cam.fov = 64; cam.position = Vector3(l * 8, 3.4, 12); cam.rotation = Vector3(deg_to_rad(11), deg_to_rad(float(a.get("rumo", "38"))), 0)
			"areia":
				var zs := mar.praia_z(0)
				cam.fov = 58; cam.position = Vector3(0, mar.chao(0, zs + 13) + 1.6, zs + 13); cam.look_at(Vector3(l * 14, 0.2, zs - 40))
			"drone":
				if k == ini - aq: x0 = xb
				cam.fov = 52; cam.position = Vector3(lerpf(x0, xb, 0.7) + l * 34, 20 - s * 0.7, alvo.zc + 40); cam.look_at(Vector3(xb + l * 2, 0, alvo.zc - 6))
		get_viewport().scaling_3d_scale = 1.0 if k >= ini - 1 else 0.1   # aquecimento das partículas em tamanho mínimo
		await get_tree().process_frame
		if k >= ini and (k - ini) % int(a["pula"]) == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [a["out"], k], float(a["q"]))
	print(a["tomada"], " ", fim - ini, " quadros em ", Time.get_ticks_msec() - t0, " ms")
	get_tree().quit()
