extends SceneTree
## Teste rápido do reality do presidente (Reality): abre em fevereiro com até três duplas, a
## escolha vira pendência, a casa monta a chave e os times, os episódios saem toda semana com
## lutas de verdade, ninguém da casa luta fora dela, a final e a luta dos técnicos vão para uma
## noite da liga, o campeão ganha lugar no ranking, a volta pelo save e a temporada seguinte.
## godot --headless --path . --script res://tools/reality_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var e := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	while e.month() < Reality.MONTH:
		e.week += 1
	Reality.week(e)
	_ok(e.reality.is_empty(), "empresário não tem reality")
	var w: GameWorld
	var guard := 0
	# Num mundo ou outro nenhuma categoria tem dois técnicos livres em fevereiro e a temporada não sai: é regra do modo.
	# A prova segue o primeiro mundo em que ela abre, e para aqui se nenhum abrir.
	for seed_v: int in [2027, 1, 3, 5]:
		w = Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], seed_v)
		w.delegate_cards = true
		guard = 0
		while Reality.state(w) == "" and guard < 9:
			Career.advance_week(w, true)
			guard += 1
		if Reality.state(w) != "":
			print("mundo %d" % seed_v)
			break
	if Reality.state(w) == "":
		_ok(false, "abre em fevereiro em algum dos mundos")
		quit(1)
		return
	_ok(Reality.state(w) == "escolha" and w.month() == Reality.MONTH, "abre em fevereiro (semana %d, mês %d)" % [w.week, w.month()])
	var s := Reality.season(w)
	var opts: Array = s.get("opts", [])
	_ok(opts.size() >= 1 and opts.size() <= 3, "duplas na mesa: %d" % opts.size())
	var same := true
	for o: Array in opts:
		var a := w.fighter(int(o[0]))
		var b := w.fighter(int(o[1]))
		if a == null or b == null or a.division != String(o[2]) or b.division != String(o[2]) or a.id == b.id:
			same = false
	_ok(same, "cada dupla é da mesma categoria")
	var found := false
	for it: Dictionary in w.inbox:
		if String(it["key"]).begins_with("reality:") and bool(it["pend"]) and String(it["act"]) == "reality":
			found = true
	_ok(found, "a escolha vira pendência na caixa")
	# Escolha.
	var bal := w.user_team().balance
	# Um técnico anunciado pode se aposentar ou se machucar na mesma semana: parte da primeira dupla
	# que ainda pode assumir, como a tela.
	var free := Reality.available_options(w)
	if free.is_empty() or opts.find(free[0]) < 0:
		# Neste mundo nenhuma dupla anunciada segue livre: um técnico lutou na mesma semana e entrou em
		# descanso (ou se machucou). No jogo a tela avisa e a liga espera outro técnico. A prova devolve
		# a primeira dupla anunciada para conferir a escolha.
		for i in 2:
			var back := w.fighter(int(opts[0][i]))
			back.rest_until = w.week
			back.injury = {}
			back.suspension = 0
		free = Reality.available_options(w)
	var o0: Array = free[0]
	var pick := opts.find(o0)
	_ok(pick >= 0, "ainda há dupla anunciada livre")
	var coach := w.fighter(int(o0[0]))
	coach.bout_id = 1234567
	Reality.choose(w, pick)
	_ok(Reality.state(w) == "escolha" and is_equal_approx(w.user_team().balance, bal), "dupla ocupada não abre a casa nem cobra produção")
	var remaining := Reality.available_options(w)
	_ok(not remaining.has(o0) and s.opts[pick] == o0, "consultar a lista retira a dupla ocupada sem alterar a proposta original")
	if free.size() > 1:
		_ok(remaining[0] == free[1], "a próxima dupla livre mantém a prioridade")
	coach.bout_id = -1
	var heat0 := Rivalry.heat(w, w.fighter(int(o0[0])), w.fighter(int(o0[1])))
	Reality.choose(w, pick)
	s = Reality.season(w)
	_ok(Reality.state(w) == "casa", "a casa abriu")
	var house: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.promo.has("rs"))
	_ok(house.size() == 16 or house.size() == 8, "prospectos na casa: %d" % house.size())
	_ok(house.all(func(f: Fighter) -> bool: return f.division == String(s["div"]) and not Org.eligible(w, f) and w.age_of(f) <= Reality.MAX_AGE), "todos de fora da liga, da categoria, até %d anos" % Reality.MAX_AGE)
	var teams: Dictionary = s["team"]
	var t0 := teams.values().filter(func(x: int) -> bool: return x == 0).size()
	_ok(t0 * 2 == house.size(), "times do mesmo tamanho (%d e %d)" % [t0, house.size() - t0])
	_ok((s["pairs"] as Array).all(func(p: Array) -> bool: return int(teams[str(p[0])]) != int(teams[str(p[1])])), "primeira rodada sempre um de cada time")
	var ca := w.fighter(int(s["c"][0]))
	var cb := w.fighter(int(s["c"][1]))
	_ok(ca.promo.has("rc") and cb.promo.has("rc"), "os técnicos ficam presos ao reality")
	_ok(Rivalry.heat(w, ca, cb) > heat0, "a rivalidade dos técnicos esquenta (%.0f → %.0f)" % [heat0, Rivalry.heat(w, ca, cb)])
	_ok(w.user_team().balance < bal - Reality.PROD_COST + Reality.EPISODE_FEE + 1.0, "a produção sai do caixa")
	var ev1 := Reality.next_episode(w)
	_ok(ev1 != null and ev1.week == w.week + 1 and ev1.bouts.size() == Reality.FIGHTS_PER_EP, "primeiro episódio na semana que vem com %d lutas" % Reality.FIGHTS_PER_EP)
	var any_ev := Org.upcoming_events(w)[1] as FightEvent
	any_ev.slots += 2
	_ok(Org.book_reason(w, any_ev, ca, cb).contains("reality"), "o técnico não pode ser marcado na liga")
	var start := w.week
	# Volta pelo save no meio da temporada.
	Career.advance_week(w, true)
	Career.advance_week(w, true)
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok(Reality.state(w2) == "casa" and int(Reality.season(w2)["ep"]) == int(Reality.season(w)["ep"]) and Reality.alive(w2).size() == Reality.alive(w).size(), "a temporada volta pelo save")
	# Até a final.
	guard = 0
	var clean := true
	while Reality.state(w) == "casa" and guard < 30:
		Career.advance_week(w, true)
		guard += 1
		# Quem está na casa só tem luta marcada nos episódios (ou na final).
		for f: Fighter in w.fighters.values():
			if not Reality.busy(f) or f.bout_id < 0:
				continue
			var fb0 := w.bout(f.bout_id)
			var ev0 := w.event(fb0.event_id) if fb0 != null else null
			if ev0 != null and ev0.kind != "reality" and fb0.id != int(Reality.season(w).get("fb", -1)) and fb0.id != int(Reality.season(w).get("cb", -1)):
				clean = false
				print("  fora da casa: %s em %s" % [f.display_name(), ev0.name])
	s = Reality.season(w)
	_ok(Reality.state(w) == "final", "chave fechada em %d semanas, %d episódios" % [w.week - start, int(s["ep"])])
	var fin := w.event(int(s.get("fin", -1)))
	var fb := w.bout(int(s.get("fb", -1)))
	_ok(fin != null and fin.tier == 2 and fb != null and fb.event_id == fin.id, "a final vai para uma noite da liga: %s" % (fin.name if fin != null else "-"))
	var cbout := w.bout(int(s.get("cb", -1)))
	print("  técnicos na mesma noite: %s" % ("sim" if cbout != null and cbout.event_id == fin.id else "não"))
	_ok(w.fighters.values().filter(func(f: Fighter) -> bool: return f.promo.has("rs")).size() == 2, "só os dois finalistas seguem na casa")
	var ep_bouts := 0
	var ep_done := 0
	for ev: FightEvent in w.events.values():
		if ev.kind != "reality":
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null:
				ep_bouts += 1
				ep_done += 1 if b.status == "feita" else 0
	_ok(clean, "quem está na casa só luta nos episódios e na final")
	_ok(ep_bouts >= house.size() - 4 and ep_bouts <= house.size() - 2, "lutas nos episódios: %d de %d (luta que cai não volta ao card)" % [ep_done, house.size() - 2])
	# A final.
	guard = 0
	# Finalista machucado: a liga volta ao estado "casa" e remarca a final em vez de dar o título sem luta.
	while Reality.state(w) in ["final", "casa"] and guard < 24:
		Career.advance_week(w, true)
		guard += 1
	s = Reality.season(w)
	_ok(Reality.state(w) == "fim", "a temporada fechou")
	var champ := w.fighter(int(s.get("win", -1)))
	_ok(champ != null and int(champ.promo.get("rsw", 0)) == 1, "o campeão leva a marca: %s" % (champ.display_name() if champ != null else "-"))
	_ok(champ != null and Org.eligible(w, champ), "o campeão ganha lugar na liga (#%d)" % (w.rank_of(champ) if champ != null else -1))
	_ok(w.fighters.values().all(func(f: Fighter) -> bool: return not Reality.busy(f)), "ninguém fica preso ao reality")
	_ok((w.reality.get("past", []) as Array).size() == 1, "a temporada entra na história")
	# O resto do ano: não reabre.
	var y := w.year()
	while w.year() == y:
		Career.advance_week(w, true)
	_ok(int(w.reality.get("n", 0)) == 1, "uma temporada por ano")
	guard = 0
	while Reality.state(w) != "escolha" and guard < 12:
		Career.advance_week(w, true)
		guard += 1
	_ok(Reality.state(w) == "escolha" and int(Reality.season(w)["n"]) == 2, "a segunda temporada abre no fevereiro seguinte")
	# Sem escolha, vai a primeira dupla ainda disponível.
	guard = 0
	while Reality.state(w) == "escolha" and guard < 6:
		Career.advance_week(w, true)
		guard += 1
	_ok(Reality.state(w) == "casa", "sem escolha no prazo, uma dupla disponível assume")
	var second := Reality.season(w)
	_ok(second.get("team", {}).size() in [8, 16] and second.get("c", []).size() == 2, "a segunda edição tem técnicos e chave completa")
	print("FALHAS %d" % fails)
	quit(1 if fails > 0 else 0)
