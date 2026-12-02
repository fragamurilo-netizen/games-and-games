extends SceneTree
## Sonda do mundo real: cria uma carreira, anda N semanas e mostra de onde vêm os lutadores, a
## escola de cada país, nomes, sobrenomes e apelidos repetidos e quanto cada academia é da terra.
## godot --headless --path . --script res://tools/realism_probe.gd -- [--weeks=0] [--seed=2027]


func _initialize() -> void:
	var weeks := 0
	var sd := 2027
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			sd = int(a.substr(7))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, sd)
	for _i in weeks:
		Career.advance_week(w, true)
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired)
	var ret: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.retired)
	print("ativos %d, aposentados %d, semanas %d" % [act.size(), ret.size(), weeks])
	_nations(act, "ATIVOS")
	var top: Array = []
	for div: String in w.rankings:
		for fid in (w.rankings[div] as Array).slice(0, 16):
			top.append(w.fighter(int(fid)))
	_nations(top, "TOP 15 DAS CATEGORIAS")
	_styles(act)
	_names(act + ret)
	_teams(w, act)


func _count(arr: Array, key: Callable) -> Dictionary:
	var c := {}
	for x in arr:
		var k: Variant = key.call(x)
		c[k] = int(c.get(k, 0)) + 1
	return c


func _sorted(c: Dictionary) -> Array:
	var ks: Array = c.keys()
	ks.sort_custom(func(a, b) -> bool: return int(c[a]) > int(c[b]))
	return ks


func _nations(arr: Array, title: String) -> void:
	var c := _count(arr, func(f: Fighter) -> String: return f.nation)
	var ks := _sorted(c)
	var line := ""
	for k in ks.slice(0, 30):
		line += "%s %d (%.1f%%)  " % [k, c[k], 100.0 * c[k] / arr.size()]
	print("\n== PAÍSES %s: %d países, %d lutadores" % [title, ks.size(), arr.size()])
	print(line)
	var tail := 0
	for k in ks:
		if int(c[k]) <= 3:
			tail += 1
	print("países com até 3 lutadores: %d" % tail)


func _styles(arr: Array) -> void:
	print("\n== ESCOLA POR PAÍS")
	for nat: String in ["BRA", "USA", "RUS", "ENG", "MEX", "POL", "CHN", "JPN", "THA", "NED", "GEO", "KAZ", "IRL", "FRA", "KOR", "NGA", "CUB", "AUS"]:
		var sub: Array = arr.filter(func(f: Fighter) -> bool: return f.nation == nat)
		if sub.is_empty():
			continue
		var c := _count(sub, func(f: Fighter) -> String: return f.base)
		var cu := _count(sub, func(f: Fighter) -> String: return NameGenerator.base_culture(String(f.look.get("cu", ""))) + ("+" if String(f.look.get("cu", "")).contains("+") else ""))
		var line := ""
		for k in _sorted(c).slice(0, 7):
			line += "%s %d%%  " % [k, int(round(100.0 * c[k] / sub.size()))]
		var cl := ""
		for k in _sorted(cu).slice(0, 5):
			cl += "%s %d%%  " % [k, int(round(100.0 * cu[k] / sub.size()))]
		var ex := ""
		for f: Fighter in sub.slice(0, 6):
			ex += f.display_name() + (" \"%s\"" % f.nickname if f.nickname != "" else "") + ", "
		print("%s (%d): %s| nomes: %s| ex: %s" % [nat, sub.size(), line, cl, ex])


func _names(arr: Array) -> void:
	var fc := _count(arr, func(f: Fighter) -> String: return f.first)
	var lc := _count(arr, func(f: Fighter) -> String: return f.last)
	var nc := _count(arr.filter(func(f: Fighter) -> bool: return f.nickname != ""), func(f: Fighter) -> String: return f.nickname)
	var full := _count(arr, func(f: Fighter) -> String: return f.first + " " + f.last)
	var disp := _count(arr, func(f: Fighter) -> String: return f.display_name())
	print("\n== NOMES (%d lutadores, ativos e aposentados)" % arr.size())
	for pair: Array in [["primeiros nomes", fc], ["sobrenomes", lc], ["apelidos", nc], ["nome curto na tela", disp]]:
		var c: Dictionary = pair[1]
		var ks := _sorted(c)
		var line := ""
		for k in ks.slice(0, 18):
			line += "%s %d, " % [k, c[k]]
		var rep := 0
		for k in ks:
			if int(c[k]) > 1:
				rep += int(c[k])
		print("%s: %d diferentes, %d lutadores com repetido | %s" % [pair[0], ks.size(), rep, line])
	var dup := 0
	for k in full:
		if int(full[k]) > 1:
			dup += 1
	print("nome completo repetido: %d" % dup)
	# Mesmo sobrenome na mesma categoria (o que confunde no ranking).
	var same := 0
	var by := {}
	for f: Fighter in arr:
		if f.retired:
			continue
		var k := f.division + "|" + f.last
		by[k] = int(by.get(k, 0)) + 1
	for k in by:
		if int(by[k]) > 1:
			same += int(by[k])
	print("ativos que dividem sobrenome com alguém da mesma categoria: %d" % same)


func _teams(w: GameWorld, act: Array) -> void:
	print("\n== ACADEMIAS (quanto do elenco é da terra)")
	var tot := 0
	var home := 0
	for t: Team in w.teams.values():
		var mem: Array = act.filter(func(f: Fighter) -> bool: return f.team_id == t.id)
		if mem.is_empty():
			continue
		var h := mem.filter(func(f: Fighter) -> bool: return f.nation == t.nation).size()
		tot += mem.size()
		home += h
		var c := _count(mem, func(f: Fighter) -> String: return f.nation)
		var line := ""
		for k in _sorted(c).slice(0, 6):
			line += "%s %d " % [k, c[k]]
		print("%s (%s) %d lutadores, %d da terra | %s" % [t.name, t.nation, mem.size(), h, line])
	print("TOTAL: %d em equipes, %d da terra (%.0f%%)" % [tot, home, 100.0 * home / maxi(1, tot)])
	var free: Array = act.filter(func(f: Fighter) -> bool: return f.team_id < 0)
	_nations(free, "SEM EQUIPE (MERCADO)")
	quit()
