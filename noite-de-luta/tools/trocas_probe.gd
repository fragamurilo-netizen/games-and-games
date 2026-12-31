extends SceneTree
## As trocas do chão, do começo ao fim: passagem, raspagem, reposição de guarda, volta ao chão e levantada. Mede quanto
## um corpo entra no outro no caminho, o maior salto de uma junta em um quadro e quanto tempo o corpo de cima passa sem
## apoio. Com `--out=` desenha uma prancha: cada linha é uma troca.
## godot --headless --path . --script res://tools/trocas_probe.gd -- [--trocas=passa:guarda:meia,raspa:guarda:meia] [--dupla=0] [--ver]
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 420x340 --script res://tools/trocas_probe.gd -- --out=/tmp/t.png [--giro=20] [--alto=18]
const Corpos := preload("res://tools/corpos.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const DT := 1.0 / 60.0
const DUPLAS := [["M77", 180, 180], ["M57", 165, 172], ["F57", 165, 168], ["M120", 193, 185]]
const TODAS := "passa:guarda:meia,passa:meia:lateral,passa:lateral:montada,passa:lateral:costas,passa:montada:costas,raspa:guarda:meia,raspa:meia:guarda,repoe:lateral:meia,repoe:montada:meia,repoe:costas:lateral,levanta:guarda:1,levanta:meia:1,levanta:guarda:0"
const COLS := 7
## O mais que passa em cada medida. Só pode descer.
const TETO := {"corpo": 14.0, "salto": 30.0}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var out := _arg("out", "")
	var draw := out != "" and DisplayServer.get_name() != "headless"
	var size := DisplayServer.window_get_size() if draw else Vector2i(420, 340)
	var list := _arg("trocas", TODAS).split(",")
	var grid := Image.create(size.x * COLS, size.y * list.size(), false, Image.FORMAT_RGB8) if draw else null
	RenderingServer.render_loop_enabled = false
	var spec: Array = DUPLAS[int(_arg("dupla", "0"))]
	var fails := 0
	print("%-24s %-5s %-34s %s" % ["TROCA", "", "corpo no corpo (cm)", "maior salto (cm/quadro)"])
	for row in list.size():
		fails += await _one(list[row], spec, size, grid, row)
	if draw:
		grid.save_png(out)
	print("trocas_probe: ", "%d falha(s)" % fails if fails else "ok")
	quit(mini(fails, 1))


func _one(what: String, spec: Array, size: Vector2i, grid: Image, row: int) -> int:
	var kind := what.get_slice(":", 0)
	var from := what.get_slice(":", 1)
	var to := what.get_slice(":", 2)
	var w := GameWorld.new()
	w.rng.seed = 41
	var pair: Array[Fighter] = [FighterGenerator.make(w, spec[0], 74.0, 27, false, "BRA"), FighterGenerator.make(w, spec[0], 74.0, 28, false, "USA")]
	pair[0].height_cm = spec[1]
	pair[1].height_cm = spec[2]
	var st := FightStage2D.new()
	st.setup(w, pair[0], pair[1])
	st.size = size
	st.intro = false
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	view._hud.visible = false
	await process_frame
	var skins := [Corpos.new(view._figs[0].body, pair[0].height_cm), Corpos.new(view._figs[1].body, pair[1].height_cm)]
	for i in 40:
		st._process(DT)
		view._process(DT)
	var base := {"r": 1, "t": 5.0, "side": 0, "dist": 1, "cage": false, "pos": "chao", "top": 0, "g": from}
	st.add_beat(base.merged({"type": "queda", "td": "duas_pernas", "ok": true}))
	for i in 170:
		st._process(DT)
		view._process(DT)
	var act := base.duplicate()
	act.type = kind
	match kind:
		"passa", "mat_return":
			act.g = to
		"repoe":
			act.merge({"g": to, "side": 1, "from": from}, true)
		"raspa":
			act.merge({"g": to, "side": 1, "top": 1}, true)
		"levanta":
			act.merge({"g": "", "pos": "solto", "top": -1, "side": int(to)}, true)
	var extra := _arg("gv", "")
	if extra != "":
		act.gv = extra
	st.add_beat(act)
	var worst := {"corpo": [0.0, ""], "salto": [0.0, ""]}
	var was: Array = [null, null]
	var ticks := roundi(float(FightStage2D.DUR[kind]) * 60.0 / st.time_scale) + 30
	var turn := deg_to_rad(float(_arg("giro", "20")))
	var rise := deg_to_rad(float(_arg("alto", "20")))
	for tick in ticks:
		st._process(DT)
		view._process(DT)
		for i in 2:
			if not view._figs[i].has("spots") or (view._figs[i].spots as Array).is_empty():
				continue
			var p: PackedVector3Array = view._figs[i].spots[0]
			if was[i] != null:
				for k in range(LooseBody.HEAD, p.size()):
					_top(worst, "salto", p[k].distance_to(was[i][k]) * float(skins[i].cm), "%s j%d q%d" % ["AB"[i], k, tick])
			was[i] = p.duplicate()
		if tick % 4 == 0:
			for i in 2:
				skins[i].pose((view._figs[i].root as Node3D).transform)
			for i in 2:
				for hit: Array in skins[i].into(skins[1 - i]):
					_top(worst, "corpo", float(hit[0]), "%s %s>%s q%d" % ["AB"[i], hit[1], hit[2], tick])
					if "--ver" in OS.get_cmdline_user_args() and float(hit[0]) > 6.0:
						print("     q%d %s %s em %s %.1f" % [tick, "AB"[i], hit[1], hit[2], hit[0]])
		if grid != null and tick % maxi(1, ticks / COLS) == 0 and tick / maxi(1, ticks / COLS) < COLS:
			var mid: Vector3 = (view._figs[0].frame_hip + view._figs[1].frame_hip) * 0.5
			view._cam.fov = 27.0
			view._cam.look_at_from_position(mid + Vector3(sin(turn) * cos(rise), sin(rise), cos(turn) * cos(rise)) * 17.0, mid + Vector3(0, 0.3, 0))
			RenderingServer.render_loop_enabled = true
			await process_frame
			await process_frame
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			grid.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(tick / maxi(1, ticks / COLS) * size.x, row * size.y))
			RenderingServer.render_loop_enabled = false
	var bad := []
	for k: String in worst:
		if float(worst[k][0]) > float(TETO[k]):
			bad.append(k)
	print("%-24s %-5s %5.1f %-28s %5.1f %-20s %s" % [what, spec[0], worst.corpo[0], worst.corpo[1], worst.salto[0], worst.salto[1], "" if bad.is_empty() else "FALHA " + ",".join(bad)])
	view.queue_free()
	await process_frame
	return bad.size()


func _top(worst: Dictionary, key: String, v: float, where: String) -> void:
	if v > float(worst[key][0]):
		worst[key] = [v, where]
