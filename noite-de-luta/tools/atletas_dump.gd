extends SceneTree
## Grava como cada atleta real chega à carreira nova do Mundo real: nível, atributos, escola,
## traços, cartel e quantas lutas de verdade ele tem. `tools/atletas_auditoria.py` compara dois
## destes arquivos e aponta o que está fora da régua.
## godot --headless --path . --script res://tools/atletas_dump.gd -- --out=/tmp/atletas.json [--seed=2027]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var out := "/tmp/atletas.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var t0 := Time.get_ticks_msec()
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	print("carreira montada em %d ms, %d atletas" % [Time.get_ticks_msec() - t0, w.fighters.size()])
	var rows := []
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f):
			continue
		var past := PastFights.of(w, f)
		rows.append({"nome": f.display_name(), "chave": f.first + "|" + f.last, "div": f.division, "pais": f.nation,
			"liga": String(f.vida.get("liga_real", "ufc" if f.vida.has("ufc_start") else "")), "org": String(f.league.get("o", "")),
			"ufc": Promotions.on_roster(w, f),
			"nivel": f.level(), "pot": roundi(f.potential), "rating": roundi(f.rating), "fama": roundi(f.popularity),
			"idade": f.age(w.year(), w.month()), "base": f.base, "base2": f.base2, "tracos": f.traits, "jogo": Archetype.of(f), "sig": f.sig,
			"cartel": f.record, "seq": f.streak, "alt": f.height_cm, "env": f.reach_cm, "canhoto": f.southpaw, "aposentado": f.retired,
			"reais": past.filter(func(h: Dictionary) -> bool: return bool(h.get("real", false))).size(), "lutas": f.fights(),
			"ultima": f.last_fight_week, "attrs": f.attrs.duplicate()})
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify(rows))
	file.close()
	print(rows.size(), " atletas reais em ", out)
	quit(0)
