extends SceneTree
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
## godot --headless --path . --script res://tools/arbitragem_tv_probe.gd
## Com tela a 960x540, acrescente -- --out=/tmp/arbitro para registrar as instruções e a parada.
var checks := 0
var errors := 0
var out := ""


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr(note)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.reduce_motion = false
	OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	if not out.is_empty():
		if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(out) != OK:
			push_error("A captura requer tela e pasta gravável.")
			quit(1)
			return
	for hz in [30, 60, 120]:
		for side in 2:
			_stop(hz, side)
	await _spatial()
	print("Arbitragem na transmissão · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors > 0))


func _open() -> FightStage2D:
	var world := GameWorld.new()
	world.rng.seed = 31
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "M77", 72.0, 28, false, "BRA"), FighterGenerator.make(world, "M77", 71.0, 29, false, "USA"))
	stage.intro = false
	stage.walkout = false
	stage.archive_clip = true
	stage.time_scale = 1.0
	stage.size = Vector2(960, 540)
	return stage


func _lock(stage: FightStage2D, side: int) -> void:
	var ground := {"r": 1, "pos": "chao", "side": side, "top": 1 - side, "dist": 1, "g": "guarda", "cage": false, "sub": "triangulo"}
	stage.add_beat(ground.merged({"type": "fin", "t": 34.0, "lock": true}))
	stage.add_beat(ground.merged({"type": "fim", "t": 35.5, "m": "FIN", "how": "tap"}))


func _stop(hz: int, side: int) -> void:
	var stage := _open()
	_lock(stage, side)
	var start := -1.0
	var end := -1.0
	var grabbed := false
	var spoken := 0.0
	var opened := false
	for tick in range(hz * 5):
		stage._process(1.0 / hz)
		if not stage._ended:
			continue
		grabbed = grabbed or (stage.ref_grab() > 0.55 and stage._end_t < 0.62)
		spoken = maxf(spoken, stage.ref.talk)
		var signal_pose := stage.ref_cross()
		if signal_pose.x > 0.5 and start < 0.0:
			start = stage._end_t
		opened = opened or (signal_pose.x > 0.9 and signal_pose.y > 0.85)
		if start > 0.0 and not stage.ref_signals():
			end = stage._end_t
			break
	var label := "Canto %d a %d Hz" % [side, hz]
	print("%s · intervenção %s · boca %.2f · sinal %.3f–%.3f s" % [label, grabbed, spoken, start, end])
	_check(grabbed and spoken > 0.75, label + " sem pedido de soltura")
	_check(start > 0.65 and start < 1.16 and opened, label + " sem sinal completo após as batidas")
	_check(end > start + 0.90 and end <= 2.20, label + " sinal em aberto no corte")
	_check(stage._winner == side and stage._method == "FIN", label + " mudou o resultado")
	stage.free()


func _shot(key: String) -> void:
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var light := 0.
	var shade := 1.
	for row in range(1, 16):
		for column in range(1, 16):
			var y := image.get_pixel(column * image.get_width() / 16, row * image.get_height() / 16).get_luminance()
			light = maxf(light, y)
			shade = minf(shade, y)
	_check(light - shade > .08, "Imagem vazia em " + key)
	_check(image.save_png(out.path_join(key + ".png")) == OK, key)


func _spatial() -> void:
	var stage := _open()
	var view := FightView3D.new()
	# Ao entrar em view, o palco se ajusta ao pai, ainda sem largura.
	var extent := stage.size
	view.setup(stage)
	view.size = extent
	_check(view.size.x > 0. and view.size.y > 0., "Palco com área de desenho")
	root.add_child(view)
	await process_frame
	view.set_process(false)
	stage.set_process(false)
	var dt := 1.0 / 60.0
	stage._act = {"type": "round", "p": 0.54, "intro": true, "b": {}, "side": -1}
	var was := Vector3.ZERO
	var turn := 0.0
	var gaze := Vector2.ZERO
	var talk := Vector2.ZERO
	for tick in 164:
		var p := 0.54 + 0.002 * tick
		stage._act.p = p
		stage._animate_ref(dt)
		view._process(dt)
		var face: Vector3 = view._ref_fig.root.basis * view._ref_fig.frame_face
		if p > 0.61 and p < 0.80:
			turn = maxf(turn, was.angle_to(face))
		was = face
		if tick in [40, 120]:
			var i := 0 if tick == 40 else 1
			gaze[i] = face.x
			talk[i] = stage.ref.talk
			await _shot("instrucao%d" % i)
	print("Instruções · direção do olhar ", gaze, " · boca ", talk, " · maior giro %.2f°" % rad_to_deg(turn))
	_check(gaze.x > 0.19 and gaze.y < -0.19 and turn <= 0.13, "Olhar para cada canto sem salto")
	_check(minf(talk.x, talk.y) > 0.40, "Boca acompanha as instruções")
	var frame := stage._frame(dt)
	var spoken := stage.ref.talk
	stage.ref.talk = 0.0
	stage._apply_frame(frame, {}, 0.0, true)
	_check(is_equal_approx(stage.ref.talk, spoken), "Expressão na reprise")
	stage._apply_frame(frame)
	stage._act = {}
	_lock(stage, 0)
	var depth := INF
	var early := 0.0
	var was_back := 0.0
	var lift := 0.0
	var fastest := 0.0
	var last: Vector3 = view._ref_fig.ground
	var photos := 0
	var missing := 0
	var projected := 0
	for tick in 270:
		stage._process(dt)
		view._process(dt)
		var speed: float = last.distance_to(view._ref_fig.ground) / dt
		last = view._ref_fig.ground
		if not stage._ended:
			was_back = view._ref_back
			continue
		fastest = maxf(fastest, speed)
		if stage._end_t < stage._ref_leaves():
			early = maxf(early, absf(was_back - view._ref_back))
		if stage._end_t <= stage._stop_time():
			# Ele trabalha ao lado dos dois onde quer que a queda os tenha deixado: mede até o corpo mais perto.
			depth = INF
			for fig: Dictionary in view._figs:
				for bone: Vector3 in Steady.points(fig):
					depth = minf(depth, (bone * Vector3(1, 0, 1)).distance_to(last * Vector3(1, 0, 1)))
			lift = maxf(lift, maxf(view._ref_steps.lift[0], view._ref_steps.lift[1]) * view._ref_foot)
		if stage._end_t >= .78 and stage._end_t <= 1.90:
			for key in ["official_head", "na_hand", "fa_hand"]:
				if not view._ref_fig.has(key):
					missing += 1
					continue
				var point: Vector3 = view._ref_fig.root.transform * Vector3(view._ref_fig[key])
				var screen := view._cam.unproject_position(point) / Vector2(view._vp.size)
				projected += 1
				if view._cam.is_position_behind(point) or not Rect2(.04, .165, .92, .78).has_point(screen):
					missing += 1
		if photos < 3 and stage._end_t >= [0.50, 0.95, 1.50][photos]:
			await _shot("parada%d" % photos)
			photos += 1
		if stage._end_t > 1.92:
			break
	print("Intervenção · %d pontos · %d fora do quadro" % [projected, missing])
	_check(projected > 170 and missing == 0, "Cabeça e mãos durante o sinal da finalização")
	print("Pico da corrida em 3D %.2f U/s" % fastest)
	_check(fastest <= FightStage2D.REF_SPRINT + 0.01, "Corrida diagonal acima do limite")
	print("Distância dos corpos na soltura %.2f U · antecipação %.3f U · pé %.2f U" % [depth, early, lift])
	_check(early < 0.05 and depth < 2.1 and lift > 0.12, "Chegada com passos depois da reação")
	view.queue_free()
	await process_frame
