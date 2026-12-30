extends SceneTree
## O placar de golpes significativos parece o do UFC? Lutas entre atletas reais de nível vizinho,
## metade com a simulação completa. Régua: 85 estreias de uma luta só em data/world/ufc_sample.json
## (vencedor 39, perdedor 25; ninguém com dez vezes o do rival; ninguém abaixo de 20% de acerto).
##   godot --headless --path . --script res://tools/placar_golpes_probe.gd -- [--n=30] [--seed=9] [--parte=0/3] [--check]


func _initialize() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	var n := 30
	var seed_v := 9
	var check := false
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--parte="):
			part = int(a.substr(8).get_slice("/", 0))
			parts = int(a.substr(8).get_slice("/", 1))
		elif a == "--check":
			check = true
	RealWorld.pending = true
	var w: GameWorld = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 500000.0, 2027)
	Rankings.rebuild(w)
	var pool := {}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or f.fights() < 5:
			continue
		if not pool.has(f.division):
			pool[f.division] = []
		(pool[f.division] as Array).append(f)
	var r := RandomNumberGenerator.new()
	r.seed = seed_v + part * 101
	var half := {"gas": 0.5, "cut": 0.5, "tac": 0.5, "men": 0.5}
	var c := {}
	var add := func(k: String, v: float = 1.0) -> void: c[k] = float(c.get(k, 0.0)) + v
	var worst: Array = []
	var tried: Array = []
	var hits: Array = []
	for div: Dictionary in DataDB.divisions():
		var list: Array = pool.get(String(div["id"]), [])
		if list.size() < 8:
			continue
		list.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level() if not is_equal_approx(a.level(), b.level()) else a.id < b.id)
		for i in n:
			var k := r.randi_range(0, list.size() - 4)
			var fa: Fighter = list[k]
			var fb: Fighter = list[k + r.randi_range(1, 3)]
			var opts := {"narrate": false, "ko": float(div["ko"])}
			if i % 2 == 0:
				opts.merge({"adjustments": true, "corner": [half, half]})
			var e := FightEngine.new()
			e.setup(fa, fb, 5 if i % 6 == 0 else 3, false, r, opts)
			var res := e.run_all()
			add.call("n")
			add.call("m_" + ("KO" if String(res.method) == "TKO" else String(res.method)))
			add.call("s", 300.0 * (int(res.round) - 1) + float(res.time))
			for side in 2:
				var st: Dictionary = e.s[side].total
				for key: String in ["sig_land", "sig_att", "soft", "ctrl"]:
					add.call(key, float(st.get(key, 0)))
				if int(st.sig_att) >= 12:
					add.call("n12")
					if float(st.sig_land) < 0.2 * float(st.sig_att):
						add.call("ruim")
			var ta := int(e.s[0].total.sig_att)
			var tb := int(e.s[1].total.sig_att)
			if maxi(ta, tb) >= 40:
				tried.append(float(maxi(ta, tb)) / maxf(1.0, mini(ta, tb)))
				hits.append(float(maxi(int(e.s[0].total.sig_land), int(e.s[1].total.sig_land))) / maxf(1.0, mini(int(e.s[0].total.sig_land), int(e.s[1].total.sig_land))))
			var win := int(res.winner)
			if win < 0:
				continue
			var mine := int(e.s[win].total.sig_land)
			var his := int(e.s[1 - win].total.sig_land)
			add.call("v")
			add.call("vence", mine)
			add.call("perde", his)
			var top := maxi(mine, his)
			var low := maxi(1, mini(mine, his))
			if top >= 40 and top >= 5 * low:
				add.call("x5")
			if top >= 40 and top >= 10 * low:
				add.call("x10")
				worst.append("%d a %d (%s, round %d, controle %.0fs) %s x %s" % [mine, his, res.method, res.round, float(e.s[win].total.ctrl), fa.short_name(), fb.short_name()])
	print("RAW ", JSON.stringify(c))
	var g := func(k: String) -> float: return float(c.get(k, 0.0))
	var v := maxf(1.0, g.call("v"))
	var x10: float = 100.0 * g.call("x10") / v
	var x5: float = 100.0 * g.call("x5") / v
	var bad: float = 100.0 * g.call("ruim") / maxf(1.0, g.call("n12"))
	print("%d lutas  KO %.0f%%  FIN %.0f%%  DEC %.0f%%" % [g.call("n"), 100 * g.call("m_KO") / g.call("n"), 100 * g.call("m_FIN") / g.call("n"), 100 * g.call("m_DEC") / g.call("n")])
	print("golpes: vencedor %.1f, perdedor %.1f (UFC 39 e 25)  por minuto %.2f de %.2f (UFC 3,93 de 8,50)" % [g.call("vence") / v, g.call("perde") / v, g.call("sig_land") * 30.0 / g.call("s"), g.call("sig_att") * 30.0 / g.call("s")])
	print("placar de 5 para 1: %.1f%% (UFC 2,4%%)  de 10 para 1: %.1f%% (UFC 0%%)  precisão abaixo de 20%%: %.1f%% (UFC 0%%)" % [x5, x10, bad])
	tried.sort()
	hits.sort()
	print("quem tenta mais contra quem tenta menos: %s (UFC 1.44 / 2.03 / 2.11)" % _spread(tried))
	print("quem acerta mais contra quem acerta menos: %s (UFC 1.68 / 4.29 / 4.62)" % _spread(hits))
	print("golpes leves por cima, fora da conta: %.1f por luta" % (g.call("soft") / g.call("n")))
	for l: String in worst.slice(0, 8):
		print("  ", l)
	var ok := x10 <= 4.0 and bad <= 4.0
	print("RÉGUA ", "ok" if ok else "FORA")
	return ok or not check


## Mediana, 90% e 95% de uma lista em ordem.
func _spread(list: Array) -> String:
	if list.is_empty():
		return "sem dados"
	return " / ".join([0.5, 0.9, 0.95].map(func(q: float) -> String: return "%.2f" % float(list[mini(list.size() - 1, int(list.size() * q))])))
