extends SceneTree
## godot --headless --path . --script res://tools/direcao_cenas_probe.gd
## Projeta os centros da malha (incluindo o giro do corpo pelo nó pai),
## na mesma cena que o aparelho recebe. Nunca atribui posições à câmera.
var failures := 0
var checks := 0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 5:
			printerr(text)


func _screen(view: FightView3D, fig: Dictionary, key: String) -> Vector2:
	var pos: Vector3 = fig.root.transform * Vector3(fig[key])
	_check(not view._cam.is_position_behind(pos), "Participante atrás da câmera")
	return view._cam.unproject_position(pos) / Vector2(view._vp.size)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	await _film(Vector2i(960, 540), "M77")
	await _film(Vector2i(390, 630), "F57")
	print("Direção de cenas · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))


func _film(size: Vector2i, division: String) -> void:
	var w := GameWorld.new()
	w.rng.seed = 18
	var a := FighterGenerator.make(w, division, 74.0, 25, false, "BRA", "boxe")
	var b := FighterGenerator.make(w, division, 74.0, 25, false, "USA", "wrestling")
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.production = 0
	st.walkout = false
	st.size = size
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st.add_beat({"type":"round", "side":-1, "pos":"solto", "top":-1, "g":"", "cage":false, "dist":1, "r":1, "n":1, "t":0.0})
	var dt := 1.0 / 30.0
	var last := Vector2.ZERO
	var step := 0.0
	var separation := 0.0
	var meeting := 0
	var clipped := 0
	var early := 0
	var samples := 0
	var card := 0
	for tick in 720:
		st._process(dt)
		view._process(dt)
		var p := st._intro_p()
		if p > .98:
			break
		if p < FightStage2D.MEET_FROM:
			continue
		samples += 1
		if st._tape_k() > .99:
			card += 1
		if p >= .66 and p <= .84:
			_check(is_zero_approx(st._tape_k() + st._bout_band(p)), "Gráfico cobrindo a encarada ou o toque")
		if view._scene == "luta":
			early += 1
		var left := _screen(view, view._figs[0], "frame_head")
		var right := _screen(view, view._figs[1], "frame_head")
		for head: Vector2 in [left, right]:
			if not Rect2(.046,.077,.908,.67).has_point(head):
				clipped += 1
		if p >= .685 and p < .785:
			if meeting > 0:
				step = maxf(step, left.distance_to(last))
			last = left
			separation += right.x - left.x
			meeting += 1
	separation /= maxi(1, meeting)
	print(division, " · chegada ao centro ", samples, " quadros · câmera de luta antecipada ", early,
			" · rostos na borda ", clipped, " · separação na encarada %.1f%% · maior passo %.1f%%" % [separation * 100, step * 100])
	_check(card >= 50, "Ficha de confronto curta ou ausente")
	_check(early == 0 and samples > 80, "A grua da luta entrou antes do round")
	_check(clipped == 0, "Saída de quadro no encontro")
	_check(meeting > 12 and separation > .18, "Encarada distante ou invertida")
	_check(step < .05, "Solavanco no rosto durante a encarada")
	st._act.clear()
	st.lined = true
	st._ended = true
	st._method = "DEC"
	st._ann_from = [-2.1, 2.1]
	st._ann_c = 0.0
	for winner in 2:
		st._winner = winner
		view._snap = true
		st._ann_belt = winner == 1
		var missed := 0
		var edge := 1.0
		for frame in 85:
			st._ann = 3.34 + frame * dt
			st._animate(dt)
			view._process(dt)
			_check(view._scene == "vitoria", "Plano da vitória ausente")
			var star: Dictionary = view._figs[winner]
			for key: String in ["frame_head", "na_glove", "fa_glove"]:
				if key != "frame_head" and float(star[key].y) < float(star.frame_head.y):
					continue
				var point := _screen(view, star, key)
				edge = minf(edge, minf(point.y, minf(point.x, 1.0-point.x)))
				if not Rect2(.05,.06,.90,.68).has_point(point):
					missed += 1
		print(division, " · vitória ", winner, " · fora do quadro ", missed, " · margem mínima %.1f%%" % (100 * edge))
		_check(missed == 0, "Rosto ou luva da vitória cortados")
	view.queue_free()
	await process_frame
