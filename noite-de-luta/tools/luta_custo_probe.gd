extends SceneTree
## Quanto custa montar cada quadro da luta 3D no processador (sem desenhar), por situação. É a parte do tempo que cresce
## com esqueleto, contato e tecido; a placa de vídeo fica com `arena_fps_probe.gd`.
## godot --headless --path . --script res://tools/luta_custo_probe.gd -- [--lutas=boxe:muay_thai:11,...] [--secs=40] [--teto=MS] [--qualidade=1]
## Cada luta corre em passos fixos de 1/60 s. `--teto` reprova quando a média passa do limite, em milissegundos.

const STEP := 1.0 / 60.0

var _cost := {}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	AppSettings.fight_quality = int(_arg("qualidade", "1"))
	AppSettings.sound = false
	for one in _arg("lutas", "boxe:muay_thai:11,wrestling:boxe:29,jiu_jitsu:kickboxing:54").split(","):
		var c := one.split(":")
		await _fight(c[0], c[1], int(c[2]), float(_arg("secs", "40")))
	var all: Array = []
	print("%-12s %7s %8s %8s %8s %8s" % ["situação", "quadros", "média", "mediana", "p95", "pior"])
	for tag: String in _cost:
		all.append_array(_cost[tag])
		_line(tag, _cost[tag])
	_line("tudo", all)
	var mean := _mean(all)
	var most := float(_arg("teto", "0"))
	var bad := most > 0.0 and mean > most
	print("Custo da luta | %.2f ms por quadro%s" % [mean, " | acima do teto de %.2f" % most if bad else ""])
	quit(int(bad))


static func _mean(v: Array) -> float:
	var sum := 0.0
	for x: float in v:
		sum += x
	return sum / maxi(1, v.size())


func _line(tag: String, v: Array) -> void:
	var o := v.duplicate()
	o.sort()
	print("%-12s %7d %8.2f %8.2f %8.2f %8.2f" % [tag, v.size(), _mean(v), o[o.size() / 2], o[mini(o.size() - 1, int(o.size() * 0.95))], o[-1]])


func _fight(ba: String, bb: String, seed_v: int, secs: float) -> void:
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
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var real := 0.0
	var bi := 0
	while not e.is_over() and real < secs:
		e.begin_round()
		var clock := 0.0
		var tail := 0.0
		while real < secs:
			if not st.holding():
				clock += STEP
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			var at := Time.get_ticks_usec()
			st._process(STEP)
			view._process(STEP)
			real += STEP
			var spent := float(Time.get_ticks_usec() - at) / 1000.0
			# Os primeiros quadros montam malha e texturas: não são o custo de lutar.
			if real > 1.0:
				var tag := "reprise" if st.in_replay() else ("golpe" if String(st._act.get("type", "")) == "golpe" else String(st.st.get("pos", "solto")))
				if not _cost.has(tag):
					_cost[tag] = []
				(_cost[tag] as Array).append(spent)
			if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
				tail += STEP
				if st.idle() or tail > 40.0:
					break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	view.queue_free()
	st.queue_free()
	await process_frame
