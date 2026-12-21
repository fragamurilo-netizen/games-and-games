extends "res://scripts/ui/screens/hub_screen.gd"
## Mesa de carreira para tela larga. A prioridade segue as mesmas regras do
## fechamento de semana. O boletim completo continua acessível em ambos os papéis.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1640
	intro_enabled = false


func refresh() -> void:
	var w := world()
	if w == null:
		return
	TutorialKit.sync(w)
	Inbox.scan(w)
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", 15)
	var t := w.user_team()
	var president := w.is_president()
	var mine := [] if president else w.user_fighters()
	var pending := [] if president else Career.pending_user_bouts(w)
	var night := Org.night_this_week(w) if president else null
	var events := Org.upcoming_events(w) if president else []
	var compact := UILayout.viewport.y < 820
	var title := UIKit.hbox(18)
	var crest := TeamBadge.new()
	crest.team = t
	crest.custom_minimum_size = Vector2(64, 64) if compact else Vector2(80, 80)
	title.add_child(crest)
	var name_box := UIKit.vbox(-3)
	name_box.size_flags_horizontal = Kit.WIDE
	var role := Org.president(w).to_upper() if president else I18n.t("EMPRESÁRIO")
	name_box.add_child(Kit.line(role + "   /   " + t.city.to_upper(), 18, Kit.MUTED, false, 1))
	name_box.add_child(Kit.fitted(t.name.to_upper(), 42 if compact else 50))
	title.add_child(name_box)
	title.add_child(_stat(str(roundi(t.reputation)), I18n.t("Prestígio") if president else I18n.t("Reputação")))
	title.add_child(_stat(str(events.size()) if president else str(mine.size()), I18n.t("Noites") if president else I18n.t("Atletas")))
	var balance := Career.weekly_net(w) if not president else 0.0
	if president:
		title.add_child(_stat(str(w.champions.values().filter(func(id: int): return id >= 0).size()), I18n.t("Campeões")))
	else:
		title.add_child(_stat(("+" if balance > 0 else "") + Fmt.money(balance), I18n.t("Saldo semanal")))
	c.add_child(title)
	var split := UIKit.hbox(18)
	var hero := _hero(w, mine, pending, night, events)
	hero.size_flags_horizontal = Kit.WIDE
	hero.size_flags_stretch_ratio = 1.6
	hero.custom_minimum_size.y = 336 if compact else clampf(UILayout.viewport.y * 0.51, 390, 520)
	split.add_child(hero)
	var agenda := _tasks(w, compact)
	agenda.size_flags_horizontal = Kit.WIDE
	split.add_child(agenda)
	c.add_child(split)
	var links := UIKit.hbox(3)
	if president:
		links.add_child(_link_pc(I18n.t("Eventos"), Fmt.plural(events.size(), "evento agendado", "eventos agendados"), "clock", UIManager.switch_area.bind("events")))
		if w.plays_ufc() and Promotions.expanded(w):
			links.add_child(_link_pc(I18n.t("Mercado UFC"), I18n.t("Buscar talentos"), "search", UIManager.push.bind("talentos", {"ufc":true})))
			links.add_child(_link_pc(I18n.t("Lendas"), I18n.t("Conversar sobre retorno"), "medal", UIManager.push.bind("talentos", {"view":"ufc", "focus":"legends"})))
	else:
		links.add_child(_link_pc(I18n.t("Mercado"), I18n.t("Procurar reforços"), "users", UIManager.switch_area.bind("market")))
	links.add_child(_link_pc(I18n.t("Circuito mundial"), I18n.t("Ligas e competições"), "globe", UIManager.push.bind("circuito")))
	links.add_child(_link_pc(I18n.t("Assistente"), I18n.t("Delegar decisões"), "tactics", UIManager.push.bind("assistant")))
	links.add_child(_link_pc(I18n.t("CagePulse TV"), I18n.t("Lutas e especiais"), "play", UIManager.push.bind("highlights")))
	c.add_child(Kit.panel(links, Kit.PANEL))
	_actions_pc(w, pending, night)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)
	if not mine.is_empty():
		Portraits.prewarm(w, mine.slice(0, 6))


func _link_pc(title: String, detail: String, icon: String, go: Callable) -> Button:
	var b := Kit.button("", go)
	b.accessibility_name = title
	b.accessibility_description = detail
	b.size_flags_horizontal = Kit.WIDE
	b.custom_minimum_size.y = 72 if UILayout.viewport.y < 820 else 86
	var body := UIKit.hbox(16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 20
	body.offset_right = -14
	var symbol := UIKit.icon_rect(icon, 31, Kit.WHITE)
	symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(symbol)
	var lines := UIKit.vbox(-3)
	lines.size_flags_horizontal = Kit.WIDE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(Kit.fitted(title.to_upper(), 28))
	b.tooltip_text = detail
	body.add_child(lines)
	b.add_child(body)
	return b


func _stat(value: String, label: String) -> Control:
	var box := UIKit.vbox(-2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = 135
	box.add_child(Kit.line(label.to_upper(), 17, Kit.MUTED, false, 1))
	box.add_child(Kit.line(value, 30))
	return box


func _hero(w: GameWorld, mine: Array, pending: Array, night: FightEvent, events: Array) -> Control:
	var pres := w.is_president()
	var event := night
	if event == null and not events.is_empty():
		event = events[0]
	var bout: Bout = pending[0] if not pending.is_empty() else null
	if not pres and bout == null:
		for f: Fighter in mine:
			var b := Camp.bout_of(w, f)
			if b != null and b.week >= w.week and (bout == null or b.week < bout.week):
				bout = b
	if bout != null:
		event = w.event(bout.event_id)
	var label := I18n.t("TREINAMENTO")
	var title := I18n.t("SUA ACADEMIA")
	var sub := I18n.t("Selecione um atleta para conferir seu treino.")
	var action := I18n.t("Ver equipe")
	var go := UIManager.switch_area.bind("team")
	var image := MenuArt.GYM
	if pres:
		label = I18n.t("ORGANIZAÇÃO")
		title = w.league_name().to_upper()
		sub = I18n.t("Escolha a próxima cidade e monte o card.")
		action = I18n.t("Ver eventos")
		go = UIManager.switch_area.bind("events")
		image = MenuArt.ARENA
	elif mine.is_empty():
		label = I18n.t("MERCADO DE ATLETAS")
		title = I18n.t("MONTE SUA EQUIPE")
		sub = I18n.t("Procure atletas livres para a sua academia.")
		action = I18n.t("Abrir mercado")
		go = UIManager.switch_area.bind("market")
	if event != null:
		image = MenuArt.ARENA if pres else MenuArt.FACEOFF
		var gap := event.week - w.week
		label = I18n.t("NOITE DE LUTA") if gap <= 0 else I18n.t("PRÓXIMA NOITE")
		title = RealOrgs.title_of(w, event, false).to_upper()
		sub = GameWorld.fight_date_text(event.week)
		if not event.city.is_empty() and not title.contains(event.city.to_upper()):
			sub += "   ·   " + event.city
		if pres:
			for match_up: Bout in Card.bouts(w, event):
				if match_up.main_event:
					bout = match_up
					break
			action = I18n.t("Abrir card")
			go = UIManager.push.bind("org_event", {"id": event.id})
		elif bout != null:
			label = I18n.t("LUTA DA SEMANA") if gap <= 0 else I18n.t("PRÓXIMA LUTA")
			if gap > 0:
				action = I18n.t("Preparar luta")
				var fid := bout.a if w.is_user_fighter(w.fighter(bout.a)) else bout.b
				go = UIManager.push.bind("fighter", {"id": fid, "tab": "treino"})
			else:
				action = I18n.t("Abrir plano de luta")
				go = UIManager.push.bind("fight_plan", {"bout": bout.id})
	var art := Control.new()
	art.clip_contents = true
	MenuArt.photo(art, image, Color(0.91, 0.91, 0.96))
	Kit.gradient(art, Color("#06070910"), Color("#040509F5"), false)
	Kit.gradient(art, Color("#06070998"), Color("#06070900"))
	var group := UIKit.hbox(16)
	group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	group.offset_left = 26
	group.offset_top = 24
	group.offset_bottom = -24
	group.offset_right = -26
	art.add_child(group)
	var text := UIKit.vbox(0)
	text.size_flags_horizontal = Kit.WIDE
	group.add_child(text)
	var can_show := bout != null and w.fighter(bout.a) != null and w.fighter(bout.b) != null
	var small := UILayout.viewport.y < 820 or UILayout.viewport.x < 1400
	text.add_child(Kit.fitted(label, 19, Color("#D5DBEB"), false))
	text.add_child(UIKit.spacer())
	var card_name := title.get_slice(" · ", 0)
	text.add_child(Kit.fitted(card_name, 46 if small else 56))
	if card_name != title:
		text.add_child(Kit.fitted(title.trim_prefix(card_name + " · "), 35 if small else 40))
	text.add_child(Kit.fitted(sub, 21, Kit.WHITE, false))
	if can_show:
		var weight := Matchmaker.division_short(bout.division)
		if bout.title or bout.interim:
			weight += "   ·   " + (I18n.t("Cinturão") if bout.title else I18n.t("Interino"))
		text.add_child(Kit.fitted(weight, 20, Color("#CCD3E2"), false))
		var pairing := MenuArt.duel(w, bout, 160 if small else clampi(int(UILayout.viewport.x * 0.132), 165, 232))
		pairing.name = "Confronto"
		pairing.size_flags_horizontal = Kit.WIDE
		pairing.size_flags_stretch_ratio = 1.54
		pairing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(pairing)
	text.add_child(UIKit.spacer())
	var cta := Kit.button(action, go, "forward", true, 23)
	cta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cta.name = "PCDefault"
	text.add_child(cta)
	return art


func _tasks(w: GameWorld, compact: bool) -> Control:
	var body := UIKit.vbox(9)
	var heading := UIKit.hbox(6)
	heading.add_child(Kit.fitted(I18n.t("ESTA SEMANA"), 30))
	heading.add_child(Kit.text_button(I18n.t("Boletim completo"), _bulletin, "list", 19))
	body.add_child(heading)
	if Tutorial.active(w):
		var step := Tutorial.current(w)
		var status := UIKit.hbox(8)
		status.add_child(Kit.fitted(I18n.t("PRIMEIROS PASSOS   %d / %d") % [Tutorial.done_count(w) + 1, Tutorial.steps(w).size()], 18, Color("#FF6B75"), false))
		var skip := Kit.text_button(I18n.t("Pular"), _skip_guide, "", 18)
		skip.custom_minimum_size.y = 29
		status.add_child(skip)
		body.add_child(status)
		var go := Kit.button(String(step[1]), TutorialKit._go.bind(w, String(step[4])) if String(step[4]) != "" else _bulletin, "forward", false, 22)
		go.clip_text = true
		go.alignment = HORIZONTAL_ALIGNMENT_LEFT
		body.add_child(go)
	var inbox := Inbox.pending(w)
	var short := compact and Tutorial.active(w)
	var limit := (1 if short else 2) if Tutorial.active(w) else 3
	if inbox.is_empty():
		body.add_child(Kit.fitted(I18n.t("Nenhuma decisão pendente."), 22, Kit.MUTED, false))
	for message: Dictionary in inbox.slice(0, limit):
		var cb := InboxKit.run.bind(w, message, refresh) if String(message["act"]) != "none" else UIManager.push.bind("inbox")
		var summary := InboxKit.event_summary(w, message, cb)
		if summary != null:
			body.add_child(summary)
			continue
		var row := Kit.button("", cb)
		row.accessibility_name = I18n.t(String(message["t"]))
		var subject := Kit.fitted(row.accessibility_name, 19, Kit.WHITE, false)
		subject.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		subject.offset_left = 14
		subject.offset_right = -8
		row.add_child(subject)
		row.tooltip_text = I18n.t(String(message["x"]))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		row.custom_minimum_size.y = 47
		body.add_child(row)
	body.add_child(UIKit.spacer())
	var open := Kit.text_button(I18n.t("Caixa de entrada") + "  (%d)" % inbox.size(), UIManager.push.bind("inbox"), "forward", 19)
	open.custom_minimum_size.y = 36
	open.alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.add_child(open)
	return Kit.panel(body, Color("#14171D"), 18)


func _skip_guide() -> void:
	UIManager.confirm(I18n.t("Pular os primeiros passos?"), "", I18n.t("Pular"), func():
		Tutorial.skip(world())
		GameManager.save_now()
		refresh())


func _bulletin() -> void:
	UIManager.push("hub", {"painel_completo": true})


func _actions_pc(w: GameWorld, pending: Array, night: FightEvent) -> void:
	var row := UIKit.hbox(14)
	row.add_child(Kit.text_button(I18n.t("Seções"), UIManager.push.bind("secoes"), "menu"))
	row.add_child(Kit.text_button(I18n.t("Temporada"), UIManager.push.bind("season"), "medal"))
	row.add_child(Kit.text_button(I18n.t("Mundo"), UIManager.push.bind("hub_world"), "globe") if not w.is_president() else Kit.text_button(I18n.t("Minha liga"), UIManager.switch_area.bind("org"), "shield"))
	row.add_child(UIKit.spacer())
	if night != null:
		var urgent := FightWeek.pending(w, night)
		if urgent.is_empty():
			row.add_child(Kit.button(I18n.t("Ir para a noite"), UIManager.push.bind("night", {"id": night.id}), "play", true))
		else:
			row.add_child(Kit.button(I18n.t("Resolver problemas (%d)") % urgent.size(), WeekKit.open_incident.bind(w, urgent[0], refresh), "bolt", true))
	elif not pending.is_empty():
		var b: Bout = pending[0]
		if Assistant.on(w, "lutas"):
			row.add_child(Kit.button(I18n.t("Avançar semana"), DashKit.close_week.bind(self, false), "fast"))
		else:
			row.add_child(Kit.button(I18n.t("Simular"), _simulate.bind(b), "skip"))
		row.add_child(Kit.button(I18n.t("Ir para a luta"), UIManager.push.bind("fight_plan", {"bout": b.id}), "play", true))
	else:
		if not Tutorial.active(w):
			row.add_child(Kit.button(I18n.t("Adiantar"), DashKit.close_week.bind(self, true), "skip"))
		row.add_child(Kit.button(I18n.t("Avançar semana"), DashKit.close_week.bind(self, false), "fast", true, 25))
	footer().add_child(row)
