extends SceneTree
## Momentos decisivos no boxe (BoxingMoments): quantos por luta e quanto cada escolha pesa.
## godot --headless --path . --script res://tools/momentos_boxe_probe.gd -- --n=120 --seed=7 [--peso] [--check]
## Régua: de 1 a 3 por luta que passa do segundo round e nunca mais de três.

const Match := preload("res://scripts/systems/boxing_match.gd")
const Moments := preload("res://scripts/systems/boxing_moments.gd")
const STYLES := ["equilibrado", "pressao", "distancia", "contra", "corpo", "clinch"]


func _boxer(rng: RandomNumberGenerator, style: String, level: float) -> Fighter:
	var f := Fighter.new()
	f.base = "boxe"
	f.look.bx_style = style
	for key in Fighter.ATTRS:
		f.attrs[key] = clampf(level + rng.randf_range(-6.0, 6.0), 35.0, 95.0)
	return f


func _initialize() -> void:
	var n := 120
	var seed_v := 7
	var weigh := false
	var check := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		weigh = weigh or a == "--peso"
		check = check or a == "--check"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var per := [0, 0, 0, 0, 0]
	var kinds := {}
	var weight := {}
	var long := 0
	var long_n := 0
	for i in n:
		var lvl := rng.randf_range(52.0, 80.0)
		var a := _boxer(rng, STYLES[i % 6], lvl + rng.randf_range(-3.0, 3.0))
		var b := _boxer(rng, STYLES[rng.randi_range(0, 5)], lvl + rng.randf_range(-3.0, 3.0))
		var rounds: int = [6, 8, 10, 12][i % 4]
		var start := int(rng.randi())
		var run := _fight(a, b, rounds, start, {})
		per[mini(4, run.keys.size())] += 1
		if int(run.res.round) >= 3:
			long += 1
			long_n += run.keys.size()
		for k: String in run.keys:
			kinds[k] = int(kinds.get(k, 0)) + 1
		if not weigh:
			continue
		for k: String in run.keys:
			for pick: String in ["-"] + (run.picks[k] as Array):
				var alt := _fight(a, b, rounds, start, {k: pick})
				var row: Dictionary = (weight.get_or_add(k, {}) as Dictionary).get_or_add(pick, {"n": 0, "w": 0, "fin": 0, "lost": 0})
				row.n += 1
				var win := int(alt.res.winner)
				row.w += 2 if win == 0 else (1 if win < 0 else 0)
				if String(alt.res.method) in ["KO", "TKO"]:
					row.fin += int(win == 0)
					row.lost += int(win == 1)
	var total := 0
	for k: String in kinds:
		total += int(kinds[k])
	var rate := float(long_n) / maxi(1, long)
	print("%d lutas, %d momentos (%.2f por luta; %.2f nas que passam do 2º round)" % [n, total, float(total) / n, rate])
	print("  por luta: 0: %d   1: %d   2: %d   3: %d   4+: %d" % [per[0], per[1], per[2], per[3], per[4]])
	for k: String in kinds:
		print("  %-10s %4d  (%.0f%%)" % [k, kinds[k], 100.0 * kinds[k] / maxi(1, total)])
	for k: String in weight:
		for pick: String in weight[k]:
			var r: Dictionary = weight[k][pick]
			print("    %-10s %-10s n=%3d  vence %.0f%%  acaba a luta %.0f%%  é parado %.0f%%  saldo +0.00" % [k, pick, r.n, 50.0 * r.w / maxi(1, r.n), 100.0 * r.fin / maxi(1, r.n), 100.0 * r.lost / maxi(1, r.n)])
	if check:
		var ok: bool = rate >= 1.0 and rate <= 3.0 and int(per[4]) == 0
		print("RÉGUA ", "ok" if ok else "FORA")
		quit(0 if ok else 1)
		return
	quit()


## `force`: {tipo: escolha ou "-"}. Refaz o round com a ordem no mesmo segundo em que a tela a daria.
func _fight(a: Fighter, b: Fighter, rounds: int, start: int, force: Dictionary) -> Dictionary:
	var e := Match.new()
	e.setup(a, b, rounds, start, {"corner": true, "pro": true})
	var m := Moments.memo()
	var keys := []
	var picks := {}
	var plans := []
	while e.result.is_empty():
		var trend := int(e.read_corner(0).trend)
		var rd: Dictionary = e.run_round("", "")
		plans.append(rd.plans.duplicate())
		var spot := Moments.find(rd, rounds, trend, m, ["A", "B"])
		if spot.is_empty():
			continue
		Moments.used(m, rd, String(spot.key))
		var key := String(spot.key)
		if key == "final":
			key += ["-", "=", "+"][signi(-trend) + 1]
		if key in keys:
			# A mesma situação duas vezes na luta: pesa a primeira.
			key += "2"
		keys.append(key)
		picks[key] = (spot.picks as Array).map(func(p: Dictionary) -> String: return String(p.key))
		var pick := String(force.get(key, ""))
		if pick == "" or pick == "-":
			continue
		plans[-1][0] = "%s@%d.%s" % [plans[-1][0], mini(int(rd.limit) - 1, ceili(float(spot.t) + 1.0)), pick]
		e = Match.new()
		e.setup(a, b, rounds, start, {"corner": true, "pro": true})
		for pair: Array in plans:
			e.run_round(pair[0], pair[1])
	return {"res": e.result, "keys": keys, "picks": picks}
