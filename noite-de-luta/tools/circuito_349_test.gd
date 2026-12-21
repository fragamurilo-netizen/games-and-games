extends SceneTree
## Teste de calendário, nomes dos cards e pontuação, sem exigir uma carreira completa.
var fails := 0


func _check(ok: bool, note: String) -> void:
	print(("ok  " if ok else "FALHA ") + note)
	if not ok:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _fighter(w: GameWorld, name: String) -> Fighter:
	var f := Fighter.new()
	f.id = w.new_id()
	f.last = name
	f.record.w = 8
	f.last_fight_week = w.week - 1
	w.fighters[f.id] = f
	return f


func _run() -> void:
	RealWorld.activate(true)
	AppSettings.real_ufc = true
	var w := GameWorld.new()
	w.event_counters["_real"] = 1
	w.week = 100
	var a := _fighter(w, "Mota")
	var b := _fighter(w, "Paz")
	var ev := Calendar._new_event(w, 102, 2, "UFC Fight Night 301", "Recife", "BRA", 5)
	var fight := Bout.new()
	fight.id = w.new_id()
	fight.a = a.id
	fight.b = b.id
	fight.event_id = ev.id
	fight.week = ev.week
	w.bouts[fight.id] = fight
	ev.bouts.append(fight.id)
	_check(RealOrgs.title_of(w, ev) == "UFC Fight Night · Recife", "sem principal definida, usa cidade")
	fight.main_event = true
	_check(RealOrgs.history_title(w, {"week":102,"event":ev.name,"bout":fight.id}) == "UFC Fight Night: Mota vs. Paz", "histórico de carreira anterior")
	_check(RealOrgs.crew(w, ev).contains("Joe Martinez") and not RealOrgs.crew(w, ev).contains("Rogan"), "equipe de Fight Night")
	ev.ppv = true
	ev.nation = "USA"
	_check("Bruce Buffer" in RealOrgs.crew(w, ev) and "Joe Rogan" in RealOrgs.crew(w, ev), "transmissão numerada nos EUA")
	ev.nation = "BRA"
	_check("Joe Rogan" not in RealOrgs.crew(w, ev), "transmissão no exterior")
	ev.ppv = false
	a.team_id = 11
	b.team_id = 11
	w.champions[a.division] = a.id
	w.rankings[a.division] = [b.id]
	w.role = "presidente"
	var future := Calendar._new_event(w, 116, 2, "UFC 340", "Las Vegas", "USA", 9)
	_check(Org.division_date_reason(w, future, a, b, "title") == "", "data da defesa entre colegas")
	_check(Org.offer_block(w, future, a, b, false, false, 1.0) != "", "não dá para retirar o cinturão")
	_check(MatchIdeas._board_pair_ok(w, a, b, 0, 1, true, -1) and not MatchIdeas._board_pair_ok(w, a, b, 0, 1, false, -1), "sugestão de luta só com vaga de cinturão")
	w.role = "empresario"
	_check(not Matchmaker.can_face(w,a,b) and Matchmaker.can_face(w,a,b,true), "líder da fila encara colega só pelo título")
	w.rankings[a.division] = [33, 34, 35, b.id]
	_check(not Matchmaker.can_face(w,a,b,true), "fora do top 3 sem prioridade")
	w.rankings[a.division] = [33, b.id]
	b.streak = 2
	_check(Matchmaker.can_face(w,a,b,true), "duas vitórias no top 3")
	a.team_id = -1
	b.team_id = -1
	w.rankings.clear()
	w.champions.clear()
	_check(RealOrgs.title_of(w, ev) == "UFC Fight Night: Mota vs. Paz", "Fight Night usa os sobrenomes")
	a.history.append({"opp": b.id, "week": 58, "method": "SR"})
	a.history.append({"opp": b.id, "week": 84, "method": "FIN"})
	a.history.append({"opp": b.id, "week": 102, "method": "KO"})
	ev.name = "UFC 339"
	_check(RealOrgs.title_of(w, ev) == "UFC 339: Mota vs. Paz 2" and ev.name == "UFC 339", "revanche sem SR nem a própria luta")
	fight.status = "cancelada"
	_check(RealOrgs.title_of(w, ev) == "UFC 339", "principal cancelada sai da chamada")
	fight.status = "feita"
	ev.tier = 0
	for item: Array in [["KSW 125", "", "XTB KSW 125: Mota vs Paz 2"], ["RIZIN 56", "", "RIZIN.56"],
		["Road FC 80", "", "ROAD FC 080"], ["Lux Fight League 65", "", "LUX 065 – Recife"],
		["Cage Warriors 218", "", "CW 218: Recife"], ["LFA 249", "", "LFA 249 – Recife"],
		["ONE Fight Night 51", "zen", "ONE Fight Night 51: Mota vs Paz 2"], ["PFL 9", "vfl", "PFL Recife: Mota vs Paz 2"]]:
		ev.name = item[0]
		ev.kind = item[1]
		var title := RealOrgs.title_of(w, ev)
		_check(title == item[2], title)
	var stops := {}
	for wk in 52:
		Calendar._tour(w, wk)
		for night: FightEvent in Calendar.events_in_week(w, wk):
			stops[Promotions._series(night)] = true
	var extra := 0
	for wk in range(1, 52, 2):
		var original := Calendar.events_in_week(w, wk)
		if Calendar._tour(w, wk, true):
			var nights := Calendar.events_in_week(w, wk)
			if nights.size() == original.size() + 1 and Promotions._series(original[0]) != Promotions._series(nights.back()):
				extra += 1
	_check(extra == 26, "26 datas regionais extras sem repetir a organização da semana")
	var missing := []
	for nat: String in DataDB.mma().national_promos:
		if nat.begins_with("_"):
			continue
		for row: Array in DataDB.mma().national_promos[nat]:
			var org := RealOrgs.of_name(row[0])
			if org.has("numero") and not org.get("historica", false) and not stops.has(row[0]):
				missing.append(row[0])
	_check(stops.size() >= 30 and missing.is_empty(), "giro de %d organizações nacionais em 52 semanas, ausentes %s" % [stops.size(), str(missing)])
	a.vida.liga_real = "ksw"
	_check(RealOrgs.roster_code(w, a) == "ksw", "vínculo com a casa")
	a.league = {"o": "zen"}
	_check(RealOrgs.roster_code(w, a) == "one", "contrato exclusivo vence afinidade regional")
	a.league.clear()
	var h := {"opp": b.id, "opp_rank": 4, "tier": 2, "week": 98, "res": "V", "method": "KO", "div": a.division}
	a.history = [h]
	var strong := Rankings.resume_score(w, a)
	h.opp_rank = -1
	_check(strong > Rankings.resume_score(w, a), "vitória sobre o top 5 vale mais")
	h.opp_rank = 4
	a.history.append(h.duplicate())
	var repeat := Rankings.resume_score(w, a)
	h.opp = w.new_id()
	_check(Rankings.resume_score(w, a) > repeat, "variedade de rivais diferencia sequências")
	a.history = [h]
	h.tier = 0
	_check(is_zero_approx(Rankings.resume_score(w, a, true)), "vitória regional não alimenta o currículo do P4P")
	h.tier = 2
	h.week = -6
	_check(is_zero_approx(Rankings.resume_score(w, a)), "mérito recente não se acumula para sempre")
	w.champions = {"M70": a.id, "M77": a.id}
	w.rankings = {"M70": [b.id]}
	_check(Rankings.p4p(w, "m").count(a.id) == 1, "campeão de dois pesos só entra uma vez")
	w.week += 80
	b.last_fight_week = w.week
	_check(not Rankings.p4p(w, "m").has(a.id) and Rankings.p4p(w, "m").has(b.id), "inatividade tira até o campeão da lista")
	RealWorld.activate(false)
	print("Circuito e méritos · falhas ", fails)
	quit(1 if fails else 0)
