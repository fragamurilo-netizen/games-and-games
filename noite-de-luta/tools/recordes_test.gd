extends SceneTree
## Livro de recordes do UFC (RecordBook, 3.48): começa nos números do livro, muda com as lutas da
## carreira, dá a notícia da quebra, volta igual pelo save e abre save antigo sem o livro.
## godot --headless --path . --script res://tools/recordes_test.gd [-- --semanas=8]

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _top(w: GameWorld, id: String) -> Dictionary:
	var rows := RecordBook.rows(w, RecordBook.def_of(id))
	return rows[0] if not rows.is_empty() else {}


## Uma noite do UFC feita nesta semana com uma luta: `a` vence `b` pelo método dado.
func _night(w: GameWorld, a: Fighter, b: Fighter, method: String, secs: float = 300.0, rnd: int = 3) -> FightEvent:
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.week = w.week
	ev.tier = 2
	ev.name = "UFC Teste"
	ev.done = true
	var bt := Bout.new()
	bt.id = w.new_id()
	bt.event_id = ev.id
	bt.week = w.week
	bt.a = a.id
	bt.b = b.id
	bt.division = a.division
	bt.status = "feita"
	bt.result = {"winner_id": a.id, "method": method, "round": rnd, "time": secs, "stats": []}
	ev.bouts = [bt.id]
	w.events[ev.id] = ev
	w.bouts[bt.id] = bt
	for i in 2:
		var f := a if i == 0 else b
		f.history.append({"week": w.week, "opp": (b if i == 0 else a).id, "res": "V" if i == 0 else "D", "method": method,
			"round": rnd, "time": secs, "event": ev.name, "title": false, "tier": 2, "bout": bt.id})
	return ev


func _run() -> void:
	var weeks := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	_ok(RecordBook.defs().size() >= 12, "livro com %d recordes" % RecordBook.defs().size())
	# Sem carreira: o livro como veio.
	var book := RecordBook.board(null)
	_ok(String(book[0].rows[0].name) == "Jim Miller" and int(book[0].rows[0].value) == 28, "sem carreira: Jim Miller, 28 vitórias")
	var t0 := Time.get_ticks_msec()
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	print("     carreira em %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	var board := RecordBook.board(w)
	print("     quadro em %d ms" % (Time.get_ticks_msec() - t0))
	var expect := {"vitorias": ["Jim Miller", 28], "lutas": ["Jim Miller", 48], "nocautes": ["Derrick Lewis", 16],
		"submissoes": ["Charles Oliveira", 17], "sequencia": ["Islam Makhachev", 17], "cinturao": ["Jon Jones", 16],
		"bonus": ["Charles Oliveira", 21], "ko_rapido": ["Jorge Masvidal", 5]}
	for it: Dictionary in board:
		var id := String(it.def.id)
		if not expect.has(id):
			continue
		var r: Dictionary = it.rows[0] if not (it.rows as Array).is_empty() else {}
		_ok(not r.is_empty() and RecordBook._fold(String(r.name)) == RecordBook._fold(String(expect[id][0])) and int(r.value) == int(expect[id][1]),
			"%s começa com %s (%s)" % [id, expect[id][0], str(r.get("text", "-"))])
	var miller := RecordBook.fighter_named(w, "Jim Miller")
	var lewis := RecordBook.fighter_named(w, "Derrick Lewis")
	_ok(miller != null and lewis != null, "Jim Miller e Derrick Lewis estão no mundo")
	if miller == null or lewis == null:
		quit(1)
		return
	# Semanas normais: nada quebra sem luta, ninguém aparece sem fonte.
	for i in weeks:
		Career.advance_week(w, true)
	_ok(int(w.records.get("v", 0)) == RecordBook.V, "o livro entrou no save na primeira semana")
	var log0 := (w.records.get("log", []) as Array).size()
	# Jim Miller vence: amplia o recorde de vitórias e de lutas.
	var rival := w.fighters.values().filter(func(f: Fighter) -> bool: return f.division == miller.division and f.id != miller.id and not f.retired)[0] as Fighter
	var ev := _night(w, miller, rival, "FIN", 70.0, 1)
	RecordBook.after_week(w, [ev])
	_ok(int(_top(w, "vitorias").value) == 29 and String(_top(w, "vitorias").name) == miller.display_name(), "Jim Miller chega a 29 vitórias")
	_ok(bool(_top(w, "vitorias").changed), "a linha marca a mudança nesta carreira")
	var log: Array = w.records.get("log", [])
	_ok(log.size() > log0 and log.any(func(e: Dictionary) -> bool: return String(e.id) == "vitorias" and String(e.kind) == "amplia"), "quebra registrada (amplia)")
	_ok(w.news.any(func(n: Dictionary) -> bool: return String(n.text).contains("amplia o recorde de mais vitórias")), "notícia da quebra")
	# Derrick Lewis nocauteia em 4 segundos: novo nocaute mais rápido e 17 nocautes.
	w.week += 1
	var ev2 := _night(w, lewis, rival, "KO", 4.0, 1)
	RecordBook.after_week(w, [ev2])
	_ok(String(_top(w, "ko_rapido").name) == lewis.display_name() and int(_top(w, "ko_rapido").value) == 4, "nocaute mais rápido passa a ser 0:04")
	_ok(int(_top(w, "nocautes").value) == 17, "Derrick Lewis chega a 17 nocautes")
	_ok((w.records.log as Array).any(func(e: Dictionary) -> bool: return String(e.id) == "ko_rapido" and String(e.kind) == "quebra"), "quebra do nocaute mais rápido")
	# Save e volta.
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok((back.records.get("log", []) as Array).size() == (w.records.log as Array).size(), "quebras voltam pelo save")
	_ok(int(_top(back, "vitorias").value) == 29, "valor volta pelo save")
	# Save antigo, sem o livro.
	var old := w.to_dict()
	old.erase("recs")
	var oldw := GameWorld.from_dict(JSON.parse_string(JSON.stringify(old)))
	_ok(oldw.records.is_empty(), "save antigo abre sem o livro")
	_ok(int(_top(oldw, "vitorias").value) == 29, "save antigo conta as lutas que já tem")
	Career.advance_week(oldw, true)
	_ok(int(oldw.records.get("v", 0)) == RecordBook.V or Calendar.events_in_week(oldw, oldw.week - 1).filter(func(e: FightEvent) -> bool: return e.tier == 2).is_empty(), "save antigo ganha o livro na primeira noite do UFC")
	# Na ativa: só quem luta.
	var active := RecordBook.rows(w, RecordBook.def_of("sequencia"), true)
	_ok(active.all(func(r: Dictionary) -> bool: return int(r.fid) >= 0 and not w.fighter(int(r.fid)).retired), "filtro na ativa")
	# Mundo inventado: o livro não vale.
	RealWorld.pending = false
	var fict := WorldGenerator.generate(5, false)
	_ok(not RecordBook.applies(fict), "mundo inventado fica com os recordes da liga")
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)
