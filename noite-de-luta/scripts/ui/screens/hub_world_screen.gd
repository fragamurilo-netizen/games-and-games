extends BaseScreen
## Agenda da academia: o que já tem dia marcado, numa folhinha só. Lutas da casa, camps que começam, voltas de lesão,
## relatórios do olheiro, propostas que vencem e a gala. Embaixo, quem o jogador acompanha de longe e as noites do mundo.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Agenda"
	max_content_width = 1500.0


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	var items := agenda(w)
	var mine := UIKit.vbox(0)
	# O mapa abre a Agenda em pé; deitado e no computador ele encabeça a coluna do mundo.
	var cover := WorldMap.cover(w, 330.0 if HubKit.wide() else 300.0)
	if not HubKit.wide():
		mine.add_child(cover)
		mine.add_child(UIKit.gap(18))
	if items.is_empty():
		mine.add_child(HubKit.idle(I18n.t("Nada marcado")))
		mine.add_child(UIKit.gap(10))
		mine.add_child(HubKit.tapes([[I18n.t("Procurar luta"), "InkButton", UIManager.push.bind("circuito")]]))
	var last := -1
	for it: Dictionary in items:
		var wk := int(it["week"])
		if last >= 0 and wk != last:
			mine.add_child(UIKit.gap(8))
		mine.add_child(DateLine.make(wk, String(it["title"]), String(it.get("text", "")), it["cb"], wk != last, it.get("color", Color(0, 0, 0, 0))))
		last = wk
	c.add_child(mine)
	var side := UIKit.vbox(UITokens.S4)
	if HubKit.wide():
		side.add_child(cover)
	OrgKit.awards_line(w, side)
	OrgKit.followed_section(w, side)
	var wall := HubKit.wall(w, null, 10)
	if wall != null:
		side.add_child(wall)
	c.add_child(side)
	columnize(c, 0, 2)


## Os compromissos da casa em ordem: [{week, title, text, cb, color}].
static func agenda(w: GameWorld) -> Array:
	var items: Array = []
	var told := {}
	for f: Fighter in w.user_fighters():
		var camp := UIManager.push.bind("fighter", {"id": f.id, "tab": "treino"})
		var page := UIManager.push.bind("fighter", {"id": f.id})
		var b := Camp.bout_of(w, f)
		if b != null and b.week >= w.week:
			var opp := w.fighter(b.other(f.id))
			var ev := w.event(b.event_id)
			var belt := I18n.t("Cinturão") if b.title else (I18n.t("Cinturão interino") if b.interim else "")
			# Os dois da casa na mesma luta: um compromisso só.
			if not told.has(b.id):
				told[b.id] = true
				items.append({"week": b.week, "title": "%s vs %s" % [f.short_name(), opp.short_name()], "text": _join([belt, ev.name if ev != null else ""]),
					"color": UIColors.GOLD if belt != "" else Color(0, 0, 0, 0), "cb": UIManager.push.bind("fight_plan", {"bout": b.id}) if b.week == w.week else camp})
			if ev != null and b.week > w.week and bool(f.camp.get("early", false)) and FightJourney.forecast(w, f, b).early:
				items.append({"week": b.week - 1, "title": I18n.t("%s viaja para %s") % [f.short_name(), ev.city], "text": I18n.t("Uma semana de hospedagem: %s") % Fmt.money(FightJourney.price(w, f)), "cb": camp})
			if Camp.starts_in(w, f) > 0:
				items.append({"week": w.week + Camp.starts_in(w, f), "title": I18n.t("Começa o camp de %s") % f.short_name(), "text": I18n.t("Oito semanas até %s") % opp.short_name(), "cb": camp})
		if not f.injury.is_empty():
			items.append({"week": w.week + int(f.injury["weeks"]), "title": I18n.t("%s volta da lesão") % f.short_name(), "text": I18n.t(String(f.injury["name"])), "cb": page})
		elif b == null and not Matchmaker.bookable(w, f):
			# Descansando: o dia em que a luta seguinte já pode ser marcada.
			var free := Matchmaker.free_from(w, f)
			items.append({"week": maxi(w.week + 1, free - Matchmaker.BOOK_AHEAD), "title": I18n.t("%s já pode marcar luta") % f.short_name(), "text": "", "cb": page})
	for j: Dictionary in Scouting.jobs(w):
		var sf := w.fighter(int(j["id"]))
		if sf != null:
			items.append({"week": w.week + int(j.get("left", 1)), "title": I18n.t("Relatório sobre %s") % sf.short_name(), "text": _join([I18n.t("Olheiro"), Matchmaker.division_short(sf.division)]),
				"cb": UIManager.push.bind("fighter", {"id": sf.id})})
	var sets := {}
	for o: Dictionary in w.offers:
		var of := w.fighter(int(o["fighter"]))
		var oo := w.fighter(int(o["opp"]))
		if of == null or oo == null or int(o["expires"]) <= w.week:
			continue
		var lot := OfferRead.siblings(w, o)
		if lot.size() >= 2:
			var sid := int(o["set"])
			if not sets.has(sid):
				sets[sid] = true
				items.append({"week": int(o["expires"]), "title": I18n.t("Último dia para responder por %s") % of.short_name(), "text": Fmt.plural(lot.size(), "proposta", "propostas"), "cb": UIManager.push.bind("offer_set", {"set": sid})})
			continue
		items.append({"week": int(o["expires"]), "title": I18n.t("Último dia para responder por %s") % of.short_name(), "text": I18n.t("Proposta contra %s") % oo.short_name(), "cb": UIManager.push.bind("offer", {"id": int(o["id"])})})
	var gala := DashKit.awards_week(w)
	if gala >= 0:
		items.append({"week": gala, "title": I18n.t("Noite de gala de %d") % w.year(), "text": I18n.t("Prêmios do ano e metas novas"), "color": UIColors.GOLD, "cb": UIManager.push.bind("season")})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["week"]) < int(b["week"]))
	return items


static func _join(parts: Array) -> String:
	return " · ".join(parts.filter(func(x: String) -> bool: return x != ""))
