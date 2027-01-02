extends BaseScreen
## Duas folhas do mesmo calendário. "Procurar luta" é do empresário: o cartaz da luta que dá para pedir, a data e a bolsa
## numa página só. "Calendário" mostra as noites do mundo inteiro, semana a semana. O cinturão e a chave de cada liga
## moram na página dela (competition_screen.gd).

const Circuit := preload("res://scripts/systems/circuit.gd")
const Tournament := preload("res://scripts/systems/tournament_path.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
const Nights := preload("res://scripts/ui/components/league_nights.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")

var tab := "agenciar"
var mine := -1
var term := "equilibrio"
var scope := "all"
var past := false
## A data escolhida, pela noite e pelo rival.
var _pick := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1700.0
	tab = "agenciar" if String(p.get("tab", "agenciar")) == "agenciar" else "agenda"
	mine = int(p.get("id", -1))
	scope = String(p.get("scope", "all"))
	past = bool(p.get("past", false))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var books := w.role == "empresario"
	if not books:
		tab = "agenda"
	screen_title = I18n.t("Procurar luta" if tab == "agenciar" else "Calendário do mundo")
	screen_subtitle = GameWorld.week_short(w.week)
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	UIManager.refresh_chrome()
	if books:
		sections([["agenciar", "Procurar luta"], ["agenda", "Calendário"]], tab, _open)
	if tab == "agenciar":
		_agency(w, c)
	else:
		_calendar(w)


func _open(key: String) -> void:
	tab = key
	_again()


func _again() -> void:
	set_meta(&"scroll_y", 0)
	refresh()


# --- Procurar luta -----------------------------------------------------------------------

func _agency(w: GameWorld, c: VBoxContainer) -> void:
	var team := w.user_fighters()
	if team.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ninguém na equipe ainda"), "academia"))
		c.add_child(HubKit.tapes([[I18n.t("Abrir mercado"), "PrimaryButton", UIManager.switch_area.bind("market")]]))
		return
	if not team.has(w.fighter(mine)):
		# Quem está livre para lutar vem na frente.
		var free := team.filter(func(x: Fighter) -> bool: return Circuit.blocked(w, x) == "")
		mine = ((free if not free.is_empty() else team)[0] as Fighter).id
	var f := w.fighter(mine)
	var picks := Circuit.dates(w, f)
	var at := 0
	for i in picks.size():
		if _key(picks[i]) == _pick:
			at = i
	var list := OptionList.new()
	if team.size() > 1:
		list.add(OptionRow.pick(I18n.t("Atleta"), team.map(func(x: Fighter) -> Array: return [x.id, x.short_name()]), mine, func(id: int):
			mine = id
			_pick = ""
			_again()))
	var booked := w.bout(f.bout_id)
	if booked != null and w.event(booked.event_id) != null:
		var night := w.event(booked.event_id)
		HubKit.arrange(c, [[HubKit.LOOK, HubKit.poster(w, booked, night, UIManager.push.bind("event", {"id": night.id, "bout": booked.id}))],
			[HubKit.ACT, list], [HubKit.ACT, HubKit.tapes([[I18n.t("Ver preparação"), "InkButton", UIManager.push.bind("fighter", {"id": f.id})]])],
			[HubKit.ACT, _letters(w, f)]])
		return
	if picks.is_empty():
		var why := Circuit.blocked(w, f)
		var alone := AthletePoster.of_athlete(w, f).open(UIManager.push.bind("fighter", {"id": f.id}), f.display_name())
		alone.custom_minimum_size.y = clampf(HubKit.free_height(true), 260.0, 660.0) if HubKit.wide() else content_width() * 0.9
		HubKit.arrange(c, [[HubKit.LOOK, alone], [HubKit.ACT, list],
			[HubKit.ACT, DuelSheet.warn(why if why != "" else I18n.t("Nenhum card com vaga para %s agora. A agenda muda toda semana.") % f.short_name())],
			[HubKit.ACT, _letters(w, f)]])
		return
	var pick: Dictionary = picks[at]
	var ev := w.event(pick.event)
	var opp := w.fighter(pick.opp)
	if picks.size() > 1:
		list.add(OptionRow.pick(I18n.t("Data"), picks.map(func(p: Dictionary) -> Array:
			return [_key(p), "%s, %s" % [GameWorld.fight_date_text(p.week, false), w.fighter(p.opp).short_name()]]), _key(pick), func(key: String):
				_pick = key
				refresh()))
	list.add(OptionRow.pick(I18n.t("Bolsa"), Circuit.TERMS.map(func(t: Array) -> Array: return [t[0], I18n.t(t[1])]), term, func(key: String):
		term = key
		refresh()))
	var q := Circuit.quote(w, pick, term)
	HubKit.arrange(c, [[HubKit.LOOK, _poster(w, f, opp, ev)], [HubKit.ACT, list], [HubKit.ACT, _deal(w, f, opp, q)],
		[HubKit.ACT, HubKit.index([DuelSheet.hype_line(Hype.pair(w, f, opp, false, false, ev.nation)), DuelSheet.compare_line(w, f, opp),
			ProgrammeLine.make(I18n.t("Ver o card"), ev.city, UIManager.push.bind("event", {"id": ev.id}))])],
		[HubKit.ACT, _letters(w, f)]])
	DuelSheet.answers(footer(), [[I18n.t("Propor luta com %s") % opp.short_name(), "PrimaryButton", _send.bind(q)]])


static func _key(pick: Dictionary) -> String:
	return "%d:%d" % [int(pick.event), int(pick.opp)]


func _poster(w: GameWorld, f: Fighter, opp: Fighter, ev: FightEvent) -> Control:
	var p := FightPoster.of_pair(w, f, opp, RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), Matchmaker.division_short(opp.division), OrgLook.of_event(w, ev))
	p.date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
	p.place = ev.city
	return HubKit.sized(p, true).meet()


## O que a luta paga, o que ela mexe e a chance de a outra parte topar.
func _deal(w: GameWorld, f: Fighter, opp: Fighter, q: Dictionary) -> Control:
	var v := UIKit.vbox(10)
	var r := OfferRead.read(w, q)
	var rows := [[I18n.t("Garantido"), Fmt.money(q.show)], [I18n.t("Se vencer"), "+ " + Fmt.money(q.win)],
		[I18n.t("Chance de aceitar"), Signing.chance_label(q.chance), UIColors.GREEN if float(q.chance) >= 0.5 else UIColors.ORANGE],
		[I18n.t("Preparação"), Fmt.plural(r.camp, "semana", "semanas")]]
	if f.is_pro():
		rows.append_array([[I18n.t("Com vitória"), OfferRead.move_text(w, f, r.now, r.win_rank)], [I18n.t("Com derrota"), OfferRead.move_text(w, f, r.now, r.loss_rank)]])
	v.add_child(DuelSheet.facts(rows))
	v.add_child(UIKit.label(I18n.t("Se %s recusar, outro pedido só em seis semanas.") % opp.short_name(), "Small", true))
	return v


## As propostas que já chegaram para este atleta.
func _letters(w: GameWorld, f: Fighter) -> Control:
	var lines: Array = []
	var sets := {}
	for offer: Dictionary in w.offers:
		var ev := w.event(offer.event)
		var opp := w.fighter(offer.opp)
		if int(offer.fighter) != f.id or ev == null or opp == null:
			continue
		var sid := OfferRead.set_of(offer)
		if sid < 0:
			lines.append(ProgrammeLine.make(I18n.t("Proposta: %s") % opp.short_name(), GameWorld.fight_date_text(ev.week, false, ev.weekday()), UIManager.push.bind("offer", {"id": offer.id})))
		elif not sets.has(sid):
			sets[sid] = true
			lines.append(ProgrammeLine.make(I18n.t("Comparar propostas"), f.short_name(), UIManager.push.bind("offer_set", {"set": sid})))
	return HubKit.index(lines) if not lines.is_empty() else null


func _send(q: Dictionary) -> void:
	if tab != "agenciar" or term != q.term or mine != q.fighter:
		return
	var result := Circuit.send(world(), q)
	if result.ok:
		Sfx.play("sign", -4.0)
	GameManager.save_now()
	_pick = ""
	_again()
	UIManager.toast(result.text, UIColors.GREEN if result.ok else UIColors.ORANGE)


# --- Calendário --------------------------------------------------------------------------

func _calendar(w: GameWorld) -> void:
	var cards := Circuit.cards(w, "vfl" if scope == "draw" else scope, past)
	if scope == "draw":
		cards = cards.filter(func(e: FightEvent) -> bool: return Tournament.spotlight(w, e) != null)
	# As noites de uma mesma data saem na mesma folha.
	var weeks: Array = []
	for ev: FightEvent in cards:
		if weeks.is_empty() or (weeks.back()[0] as FightEvent).week != ev.week:
			weeks.append([])
		weeks.back().append(ev)
	var page := beside(Nights.bill(self, w, cards[0]) if UILayout.side_by_side() and not cards.is_empty() else null, 0.92)
	page.add_child(_filters(w))
	if cards.is_empty():
		page.add_child(HubKit.idle(I18n.t("Nenhuma noite nas últimas seis semanas" if past else "Nenhuma noite marcada"), "noite"))
		return
	var list := Progressive.new()
	page.add_child(list)
	list.start(scroll(), UIKit.vbox(UITokens.S3), weeks.size(), func(into: Container, i: int): into.add_child(_week(w, weeks[i])), int(get_meta(&"scroll_y", 0)))


func _filters(w: GameWorld) -> Control:
	var v := OptionList.new()
	v.add(OptionRow.pick(I18n.t("Período"), [[false, I18n.t("Próximas noites")], [true, I18n.t("Resultados")]], past, func(on: bool):
		past = on
		_again()))
	var kinds := [["all", I18n.t("Todas")], ["draw", I18n.t("Mata-mata")], ["2", w.league_short()]]
	for key: String in Leagues.KINDS:
		kinds.append([key, Leagues.short_of(key)])
	kinds.append_array([["1", I18n.t("Continentais")], ["0", I18n.t("Regionais")], ["other", I18n.t("Especiais")]])
	v.add(OptionRow.pick(I18n.t("Ligas"), kinds, scope, func(key: String):
		scope = key
		_again()))
	return v


## Uma data: o dia e as noites dele, a maior primeiro.
func _week(w: GameWorld, nights: Array) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(GameWorld.fight_date_text((nights[0] as FightEvent).week, false)))
	var rows := UIKit.vbox(0)
	for ev: FightEvent in nights:
		rows.add_child(_night(w, ev))
	v.add_child(PaperSheet.of(rows, 0))
	return v


func _night(w: GameWorld, ev: FightEvent) -> Control:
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
	var route := Tournament.card_route(ev, focus) if focus != null else {"id": ev.id}
	if own != null:
		route["bout"] = own.id
	var pending := FightWeek.pending(w, ev)
	if not pending.is_empty():
		route["diary"] = true
	var go := UIManager.push.bind("org_event" if owns_card and not past else "event", route)
	var title := RealOrgs.title_of(w, ev, false).trim_suffix(" · " + ev.city)
	# No celular em pé, o meio da linha só tem lugar para o nome da noite.
	var words := " · ".join([title, ev.city if look != null else "", Fmt.plural(pending.size(), "pendência", "pendências") if not pending.is_empty() else ""].filter(func(x: String) -> bool: return x != "" and (x != ev.city or ev.city not in title)))
	var row: BaseButton
	if b != null and w.fighter(b.a) != null and w.fighter(b.b) != null:
		row = CardBill.Row.new().setup(w, b, func(_b: Bout): go.call(), true, FightPoster.inks(OrgLook.of_event(w, ev))["second"]).about(words)
	else:
		var plain := PaperRow.plain(title, go)
		plain.under = ev.city
		plain.low = I18n.t("Card em montagem")
		row = plain
	row.accessibility_name = RealOrgs.title_of(w, ev)
	if look != null:
		look.follow(row, str(ev.id), Nights.bill.bind(self, w, ev))
	return row
