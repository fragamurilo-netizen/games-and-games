extends SceneTree
## Mesmo confronto, mesmos planos e mesma semente: conferir o motor com e sem transmissão.

func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 2077
	var warnings := 0
	var restarts := 0
	var n := 0
	for div: Dictionary in DataDB.divisions():
		for k in 12:
			var fa := FighterGenerator.make(w, div["id"], 68.0)
			var fb := FighterGenerator.make(w, div["id"], 68.0)
			var expected: Dictionary
			var expected_damage: Array
			for live: bool in [false, true]:
				var rng := RandomNumberGenerator.new()
				rng.seed = 900 + n
				var sim := FightEngine.new()
				sim.setup(fa, fb, 5 if k % 3 == 0 else 3, false, rng, {"narrate": live, "ko": div["ko"]})
				var result := sim.run_all()
				if not live:
					expected = result
					expected_damage = sim.round_damage
					continue
				if sim.round_damage != expected_damage or sim.round_damage.size() != sim.round_no:
					printerr("Dano por round divergiu na semente ", rng.seed)
					quit(1)
					return
				if expected != result:
					printerr("Resultado divergiu com a narração na semente ", rng.seed)
					quit(1)
					return
				for pair: Array in sim.round_damage:
					for v: Array in pair:
						var trend: Array = v[FightDamage.TREND]
						if trend.max() != v[FightDamage.PEAK] or trend.size() > 10:
							printerr("Série de sangramento inconsistente na semente ", rng.seed)
							quit(1)
							return
				for beat: Dictionary in sim.beats:
					if beat["type"] == "aviso":
						warnings += 1
					if beat.get("referee", false):
						restarts += 1
			n += 1
	if not _score_scenarios():
		printerr("O cartão contrariou a prioridade de impacto ou atribuiu 10–8 por controle.")
		quit(1)
		return
	if restarts == 0 or warnings < restarts:
		printerr("A amostra não confirmou o aviso e a retomada.")
		quit(1)
		return
	print(n, " pares idênticos; avisos: ", warnings, "; retomadas: ", restarts)
	quit()



func _score_scenarios() -> bool:
	var sim := FightEngine.new()
	for _j in 3:
		sim.judges.append({"st": 1.0, "gr": 1.0, "ag": 0.3, "noise": 1.0})
	# Mesmo controle longo perde para impacto claro. Sem impacto, vale o controle.
	for damage: float in [4.0, 0.0]:
		var red := sim._blank_stats()
		var blue := sim._blank_stats()
		red["ctrl"] = 245.0
		blue["dmg"] = damage
		sim.round_stats.append([red, blue])
		sim._score_round()
		var expected := [9, 10] if damage > 0 else [10, 9]
		for card: Array in sim.cards:
			if card.back() != expected:
				return false
	return true
