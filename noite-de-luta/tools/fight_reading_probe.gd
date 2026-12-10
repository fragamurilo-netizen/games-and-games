extends SceneTree
## "Por que ganhou ou perdeu" (FightReading): roda lutas com o plano sugerido ou sorteado no canto A
## e mostra quantas frases cada luta ganha, as mais comuns e exemplos.
## godot --headless --path . --script res://tools/fight_reading_probe.gd -- [--n=400] [--seed=7]


func _initialize() -> void:
	var n := 400
	var seed_v := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var divs: Array = DataDB.divisions()
	var count := {}
	var by_n := [0, 0, 0, 0]
	var kinds := {}
	var tone_match := 0
	var decided := 0
	var samples: Array = []
	for i in n:
		var d: Dictionary = divs[i % divs.size()]
		var lvl := w.rng.randf_range(50.0, 80.0)
		var fa := FighterGenerator.make(w, String(d["id"]), lvl + w.rng.randf_range(-5.0, 5.0))
		var fb := FighterGenerator.make(w, String(d["id"]), lvl + w.rng.randf_range(-5.0, 5.0))
		var e := FightEngine.new()
		e.setup(fa, fb, 5 if i % 10 == 0 else 3, false, w.rng, {"ko": float(d["ko"])})
		if i % 2 == 1:
			var p := FightPlan.DEFAULT.duplicate()
			for f: Array in FightPlan.FIELDS:
				p[f[0]] = w.rng.randi_range(0, (f[2] as Array).size() - 1)
			e.set_plan(0, p)
		var res := e.run_all()
		var lines := FightReading.explain(e, 0)
		by_n[mini(lines.size(), 3)] += 1
		var win := int(res.get("winner", -1))
		if win >= 0 and not lines.is_empty():
			decided += 1
			if int((lines[0] as Array)[1]) == (1 if win == 0 else -1):
				tone_match += 1
		for ln: Array in lines:
			var key := String(ln[0]).split(":")[0].rstrip("0123456789 .º")
			kinds[key] = int(kinds.get(key, 0)) + 1
		if samples.size() < 12 and not lines.is_empty():
			samples.append("%s %s · %s" % ["V" if win == 0 else ("D" if win == 1 else "E"), String(res.get("method", "")), " | ".join(lines.map(func(x: Array) -> String: return String(x[0])))])
	print("lutas %d · frases por luta: 0=%d 1=%d 2=%d 3=%d" % [n, by_n[0], by_n[1], by_n[2], by_n[3]])
	print("primeira frase no tom do resultado: %d de %d" % [tone_match, decided])
	var ks: Array = kinds.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return int(kinds[a]) > int(kinds[b]))
	for k: String in ks:
		print("  %4d  %s" % [int(kinds[k]), k])
	for s: String in samples:
		print("  ", s)
	quit()
