extends SceneTree
## Teste rápido da liga rival (Rival): nascimento na virada do ano do presidente, contratações de
## fora, as três respostas à oferta (cobrir, deixar, prazo vencido), o campeão que sai e deixa o
## cinturão vago, as noites dela, a volta pelo save, o fechamento e a rival seguinte.
## godot --headless --path . --script res://tools/rival_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var e := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	Rival.year_end(e, e.year())
	_ok(e.rival.is_empty(), "empresário não tem liga rival")
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	for i in 2:
		Career.advance_week(w, true)
	_ok(not Rival.alive(w) and is_equal_approx(Rival.market_k(w), 1.0), "sem rival no começo")
	Rival.year_end(w, w.year())
	_ok(Rival.alive(w) and Rival.name(w) == "Liga Coliseu", "nasce na virada do ano: %s" % Rival.name(w))
	_ok(Rival.market_k(w) < 1.0 and Rival.market_k(w) > 0.95, "já come um pouco do mercado (%.3f)" % Rival.market_k(w))
	# Contratações de fora.
	for i in 3:
		Rival._sign_outsiders(w)
	var ros := Rival.roster(w)
	_ok(ros.size() >= 6, "contrata quem está na porta da liga (%d)" % ros.size())
	_ok(ros.all(func(f: Fighter) -> bool: return w.rank_of(f) < 0 and not Org.eligible(w, f)), "quem assinou sai do ranking e da liga")
	# Oferta a uma estrela: cobrir.
	Rival._raid(w)
	var f1 := Rival.raid_fighter(w)
	_ok(f1 != null and Org.eligible(w, f1), "oferta a uma estrela da liga")
	Inbox.scan(w)
	var found := false
	for it: Dictionary in w.inbox:
		if String(it["key"]).begins_with("rival:%d:" % f1.id) and bool(it["pend"]) and String(it["act"]) == "rival":
			found = true
	_ok(found, "oferta vira pendência na caixa")
	var bal := w.user_team().balance
	var bonus := float(Rival.raid(w)["bonus"])
	var k0 := float(f1.promo.get("k", 1.0))
	var r1 := Rival.answer(w, "cobrir")
	_ok(bool(r1["stay"]) and is_equal_approx(w.user_team().balance, bal - bonus), "cobrir: fica e as luvas saem do caixa")
	_ok(float(f1.promo["k"]) > k0 and Org.eligible(w, f1) and int(w.rival["kept"]) == 1, "cobrir: bolsa maior e segue na liga")
	# O campeão sai: deixar ir.
	var div := ""
	var champ: Fighter = null
	for d: String in w.champions:
		champ = w.fighter(int(w.champions[d]))
		if champ != null and champ.bout_id < 0:
			div = d
			break
	w.rival["raid"] = {"f": champ.id, "bonus": 500000.0, "until": w.week + 2, "w0": w.week}
	var cash0 := float(w.rival["cash"])
	var r2 := Rival.answer(w, "deixar")
	_ok(not bool(r2["stay"]) and Rival.signed(champ), "deixar: o campeão assina com a rival")
	_ok(int(w.champions.get(div, -1)) == -1 and w.rank_of(champ) < 0, "o cinturão fica vago e ele sai do ranking")
	_ok(is_equal_approx(float(w.rival["cash"]), cash0 - 500000.0) and int(w.rival["taken"]) == 1, "a rival paga as luvas")
	var last: Dictionary = (w.title_history.get(div, []) as Array).back()
	_ok(String(last.get("fim", "")).contains(Rival.name(w)), "a linhagem guarda por que ficou vago")
	# Prazo vencido sem resposta: vai.
	var f3: Fighter = null
	for f: Fighter in w.fighters.values():
		if Org.eligible(w, f) and not Rival.signed(f) and f.bout_id < 0 and w.rank_of(f) > 0 and w.rank_of(f) <= 5:
			f3 = f
			break
	w.rival["raid"] = {"f": f3.id, "bonus": 300000.0, "until": w.week - 1, "w0": w.week - 3}
	Rival.week(w)
	_ok(Rival.signed(f3) and not w.rival.has("raid"), "sem resposta no prazo, ele vai")
	# Volta pelo save.
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok(Rival.alive(w2) and Rival.signed(w2.fighter(champ.id)) and Rival.roster(w2).size() == Rival.roster(w).size(), "rival volta pelo save")
	# Meio ano de mundo: as noites dela.
	var signed_at := w.week
	var gone := [champ.id, f3.id]
	# Registrar os contratos antes das lutas. Ao fechar a semana,
	# Rival.week libera quem se aposentou ou terminou o contrato.
	var signed_on_fight_week := {}
	for i in 26:
		var ids := {}
		for fighter: Fighter in Rival.roster(w):
			ids[fighter.id] = true
		signed_on_fight_week[w.week] = ids
		Career.advance_week(w, true)
	var nights := 0
	var only_hers := true
	var org_clean := true
	for ev: FightEvent in w.events.values():
		if ev.week < signed_at:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null:
				continue
			if ev.kind == "rival":
				var eligible: bool
				if ev.week < w.week:
					var roster: Dictionary = signed_on_fight_week[ev.week]
					eligible = roster.has(b.a) and roster.has(b.b)
				else:
					eligible = Rival.signed(w.fighter(b.a)) and Rival.signed(w.fighter(b.b))
				if not eligible:
					print("Contrato ausente na semana %d, luta %d" % [ev.week, bid])
					only_hers = false
			if ev.tier == 2 and (gone.has(b.a) or gone.has(b.b)):
				org_clean = false
		if ev.kind == "rival" and ev.report.has("rival") and not ev.bouts.is_empty():
			nights += 1
	_ok(nights >= 4, "noites da rival com lutas (%d em 26 semanas)" % nights)
	_ok(only_hers, "nas noites dela só luta quem tem contrato com ela")
	_ok(org_clean, "quem foi não luta na liga do jogador")
	print("  rival: prestígio %.1f, caixa %s, elenco %d, mercado %.3f" % [Rival.pres(w), Fmt.money(float(w.rival["cash"])), Rival.roster(w).size(), Rival.market_k(w)])
	# Um campeão pode se aposentar durante essas 26 semanas. Conferir o
	# elenco da data de fechamento e os dois primeiros contratados.
	var active := Rival.roster(w)
	_ok(not active.is_empty() and active.all(func(f: Fighter) -> bool: return f.is_pro() and w.rank_of(f) < 0), "profissionais da rival seguem fora do ranking")
	w.rival["cash"] = -1.0
	Rival.week(w)
	_ok(not Rival.alive(w) and Rival.roster(w).is_empty() and is_equal_approx(Rival.market_k(w), 1.0), "sem dinheiro, fecha e todos voltam")
	Rankings.rebuild(w)
	_ok(active.all(func(f: Fighter) -> bool: return not Rival.signed(f) and w.rank_of(f) > 0), "todos os profissionais liberados voltam ao ranking")
	for star: Fighter in [champ, f3]:
		var rank := w.rank_of(star)
		_ok(not Rival.signed(star) and (rank < 0 if star.retired else rank >= 0), "ranking respeita a carreira de %s após o fechamento" % star.display_name())
	# Dois anos depois, outra.
	Rival.year_end(w, w.year())
	_ok(not Rival.alive(w), "logo depois de fechar não nasce outra")
	w.rival["closed"] = w.week - Rival.REBIRTH
	Rival.year_end(w, w.year())
	_ok(Rival.alive(w) and Rival.name(w) == "Arena Suprema", "dois anos depois, outra: %s" % Rival.name(w))
	print("FALHAS %d" % fails)
	quit(1 if fails > 0 else 0)
