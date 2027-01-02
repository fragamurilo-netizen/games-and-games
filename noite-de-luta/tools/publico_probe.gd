extends SceneTree
## A popularidade da liga em cada país (presidente): de onde parte, o que a move, o que ela mexe e que nada acontece nos outros modos.
##   godot --headless --path . --script res://tools/publico_probe.gd [-- --anos=3] [--ufc] [--mundo=arquivo.json]
## O dinheiro em anos, com e sem ela: economy_probe.gd -- --role=presidente [--sem-popularidade]
var _fail := 0


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _ok(what: String, yes: bool, more := "") -> void:
	print("%s %s%s" % ["ok  " if yes else "FALHA", what, "  (%s)" % more if more != "" else ""])
	_fail += int(not yes)


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.get_slice("=", 1)
	return other


func _tabela(w: GameWorld) -> String:
	var p: Dictionary = w.site.pub.p
	var keys := p.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return p[a] > p[b])
	return ", ".join(keys.slice(0, 24).map(func(k: String) -> String: return "%s %d" % [k, roundi(p[k])]))


func _run() -> void:
	var ufc := "--ufc" in OS.get_cmdline_user_args()
	var path := _arg("mundo", "")
	var w: GameWorld
	if path != "":
		# Nos saves antigos o resumo vem na primeira linha; o mundo é sempre a última.
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path).strip_edges().split("\n")[-1]))
		RealWorld.sync(w)
		_ok("o save é de presidente", w.is_president())
		var had := w.site.has("pub")
		Publico.abre(w)
		_ok("save antigo abre com a conta feita", w.site.has("pub"), "já tinha" if had else "%d países com hábito, %d com assunto" % [w.site.pub.h.size(), w.site.pub.y.size()])
	else:
		AppSettings.world_real = ufc
		w = Org.new_career("Liga Teste", "LTE", "USA" if ufc else "BRA", Color.RED, Color.BLACK, 12000000.0, 2027, "Las Vegas" if ufc else "Recife", "", ufc)
	print("prestígio %d · %s" % [roundi(w.user_team().reputation), _tabela(w)])
	var p: Dictionary = w.site.pub.p
	_ok("todo valor entre 0 e 100", p.values().all(func(v: float) -> bool: return v >= 0.0 and v <= 100.0), "%d países" % p.size())
	_ok("no primeiro dia a conta da liga não muda", absf(Publico.forca(w) - 1.0) < 0.001)
	if path == "" and not ufc:
		_ok("a sede gosta mais da liga que um país parecido", p.BRA > p.CAN + 10.0, "%.0f x %.0f" % [p.BRA, p.CAN])
		_ok("lá longe quase ninguém conhece", p.IND < 20.0, "%.0f" % p.IND)
	_ok("Reino Unido é um só", Publico.valor(w, "SCO") == Publico.valor(w, "ENG"))
	# Uma noite boa e uma ruim, no mesmo país, com o resto igual.
	var copy := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	RealWorld.sync(copy)
	_ok("o save guarda a conta", JSON.stringify(copy.site.pub.p) == JSON.stringify(w.site.pub.p))
	var ev: FightEvent = Org.upcoming_events(copy)[0]
	ev.nation = "POL"
	ev.city = "Varsóvia"
	for b: Bout in Card.bouts(copy, ev):
		b.status = "feita"
		b.result = {"winner_id": b.a, "method": "KO", "round": 1}
	var was: float = copy.site.pub.p.POL
	ev.report = {"draw": 78.0, "crowd": 15000, "capacity": 15000, "finishes": 9}
	Publico.noite(copy, ev)
	var good: float = copy.site.pub.p.POL
	_ok("noite boa conquista o país", good > was + 2.0, "%.1f -> %.1f" % [was, good])
	_ok("e o mapa diz por quê", Publico.motivo(copy, "POL") != "", Publico.motivo(copy, "POL"))
	for i in 90:
		copy.week += 1
		Publico.semana(copy)
	_ok("sem voltar, o país esquece devagar", copy.site.pub.p.POL < good or copy.site.pub.h.get("POL", 0.0) < 3.0, "%.1f" % copy.site.pub.p.POL)
	for b: Bout in Card.bouts(copy, ev):
		b.result.method = "DEC"
	was = copy.site.pub.p.POL
	ev.report = {"draw": 25.0, "crowd": 4000, "capacity": 15000, "finishes": 0}
	Publico.noite(copy, ev)
	_ok("noite vazia e morna esfria o país", copy.site.pub.p.POL < was or not Card.bouts(copy, ev)[-1].title, "%.1f -> %.1f" % [was, copy.site.pub.p.POL])
	var seats := Venue.cities().map(func(c: Array) -> float: return float((Publico.procura(w, String(c[1])) + ["", 0.0]).filter(func(x: Variant) -> bool: return x is float)[0]))
	_ok("nas sedes a procura sobe e desce em volta do zero", absf(seats.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / seats.size()) < 0.03, "%.3f a %.3f" % [seats.min(), seats.max()])
	var boss := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.BLACK, 250000.0, 2027)
	Publico.semana(boss)
	_ok("nos outros modos não existe conta", not boss.site.has("pub") and Publico.valor(boss, "BRA") == -1.0 and Publico.procura(boss, "BRA").is_empty() and Publico.forca(boss) == 1.0 and Publico.berco(boss) == "")
	# O índice do mapa põe cada cidade no país dela.
	var wrong: Array = []
	for c: Array in Venue.cities():
		var at := Atlas.lugar(String(c[0]), String(c[1]))
		if Atlas.pais_em(at) != Publico.pais(String(c[1])):
			wrong.append("%s %s" % [c[0], Atlas.pais_em(at)])
	_ok("tocar o mapa em cima de cada sede dá o país dela", wrong.is_empty(), str(wrong))
	var ms := Time.get_ticks_usec()
	Publico._repousos(w, w.site.pub)
	var slow := (Time.get_ticks_usec() - ms) / 1000.0
	_ok("a conta da semana é leve", slow < 30.0, "%.1f ms" % slow)
	print("FALHAS %d" % _fail)
	quit(1 if _fail > 0 else 0)
