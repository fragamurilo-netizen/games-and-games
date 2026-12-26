extends Node
## Fotografa a transmissão de uma prova: abertura, vinheta, replays e plano do vencedor. O robô joga.
## --ev=ID[,ID] --sd=1 --out=/tmp/c [--so=abre,replay,vencedor] [--dur=0|1|2] [--q=0 a 4] [--quadros=5 grava um .jpg a cada N quadros, para vídeo]
## --t=2.6,4,6 escolhe os instantes dentro do primeiro estado de --so e acaba depois deles
## --video: roda a prova inteira quadro a quadro, para o Godot gravar com imagem e som (tools/video.sh). --escala=0.5 pesa menos sem placa de vídeo
## Com --seco não fotografa: só confere que tudo começa e acaba, e que o resultado é igual ao da prova sem transmissão.
var a := {}
var hud: Hud
var g: Node


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and not s.begins_with("--tool"):
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1) if "=" in s else "1"
	Save.dry = true
	TvCam.mode = 0
	if a.has("dur"):
		Save.d["opcoes"]["dur"] = int(a["dur"])
	add_child(Sfx.new())
	if a.has("q"):
		Gfx.apply(int(a["q"]))
	var bad := 0
	for id in str(a.get("ev", "100m")).split(","):
		if a.has("seco"):
			var r0 := await _run(id, false)
			var r1 := await _run(id, not a.has("base"))     # --base compara a prova com ela mesma
			var ok := r0 == r1 and r1 != ""
			bad += 0 if ok else 1
			print("%s %s  %s" % ["OK " if ok else "FALHOU", id, r1 if ok else "%s  x  %s" % [r0, r1]])
		else:
			await _run(id, true)
	if a.has("seco"):
		get_tree().quit(bad)
	elif not a.has("video"):
		OS.kill(OS.get_process_id())


func _run(id: String, cine: bool) -> String:
	var ev := Roster.event(id)
	var sd := int(a.get("sd", 1))
	var foto := not a.has("seco")
	Sport.draw_anim = true      # o corpo animado também mexe em alguns lances: a única diferença testada é a transmissão
	Diretor.force = cine
	Cast.stub = not foto
	seed(sd)
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.dif = 1
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if a.has("video"):
		get_viewport().scaling_3d_scale = float(a.get("escala", 1.0))
	Ctl.clear()
	Ctl.bot_on = true
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	var only: PackedStringArray = str(a.get("so", "abre,replay,vencedor")).split(",")
	var k := 0
	var n := 0
	var last := ""
	var at := 0.0
	var mx := 0.0
	var reps := 0
	var out := str(a.get("out", "/tmp/c"))
	var every := int(a.get("quadros", 0))
	var us := Time.get_ticks_msec()
	while res[0] == null and n < 60 * 1500:
		n += 1
		if foto and n % 60 == 0 and OS.has_environment("MS"):
			print("  passo %d estado %s: %d ms por passo" % [n, s.cine.estado, (Time.get_ticks_msec() - us) / 60])
			us = Time.get_ticks_msec()
		if a.has("video"):
			if n % 2 == 0:
				await get_tree().process_frame
				Cloth.tick()
			hud.visible = not s.cine.no_ar()
			hud.queue_redraw()
			s.cine.tela.queue_redraw()
		if s.cine.estado == "":
			Ctl.poll()
		s.step(1.0 / 60.0)
		hud._process(1.0 / 60.0)
		s.cine.tela.set_process(false)
		s.cine.tela._process(1.0 / 60.0)
		mx = maxf(mx, s.cine.rep.cost_us)
		if not cine:
			continue
		var st := s.cine.estado
		var key := st + str(s.cine._shot if st == "replay" else 0)
		if key != last:
			last = key
			at = 0.0
			if st == "replay":
				reps += 1
				var c: Dictionary = s.cine._shots[s.cine._shot]
				if foto:
					print("  replay %d: t %.2f a %.2f, lance %.2f" % [reps, c["t0"], c["t1"], c["tm"]])
		else:
			at += 1.0 / 60.0
		if a.has("video") or not foto or not (st in only or (every > 0 and s.cine._wipe >= 0.0)):
			continue
		var snap := false
		if every > 0:
			snap = n % every == 0
		else:
			for w: float in [] if not a.has("t") else str(a["t"]).split_floats(","):
				snap = snap or absf(at - w) < 0.008
			for w: float in {} if a.has("t") else {"abre": [0.9, 2.5, 4.4], "replay": [0.9, 2.2, 3.6], "vencedor": [1.2, 3.6]}.get(st, []):
				snap = snap or absf(at - w) < 0.008
			snap = snap or ("vinheta" in only and (absf(s.cine._wipe - 0.25) < 0.008 or absf(s.cine._wipe - 0.62) < 0.008))
		# o tecido por software é caro: só nos últimos quadros antes da foto
		if every > 0 or snap or [0.9, 1.2, 2.2, 2.5, 3.6, 4.4].any(func(w: float) -> bool: return w - at > 0.0 and w - at < 0.2):
			Cloth.tick()
		if snap:
			hud.visible = not s.cine.no_ar()
			hud.queue_redraw()
			s.cine.tela.queue_redraw()
			var u2 := Time.get_ticks_msec()
			for i in (1 if k > 0 else 2):
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%03d_%s.jpg" % [out, id, k, st], 0.9)
			k += 1
			if a.has("t") and k >= str(a["t"]).split_floats(",").size():
				return "fotos"          # --t: só os instantes pedidos do primeiro estado
			if OS.has_environment("MS"):
				print("  foto em %d ms" % (Time.get_ticks_msec() - u2))
	if a.has("video"):
		for i in 120:
			hud.visible = true
			await get_tree().process_frame
		get_tree().quit()
	var tx := ""
	if res[0] != null:
		for r: Dictionary in res[0]:
			tx += "%s %s|" % [r["p"]["pais"], r["txt"]]
	print("  %s: %d planos de replay, gravação %.0f us por quadro, %d nós vistos, %d gravados" % [id, reps, mx, s.cine.rep._cand.size(), s.cine.rep._dyn.size()])
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
	return tx
