extends SceneTree
## Lê as matérias do Combate como o jogador vai ler. Monta uma carreira no Mundo real, anda N semanas e
## imprime as edições; com `--guarda`, salva o mundo para reler o texto sem simular de novo (`--mundo`).
##
##   godot --headless --path . --script res://tools/materias_probe.gd -- [--semanas=16] [--guarda=/tmp/w.json]
##   godot --headless --path . --script res://tools/materias_probe.gd -- --mundo=/tmp/w.json [--so=resultado,previa] [--voltas=6]


func _initialize() -> void:
	var weeks := 16
	var keep := ""
	var from := ""
	var only: Array = []
	var laps := 1
	var role := "empresario"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a.begins_with("--guarda="):
			keep = a.substr(9)
		elif a.begins_with("--mundo="):
			from = a.substr(8)
		elif a.begins_with("--so="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("--voltas="):
			laps = int(a.substr(9))
		elif a.begins_with("--papel="):
			role = a.substr(8)
	var w: GameWorld
	if from != "":
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(from)))
	else:
		RealWorld.pending = true
		if role == "presidente":
			w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.WHITE, Org.START_FUNDS[1], 2027, "", "", true)
		else:
			w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 500000.0, 2027)
		w.tut["on"] = false
		Rankings.rebuild(w)
		laps = weeks
	for i in laps:
		if from == "" or i > 0:
			Career.advance_week(w, true)
		if keep != "" and i < laps - 1:
			continue
		var ed: Dictionary = Combate.latest(w)
		if from != "" and i == 0:
			w.site["ed"] = Combate.editions(w).filter(func(e: Dictionary) -> bool: return int(e.wk) != w.week)
			Combate.week(w)
			ed = Combate.latest(w)
		_print(w, ed, only)
	if keep != "":
		var out := FileAccess.open(keep, FileAccess.WRITE)
		out.store_string(JSON.stringify(w.to_dict()))
		out.close()
		for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
			if ev.tier == 2 and not ev.bouts.is_empty():
				var b := w.bout(ev.bouts[0])
				print(JSON.stringify(b.result, " ").left(6000))
				print(JSON.stringify(b.press, " ").left(1500))
	quit()


func _print(w: GameWorld, ed: Dictionary, only: Array) -> void:
	print("\n########## Edição da semana %d (%s)" % [int(ed.get("wk", 0)), GameWorld.week_short(int(ed.get("wk", 0)))])
	for a: Dictionary in ed.get("a", []):
		if not only.is_empty() and not only.has(String(a.k)):
			continue
		print("\n[%s · %.0f] %s" % [Combate.kind_name(String(a.k)), float(a.s), a.t])
		print("   > ", a.l)
		for p: String in a.p:
			print("   ", p)
		for q: Dictionary in a.get("qa", []):
			print("   P: ", q.q, "\n   R: ", q.a)
	if only.is_empty() or only.has("curtas"):
		for n: Dictionary in w.news.filter(func(x: Dictionary) -> bool: return int(x.week) == w.week):
			print("   · [%s] %s" % [n.kind, n.text])
