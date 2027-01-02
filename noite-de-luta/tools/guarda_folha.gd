extends SceneTree
## A guarda de cada escola ou de cada atleta real na luta 3D, uma linha por lutador e uma coluna a cada instante.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --fixed-fps 60 --script res://tools/guarda_folha.gd -- --out=folha.png
##   [--estilos=mma,boxe,muay_thai] [--nomes=petr-yan,alex-pereira] [--cols=6] [--passo=0.4] [--de=2.5] [--cam=0 três quartos|1 lado|2 a dupla]
## Sem golpe nenhum: só a guarda, o passo e as fintas de quem espera.

const W := 300
const H := 400


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return d


func _initialize() -> void:
	# Enquanto a cena só anda, nada é desenhado (precisa de --fixed-fps).
	RenderingServer.render_loop_enabled = false
	var wide := int(_arg("cam", "0")) == 2
	var size := Vector2i(W * (2 if wide else 1), H)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = size
	root.min_size = size
	AppSettings.fight_quality = int(_arg("qualidade", "1"))
	AppSettings.sound = false
	AppSettings.music = false
	var cols := int(_arg("cols", "6"))
	var every := float(_arg("passo", "0.4"))
	var from := float(_arg("de", "2.5"))
	var names := _arg("nomes", "").split(",", false)
	var w: GameWorld
	var cast := {}
	if names.size() > 0:
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		for f: Fighter in w.fighters.values():
			if RealWorld.is_real_fighter(f) and not f.retired:
				cast[OwnStyle.key(f)] = f
	else:
		w = GameWorld.new()
		w.rng.seed = int(_arg("semente", "7"))
		for base in _arg("estilos", "mma,boxe,muay_thai,karate,wrestling,jiu_jitsu").split(","):
			var f := FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA")
			f.base = base
			names.append(base)
			cast[base] = f
	var rows: Array[Image] = []
	for key in names:
		if not cast.has(key):
			print("fora do elenco: ", key)
			continue
		var fa: Fighter = cast[key]
		w.rng.seed = 41
		var fb := FighterGenerator.make(w, fa.division, 72.0, 0, fa.is_female(), "USA")
		fb.base = _arg("rival", "mma")
		fb.base2 = ""
		rows.append(await _film(w, fa, fb, size, cols, every, from, int(_arg("cam", "0"))))
	if rows.is_empty():
		quit(1)
		return
	var sheet := Image.create(size.x * cols, size.y * rows.size(), false, Image.FORMAT_RGB8)
	for n in rows.size():
		sheet.blit_rect(rows[n], Rect2i(Vector2i.ZERO, rows[n].get_size()), Vector2i(0, size.y * n))
	sheet.save_png(_arg("out", "/tmp/guarda.png"))
	print("linhas: ", ", ".join(names))
	quit()


func _film(w: GameWorld, fa: Fighter, fb: Fighter, size: Vector2i, cols: int, every: float, from: float, cam: int) -> Image:
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(size)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(size)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var strip := Image.create(size.x * cols, size.y, false, Image.FORMAT_RGB8)
	for n in cols:
		for k in int((from if n == 0 else every) * 60.0):
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
		var hip: Vector3 = view._figs[0].frame_hip
		var foe: Vector3 = view._figs[1].frame_hip
		var front := ((foe - hip) * Vector3(1, 0, 1)).normalized()
		var side := front.cross(Vector3.UP).normalized()
		var eye := hip + side * 15.0 + front * 8.5 + Vector3(0, 1.1, 0)
		var at := hip + Vector3(0, 0.15, 0) + front * 0.6
		if cam == 1:
			eye = hip + side * 17.0 + Vector3(0, 0.8, 0)
		elif cam == 2:
			at = hip.lerp(foe, 0.5) + Vector3(0, 0.2, 0)
			eye = at + side * 20.0 + Vector3(0, 1.4, 0)
		RenderingServer.render_loop_enabled = true
		for lens in 3:
			view._cam.fov = 29.0
			view._cam.look_at_from_position(eye, at, Vector3.UP)
			await process_frame
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		RenderingServer.render_loop_enabled = false
		strip.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * n, 0))
	view.queue_free()
	await process_frame
	return strip
