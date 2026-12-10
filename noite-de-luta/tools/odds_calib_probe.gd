extends SceneTree
## Calibragem da chance mostrada nas propostas (OfferRead.chance): pares da mesma categoria num
## mundo jogado, a chance das apostas (Combate.odds) contra o motor de luta (várias lutas com o
## plano sugerido dos dois lados), por faixa de chance.
## godot --headless --path . --script res://tools/odds_calib_probe.gd -- [--pairs=300] [--fights=16] [--weeks=26]

func _initialize() -> void:
	var pairs := 300
	var fights := 16
	var weeks := 26
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pairs="):
			pairs = int(a.substr(8))
		elif a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), Career.START_FUNDS[1], 2027)
	for i in weeks:
		Career.advance_week(w, true)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var rows: Array = []
	var t0 := Time.get_ticks_msec()
	var runs := 0
	var divs := DataDB.divisions()
	while rows.size() < pairs:
		var d: Dictionary = divs[r.randi_range(0, divs.size() - 1)]
		var lst: Array = w.in_division(String(d["id"])).filter(func(f: Fighter) -> bool: return f.is_pro() and not f.retired)
		if lst.size() < 2:
			continue
		var fa: Fighter = lst[r.randi_range(0, lst.size() - 1)]
		var fb: Fighter = lst[r.randi_range(0, lst.size() - 1)]
		if fa.id == fb.id:
			continue
		var p := Combate.odds(fa, fb)
		var won := 0
		var n := 0
		for s in fights:
			var rr := RandomNumberGenerator.new()
			rr.seed = rows.size() * 100 + s
			var e := FightEngine.new()
			e.setup(fa, fb, 3, false, rr, {"narrate": false, "ko": float(d["ko"])})
			e.set_plan(0, FightPlan.suggest(fa, fb))
			e.set_plan(1, FightPlan.suggest(fb, fa))
			var wv := int(e.run_all()["winner"])
			runs += 1
			if wv >= 0:
				n += 1
				if wv == 0:
					won += 1
		if n > 0:
			rows.append([p, won / float(n), fa.level() - fb.level(), fa.rating - fb.rating])
	var ms := Time.get_ticks_msec() - t0
	print("%d lutas em %d ms (%.1f ms por luta)" % [runs, ms, ms / float(runs)])
	var buckets := [[0.0, 0.3], [0.3, 0.45], [0.45, 0.55], [0.55, 0.7], [0.7, 1.0]]
	for bk: Array in buckets:
		var sp := 0.0
		var sa := 0.0
		var c := 0
		for x: Array in rows:
			if float(x[0]) >= float(bk[0]) and float(x[0]) < float(bk[1]):
				sp += float(x[0])
				sa += float(x[1])
				c += 1
		if c > 0:
			print("apostas %.2f–%.2f: %3d pares · média apostas %.0f%% · motor %.0f%%" % [bk[0], bk[1], c, sp / c * 100.0, sa / c * 100.0])
	# Só o nível: quanto cada ponto de diferença vale no motor.
	var lv_b := [[-99, -6], [-6, -2], [-2, 2], [2, 6], [6, 99]]
	for bk: Array in lv_b:
		var sa := 0.0
		var c := 0
		for x: Array in rows:
			if float(x[2]) >= float(bk[0]) and float(x[2]) < float(bk[1]):
				sa += float(x[1])
				c += 1
		if c > 0:
			print("nível %+d a %+d: %3d pares · motor %.0f%%" % [bk[0], bk[1], c, sa / c * 100.0])
	quit()
