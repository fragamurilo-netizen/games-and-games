extends SceneTree
## O Contender Series do começo ao fim na carreira de atleta, sem tela: convite, semana da luta, noite, resposta, contrato e estreia.
## godot --headless --path . --script res://tools/contender_atleta_probe.gd -- --semente=3 [--mundo=arq]
## `--mundo` guarda o mundo pronto na semana dos convites e aproveita na próxima vez: chegar até agosto é a parte demorada.
var bad := 0


func check(ok: bool, what: String) -> bool:
	print(("ok    " if ok else "FALHA ") + what)
	bad += int(not ok)
	return ok


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var Mode: GDScript = load("res://scripts/systems/athlete_career.gd")
	var Cs: GDScript = load("res://scripts/systems/athlete_contender.gd")
	var Promo: GDScript = load("res://scripts/systems/athlete_promo.gd")
	var seed_v := 3
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--semente="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--mundo="):
			path = a.get_slice("=", 1)
	var w: GameWorld = null
	if path != "" and FileAccess.file_exists(path):
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
	else:
		RealWorld.pending = true
		w = Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
		Rankings.rebuild(w)
		# A temporada começa em agosto: o mundo corre até a semana em que os convites saem.
		while ContenderSeries.noite(w.week + 5) != 2:
			Career.advance_week(w, true)
		if path != "":
			FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(w.to_dict()))
	w.teams.erase(w.user_team_id)
	w.user_team_id = -1
	w.role = "atleta"
	var f: Fighter = null
	for c: Fighter in w.fighters.values():
		if c.bout_id < 0 and c.injury.is_empty() and not c.retired and c.team_id >= 0 and not w.is_user_fighter(c) and ContenderSeries.quer(w, c) and Mode.eligible(c):
			if f == null or ContenderSeries.nota(w, c) > ContenderSeries.nota(w, f):
				f = c
	if not check(f != null and Mode.begin(w, f), "Carreira de atleta com %s, %s" % [f.display_name() if f != null else "-", f.record_text() if f != null else ""]):
		quit(1)
		return
	w.offers.clear()
	var o := ContenderSeries.convite(w, f)
	if not check(not o.is_empty(), "Convite: %s" % ContenderSeries.why(w, f)):
		quit(1)
		return
	w.offers.append(o)
	check(Negotiation.block_reason(w, o, "bolsa15") != "", "Bolsa fechada")
	check(Mode.book(w, o) == "", "Luta assinada para a semana %d, hoje %d" % [int(o.week), w.week])
	while w.week < int(o.week) and f.bout_id >= 0:
		Career.advance_week(w, true)
	var b := Camp.bout_of(w, f)
	if not check(b != null and b.week == w.week, "Semana da luta"):
		quit(1)
		return
	print("  agenda ", Promo.agenda(w, f).map(func(a: Dictionary) -> String: return "%s %s" % [a.when, a.name]))
	Career.weigh_in(w, b)
	Career.simulate(w, b)
	var ev: FightEvent = Cs.pending(w, f)
	if not check(ev != null, "Resposta por ouvir"):
		quit(1)
		return
	var note := ContenderSeries.nota_de(b, f.id)
	print("  ", b.result.method, " venceu ", Cs.won(b, f), " nota ", note)
	for k: String in ["tv", "tecnico", "casa", "toalha"]:
		print("  ", k, ": ", Cs.spend(w, f, b, b, k, null).t)
	print("  reações ", Cs.reactions(w, f, b).map(func(r: Dictionary) -> String: return r.t))
	Cs.react(w, f, b, String(Cs.reactions(w, f, b)[0].k))
	var copy := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	check(Cs.pending(copy, Mode.selected(copy)) != null, "A resposta pendente sobrevive ao save")
	if bool(note.ok):
		var at: Dictionary = Cs.accept(w, f, ev)
		check(Promotions.on_roster(w, f), "No elenco, estreia %s" % [at])
		var left := maxi(4, int(at.get("week", w.week)) - w.week + 2)
		for i in left:
			for x: Dictionary in Mode.offers(w, f):
				if f.bout_id < 0:
					print("  proposta para a semana ", x.week, " na semana ", w.week, " em ", w.event(int(x.event)).city)
					Mode.book(w, x)
			Career.advance_week(w, true)
		var h: Dictionary = f.history.back()
		print("  última luta: semana ", h.get("week"), " evento ", h.get("event", ""), " resultado ", h.get("res", ""))
	else:
		Career.advance_week(w, true)
		Career.advance_week(w, true)
		check(Cs.pending(w, f) == null, "Noite encerrada sem contrato")
	print("RESULTADO ", "ok" if bad == 0 else "FALHOU")
	quit(1 if bad > 0 else 0)
