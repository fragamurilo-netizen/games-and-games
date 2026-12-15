extends SceneTree
## Sonda do matchmaker do presidente (3.20.0): mede a qualidade dos cards que o "Completar"
## monta. Cria a carreira de presidente (LGC e UFC), anda algumas semanas com o card delegado e,
## em cada noite aberta, tira as lutas que não valem cinturão e manda completar de novo.
## Mede por luta: hype, chance do favorito (Elo), distância no ranking, lutas desiguais (a
## regra do UFC) e quantas categorias o card cobre. Roda igual numa versão antiga (só usa
## Hype, Org e o Elo), para comparar antes e depois.
## godot --headless --path . --script res://tools/matchmaking_probe.gd -- [--seeds=3] [--weeks=10]


func _initialize() -> void:
	var seeds := 3
	var weeks := 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	for ufc in [false]:
		var acc := {"n": 0, "hype": 0.0, "fav": 0.0, "gap": 0.0, "bad": 0, "divs": 0.0, "cards": 0, "ms": 0.0, "top": 0.0}
		for sd in seeds:
			var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.UFC_FUNDS[1] if ufc else Org.START_FUNDS[1], 2027 + sd, "", "", ufc)
			w.delegate_cards = true
			for i in weeks:
				var n := Org.night_this_week(w)
				if n != null:
					for b: Bout in Org.pending_bouts(w):
						Career.simulate(w, b)
					Org.close_event(w, n, Org.auto_bonuses(w, n))
				Career.advance_week(w, true)
			for ev: FightEvent in Org.upcoming_events(w):
				if ev.week - w.week < 2:
					continue
				for b: Bout in Org.event_bouts(w, ev):
					if not b.title and not b.interim:
						Career.cancel_bout(w, b, "sonda")
				var t0 := Time.get_ticks_usec()
				Org.auto_fill(w, ev)
				acc["ms"] += (Time.get_ticks_usec() - t0) / 1000.0
				var divs := {}
				var hs: Array = []
				for b: Bout in Org.event_bouts(w, ev):
					if b.title or b.interim:
						continue
					var fa := w.fighter(b.a)
					var fb := w.fighter(b.b)
					var h := float(Hype.pair(w, fa, fb, false, false, ev.nation)["value"])
					var p := 1.0 / (1.0 + pow(10.0, (fb.rating - fa.rating) / 400.0))
					var ra := w.rank_of(fa)
					var rb := w.rank_of(fb)
					var na := 60 if ra < 0 else ra
					var nb := 60 if rb < 0 else rb
					acc["n"] += 1
					acc["hype"] += h
					hs.append(h)
					acc["fav"] += maxf(p, 1.0 - p)
					acc["gap"] += absi(na - nb)
					if not Matchmaker.ufc_pair(ra, rb):
						acc["bad"] += 1
					divs[b.division] = true
				hs.sort()
				if not hs.is_empty():
					acc["top"] += float(hs[-1])
				acc["divs"] += divs.size()
				acc["cards"] += 1
		var n := maxf(1.0, float(acc["n"]))
		var c := maxf(1.0, float(acc["cards"]))
		print("%s: %d cards, %d lutas | hype médio %.1f | melhor luta do card %.1f | favorito %.0f%% | distância no ranking %.1f | fora da regra do UFC %.0f%% | categorias por card %.1f | %.0f ms por card" % [
			"UFC" if ufc else "LGC", acc["cards"], acc["n"], acc["hype"] / n, acc["top"] / c, acc["fav"] / n * 100.0, acc["gap"] / n, acc["bad"] / n * 100.0, acc["divs"] / c, acc["ms"] / c])
	quit()
