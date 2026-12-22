extends SceneTree
## Quem do Mundo real entra na carreira e como (3.48). Monta uma carreira nova do Mundo real e
## confere cada nome do Editor do Mundo Real: se está no mundo, se tem as lutas de verdade, o
## estilo e o repertório refinados. Mostra o que falta por organização.
## godot --headless --path . --script res://tools/elenco_real_probe.gd [-- --faltando=ksw]

const Index := preload("res://scripts/systems/world_editor_index.gd")


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var show := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--faltando="):
			show = a.substr(11)
	var t0 := Time.get_ticks_msec()
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	print("carreira montada em %d ms, %d atletas no mundo, %d reais" % [Time.get_ticks_msec() - t0, w.fighters.size(),
		w.fighters.values().filter(func(f: Fighter) -> bool: return RealWorld.is_real_fighter(f)).size()])
	var rows := Index.all()
	var by_org := {}
	var missing := []
	for row: Dictionary in rows.values():
		var f := Index.career_fighter(w, row)
		for org: String in row.orgs:
			var s: Dictionary = by_org.get(org, {"n": 0, "mundo": 0, "lutas": 0, "rep": 0})
			s.n += 1
			if f != null:
				s.mundo += 1
				if RealBouts.has(f):
					s.lutas += 1
				if f.vida.has("rep"):
					s.rep += 1
			elif show != "" and org == show:
				missing.append(row.name)
			by_org[org] = s
	var tot := {"n": 0, "mundo": 0, "lutas": 0, "rep": 0}
	var keys := by_org.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(by_org[a].n) > int(by_org[b].n))
	for org: String in keys:
		var s: Dictionary = by_org[org]
		print("%-12s nomes %4d  no mundo %4d  lutas reais %4d  repertório %4d" % [org, s.n, s.mundo, s.lutas, s.rep])
		for k: String in tot:
			tot[k] = int(tot[k]) + int(s[k])
	print("TOTAL        nomes %4d  no mundo %4d  lutas reais %4d  repertório %4d (fichas: %d)" % [tot.n, tot.mundo, tot.lutas, tot.rep, rows.size()])
	if not missing.is_empty():
		print("fora do mundo (%s): %s" % [show, ", ".join(missing.slice(0, 60))])
	quit(0)
