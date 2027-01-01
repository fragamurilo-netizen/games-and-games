extends "res://tools/angulos_luta_probe.gd"
## godot --fixed-fps 60 --resolution 480x270 --audio-driver Dummy --path . --script res://tools/angulos_luta_filme.gd -- --dir=/caminho/direto
## --detalhe grava somente o contato, de 0020.png a 0028.png, sem pular quadros.
## A mesma dupla, o mesmo RNG da luta e a mesma reta já armada. Só muda a defesa do canto azul.
const DT := 1.0 / 60.0
var _out := ""
var _detail := false
var _report: FileAccess


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	_detail = "--detalhe" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			_out = arg.get_slice("=", 1)
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Use um monitor e --dir=PASTA")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_report = FileAccess.open(_out.path_join("ensaio.txt"), FileAccess.WRITE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	var w := GameWorld.new()
	w.rng.seed = 18
	_a = FighterGenerator.make(w, "M77", 74.0, 25, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M77", 74.0, 25, false, "USA", "wrestling")
	# A amostra completa, sem seleção, está em angulos_luta_probe.gd. Aqui
	# procuramos o primeiro trio que permite mostrar os três resultados.
	var seed_v := -1
	for n in range(801, 1025):
		if _straight(n, 1, "", 60).impact == "clean" and _straight(n, 1, "guarda", 60).def == "block" and _straight(n, 1, "esquiva", 60).def == "slip":
			seed_v = n
			break
	_check(seed_v > 0, "Semente com contato limpo, saída e defesa")
	if seed_v < 0:
		quit(1)
		return
	_log("M77 | %s (%s) x %s (%s) | geração 18 | luta %d | preparo do direto 200 ms" % [_a.short_name(), _a.base, _b.short_name(), _b.base, seed_v])
	_log("60 Hz, amostragem a %d fps. Abertura idêntica e resultado decidido pelo FightEngine. Lado controlado 1." % [60 if _detail else 15])
	_log("n inicia em zero. Tempo visual = (n + 1)/60. Distâncias entre centros em unidades do palco, sem descontar os raios.")
	await process_frame
	await process_frame
	for key: String in ["limpo", "esquiva", "guarda"]:
		await _film(seed_v, key)
	_log("Falhas %d" % _bad)
	_report.close()
	quit(int(_bad > 0))


func _log(line: String) -> void:
	print(line)
	_report.store_line(line)
	_report.flush()


func _nearest(view: FightView3D, block: bool) -> float:
	var gap := INF
	for glove: String in ["na_glove", "fa_glove"]:
		var at: Vector3 = view._figs[0][glove]
		if block:
			gap = minf(gap, minf(at.distance_to(view._figs[1].na_glove), at.distance_to(view._figs[1].fa_glove)))
		else:
			gap = minf(gap, at.distance_to(view._figs[1].frame_head))
	return gap


func _film(seed_v: int, key: String) -> void:
	var out := _out.path_join(key)
	DirAccess.make_dir_recursive_absolute(out)
	var w := GameWorld.new()
	w.rng.seed = 18
	var e := _fight(seed_v, 1)
	var st := FightStage2D.new()
	st.setup(w, _a, _b)
	st.intro = false
	st.size = Vector2(DisplayServer.window_get_size())
	st.set_direct_state(e.direct_state())
	var view := FightView3D.new()
	view.setup(st)
	view.custom_minimum_size = Vector2.ZERO
	view.size = Vector2(DisplayServer.window_get_size())
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	# Assentar a base antes de a IA armar a mão. Não saltar tempo do motor.
	for ignored in 46:
		st._process(DT)
		view._process(DT)
	var bi := e.beats.size()
	e._pilot._preparing = "direto"
	e._pilot._winds = 0.20
	var frame := 0
	var outcome := ""
	var best := INF
	var closest := -1
	for n in 60:
		var axis := Vector2.DOWN if key == "esquiva" and n < 6 else Vector2.ZERO
		var action := "guarda" if key == "guarda" else ("esquiva" if key == "esquiva" and n == 0 else "")
		e.direct_step(DT, axis, action)
		st.set_direct_state(e.direct_state())
		while bi < e.beats.size():
			var beat: Dictionary = e.beats[bi]
			bi += 1
			st.add_beat(beat)
			if beat.type == "golpe":
				outcome = beat.impact_kind
				_log("%s | %s | %s | defesa %s | impacto %s | dano %.4f | motor n=%d t=%.3f" % [key, {"limpo": "sem comando", "esquiva": "esquiva + baixo por 100 ms", "guarda": "bloqueio alto mantido"}[key], beat.k, str(beat.get("def", "nenhuma")), outcome, float(beat.get("dmg", 0.0)), n, e.t])
		st._process(DT)
		view._process(DT)
		if n >= 14 and n <= 38:
			var gap := _nearest(view, key == "guarda")
			if gap < best:
				best = gap
				closest = n
		if (_detail and (n < 20 or n > 28)) or (not _detail and n % 4 != 2):
			continue
		var a: Vector3 = view._figs[0].frame_hip
		var b: Vector3 = view._figs[1].frame_hip
		var mid := (a + b) * 0.5
		view._hud.visible = false
		view._cam.fov = 31.0
		view._cam.look_at_from_position(Vector3(mid.x, 4.7, 17.8), Vector3(mid.x, 4.0, 0.0))
		if frame == 0:
			await process_frame
			view.queue_redraw()
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		_check(img.save_png(out.path_join("%04d.png" % (n if _detail else frame))) == OK, "PNG " + key)
		frame += 1
	_check(outcome == {"limpo":"clean", "esquiva":"miss", "guarda":"block"}[key], "Resultado no palco " + key)
	_log("%s | %d quadros | menor distância luva–%s %.4f | palco n=%d t=%.3f" % [key, frame, "luva" if key == "guarda" else "cabeça", best, closest, DT * (closest + 1)])
	_check(closest >= 0 and is_finite(best), "Alvo localizado no palco")
	view.queue_free()
	await process_frame
