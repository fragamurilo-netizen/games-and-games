extends SceneTree
## Sonda do treino duro: anda N semanas do mundo e compara quanto o teto (potencial) dos jovens
## que já encostaram nele mudou, separando por disciplina. Mostra também os fora de série.
## godot --headless --path . --script res://tools/grind_probe.gd -- [--weeks=156] [--seed=7]


func _initialize() -> void:
	var weeks := 156
	var seed := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	var w := Career.new_career("Equipe Sonda", "SND", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 300000.0, seed)
	var start := {}
	for f: Fighter in w.fighters.values():
		if not f.retired and f.age(w.year(), w.month()) < 27:
			start[f.id] = [f.potential, float(Persona.profile(f).discipline)]
	for i in weeks:
		for d: Dictionary in w.decisions.duplicate():
			Decisions.resolve(w, int(d["id"]), -1)
		w.offers.clear()
		Career.advance_week(w, true)
	var groups := {"preguiçoso (<0,4)": [], "médio": [], "disciplinado (>0,6)": []}
	for id: int in start:
		var f := w.fighter(id)
		if f == null:
			continue
		var d := float(start[id][1])
		var g := "médio"
		if d < 0.4:
			g = "preguiçoso (<0,4)"
		elif d > 0.6:
			g = "disciplinado (>0,6)"
		(groups[g] as Array).append(f.potential - float(start[id][0]))
	for g: String in groups:
		var arr: Array = groups[g]
		var sum := 0.0
		var up := 0
		for v: float in arr:
			sum += v
			if v >= 0.5:
				up += 1
		print("%s: n=%d, teto médio %+.2f, subiram %d" % [g, arr.size(), sum / maxf(1.0, arr.size()), up])
	var elite := 0
	for f: Fighter in w.fighters.values():
		if not f.retired and f.potential >= 90.0:
			elite += 1
	print("fora de série (teto >= 90): %d" % elite)
	quit()
