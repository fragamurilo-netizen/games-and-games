extends BaseScreen
## A secretaria da organização acessa o matchmaker. A academia tem uma
## agenda sem contratação e a delegação depende de ter um assistente.
const CoachUI := preload("res://scripts/ui/coaching_ui.gd")
const Desk := preload("res://scripts/systems/assistant_desk.gd")

const Review := preload("res://scripts/systems/weekly_review.gd")
const ReviewKit := preload("res://scripts/ui/components/weekly_review_kit.gd")
const ReviewList := preload("res://scripts/ui/components/progressive_roster.gd")

var _review_group := "all"
var _page := "week"
var _selected := {}
var _event := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Assistente")
	_page = String(p.get("page", "week"))


func _select(page: String) -> void:
	_page = page
	refresh()
	scroll_to_top()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var pres := w.is_president()
	var s := Desk.secretary(w)
	screen_subtitle = w.league_name() if pres else w.user_team().name
	UIManager.refresh_chrome()
	var c := reset()
	var tabs := [["week", I18n.t("Agenda")], ["review", I18n.t("Atletas")]]
	if not s.is_empty():
		tabs.append(["tasks", I18n.t("Delegar")])
	if not pres:
		tabs.append(["market", I18n.t("Equipe") if not s.is_empty() else I18n.t("Contratar")])
	if not s.is_empty() or not Assistant.recent(w, 1).is_empty():
		tabs.append(["log", I18n.t("Diário")])
	if not tabs.any(func(tab: Array): return tab[0] == _page):
		_page = "week"
	c.add_child(UIKit.scroll_tabs(tabs, _page, _select))
	match _page:
		"review":
			_review(w, c)
			return
		"market":
			_market(w, s, c)
		"tasks":
			if pres:
				_cards(w, c)
			else:
				c.add_child(_areas(w, s))
		"log":
			var logbox := _log(w)
			if logbox != null:
				c.add_child(logbox)
			else:
				c.add_child(UIKit.state_block("empty", I18n.t("Nenhuma tarefa concluída")))
		_:
			_week(w, s, c)
	columnize(c, 1, 2)


func _review(w: GameWorld, c: VBoxContainer) -> void:
	var title := I18n.t("Equipe · compromissos e recuperação")
	if w.is_president():
		title = I18n.t("Cards de até %d semanas, contratos e cinturões") % Desk.horizon(w)
	c.add_child(UIKit.label(title, "Small", true))
	var filters := [["all", I18n.t("Todas")], ["health", I18n.t("Saúde")],
			["contract", I18n.t("Contratos")], ["sport", I18n.t("Competição")]]
	c.add_child(UIKit.scroll_tabs(filters, _review_group, func(key: String):
		_review_group = key
		refresh()
		scroll_to_top()))
	var rows := Review.watch(w, _review_group)
	if rows.is_empty():
		c.add_child(UIKit.state_block("empty", I18n.t("Sem pendências neste filtro")))
		return
	c.add_child(UIKit.section_header(I18n.t("Prioridades por atleta · %d") % rows.size()))
	var page := ReviewList.new()
	c.add_child(page)
	page.start(scroll(), UIKit.vbox(UITokens.S2), rows.size(), func(list: Container, i: int):
		list.add_child(ReviewKit.line(w, rows[i])))


func _market(w: GameWorld, s: Dictionary, c: VBoxContainer) -> void:
	StaffMarket.ensure_assistants(w)
	if not s.is_empty():
		c.add_child(_profile(w, s, true))
		c.add_child(CoachUI.course_control(w, s, refresh))
	c.add_child(UIKit.section_header(I18n.t("Outros nomes no mercado") if not s.is_empty() else I18n.t("Candidatos")))
	for cand: Dictionary in w.staff_market:
		if String(cand.role) == "assistente":
			c.add_child(_candidate(w, cand, not s.is_empty()))
	if not s.is_empty():
		var sid := int(s.id)
		c.add_child(UIKit.button(I18n.t("Dispensar"), "GhostButton", func():
			UIManager.confirm(I18n.t("Dispensar %s?") % s.name, CoachUI.exit_terms(s), I18n.t("Dispensar"), func():
				StaffMarket.fire(w, sid)
				GameManager.save_now()
				UIManager.refresh_chrome()
				refresh())))


func _week(w: GameWorld, s: Dictionary, c: VBoxContainer) -> void:
	var items := Desk.agenda(w)
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		var line := UIKit.hbox(14)
		if not s.is_empty():
			var face := FightKit.staff_portrait(s, 128, w.user_team().color1)
			face.cutout = true
			line.add_child(face)
		else:
			var badge := TeamBadge.new()
			badge.team = w.user_team()
			badge.custom_minimum_size = Vector2(98, 98)
			line.add_child(badge)
		var titles := UIKit.vbox(3)
		titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		titles.add_child(UIKit.label(I18n.t("Semana de %s") % GameWorld.week_short(w.week), "Caps"))
		var title := String(s.get("name", w.user_team().name))
		titles.add_child(UIKit.fit_font(UIKit.label(title, "Section"), 22))
		var caption := I18n.t("Agenda da academia")
		if w.is_president():
			caption = I18n.t("Presidência · Matchmaker") if w.delegate_cards else I18n.t("Presidência · Cards manuais")
		elif not s.is_empty():
			caption = I18n.t("Delegação · %d/%d áreas") % [Assistant.count_on(w), Assistant.AREAS.size()]
		titles.add_child(UIKit.label(caption, "Small", true))
		line.add_child(titles)
		v.add_child(line)))
	if not items.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Ações da semana")))
		var rows := []
		for item: Dictionary in items:
			var f := w.fighter(item.fid)
			var cb := _open.bind(w, item)
			if f != null:
				rows.append(CoachUI._person(FightKit.portrait(w, f, 76), item.title, item.detail, "", cb))
			elif item.route == "group":
				rows.append(CoachUI._person(FightKit.staff_portrait(item.args, 76, w.user_team().color1), item.title, item.detail, "", cb))
			else:
				var icon := String({"delegate": "list", "night": "play", "venue": "globe", "titles": "belt", "tv": "play", "market": "users", "season": "star"}.get(item.route, "user"))
				rows.append(UIKit.menu_row(icon, item.title, item.detail, cb))
		c.add_child(UIKit.menu_group(rows))
	if w.is_president():
		_pitch_card(w, c)
		_schedule(w, c)
	else:
		var adv := _advice(w, items)
		if adv != null:
			c.add_child(adv)


func _open(w: GameWorld, item: Dictionary) -> void:
	match String(item.route):
		"group": CoachUI.group_plan(w, item.args, refresh)
		"market_staff": _select("market")
		"delegate": _select("tasks")
		"incident": WeekKit.open_incident(w, item.args, refresh)
		"titles", "market": UIManager.switch_area(item.route)
		_: UIManager.push(item.route, item.args)


func _schedule(w: GameWorld, c: VBoxContainer) -> void:
	var upcoming := Org.upcoming_events(w)
	if upcoming.is_empty():
		return
	c.add_child(UIKit.section_header(I18n.t("Calendário"), I18n.t("Eventos"), func(): UIManager.switch_area("events")))
	var rows := []
	for ev: FightEvent in upcoming.slice(0, 4):
		var count := Org.event_bouts(w, ev).size()
		var line := UIKit.vbox(5)
		var tag := UIKit.hbox(8)
		var name_label := UIKit.fit_font(UIKit.label(ev.name, "H3"), 18)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tag.add_child(name_label)
		tag.add_child(UIKit.label("%d/%d" % [count, ev.slots], "Caps"))
		line.add_child(tag)
		line.add_child(UIKit.bar(count, ev.slots, UIColors.GREEN if count == ev.slots else UIColors.ACCENT, 7))
		line.add_child(UIKit.label("%s · %s" % [GameWorld.week_short(ev.week), ev.city], "Small"))
		rows.append(UIKit.tap_row(line, func(): UIManager.push("org_event", {"id": ev.id})))
	c.add_child(UIKit.menu_group(rows))


func _horizon(w: GameWorld, value: String) -> void:
	w.assist.horizon = int(value)
	_selected.clear()
	GameManager.save_now()
	refresh()


func _cards(w: GameWorld, c: VBoxContainer) -> void:
	var block := UIKit.card("Card", 6)
	var recurring := CheckButton.new()
	recurring.text = I18n.t("Completar automaticamente")
	recurring.button_pressed = w.delegate_cards
	recurring.custom_minimum_size.y = UITokens.H_ROW
	recurring.toggled.connect(func(value: bool):
		w.delegate_cards = value
		GameManager.save_now())
	block.add_child(recurring)
	block.add_child(UIKit.label(I18n.t("Vagas a %d semanas do evento. Cinturões vagos há %d semanas também entram na agenda.") % [Org.DELEGATE_WEEKS, Org.VACANT_WEEKS], "Small", true))
	c.add_child(UIKit.card_panel(block))
	c.add_child(UIKit.section_header(I18n.t("Completar agora")))
	c.add_child(UIKit.segment([["4", I18n.t("4 sem.")], ["8", I18n.t("8 sem.")], ["12", I18n.t("12 sem.")]], str(Desk.horizon(w)), func(key: String): _horizon(w, key)))
	var open := Desk.open_cards(w)
	if open.is_empty():
		c.add_child(UIKit.state_block("empty", I18n.t("Nenhuma vaga nesse período")))
		return
	var panel := UIKit.card("Card", 12)
	var action := UIKit.button("", "InkButton", _confirm_cards.bind(w))
	var update := func():
		var total := 0
		for n: int in _selected.values():
			total += n
		action.disabled = total == 0
		action.text = (I18n.t("Preencher · %s") % Fmt.plural(total, "vaga", "vagas") if total else I18n.t("Selecione os eventos")).to_upper()
	var valid := {}
	for item: Dictionary in open:
		var ev: FightEvent = item.event
		var vacancies := int(item.open)
		var line := UIKit.hbox(8)
		var name_box := CoachUI._name_line(ev.name, "%s · %s" % [GameWorld.week_short(ev.week), ev.city])
		name_box.add_child(UIKit.bar(ev.slots - vacancies, ev.slots, UIColors.ACCENT, 7))
		line.add_child(name_box)
		line.add_child(UIKit.label(Fmt.plural(vacancies, "vaga", "vagas"), "Caps"))
		var sw := CheckBox.new()
		if int(_selected.get(ev.id, 0)) == vacancies:
			valid[ev.id] = vacancies
			sw.button_pressed = true
		sw.toggled.connect(func(value: bool):
			if value:
				_selected[ev.id] = vacancies
			else:
				_selected.erase(ev.id)
			update.call())
		line.add_child(sw)
		panel.add_child(line)
	_selected = valid
	update.call()
	panel.add_child(action)
	c.add_child(UIKit.card_panel(panel))


func _confirm_cards(w: GameWorld) -> void:
	var request := _selected.duplicate()
	var count := Fmt.plural(request.size(), "evento", "eventos")
	UIManager.confirm(I18n.t("Completar os cards?"), I18n.t("O matchmaker fecha lutas pela tabela em %s, sem alterar as já marcadas.") % count, I18n.t("Completar"), func():
		var result := Desk.fill(w, request)
		_selected.clear()
		if result.error != "":
			UIManager.toast(result.error, UIColors.ORANGE)
		else:
			GameManager.save_now()
			UIManager.toast(I18n.t("Lutas confirmadas · %d") % result.n)
		refresh())


## Rosto, nome, idade, salário, os cinco atributos e o jeito dele.
func _profile(w: GameWorld, s: Dictionary, mine: bool) -> Control:
	var t := w.user_team()
	var card := UIKit.card("CardHighlight" if mine else "Card", UITokens.S2)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(FightKit.staff_portrait(s, 96 if mine else 72, t.color1))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	top.add_child(UIKit.flag(String(s.get("nation", "BRA")), 30))
	var n := UIKit.label(String(s["name"]), "H3")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	v.add_child(top)
	v.add_child(UIKit.label("%d anos · %s/sem" % [int(s["age"]), Fmt.money(float(s["wage"]))], "Small"))
	var bw := Assistant.best_worst(s)
	v.add_child(UIKit.colored("Forte em " + String(Assistant.ATTR_NAMES[bw[0]]).to_lower(), UIColors.GREEN, "Caps"))
	v.add_child(UIKit.colored("Fraco em " + String(Assistant.ATTR_NAMES[bw[1]]).to_lower(), UIColors.RED, "Caps"))
	h.add_child(v)
	card.add_child(h)
	var at := Assistant.attrs_of(s)
	for k: String in Assistant.ATTRS:
		card.add_child(_attr_row(String(Assistant.ATTR_NAMES[k]), int(at[k])))
	return UIKit.card_panel(card)


func _attr_row(name: String, v: int) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var l := UIKit.label(name, "Small")
	l.custom_minimum_size.x = 210
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	var col := UIColors.GREEN if v >= 70 else (UIColors.GOLD if v >= 45 else UIColors.RED)
	var b := UIKit.bar(float(v), 100.0, col, 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	var n := UIKit.label(str(v), "Caps")
	n.custom_minimum_size.x = 44
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return h


## Um interruptor por área, com o atributo que manda nela.
func _areas(w: GameWorld, s: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var tl := UIKit.label(I18n.t("Toda semana"), "Section")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	var all_on := Assistant.count_on(w) == Assistant.AREAS.size()
	var flip := UIKit.button("Retomar tudo" if all_on else "Delegar tudo", "GhostButton", func():
		Assistant.set_all(w, not all_on)
		GameManager.save_now()
		refresh())
	head.add_child(flip)
	card.add_child(head)
	var at := Assistant.attrs_of(s)
	for a: Array in Assistant.AREAS:
		var key := String(a[0])
		var h := UIKit.hbox(UITokens.S2)
		h.custom_minimum_size.y = UITokens.H_ROW
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(UIKit.label(String(a[1]), "H3"))
		var av := int(at[String(a[2])])
		v.add_child(UIKit.colored("%s %d" % [String(Assistant.ATTR_NAMES[String(a[2])]), av], UIColors.GREEN if av >= 70 else (UIColors.GOLD if av >= 45 else UIColors.RED), "Caps"))
		h.add_child(v)
		if Desk.once_allowed(w, key):
			var btn := UIKit.button(I18n.t("Uma vez"), "GhostButton", _once.bind(w, key))
			btn.custom_minimum_size.y = UITokens.H_BUTTON_SM
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(btn)
		var sw := CheckButton.new()
		sw.button_pressed = Assistant.on(w, key)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.toggled.connect(func(on: bool):
			Assistant.set_area(w, key, on)
			GameManager.save_now()
			refresh.call_deferred())
		h.add_child(sw)
		card.add_child(h)
	return UIKit.card_panel(card)


func _once(w: GameWorld, area: String) -> void:
	var terms := {
		"propostas": I18n.t("O assistente pode aceitar ou recusar lutas e lançar desafios."),
		"contratos": I18n.t("O assistente pode renovar contratos por você."),
		"contratacoes": I18n.t("O assistente pode assinar com novos atletas e assumir os custos."),
		"camp": I18n.t("O assistente pode alterar a carga e assumir despesas de camp."),
		"imprensa": I18n.t("O assistente pode responder pela equipe na imprensa."),
		"conversas": I18n.t("O assistente conversa agora com atletas desmotivados."),
		"academia": I18n.t("O assistente pode gastar com contratações e obras."),
		"negocios": I18n.t("O assistente pode mudar preços e investir em turmas ou lojas."),
	}
	var text := String(terms[area]) + " " + I18n.t("A delegação semanal fica como está.")
	UIManager.confirm(I18n.t("%s · uma vez") % I18n.t(Assistant.area_name(area)), text, I18n.t("Resolver agora"), func():
		if Desk.once(w, area):
			GameManager.save_now()
			_select("log"))


## O que ele recomenda nas áreas que continuam com o jogador (cada linha leva ao lugar certo).
func _advice(w: GameWorld, items: Array) -> Control:
	var lst := Assistant.advice(w, 8).filter(func(tip: Dictionary):
		if tip.act == "fighter":
			return not items.any(func(it: Dictionary): return it.fid == int(tip.arg.id))
		return tip.act != "offer").slice(0, 3)
	if lst.is_empty():
		return null
	var card := UIKit.card("CardHighlight", UITokens.S1)
	card.add_child(UIKit.label("Recomendações", "Section"))
	for a: Dictionary in lst:
		var act := String(a["act"])
		var arg: Dictionary = a["arg"]
		var row := UIKit.hbox(8)
		var l := UIKit.label(String(a["t"]), "Body", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if act != "":
			var ic := UIKit.icon_rect("forward", 18, UIColors.DIM)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ic)
		var cb := Callable()
		if act != "":
			cb = func(): _go(act, arg)
		card.add_child(UIKit.tap_row(row, cb))
	return UIKit.card_panel(card)


static func _go(act: String, arg: Dictionary) -> void:
	match act:
		"offer":
			UIManager.push("offer", {"id": int(arg["id"])})
		"fighter":
			UIManager.push("fighter", {"id": int(arg["id"])})
		"gym":
			UIManager.switch_area("gym")
		"market":
			UIManager.switch_area("market")


func _log(w: GameWorld) -> Control:
	var lst := Assistant.recent(w, 14)
	if lst.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Diário", "Section"))
	for e: Dictionary in lst:
		card.add_child(entry(w, e))
	return UIKit.card_panel(card)


## Uma anotação: a área e a semana em cima, o que ele fez embaixo.
static func entry(w: GameWorld, e: Dictionary) -> Control:
	var v := UIKit.vbox(0)
	var area := String(e.get("a", ""))
	var wk := int(e["wk"])
	var when := "Esta semana" if wk == w.week else "Semana de " + GameWorld.week_short(wk)
	var top := UIKit.hbox(8)
	if area != "":
		top.add_child(UIKit.kicker(Assistant.area_name(area), UIColors.GOLD))
	var wl := UIKit.label(when, "Caps")
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(wl)
	v.add_child(top)
	var k := int(e.get("k", 0))
	v.add_child(UIKit.colored(String(e["t"]), UIColors.RED if k < 0 else UIColors.TEXT, "Body", true))
	return v


## Candidato do mercado: o perfil e o botão de contratar (ou trocar pelo atual).
func _candidate(w: GameWorld, cand: Dictionary, swap: bool) -> Control:
	var box := UIKit.vbox(UITokens.S1)
	box.add_child(_profile(w, cand, false))
	var cur := Assistant.who(w)
	var b := UIKit.button("Trocar por %s" % String(cand["name"]).split(" ")[0] if swap else "Contratar", "InkButton" if not swap else "GhostButton", func():
		var body := "Salário de %s por semana." % Fmt.money(float(cand["wage"]))
		if swap:
			body = "%s %s" % [CoachUI.exit_terms(cur), body]
		UIManager.confirm("Contratar %s?" % String(cand["name"]), body, "Contratar", func():
			var keep: Dictionary = (w.assist.get("areas", {}) as Dictionary).duplicate() if swap else {}
			var err := StaffMarket.replace_member(w, cur, cand)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				# Quem chega herda as áreas que já estavam delegadas.
				w.assist["areas"] = keep
				Assistant.run(w)
				_page = "tasks"
				Sfx.play("sign", -4.0)
				UIManager.toast("%s contratado." % String(cand["name"]), UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh()))
	box.add_child(b)
	return box


func _pitch_card(w: GameWorld, c: VBoxContainer) -> void:
	var gaps := Desk.open_cards(w)
	if gaps.is_empty():
		return
	var current: FightEvent = gaps[0].event
	if gaps.size() > 1:
		for g: Dictionary in gaps:
			if g.event.id == _event:
				current = g.event
				break
	var plans := Desk.pitches(w, current)
	var box := UIKit.card("Card", 9)
	var line := UIKit.hbox(10)
	var head := CoachUI._name_line(current.name, "%s · %s" % [GameWorld.week_short(current.week), current.city])
	line.add_child(head)
	if gaps.size() > 1:
		var choose := UIKit.button(I18n.t("Evento"), "GhostButton", func():
			var list := UIKit.vbox(10)
			list.add_child(CoachUI._heading(I18n.t("Próximas vagas")))
			for card: Dictionary in gaps:
				var ev: FightEvent = card.event
				list.add_child(UIKit.menu_row("list", ev.name, "%s · %s" % [ev.city, GameWorld.week_short(ev.week)], func():
					UIManager.close_modal()
					_event = ev.id
					refresh()))
			UIManager.show_modal(list, true))
		choose.custom_minimum_size.y = UITokens.H_BUTTON_SM
		line.add_child(choose)
	box.add_child(line)
	if plans.is_empty():
		box.add_child(UIKit.button(I18n.t("Escolher os atletas"), "InkButton", func(): UIManager.push("book", {"event": current.id})))
	else:
		var tabs := []
		var labels := {"heat": I18n.t("Apelo"), "chance": I18n.t("Aceite"), "cost": I18n.t("Custo")}
		for plan: Dictionary in plans:
			tabs.append([plan.mode, labels[plan.mode]])
		var proposal := UIKit.vbox(10)
		var show_plan := func(key: String):
			UIKit.clear(proposal)
			for plan: Dictionary in plans:
				if key != plan.mode:
					continue
				var div := Matchmaker.division_title(plan.a.division)
				proposal.add_child(UIKit.label(I18n.t("Cinturão · %s") % div if plan.title else div, "Caps", true))
				proposal.add_child(FightKit.faceoff(w, plan.a, plan.b, 92))
				proposal.add_child(UIKit.kv(I18n.t("Bolsas de presença"), Fmt.money(plan.cost)))
				proposal.add_child(UIKit.kv(I18n.t("Aceite pela tabela"), Signing.chance_label(plan.chance)))
				proposal.add_child(UIKit.bar(float(plan.heat), 100, UIColors.ACCENT, 8))
				proposal.add_child(UIKit.button(I18n.t("Negociar a luta"), "InkButton", _pitch.bind(w, plan)))
		if tabs.size() > 1:
			box.add_child(UIKit.tabs(tabs, tabs[0][0], show_plan))
		box.add_child(proposal)
		show_plan.call(tabs[0][0])
	c.add_child(UIKit.section_header(I18n.t("Sugestões do matchmaker")))
	c.add_child(UIKit.card_panel(box))


func _pitch(w: GameWorld, plan: Dictionary) -> void:
	var ev: FightEvent = plan.event
	var reason := Org.book_reason(w, ev, plan.a, plan.b)
	if reason != "":
		UIManager.toast(reason, UIColors.ORANGE)
		refresh()
		return
	UIManager.push("book", {"event": ev.id, "a": plan.a.id})
	UIManager.current().call_deferred("_offer_sheet", w, ev, plan.a, plan.b)
