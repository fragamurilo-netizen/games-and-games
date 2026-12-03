extends SceneTree
## Sonda do site Combate: deixa o mundo andar N semanas e imprime as edições (matérias inteiras e
## bastidores), o peso por peso, as listas, as promessas e os aposentados. Serve para ler o texto
## como o jogador vai ler e ver se cada tipo de matéria aparece.
## godot --headless --path . --script res://tools/combate_probe.gd -- --weeks=60 [--seed=2027] [--every=10]


func _initialize() -> void:
	var weeks := 60
	var seed_v := 2027
	var every := 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	w.tut["on"] = false
	var kinds := {}
	var t0 := Time.get_ticks_msec()
	for i in weeks:
		Career.advance_week(w, false)
		for b: Bout in Career.pending_user_bouts(w):
			if b.week < w.week:
				Career.simulate(w, b)
		var ed := Combate.latest(w)
		for a: Dictionary in ed.get("a", []):
			kinds[String(a["k"])] = int(kinds.get(String(a["k"]), 0)) + 1
		if i % every == every - 1:
			_print_edition(w, ed)
	print("tempo por semana: %.1f ms" % (float(Time.get_ticks_msec() - t0) / weeks))
	print("matérias por tipo: ", kinds)
	print("\n== Peso por peso")
	var i := 0
	for f: Fighter in Combate.p4p(w, false):
		i += 1
		print("%2d. %-26s %-8s %s  (%+d)" % [i, f.display_name(), f.record_text(), w.rank_text(f), Combate.p4p_move(w, false, f, i - 1)])
	print("\n== Listas")
	for l: Dictionary in Combate.lists(w):
		print("- ", l["t"], ": ", ", ".join((l["rows"] as Array).map(func(r: Array) -> String: return "%s (%s)" % [r[1], r[2]])))
	print("\n== Promessas")
	for f: Fighter in Combate.prospects(w):
		print("   %s, %d anos, %s, nota %d" % [f.display_name(), w.age_of(f), f.record_text(), int(Combate.grade(f))])
	print("\n== Aposentados")
	for f: Fighter in Combate.retirees(w).slice(0, 8):
		print("   %s, %s, sem %d" % [f.display_name(), f.record_text(), f.retired_week])
	var js := JSON.stringify(w.to_dict())
	print("\nsave: %d KB, site %d KB" % [js.length() / 1024, JSON.stringify(w.site).length() / 1024])
	quit()


func _print_edition(w: GameWorld, ed: Dictionary) -> void:
	print("\n########## Edição da semana %d (%s)" % [int(ed.get("wk", 0)), GameWorld.week_short(int(ed.get("wk", 0)))])
	for a: Dictionary in ed.get("a", []):
		print("\n[%s · %.0f] %s" % [Combate.kind_name(String(a["k"])), float(a["s"]), String(a["t"])])
		print("   ", String(a["l"]))
		for p: String in a["p"]:
			print("   ", p)
	print("\n-- Bastidores")
	for g: Dictionary in ed.get("g", []):
		print("   (%s) %s" % [String(g["k"]), String(g["t"])])
