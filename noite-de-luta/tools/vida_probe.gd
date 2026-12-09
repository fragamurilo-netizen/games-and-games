extends SceneTree
## Sonda da vida fora do octógono (1.24.0): quantos acontecimentos de cada tipo por ano, quem
## voltou da aposentadoria, rumo de quem parou, cidades do UFC e o Ramadã.
## godot --headless --path . --script res://tools/vida_probe.gd -- --weeks=104 [--role=presidente]


func _initialize() -> void:
	var weeks := 104
	var role := "empresario"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--role="):
			role = a.substr(7)
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("Liga Teste", "LTS", "BRA", Color("#B3262E"), Color("#F1F0EC"), 2000000.0, 2027, "Recife")
	else:
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var cities := {}
	var ufc_ev := 0
	var ram_weeks := 0
	var arts := {}
	for i in weeks:
		for e: FightEvent in Calendar.events_in_week(w, w.week):
			if e.tier == 2:
				ufc_ev += 1
				var d := GameWorld.date_of(e.week, 5)
				var key := e.city + (" (%d/%d)" % [int(d["day"]), int(d["month"])] if not Vida.fixed_of(e.week).is_empty() else "")
				cities[key] = int(cities.get(key, 0)) + 1
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		for d: Dictionary in w.decisions.duplicate():
			Decisions.resolve(w, int(d["id"]), -1)
		Career.advance_week(w, true)
		if Vida.in_ramadan(w.week):
			ram_weeks += 1
		for ed: Dictionary in Combate.editions(w):
			if int(ed["wk"]) == w.week:
				for a: Dictionary in ed["a"]:
					if String(a["k"]) == "vida" or (String(a["k"]) == "previa" and String(a["p"]).contains("comentarista")):
						arts[String(a["t"])] = String(a["l"]) if String(a["k"]) == "vida" else String(a["p"][-1])
	var kinds := {}
	var paths := {}
	var back := 0
	for f: Fighter in w.fighters.values():
		for e: Array in Vida.log_of(f):
			kinds[String(e[1])] = int(kinds.get(String(e[1]), 0)) + 1
		if f.vida.has("back"):
			back += 1
		if f.retired and f.vida.has("path"):
			paths[String(f.vida["path"])] = int(paths.get(String(f.vida["path"]), 0)) + 1
	var obs := 0
	var pros := 0
	for f: Fighter in w.fighters.values():
		if not f.retired and f.is_pro():
			pros += 1
			if Vida.observes(f):
				obs += 1
	print("semanas: %d, profissionais ativos: %d, jejuam no Ramadã: %d, semanas de Ramadã: %d" % [weeks, pros, obs, ram_weeks])
	print("acontecimentos: ", kinds)
	print("rumos de quem parou: ", paths)
	print("voltaram: %d" % back)
	print("noites do UFC: %d; cidades: %s" % [ufc_ev, cities])
	var ex := 0
	for s: Dictionary in w.staff_market:
		if s.has("ex"):
			ex += 1
			print("  técnico ex-lutador no mercado: %s (%s, %d)" % [s["name"], s["role"], int(s["quality"])])
	print("matérias e comentaristas no Combate:")
	for t: String in arts:
		print("  %s -- %s" % [t, arts[t]])
	quit()
