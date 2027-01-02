extends SceneTree
## Ritmo do dano: quanto tempo e quantos golpes limpos na cabeça até o primeiro abalo, a primeira queda e o fim.
## godot --headless --path . --script res://tools/dano_ritmo_probe.gd -- [--n=400] [--semente=7] [--teto]
## Roda a luta da simulação, sem palco. `--teto` reprova se o dano voltar a vir depressa demais ou se o jogo virar só decisão.
const DIVS := ["M57", "M70", "M77", "M93", "M120", "F57"]


func _initialize() -> void:
	var opt := {"n": "400", "semente": "7"}
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a == "--teto":
			strict = true
		elif a.contains("="):
			opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var ends := {"KO": 0, "TKO": 0, "FIN": 0, "DEC": 0, "EMP": 0}
	var rounds := [0, 0, 0, 0, 0]
	var early := [0, 0, 0]
	var kd := 0
	var heads := []
	var first := []
	var tank := [[], [], []]
	var n := int(opt.n)
	var known := DataDB.divisions().map(func(d: Dictionary) -> String: return d.id)
	var divs := DIVS.filter(func(d: String) -> bool: return d in known)
	for k in n:
		var w := GameWorld.new()
		w.rng.seed = int(opt.semente) * 1000 + k
		var div: Dictionary = DataDB.divisions()[known.find(divs[k % divs.size()])]
		var level := w.rng.randf_range(55.0, 82.0)
		var e := FightEngine.new()
		e.setup(FighterGenerator.make(w, div.id, level + w.rng.randf_range(-5, 5)), FighterGenerator.make(w, div.id, level + w.rng.randf_range(-5, 5)), 3, false, w.rng, {"narrate": true, "ko": div.ko})
		var seen := false
		while not e.finished and e.round_no < 3:
			e.begin_round()
			while e.round_live:
				e.step_round()
				for i in 2:
					if int(e.s[i].kd) > 0 and not seen:
						seen = true
						kd += 1
						var at := (e.round_no - 1) * 300.0 + e.t
						first.append(at)
						heads.append(int(e.s[1 - i].total.head))
						for j in 3:
							early[j] += int(at < [30.0, 60.0, 120.0][j])
			for i in 2:
				(tank[e.round_no - 1] as Array).append(float(e.s[i].st))
			if e.finished:
				break
		ends[String(e.result.get("method", "DEC"))] = int(ends.get(String(e.result.get("method", "DEC")), 0)) + 1
		if e.finished:
			rounds[e.round_no - 1] += 1
	first.sort()
	heads.sort()
	print("RITMO DO DANO · %d lutas" % n)
	print("  fim: ", ends, "  rounds dos fins: ", rounds.slice(0, 3))
	print("  lutas com queda por golpe: %.1f%%  antes de 30 s %.1f%%  60 s %.1f%%  120 s %.1f%%" % [100.0 * kd / n, 100.0 * early[0] / n, 100.0 * early[1] / n, 100.0 * early[2] / n])
	if not first.is_empty():
		print("  primeira queda: mediana %d s · golpes na cabeça até ela: p10 %d, p50 %d, p90 %d" % [first[first.size() / 2], heads[heads.size() / 10], heads[heads.size() / 2], heads[heads.size() * 9 / 10]])
	for j in 3:
		var v: Array = tank[j]
		v.sort()
		if not v.is_empty():
			print("  fôlego no fim do round %d: p10 %.2f  p50 %.2f  p90 %.2f" % [j + 1, v[v.size() / 10], v[v.size() / 2], v[v.size() * 9 / 10]])
	var bad := 0
	if strict:
		if 100.0 * early[1] / n > 4.0:
			bad = 1
			push_error("quedas demais no primeiro minuto")
		if float(int(ends.KO) + int(ends.TKO)) / n < 0.22:
			bad = 1
			push_error("nocautes de menos")
	quit(bad)
