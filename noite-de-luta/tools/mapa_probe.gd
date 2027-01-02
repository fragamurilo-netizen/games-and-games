extends SceneTree
## O mapa do mundo não pode pôr cidade no lugar errado: toda noite marcada e toda academia têm de estar no atlas, dentro do papel, e a
## agenda da casa aparece nele. Um ano de mundo nos dois papéis.
##   godot --headless --path . --script res://tools/mapa_probe.gd [-- --mundo=arquivo.json]
var _fail := 0


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _ok(what: String, yes: bool, more := "") -> void:
	print("%s %s%s" % ["ok  " if yes else "FALHA", what, "  (%s)" % more if more != "" else ""])
	_fail += int(not yes)


func _run() -> void:
	# Marcos conhecidos: se a projeção ou a tabela saírem do lugar, estes acusam.
	_ok("Nova York fica a leste de Las Vegas", Atlas.graus("Nova York", "USA").x > Atlas.graus("Las Vegas", "USA").x + 30.0)
	_ok("São Paulo a Las Vegas dá uns 9.700 km", absf(Atlas.km(Atlas.graus("São Paulo", "BRA"), Atlas.graus("Las Vegas", "USA")) - 9700.0) < 400.0, "%d" % int(Atlas.km(Atlas.graus("São Paulo", "BRA"), Atlas.graus("Las Vegas", "USA"))))
	_ok("o nome em português acha a cidade", Atlas.conhece("Joanesburgo", "RSA") and Atlas.graus("Joanesburgo", "RSA") == Atlas.graus("Johannesburg", "RSA"))
	_ok("o sul fica embaixo", Atlas.lugar("Sydney", "AUS").y > Atlas.lugar("London", "ENG").y)
	for path: String in _worlds():
		var w: GameWorld
		if path == "":
			w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.BLACK, 250000.0, 2027)
		else:
			w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
			RealWorld.sync(w)
		print("== ", path if path != "" else "carreira nova")
		var lost := {}
		for ev: FightEvent in w.events.values():
			# Uma noite marcada só pelo país vale a cidade principal dele.
			if ev.city != "" and not _known(ev.city, ev.nation):
				lost["%s|%s" % [ev.city, ev.nation]] = ev.name
		_ok("toda noite tem lugar no mapa", lost.is_empty(), str(lost.keys().slice(0, 12)) if not lost.is_empty() else "%d noites" % w.events.size())
		var gyms := {}
		for t: Team in w.teams.values():
			if t.city != "" and not _known(t.city, t.nation):
				gyms["%s|%s" % [t.city, t.nation]] = t.name
		_ok("toda academia também", gyms.is_empty(), str(gyms.keys().slice(0, 12)) if not gyms.is_empty() else "%d equipes" % w.teams.size())
		var t0 := Time.get_ticks_msec()
		var all := WorldPlaces.all(w)
		var ms := Time.get_ticks_msec() - t0
		_ok("todos os lugares dentro do papel", all.all(func(p: WorldPlaces.Place) -> bool: return p.at.x >= 0.0 and p.at.x <= 1.0 and p.at.y >= 0.0 and p.at.y <= Atlas.altura()), "%d lugares em %d ms" % [all.size(), ms])
		_ok("a casa está nele", all.any(func(p: WorldPlaces.Place) -> bool: return p.home))
		_ok("há noites para ver", all.filter(func(p: WorldPlaces.Place) -> bool: return not p.nights.is_empty()).size() >= 5)
	print("FALHAS %d" % _fail)
	quit(1 if _fail > 0 else 0)


func _known(city: String, nation: String) -> bool:
	return Atlas.conhece(city, nation) or Atlas.conhece(city.get_slice(",", 0), nation) or city == DataDB.nation_name(nation)


func _worlds() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mundo="):
			return Array(a.substr(8).split(","))
	return [""]
