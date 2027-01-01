extends SceneTree
## godot --headless --path . --script res://tools/posicoes_chao_probe.gd -- [--n=200] [--seed=11] [--div=M77]
## Quanto tempo a luta passa em cada posição do chão e em cada variação (borboleta, joelho na barriga, tartaruga...),
## quantas vezes cada uma aparece por luta e o que sai dela: golpe, passagem, raspagem, levantada e finalização.
## Reprova quando uma variação some (menos de 1 a cada 40 lutas) ou toma conta do chão (mais de 35% do tempo).

const Holds := preload("res://scripts/systems/ground_holds.gd")


func _initialize() -> void:
	var n := 200
	var seed_v := 11
	var div := "M77"
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--n="): n = int(v)
		elif a.begins_with("--seed="): seed_v = int(v)
		elif a.begins_with("--div="): div = v
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var secs := {}
	var came := {}
	var out := {}
	var floor_s := 0.0
	for i in n:
		var lvl := w.rng.randf_range(52.0, 82.0)
		var e := FightEngine.new()
		e.setup(FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0)), FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0)), 3, false, w.rng, {"narrate": true})
		e.run_all()
		var last := {}
		for b: Dictionary in e.beats:
			if last.get("pos", "") == "chao" and int(last.r) == int(b.r):
				var key := String(last.g) + (":" + String(last.hold) if last.has("hold") else "")
				var span := maxf(0.0, float(b.t) - float(last.t))
				secs[key] = float(secs.get(key, 0.0)) + span
				floor_s += span
				if String(b.type) in ["gnp", "passa", "raspa", "levanta", "fin", "repoe"]:
					var tally: Dictionary = out.get_or_add(key, {})
					tally[b.type] = int(tally.get(b.type, 0)) + 1
			if b.get("attempt", "") == "troca":
				came[b.to] = int(came.get(b.to, 0)) + 1
			last = b
	var bad := 0
	print("%-20s %7s %8s  saídas" % ["POSIÇÃO", "% chão", "s/luta"])
	var keys := secs.keys()
	keys.sort()
	for key: String in keys:
		print("%-20s %6.1f%% %8.1f  %s" % [key, 100.0 * float(secs[key]) / floor_s, float(secs[key]) / n, out.get(key, {})])
	print("MUDANÇAS por luta: ", ", ".join(came.keys().map(func(k: String) -> String: return "%s %.2f" % [k, float(came[k]) / n])))
	for name: String in Holds.SPEC:
		var share := float(secs.get(String(Holds.SPEC[name].pos) + ":" + name, 0.0)) / floor_s
		if float(came.get(name, 0)) / n < 0.025 or share > 0.35:
			bad += 1
			print("FALHA %s: %d vezes em %d lutas, %.1f%% do chão" % [name, int(came.get(name, 0)), n, 100.0 * share])
	print("posicoes_chao_probe: %d falha(s), %.0f s de chão por luta" % [bad, floor_s / n])
	quit(1 if bad else 0)
