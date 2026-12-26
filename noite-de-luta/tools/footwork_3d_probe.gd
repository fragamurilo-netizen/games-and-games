extends SceneTree
## godot --headless --path . --script res://tools/footwork_3d_probe.gd -- [--secs=30] [--seeds=1] [--par=0] [--out=arquivo.csv]
## Anda pela luta de verdade do motor com a vista 3D ligada e lê os pontos que a malha usa.
## `--out` grava um quadro por linha (tempo, atleta, lance, fase e 17 pontos) para comparar com a
## captura de movimento em tools/captura/comparar.py.
## Com tela (xvfb), `--fotos=inicio,fim,cada` e `--tira=arquivo.png` montam a tira daquele trecho, em
## segundos e quadros; `--perto` põe a câmera de lado, na altura do quadril. `--golpes=a:zona,b:zona` troca os
## golpes em pé da luta por esses, em ordem, para ver um golpe raro sem esperar por ele.

const W := 480
const H := 320

var _snaps := PackedFloat64Array()
var _near := false
var _swap := PackedStringArray()
var _turn := 0
var _shots: Array[Image] = []

const PAIRS := [["boxe", "muay_thai"], ["wrestling", "karate"]]


func _initialize() -> void:
	var secs := 30.0
	var seeds := 1
	var only := -1
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	var out: FileAccess = null
	var strip := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--par="):
			only = int(a.get_slice("=", 1))
		elif a.begins_with("--fotos="):
			_snaps = a.get_slice("=", 1).split_floats(",")
			secs = _snaps[1]
		elif a.begins_with("--tira="):
			strip = a.get_slice("=", 1)
		elif a.begins_with("--golpes="):
			_swap = a.get_slice("=", 1).split(",")
		elif a == "--perto":
			_near = true
		elif a.begins_with("--out="):
			out = FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
	for n in PAIRS.size():
		if only >= 0 and n != only:
			continue
		var p: Array = PAIRS[n]
		for s in seeds:
			await _run(String(p[0]), String(p[1]), 11 + s * 7, secs, out)
	if strip != "" and not _shots.is_empty():
		var cols := 4
		var sheet := Image.create(cols * (W + 4), ceili(_shots.size() / float(cols)) * (H + 4), false, Image.FORMAT_RGB8)
		for n in _shots.size():
			_shots[n].convert(Image.FORMAT_RGB8)
			sheet.blit_rect(_shots[n], Rect2i(0, 0, W, H), Vector2i((n % cols) * (W + 4), (n / cols) * (H + 4)))
		sheet.save_png(strip)
	quit()


func _dress(beat: Dictionary) -> Dictionary:
	if _swap.is_empty() or beat.get("type", "") != "golpe" or beat.get("pos", "solto") != "solto":
		return beat
	var pick := _swap[_turn % _swap.size()].split(":")
	_turn += 1
	var out := beat.duplicate(true)
	out.k = pick[0]
	out.z = pick[1] if pick.size() > 1 else "body"
	return out


func _run(ba: String, bb: String, seed_v: int, secs: float, out: FileAccess) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(W, H)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(W, H)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var real := 0.0
	e.begin_round()
	while real < secs and e.round_live:
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(_dress(e.beats[bi]))
			bi += 1
		st._process(dt)
		view._process(dt)
		real += dt
		if _snaps.size() == 3 and real >= _snaps[0] and roundi(real / dt) % int(_snaps[2]) == 0:
			if _near:
				var mid := ((view._figs[0].frame_hip as Vector3) + (view._figs[1].frame_hip as Vector3)) * 0.5
				view._cam.fov = 40.0
				view._cam.look_at_from_position(Vector3(mid.x, 4.2, 17.5), Vector3(mid.x, 3.4, 0.0))
				view._hud.visible = false
			await process_frame
			await process_frame
			_shots.append(root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)))
		if out == null:
			continue
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var spots: Array = fig.get("spots", [])
			if spots.is_empty():
				continue
			var row := PackedStringArray(["%s-%s-%d" % [ba, bb, seed_v], "%.4f" % real, str(i), String(st._act.get("type", "-")), "%.3f" % float(st._act.get("p", 0.0)),
				str(int(st._act.get("side", -1))), String((st._act.get("b", {}) as Dictionary).get("k", "")), String(st.st.get("pos", "")), "%.3f" % float(st.rigs[i].dir)])
			for p: Vector3 in spots[0]:
				var q: Vector3 = (fig.root as Node3D).transform * p
				row.append("%.4f,%.4f,%.4f" % [q.x, q.y, q.z])
			# De onde vem o deslocamento: palco, pose, eixo lateral e quanto falta para a troca.
			var rig: Rig2D = st.rigs[i]
			row.append("%.4f,%.4f,%.4f,%.3f,%.3f" % [rig.px, float(rig.pose.get("x", 0.0)) * rig.dir, float(rig.pose.get("orbit", 0.0)), st._eng, float(st._act.get("step_in", 0.0))])
			var walk = view._capture._walk[i]
			row.append("%.3f,%.1f,%d,%d,%.2f,%.2f,%.3f,%.3f,%.3f,%.3f,%.2f" % [view._capture._firm[i], walk.at, int(walk._held[0]), int(walk._held[1]), walk._own[0], walk._own[1], walk.toes[0].x, walk.toes[0].z, walk.toes[1].x, walk.toes[1].z, maxf(rig._free_w.nl, rig._free_w.fl)])
			out.store_line(",".join(row))
	view.queue_free()
	st.queue_free()
	await process_frame
