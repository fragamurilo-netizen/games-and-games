extends SceneTree
## Movimento do ranking semana a semana ("Subiu 2", "Desceu 1", "Novo"): quantos andam no top 15
## de cada categoria e um exemplo. godot --headless --path . --script res://tools/rank_move_probe.gd -- --weeks=8


func _initialize() -> void:
	var weeks := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	for i in weeks:
		Career.advance_week(w, true)
		var up := 0
		var down := 0
		var new := 0
		var ex := ""
		for d: Dictionary in DataDB.divisions():
			var lst: Array = w.rankings.get(String(d["id"]), [])
			for k in mini(15, lst.size()):
				var f := w.fighter(int(lst[k]))
				var m := Rankings.move(w, f)
				if m == Rankings.MOVE_NEW:
					new += 1
				elif m > 0:
					up += 1
				elif m < 0:
					down += 1
				if m != 0 and ex == "":
					ex = "%s #%d (%s)" % [f.display_name(), k + 1, "novo" if m == Rankings.MOVE_NEW else str(m)]
		print("semana %d: subiram %d, desceram %d, novos %d · ex.: %s" % [w.week, up, down, new, ex])
	quit()
