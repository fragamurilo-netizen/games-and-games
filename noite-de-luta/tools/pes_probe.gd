extends SceneTree
## godot --headless --path . --script res://tools/pes_probe.gd -- [--secs=90] [--par=boxe,muay_thai] [--semente=11] [--csv=arq.csv]
## Pé apoiado que escorrega, em pé: mede a ponta e o calcanhar de cada pé enquanto ele está na lona e diz em que
## situação ele anda (lance, quanto a passada gravada manda, se o passo gravado o considera preso).
## Serve para achar de onde vem o escorregão; a prova que cobra é tools/defeitos_probe.gd.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const DT := 1.0 / 60.0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var secs := float(_arg("secs", "90"))
	var pair := _arg("par", "boxe,muay_thai").split(",")
	var seed_v := int(_arg("semente", "11"))
	var csv: FileAccess = FileAccess.open(_arg("csv", ""), FileAccess.WRITE) if _arg("csv", "") != "" else null
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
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
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var clock := 0.0
	var bi := 0
	var real := 0.0
	var was: Array = [PackedVector3Array(), PackedVector3Array()]
	var groups := {}
	e.begin_round()
	while real < secs and e.round_live:
		if not st.holding():
			clock += DT
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(DT)
		view._process(DT)
		real += DT
		var type := String(st._act.get("type", "-"))
		var pos := String(st.st.get("pos", ""))
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var rig: Rig2D = st.rigs[i]
			var spots: Array = fig.get("spots", [])
			if spots.is_empty() or pos != "solto" or rig.ko:
				was[i] = PackedVector3Array()
				continue
			var at: Transform3D = (fig.root as Node3D).transform
			var u := float(fig.joints.U)
			var p := PackedVector3Array()
			for n in 17:
				p.append(at * (spots[0] as PackedVector3Array)[n])
			var old: PackedVector3Array = was[i]
			was[i] = p
			if old.size() != 17 or p[LooseBody.HIP].y < 2.2 * u:
				continue
			var firm := float(view._capture._firm[i])
			for s in 2:
				var near := rig.dir * (1.0 if s == 0 else -1.0) > 0.0
				var ld := "nl" if near else "fl"
				var n := 1 if ld.begins_with(rig.lead()) else 0
				var toe := p[LooseBody.TO + s]
				var an := p[LooseBody.AN + s]
				var down := toe.y < 0.10 * u and old[LooseBody.TO + s].y < 0.10 * u
				if not down:
					continue
				var v_toe := ((toe - old[LooseBody.TO + s]) * Vector3(1, 0, 1)).length() / u / DT
				var v_an := ((an - old[LooseBody.AN + s]) * Vector3(1, 0, 1)).length() / u / DT
				var held: bool = view._capture._walk[i]._held[n] if view._capture._walk[i].live() else false
				var free := float(rig._free_w[ld])
				var key := "%s firme=%s preso=%s livre=%s %s" % [type.rpad(7), "alto" if firm > 0.9 else ("meio" if firm > 0.1 else "zero"), "s" if held else "n", "s" if free > 0.05 else "n", "frente" if n == 1 else "tras"]
				var g: Array = groups.get(key, [0, 0.0, 0, 0.0])
				g[0] = int(g[0]) + 1
				g[1] = float(g[1]) + v_toe
				g[2] = int(g[2]) + (1 if v_toe > 1.5 else 0)
				g[3] = float(g[3]) + v_an
				groups[key] = g
				if csv != null:
					csv.store_line("%.3f,%d,%d,%s,%.2f,%d,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f" % [real, i, n, type, firm, int(held), free, v_toe, v_an, toe.x, toe.z, an.y / u, rig.px])
	var keys := groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(groups[a][0]) > int(groups[b][0]))
	var total := 0
	var fast := 0
	print("\nPÉ NA LONA, por situação (quadros, ponta média U/s, %% acima de 1,5 U/s, tornozelo médio U/s)")
	for k: String in keys:
		var g: Array = groups[k]
		total += int(g[0])
		fast += int(g[2])
		print("  %-50s %6d  %5.2f  %5.1f%%  %5.2f" % [k, g[0], float(g[1]) / float(g[0]), 100.0 * float(g[2]) / float(g[0]), float(g[3]) / float(g[0])])
	print("  total %d quadros de pé na lona, %.1f%% com a ponta acima de 1,5 U/s" % [total, 100.0 * fast / maxf(1.0, total)])
	if csv != null:
		csv.close()
	quit()
