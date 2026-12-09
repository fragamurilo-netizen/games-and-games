extends SceneTree
## Sonda de quem são os lutadores do mundo: traços de personalidade, caminhos até o MMA
## (Trajetoria), quanta gente tem apelido e de que tipo, e quantos apelidos a torcida deu depois de
## N semanas (Apelido.after_win). Também mede, numa amostra de lutas, quanto o matador nocauteia e
## o cauteloso decide.
## godot --headless --path . --script res://tools/persona_probe.gd -- [--weeks=52] [--seed=7]


func _initialize() -> void:
	var weeks := 52
	var seed := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	var w := Career.new_career("Equipe Sonda", "SND", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 300000.0, seed)
	var traits := {}
	var paths := {}
	var pros := 0
	var nick := 0
	var before := {}
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		for t: String in f.traits:
			traits[t] = int(traits.get(t, 0)) + 1
		var k := String(Trajetoria.of(f)[0])
		paths[k] = int(paths.get(k, 0)) + 1
		if f.is_pro():
			pros += 1
			if f.nickname != "":
				nick += 1
		before[f.id] = f.nickname
	print("Traços (no começo):")
	var keys := traits.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(traits[a]) > int(traits[b]))
	for t: String in keys:
		print("  %-14s %d" % [t, traits[t]])
	print("Caminhos:")
	for p: String in paths:
		print("  %-14s %d" % [p, paths[p]])
	print("Profissionais com apelido: %d de %d (%.0f%%)" % [nick, pros, 100.0 * nick / maxf(1.0, pros)])
	var res := {}
	for i in weeks:
		for d: Dictionary in w.decisions.duplicate():
			Decisions.resolve(w, int(d["id"]), -1)
		w.offers.clear()
		Career.advance_week(w, true)
	var earned: Array = []
	for f: Fighter in w.fighters.values():
		if before.has(f.id) and String(before[f.id]) == "" and f.nickname != "":
			earned.append("%s \"%s\" (%s)" % [f.display_name(), f.nickname, f.nation])
		# Como cada temperamento vence.
		for h: Dictionary in f.history:
			if int(h.get("week", -1)) < w.week - weeks or String(h.get("res", "")) != "V":
				continue
			for t: String in ["matador", "cauteloso", "estrategista", "showman"]:
				if f.traits.has(t):
					var r: Dictionary = res.get(t, {"ko": 0, "fin": 0, "dec": 0})
					var m := String(h.get("method", ""))
					r["ko" if m in ["KO", "TKO"] else ("fin" if m == "FIN" else "dec")] += 1
					res[t] = r
	print("Apelidos dados pela torcida em %d semanas: %d" % [weeks, earned.size()])
	for e: String in earned.slice(0, 25):
		print("  " + e)
	print("Como vencem (KO/TKO, finalização, decisão):")
	for t: String in res:
		var r: Dictionary = res[t]
		var tot := maxf(1.0, float(r["ko"] + r["fin"] + r["dec"]))
		print("  %-14s KO %2.0f%%  FIN %2.0f%%  DEC %2.0f%%  (%d vitórias)" % [t, 100.0 * r["ko"] / tot, 100.0 * r["fin"] / tot, 100.0 * r["dec"] / tot, int(tot)])
	quit()
