extends SceneTree
## Pesagem da carreira, medidas do motor, apresentação da balança e alvos legais.
## godot --headless --path . --script res://tools/measures_probe.gd

var failures := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", msg)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 101
	var a := FighterGenerator.make(w, "M120", 71, 28)
	var b := FighterGenerator.make(w, "M120", 71, 28)
	w.fighters[a.id] = a
	w.fighters[b.id] = b
	a.natural_kg = 104.0
	b.natural_kg = 126.3
	a.height_cm = 181
	b.height_cm = 197
	a.reach_cm = 178
	b.reach_cm = 209
	var bout := Bout.new()
	bout.a = a.id
	bout.b = b.id
	bout.division = "M70"
	var humid := {"league": "zen", "weigh": "hidratacao"}
	check(is_equal_approx(WeightPlan.scale_limit(bout, {}), 70.8), "156 lb fora do título")
	check(is_equal_approx(WeightPlan.scale_limit(bout, humid), 77.1), "leve com hidratação")
	bout.title = true
	check(is_equal_approx(WeightPlan.scale_limit(bout, {}), 70.3), "155 lb pelo título")
	bout.division = "M120"
	var wi := Career.weigh_in(w, bout)
	check(wi.kg[0] <= 104.0 and wi.kg[0] >= 103.6 and a.id not in wi.missed, "pesado abaixo do teto")
	check(wi.night_kg[1] >= wi.kg[1] and wi.night_kg[1] <= b.natural_kg, "recuperação limitada")
	check(WeightPlan.night_kg(70, 77, "vespera") > WeightPlan.night_kg(70, 77, "mesmo_dia"), "tempo de recuperação")
	bout.title = false
	var saved := Bout.from_dict(JSON.parse_string(JSON.stringify(bout.to_dict())))
	check(is_equal_approx(WeightPlan.scale_limit(saved, {}), 120.2), "limite mantido depois de perder o título")
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	check(stage._weigh_in(a) == "—", "sem balança no arquivo antigo")
	stage.set_weigh(saved.weigh)
	var card := VersusCard.new(stage)
	var shown := card.rows().filter(func(row: Array) -> bool: return Fmt.kg(wi.kg[0]) in row)
	check(shown.size() == 1, "balança na transmissão")
	card.free()
	check(stage.rigs[0].inertia < stage.rigs[1].inertia, "inércia de cada lado")
	check(stage._attack_gap(0, "jab", "head") < stage._attack_gap(1, "jab", "head"), "entrada e alcance")
	stage.free()
	var engine := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 187
	var total := 0
	for name: String in ["sem_cotovelo", "unificadas", "asiaticas"]:
		var rules: Dictionary = Promotions.RULES[name]
		var knees := 0
		var high := 0
		var elbows := 0
		for cycle in 14:
			engine.setup(a, b, 3, false, rng, {"rules": rules, "night_kg": saved.weigh.night_kg, "narrate": true})
			check(is_equal_approx(float(engine.night_mass[1]), wi.night_kg[1]), "massa do save")
			check(engine._range_advantage(0, "jab", "head", 0) < 0.0 and engine._range_advantage(0, "uppercut", "head", 2) > 0.0, "distância e alavanca")
			engine.begin_round()
			engine._strike(0, 0, false, "cotovelada_corte")
			check((engine._last_strike in FightEngine.ELBOWS) == bool(rules.elbows), "cotovelada forçada")
			engine.pos = "chao"
			engine.gpos = "lateral"
			engine.top = 0
			for j in 26:
				if engine.finished:
					break
				engine._gnp(0)
			for beat: Dictionary in engine.beats:
				if beat.get("type") != "gnp" or not beat.get("hit", false):
					continue
				total += 1
				if beat.gk == "joelhada":
					knees += 1
					if beat.z == "head":
						high += 1
				if beat.gk == "cotovelada":
					elbows += 1
		check(knees > 0 and (high > 0) == bool(rules.ground_knees), "joelhada no chão em " + name)
		check((elbows > 0) == bool(rules.elbows), "cotovelada no chão em " + name)
		print(name, " · joelhadas na cabeça ", high, "/", knees, " · cotoveladas ", elbows)
	print("Balança ", wi.kg, " · na luta ", wi.night_kg, " · contatos no chão ", total, " · falhas ", failures)
	quit(int(failures > 0))
