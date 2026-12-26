extends SceneTree
## Faltas, lesões na luta e o corpo da luta round a round contra o UFC (3.63).
## godot --headless --path . --script res://tools/incident_probe.gd -- --n=60 --seed=11 [--parte=0/4] [--check]
## Réguas: UFCStats, 5.058 lutas dos últimos 420 eventos até 12/2026 (golpes, quedas e controle por
## round nas decisões); dedo no olho em 7 a 8% das lutas (397 lutas de 2022) e ponto descontado em
## 1,6% (7.491 lutas), agentmma.com; sem resultado 0,8% com doping e desclassificação 0,2%
## (data/world/lutas_ufc.json desde 2016). `--parte=k/m` corre só uma fatia das categorias.

## Decisões de três rounds, por atleta e round: golpes certos, tentados, % na cabeça, quedas
## tentadas, quedas, controle (s).
const REAL3 := [[17.4, 39.3, 55.3, 1.20, 0.44, 52.0], [19.5, 43.0, 62.3, 1.29, 0.45, 57.0], [20.3, 45.1, 66.6, 1.46, 0.49, 61.0]]
const KEYS := ["sig_land", "sig_att", "head", "td_att", "td", "ctrl"]


func _initialize() -> void:
	var n := 60
	var seed_v := 11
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
	var w := GameWorld.new()
	w.rng.seed = seed_v + part * 101
	var fights := 0
	var c := {}
	var add := func(k: String, v: float = 1.0) -> void: c[k] = float(c.get(k, 0.0)) + v
	var half := {"gas": 0.5, "cut": 0.5, "tac": 0.5, "men": 0.5}
	var divs := DataDB.divisions()
	for di in divs.size():
		if di % parts != part:
			continue
		var d: Dictionary = divs[di]
		for i in n:
			var lvl := w.rng.randf_range(48.0, 82.0)
			var fa := FighterGenerator.make(w, String(d["id"]), lvl + w.rng.randf_range(-6.0, 6.0))
			var fb := FighterGenerator.make(w, String(d["id"]), lvl + w.rng.randf_range(-6.0, 6.0))
			var e := FightEngine.new()
			e.setup(fa, fb, 5 if i % 5 == 0 else 3, false, w.rng, {"narrate": false, "ko": float(d["ko"]), "adjustments": true, "corner": [half, half]})
			while not e.is_over():
				e.run_round()
				for side in 2:
					var gas := float(e.s[side].st)
					add.call("gas%d" % e.round_no, gas)
					add.call("gasn%d" % e.round_no)
					if gas < 0.12:
						add.call("low%d" % e.round_no)
				if not e.finished and e.round_no < e.rounds:
					e.between_rounds()
					if not e.finished:
						for side in 2:
							e.apply_corner(side)
			var res := e.finalize()
			fights += 1
			var m := String(res.method)
			add.call("m_" + ("KO" if m == "TKO" else m))
			if m in ["KO", "TKO", "FIN"]:
				add.call("fim%d_%d" % [e.rounds, int(res.round)])
			var went := m in ["DEC", "EMP"] and int(res.round) == e.rounds and float(res.time) >= 300.0
			if went:
				add.call("dec%d" % e.rounds)
				for r in e.rounds:
					for side in 2:
						for k: String in KEYS:
							add.call("d%d_%d_%s" % [e.rounds, r + 1, k], float(e.round_stats[r][side][k]))
			var secs := 300.0 * (int(res.round) - 1) + float(res.time)
			add.call("secs", secs)
			for side in 2:
				for k: String in ["sig_land", "sig_att", "head", "body", "legs", "td", "td_att", "sub_att", "kd", "ctrl"]:
					add.call("t_" + k, float(e.s[side].total[k]))
			# Fôlego decide? Quem tem 12 pontos a mais de cardio, com nível parecido.
			var gap := fa.a("cardio") - fb.a("cardio")
			if absf(gap) >= 12.0 and absf(fa.level() - fb.level()) <= 3.0 and int(res.winner) >= 0:
				add.call("cardio_n")
				if (int(res.winner) == 0) == (gap > 0.0):
					add.call("cardio_w")
			var kinds := {}
			var pt := false
			for row: Array in res.get("fouls", []):
				kinds[String(row[3])] = true
				pt = pt or int(row[4]) > 0
			for k: String in kinds:
				add.call("falta_" + k)
			if pt:
				add.call("ponto")
			for side: Array in res.get("hurts", []):
				for h: Array in side:
					add.call("lesao_" + String(h[0]))
			var det := String(res.detail)
			if det.begins_with("nocaute"):
				add.call("fim_%s %s" % [String(res.method), "chão" if "chão" in det else "em pé"])
			if m == "SR":
				add.call("fim_sr")
			for k: String in ["desclass", "médic", "decisão técnica", "corner"]:
				if det.contains(k):
					add.call("fim_" + k)
	c["n"] = fights
	print("RAW ", JSON.stringify(c))
	report(c)
	if check:
		var pct := func(k: String) -> float: return 100.0 * float(c.get(k, 0.0)) / fights
		var ok: bool = absf(pct.call("falta_olho") - 7.5) < 3.5 and pct.call("ponto") < 3.5 and pct.call("fim_sr") < 1.5 and pct.call("fim_desclass") < 0.9 \
			and float(c.get("d3_3_sig_land", 0.0)) > float(c.get("d3_1_sig_land", 1.0)) * 0.92
		print("RÉGUA ", "ok" if ok else "FORA")
		quit(0 if ok else 1)
		return
	quit()


static func report(c: Dictionary) -> void:
	var n := float(c.n)
	var g := func(k: String) -> float: return float(c.get(k, 0.0))
	print("%d lutas   KO/TKO %.1f  FIN %.1f  DEC %.1f  EMP %.1f" % [n, 100 * g.call("m_KO") / n, 100 * g.call("m_FIN") / n, 100 * g.call("m_DEC") / n, 100 * g.call("m_EMP") / n])
	for rounds in [3, 5]:
		var tot := 0.0
		for r in rounds:
			tot += g.call("fim%d_%d" % [rounds, r + 1])
		var parts: Array = []
		for r in rounds:
			parts.append("%.0f" % (100.0 * g.call("fim%d_%d" % [rounds, r + 1]) / maxf(1.0, tot)))
		print("  fins por round em %d rounds: %s  (UFC %s)" % [rounds, "/".join(parts), "51/33/16" if rounds == 3 else "35/30/18/10/7"])
	var gas: Array = []
	for r in 5:
		gas.append("%.0f%% (vazio %.0f%%)" % [100.0 * g.call("gas%d" % (r + 1)) / maxf(1.0, g.call("gasn%d" % (r + 1))), 100.0 * g.call("low%d" % (r + 1)) / maxf(1.0, g.call("gasn%d" % (r + 1)))])
	print("  fôlego no gongo: ", " · ".join(gas))
	for rounds in [3, 5]:
		var dn := maxf(1.0, g.call("dec%d" % rounds) * 2.0)
		for r in rounds:
			var row: Array = KEYS.map(func(k: String) -> float: return float(g.call("d%d_%d_%s" % [rounds, r + 1, k])) / dn)
			var real := ""
			if rounds == 3:
				var t: Array = REAL3[r]
				real = "   UFC %.1f de %.1f, cabeça %.0f%%, quedas %.2f de %.2f, controle %.0fs" % [t[0], t[1], t[2], t[4], t[3], t[5]]
			print("  decisão %dR, round %d: %.1f de %.1f, cabeça %.0f%%, quedas %.2f de %.2f, controle %.0fs%s" % [rounds, r + 1, row[0], row[1], 100.0 * row[2] / maxf(0.1, row[0]), row[4], row[3], row[5], real])
	var mins := float(g.call("secs")) / 60.0
	print("  por minuto e atleta %.2f de %.2f (UFC 3,93 de 8,50), alvos %.0f/%.0f/%.0f (UFC 63/21/16), por luta kd %.2f (0,44) queda %.2f de %.2f (2,04 de 5,63) fin %.2f (0,59), controle %.0f%% (37%%)" % [
		g.call("t_sig_land") / mins / 2.0, g.call("t_sig_att") / mins / 2.0, 100 * g.call("t_head") / g.call("t_sig_land"), 100 * g.call("t_body") / g.call("t_sig_land"), 100 * g.call("t_legs") / g.call("t_sig_land"),
		g.call("t_kd") / n, g.call("t_td") / n, g.call("t_td_att") / n, g.call("t_sub_att") / n, 100 * g.call("t_ctrl") / g.call("secs")])
	print("  12+ de cardio com nível igual vence %.0f%% (%d lutas)" % [100 * g.call("cardio_w") / maxf(1.0, g.call("cardio_n")), g.call("cardio_n")])
	var rest: Array = []
	for k: String in c:
		if k.begins_with("falta_") or k == "ponto" or k.begins_with("fim_"):
			rest.append("%s %.2f%%" % [k, 100.0 * float(c[k]) / n])
		elif k.begins_with("lesao_"):
			rest.append("%s %.2f/100" % [k, 50.0 * float(c[k]) / n])
	print("  ", " · ".join(rest))
