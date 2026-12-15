extends SceneTree
## godot --headless --path . --script res://tools/ufc_card_probe.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", what)


func _initialize() -> void:
	if RealWorld.has_user_file():
		print("ufc_card_probe precisa do elenco padrão.")
		quit(1)
		return
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Career.new_career("Equipe", "EQ", "BRA", "Recife", Color.RED, Color.WHITE, 500000., 2027)
	var events := Org.upcoming_events(w)
	check(Calendar.ufc_calendar(w) and events.size() >= 8, "agenda de abertura")
	for i in 8:
		var ev: FightEvent = events[i]
		var lst := Card.bouts(w, ev)
		var headline := lst.filter(func(b: Bout) -> bool: return b.main_event)
		var titles := lst.filter(func(b: Bout) -> bool: return b.title or b.interim)
		print(GameWorld.fight_date_text(ev.week), " • ", ev.name, " • ", ev.city, " • ", lst.size(), " lutas, ", titles.size(), " títulos")
		check(ev.week == i + 1 and ev.ppv == (i in [2, 5]), "datas e série")
		check((not ev.ppv) == ev.name.contains("Fight Night"), "nome da noite")
		check(not lst.is_empty() and headline.size() == 1 and headline[0] == lst.back() and headline[0].rounds == 5, "principal única em " + ev.name)
		check(titles.size() <= (2 if ev.ppv else 1), "quantidade de títulos")
		for b: Bout in titles:
			check(b.rounds == 5 and Card.slot(w, ev, b) in ["principal", "co"], "título de cinco rounds no topo")
	var first: FightEvent = events[2]
	var second: FightEvent = events[5]
	check(events[0].name == "UFC Fight Night 296" and events[7].name == "UFC Fight Night 301", "série Fight Night")
	check(first.name == "UFC 336" and first.city == "Toronto" and second.name == "UFC 337" and second.city == "Orlando", "numeração")
	check(Promotions.venue(w, first) == "Scotiabank Arena" and Promotions.venue(w, second) == "Kia Center", "sedes")
	check(Broadcast.block_hour(first, "early", w) == 18 and Broadcast.block_hour(first, "prelim", w) == 20 and Broadcast.time_zone(w, first) == "Brasília", "grade do 336")
	var seed_before := w.rng.state
	var groups := Card.air_blocks(w, first)
	check(groups.main.size() == 5 and groups.prelim.size() == 4 and groups.early.size() == first.bouts.size() - 9, "blocos do 336")
	check(Card.air_blocks(w, second).early.is_empty() and Card.air_blocks(w, events[0]).early.is_empty(), "sem iniciais se a grade tem dois blocos")
	for b: Bout in groups.early:
		check(Card.slot(w, first, b) == "prelim", "preserva cálculo de fama")
	check(seed_before == w.rng.state, "interface sem sorteio")
	var back := GameWorld.from_dict(w.to_dict())
	check(Calendar.ufc_calendar(back) and back.event(first.id).name == first.name and back.event(first.id).ppv, "save da agenda")
	_check_card(back, back.event(first.id))
	_check_season(w)
	_check_dates()
	RealWorld.pending = true
	var org := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	var top := Org.upcoming_events(org)
	check(org.plays_ufc() and top[2].ppv and top[2].name == "UFC 336" and not top[3].ppv, "presidência preserva os numerados")
	RealWorld.pending = true
	var other := Org.new_career("Teste", "TST", "BRA", Color.RED, Color.BLACK, 50000000., 2027)
	check(not Calendar.ufc_calendar(other) and Org.upcoming_events(other)[0].week == 0, "calendário da liga própria")
	print("ufc_card_probe • ", failures, " falhas")
	quit(1 if failures > 0 else 0)


func _check_card(w: GameWorld, ev: FightEvent) -> void:
	var lst := Card.bouts(w, ev)
	var a: Bout = lst[-1]
	var b: Bout = lst[-2]
	var c: Bout = lst[-3]
	a.title = true
	b.title = false
	b.interim = true
	c.main_event = true
	c.rounds = 5
	Card.sort(w, ev)
	check(a.rounds == 5 and b.rounds == 5 and a.main_event != b.main_event and c.rounds == 3, "dois títulos, uma principal")
	check(Card.set_main(w, ev, b).is_empty() and b.main_event and not a.main_event, "presidente escolhe a disputa principal")
	check(Card.move(w, ev, b, -1).is_empty() and a.main_event and not b.main_event and b.rounds == 5, "inversão dos títulos")
	check(not Card.move(w, ev, b, -1).is_empty() and not Card.set_main(w, ev, c).is_empty(), "reserva do topo")
	Career.cancel_bout(w, a, "teste")
	check(not ev.bouts.has(a.id) and b.main_event and b.rounds == 5, "cancelamento promove a co-principal")
	ev.manual = false
	Career.cancel_bout(w, b, "teste")
	var promoted: Bout = Card.bouts(w, ev).back()
	check(promoted.main_event and promoted.rounds == 5, "cancelamento da última disputa promove luta sem título")


func _check_season(w: GameWorld) -> void:
	for i in range(1, 42):
		w.week = i
		Calendar.ensure_events(w)
	var numbered := []
	var count := 0
	for e: FightEvent in w.events.values():
		if e.tier != 2 or e.week > 51:
			continue
		count += 1
		if e.week == 11:
			check(e.city == "Nagoya" and Broadcast.block_hour(e, "main", w) == 23, "horário no Japão")
		check(not Vida.holiday(e.week), "recesso")
		if e.ppv:
			numbered.append(e.name)
	check(count >= 40 and count <= 44 and numbered.size() == 13, "frequência anual")
	for i in numbered.size():
		check(numbered[i] == "UFC %d" % (336 + i), "sequência dos numerados")
	print("2027 • ", count, " eventos, ", numbered.size(), " numerados")


func _check_dates() -> void:
	var w := GameWorld.new()
	var a := Fighter.new()
	var b := Fighter.new()
	var fn := Calendar._new_event(w, 4, 2, "Fight Night", "Sydney", "AUS", 12)
	var ppv := Calendar._new_event(w, 6, 2, "UFC 337", "Orlando", "USA", 13)
	ppv.ppv = true
	var dates := [fn, ppv]
	check(not Calendar.ufc_calendar(w) and Matchmaker._title_date(w, dates, a, b) == fn, "save anterior preserva a regra de datas")
	w.event_counters["_ufc_full"] = 1
	check(Matchmaker.ufc_pair(2, 7) and Matchmaker.ufc_pair(14, 17), "pares próximos")
	check(not Matchmaker.ufc_pair(1, 14) and not Matchmaker.ufc_pair(29, 15), "protege o topo de diferenças excessivas")
	check(Matchmaker._title_date(w, dates, a, b) == ppv, "prioridade de numerado")
	var belt := Bout.new()
	belt.id = w.new_id()
	belt.title = true
	w.bouts[belt.id] = belt
	ppv.bouts.append(belt.id)
	check(Matchmaker._title_date(w, dates, a, b) == ppv, "segunda disputa")
	ppv.closed = true
	check(Matchmaker._title_date(w, dates, a, b) == fn, "Fight Night disponível para o cinturão vago")
	var champ := Fighter.new()
	champ.id = w.new_id()
	champ.last_fight_week = -12
	w.fighters[champ.id] = champ
	w.champions[a.division] = champ.id
	check(Matchmaker._title_date(w, dates, a, b) == null, "defesa regular aguarda novo numerado")
	champ.last_fight_week = -63
	check(Matchmaker._title_date(w, dates, a, b) == fn, "não paralisa a divisão por um ano")
	a.rest_until = 5
	check(Matchmaker._title_date(w, dates, a, b) == null, "respeita descanso")
	ppv.closed = false
	b.bout_id = belt.id
	check(Matchmaker._title_date(w, dates, a, b) == null, "atleta comprometido")
