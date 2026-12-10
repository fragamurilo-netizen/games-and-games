extends SceneTree
## Sonda do mundo de fora (1.56.0): as ligas rivais (elenco, campeões, temporada da VFL), o dinheiro
## (mais bem pagos, quebrados e ricos, pay-per-view), as redes (seguidores, feed, polêmicas) e as
## notícias novas por tipo. Também conta quem trocou de academia e as idades de aposentadoria.
## godot --headless --path . --script res://tools/mundo_probe.gd -- [--weeks=104] [--seed=2027] [--role=presidente] [--feed=12]


func _initialize() -> void:
	var weeks := 104
	var sd := 2027
	var role := "empresario"
	var nfeed := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			sd = int(a.substr(7))
		elif a.begins_with("--role="):
			role = a.substr(7)
		elif a.begins_with("--feed="):
			nfeed = int(a.substr(7))
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("Liga Teste", "LT", "BRA", Color("#B3262E"), Color("#101216"), 5000000.0, sd, "São Paulo")
	else:
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, sd)
		var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and f.is_pro())
		free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
		for i in mini(4, free.size()):
			Signing.offer(w, free[i], 0.2, 5, 0.0)
	var kinds := {}
	var seen_news := 0
	var retire_ages: Array = []
	var moves := 0
	var t0 := Time.get_ticks_msec()
	for i in weeks:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		var before_ret := {}
		for f: Fighter in w.fighters.values():
			if not f.retired:
				before_ret[f.id] = f.team_id
		Career.advance_week(w, true)
		for fid: int in before_ret:
			var f: Fighter = w.fighters.get(fid)
			if f == null:
				continue
			if f.retired and f.is_pro():
				retire_ages.append(w.age_of(f))
			elif int(before_ret[fid]) >= 0 and f.team_id >= 0 and f.team_id != int(before_ret[fid]):
				moves += 1
		for n in range(seen_news, w.news.size()):
			pass
		for n: Dictionary in w.news:
			if int(n.get("week", -1)) == w.week - 1 or int(n.get("week", -1)) == w.week:
				pass
		# Conta as notícias novas por tipo (a lista guarda só as 300 últimas).
		for n2: Dictionary in w.news.slice(maxi(0, w.news.size() - 80)):
			var key := "%d|%s|%s" % [int(n2["week"]), String(n2["kind"]), String(n2["text"]).substr(0, 40)]
			if not kinds.has(key):
				kinds[key] = String(n2["kind"])
	print("%d semanas em %d ms (%s)" % [weeks, Time.get_ticks_msec() - t0, role])
	var by_kind := {}
	for k: String in kinds:
		by_kind[kinds[k]] = int(by_kind.get(kinds[k], 0)) + 1
	print("notícias por tipo: ", by_kind)
	# Ligas rivais.
	for o: String in Leagues.KINDS:
		var st := Leagues.state(w, o)
		var ros := Leagues.roster(w, o)
		var ex_ufc := ros.filter(func(f: Fighter) -> bool: return f.promo.has("ex")).size()
		var mine := ros.filter(func(f: Fighter) -> bool: return w.is_user_fighter(f)).size()
		var lv := 0.0
		for f: Fighter in ros:
			lv += f.level()
		print("\n== %s: elenco %d (ex-UFC %d, da equipe %d), nível médio %.1f" % [Leagues.name_of(o), ros.size(), ex_ufc, mine, lv / maxf(1.0, ros.size())])
		for div: String in (st.get("champ", {}) as Dictionary):
			var c := w.fighter(int(st["champ"][div]))
			if c != null:
				print("   %-5s %s %s nível %d, %d anos, ranking %s" % [div, c.display_name(), c.record_text(), c.level(), w.age_of(c), w.rank_text(c)])
		var evs := w.events.values().filter(func(e: FightEvent) -> bool: return e.kind == o and e.done)
		print("   noites feitas: %d" % evs.size())
		var h: Array = st.get("hist", [])
		for it: Dictionary in h.slice(maxi(0, h.size() - 4)):
			print("   hist: %s %s %s (%s)" % [GameWorld.week_short(int(it["wk"])), it["div"], it["n"], it["how"]])
	var s := Leagues.season(w)
	if not s.is_empty():
		print("\n== Temporada VFL %d" % int(s.get("y", 0)))
		for div: String in (s.get("b", {}) as Dictionary):
			var br: Dictionary = s["b"][div]
			var ch := w.fighter(int(br.get("ch", -1)))
			print("   %-5s quartas %d, semis %d, final %d, campeão %s" % [div, (br.get("qf", []) as Array).size(), (br.get("sf", []) as Array).size(), (br.get("f", []) as Array).size(), ch.display_name() if ch != null else "-"])
	# Dinheiro.
	print("\n== Mais bem pagos de %d" % (w.year() - 1))
	for it: Array in Fortuna.top_earners(w, w.year() - 1, 8):
		var f: Fighter = it[1]
		var fights_y := f.history.filter(func(h: Dictionary) -> bool: return int(GameWorld.date_of(int(h["week"]))["year"]) == w.year() - 1)
		print("   %-28s %-12s %s  %s  %d lutas no ano%s, fama %.0f, publi %s/sem" % [f.display_name(), Fmt.money(float(it[0])), w.rank_text(f), Leagues.short_of(Leagues.org_of(f)) if Leagues.signed(f) else ("UFC" if Promotions.on_roster(w, f) else ""),
			fights_y.size(), " (aposentado)" if f.retired else "", f.popularity, Fmt.money(Social.publi(f))])
	var broke := 0
	var rich := 0
	var pros := 0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		pros += 1
		if f.earn.has("c"):
			broke += 1 if Fortuna.broke(f) else 0
			rich += 1 if Fortuna.rich(f) else 0
	print("   quebrados %d, ricos %d, de %d profissionais" % [broke, rich, pros])
	# Redes.
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro())
	act.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Social.followers(a) > Social.followers(b))
	print("\n== Mais seguidos")
	for f: Fighter in act.slice(0, 8):
		print("   %-28s %-10s %s  fama %.0f  publi %s/sem" % [f.display_name(), Social.followers_text(f), Social.handle(f), f.popularity, Fmt.money(Social.publi(f))])
	var med: Fighter = act[act.size() / 2]
	print("   mediana: %s (%s)" % [Social.followers_text(med), med.display_name()])
	var fd := Social.feed(w)
	print("\n== Feed (%d posts guardados), os últimos %d" % [fd.size(), nfeed])
	for p: Dictionary in fd.slice(maxi(0, fd.size() - nfeed)):
		var f2 := w.fighter(int(p["f"]))
		print("   [%s] %s %s: %s (%d curtidas)" % [p["k"], f2.display_name() if f2 != null else "?", Social.handle(f2) if f2 != null else "", p["t"], int(p["lk"])])
	# Andamento.
	retire_ages.sort()
	if not retire_ages.is_empty():
		var sum := 0
		for a: int in retire_ages:
			sum += a
		print("\n== Aposentadorias: %d, idade média %.1f (p10 %d, p50 %d, p90 %d)" % [retire_ages.size(), float(sum) / retire_ages.size(), retire_ages[int(retire_ages.size() * 0.1)], retire_ages[retire_ages.size() / 2], retire_ages[int(retire_ages.size() * 0.9)]])
	print("== Trocas de academia: %d" % moves)
	quit()
