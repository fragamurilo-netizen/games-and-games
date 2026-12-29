extends Node
## Fotos da natação pelo momento da prova, não pelo relógio. Uma prova após a outra no mesmo processo.
## --ev=50livre,100costas --quando="voo/0/0.3,sub/0/0.8,nado/0/20,nado/0/20/lado,vira/1/0.4,rapido/0/3,escala/0/1" --out=/tmp/x
## Cada foto é modo/volta/valor[/lente]: valor é o metro da volta no nado e o tempo do gesto nos outros modos; estados
## (escala, plano, prontos, entre) contam segundos. Lente: vazio = a da transmissão, "lado", "frente", "sub", "cima".
var hud: Hud


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Gfx.apply(int(a.get("nivel", 2)))
	if OS.get_cmdline_user_args().has("--sem3d"):
		# só o placar sobre um fundo liso: muitas telas por minuto
		get_viewport().disable_3d = true
		RenderingServer.set_default_clear_color(Color("#3f8fae"))
		Cast.stub = true
	for id in str(a["ev"]).split(","):
		await _run(id, a)
	OS.kill(OS.get_process_id())


func _run(id: String, a: Dictionary) -> void:
	var ev := Roster.event(id)
	Sport.draw_anim = false
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	if Gfx.at(Gfx.ALTA) and not Cast.stub:
		s.add_child(Gfx.broadcast_grade())
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	var sd := int(a.get("sd", 1))
	s.setup(ev, Roster.make(ev, str(a.get("pais", "BRA")), sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	Sport.draw_anim = not Cast.stub
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	Ctl.bot_gain = 9.0
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var shots := Array(str(a["quando"]).split(","))
	var k := 0
	var est := ""
	var est_t := 0.0
	var tt := 0.0
	var visto := -1
	while not fim[0] and k < shots.size() and tt < 500.0:
		if not (s.get("run") as Array).is_empty():
			var rr: Dictionary = (s.get("run") as Array)[s.me]
			var qq := str(shots[k]).split("/")
			var lp := int(rr["lap"])
			# passou o momento: foto perdida; longe dele, o corpo nem precisa mexer
			if lp > int(qq[1]) + (1 if qq[0] == "vira" else 0) or (est != qq[0] and visto == k):
				print("perdida ", shots[k])
				k += 1
				continue
			if est == qq[0] and lp >= int(qq[1]):
				visto = k
			var d0 := float(rr["s"]) - lp * 50.0
			var perto: bool = lp == int(qq[1]) and (qq[0] not in ["nado", "fim"] or d0 > (float(qq[2]) if qq[0] == "nado" else 50.0) - 6.0)
			Sport.draw_anim = not Cast.stub and (str(s.get("state")) != "prova" or perto or (lp == int(qq[1]) - 1 and qq[0] != "nado" and d0 > 43.0))
		s.advance(1.0 / 60.0, true)
		tt += 1.0 / 60.0
		if s.phase == "intro" or (s.get("run") as Array).is_empty():
			hud._process(1.0 / 60.0)
			continue
		var r: Dictionary = (s.get("run") as Array)[s.me]
		var agora: String = s.get("state")
		if agora == "prova":
			agora = "rapido" if bool(s.get("rapido")) else str(r["mode"])
		if agora != est:
			est = agora
			est_t = 0.0
		est_t += 1.0 / 60.0
		var q := str(shots[k]).split("/")
		var v := est_t
		if agora == "nado":
			v = float(r["s"]) - int(r["lap"]) * 50.0
		hud._process(1.0 / 60.0)
		if q[0] == "alerta" and agora == "rapido" and not (s.get("alerta") as Dictionary).is_empty():
			agora = "alerta"       # um rival atacou durante as voltas aceleradas
		if agora == q[0] and int(r["lap"]) >= int(q[1]) and v >= float(q[2]):
			var c2: Camera3D = null
			if q.size() > 3 and q[3] != "hud":
				var w: Athlete = s.call("nad", s.me)
				var p := w.bone_pos(preload("res://scripts/athlete/bones.gd").RAIZ)
				c2 = Camera3D.new()
				add_child(c2)
				var d := float(s.call("_dir", int(r["lap"])))
				var off: Vector3 = {"lado": Vector3(0, 0.7, 3.4), "frente": Vector3(3.2 * d, 0.9, 1.2), "sub": Vector3(0.4 * d, -0.9, 2.6), "cima": Vector3(0, 3.6, 0.6), "tras": Vector3(-3.0 * d, 1.1, 1.4)}[q[3]]
				c2.position = p + off
				c2.look_at(p + Vector3(0.25 * d, 0, 0))
				c2.fov = 40
				c2.make_current()
				if q[3] == "sub":
					s.call("_olha")
				hud.visible = false
			for z in 14 if Cast.stub else 3:
				hud.queue_redraw()
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%d_%s.jpg" % [a.get("out", "/tmp/n"), id, k, "_".join(q).replace(".", "")], 0.88)
			print("foto %s %s aos %.1f s" % [id, "/".join(q), s.t])
			hud.visible = true
			if c2 != null:
				c2.queue_free()
				s.cam.make_current()
			k += 1
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
