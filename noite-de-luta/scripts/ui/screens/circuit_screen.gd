extends BaseScreen
## Calendário, mesa do empresário e situação de cada divisão, no mesmo mundo.

const Index := preload("res://scripts/ui/components/league_index.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")
const Tournament := preload("res://scripts/systems/tournament_path.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")

var tab := "agenciar"
var mine := -1
var selected := {}
var term := "equilibrio"
var scope := "all"
var past := false
var limit := 12
var division := "M70"
var league := "top"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Circuito mundial"
	tab = String(p.get("tab", "agenciar"))
	mine = int(p.get("id", -1))
	scope = String(p.get("scope", "all"))
	past = bool(p.get("past", false))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var tabs := [["agenda", "Agenda"], ["titulos", "Títulos"]]
	if w.role == "empresario":
		tabs.push_front(["agenciar", "Agenciar"])
	elif tab == "agenciar":
		tab = "agenda"
	var c := reset()
	screen_subtitle = GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var roster := w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w))
	if tab == "agenda":
		c.add_theme_constant_override(&"separation", 4)
		var top := Index.choices(tabs, tab, _open)
		if roster:
			top.add_child(Index.action("Elenco UFC", UIManager.push.bind("ufc_roster", {"career":true})))
		c.add_child(top)
	else:
		c.add_child(UIKit.segment(tabs, tab, _open))
		if tab != "agenciar" and roster:
			c.add_child(UIKit.button("Elenco UFC", "GhostButton", UIManager.push.bind("ufc_roster", {"career":true}), "users"))
	match tab:
		"agenciar":
			_agency(w, c)
		"titulos":
			_titles(w, c)
		_:
			_calendar(w, c)


func _open(key: String) -> void:
	tab = key
	selected = {}
	limit = 12
	refresh()
	scroll_to_top()


func _athlete(w: GameWorld, f: Fighter, tag: String = "", note: String = "") -> Control:
	if note == "":
		note = "%s  ·  %s" % [f.record_text(), f.style_label()]
	return FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), note, Color.TRANSPARENT, tag)


func _agency(w: GameWorld, c: VBoxContainer) -> void:
	var team := w.user_fighters()
	if team.is_empty():
		c.add_child(UIKit.state_block("empty", "Sua primeira luta", "Assine com um atleta para negociar uma data.", "Buscar atletas", UIManager.push.bind("market")))
		return
	var items := []
	for f: Fighter in team:
		items.append([str(f.id), f.short_name()])
	if not team.has(w.fighter(mine)):
		mine = team[0].id
	if team.size() > 1:
		c.add_child(UIKit.scroll_tabs(items, str(mine), func(k: String):
			mine = int(k)
			_open("agenciar")))
	var f := w.fighter(mine)
	var picks := Circuit.dates(w, f)
	for pick: Dictionary in picks:
		if pick == selected:
			_terms(w, c, pick)
			return
	selected = {}
	c.add_child(_athlete(w, f, w.rank_text(f), "%s  ·  %s  ·  %s" % [Matchmaker.division_short(f.division), f.record_text(), f.style_label()]))
	var booked := w.bout(f.bout_id)
	if booked != null:
		var o := w.fighter(booked.other(f.id))
		var night := w.event(booked.event_id)
		if night != null and o != null:
			c.add_child(_hero(w, night, f, o))
			c.add_child(UIKit.menu_row("clock", "Card completo", RealOrgs.title_of(w, night), UIManager.push.bind("event", {"id": night.id})))
			c.add_child(UIKit.button("Ver preparação", "PrimaryButton", UIManager.push.bind("fighter", {"id": f.id})))
		return
	var reason := Circuit.blocked(w, f)
	if reason != "":
		c.add_child(UIKit.label(reason, "H3", true))
	elif picks.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem vaga compatível", "A agenda muda a cada semana."))
	else:
		c.add_child(UIKit.section_header("Datas disponíveis"))
		for pick: Dictionary in picks:
			var o := w.fighter(pick.opp)
			var ev := w.event(pick.event)
			var quote := Circuit.quote(w, pick, "equilibrio")
			var card := UIKit.card("Card", UITokens.S1)
			var when := UIKit.hbox(10)
			when.add_child(UIKit.date_block(ev.week))
			var where := UIKit.vbox(2)
			where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var city := UIKit.label(ev.city.to_upper(), "Caps")
			city.add_theme_color_override(&"font_color", UIColors.ACCENT)
			where.add_child(city)
			var en := UIKit.label(RealOrgs.title_of(w, ev), "H3", true)
			en.uppercase = true
			where.add_child(en)
			when.add_child(where)
			card.add_child(when)
			card.add_child(_athlete(w, o, w.rank_text(o)))
			var stats := UIKit.hbox(8)
			stats.add_child(UIKit.stat(Fmt.money(quote.show), "Garantido"))
			stats.add_child(UIKit.stat("%d sem." % mini(ev.week - w.week, Camp.WEEKS), "Camp"))
			stats.add_child(UIKit.stat(Fmt.percent(OfferRead.chance(f, o, w)), "Vitória"))
			card.add_child(stats)
			card.add_child(UIKit.button("Negociar luta", "GhostButton", _review.bind(pick)))
			c.add_child(UIKit.card_panel(card))
	var received := []
	var sets := {}
	for offer: Dictionary in w.offers:
		if int(offer.fighter) != mine:
			continue
		var ev := w.event(offer.event)
		var opp := w.fighter(offer.opp)
		if ev == null or opp == null:
			continue
		var sid := OfferRead.set_of(offer)
		if sid >= 0:
			if not sets.has(sid):
				sets[sid] = true
				received.append(UIKit.menu_row("list", "Comparar propostas", f.display_name(), UIManager.push.bind("offer_set", {"set": sid})))
		else:
			received.append(UIKit.menu_row("clock", opp.display_name(), RealOrgs.title_of(w, ev), UIManager.push.bind("offer", {"id": offer.id})))
	if not received.is_empty():
		c.add_child(UIKit.section_header("Propostas recebidas"))
		c.add_child(UIKit.menu_group(received))


func _review(pick: Dictionary) -> void:
	selected = pick
	term = "equilibrio"
	refresh()
	scroll_to_top()


func _hero(w: GameWorld, ev: FightEvent, a: Fighter, b: Fighter) -> Control:
	return UIKit.ink_card(func(v: VBoxContainer):
		var h := UIKit.hbox(14)
		h.add_child(OrgBadge.make(Promotions.identity(w, ev), 58))
		var names := UIKit.vbox(1)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.add_child(UIKit.colored(RealOrgs.title_of(w, ev).to_upper(), UIColors.GOLD, "H3", true))
		names.add_child(UIKit.label("%s  ·  %s" % [GameWorld.fight_date_text(ev.week, false), ev.city], "Small", true))
		h.add_child(names)
		v.add_child(h)
		v.add_child(FightKit.faceoff(w, a, b, 146, false))
		var rules := Promotions.rules(w, ev)
		v.add_child(UIKit.label("%s  ·  %s  ·  %s" % [Matchmaker.division_short(a.division), "Grade" if rules.get("cage", true) else "Ringue", "Por round" if rules.get("judging", "round") == "round" else "Luta inteira"], "Small", true)))


func _terms(w: GameWorld, c: VBoxContainer, pick: Dictionary) -> void:
	var f := w.fighter(pick.fighter)
	var o := w.fighter(pick.opp)
	var ev := w.event(pick.event)
	var q := Circuit.quote(w, pick, term)
	c.add_child(_hero(w, ev, f, o))
	c.add_child(UIKit.section_header("Bolsa", "Trocar data", _open.bind("agenciar")))
	c.add_child(UIKit.segment(Circuit.TERMS, term, func(k: String):
		term = k
		refresh()))
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.kv("Garantido", _dollars(q.show)))
	card.add_child(UIKit.kv("Bônus por vitória", "+ " + _dollars(q.win)))
	card.add_child(UIKit.kv("Total se vencer", _dollars(q.show + q.win), UIColors.GREEN))
	card.add_child(UIKit.kv("Chance de aceitarem", Fmt.percent(q.chance), UIColors.GOLD))
	c.add_child(UIKit.card_panel(card))
	c.add_child(UIKit.label("Se recusarem, o rival fica fora da mesa por seis semanas. Se aceitarem, as outras propostas do atleta saem da mesa.", "Small", true))
	var risk := UIKit.card("Card", UITokens.S1)
	risk.add_child(UIKit.label("Projeção", "Section"))
	var r := OfferRead.read(w, q)
	risk.add_child(UIKit.kv("Chance de vencer", Fmt.percent(r.chance)))
	if f.is_pro():
		risk.add_child(UIKit.kv("Com vitória", OfferRead.move_text(w, f, r.now, r.win_rank)))
		risk.add_child(UIKit.kv("Com derrota", OfferRead.move_text(w, f, r.now, r.loss_rank)))
	risk.add_child(UIKit.kv("Camp", Fmt.plural(r.camp, "semana", "semanas")))
	c.add_child(UIKit.card_panel(risk))
	c.add_child(FightKit.tape(w, f, o))
	footer().add_child(UIKit.button("Enviar proposta", "PrimaryButton", _send.bind(q)))


func _dollars(value: float) -> String:
	var digits := str(roundi(value))
	for index in range(digits.length() - 3, 0, -3):
		digits = digits.insert(index, ".")
	return "US$ " + digits


func _send(q: Dictionary) -> void:
	if tab != "agenciar" or selected.is_empty() or term != q.term or mine != q.fighter:
		return
	selected = {}
	var result := Circuit.send(world(), q)
	if result.ok:
		Sfx.play("sign", -4.0)
	GameManager.save_now()
	_open("agenciar")
	UIManager.toast(result.text, UIColors.GREEN if result.ok else UIColors.ORANGE)


func _calendar(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(Index.choices([["future", "Próximas"], ["done", "Resultados"]], "done" if past else "future", func(k: String):
		past = k == "done"
		_open("agenda")))
	var filters := [["all", "Todas"], ["draw", "Mata-mata"], ["2", w.league_short()]]
	for key: String in Leagues.KINDS:
		filters.append([key, Leagues.short_of(key)])
	filters.append_array([["1", "Continental"], ["0", "Regional"], ["other", "Especiais"]])
	c.add_child(UIKit.scroll_tabs(filters, scope, func(k: String):
		scope = k
		_open("agenda")))
	var cards := Circuit.cards(w, "vfl" if scope == "draw" else scope, past)
	if scope == "draw":
		cards = cards.filter(func(e: FightEvent) -> bool: return Tournament.spotlight(w,e) != null)
	if cards.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem eventos neste período", "Últimas seis semanas" if past else "Próximas dez semanas"))
		return
	var week := -999
	var rows := UIKit.vbox(0)
	c.add_child(rows)
	for ev: FightEvent in cards.slice(0, limit):
		if ev.week != week:
			week = ev.week
			var date := Index.line(GameWorld.fight_date_text(week).to_upper(), 24, UIColors.MUTED, "headline")
			rows.add_child(UIKit.margin(date, 0, 16, 0, 4))
		var focus := Tournament.spotlight(w, ev)
		# Na presidência, toda a noite é do jogador. O foco do empresário
		# aqui escolheria a primeira preliminar em vez da luta anunciada.
		var owns_card := w.is_president() and ev.tier == 2
		var own: Bout
		if owns_card:
			for match_up: Bout in Card.bouts(w, ev):
				if match_up.main_event and match_up.status in ["marcada", "feita"]:
					own = match_up
					break
		else:
			own = Cycle.spotlight(w, ev)
		var b := focus if focus != null else own
		if b == null and not owns_card:
			b = Circuit.spotlight(w, ev)
		var route := "org_event" if owns_card and not past else "event"
		var route_params := Tournament.card_route(ev, focus) if focus != null else {"id":ev.id}
		if own != null:
			route_params["bout"] = own.id
		var pending := FightWeek.pending(w, ev)
		if not pending.is_empty():
			route_params["diary"] = true
		rows.add_child(_night(w, ev, b, pending.size(), UIManager.push.bind(route, route_params)))
	if cards.size() > limit:
		c.add_child(UIKit.button("Mais eventos", "GhostButton", func():
			limit += 12
			refresh()))


func _night(w: GameWorld, ev: FightEvent, bout: Bout, pending: int, action: Callable) -> Control:
	var row := UIKit.hbox(14)
	var wide := content_width() > 940
	var mark := OrgBadge.make(Promotions.identity(w, ev), 56 if wide else 44)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var info := UIKit.vbox(1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := RealOrgs.title_of(w, ev, false).trim_suffix(" · " + ev.city)
	var place := Index.place(w, ev)
	var count := Card.bouts(w, ev).size()
	var agenda := "%d/%d lutas" % [count, ev.slots] if count > 0 else I18n.t("Em montagem")
	var category := ""
	var match_name := ""
	if bout == null and count > 0 and not past:
		category = I18n.t("Luta principal a definir")
	if bout != null and w.fighter(bout.a) != null and w.fighter(bout.b) != null:
		var pa := w.fighter(bout.a)
		var pb := w.fighter(bout.b)
		match_name = "%s vs %s" % [pa.short_name(), pb.short_name()]
		category = Matchmaker.division_title(bout.division)
		if bout.title or bout.interim or bout.belt != "" or bout.lg in ["zen:t", "vfl:f"]:
			category = I18n.t("Cinturão") + " · " + category
		if past and not bout.result.is_empty():
			category = Circuit.result_line(w, bout) + " · " + category
		if ev.kind == "vfl" and not title.contains("World Tournament"):
			var stage := Leagues.event_line(w, ev)
			if not stage.is_empty():
				category = stage + " · " + category
		info.add_child(Index.line(title.to_upper(), 19, UIColors.MUTED, "headline"))
		row.add_child(Index.pair(w, bout, 94 if wide else 72))
	info.add_child(Index.line((title if match_name.is_empty() else match_name).to_upper(), 29, UIColors.TEXT, "headline", 18))
	if not category.is_empty():
		info.add_child(Index.line(category, 19, UIColors.MUTED))
	if pending > 0:
		info.add_child(Index.line(Fmt.plural(pending,"pendência","pendências"), 20, UIColors.ORANGE, "headline"))
	row.add_child(info)
	if wide:
		var destination := UIKit.vbox(2)
		destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		destination.size_flags_stretch_ratio = 0.60
		destination.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		destination.add_child(Index.line(place, 21, UIColors.TEXT))
		destination.add_child(Index.line(agenda, 20, UIColors.MUTED))
		row.add_child(destination)
	else:
		info.add_child(Index.line(place + " · " + agenda, 19, UIColors.MUTED))
	row.custom_minimum_size.y = UITokens.H_ROW
	var hit := Index.link(UIKit.margin(row, 0, 12, 0, 12), action, RealOrgs.title_of(w, ev))
	hit.find_child("Tap", true, false).accessibility_description = " · ".join([match_name, category, place, agenda])
	return hit


func _titles(w: GameWorld, c: VBoxContainer) -> void:
	var groups := [["top", w.league_short()]]
	for key: String in Leagues.KINDS:
		groups.append([key, Leagues.short_of(key)])
	if not w.is_president():
		groups.append(["cont", "Continental"])
	c.add_child(UIKit.scroll_tabs(groups, league, func(k: String):
		league = k
		_open("titulos")))
	var divs: Array = Leagues.spec(w, league).divs if league in Leagues.KINDS else w.rankings.keys()
	if divs.is_empty():
		c.add_child(UIKit.state_block("empty", "Ranking em formação"))
		return
	if not divs.has(division):
		division = divs[0]
	var items := []
	for div: String in divs:
		items.append([div, Matchmaker.division_short(div)])
	c.add_child(UIKit.scroll_tabs(items, division, func(k: String):
		division = k
		_open("titulos")))
	if league == "cont":
		for confed: String in DataDB.mma().continental:
			var f := Promotions.cont_champ(w, confed, division)
			c.add_child(UIKit.section_header(Promotions.circuit_name(confed)))
			if f != null:
				c.add_child(_athlete(w, f, "Cinturão"))
			else:
				c.add_child(UIKit.label("Cinturão vago", "Small"))
		return
	if league in Leagues.KINDS and not w.leagues.has(league):
		c.add_child(UIKit.state_block("empty", "Elenco em formação", "Avance a semana para conhecer o elenco da " + Leagues.short_of(league) + "."))
		return
	if league == "vfl":
		_bracket(w, c)
		return
	var zen := league == "zen"
	var holder := Leagues.champion(w, league, division) if zen else w.fighter(w.champions.get(division, -1))
	c.add_child(UIKit.section_header("Cinturão  /  " + Matchmaker.division_title(division)))
	if holder != null:
		c.add_child(_athlete(w, holder, "Campeã" if holder.is_female() else "Campeão"))
	else:
		c.add_child(UIKit.label("Cinturão vago", "H3"))
	var interim := Titles.interim_of(w, division) if not zen else null
	if interim != null:
		c.add_child(_athlete(w, interim, "Interina" if interim.is_female() else "Interino"))
	var queued := Leagues.zen_order(w, division) if zen else Rankings.title_queue(w, division)
	var priority := -1
	if w.is_president() and not zen:
		priority = Org.Eliminators.priority(w, division)
		if priority >= 0:
			queued.erase(w.fighter(priority))
			queued.push_front(w.fighter(priority))
		c.add_child(UIKit.button("Gerir divisão", "GhostButton", UIManager.push.bind("org", {"div": division})))
	var booked := Titles.booked(w, division) if not zen else null
	if zen:
		for f: Fighter in queued:
			var b := w.bout(f.bout_id)
			if b != null and b.lg == "zen:t":
				booked = b
				break
	if booked != null:
		var ev := w.event(booked.event_id)
		if ev != null:
			c.add_child(UIKit.menu_row("belt", RealOrgs.title_of(w, ev), "%s vs %s  ·  %s" % [w.fighter(booked.a).short_name(), w.fighter(booked.b).short_name(), GameWorld.fight_date_text(ev.week, false)], UIManager.push.bind("event", {"id": ev.id})))
	c.add_child(UIKit.section_header("Fila do título"))
	if zen:
		c.add_child(UIKit.label("Contam a classificação e as três últimas lutas na casa em 12 meses.", "Small", true))
	var position := 0
	for f: Fighter in queued:
		if holder == f or f == interim:
			continue
		position += 1
		var line := String(Leagues.zen_form(w, f).form) if zen else Rankings.claim_line(Rankings.claim(w, f))
		var status := "Luta marcada" if f.bout_id >= 0 else ("Em recuperação" if not Matchmaker.bookable(w, f) else "")
		if priority == f.id:
			status = "Prioridade pelo título"
		var detail := status if status != "" else f.record_text()
		if line != "":
			detail += "  ·  " + line
		c.add_child(_athlete(w, f, "%dº" % position, detail))
	if position == 0:
		c.add_child(UIKit.label("Sem desafiante definido", "Small"))


func _bracket(w: GameWorld, c: VBoxContainer) -> void:
	var s := Leagues.season(w)
	var bracket: Dictionary = s.get("b", {}).get(division, {})
	var champion := Leagues.champion(w, "vfl", division)
	var winner := w.fighter(bracket.get("ch", -1))
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(UIKit.colored("%s  /  %d" % [Leagues.short_of("vfl"), s.get("y", w.year())], UIColors.GOLD, "Caps"))
		v.add_child(UIKit.label(Matchmaker.division_title(division), "H2", true))
		v.add_child(UIKit.kv("Prêmio pelo título", Fmt.money(Leagues.prize(w)), UIColors.GOLD))))
	if winner != null or champion != null:
		c.add_child(_athlete(w, winner if winner != null else champion, "Título" if winner != null else "Atual"))
	if bracket.is_empty():
		c.add_child(UIKit.section_header("Candidatos à temporada"))
		for f: Fighter in Leagues.roster(w, "vfl", division):
			if w.age_of(f) <= 38:
				c.add_child(_athlete(w, f))
		return
	for key: String in ["f", "sf", "qf"]:
		var matches: Array = bracket.get(key, [])
		if key == "qf" and matches.is_empty():
			matches = Leagues._pairs(bracket.get("q", []))
		if matches.is_empty():
			continue
		var date := Circuit.stage_date(w, int(s.get("y", w.year())), division, key)
		c.add_child(UIKit.section_header(Leagues.STAGE_NAMES[key] + ("  ·  " + date if date != "" else "")))
		var rows := []
		for pair: Dictionary in matches:
			var a := w.fighter(pair.a)
			var b := w.fighter(pair.b)
			var win := w.fighter(pair.w)
			var bout := w.bout(pair.get("bt", -1))
			if a == null and b == null:
				continue
			var title := "%s  vs  %s" % [a.short_name() if a != null else "—", b.short_name() if b != null else "—"]
			var detail := "Aguardando confirmação"
			var cb := UIManager.push.bind("fighter", {"id": a.id if a != null else b.id})
			if bout != null and w.event(bout.event_id) != null and bout.status != "cancelada":
				cb = UIManager.push.bind("event", Tournament.card_route(w.event(bout.event_id), bout))
				detail = GameWorld.fight_date_text(bout.week)
			if win != null:
				detail = ("Título  ·  " if key == "f" else "Avança  ·  ") + win.display_name()
				cb = UIManager.push.bind("fighter", {"id": win.id})
			rows.append(UIKit.menu_row("trophy" if win != null else "clock", title, detail, cb))
		if not rows.is_empty():
			c.add_child(UIKit.menu_group(rows))
