extends SceneTree
## Filma o fim da luta na vista 3D: do último lance ao anúncio, com a comemoração do vencedor.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --fixed-fps 60 --resolution 480x300 --path . --script res://tools/final_filme.gd
##   -- --dir=PASTA [--metodo=KO|TKO|FIN|DEC] [--semente=1] [--antes=2] [--s=24] [--cada=60] [--jeito=show]
## Acha sozinho uma luta que termina do jeito pedido. `--so-dados` não fotografa: mede onde a dupla está no anúncio.


func _bout(seed_v: int) -> Array:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var schools := ["boxe", "muay_thai", "wrestling", "jiu", "kickboxing", "sambo"]
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = schools[seed_v % 6]
	fb.base = schools[(seed_v / 6 + 2) % 6]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	return [w, fa, fb, e]


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var opt := {"dir": "", "metodo": "KO", "semente": "1", "antes": "2", "s": "24", "cada": "60", "jeito": "", "de": "0", "cam": "", "giro": "0.2"}
	var photos := true
	for a in OS.get_cmdline_user_args():
		if a == "--so-dados":
			photos = false
		elif a.begins_with("--"):
			opt[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var seed_v := int(opt.semente)
	var bout := []
	var e: FightEngine
	while true:
		bout = _bout(seed_v)
		e = bout[3]
		while not e.finished:
			if e.round_no > 0:
				e.between_rounds()
				if e.finished:
					break
				for i in 2:
					e.apply_corner(i)
			e.begin_round()
			while e.round_live:
				e.step_round()
			if e.round_no >= e.rounds:
				break
		if not e.finished:
			e.between_rounds()
		var how := String(e.result.get("method", ""))
		if how.begins_with(opt.metodo) or opt.metodo == "DEC" and how in ["DU", "DD", "DM"]:
			break
		seed_v += 1
	print("semente ", seed_v, " ", e.result.get("method"), " ", e.result.get("detail"), " r", e.result.get("round"), " ", e.result.get("time"))
	var size := DisplayServer.window_get_size()
	var st := FightStage2D.new()
	st.setup(bout[0], bout[1], bout[2])
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = size
	st.intro = false
	st.result_info = e.result
	if opt.jeito != "":
		for r: Rig2D in st.rigs:
			r.manner.cele = opt.jeito
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var beats: Array = e.beats
	var last: float = float((beats[-1] as Dictionary).t)
	var bi := 0
	while bi < beats.size():
		var b: Dictionary = beats[bi]
		if int(b.get("r", 1)) == int((beats[-1] as Dictionary).get("r", 1)) and float(b.t) >= last - float(opt.antes):
			break
		st._apply_state(b, true)
		bi += 1
	var clock: float = float((beats[bi] as Dictionary).t)
	var dt := 1.0 / 60.0
	var shot := 0
	var ended := -1
	for tick in int(float(opt.s) * 60.0):
		clock += dt
		while bi < beats.size() and float((beats[bi] as Dictionary).t) <= clock:
			st.add_beat(beats[bi])
			bi += 1
		st._process(dt)
		view._process(dt)
		if st._ended and ended < 0:
			ended = tick
		if ended >= 0 and tick == ended + 30:
			st.announce(false, "")
		if tick % int(opt.cada) != 0 or tick * dt < float(opt.de):
			continue
		if not photos or ended >= 0:
			print("%5.1f fim=%s ann=%.1f replay=%s cena=%s ato=%s x=(%.1f, %.1f) z=(%.1f, %.1f) joy=%s" % [tick * dt, st._ended, st._ann, not st.replay.is_empty(), view._scene,
				st._act.get("type", "-"), st.rigs[0].px, st.rigs[1].px, float(st.rigs[0].pose.get("orbit", 0.0)), float(st.rigs[1].pose.get("orbit", 0.0)), st._winner])
		if not photos:
			continue
		# Exige --fixed-fps: entre uma foto e outra a tela não desenha.
		if String(opt.cam) != "":
			# rosto0/rosto1: o busto do atleta; corpo0/corpo1: de corpo inteiro; fila: os três do anúncio de perto.
			view._hud.visible = false
			var who := 1 if String(opt.cam).ends_with("1") else 0
			if String(opt.cam).begins_with("v"):
				who = maxi(0, st._winner)
			var spot: Vector3 = view._figs[who].frame_head
			var near := String(opt.cam).contains("rosto")
			if opt.cam == "fila":
				spot = (view._figs[0].frame_head + view._figs[1].frame_head) * 0.5
			view._cam.fov = 14.0 if near else 30.0
			var turn := float(opt.giro)
			view._cam.look_at_from_position(spot + Vector3(sin(turn) * 13.0, 0.5, cos(turn) * 13.0), spot + Vector3.DOWN * (0.4 if near else 3.2))
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		if shot == 0:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%04d.png" % [opt.dir, shot])
		shot += 1
		RenderingServer.render_loop_enabled = false
	quit()
