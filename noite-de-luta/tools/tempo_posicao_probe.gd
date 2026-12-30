extends SceneTree
## Onde a luta acontece: quanto tempo em pé, no clinch e no chão, quanto disso na grade, e quanto dura cada
## clinch. Só imprime, não reprova. Compare antes e depois de mexer em `fight_engine.gd`.
## godot --headless --path . --script res://tools/tempo_posicao_probe.gd -- [--n=60]
const STYLES := ["boxe", "muay_thai", "wrestling", "bjj", "sambo", "karate", "judo"]


func _initialize() -> void:
	var n := 60
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = int(arg.substr(4))
	var w := GameWorld.new()
	w.rng.seed = 77
	var spent := {"solto": 0.0, "clinch": 0.0, "chao": 0.0}
	var fence := spent.duplicate()
	var clinches: Array[float] = []
	var arrivals: Array[float] = []
	for i in n:
		var a := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
		var b := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + i
		var e := FightEngine.new()
		e.setup(a, b, 3, false, rng, {"adjustments": true, "narrate": false, "capture": true, "timeline": true})
		while not e.is_over():
			e.begin_round()
			var last := ""
			var since := 0.0
			var touched := -1.0
			while e.round_live:
				var clock: float = e.t
				var pos: String = e.pos
				var at_fence: bool = e.cage
				e.step_round()
				var d := maxf(0.0, e.t - clock)
				spent[pos] = float(spent[pos]) + d
				if at_fence:
					fence[pos] = float(fence[pos]) + d
				if pos == "clinch":
					if last != "clinch":
						since = 0.0
						touched = -1.0
					if at_fence and touched < 0.0:
						touched = since
					since += d
				elif last == "clinch":
					clinches.append(since)
					if touched >= 0.0:
						arrivals.append(touched)
				last = pos
			if not e.is_over():
				e.between_rounds()
	var total := float(spent.solto) + float(spent.clinch) + float(spent.chao)
	for pos: String in spent:
		print("%s: %.1f%% do tempo, %.0f%% dele na grade" % [pos, 100.0 * float(spent[pos]) / total, 100.0 * float(fence[pos]) / maxf(0.1, float(spent[pos]))])
	clinches.sort()
	arrivals.sort()
	if not clinches.is_empty():
		print("clinches: %.1f por luta, mediana %.1f s, p90 %.1f s, %.0f%% chegam à grade (mediana %.1f s)" % [float(clinches.size()) / n,
			clinches[clinches.size() / 2], clinches[int(clinches.size() * 0.9)], 100.0 * arrivals.size() / clinches.size(), arrivals[arrivals.size() / 2] if not arrivals.is_empty() else -1.0])
	quit()
