extends Node
## Fotos da água na areia: --pico=ID --out=DIR --t=12,14,16 --cam=baixa,lado,pes,alto --hora= --altura=
func _ready() -> void:
	var a := {"pico": "noronha", "out": "/tmp", "cam": "baixa", "t": "14,16,18,20", "hora": "", "altura": "", "tag": "praia", "relatorio": "0"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	if a.has("qualidade"):
		Perfil.d["qualidade"] = int(a["qualidade"])
	var c := {}
	for k: String in ["hora", "altura", "chuva"]:
		if str(a.get(k, "")) != "":
			c[k] = float(a[k])
	var m := Mundo.new()
	add_child(m)
	var pico := Dados.pico(a["pico"])
	if a.has("sem_gente"):                    # abre bem mais depressa
		pico = pico.duplicate(true)
		(pico["cenario"] as Dictionary)["banhistas"] = 0
	m.montar(pico, c)
	var mar := m.mar
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 9000; cam.near = 0.04; cam.current = true
	var zs := mar.praia_z(0)
	mar.foco = Vector3(0, 0, zs)
	cam.position = Vector3(0, 2, zs + 8)
	m.set_process(false)
	get_viewport().disable_3d = true
	# pessoa andando de lado na areia: pegadas de verdade no mapa
	m._anda_praia()
	for k in 26:
		var x := -3.0 + k * 0.36
		var z := zs + mar.linha_alta - 2.2 + k * 0.17
		if k < 26:
			m.areia.pisar(Vector3(x + (0.05 if k % 2 == 0 else -0.05), 0, z + (0.08 if k % 2 == 0 else -0.08)), 1.15 + 0.12 * (1.0 if k % 2 == 0 else -1.0), k % 2 == 1)
	if a.has("sem_agua"):
		mar.malha.visible = false
	if a.has("sem_sombra"):
		m.sol.shadow_enabled = false
	if a.has("sem_fina"):
		m._fina.scale = Vector3.ZERO
	var su: Surfista = null
	var at: Atleta = null
	if a.has("gente"):
		var f := Dados.surfista("")
		var pr: Dictionary = f.get("prancha", {"comprimento": 1.83, "largura": 0.475, "volume": 28.0})
		su = Surfista.new(); add_child(su); su.montar(mar, f, pr)
		at = Atleta.new(); add_child(at); at.montar(su, f, pr)
		su.na_mao = a["gente"] == "prancha"
	var agora := 0.0
	for ts: String in str(a["t"]).split(","):
		var ate := float(ts)
		if su != null:
			var x0 := 1.0 - 1.5 * minf(ate - agora, 6.0)
			su.por(Vector3(x0, 0, mar.praia_z(x0) + mar.linha_alta + float(a.get("faixa", "-1.6"))), Vector3(1, 0, 0), Surfista.TERRA)
			su.longe = a["gente"] != "prancha"
		while agora < ate:
			for k in 6:
				mar.avancar(0.05)
				if su != null and ate - agora < 6.0:
					for h in 4:
						var frz := mar.praia_z(su.pos.x + 0.5) - mar.praia_z(su.pos.x - 0.5)
						su.cmd.andar = Vector2(1, frz).normalized() * 0.86
						su.cmd.correr = a.has("corre")
						su.passo(0.0125)
						at.passo(0.0125)
						Vento.tique()
				m.viver(0.05)
				mar.varrido.passo()
				agora += 0.05
			await get_tree().process_frame
		if a["relatorio"] != "0":
			var li := ""
			for s in range(-13, 16, 1):
				var q := mar.varrido.em(2.0, s)
				li += "%d:%.2f/%.1f " % [s, q.x, q.w]
			print("t %.1f " % agora, li)
			if a["relatorio"] == "2":
				continue
		get_viewport().disable_3d = false
		# --vistas=x,r,h>x,r,h;x,r,h>x,r,h  várias fotos "olha" numa abertura só (h = acima do chão)
		var vistas := str(a.get("vistas", "")).split(";", false)
		var cams := str(a["cam"]).split(",")
		if not vistas.is_empty():
			cams = PackedStringArray()
			for i in vistas.size():
				cams.append("olha")
		for iv in cams.size():
			var q := cams[iv]
			if not vistas.is_empty():
				if vistas[iv].begins_with("casa"):      # casaN,lado,altura,distância da varanda: olha a casa N de frente
					var n4 := vistas[iv].substr(4).split(",")
					if int(n4[0]) >= m.cenario.casas.size():
						continue
					var no: Node3D = m.cenario.casas[int(n4[0])]
					cam.fov = float(a.get("fov", "60"))
					cam.position = no.transform * Vector3(float(n4[1]), float(n4[2]), -float(no.get_meta("d")) * 0.5 - float(n4[3]))
					cam.look_at(no.transform * Vector3(0, 1.9, -float(no.get_meta("d")) * 0.3))
					q = "casa"
				else:
					a["de"] = vistas[iv].get_slice(">", 0); a["para"] = vistas[iv].get_slice(">", 1)
			var ya := mar.linha_alta
			match q:
				"baixa":
					cam.fov = 62; cam.position = Vector3(-4, mar.chao(-4, zs + ya + 3.0) + 1.15, zs + ya + 3.0); cam.look_at(Vector3(5, 0.0, zs - 1.0))
				"lado":
					cam.fov = 55; cam.position = Vector3(-9, mar.chao(-9, zs + 3.0) + 1.5, zs + 3.0); cam.look_at(Vector3(9, 0.25, zs + 3.5))
				"pes":
					cam.fov = 50; cam.position = Vector3(1.0, mar.chao(1.0, zs + ya + 1.6) + 0.75, zs + ya + 1.6); cam.look_at(Vector3(2.6, mar.chao(2.6, zs + ya - 0.2), zs + ya - 0.2))
				"anda":
					var fo := su.pos
					cam.fov = 42; cam.position = fo + Vector3(1.9, 0, 2.3); cam.position.y = mar.chao(cam.position.x, cam.position.z) + 1.25; cam.look_at(fo + Vector3(-0.35, 0.72, 0))
				"rastro":
					var fo := su.pos
					cam.fov = 48; cam.position = fo + Vector3(-1.6, 0, 1.0); cam.position.y = mar.chao(cam.position.x, cam.position.z) + 0.75; cam.look_at(fo + Vector3(0.3, 0.12, -0.1))
				"povo":
					var x := m.cenario.vivos.meio + float(a.get("px", "-10"))
					cam.fov = 58; cam.position = Vector3(x, mar.chao(x, zs + ya + 7.0) + 1.65, mar.praia_z(x) + ya + 7.0); cam.look_at(Vector3(x + 14, 0.9, mar.praia_z(x + 14) + ya - 1.0))
				"quem":
					var g: GentePraia.Pessoa = null
					for h in m.cenario.vivos.gente:
						if h.papel == str(a.get("quem", "frescobol")): g = h
					var o := g.no.position
					cam.fov = 46; cam.position = o + Vector3(2.6, 1.5, 2.8); cam.look_at(o + Vector3(-0.5, 0.8, 0))
				"olha":       # --de=x,r,h --para=x,r,h (r = metros da linha da praia, h = acima do chão)
					var pt := func(k: String) -> Vector3:
						var q3 := str(a[k]).split(",")
						var o3 := m.cenario._chao(float(q3[0]), float(q3[1]))
						return o3 + Vector3(0, float(q3[2]), 0)
					cam.fov = float(a.get("fov", "60")); cam.position = pt.call("de"); cam.look_at(pt.call("para"))
				"seca":
					cam.fov = 55; cam.position = Vector3(-2.0, mar.chao(-2, zs + ya + 9.0) + 1.0, zs + ya + 9.0); cam.look_at(Vector3(3, mar.chao(3, zs + ya + 4), zs + ya + 4.0))
				"alto":
					cam.fov = 60; cam.position = Vector3(0, 16, zs + 14); cam.look_at(Vector3(4, 0, zs + 1))
			m._anda_praia()
			m.viver(0.0)
			for k in 3:
				m.tempo.passo(0.02, cam, false, 0.0)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var f := "%s/%s_%s_%s_%s.png" % [a["out"], a["tag"], a["pico"], q + (str(iv) if not vistas.is_empty() else ""), ts]
			get_viewport().get_texture().get_image().save_png(f)
			print("foto ", f)
		get_viewport().disable_3d = true
	if a.has("mapa"):
		var d := m.areia._rd.texture_get_data(m.areia._imgs[m.areia._qual], 0).to_float32_array()
		var im := Image.create_empty(1024, 1024, false, Image.FORMAT_L8)
		for i in d.size():
			im.set_pixel(i % 1024, i / 1024, Color.from_hsv(0, 0, clampf(0.5 + d[i] * 12.0, 0, 1)))
		im.get_region(Rect2i(312, 312, 400, 400)).save_png(a["out"] + "/mapa.png")
	get_tree().quit()
