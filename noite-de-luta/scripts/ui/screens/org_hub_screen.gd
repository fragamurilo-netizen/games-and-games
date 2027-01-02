extends BaseScreen
## Início do presidente. O cartaz da próxima noite manda na tela; embaixo, o que espera decisão, os campeões e a
## agenda. Avançar, resolver problemas e ir para a noite moram na tecla vermelha da barra.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"


func _max_width() -> float:
	return 1760.0


func on_show() -> void:
	super.on_show()
	var w := world()
	if w != null:
		(func(): SeasonKit.board_event(w, refresh)).call_deferred()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	TutorialKit.sync(w)
	Inbox.scan(w)
	screen_subtitle = GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var nights := Org.upcoming_events(w)
	var tonight := Org.night_this_week(w)
	var ev: FightEvent = tonight
	if ev == null and not nights.is_empty():
		ev = nights[0]
	var guide := HubKit.guide(w, refresh)
	var parts: Array = [
		[HubKit.LOOK, _bill(w, ev, guide != null)],
		[HubKit.ACT, guide],
		[HubKit.ACT, HubKit.pending(w, refresh, 3 if guide != null and not HubKit.wide() else 5)],
		[HubKit.ACT, _belts(w)],
		[HubKit.ACT, _agenda(w, nights, ev)],
		[HubKit.LOOK, HubKit.wall(w, ev)],
		[HubKit.LOOK, HubKit.clip(w)]]
	var lines := HubKit.common(w, refresh)
	var waiting := 0
	for div: String in Org.Eliminators.entries(w):
		if Org.Eliminators.priority(w, div) >= 0 and Org.title_booked(w, div) == null:
			waiting += 1
	lines.append(ProgrammeLine.make(I18n.t("Divisões"), Fmt.plural(waiting, "desafiante à espera", "desafiantes à espera") if waiting > 0 else "", UIManager.push.bind("org", {"tab": "divisoes"})))
	if w.plays_ufc():
		lines.append(ProgrammeLine.make(I18n.t("Elenco UFC"), "", UIManager.push.bind("ufc_roster", {"career": true})))
		if Promotions.expanded(w):
			lines.append(ProgrammeLine.make(I18n.t("Mercado UFC"), I18n.t("Buscar talentos"), UIManager.push.bind("talentos", {"ufc": true})))
			lines.append(ProgrammeLine.make(I18n.t("Promessas reais"), "", UIManager.push.bind("talentos", {"view": "ufc", "focus": "real"})))
			lines.append(ProgrammeLine.make(I18n.t("Lendas"), I18n.t("Conversar sobre retorno"), UIManager.push.bind("talentos", {"view": "ufc", "focus": "legends"})))
	lines.append(ProgrammeLine.make(I18n.t("Calendário do mundo"), "", UIManager.push.bind("circuito", {"tab": "agenda"})))
	lines.append(ProgrammeLine.make("CagePulse TV", "", UIManager.push.bind("highlights")))
	parts.append([HubKit.ACT, HubKit.index(lines)])
	var extra := UIKit.vbox(UITokens.S1)
	OrgKit.awards_line(w, extra)
	OrgKit.followed_section(w, extra)
	if extra.get_child_count() > 0:
		parts.append([HubKit.LOOK, extra])
	else:
		extra.queue_free()
	HubKit.arrange(c, parts)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)


func _bill(w: GameWorld, ev: FightEvent, guided: bool) -> Control:
	var v := UIKit.vbox(10)
	if ev == null:
		v.add_child(HubKit.idle(I18n.t("Nenhuma noite marcada"), "noite"))
		v.add_child(HubKit.tapes([[I18n.t("Abrir eventos"), "InkButton", UIManager.switch_area.bind("events")]]))
		return v
	var card := UIManager.push.bind("org_event", {"id": ev.id})
	v.add_child(HubKit.poster(w, _main(w, ev), ev, card))
	var left := ev.week - w.week
	var when := I18n.t("Hoje") if left <= 0 else I18n.t("Em %s") % Fmt.plural(left, "semana", "semanas")
	var n := Org.event_bouts(w, ev).size()
	var size_ := Fmt.plural(n, "luta", "lutas") if n >= ev.slots else I18n.t("%d de %d lutas") % [n, ev.slots]
	v.add_child(ProgrammeLine.make(when, "%s · %s" % [size_, I18n.t("Hype %d") % roundi(Hype.event_value(w, ev))], card))
	var exits := [[I18n.t("Abrir card"), "InkButton", card]]
	if not guided and left > 0:
		exits.append([I18n.t("Adiantar"), "GhostButton", DashKit.close_week.bind(self, true)])
	v.add_child(HubKit.tapes(exits))
	return v


func _main(w: GameWorld, ev: FightEvent) -> Bout:
	var bouts := Card.bouts(w, ev)
	for b: Bout in bouts:
		if b.main_event and b.status != "cancelada":
			return b
	return bouts[0] if not bouts.is_empty() else null


## Os campeões da casa, com o que pede atenção na frente: cinturão vago, defesa atrasada, lesão.
func _belts(w: GameWorld) -> Control:
	var rows: Array = []
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var f := w.fighter(int(w.champions.get(div, -1)))
		var tag := Matchmaker.division_short(div)
		if f == null:
			var tb := Org.title_booked(w, div)
			rows.append([0 if tb == null else 2, null, tag, I18n.t("Vago") if tb == null else I18n.t("Disputa em %d sem.") % maxi(0, tb.week - w.week), UIColors.RED if tb == null else UIColors.TEXT, UIManager.push.bind("org", {"div": div})])
			continue
		var b := w.bout(f.bout_id)
		var open := UIManager.push.bind("fighter", {"id": f.id})
		if b != null and b.status == "marcada" and b.has(f.id):
			rows.append([3, f, tag, (I18n.t("Defende em %d sem.") if b.title and b.division == div else I18n.t("Luta em %d sem.")) % maxi(0, b.week - w.week), UIColors.MUTED, open])
		elif Titles.champion_out(w, div) != "":
			rows.append([1, f, tag, I18n.t("Fora de combate"), UIColors.RED, open])
		elif w.week - f.last_fight_week >= 53:
			rows.append([0, f, tag, I18n.t("Defesa atrasada"), UIColors.RED, UIManager.push.bind("org", {"div": div})])
		elif Titles.interim_of(w, div) != null:
			rows.append([1, f, tag, I18n.t("Falta unificar"), UIColors.ORANGE, open])
		else:
			rows.append([2, f, tag, I18n.t("Sem luta"), UIColors.MUTED, open])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var v := UIKit.vbox(4)
	v.add_child(UIKit.section_header(I18n.t("Campeões"), I18n.t("Cinturões"), UIManager.switch_area.bind("titles")))
	var strip := HubKit._strip(v)
	for r: Array in rows:
		strip.add_child(HubKit.face(w, r[1], String(r[2]), String(r[3]), r[4], r[5]))
	return v


## As próximas datas: noites, ingressos, o contrato de TV e a gala.
func _agenda(w: GameWorld, nights: Array, shown: FightEvent) -> Control:
	var items: Array = []
	var k := 0
	for ev: FightEvent in nights:
		k += 1
		var lock := ev.week - Venue.LOCK_WEEKS
		if lock > w.week and k <= 2:
			items.append([lock, I18n.t("Ingressos de %s") % RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), UIManager.push.bind("venue", {"id": ev.id})])
		if ev != shown and k <= 4:
			var n := Org.event_bouts(w, ev).size()
			items.append([ev.week, RealOrgs.title_of(w, ev, false).get_slice(" · ", 0) + ("" if n >= ev.slots else " · %d/%d" % [n, ev.slots]), UIManager.push.bind("org_event", {"id": ev.id})])
	var until := int(w.tv.get("until", 0))
	if until > w.week and until - w.week <= 16:
		items.append([until, I18n.t("Fim do contrato de TV"), UIManager.push.bind("tv")])
	var gala := DashKit.awards_week(w)
	if gala >= 0:
		items.append([gala, I18n.t("Noite de gala de %d") % w.year(), UIManager.push.bind("season")])
	if items.is_empty():
		return null
	items.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Agenda"), I18n.t("Eventos"), UIManager.switch_area.bind("events")))
	for it: Array in items.slice(0, 5):
		v.add_child(ProgrammeLine.make(String(it[1]), DashKit.short_date(int(it[0])), it[2]))
	return v
