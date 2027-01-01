extends SceneTree
## Prancha da atuação: cada linha é um gesto de `fight_acting.gd`, do começo ao fim, na vista 3D ou 2D.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 360x360 --script res://tools/atuacao_sheet.gd -- --out=/tmp/atuacao.png [--gestos=cobre,chama] [--2d] [--quem=1]
const DT := 1.0 / 60.0
const PHASES := [0.1, 0.25, 0.4, 0.55, 0.7, 0.9]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	var size := DisplayServer.window_get_size()
	var flat := "--2d" in OS.get_cmdline_user_args()
	var who := int(_arg("quem", "1"))
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = size
	st.intro = false
	var view: FightView3D = null
	if flat:
		root.add_child(st)
	else:
		view = FightView3D.new()
		view.setup(st)
		view.size = size
		root.add_child(view)
	await process_frame
	st.set_process(false)
	if view != null:
		view.set_process(false)
		view._hud.visible = false
	var list := _arg("gestos", ",".join(PackedStringArray(st.Acting.LASTS.keys()))).split(",")
	var grid := Image.create(size.x * PHASES.size(), size.y * list.size(), false, Image.FORMAT_RGB8)
	RenderingServer.render_loop_enabled = false
	for n in 90:
		_step(st, view)
	for row in list.size():
		st._acting._wait = [[], []]
		# Só começa com o outro na distância da conversa, como na luta.
		for n in 240:
			if st._acting._now[who] == [] and absf(st.footwork_line().x) > st._idle_gap(1) - 0.2:
				break
			st._acting._rest = Vector2(9.0, 9.0)
			_step(st, view)
		st._acting._now[who] = [list[row], 0.0]
		st._acting._now[1 - who] = []
		var col := 0
		for tick in 200:
			st._acting._rest[1 - who] = 9.0
			_step(st, view)
			var c: Array = st._acting.cue(who)
			if String(c[0]) != list[row]:
				break
			if float(c[1]) >= PHASES[col]:
				RenderingServer.render_loop_enabled = true
				if view != null:
					# O adversário fica de costas para a câmera, no canto: o que interessa é o rosto e as mãos de quem atua.
					var hip: Vector3 = view._figs[who].frame_hip
					view._cam.fov = 27.0
					view._cam.look_at_from_position(hip + Vector3(float(st.rigs[who].dir) * 7.0, 0.9, 12.0), hip + Vector3(0.0, 0.1, 0.0))
				else:
					st.queue_redraw()
				for n in 3:
					await process_frame
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				grid.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(col * size.x, row * size.y))
				RenderingServer.render_loop_enabled = false
				col += 1
				if col == PHASES.size():
					break
		for n in 40:
			_step(st, view)
	grid.save_png(_arg("out", "/tmp/atuacao.png"))
	quit()


func _step(st: FightStage2D, view: FightView3D) -> void:
	st._process(DT)
	if view != null:
		view._process(DT)
