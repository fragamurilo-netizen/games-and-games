extends VBoxContainer
## Mesa da semana nos dois papéis. As opções usam as mesmas contas e restrições
## de Negócios e Sede e ingressos. Só a confirmação altera a carreira.
var _w: GameWorld
var _goals: Array
var _selected := 0
var _event: FightEvent
var _events: Array
var _previews: Array = []
var _choice := -1
var _reload: Callable
var _preview: VBoxContainer


func setup(w: GameWorld, reload: Callable, goal: String = "", eid: int = -1) -> void:
	_w = w
	_reload = reload
	add_theme_constant_override(&"separation", UITokens.S2)
	_goals = Season.items(w)
	for i in _goals.size():
		if (goal != "" and _goals[i].k == goal) or (goal == "" and not Season.progress(w, _goals[i]).ok):
			_selected = i
			break
	if w.is_president():
		for ev: FightEvent in Org.upcoming_events(w):
			if ev.week <= w.week or ev.done or ev.report.has("sales"):
				continue
			_events.append(ev)
			if _event == null or ev.id == eid:
				_event = ev
	_build()


static func shortcut(w: GameWorld, cb: Callable, active: bool) -> Control:
	var goals := Season.items(w)
	var done := 0
	for item: Dictionary in goals:
		if Season.progress(w, item).ok:
			done += 1
	var head := UIKit.hbox(UITokens.S2)
	head.add_child(UIKit.icon_rect("chart", 30, UIColors.ACCENT))
	var name_l := UIKit.fit_font(UIKit.label(I18n.t("Temporada %d") % w.year(), "Section"), UITokens.F_SMALL)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var value := I18n.t("%d/%d metas") % [done, goals.size()] if not goals.is_empty() else Season.meter_short(w)
	head.add_child(UIKit.label(value, "Meta"))
	head.add_child(UIKit.icon_rect("up" if active else "down", 24, UIColors.ACCENT))
	var box := UIKit.vbox(UITokens.S1)
	box.add_child(head)
	if not goals.is_empty():
		var bars := UIKit.hbox(UITokens.S1)
		for g: Dictionary in goals:
			var p := Season.progress(w, g)
			var bar := UIKit.bar(float(p.frac), 1.0, UIColors.GREEN if p.ok else UIColors.ACCENT, 6)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bars.add_child(bar)
		box.add_child(bars)
	var row := UIKit.tap_row(UIKit.margin(box, 12, 6, 12, 6), cb)
	row.custom_minimum_size.y = UITokens.H_BUTTON
	row.find_child("Tap", true, false).accessibility_name = I18n.t("Decisões da temporada")
	return row


func _build() -> void:
	UIKit.clear(self)
	if Scenarios.active(_w):
		_challenge()
	var panel := UIKit.card("Card", UITokens.S2)
	add_child(UIKit.card_panel(panel))
	if not _goals.is_empty():
		_objective(panel)
	var meter := Season.value_of(_w)
	panel.add_child(UIKit.kv(Season.meter_name(_w), "%d / 100" % roundi(meter), UIColors.GREEN if meter >= 60 else UIColors.ORANGE))
	var reasons := Season.reasons(_w, 1)
	if not reasons.is_empty():
		var last: Array = reasons.front()
		panel.add_child(UIKit.label("%+.1f  ·  %s" % [float(last[1]), last[2]], "Small", true))
	var offer := _opportunity()
	if offer != null:
		panel.add_child(offer)
	if not _w.is_president() or _event != null:
		_budget()
	add_child(UIKit.button(I18n.t("Todas as metas"), "GhostButton", UIManager.push.bind("season"), "trophy"))


func _challenge() -> void:
	var panel := UIKit.card("Card", UITokens.S2)
	add_child(UIKit.card_panel(panel))
	var id := Scenarios.id_of(_w)
	var status := Scenarios.state(_w)
	var title := String(Scenarios.info(id).get("name", ""))
	panel.add_child(UIKit.eyebrow(title, UIColors.GOLD if status == "ok" else UIColors.ACCENT))
	panel.add_child(UIKit.label(Scenarios.line(_w), "Small", true))
	if status != "":
		return
	var start := int(_w.scenario.get("start", _w.week))
	var duration := maxi(1, int(_w.scenario.get("due", _w.week)) - start)
	panel.add_child(UIKit.bar(Scenarios.weeks_left(_w), duration, UIColors.ACCENT, 6))
	var step := Scenarios.checkpoint(_w)
	if id == "promessa":
		var f := _w.fighter(int(_w.scenario.get("fid", -1)))
		if f != null and not f.retired:
			panel.add_child(UIKit.menu_row("glove", f.display_name(), step, UIManager.push.bind("fighter", {"id": f.id})))
			return
	panel.add_child(UIKit.label(step, "Meta", true))


func _objective(panel: VBoxContainer) -> void:
	var goal: Dictionary = _goals[_selected]
	var p := Season.progress(_w, goal)
	var labels := []
	for i in _goals.size():
		labels.append([str(i), I18n.t("Meta %d") % (i + 1)])
	panel.add_child(UIKit.segment(labels, str(_selected), func(key: String):
		_selected = int(key)
		_build()))
	panel.add_child(UIKit.label(String(goal.t), "H3", true))
	var progress := String(p.text)
	if p.hold:
		progress += "  ·  " + I18n.t("Até o fim do ano")
	panel.add_child(UIKit.label(progress, "Small", true))
	panel.add_child(UIKit.bar(p.frac, 1.0, UIColors.GREEN if p.ok else UIColors.ACCENT, 9))
	if p.final:
		panel.add_child(UIKit.colored(I18n.t("Bônus recebido"), UIColors.GREEN, "Meta"))
	else:
		panel.add_child(UIKit.label(Season.reward_text(_w, goal), "Small", true))


func _opportunity() -> Control:
	var key := String(_goals[_selected].k) if not _goals.is_empty() else ""
	if _w.is_president():
		var nights := Org.upcoming_events(_w)
		for ev: FightEvent in nights:
			if ev.done or (key == "ppv" and not ev.ppv):
				continue
			var room := ev.slots - Org.event_bouts(_w, ev).size()
			var info := Fmt.plural(maxi(0, room), "vaga no card", "vagas no card")
			if key in ["crowd", "profit", "ppv", "hot"]:
				var pr := Org.projection(_w, ev)
				if key == "crowd":
					info = I18n.t("Público previsto  ·  %s") % Fmt.thousands(pr.crowd)
				elif key == "profit":
					info = I18n.t("Resultado previsto  ·  %s") % Fmt.money(pr.profit)
				elif key == "ppv":
					info = I18n.t("Compras previstas  ·  %s") % Fmt.thousands(pr.ppv_buys)
				else:
					info = I18n.t("Interesse  ·  %d / 70") % roundi(pr.draw)
			elif room <= 0:
				continue
			return UIKit.menu_row("card", ev.name, info, UIManager.push.bind("org_event", {"id": ev.id}))
		return UIKit.menu_row("list", I18n.t("Agenda da liga"), _w.league_name(), UIManager.switch_area.bind("events"))
	var mine := _w.user_fighters()
	if key == "cash":
		return UIKit.menu_row("money", I18n.t("Negócios"), I18n.t("Caixa  ·  %s") % Fmt.money(_w.user_team().balance), UIManager.push.bind("business"))
	if key == "roster" or mine.is_empty():
		return UIKit.menu_row("users", I18n.t("Buscar reforços"), I18n.t("Na equipe  ·  %d") % mine.size(), UIManager.switch_area.bind("market"))
	var best: Dictionary = {}
	for o: Dictionary in _w.offers:
		if int(o.expires) < _w.week or _w.fighter(o.fighter) == null or _w.fighter(o.opp) == null or _w.event(o.event) == null:
			continue
		if best.is_empty() or _priority(o, key) > _priority(best, key):
			best = o
	if not best.is_empty():
		var title := "%s vs %s" % [_w.fighter(best.fighter).short_name(), _w.fighter(best.opp).short_name()]
		var info := I18n.t("Proposta até %s") % GameWorld.week_short(best.expires)
		var siblings := OfferRead.siblings(_w, best)
		if siblings.size() > 1:
			var label := "%s  ·  %s" % [_w.fighter(best.fighter).short_name(), Fmt.plural(siblings.size(), "proposta", "propostas")]
			return UIKit.menu_row("mail", label, info, UIManager.push.bind("offer_set", {"set": best["set"]}))
		return UIKit.menu_row("mail", title, info, UIManager.push.bind("offer", {"id": best.id}))
	var focus: Fighter = mine.front()
	for f: Fighter in mine:
		if f.bout_id >= 0 and (focus.bout_id < 0 or f.condition < focus.condition):
			focus = f
	if Matchmaker.bookable(_w, focus) and focus.challenge_lock <= _w.week:
		return UIKit.menu_row("glove", focus.display_name(), I18n.t("Escolher um adversário"),
			UIManager.push.bind("rankings", {"challenger": focus.id, "div": focus.division}))
	var hint := I18n.t("Treino  ·  Condição %d%%") % roundi(focus.condition)
	return UIKit.menu_row("glove", focus.display_name(), hint, UIManager.push.bind("fighter", {"id": focus.id, "tab": "treino"}))


## Se duas propostas expirarem juntas, dá destaque à oportunidade
## que melhor atende à meta selecionada.
func _priority(o: Dictionary, key: String) -> float:
	var weight := float(_w.week - int(o.expires))
	match key:
		"title_fights", "defs":
			weight += 0.9 if o.get("title", false) else 0.0
		"purse":
			weight += float(o.show) / (float(o.show) + 10000.0)
		"t2_fights":
			weight += float(_w.event(o.event).tier) * 0.4
		"wins", "pos", "fin", "streak":
			weight += OfferRead.chance(_w.fighter(o.fighter), _w.fighter(o.opp), _w) * 0.9
	return weight


## Cada cenário é calculado uma vez ao abrir o painel. A simulação lê também
## patrocínio local, demanda, produtos e custos da arena, além do preço.
static func options(w: GameWorld, ev: FightEvent) -> Array:
	var out := []
	if w.is_president():
		if ev == null or ev.week <= w.week or ev.closed or ev.done or ev.report.has("sales"):
			return out
		for i in Venue.PRICE_NAMES.size():
			var p := Venue.preview(w, ev, ev.city, ev.nation, ev.venue, i)
			out.append({"name": Venue.PRICE_NAMES[i], "count": p.crowd, "capacity": p.capacity, "revenue": p.gate, "net": p.profit, "price": p.ticket})
	else:
		var keep := Business.price(w)
		var configured := w.biz.has("price")
		for tier: String in Business.PRICE_ORDER:
			Business.set_price(w, tier)
			out.append({"name": Business.PRICES[tier].name, "count": Career.students(w), "capacity": Career.student_capacity(w),
				"revenue": Career.tuition(w), "net": Career.weekly_net(w)})
		if configured:
			Business.set_price(w, keep)
		else:
			w.biz.erase("price")
	return out


func _budget() -> void:
	var box := UIKit.card("Card", UITokens.S2)
	add_child(UIKit.card_panel(box))
	var org := _w.is_president()
	if org:
		var pick := UIKit.hbox(UITokens.S1)
		pick.add_child(UIKit.icon_button("back", _move.bind(-1), I18n.t("Evento anterior")))
		var title := UIKit.fit_font(UIKit.label(_event.name, "Section"), UITokens.F_CAPTION)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pick.add_child(title)
		pick.add_child(UIKit.icon_button("forward", _move.bind(1), I18n.t("Próximo evento")))
		box.add_child(pick)
		box.add_child(UIKit.label("%s  ·  %s" % [_event.city, GameWorld.fight_date_text(_event.week, true, _event.weekday())], "Meta"))
	_previews = options(_w, _event)
	_choice = _current()
	var labels := []
	for i in _previews.size():
		labels.append([str(i), _previews[i].name])
	box.add_child(UIKit.section_header(I18n.t("Ingressos") if org else I18n.t("Mensalidade de MMA")))
	var price_bar := UIKit.segment(labels, str(_choice), func(key: String):
		_choice = int(key)
		_compare())
	price_bar.name = "Prices"
	box.add_child(price_bar)
	_preview = UIKit.vbox(UITokens.S2)
	box.add_child(_preview)
	_compare()


func _current() -> int:
	return _event.ticket if _w.is_president() else Business.PRICE_ORDER.find(Business.price(_w))


func _move(delta: int) -> void:
	_event = _events[posmod(_events.find(_event) + delta, _events.size())]
	_build()


func _compare() -> void:
	UIKit.clear(_preview)
	var org := _w.is_president()
	var before: Dictionary = _previews[_current()]
	var p: Dictionary = _previews[_choice]
	var diff := float(p.net) - float(before.net)
	var title := I18n.t("Público previsto") if org else I18n.t("Alunos")
	if org:
		title += "  ·  " + Fmt.money(p.price)
	_preview.add_child(UIKit.kv(title, "%s / %s" % [Fmt.thousands(p.count), Fmt.thousands(p.capacity)]))
	_preview.add_child(UIKit.bar(p.count, p.capacity, UIColors.ACCENT, 8))
	if org:
		var rep := Venue.fill_rep(_event, p.count)
		if not is_zero_approx(rep):
			_preview.add_child(UIKit.colored(I18n.t("Prestígio pela ocupação  ·  %+.2f") % rep, UIColors.GREEN if rep > 0 else UIColors.ORANGE, "Small"))
	else:
		var net := float(p.net)
		var cash := _w.user_team().balance + net * 4.0
		_preview.add_child(UIKit.kv(I18n.t("Caixa em 4 semanas*"), Fmt.money(cash), UIColors.RED if cash < 0 else UIColors.TEXT))
	_preview.add_child(UIKit.kv(I18n.t("Bilheteria") if org else I18n.t("Receita semanal"), Fmt.money(p.revenue)))
	_preview.add_child(UIKit.kv(I18n.t("Resultado estimado") if org else I18n.t("Saldo fixo semanal"), Fmt.money(p.net), UIColors.RED if p.net < 0 else UIColors.GREEN))
	if _choice != _current():
		var delta := ("+" if diff > 0.0 else "") + Fmt.money(diff)
		var change := int(p.count) - int(before.count)
		var people := I18n.t("Mesmo público") if org else I18n.t("Mesma turma")
		if change != 0:
			people = ("+" if change > 0 else "−") + Fmt.plural(absi(change), "pessoa", "pessoas")
		var text := I18n.t("%s  ·  %s sobre o atual") % [people, delta]
		_preview.add_child(UIKit.label(text, "Small", true))
		var apply := UIKit.button(I18n.t("Aplicar preço") if org else I18n.t("Aplicar mensalidade"), "PrimaryButton", _apply)
		_preview.add_child(apply)
	else:
		_preview.add_child(UIKit.colored(I18n.t("Faixa atual"), UIColors.MUTED, "Caps"))
	if not org:
		_preview.add_child(UIKit.label(I18n.t("*Só o saldo fixo de hoje, sem lutas nem juros."), "Meta", true))


static func apply_price(w: GameWorld, ev: FightEvent, index: int) -> String:
	if w.is_president():
		if ev != null and w.event(ev.id) == ev and ev.tier == 2 and not ev.report.has("sales") and index >= 0 and index < Venue.PRICE_NAMES.size():
			return Venue.set_ticket(w, ev, index)
	elif ev == null and index >= 0 and index < Business.PRICE_ORDER.size():
		Business.set_price(w, Business.PRICE_ORDER[index])
		return ""
	return I18n.t("Faixa indisponível")


func _apply() -> void:
	var err := apply_price(_w, _event, _choice)
	if err != "":
		UIManager.toast(err, UIColors.RED)
		return
	GameManager.save_now()
	UIManager.toast(I18n.t("Preço atualizado"), UIColors.GREEN)
	_reload.call(String(_goals[_selected].k) if not _goals.is_empty() else "", _event.id if _event else -1)
