extends RefCounted
## Agenda comum. Consultar o painel não fecha negócios nem sorteia lutas.
## No modo presidente, a secretaria já faz parte do escritório da liga.
const Classes := preload("res://scripts/systems/gym_classes.gd")
const Session := preload("res://scripts/systems/gym_session.gd")


static func secretary(w: GameWorld) -> Dictionary:
	if not w.is_president():
		return Assistant.who(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["secretaria", w.seed, w.user_team_id])
	return StaffMarket.make(w, "assistente", 75, rng, 880000001)


static func horizon(w: GameWorld) -> int:
	var n := int(w.assist.get("horizon", 8))
	return n if n in [4, 8, 12] else 8


static func open_cards(w: GameWorld) -> Array:
	if not w.is_president():
		return []
	var rows := []
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.done or ev.week <= w.week or ev.week > w.week + horizon(w):
			continue
		var openings := ev.slots - Org.event_bouts(w, ev).size()
		if openings > 0:
			rows.append({"event": ev, "open": openings})
	return rows


## Revalida todos os eventos antes de alterar qualquer card. A agenda não
## mexe nos demais eventos nem fecha disputas de título por conta própria.
static func fill(w: GameWorld, request: Dictionary) -> Dictionary:
	var targets := []
	for row: Dictionary in open_cards(w):
		var id: int = row.event.id
		if request.has(id) and int(request[id]) == row.open:
			targets.append(row.event)
	if targets.is_empty() or targets.size() != request.size():
		return {"error": I18n.t("O card mudou. Revise as vagas.")}
	var fights := 0
	for ev: FightEvent in targets:
		var n := Org.auto_fill(w, ev)
		fights += n
		var msg := I18n.t("%s · %s confirmadas") % [ev.name, Fmt.plural(n, "luta", "lutas")]
		if n == 1:
			msg = I18n.t("%s · uma luta confirmada") % ev.name
		elif n == 0:
			msg = I18n.t("%s · sem dupla disponível") % ev.name
		Assistant.log_line(w, msg, int(n > 0))
	return {"error": "", "n": fights}


static func _item(title: String, detail: String, destination: String, args: Dictionary = {}, fid: int = -1) -> Dictionary:
	return {"title": title, "detail": detail, "route": destination, "args": args, "fid": fid}


static func agenda(w: GameWorld) -> Array:
	var out := _league(w) if w.is_president() else _gym(w)
	var free := _free_abroad(w)
	if not free.is_empty():
		out.append(free)
	return out


## Quem ficou livre em outra organização nas últimas quatro semanas e ainda aceita proposta.
static func _free_abroad(w: GameWorld) -> Dictionary:
	if not OrgWatch.has_helper(w) or not OrgWatch.alerts_on(w):
		return {}
	var open: Dictionary = w.assist.get("org_open", {})
	var names := PackedStringArray()
	var lead := -1
	var n := 0
	for id: String in open:
		var f := w.fighter(int(id))
		if f == null or w.week - int(open[id]) > 4 or OrgWatch.code_of(w, f) == "" or OrgWatch.block(w, f) != "":
			continue
		n += 1
		if names.size() < 2:
			names.append(f.short_name())
		if lead < 0:
			lead = f.id
	if n == 0:
		return {}
	var more := " +%d" % (n - names.size()) if n > names.size() else ""
	return _item(I18n.t("Dá para assinar de outra organização"), ", ".join(names) + more, "elencos", {"tab": "livres"}, lead)


static func _league(w: GameWorld) -> Array:
	var out := []
	for i: Dictionary in FightWeek.pending(w):
		var f := w.fighter(int(i.fighter))
		var event := w.event(int(i.event))
		if event != null and f != null:
			out.append(_item(FightWeek.incident_title(w, i), event.name, "incident", i, f.id))
	var night := Org.night_this_week(w)
	if night != null:
		out.append(_item(night.name, I18n.t("Hoje · %s") % night.city, "night", {"id": night.id}))
	if not w.tv_offers.is_empty():
		out.append(_item(I18n.t("Direitos de transmissão"), I18n.t("Comparar propostas de TV"), "tv"))
	for ev: FightEvent in Org.upcoming_events(w):
		if not Venue.locked(w, ev) and ev.week - w.week <= Venue.LOCK_WEEKS + 2:
			out.append(_item(I18n.t("Últimos dias para mudar a sede"), "%s · %s" % [ev.name, ev.city], "venue", {"id": ev.id}))
			break
	var gaps := open_cards(w)
	if not gaps.is_empty():
		var vacancies := 0
		for item: Dictionary in gaps:
			vacancies += int(item.open)
		out.append(_item(I18n.t("Completar os cards"), I18n.t("%s em %s") % [Fmt.plural(vacancies, "vaga", "vagas"), Fmt.plural(gaps.size(), "evento", "eventos")], "delegate"))
	var vacant := []
	for d: Dictionary in DataDB.divisions():
		if int(w.champions.get(d.id, -1)) < 0 and Org.title_booked(w, d.id) == null:
			vacant.append(Matchmaker.division_title(d.id))
	if not vacant.is_empty():
		out.append(_item(I18n.t("Cinturões sem disputa"), ", ".join(vacant), "titles"))
	if out.is_empty():
		out.append(_item(I18n.t("Temporada"), I18n.t("Revisar as metas dos sócios"), "season"))
	return out


static func _gym(w: GameWorld) -> Array:
	var t := w.user_team()
	var people := w.user_fighters()
	var out := []
	var lost: Fighter
	var tired: Fighter
	var ready: Fighter
	for f: Fighter in people:
		if f.contract.has("fights") and int(f.contract.fights) <= 0:
			out.append(_item(f.display_name(), I18n.t("Contrato encerrado"), "fighter", {"id": f.id}, f.id))
		if f.morale < 50.0 and Morale.talk_wait(w, f) == 0 and (lost == null or f.morale < lost.morale):
			lost = f
		if f.condition < 85.0 and (tired == null or f.condition < tired.condition):
			tired = f
		if ready == null and Session.blocked(w, f) == "":
			ready = f
	if not w.offers.is_empty():
		var sorted := w.offers.duplicate()
		sorted.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.expires) < int(b.expires))
		for o: Dictionary in sorted.slice(0, 2):
			var f := w.fighter(int(o.fighter))
			var opp := w.fighter(int(o.opp))
			if f != null and opp != null:
				out.append(_item("%s vs %s" % [f.short_name(), opp.short_name()], I18n.t("Proposta até %s") % GameWorld.week_short(int(o.expires)), "offer", {"id": int(o.id)}, f.id))
	if lost != null:
		out.append(_item(I18n.t("Conversar com %s") % lost.short_name(), I18n.t("Moral · %s") % Morale.label(lost), "gym", {"talk": lost.id}, lost.id))
	if tired != null:
		var specialist := t.staff_of("fisio")
		if not specialist.is_empty() and Classes.lead_block(w, specialist) == "" and Classes.lock(w, tired, "descanso") == "":
			out.append(_item(I18n.t("Recuperação com %s") % specialist.name, I18n.t("%s · %d%% de condição") % [tired.short_name(), roundi(tired.condition)], "group", specialist, tired.id))
		else:
			out.append(_item(tired.display_name(), I18n.t("Rever a carga · %d%% de condição") % roundi(tired.condition), "fighter", {"id": tired.id}, tired.id))
	if people.is_empty():
		out.append(_item(I18n.t("Contratar o primeiro atleta"), I18n.t("Mercado de lutadores"), "market"))
	else:
		var best := {}
		for s: Dictionary in t.staff:
			if Classes.SUPPORT.has(s.role):
				continue
			var proposal := Classes.suggest(w, s)
			if proposal.is_empty():
				continue
			if best.is_empty() or proposal.people.size() > best.people.size():
				best = proposal
		if not best.is_empty():
			var focus := Classes.label(best.key)
			out.append(_item(I18n.t("Treino coletivo · %s") % focus, "%s · %s" % [best.lead.name, Fmt.plural(best.people.size(), "atleta", "atletas")], "group", best.lead))
		elif t.staff.is_empty():
			out.append(_item(I18n.t("Montar a comissão"), I18n.t("Comparar os profissionais livres"), "gym", {"tab": "staff"}))
		if ready != null:
			out.append(_item(I18n.t("Sparring de %s") % ready.short_name(), I18n.t("Escolher parceiro e plano"), "gym", {"spar": ready.id}, ready.id))
	if Assistant.who(w).is_empty():
		out.append(_item(I18n.t("Contratar assistente"), I18n.t("Delegar tarefas da academia"), "market_staff"))
	return out


## No máximo três candidatos de cada divisão. Para cada evento o assistente
## compara apelo, custo garantido e chance conjunta de aceitação pela tabela.
## O jogador pode abrir a negociação normal antes de enviar qualquer proposta.
static func pitches(w: GameWorld, ev: FightEvent) -> Array:
	if not w.is_president() or ev == null or ev.done or ev.closed or ev.week <= w.week or ev.tier != 2 or Org.event_bouts(w, ev).size() >= ev.slots:
		return []
	var choices := []
	var used := {}
	for d: Dictionary in DataDB.divisions():
		var n := 0
		for a: Fighter in Org.roster(w, d.id):
			if a.bout_id >= 0 or not a.injury.is_empty() or Reality.busy(a) or a.suspension > ev.week - w.week:
				continue
			if not Matchmaker.ready_to_book(w, a, ev.week - w.week):
				continue
			if n >= 3:
				break
			n += 1
			for b: Fighter in Org.suggestions(w, ev, a, 4):
				var key := "%d:%d" % [mini(a.id, b.id), maxi(a.id, b.id)]
				if used.has(key) or int(w.bout_block.get(key, {}).get("until", -1)) > w.week:
					continue
				used[key] = true
				var champ := w.rank_of(a) == 0 or w.rank_of(b) == 0
				var title := (champ or int(w.champions.get(a.division, -1)) < 0) and Org.title_reason(w, a, b) == ""
				if (champ and not title) or (not title and Titles.interim_reason(w, a, b) == ""):
					continue
				var chance := float(Org.acceptance(w, ev, a, b, title, 1.0)[0]) * float(Org.acceptance(w, ev, b, a, title, 1.0)[0])
				var heat := float(Hype.pair(w, a, b, title, false, ev.nation).value)
				var cost := float(Org.table_purse(w, a, title).show) + float(Org.table_purse(w, b, title).show)
				choices.append({"a": a, "b": b, "event": ev, "title": title, "chance": chance, "heat": heat, "cost": cost})
	var out := []
	var seen := []
	for mode in ["heat", "chance", "cost"]:
		choices.sort_custom(func(a: Dictionary, b: Dictionary):
			if is_equal_approx(float(a[mode]), float(b[mode])):
				return a.heat > b.heat
			return a[mode] < b[mode] if mode == "cost" else a[mode] > b[mode])
		for row: Dictionary in choices:
			if not seen.has(row.a.id) and not seen.has(row.b.id):
				row.mode = mode
				seen.append(row.a.id)
				seen.append(row.b.id)
				out.append(row)
				break
	return out


## Plantão único de uma área. A carreira conserva a delegação original.
## O córner só atua durante a virada da semana, por isso não aparece aqui.
static func once_allowed(w: GameWorld, area: String) -> bool:
	if area == "lutas" or Assistant.who(w).is_empty() or Assistant.on(w, area):
		return false
	if not Assistant.AREAS.any(func(row: Array): return row[0] == area):
		return false
	return int(w.assist.get("once", {}).get(area, -1)) != w.week


static func once(w: GameWorld, area: String) -> bool:
	if not once_allowed(w, area):
		return false
	var done: Dictionary = w.assist.get("once", {})
	done[area] = w.week
	w.assist.once = done
	var n := int(w.assist.get("n", 0))
	var prior: Dictionary = w.assist.get("areas", {}).duplicate()
	Assistant.set_area(w, area, true)
	w.assist.areas = prior
	if int(w.assist.get("n", 0)) == n:
		Assistant.log_line(w, I18n.t("Área revisada. Nenhuma ação pendente."), 0, area)
	return true
