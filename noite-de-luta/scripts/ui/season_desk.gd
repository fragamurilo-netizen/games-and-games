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


func _build() -> void:
	UIKit.clear(self)
	if Scenarios.active(_w):
		_challenge()
	for g: Dictionary in _goals:
		add_child(SeasonKit.goal_row(_w, g, false, false))
	var offer := _opportunity()
	if offer != null:
		add_child(offer)
	if not _w.is_president() or _event != null:
		_budget()
	add_child(UIKit.button(I18n.t("Todas as metas") if not _goals.is_empty() else I18n.t("Abrir a temporada"), "GhostButton", UIManager.push.bind("season")))


## O cenário que a carreira escolheu: a frase dele, o tempo que já foi e o próximo passo.
func _challenge() -> void:
	var id := Scenarios.id_of(_w)
	add_child(UIKit.label(String(Scenarios.info(id).get("name", "")), "H2", true))
	add_child(UIKit.label(Scenarios.line(_w), "", true))
	if Scenarios.state(_w) != "":
		return
	var start := int(_w.scenario.get("start", _w.week))
	var duration := maxi(1, int(_w.scenario.get("due", _w.week)) - start)
	add_child(UIKit.meter(100.0 * float(duration - Scenarios.weeks_left(_w)) / float(duration)))
	var step := Scenarios.checkpoint(_w)
	if id == "promessa":
		var f := _w.fighter(int(_w.scenario.get("fid", -1)))
		if f != null and not f.retired:
			add_child(ProgrammeLine.say(f.display_name(), "", UIManager.push.bind("fighter", {"id": f.id}), step))
			return
	add_child(UIKit.label(step, "Small", true))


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
			return ProgrammeLine.say(ev.name, "", UIManager.push.bind("org_event", {"id": ev.id}), info)
		return ProgrammeLine.say(I18n.t("Agenda da liga"), "", UIManager.switch_area.bind("events"), _w.league_name())
	var mine := _w.user_fighters()
	if key == "cash":
		return ProgrammeLine.say(I18n.t("Negócios"), "", UIManager.push.bind("business"), I18n.t("Caixa  ·  %s") % Fmt.money(_w.user_team().balance))
	if key == "roster" or mine.is_empty():
		return ProgrammeLine.say(I18n.t("Buscar reforços"), "", UIManager.switch_area.bind("market"), I18n.t("Na equipe  ·  %d") % mine.size())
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
			return ProgrammeLine.say(label, "", UIManager.push.bind("offer_set", {"set": best["set"]}), info)
		return ProgrammeLine.say(title, "", UIManager.push.bind("offer", {"id": best.id}), info)
	var focus: Fighter = mine.front()
	for f: Fighter in mine:
		if f.bout_id >= 0 and (focus.bout_id < 0 or f.condition < focus.condition):
			focus = f
	if Matchmaker.bookable(_w, focus) and focus.challenge_lock <= _w.week:
		return ProgrammeLine.say(focus.display_name(), "", UIManager.push.bind("rankings", {"challenger": focus.id, "div": focus.division}), I18n.t("Escolher um adversário"))
	var hint := I18n.t("Treino  ·  Condição %d%%") % roundi(focus.condition)
	return ProgrammeLine.say(focus.display_name(), "", UIManager.push.bind("fighter", {"id": focus.id, "tab": "treino"}), hint)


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


## O preço que mexe no caixa: o ingresso da noite escolhida ou a mensalidade. Nada vale até apertar a fita.
func _budget() -> void:
	var org := _w.is_president()
	if org:
		var nights := _events.map(func(ev: FightEvent) -> Array: return [ev.id, ev.name])
		add_child(OptionRow.pick(I18n.t("Noite"), nights, _event.id, func(id: int):
			_event = _w.event(id)
			_build.call_deferred(), "%s, %s" % [_event.city, GameWorld.fight_date_text(_event.week, false, _event.weekday())]))
	_previews = options(_w, _event)
	_choice = _current()
	var names := []
	for i in _previews.size():
		names.append([i, I18n.t(String(_previews[i].name))])
	var price := OptionRow.pick(I18n.t("Ingressos") if org else I18n.t("Mensalidade"), names, _choice, pick_price)
	price.name = "Prices"
	add_child(price)
	_preview = UIKit.vbox(UITokens.S2)
	add_child(_preview)
	_compare()


func pick_price(index: int) -> void:
	_choice = index
	_compare()


func _current() -> int:
	return _event.ticket if _w.is_president() else Business.PRICE_ORDER.find(Business.price(_w))


func _move(delta: int) -> void:
	_event = _events[posmod(_events.find(_event) + delta, _events.size())]
	_build()


## O que muda com a faixa escolhida: a gente, o dinheiro e, se for outra, a fita que confirma.
func _compare() -> void:
	UIKit.clear(_preview)
	var org := _w.is_president()
	var p: Dictionary = _previews[_choice]
	var facts: Array = [[I18n.t("Público previsto") if org else I18n.t("Alunos"), "%s / %s" % [Fmt.thousands(p.count), Fmt.thousands(p.capacity)]]]
	if org:
		facts.push_front([I18n.t("Ingresso médio"), Fmt.money(p.price)])
	facts.append([I18n.t("Resultado estimado") if org else I18n.t("Saldo por semana"), Fmt.money(p.net), UIColors.RED if p.net < 0 else UIColors.TEXT])
	_preview.add_child(DuelSheet.facts(facts))
	if _choice == _current():
		return
	var diff := float(p.net) - float((_previews[_current()] as Dictionary).net)
	var gain := ("+" if diff > 0.0 else "") + Fmt.money(diff)
	_preview.add_child(UIKit.button(I18n.t("Mudar o preço (%s)") % gain, "PrimaryButton", _apply))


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
