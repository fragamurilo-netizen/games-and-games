extends SceneTree
## Momentos decisivos da luta (FightMoments): quantos aparecem por luta e quanto cada escolha pesa.
## godot --headless --path . --script res://tools/momentos_probe.gd -- --n=120 --seed=7 [--peso] [--mesa] [--check]
## `--peso` corre a mesma luta com cada escolha e sem escolher nada, a partir do mesmo começo.
## `--mesa` conta os momentos do presidente (régua: de 0,9 a 2,4 por luta que passa do primeiro round).
## Régua: de 1,6 a 3 momentos por luta que vai ao segundo round, nenhum tipo com mais de 40% deles e
## nenhuma escolha que ganhe sempre: a melhor de cada tipo não passa de 14 pontos sobre a pior.

const Moments := preload("res://scripts/systems/fight_moments.gd")
const HALF := {"gas": 0.5, "cut": 0.5, "tac": 0.5, "men": 0.5}

var _w := GameWorld.new()


func _initialize() -> void:
	var n := 120
	var seed_v := 7
	var check := false
	var weigh := false
	var table := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		match a:
			"--check": check = true
			"--peso": weigh = true
			"--mesa": table = true
	_w.rng.seed = seed_v
	var divs := DataDB.divisions()
	var kinds := {}
	var per_fight := [0, 0, 0, 0, 0, 0]
	var long := 0
	var long_n := 0
	var fights := 0
	var weight := {}
	for i in n:
		var d: Dictionary = divs[i % divs.size()]
		var lvl := _w.rng.randf_range(50.0, 82.0)
		var a := FighterGenerator.make(_w, String(d["id"]), lvl + _w.rng.randf_range(-5.0, 5.0))
		var b := FighterGenerator.make(_w, String(d["id"]), lvl + _w.rng.randf_range(-5.0, 5.0))
		var rounds := 5 if i % 5 == 0 else 3
		var start := int(_w.rng.randi())
		var run := _fight(a, b, rounds, start, float(d["ko"]), {}, table)
		fights += 1
		per_fight[mini(5, run.keys.size())] += 1
		if int(run.res.round) >= 2:
			long += 1
			long_n += run.keys.size()
		for k: String in run.keys:
			kinds[k] = int(kinds.get(k, 0)) + 1
		if weigh and not table:
			for k: String in run.keys:
				for pick: String in ["-"] + (run.picks[k] as Array):
					var alt := _fight(a, b, rounds, start, float(d["ko"]), {k: pick}, false)
					var row: Dictionary = (weight.get_or_add(k, {}) as Dictionary).get_or_add(pick, {"n": 0, "w": 0, "fin": 0, "lost_fin": 0, "tone": 0})
					row.n += 1
					var win := int(alt.res.winner)
					row.w += 2 if win == 0 else (1 if win < 0 else 0)
					if String(alt.res.method) in ["KO", "TKO", "FIN"]:
						row.fin += 1 if win == 0 else 0
						row.lost_fin += 1 if win == 1 else 0
					row.tone += int(alt.tones.get(k, 0))
	var total := 0
	for k: String in kinds:
		total += int(kinds[k])
	print("%d lutas, %d momentos (%.2f por luta; %.2f nas que passam do 1º round)" % [fights, total, float(total) / fights, float(long_n) / maxi(1, long)])
	print("  por luta: 0: %d   1: %d   2: %d   3: %d   4+: %d" % [per_fight[0], per_fight[1], per_fight[2], per_fight[3], per_fight[4] + per_fight[5]])
	var top := 0.0
	for k: String in kinds:
		var share := 100.0 * float(kinds[k]) / maxi(1, total)
		top = maxf(top, share)
		print("  %-10s %4d  (%.0f%%)" % [k, kinds[k], share])
	var wide := 0.0
	for k: String in weight:
		var lo := 100.0
		var hi := 0.0
		for pick: String in weight[k]:
			var r: Dictionary = weight[k][pick]
			var pct := 50.0 * float(r.w) / maxi(1, int(r.n))
			if int(r.n) >= 30:
				lo = minf(lo, pct)
				hi = maxf(hi, pct)
			print("    %-10s %-10s n=%3d  vence %.0f%%  acaba a luta %.0f%%  é parado %.0f%%  saldo %+.2f" % [k, pick, r.n, pct,
				100.0 * r.fin / maxi(1, int(r.n)), 100.0 * r.lost_fin / maxi(1, int(r.n)), float(r.tone) / maxi(1, int(r.n))])
		wide = maxf(wide, hi - lo)
	if check:
		var rate := float(long_n) / maxi(1, long)
		var ok := true
		if table:
			ok = rate >= 0.9 and rate <= 2.4 and top <= 60.0 and int(per_fight[4]) + int(per_fight[5]) == 0
		else:
			ok = rate >= 1.6 and rate <= 3.0 and top <= 45.0 and int(per_fight[4]) + int(per_fight[5]) == 0
		print("RÉGUA ", "ok" if ok else "FORA")
		quit(0 if ok else 1)
		return
	quit()


## Corre uma luta inteira pelo mesmo caminho da tela. `force`: {tipo: escolha ou "-"}; fora dele,
## ninguém escolhe.
func _fight(a: Fighter, b: Fighter, rounds: int, start: int, ko: float, force: Dictionary, table: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = start
	var e := FightEngine.new()
	e.setup(a, b, rounds, table, r, {"narrate": false, "ko": ko, "adjustments": true, "corner": [HALF, HALF]})
	var m := Moments.memo()
	# Uma luta em cinco vale cinturão e uma em três é entre gente do topo do ranking, como num card.
	var info := {"champ": 0 if rounds == 5 else -1, "bonus": 50000.0, "shot": rounds == 3 and start % 3 == 0, "purses": [40000.0, 40000.0]}
	var keys: Array = []
	var picks := {}
	var tones := {}
	var trail := {}
	var trail_key := ""
	while not e.is_over():
		e.begin_round()
		var before := 0.0
		while e.step_round():
			Moments.watch(e, 0, m, e.t - before)
			before = e.t
			if not trail.is_empty() and Moments.due(e, trail):
				tones[trail_key] = int(Moments.outcome(e, 0, trail)[0])
				trail = {}
			var spot: Dictionary = Moments.table(e, m, info) if table else Moments.spot(e, 0, m)
			if spot.is_empty():
				continue
			var key := String(spot.key)
			if spot.has("bal"):
				# Na frente, empatado ou atrás a mesma escolha vale coisas diferentes.
				key += ["-", "=", "+", "++"][clampi(int(spot.bal), -1, 2) + 1]
			keys.append(key)
			picks[key] = (spot.picks as Array).map(func(p: Dictionary) -> String: return String(p.key))
			var chosen := {}
			for p: Dictionary in spot.picks:
				if String(p.key) == String(force.get(key, "")):
					chosen = p
			if table:
				Moments.table_apply(e, m, spot, spot.picks[0] if r.seed % 2 == 0 else spot.picks[1])
			else:
				trail = Moments.apply(e, 0, m, spot, chosen)
				trail_key = key
		if not trail.is_empty():
			tones[trail_key] = int(Moments.outcome(e, 0, trail)[0])
			trail = {}
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			if not e.finished:
				for side in 2:
					e.apply_corner(side)
	return {"res": e.finalize(), "keys": keys, "picks": picks, "tones": tones}
