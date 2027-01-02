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
var _taste := "heat"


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
	hide_footer()
	var tabs := [["week", I18n.t("Agenda")], ["review", I18n.t("Atletas")]]
	if not s.is_empty():
		tabs.append(["tasks", I18n.t("Delegar")])
	if not pres:
		tabs.append(["market", I18n.t("Equipe") if not s.is_empty() else I18n.t("Contratar")])
	if not s.is_empty() or not Assistant.recent(w, 1).is_empty():
		tabs.append(["log", I18n.t("Diário")])
	if not tabs.any(func(tab: Array): return tab[0] == _page):
		_page = "week"
	sections(tabs, _page, _select)
	c.add_theme_constant_override(&"separation", 20)
	# Em pé o cartaz só aparece onde a pessoa é o assunto; deitado, ele fica ao lado de qualquer aba.
	var page := beside(_poster(w, s) if HubKit.wide() or (_page == "market" and not s.is_empty()) else null, 0.62)
	match _page:
		"review":
			_review(w, page)
		"market":
			_market(w, s, page)
		"tasks":
			if pres:
				_cards(w, page)
			else:
				page.add_child(_areas(w, s))
		"log":
			page.add_child(_log(w))
		_:
			_week(w, page)


func _poster(w: GameWorld, s: Dictionary) -> Control:
	if s.is_empty():
		return HubKit.idle(I18n.t("Sem assistente"), "academia")
	var club := w.user_team()
	var out: AthletePoster
	if w.is_president():
		out = AthletePoster.of_staff(w, club, s, I18n.t(w.league_name()), [I18n.t("Matchmaker"), "", ""])
	else:
		out = AthletePoster.of_staff(w, club, s, club.name, [I18n.t("Assistente"), "", I18n.t("Cuida de %d de %d áreas") % [Assistant.count_on(w), Assistant.AREAS.size()]])
	out.custom_minimum_size.y = clampf(HubKit.free_height(true) - (84.0 if _page == "tasks" and w.is_president() else 0.0), 260.0, 640.0) if HubKit.wide() else 430.0
	return out


func _review(w: GameWorld, c: VBoxContainer) -> void:
	var filters := [["all", I18n.t("Todas")], ["health", I18n.t("Saúde")],
			["contract", I18n.t("Contratos")], ["sport", I18n.t("Competição")]]
	c.add_child(OptionRow.pick(I18n.t("Pendências"), filters, _review_group, func(key: String):
		_review_group = key
		refresh.call_deferred()))
	var rows := Review.watch(w, _review_group)
	if rows.is_empty():
		c.add_child(UIKit.label(I18n.t("Ninguém precisa de você agora."), "H3", true))
		return
	var page := ReviewList.new()
	c.add_child(page)
	page.start(scroll(), UIKit.vbox(UITokens.S1), rows.size(), func(list: Container, i: int):
		list.add_child(ReviewKit.line(w, rows[i])))


func _market(w: GameWorld, s: Dictionary, c: VBoxContainer) -> void:
	StaffMarket.ensure_assistants(w)
	if not s.is_empty():
		c.add_child(_profile(s))
		var lines := UIKit.vbox(0)
		lines.add_child(CoachUI.course_control(w, s, refresh))
		var sid := int(s.id)
		lines.add_child(ProgrammeLine.make(I18n.t("Dispensar"), Fmt.money(-2.0 * float(s.wage)), func():
			UIManager.confirm(I18n.t("Dispensar %s?") % s.name, CoachUI.exit_terms(s), I18n.t("Dispensar"), func():
				StaffMarket.fire(w, sid)
				GameManager.save_now()
				UIManager.refresh_chrome()
				refresh())))
		c.add_child(lines)
	var rows := UIKit.vbox(0)
	rows.add_child(UIKit.section_header(I18n.t("Outros nomes no mercado") if not s.is_empty() else I18n.t("Candidatos")))
	for cand: Dictionary in w.staff_market:
		if String(cand.role) == "assistente":
			rows.add_child(StaffRow.make(w, cand, _candidate.bind(w, cand), _strong(cand)))
	c.add_child(rows)


static func _strong(s: Dictionary) -> String:
	var bw := Assistant.best_worst(s)
	return I18n.t("Forte em %s, fraco em %s") % [I18n.t(String(Assistant.ATTR_NAMES[bw[0]])).to_lower(), I18n.t(String(Assistant.ATTR_NAMES[bw[1]])).to_lower()]


func _week(w: GameWorld, c: VBoxContainer) -> void:
	var items := Desk.agenda(w)
	var rows := UIKit.vbox(0)
	rows.add_child(UIKit.section_header(I18n.t("Esta semana")))
	for item: Dictionary in items:
		rows.add_child(ProgrammeLine.say(item.title, "", _open.bind(w, item), String(item.detail).replace("\n", ". ")))
	if items.is_empty():
		rows.add_child(UIKit.label(I18n.t("Nada pendente."), "Small", true))
	c.add_child(rows)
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
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Próximos cards"), I18n.t("Eventos"), func(): UIManager.switch_area("events")))
	for ev: FightEvent in upcoming.slice(0, 4):
		var count := Org.event_bouts(w, ev).size()
		v.add_child(ProgrammeLine.say(ev.name, I18n.t("%d de %d lutas") % [count, ev.slots], UIManager.push.bind("org_event", {"id": ev.id}),
			"%s, %s" % [GameWorld.week_short(ev.week), ev.city], UIColors.GREEN if count >= ev.slots else Color(0, 0, 0, 0)))
	c.add_child(v)


## Marca ou desmarca um evento para o matchmaker completar.
func _mark(id: int, vacancies: int, on: bool) -> void:
	if on:
		_selected[id] = vacancies
	else:
		_selected.erase(id)
	refresh.call_deferred()


func _cards(w: GameWorld, c: VBoxContainer) -> void:
	var auto := UIKit.vbox(4)
	auto.add_child(OptionRow.toggle(I18n.t("Completar os cards sozinho"), w.delegate_cards, func(value: bool):
		w.delegate_cards = value
		GameManager.save_now()))
	auto.add_child(UIKit.label(I18n.t("Ele fecha as vagas a %d semanas de cada evento e avisa do cinturão vago há mais de %d semanas.") % [Org.DELEGATE_WEEKS, Org.VACANT_WEEKS], "Small", true))
	c.add_child(auto)
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Completar agora")))
	v.add_child(OptionRow.pick(I18n.t("Período"), [[4, I18n.t("4 semanas")], [8, I18n.t("8 semanas")], [12, I18n.t("12 semanas")]], Desk.horizon(w), func(n: int):
		w.assist.horizon = n
		_selected.clear()
		GameManager.save_now()
		refresh.call_deferred()))
	c.add_child(v)
	var open := Desk.open_cards(w)
	if open.is_empty():
		v.add_child(UIKit.label(I18n.t("Nenhuma vaga nesse período."), "Small", true))
		return
	var valid := {}
	var total := 0
	for item: Dictionary in open:
		var ev: FightEvent = item.event
		var n := int(item.open)
		var on := int(_selected.get(ev.id, 0)) == n
		if on:
			valid[ev.id] = n
			total += n
		v.add_child(OptionRow.pick("%s, %s" % [ev.name, GameWorld.week_short(ev.week)], [[false, I18n.t("Deixar %s") % Fmt.plural(n, "vaga", "vagas")], [true, I18n.t("Completar %s") % Fmt.plural(n, "vaga", "vagas")]], on, func(yes: bool): _mark(ev.id, n, yes)))
	_selected = valid
	var words := I18n.t("Preencher %s") % Fmt.plural(total, "vaga", "vagas") if total > 0 else I18n.t("Escolha os eventos")
	DuelSheet.answers(footer(), [[words, "PrimaryButton", _confirm_cards.bind(w), total == 0]])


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


## A ficha de quem ajuda: idade, salário, o ponto forte, o fraco e as cinco notas.
func _profile(s: Dictionary) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(_strong(s) + ".", "", true))
	var rows := [
		[I18n.t("Idade"), Fmt.plural(int(s.age), "ano", "anos")],
		[I18n.t("Salário semanal"), Fmt.money(float(s.wage))]]
	var at := Assistant.attrs_of(s)
	for k: String in Assistant.ATTRS:
		rows.append([I18n.t(String(Assistant.ATTR_NAMES[k])), str(int(at[k])), _tone(int(at[k]))])
	v.add_child(DuelSheet.facts(rows))
	return v


static func _tone(v: int) -> Color:
	return UIColors.GREEN if v >= 70 else (UIColors.RED if v < 45 else UIColors.TEXT)


## Quem resolve cada assunto toda semana: o jogador ou o assistente.
func _areas(w: GameWorld, s: Dictionary) -> Control:
	var v := UIKit.vbox(0)
	var all_on := Assistant.count_on(w) == Assistant.AREAS.size()
	v.add_child(UIKit.section_header(I18n.t("Quem resolve toda semana"), I18n.t("Retomar tudo") if all_on else I18n.t("Delegar tudo"), func():
		Assistant.set_all(w, not all_on)
		GameManager.save_now()
		refresh()))
	var him := String(s.name).split(" ")[0]
	var one_off := []
	for a: Array in Assistant.AREAS:
		var key := String(a[0])
		v.add_child(OptionRow.pick(I18n.t(String(a[1])), [[false, I18n.t("Você")], [true, him]], Assistant.on(w, key), func(on: bool):
			Assistant.set_area(w, key, on)
			GameManager.save_now()
			refresh.call_deferred()))
		if Desk.once_allowed(w, key):
			one_off.append(key)
	if not one_off.is_empty():
		v.add_child(UIKit.gap(8))
		v.add_child(ProgrammeLine.make(I18n.t("Pedir só desta vez"), Fmt.plural(one_off.size(), "área", "áreas"), _one_off.bind(w, s, one_off)))
	return v


func _one_off(w: GameWorld, s: Dictionary, keys: Array) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Pedir só desta vez"), "Title", true))
	var rows := UIKit.vbox(0)
	var at := Assistant.attrs_of(s)
	for a: Array in Assistant.AREAS:
		if String(a[0]) not in keys:
			continue
		var n := int(at[String(a[2])])
		rows.add_child(ProgrammeLine.say(I18n.t(String(a[1])), str(n), _once.bind(w, String(a[0])), I18n.t(String(Assistant.ATTR_NAMES[String(a[2])])), _tone(n)))
	v.add_child(rows)
	UIManager.show_modal(v, true)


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
	UIManager.confirm(I18n.t("%s, só desta vez?") % I18n.t(Assistant.area_name(area)), text, I18n.t("Resolver agora"), func():
		UIManager.close_all_modals()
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
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Recomendações")))
	for a: Dictionary in lst:
		var act := String(a["act"])
		v.add_child(UIKit.tap_row(UIKit.label(String(a["t"]), "", true), _go.bind(act, a["arg"]) if act != "" else Callable()))
	return v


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


## O que ele fez, semana a semana, da mais nova para a mais velha.
func _log(w: GameWorld) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	var lst := Assistant.recent(w, 14)
	if lst.is_empty():
		v.add_child(UIKit.label(I18n.t("Nenhuma tarefa concluída."), "H3", true))
	var last := -1
	for e: Dictionary in lst:
		var wk := int(e["wk"])
		if wk != last:
			last = wk
			v.add_child(UIKit.section_header(I18n.t("Esta semana") if wk == w.week else I18n.t("Semana de %s") % GameWorld.week_short(wk)))
		var area := String(e.get("a", ""))
		var box := UIKit.vbox(0)
		if area != "":
			box.add_child(UIKit.label(I18n.t(Assistant.area_name(area)), "Small"))
		box.add_child(UIKit.colored(String(e["t"]), UIColors.RED if int(e.get("k", 0)) < 0 else UIColors.TEXT, "Body", true))
		v.add_child(box)
	return v


## Candidato do mercado: as notas dele e o contrato, ou a troca pelo atual.
func _candidate(w: GameWorld, cand: Dictionary) -> void:
	var cur := Assistant.who(w)
	var swap := not cur.is_empty()
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(CoachUI._person(FightKit.staff_portrait(cand, 132, w.user_team().color1), cand.name, I18n.t("Assistente"), str(roundi(float(cand.quality))), Callable()))
	v.add_child(_profile(cand))
	if swap:
		v.add_child(UIKit.label(CoachUI.exit_terms(cur), "Small", true))
	v.add_child(UIKit.button(I18n.t("Trocar por %s") % String(cand.name).split(" ")[0] if swap else I18n.t("Contratar"), "PrimaryButton", func():
		var body := "Salário de %s por semana." % Fmt.money(float(cand["wage"]))
		if swap:
			body = "%s %s" % [CoachUI.exit_terms(cur), body]
		UIManager.confirm("Contratar %s?" % String(cand["name"]), body, "Contratar", func():
			UIManager.close_all_modals()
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
			refresh())))
	UIManager.show_modal(v, true)


## A luta que o matchmaker propõe para a próxima noite com vaga: o cartaz dela, a conta e o botão de negociar.
func _pitch_card(w: GameWorld, c: VBoxContainer) -> void:
	var gaps := Desk.open_cards(w)
	if gaps.is_empty():
		return
	var current: FightEvent = gaps[0].event
	for g: Dictionary in gaps:
		if g.event.id == _event:
			current = g.event
			break
	var plans := Desk.pitches(w, current)
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.section_header(I18n.t("Sugestão do matchmaker")))
	if gaps.size() > 1:
		box.add_child(OptionRow.pick(I18n.t("Evento"), gaps.map(func(g: Dictionary) -> Array: return [g.event.id, g.event.name]), current.id, func(id: int):
			_event = id
			refresh.call_deferred()))
	c.add_child(box)
	if plans.is_empty():
		box.add_child(UIKit.button(I18n.t("Escolher os atletas"), "InkButton", func(): UIManager.push("book", {"event": current.id})))
		return
	var labels := {"heat": I18n.t("Mais público"), "chance": I18n.t("Mais fácil de fechar"), "cost": I18n.t("Mais barata")}
	var plan: Dictionary = plans[0]
	for one: Dictionary in plans:
		if String(one.mode) == _taste:
			plan = one
	if plans.size() > 1:
		box.add_child(OptionRow.pick(I18n.t("Procurar"), plans.map(func(one: Dictionary) -> Array: return [one.mode, labels[one.mode]]), plan.mode, func(mode: String):
			_taste = mode
			refresh.call_deferred()))
	var div := Matchmaker.division_title(plan.a.division)
	var poster := FightPoster.of_pair(w, plan.a, plan.b, current.name, I18n.t("Cinturão · %s") % div if plan.title else div, OrgLook.of_event(w, current), true)
	box.add_child(HubKit.sized(poster))
	poster.custom_minimum_size.y = 300
	box.add_child(DuelSheet.facts([
		[I18n.t("Bolsas de presença"), Fmt.money(plan.cost)],
		[I18n.t("Aceite pela tabela"), Signing.chance_label(plan.chance)],
		[I18n.t("Interesse do público"), Hype.label(float(plan.heat))]]))
	box.add_child(UIKit.button(I18n.t("Negociar a luta"), "InkButton", _pitch.bind(w, plan)))


func _pitch(w: GameWorld, plan: Dictionary) -> void:
	var ev: FightEvent = plan.event
	var reason := Org.book_reason(w, ev, plan.a, plan.b)
	if reason != "":
		UIManager.toast(reason, UIColors.ORANGE)
		refresh()
		return
	UIManager.push("book", {"event": ev.id, "a": plan.a.id})
	UIManager.current().call_deferred("propose", plan.a, plan.b)
