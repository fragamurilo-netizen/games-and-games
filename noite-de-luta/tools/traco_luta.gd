extends SceneTree
## Grava as juntas dos dois atletas na vista 3D, sem desenhar nada, para ver e medir o movimento em segundos.
## godot --headless --path . --script res://tools/traco_luta.gd -- --out=/tmp/traco.bin [--par=boxe,mma] [--semente=21] [--ate=40] [--div=M77]
## Cada quadro (60 por segundo) tem 2 atletas de 17 pontos (ordem de loose_body_3d.gd) e 2 números por atleta: golpe (0/1) e lado.

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return d


func _initialize() -> void:
	AppSettings.fight_quality = 1
	AppSettings.sound = false
	var out := StreamPeerBuffer.new()
	var pair := _arg("par", "boxe,mma").split(",")
	var seed_v := int(_arg("semente", "21"))
	var div := _arg("div", "M77")
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": false})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(640, 360)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(640, 360)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	e.begin_round()
	for tick in int(float(_arg("ate", "40")) * 60.0):
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(dt)
		view._process(dt)
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var spots: PackedVector3Array = fig.spots[0] if fig.has("spots") else PackedVector3Array()
			for n in 17:
				var p := spots[n] if n < spots.size() else Vector3.ZERO
				for v: float in [p.x, p.y, p.z]:
					out.put_float(v)
			var mine := int(st._act.get("side", -1)) == i and String(st._act.get("type", "")) in ["golpe", "gnp"]
			out.put_float(1.0 if mine else (2.0 if String(st._act.get("type", "")) not in ["", "pausa", "move", "estudo"] else 0.0))
			out.put_float({"solto": 0.0, "clinch": 1.0, "chao": 2.0}.get(String(st.st.pos), 3.0))
	var f := FileAccess.open(_arg("out", "/tmp/traco.bin"), FileAccess.WRITE)
	f.store_buffer(out.data_array)
	f.close()
	print("quadros gravados")
	quit()
