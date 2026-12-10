extends "res://tools/season_probe.gd"
## Plano de carreira (CareerPlan): o jogador ativo da sonda da temporada combina com cada lutador a
## meta que ele quer (ou a mais segura, com --seguro) e joga N anos. Mostra, por meta, quantas
## saíram, em quantas semanas e quantas venceram. Serve para calibrar as metas: a que o lutador quer
## deveria sair em boa parte das vezes, não em todas.
## godot --headless --path . --script res://tools/plan_probe.gd -- [--years=3] [--seed=2027] [--seguro]

func _initialize() -> void:
	var years := 3
	var seed_v := 2027
	var safe := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a == "--seguro":
			safe = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	var stats := {}
	var seen := {}
	for i in years * 52:
		_manager_turn(w, false)
		for f: Fighter in w.user_fighters():
			if not CareerPlan.active(f) and not seen.has("%d:%d" % [f.id, int(f.plan.get("at", -1))]):
				seen["%d:%d" % [f.id, int(f.plan.get("at", -1))]] = true
				var ops := CareerPlan.options(w, f)
				CareerPlan.start(w, f, String(ops[0]) if safe else CareerPlan.wish(w, f))
		var before := {}
		for f: Fighter in w.user_fighters():
			if CareerPlan.active(f):
				before[f.id] = String(f.plan["g"])
		Career.advance_week(w, true)
		for fid: int in before:
			var f := w.fighter(fid)
			var g := String(before[fid])
			if not stats.has(g):
				stats[g] = {"ok": 0, "no": 0, "out": 0, "wk": 0}
			var st: Dictionary = stats[g]
			if f == null or f.plan.is_empty():
				st["out"] += 1
			elif String(f.plan.get("res", "")) == "ok":
				st["ok"] += 1
				st["wk"] += int(f.plan["at"]) - int(f.plan["s"])
			elif String(f.plan.get("res", "")) == "no":
				st["no"] += 1
	print("plano de carreira · %d anos · semente %d · %s" % [years, seed_v, "meta mais segura" if safe else "a meta que o lutador quer"])
	for g: String in stats:
		var st: Dictionary = stats[g]
		var n := int(st["ok"]) + int(st["no"])
		print("%-12s cumpriu %d de %d (%s), em %.0f semanas em média; %d saíram da equipe com o plano aberto" % [g, int(st["ok"]), n,
			"%d%%" % int(round(100.0 * int(st["ok"]) / maxf(1, n))), float(st["wk"]) / maxf(1, int(st["ok"])), int(st["out"])])
	quit()
