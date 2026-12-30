extends SceneTree
## Grava, a cada quadro, por onde andam bacia, cabeça, mãos e pés dos dois numa luta de verdade do motor.
## godot --headless --path . --script res://tools/luta_viva_probe.gd -- --par=boxe,muay_thai --semente=11 --secs=60 --csv=/tmp/a.csv
## Quem resume e compara com luta de verdade é o tools/luta_viva.py.


func _initialize() -> void:
	var pair := PackedStringArray(["boxe", "muay_thai"])
	var seed_v := 11
	var secs := 60.0
	var path := "/tmp/luta_viva.csv"
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--par="):
			pair = v.split(",")
		elif a.begins_with("--semente="):
			seed_v = int(v)
		elif a.begins_with("--secs="):
			secs = float(v)
		elif a.begins_with("--csv="):
			path = v
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var out := FileAccess.open(path, FileAccess.WRITE)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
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
			var b: Dictionary = e.beats[bi]
			out.store_line("B,%.3f,%s,%d,%s,%s,%s,%s" % [real, b.type, int(b.get("side", -1)), b.get("k", ""), b.get("z", ""), b.get("hit", ""), b.get("ci", 0)])
			st.add_beat(b)
			bi += 1
		st._process(dt)
		view._process(dt)
		real += dt
		var act: Dictionary = st._act
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var rig: Rig2D = st.rigs[i]
			var p: PackedVector3Array = PackedVector3Array()
			if not (fig.get("spots", []) as Array).is_empty():
				p = fig.spots[0]
			if p.size() < 17:
				continue
			var at: Transform3D = (fig.root as Node3D).transform
			var legs := (rig.thigh_length + rig.shin_length) * float(fig.joints.U)
			var row := PackedStringArray(["F", "%.3f" % real, str(i), String(act.get("type", "-")), str(act.get("side", -1)), String((act.get("b", {}) as Dictionary).get("k", "")), "%.3f" % float(act.get("p", 0.0)), String(st.st.pos), "%.3f" % legs])
			for n in 17:
				var q: Vector3 = at * p[n]
				row.append("%.3f" % q.x)
				row.append("%.3f" % q.y)
				row.append("%.3f" % q.z)
			out.store_line(",".join(row))
	out.close()
	print("gravado %s" % path)
	quit()
