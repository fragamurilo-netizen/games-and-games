extends SceneTree
## Teste rápido da troca de papel (RoleSwap): quem recebe o convite, recusar, aceitar (a academia
## passa para a CPU com o elenco e o caixa, a organização nasce com o nome e a numeração do UFC, as
## metas e o termômetro viram de presidente, os formados ficam seguidos), a volta pelo save e meio
## ano de presidência depois da posse.
## godot --headless --path . --script res://tools/swap_test.gd [-- --semanas=104 --detalhe]

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	# Três lutadores na academia e um ex-atleta da casa.
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro())
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var roster: Array = free.slice(0, 3)
	for f: Fighter in free.slice(0, 4):
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 4}
		Alumni.joined(w, f)
	var ex: Fighter = free[3]
	Alumni.left(w, ex, "saiu")
	ex.team_id = -1
	for i in 10:
		Career.advance_week(w, true)
	# Quem pode receber o convite.
	_ok(not RoleSwap.eligible(w), "carreira nova não recebe o convite")
	_ok(RoleSwap.steps(w).size() == 3 and not RoleSwap.missing(w).is_empty(), "três passos, ainda faltando")
	w.life["years"] = 4.0
	w.life["belts"] = 1.0
	w.user_team().reputation = 80.0
	_ok(RoleSwap.eligible(w), "quatro temporadas, reputação 80 e um cinturão: pode")
	w.scenario = {"id": "teste", "state": ""}
	_ok(not RoleSwap.eligible(w), "cenário em andamento não recebe")
	w.scenario = {}
	# Convite na virada do ano.
	var y := w.year()
	RoleSwap.year_end(w, y)
	_ok(RoleSwap.open(w), "convite na mesa depois da virada")
	_ok(RoleSwap.deadline(w) == w.week + RoleSwap.WINDOW, "oito semanas para responder")
	w.gala = {}
	Inbox.scan(w)
	var found := false
	for it: Dictionary in w.inbox:
		if String(it["key"]) == "troca:%d" % y and String(it["act"]) == "swap":
			found = true
	_ok(found, "convite na caixa de entrada")
	# Recusar.
	RoleSwap.decline(w)
	_ok(not RoleSwap.open(w) and int(w.swap.get("no", 0)) == 1, "recusou: convite fechado")
	RoleSwap.year_end(w, y)
	_ok(not RoleSwap.open(w), "no mesmo ano não volta")
	RoleSwap.year_end(w, y + 1)
	_ok(RoleSwap.open(w), "no ano seguinte volta")
	# Aceitar.
	var old := w.user_team()
	var bal0 := old.balance
	var ppv0 := int(w.event_counters.get("UFC_PPV", 0))
	var top0: Array = w.events.values().filter(func(e: FightEvent) -> bool: return e.tier == 2).map(func(e: FightEvent) -> int: return e.id)
	var past0: int = (w.goals.get("past", []) as Array).size()
	CareerPlan.start(w, roster[0], CareerPlan.options(w, roster[0])[0])
	var org := RoleSwap.accept(w)
	_ok(w.is_president() and w.user_team() == org and org.kind == "organizacao", "virou presidente da organização")
	_ok(org.short == Promotions.top_short() and w.league_short() == Promotions.top_short(), "a organização é o %s" % Promotions.top_short())
	_ok(not old.is_user and is_equal_approx(old.balance, bal0), "a academia vira da CPU com o caixa")
	_ok(roster.all(func(f: Fighter) -> bool: return f.team_id == old.id), "o elenco fica na academia")
	# Quem se aposentou nas dez semanas do teste sai da conta: `RoleSwap.formed` só segue quem está
	# na ativa, e o teste pega os livres de maior nível sem olhar a idade (um de 36 anos parou).
	_ok(roster.all(func(f: Fighter) -> bool: return f.retired or w.followed.has(f.id)) and (ex.retired or w.followed.has(ex.id)), "os formados (e o ex-atleta) ficam seguidos")
	_ok((roster[0] as Fighter).plan.is_empty() and w.offers.is_empty(), "planos e propostas da academia saem")
	_ok(not w.support.is_empty() and is_equal_approx(float(w.support["v"]), 50.0), "termômetro dos sócios")
	_ok(Season.items(w).size() == 3 and (w.goals.get("past", []) as Array).size() == past0, "metas de presidente e os anos de antes")
	_ok(not w.tv.is_empty(), "contrato de TV")
	_ok(RoleSwap.old_team(w) == old, "a academia de origem fica guardada")
	_ok(Calendar.num_at(w, "ppv", "", w.week) == Calendar.num_at(w, "ufc_ppv", "", w.week), "a numeração das noites é a do UFC")
	_ok(not RoleSwap.eligible(w) and not RoleSwap.open(w), "presidente não recebe convite")
	# Volta pelo save.
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok(w2.is_president() and w2.swap.has("from") and w2.user_team().short == org.short, "troca volta pelo save")
	# Meio ano de presidente (ou mais, com --semanas).
	var weeks := 26
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	var t0 := Time.get_ticks_msec()
	for i in weeks:
		Career.advance_week(w, true)
	print("  %d semanas de presidente em %d ms; reputação %.1f, confiança %d" % [weeks, Time.get_ticks_msec() - t0, org.reputation, int(Season.value_of(w))])
	var names := {}
	var dup := 0
	var ppv_ok := true
	var closed := 0
	for e: FightEvent in w.events.values():
		if e.tier != 2:
			continue
		if names.has(e.name):
			dup += 1
		names[e.name] = true
		if top0.has(e.id):
			continue
		if not e.name.begins_with(org.short + " "):
			ppv_ok = false
		var parts := e.name.split(" ")
		if parts.size() == 2 and int(parts[1]) <= ppv0:
			ppv_ok = false
		if e.closed and not Org.event_bouts(w, e).is_empty():
			closed += 1
		if OS.get_cmdline_user_args().has("--detalhe"):
			print("  %s semana %d fechada %s lutas %d/%d" % [e.name, e.week - w.week, e.closed, Org.event_bouts(w, e).size(), e.slots])
	_ok(dup == 0, "nenhuma noite repetida (%d)" % dup)
	_ok(ppv_ok, "noites novas seguem o nome e a numeração (depois do %s %d)" % [org.short, ppv0])
	_ok(closed >= 5, "noites novas da organização com lutas (%d em %d semanas, de duas em duas)" % [closed, weeks])
	_ok(not is_equal_approx(org.balance, RoleSwap.FUNDS), "o caixa da organização andou (%s)" % Fmt.money(org.balance))
	_ok(w.fighters.values().any(func(f: Fighter) -> bool: return f.team_id == old.id and not f.retired), "a academia segue com lutadores")
	print("FALHAS %d" % fails)
	quit(1 if fails > 0 else 0)
