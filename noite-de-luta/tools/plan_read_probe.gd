extends SceneTree
## Quanto o plano de luta pesa: lutadores do mesmo nível, o canto B sempre com o plano sugerido e o
## canto A com cada plano abaixo, nas mesmas sementes. Alvo (estudo de melhorias): quem lê tudo
## perto de 65%, o técnico médio perto de 53%, o sugerido perto de 50%.
## godot --headless --path . --script res://tools/plan_read_probe.gd -- [--n=240] [--seeds=6]


func _run(fa: Fighter, fb: Fighter, seed_v: int, plan: Dictionary, ko: float) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, r, {"narrate": false, "ko": ko})
	e.set_plan(0, plan)
	return int(e.run_all()["winner"])


func _opposite(p: Dictionary) -> Dictionary:
	var q := p.duplicate()
	q["jogo"] = 2 - int(p["jogo"])
	q["distancia"] = 2 - int(p["distancia"])
	q["postura"] = 2 - int(p["postura"])
	q["por_baixo"] = 2 - int(p["por_baixo"])
	q["por_cima"] = 3 if int(p["por_cima"]) != 3 else 0
	return q


func _initialize() -> void:
	var n := 240
	var seeds := 6
	var world_seed := 99
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--k="):
			FightTells.gain_k = float(a.substr(4))
		elif a.begins_with("--mundo="):
			world_seed = int(a.substr(8))
		elif a.begins_with("--general="):
			FightTells.general = float(a.substr(10))
	var w := GameWorld.new()
	w.rng.seed = world_seed
	var names := ["sugerido", "técnico fraco (20)", "técnico médio (50)", "técnico bom (80)", "lê tudo", "oposto"]
	var wins := {}
	var tot := {}
	for k: String in names:
		wins[k] = 0
		tot[k] = 0
	var ntells := 0
	var divs := DataDB.divisions()
	for i in n:
		var d: Dictionary = divs[i % divs.size()]
		var lvl := w.rng.randf_range(50.0, 80.0)
		var fa := FighterGenerator.make(w, String(d["id"]), lvl)
		var fb := FighterGenerator.make(w, String(d["id"]), lvl)
		ntells += FightTells.of(fb).size()
		var sug := FightPlan.suggest(fa, fb)
		var plans := {"sugerido": sug, "técnico fraco (20)": FightTells.plan_for(fa, fb, 20.0, i),
			"técnico médio (50)": FightTells.plan_for(fa, fb, 50.0, i), "técnico bom (80)": FightTells.plan_for(fa, fb, 80.0, i),
			"lê tudo": FightTells.full_read(fa, fb), "oposto": _opposite(sug)}
		for s in seeds:
			for k: String in names:
				var wv := _run(fa, fb, i * 1000 + s, plans[k], float(d["ko"]))
				if wv >= 0:
					tot[k] += 1
					if wv == 0:
						wins[k] += 1
	print("tendências por lutador: %.2f" % (ntells / float(n)))
	for k: String in names:
		print("%-20s vence %5.1f%%  (%d lutas)" % [k, wins[k] * 100.0 / maxf(1.0, tot[k]), tot[k]])
	quit()
