extends "res://tools/season_probe.gd"
## Cenários com objetivo (Scenarios): joga cada um até o prazo com o jogador ativo da sonda da
## temporada (as mesmas regras de `_manager_turn` e `_president_turn`) e diz em quantas sementes a
## meta saiu, em quantas semanas, e como terminou. Serve para calibrar metas e prazos: o jogador
## ativo da sonda deveria cumprir em parte das sementes, nem todas.
## Nas propostas em lote, a sonda escolhe como um jogador atento: luta segura enquanto o atleta
## ainda está crescendo (nível abaixo de 80 ou mais derrotas que vitórias), depois o degrau acima.
## godot --headless --path . --script res://tools/scenario_probe.gd -- [--id=vermelho] [--seeds=3] [--from=0]

func _initialize() -> void:
	# A medalha da sonda não fica no aparelho (Scenarios.award grava em user://medalhas.cfg).
	var keep := FileAccess.get_file_as_string(Scenarios.MEDALS_PATH) if FileAccess.file_exists(Scenarios.MEDALS_PATH) else ""
	var ids: Array = Scenarios.ORDER.duplicate()
	var seeds := 3
	var first := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			ids = [a.substr(5)]
		elif a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--from="):
			first = int(a.substr(7))
	for id: String in ids:
		var ok := 0
		var weeks: Array = []
		for sd in range(first, first + seeds):
			var w := Scenarios.new_world(id, 4100 + sd * 17)
			var pres := w.is_president()
			var best := ""
			var steps := int(Scenarios.info(id)["weeks"]) + 1
			for i in steps:
				if pres:
					_president_turn(w)
				else:
					_manager_turn(w, false)
				Career.advance_week(w, true)
				if i % 26 == 25:
					best = Scenarios.progress(w)
					var extra := "caixa %d, semana %+d, rep %.0f, elenco %d, alunos %d/%d" % [int(w.user_team().balance), int(Career.weekly_net(w)), w.user_team().reputation, w.user_fighters().size(), Career.student_demand(w), Career.student_capacity(w)]
					var pf := w.fighter(int(w.scenario.get("fid", -1)))
					if pf != null:
						extra += ", promessa nível %d, %s, %d anos" % [pf.level(), pf.record_text(), pf.age(w.year(), w.month())]
					print("  %s semente %d semana %d: %s · %s" % [id, sd, i + 1, best, extra])
				if Scenarios.state(w) != "":
					break
			var st := Scenarios.state(w)
			if st == "ok":
				ok += 1
				weeks.append(int(w.scenario["at"]) - int(w.scenario["start"]))
			print("%s semente %d: %s em %d semanas · %s" % [id, sd, "CUMPRIU" if st == "ok" else ("falhou" if st == "falhou" else "sem fim"), w.week - int(w.scenario["start"]), Scenarios.progress(w)])
		print("== %s: cumpriu em %d de %d sementes %s" % [id, ok, seeds, str(weeks)])
	if keep != "":
		FileAccess.open(Scenarios.MEDALS_PATH, FileAccess.WRITE).store_string(keep)
	elif FileAccess.file_exists(Scenarios.MEDALS_PATH):
		DirAccess.remove_absolute(Scenarios.MEDALS_PATH)
	quit()


func _manager_turn(w: GameWorld, lazy: bool) -> void:
	var pick := func(o: Dictionary) -> int:
		var f := w.fighter(int(o.get("fighter", -1)))
		var growing := f != null and (f.level() < 80 or int(f.record["l"]) >= int(f.record["w"]))
		var order: Array = ["segura", "degrau", "grande"] if growing else ["degrau", "grande", "segura"]
		var i := order.find(String(o.get("path", "")))
		return i if i >= 0 else 3
	w.offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return pick.call(a) < pick.call(b))
	super._manager_turn(w, lazy)
