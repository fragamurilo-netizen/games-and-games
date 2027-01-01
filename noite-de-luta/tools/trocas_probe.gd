extends SceneTree
## As trocas do chão, do começo ao fim: passagem, raspagem, reposição de guarda, mudança de forma (borboleta, joelho na barriga, norte-sul), volta ao chão e levantada. Mede quanto
## um corpo entra no outro no caminho, o maior salto de uma junta em um quadro e, depois de assentar, a junta que treme.
## Com `--out=` desenha uma prancha: cada linha é uma troca.
## godot --headless --path . --script res://tools/trocas_probe.gd -- [--trocas=passa:guarda:meia,raspa:guarda:meia] [--dupla=0] [--ver] [--tremor] [--pulo] [--segue=atleta,junta,de,ate]
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 420x340 --script res://tools/trocas_probe.gd -- --out=/tmp/t.png [--giro=20] [--alto=18]
const Corpos := preload("res://tools/corpos.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const DT := 1.0 / 60.0
const DUPLAS := [["M77", 180, 180], ["M57", 165, 172], ["F57", 165, 168], ["M120", 193, 185]]
const PEGADA := {"dividida": "braco", "cintura": "cintura", "cabeca_braco": "cintura", "nuca": "nuca", "colar": "braco", "grade_dupla": "grade", "grade_cabeca": "grade"}
const TODAS := "passa:guarda:meia,passa:meia:lateral,passa:lateral:montada,passa:lateral:costas,passa:montada:costas,raspa:guarda:meia,raspa:meia:guarda,repoe:lateral:meia,repoe:montada:meia,repoe:costas:lateral,troca:guarda:borboleta,troca:guarda:em_pe,troca:lateral:joelho,troca:lateral:norte_sul,troca:montada:alta,troca:costas:brucos,troca:costas:tartaruga,levanta:guarda:1,levanta:meia:1,levanta:guarda:0,explode:guarda:1,explode:guarda:0"
const COLS := 7
## O mais que passa em cada medida. Só pode descer.
const TETO := {"corpo": 14.0, "salto": 30.0, "tremor": 0.6}
## Depois de assentar, em quantos quadros o vaivém de cada junta é somado: o tremor é a média por quadro.
const CALMA := 24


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
	print("%-24s %-5s %-34s %-20s %s" % ["TROCA", "", "corpo no corpo (cm)", "maior salto (cm)", "tremor (cm)"])
	for row in list.size():
		fails += await _one(list[row], spec, size, grid, row)
	if draw:
		grid.save_png(out)
	print("trocas_probe: ", "%d falha(s)" % fails if fails else "ok")
	quit(mini(fails, 1))


func _one(what: String, spec: Array, size: Vector2i, grid: Image, row: int) -> int:
	var kind := what.get_slice(":", 0)
	var burst := kind == "explode"
	if burst:
		kind = "levanta"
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
	if kind in ["solta", "dono"]:
		# `solta:PEGADA:SAIDA:QUEM`: a separação do clinch em pé, a partir da pegada pedida. `dono:PEGADA`: o outro toma o controle.
		base = {"r": 1, "t": 5.0, "side": 0, "dist": 2, "cage": from.begins_with("grade"), "pos": "clinch", "top": -1, "g": "", "grip": PEGADA[from], "control": 0, "space": 0.9 if from.begins_with("grade") else 0.0}
		view._tie.pin = from
	st.add_beat(base.merged({"type": "clinch"} if kind in ["solta", "dono"] else {"type": "queda", "td": "duas_pernas", "ok": true}))
	for i in 480 if from.begins_with("grade") else 170:
		st._process(DT)
		view._process(DT)
	var act := base.duplicate()
	act.type = kind
	match kind:
		"passa", "mat_return":
			act.g = to
		"dono":
			act.merge({"type": "clinch", "side": 1, "control": 1, "switch": true}, true)
		"solta":
			act.merge({"pos": "solto", "dist": 1, "side": maxi(0, int(what.get_slice(":", 3))) if what.count(":") > 2 else 1, "exit": to, "cage": from.begins_with("grade") and to != "giro", "space": 0.0 if not from.begins_with("grade") else 0.5 if to == "giro" else 0.84}, true)
			if to == "arbitro":
				act.referee = true
		"repoe":
			act.merge({"g": to, "side": 1, "from": from}, true)
		"raspa":
			act.merge({"g": to, "side": 1, "top": 1}, true)
		"levanta":
			act.merge({"g": "", "pos": "solto", "top": -1, "side": int(to)}, true)
			if burst:
				act.rise = "explosiva"
		"troca":
			act.merge({"type": "disputa", "attempt": "troca", "to": to, "gv": to, "by": 0, "partial": true, "side": 1, "hips": 0.3}, true)
	st.add_beat(act)
	var worst := {"corpo": [0.0, ""], "salto": [0.0, ""], "tremor": [0.0, ""]}
	var was: Array = [null, null]
	var pace: Array = [null, null]
	var shake := []
	for i in 2:
		var none := PackedFloat32Array()
		none.resize(LooseBody.COUNT)
		shake.append(none)
	var ticks := roundi((FightStage2D.BURST_S + 0.2 if burst else FightStage2D.RISE_S + 0.4 if kind == "levanta" else 1.05 if kind == "troca" else 1.4 if kind == "dono" else 1.0 if kind == "solta" else float(FightStage2D.DUR[kind])) * 60.0 / st.time_scale) + 30
	var turn := deg_to_rad(float(_arg("giro", "20")))
	var rise := deg_to_rad(float(_arg("alto", "20")))
	for tick in ticks:
		st._process(DT)
		view._process(DT)
		for i in 2:
			if not view._figs[i].has("spots") or (view._figs[i].spots as Array).is_empty():
				continue
			var p: PackedVector3Array = view._figs[i].spots[0]
			var track := _arg("segue", "").split(",")
			if track.size() == 4 and i == int(track[0]) and tick >= int(track[2]) and tick <= int(track[3]):
				var j := int(track[1])
				print("     q%d j%d mostrado %s passo %s pedido %s peso %.2f lance %s" % [tick, j, p[j], view._figs[i].get("steady", {}).get("raw", p)[j], view._figs[i].get("asked", [p])[0][j], view._floor.weight, st._act.get("type", "")])
			if was[i] != null and "--pulo" in OS.get_cmdline_user_args():
				for k in range(LooseBody.HEAD, p.size()):
					if p[k].distance_to(was[i][k]) * float(skins[i].cm) > 18.0:
						var up: Vector3 = p[k] - was[i][k]
						print("     q%d %s j%d %.0f cm (%s) %s -> %s" % [tick, "AB"[i], k, up.length() * float(skins[i].cm), up, was[i][k], p[k]])
			if was[i] != null:
				for k in range(LooseBody.HEAD, p.size()):
					_top(worst, "salto", p[k].distance_to(was[i][k]) * float(skins[i].cm), "%s j%d q%d" % ["AB"[i], k, tick])
				var now_pace := PackedVector3Array()
				for k in p.size():
					now_pace.append(p[k] - was[i][k])
				if pace[i] != null and tick >= ticks - CALMA and kind not in ["levanta", "solta", "dono"]:
					# Tremor: a junta anda para um lado num quadro e volta no outro.
					for k in range(LooseBody.HEAD, p.size()):
						if now_pace[k].dot(pace[i][k]) < 0.0:
							if "--tremor" in OS.get_cmdline_user_args() and (now_pace[k] - pace[i][k]).length() * float(skins[i].cm) > 1.5:
								print("     q%d %s j%d %.1f | passo %.1f chao %.1f" % [tick, "AB"[i], k, (now_pace[k] - pace[i][k]).length() * float(skins[i].cm), (view._figs[i].get("steady", {}).get("raw", p)[k] - p[k]).length() * float(skins[i].cm), (view._floor.shown[i][k] - p[k]).length() * float(skins[i].cm) if not (view._floor.shown[i] as PackedVector3Array).is_empty() else 0.0])
							shake[i][k] += (now_pace[k] - pace[i][k]).length() * float(skins[i].cm) / CALMA
							_top(worst, "tremor", shake[i][k], "%s j%d" % ["AB"[i], k])
				pace[i] = now_pace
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
			view._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	print("%-24s %-5s %5.1f %-28s %5.1f %-14s %5.1f %-14s %s" % [what, spec[0], worst.corpo[0], worst.corpo[1], worst.salto[0], worst.salto[1], worst.tremor[0], worst.tremor[1], "" if bad.is_empty() else "FALHA " + ",".join(bad)])
	view.queue_free()
	await process_frame
	return bad.size()


func _top(worst: Dictionary, key: String, v: float, where: String) -> void:
	if v > float(worst[key][0]):
		worst[key] = [v, where]
