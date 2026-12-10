extends "res://tools/season_probe.gd"
## Caminhos de luta (OfferRead): quantos lotes de propostas chegam, quantos caminhos cada um traz,
## e por caminho a chance média, a bolsa, o camp e o ranking previsto. Aceita um caminho por
## sorteio (ou sempre o mesmo, com --path=degrau|segura|grande) e confere, depois da luta, o
## ranking previsto contra o de verdade e a chance contra o resultado.
## godot --headless --path . --script res://tools/offer_paths_probe.gd -- [--weeks=104] [--seeds=3] [--path=]

func _initialize() -> void:
	var weeks := 104
	var seeds := 3
	var only := ""
	var verbose := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--path="):
			only = a.substr(7)
		elif a == "--verbose":
			verbose = true
	var sets := 0
	var singles := 0
	var opts := 0
	var by := {}
	var err_n := 0
	var err_sum := 0.0
	var exact := 0
	for sd in seeds:
		var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), Career.START_FUNDS[1], 2027 + sd * 31)
		var seen := {}
		var watch: Array = [] # [bout id, fighter id, path, chance, win_rank, loss_rank]
		for i in weeks:
			# Escolhe um caminho de cada lote novo antes do turno comum do empresário.
			var lots := {}
			for o: Dictionary in w.offers:
				if seen.has(int(o["id"])):
					continue
				seen[int(o["id"])] = true
				var sid := int(o.get("set", -1))
				if sid < 0:
					if not bool(o.get("title", false)) and not bool(o.get("interim", false)):
						singles += 1
					continue
				if not lots.has(sid):
					lots[sid] = []
				(lots[sid] as Array).append(o)
			for sid in lots:
				var lot: Array = lots[sid]
				sets += 1
				opts += lot.size()
				for o: Dictionary in lot:
					var path := String(o["path"])
					var r := OfferRead.read(w, o)
					var s: Dictionary = by.get(path, {"n": 0, "chance": 0.0, "show": 0.0, "camp": 0.0, "up": 0.0, "down": 0.0, "won": 0, "took": 0})
					s["n"] = int(s["n"]) + 1
					s["chance"] = float(s["chance"]) + float(r["chance"])
					s["show"] = float(s["show"]) + float(r["show"]) + float(r["win"]) * float(r["chance"])
					s["camp"] = float(s["camp"]) + float(r["camp"])
					var now := int(r["now"])
					if now > 0 and int(r["win_rank"]) > 0:
						s["up"] = float(s["up"]) + (now - int(r["win_rank"]))
						s["down"] = float(s["down"]) + (int(r["loss_rank"]) - now)
					by[path] = s
				var pick: Dictionary = lot[absi(hash([sid, "pick"])) % lot.size()]
				if only != "":
					for o: Dictionary in lot:
						if String(o["path"]) == only:
							pick = o
				var r2 := OfferRead.read(w, pick)
				var f := w.fighter(int(pick["fighter"]))
				if Matchmaker.accept_offer(w, pick) == "" and f.bout_id >= 0:
					var op := w.fighter(int(pick["opp"]))
					watch.append([f.bout_id, f.id, String(pick["path"]), float(r2["chance"]), int(r2["win_rank"]), int(r2["loss_rank"]), f.level() - op.level(), f.is_pro(), f.rating - op.rating])
					var s3: Dictionary = by[String(pick["path"])]
					s3["took"] = int(s3["took"]) + 1
			_manager_turn(w, false)
			Career.advance_week(w, true)
			for x: Array in watch.duplicate():
				var b := w.bout(int(x[0]))
				if b == null or b.status != "feita":
					if b == null or b.status == "cancelada":
						watch.erase(x)
					continue
				watch.erase(x)
				var f2 := w.fighter(int(x[1]))
				var won := int(b.result.get("winner_id", -1)) == f2.id
				var s4: Dictionary = by[String(x[2])]
				if won:
					s4["won"] = int(s4["won"]) + 1
				if verbose:
					var o2 := w.fighter(b.other(f2.id))
					print("%-6s chance %2.0f%% · nível %+d → %+d · rating %+.0f · %s · %s %s" % [x[2], float(x[3]) * 100.0, int(x[6]), f2.level() - o2.level(), float(x[8]), "pro" if bool(x[7]) else "amador", "VENCEU" if won else "perdeu", String(b.result.get("method", ""))])
				var pred := int(x[4]) if won else int(x[5])
				var real := w.rank_of(f2)
				if pred > 0 and real > 0:
					err_n += 1
					err_sum += absf(pred - real)
					if absi(pred - real) <= 1:
						exact += 1
	print("lotes %d · caminhos por lote %.2f · propostas comuns sem lote %d" % [sets, opts / maxf(1.0, sets), singles])
	for path in OfferRead.ORDER:
		if not by.has(path):
			continue
		var s: Dictionary = by[path]
		var n := maxf(1.0, int(s["n"]))
		print("%-7s %3d · chance %.0f%% · bolsa esperada %s · camp %.1f sem · se vencer sobe %.1f · se perder cai %.1f · aceitas %d, vencidas %d (%.0f%%)" % [path, int(s["n"]),
			float(s["chance"]) / n * 100.0, Fmt.money(float(s["show"]) / n), float(s["camp"]) / n, float(s["up"]) / n, float(s["down"]) / n,
			int(s["took"]), int(s["won"]), int(s["won"]) * 100.0 / maxf(1.0, int(s["took"]))])
	print("ranking previsto × real depois da luta: %d lutas · erro médio %.1f posições · até 1 posição %.0f%%" % [err_n, err_sum / maxf(1.0, err_n), exact * 100.0 / maxf(1.0, err_n)])
	quit()
