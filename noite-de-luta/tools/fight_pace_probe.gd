extends SceneTree
## Andamento das lutas (1.52.0): quanto do round fica em pé, no clinch e no chão, quanto dura cada
## clinch, golpes por minuto e a mistura dos golpes (alvo, tipo), para comparar com o MMA real
## (UFC: ~65-75% do tempo em pé à distância, ~10-15% no clinch, ~15-25% no chão; ~8-10 golpes
## significativos tentados por lutador por minuto; ~55-60% na cabeça, ~20% no corpo, ~20% nas pernas).
## godot --headless --path . --script res://tools/fight_pace_probe.gd -- --n=200 --seed=7 [--div=M77]


func _initialize() -> void:
	var n := 200
	var seed_v := 7
	var div := "M77"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--div="):
			div = a.substr(6)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var t_pos := {"solto": 0.0, "clinch": 0.0, "chao": 0.0}
	var clinch_n := 0
	var clinch_t := 0.0
	var kinds := {}
	var zones := {"head": 0, "body": 0, "legs": 0}
	var att := 0
	var minutes := 0.0
	var feints := 0
	var counters := 0
	for i in n:
		var lvl := w.rng.randf_range(50.0, 80.0)
		var fa := FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0))
		var fb := FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0))
		var e := FightEngine.new()
		e.setup(fa, fb, 3, false, w.rng, {"narrate": true})
		e.run_all()
		var last_t := 0.0
		var last_pos := "solto"
		var last_r := 1
		var c_start := -1.0
		for b: Dictionary in e.beats:
			var r := int(b.get("r", 1))
			var t := float(b.get("t", 0.0))
			if r != last_r:
				t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, FightEngine.ROUND_S - last_t)
				minutes += FightEngine.ROUND_S / 60.0
				last_t = 0.0
				last_r = r
				if c_start >= 0.0:
					clinch_t += FightEngine.ROUND_S - c_start
					c_start = -1.0
				last_pos = "solto"
			t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, t - last_t)
			last_t = t
			var pos := String(b.get("pos", "solto"))
			if pos == "clinch" and last_pos != "clinch":
				clinch_n += 1
				c_start = t
			elif pos != "clinch" and last_pos == "clinch" and c_start >= 0.0:
				clinch_t += t - c_start
				c_start = -1.0
			last_pos = pos
			var type := String(b.get("type", ""))
			if type == "golpe":
				att += 1
				var k := String(b.get("k", ""))
				kinds[k] = int(kinds.get(k, 0)) + 1
				var z := String(b.get("z", "head"))
				zones[z] = int(zones.get(z, 0)) + 1
				if bool(b.get("ctr", false)):
					counters += 1
			elif type == "finta":
				feints += 1
		var end_t := last_t
		t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, (FightEngine.ROUND_S if not e.finished else end_t) - last_t)
		minutes += (FightEngine.ROUND_S if not e.finished else end_t) / 60.0
		if c_start >= 0.0:
			clinch_t += end_t - c_start
	var tot := float(t_pos["solto"]) + float(t_pos["clinch"]) + float(t_pos["chao"])
	print("tempo: em pé %4.1f%%  clinch %4.1f%%  chão %4.1f%%" % [float(t_pos["solto"]) * 100.0 / tot, float(t_pos["clinch"]) * 100.0 / tot, float(t_pos["chao"]) * 100.0 / tot])
	print("clinch: %d por luta, %4.1f s em média" % [roundi(float(clinch_n) / float(n)), clinch_t / maxf(1.0, float(clinch_n))])
	print("golpes em pé/clinch tentados por lutador por minuto: %4.1f   fintas/luta %4.1f   contragolpes %4.1f%%" % [float(att) / maxf(1.0, minutes) / 2.0, float(feints) / float(n), float(counters) * 100.0 / maxf(1.0, float(att))])
	var zt := float(zones["head"]) + float(zones["body"]) + float(zones["legs"])
	print("alvo: cabeça %4.1f%%  corpo %4.1f%%  pernas %4.1f%%" % [float(zones["head"]) * 100.0 / zt, float(zones["body"]) * 100.0 / zt, float(zones["legs"]) * 100.0 / zt])
	var keys := kinds.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(kinds[a]) > int(kinds[b]))
	var line := ""
	for k: String in keys:
		line += "%s %4.1f%%  " % [k, float(kinds[k]) * 100.0 / float(att)]
	print("golpes: ", line)
	quit()
