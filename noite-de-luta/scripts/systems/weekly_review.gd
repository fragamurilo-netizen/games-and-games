extends RefCounted
## Leitura do planejamento de cada atleta. A prioridade ordena a lista da
## secretaria, sem efeito na elegibilidade, nos contratos ou nas lutas.
const Desk := preload("res://scripts/systems/assistant_desk.gd")


static func manages(w: GameWorld, f: Fighter) -> bool:
	if f == null or f.retired or w.fighter(f.id) != f:
		return false
	if not w.is_president():
		return w.is_user_fighter(f)
	if Org.eligible(w, f):
		return true
	var b := Camp.bout_of(w, f)
	var ev := w.event(b.event_id) if b != null else null
	return ev != null and ev.tier == 2 and ev.kind == "" and not ev.done


static func _item(score: int, group: String, title: String, detail: String, route: String, args: Dictionary) -> Dictionary:
	return {"score":score, "group":group, "title":title, "detail":detail, "route":route, "args":args}


static func _order(a: Dictionary, b: Dictionary) -> bool:
	if a.score != b.score:
		return a.score > b.score
	return int(a.get("id", 0)) < int(b.get("id", 0))


static func percent(risk: float) -> String:
	return ("%.2f%%" % (100.0 * risk)).replace(".", ",")


## Prévia de treino regular. O sparring e a pesagem têm riscos próprios.
static func training(w: GameWorld, f: Fighter) -> Dictionary:
	var b := Camp.bout_of(w, f)
	if w.is_president() or not w.is_user_fighter(f) or f.retired or not Camp.contact_ok(f):
		return {}
	if (b != null and b.week == w.week) or int(f.training.get("off", -1)) == w.week:
		return {}
	var t := w.team(f.team_id)
	var risks := []
	for intensity in 3:
		risks.append(Health.training_risk(w, f, t, intensity))
	return {"current":Camp.intensity_for(f), "risks":risks, "diet":WeightPlan.injury_k(f) > 1.0}


static func _manager(w: GameWorld, f: Fighter, b: Bout, rows: Array) -> void:
	var train := {"id":f.id, "tab":"treino"}
	var remaining := int(f.contract.get("fights", -1))
	if remaining in [0, 1]:
		var label := I18n.t("Renovar representação") if remaining == 0 else I18n.t("Última luta do contrato")
		var detail := I18n.t("Confira o vínculo antes de aceitar outra luta.")
		if b != null and remaining == 1:
			detail = I18n.t("O compromisso de %s pode encerrar a representação.") % GameWorld.week_short(b.week)
		rows.append(_item(94 if remaining == 0 else 73, "contract", label, detail, "fighter", {"id":f.id, "tab":"contrato"}))
	if CareerPlan.active(f):
		var end := int(f.plan.e)
		var late := not CareerPlan.on_track(w, f)
		var text := "%s · %s" % [CareerPlan.status_text(w, f), GameWorld.week_short(end)]
		if b != null:
			if b.week > end:
				text += " · " + I18n.t("A luta marcada vem depois do prazo.")
				late = true
			elif CareerPlan._bout_helps(w, f, b):
				text += " · " + I18n.t("A próxima luta ajuda na meta.")
			else:
				text += " · " + I18n.t("Este confronto não atende à meta.")
		elif Matchmaker.free_from(w, f) > end:
			text += " · " + I18n.t("A liberação vem depois do prazo.")
			late = true
		rows.append(_item(80 if late else 43, "sport", CareerPlan.title(w, f.plan.g), text, "rankings", {"div":f.division}))
	if b == null:
		var next_offer := {}
		for o: Dictionary in w.offers:
			if int(o.get("fighter", -1)) != f.id or int(o.expires) > int(next_offer.get("expires", 1 << 30)):
				continue
			if Matchmaker.offer_reason(w, o) == "":
				next_offer = o
		if not next_offer.is_empty():
			var opp := w.fighter(int(next_offer.opp))
			if opp != null:
				var due := int(next_offer.expires)
				rows.append(_item(98 if due <= w.week + 1 else 76, "contract", I18n.t("Decidir proposta"),
					I18n.t("Contra %s · até %s") % [opp.display_name(), GameWorld.week_short(due)], "offer", {"id":next_offer.id}))
	var prep := training(w, f)
	if prep.is_empty():
		return
	var near := b != null and b.week - w.week <= 2
	if prep.current == 2 or prep.diet or f.condition < 85.0:
		var text := I18n.t("Risco de lesão no treino · %s") % percent(prep.risks[prep.current])
		if prep.current != 0:
			text += " · " + I18n.t("leve %s") % percent(prep.risks[0])
		if prep.diet:
			text += "\n" + I18n.t("Dieta rígida e moral baixa aumentam o risco.")
		rows.append(_item(88 if near or f.condition < 75.0 else 61, "health", I18n.t("Rever carga de treino"), text, "fighter", train))
	if b != null and w.fighter(b.other(f.id)) != null and not near:
		var opponent := w.fighter(b.other(f.id))
		var key := Camp.counter_attr(opponent)
		var skill := I18n.t(Fighter.ATTR_NAMES.get(key, key))
		rows.append(_item(54, "sport", I18n.t("Preparar a defesa"), I18n.t("Contra %s · %s %d") % [
			opponent.short_name(), skill, roundi(f.a(key))], "fighter", train))


## Primeiro card com vaga e um desafiante elegível. Não reservar a vaga
## nem simular aceite. A negociação revalida tudo ao fazer a proposta.
static func _title_option(w: GameWorld, f: Fighter, cards: Array) -> Dictionary:
	var ranked: Array = w.rankings.get(f.division, []).slice(0, 15)
	var interim := Titles.interim_of(w, f.division)
	if interim != null:
		ranked = [interim.id]
	for slot: Dictionary in cards:
		var ev: FightEvent = slot.event
		if ev.kind != "" or ev.week < w.week + 2 or ev.report.has("sales") or not MatchIdeas.free_for(w, ev, f):
			continue
		for id: int in ranked:
			var rival := w.fighter(id)
			if not MatchIdeas.free_for(w, ev, rival, f.id):
				continue
			if Org.offer_block(w, ev, f, rival, true, true, 1.0) != "":
				continue
			var detail := "%s · %s · %s" % [rival.display_name(), w.rank_text(rival), GameWorld.week_short(ev.week)]
			if Rivalry.heat(w, f, rival) >= Rivalry.NAMED:
				detail += " · " + I18n.t("Rivalidade")
			return _item(83, "sport", I18n.t("Duelo possível pelo título"), detail, "book", {"event":ev.id, "a":f.id})
	return {}


static func _president(w: GameWorld, f: Fighter, b: Bout, rows: Array, cards: Array) -> void:
	if w.plays_ufc() and Promotions.expanded(w) and Promotions.on_roster(w, f):
		var left := int(f.promo.get("n", -1))
		if left in [0, 1]:
			var reason := I18n.t("Renove antes de marcar nova luta.") if left == 0 else I18n.t("Resta uma luta no vínculo com a liga.")
			rows.append(_item(95 if left == 0 else 74, "contract", I18n.t("Revisar contrato"), reason, "talentos", {"id":f.id}))
	if b != null or not f.is_pro():
		return
	var rank := w.rank_of(f)
	if rank < 0 or rank > 5:
		return
	var interim := w.is_interim(f)
	var champion := w.fighter(int(w.champions.get(f.division, -1)))
	if Org.title_booked(w, f.division) != null:
		return
	var title := I18n.t("Fila do cinturão")
	var text := Matchmaker.division_short(f.division)
	var score := 39
	if champion == null:
		title = I18n.t("Cinturão vago")
		score = 79
	elif rank == 0 or interim:
		var unify := Titles.interim_of(w, f.division) != null
		title = I18n.t("Planejar unificação") if unify else I18n.t("Planejar defesa")
		score = 78 if unify else 65
		var wait := Titles.champion_out(w, f.division) if champion.last_fight_week > -900 or int(champion.injury.get("weeks", 0)) >= Titles.OUT_WEEKS else ""
		if wait != "":
			text = wait
	else:
		text += " · " + I18n.t("Campeão atual · %s") % champion.display_name()
	rows.append(_item(score, "sport", title, text, "titles", {}))
	if rank == 0 or (champion == null and rank == 1):
		var option := _title_option(w, f, cards)
		if not option.is_empty():
			rows.append(option)


static func review(w: GameWorld, f: Fighter, full := true, cards: Array = []) -> Dictionary:
	if not manages(w, f):
		return {}
	var b := Camp.bout_of(w, f)
	var ev := w.event(b.event_id) if b != null else null
	var pres := w.is_president()
	var route := "fighter"
	var args := {"id":f.id, "tab":"treino"}
	if pres:
		route = "org_event" if ev != null else "rankings"
		args = {"id":ev.id} if ev != null else {"div":f.division}
	var rows := []
	var free := Matchmaker.free_from(w, f)
	if free > w.week and free < (1 << 29):
		var conflict := b != null and b.week < free
		var reason := I18n.t("Descanso após a luta")
		if not f.injury.is_empty():
			reason = String(f.injury.get("name", I18n.t("Lesão")))
		elif Doping.suspended(f):
			reason = I18n.t("Suspensão por antidoping")
		elif f.suspension > 0:
			reason = I18n.t("Suspensão médica")
		var detail := I18n.t("%s · retorno previsto em %s") % [reason, GameWorld.week_short(free)]
		var title := I18n.t("A data conflita com a recuperação") if conflict else I18n.t("Janela de recuperação")
		rows.append(_item(110 if conflict else 87 if not Camp.contact_ok(f) or Doping.suspended(f) else 49, "health", title, detail, route, args))
	var relapse := Health.relapse_text(w, f)
	if relapse != "":
		rows.append(_item(85, "health", I18n.t("Acompanhar a recuperação"), relapse, route, args))
	if ev != null:
		var trip := FightJourney.forecast(w, f, b)
		var limit := WeightPlan.scale_limit(b, Promotions.rules_for_bout(w, b))
		var cut := WeightPlan.cut(f, limit)
		var card_route := "org_event" if pres else "event"
		var opponent := w.fighter(b.other(f.id))
		var due := b.week - w.week
		var booked := I18n.t("Disputa de cinturão") if b.title or b.interim else I18n.t("Luta marcada")
		var text := "%s · %s" % [ev.name, GameWorld.week_short(b.week)]
		if opponent != null:
			text = "%s · %s" % [opponent.display_name(), text]
		rows.append(_item(90 if due <= 1 else 55 if b.title or b.interim else 46, "sport", booked, text, card_route, {"id":ev.id}))
		if cut >= WeightPlan.SAFE and b.weigh.is_empty():
			var line := I18n.t("Corte de %.1f%% · limite de %s") % [cut * 100.0, Fmt.kg(limit)]
			rows.append(_item(89 if cut >= WeightPlan.DANGER else 56, "health", I18n.t("Conferir o corte de peso"), line, route, args))
		if trip.can_adapt or trip.short or float(trip.mods.cardio) < -0.45:
			var idea := I18n.t("Carga e viagem")
			if not pres and trip.can_adapt and not trip.early and due > 0:
				idea = I18n.t("Avaliar chegada antecipada")
			rows.append(_item(81 if float(trip.mods.cardio) < -2.0 else 58, "health", idea, FightJourney.summary(trip), route, args))
	if pres:
		_president(w, f, b, rows, Desk.open_cards(w) if full and b == null else cards)
	else:
		_manager(w, f, b, rows)
	if full:
		for pair: Array in Rivalry.of(w, f, Rivalry.NAMED):
			var rival: Fighter = pair[0]
			if rival.retired:
				continue
			var tag := Rivalry.label(Rivalry.heat(w, f, rival))
			var h2h := Rivalry.h2h_text(f, rival.id)
			rows.append(_item(52, "sport", rival.display_name(), tag + (" · " + h2h if h2h != "" else ""), "rivalidade", {"a":f.id, "b":rival.id}))
			break
	if rows.is_empty():
		return {}
	rows.sort_custom(_order)
	return {"id":f.id, "score":rows[0].score, "items":rows, "free":free}


## Uma linha por atleta. O horizonte é o mesmo usado no fechamento dos cards.
static func watch(w: GameWorld, group := "all") -> Array:
	var people := w.user_fighters() if not w.is_president() else []
	if w.is_president():
		var ids := {}
		for ev: FightEvent in Org.upcoming_events(w):
			if ev.done or ev.kind != "" or ev.week > w.week + Desk.horizon(w):
				continue
			for b: Bout in Org.event_bouts(w, ev):
				ids[b.a] = true
				ids[b.b] = true
		for div: String in w.champions:
			ids[int(w.champions[div])] = true
			ids[int(w.interim.get(div, -1))] = true
			if int(w.champions[div]) < 0:
				for id: int in w.rankings.get(div, []).slice(0, 2):
					ids[id] = true
		for f: Fighter in w.fighters.values():
			if int(f.promo.get("n", 2)) <= 1 and Promotions.on_roster(w, f):
				ids[f.id] = true
		for id: int in ids:
			var athlete := w.fighter(id)
			if athlete != null:
				people.append(athlete)
	var out := []
	var cards := Desk.open_cards(w) if w.is_president() and group in ["all", "sport"] else []
	for f: Fighter in people:
		var report := review(w, f, false, cards)
		for item: Dictionary in report.get("items", []):
			if group == "all" or item.group == group:
				out.append({"id":f.id, "score":item.score, "issue":item})
				break
	out.sort_custom(_order)
	return out
