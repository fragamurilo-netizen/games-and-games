extends SceneTree
## A câmera lenta mistura dois quadros da fita. No nocaute um deles pode vir sem os pés gravados: a mistura
## não pode pedir pés que não tem, nem o tronco da reprise falhar.
## godot --headless --path . --script res://tools/replay_mix_probe.gd

const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const PARTS: Array[float] = [0.1, 0.4, 0.6, 0.9]

var _wrong := 0
var _seen := 0
var _bare := 0


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var st := FightStage2D.new()
	st.setup(w, FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA"), FighterGenerator.make(w, "M77", 74.0, 0, false, "USA"))
	st.size = Vector2(640, 440)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var before: Array = []
	var full: Array = []
	for n in 480:
		if n == 60:
			for k: String in ["direto", "chute_alto"]:
				st.add_beat({"r": 1, "t": 1.0, "type": "golpe", "side": 0, "pos": "dist", "g": "", "top": 0, "cage": false, "dist": 1, "k": k, "code": "R", "hit": true, "dmg": 1.0, "z": "head", "zone": "head"})
			st.add_beat({"r": 1, "t": 2.0, "type": "fim", "side": 1, "pos": "dist", "g": "", "top": 0, "cage": false, "dist": 1, "ko": "em_pe", "m": "KO"})
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		if st.in_replay() or st.capture_tape.size() != 2:
			before = []
			continue
		var now: Array = st.capture_tape.duplicate()
		for i in 2:
			if (now[i][0] as Array).is_empty():
				continue
			if not (now[i][0][6] as PackedVector3Array).is_empty() and float(now[i][0][5]) > 0.05:
				full = now[i]
			if before.size() == 2 and not (before[i][0] as Array).is_empty():
				_check(before[i], now[i])
		before = now
	if full.is_empty():
		push_error("A luta não gravou nenhum quadro com os pés.")
		quit(1)
		return
	# O quadro que parava a reprise: o pé gravado some de um quadro para o outro, com peso de sobra no primeiro.
	var gone: Array = full.duplicate(true)
	gone[0][5] = 0.0
	gone[0][6] = PackedVector3Array()
	for pair: Array in [[full, gone], [gone, full]]:
		_check(pair[0], pair[1])
		for f in PARTS:
			var take: Array = Capture.between(pair[0], pair[1], f)
			var r: Rig2D = st.rigs[0]
			var j := r.joints_for(r.pose)
			j.gy = maxf((j.nl_an as Vector2).y, (j.fl_an as Vector2).y)
			var cap: Dictionary = view._capture.played(0, r, j, {}, take[0])
			Capture.torso(r, j, cap)
			if not (j.hip as Vector2).is_finite() or not cap.has("south"):
				_wrong += 1
	print("Mistura da reprise · %d misturas, %d com um quadro sem pés, %d erradas" % [_seen, _bare, _wrong])
	quit(1 if _wrong > 0 or _bare == 0 else 0)


func _check(a: Array, b: Array) -> void:
	if (a[0][6] as PackedVector3Array).is_empty() != (b[0][6] as PackedVector3Array).is_empty():
		_bare += 1
	for f in PARTS:
		var pose: Array = Capture.between(a, b, f)[0]
		_seen += 1
		if float(pose[5]) > 0.0 and (pose[6] as PackedVector3Array).is_empty():
			_wrong += 1
