extends BaseScreen
## Início do empresário. O cartaz da próxima luta da casa manda na tela; embaixo, o que espera decisão, a equipe e o
## mundo. Avançar e lutar moram na tecla vermelha da barra: aqui ficam só as outras saídas da semana.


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
	var mine := w.user_fighters()
	var today := Career.pending_user_bouts(w)
	var bout: Bout = today[0] if not today.is_empty() else _next(w, mine)
	var ev := w.event(bout.event_id) if bout != null else null
	var guide := HubKit.guide(w, refresh)
	var parts: Array = []
	if bout != null:
		parts.append([HubKit.LOOK, _bill(w, bout, ev, not today.is_empty(), guide != null)])
		for other: Bout in today.slice(1):
			parts.append([HubKit.LOOK, HubKit.poster(w, other, w.event(other.event_id), UIManager.push.bind("fight_plan", {"bout": other.id}))])
	else:
		parts.append([HubKit.LOOK, _quiet(w, mine, guide != null)])
	parts.append([HubKit.ACT, guide])
	var covered := ["noite"] if not today.is_empty() else []
	if mine.is_empty():
		covered.append("vazio")
	parts.append([HubKit.ACT, HubKit.pending(w, refresh, 3 if guide != null and not HubKit.wide() else 5, covered)])
	if mine.is_empty():
		parts.append([HubKit.ACT, HubKit.team(w, _free(w), I18n.t("Amadores livres"), I18n.t("Mercado"), UIManager.switch_area.bind("market"))])
	else:
		parts.append([HubKit.ACT, HubKit.team(w, _by_need(w, mine), I18n.t("Equipe"), I18n.t("Ver todos"), UIManager.switch_area.bind("team"))])
	parts.append([HubKit.LOOK, HubKit.wall(w, ev)])
	parts.append([HubKit.LOOK, HubKit.clip(w)])
	var net := Career.weekly_net(w)
	var lines := HubKit.common(w, refresh)
	lines.append_array([
		ProgrammeLine.make(I18n.t("Agenda"), "", UIManager.push.bind("hub_world")),
		ProgrammeLine.make(I18n.t("Contas da semana"), ("+" if net > 0.0 else "") + Fmt.money(net), UIManager.push.bind("gym", {"tab": "fin"}), UIColors.GREEN if net > 0.0 else (UIColors.RED if net < 0.0 else Color(0, 0, 0, 0))),
		ProgrammeLine.make(I18n.t("Procurar luta"), I18n.t("Data, rival e bolsa"), UIManager.push.bind("circuito")),
		ProgrammeLine.make("CagePulse TV", "", UIManager.push.bind("highlights"))])
	parts.append([HubKit.ACT, HubKit.index(lines)])
	HubKit.arrange(c, parts)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)
	# A equipe e os campeões ficam prontos em segundo plano: abrir Equipe e Rankings não espera.
	Portraits.prewarm(w, mine)
	Portraits.prewarm(w, w.champions.values().map(func(id: int) -> Fighter: return w.fighter(id)))


## O cartaz e as saídas da semana que não são a da tecla vermelha.
func _bill(w: GameWorld, b: Bout, ev: FightEvent, today: bool, guided: bool) -> Control:
	var v := UIKit.vbox(10)
	var who := w.fighter(b.a) if w.is_user_fighter(w.fighter(b.a)) else w.fighter(b.b)
	var plan := UIManager.push.bind("fight_plan", {"bout": b.id})
	var camp := UIManager.push.bind("fighter", {"id": who.id, "tab": "treino"})
	v.add_child(HubKit.poster(w, b, ev, plan if today else camp))
	if SemanaKit.tem(w, b):
		v.add_child(SemanaKit.line(w, b, refresh))
	if today:
		var exits := []
		if Press.presser_open(w, b) and not Press.done(b):
			exits.append([I18n.t("Coletiva"), "InkButton", _presser.bind(b)])
		if Assistant.on(w, "lutas"):
			exits.append([I18n.t("Ver a luta"), "GhostButton", plan])
		else:
			exits.append([I18n.t("Simular"), "GhostButton", _simulate.bind(b)])
		v.add_child(HubKit.tapes(exits))
		return v
	var left := b.week - w.week
	var when := I18n.t("Em %s") % Fmt.plural(left, "semana", "semanas")
	var pts := float(Camp.ensure(w, who).get("pts", 0.0)) if Camp.in_window(w, who) else 0.0
	v.add_child(ProgrammeLine.make(when, I18n.t("Camp %d%%") % roundi(pts) if pts > 0.0 else "", camp))
	var exits := [[I18n.t("Treino"), "InkButton", camp]]
	if not guided:
		exits.append([I18n.t("Adiantar"), "GhostButton", DashKit.close_week.bind(self, true)])
	v.add_child(HubKit.tapes(exits))
	return v


func _quiet(w: GameWorld, mine: Array, guided: bool) -> Control:
	var v := UIKit.vbox(10)
	v.add_child(HubKit.idle(I18n.t("Monte a equipe") if mine.is_empty() else I18n.t("Sem luta marcada")))
	var exits := [[I18n.t("Abrir mercado"), "InkButton", UIManager.switch_area.bind("market")] if mine.is_empty() else [I18n.t("Procurar luta"), "InkButton", UIManager.push.bind("circuito")]]
	if not guided:
		exits.append([I18n.t("Adiantar"), "GhostButton", DashKit.close_week.bind(self, true)])
	v.add_child(HubKit.tapes(exits))
	return v


func _next(w: GameWorld, mine: Array) -> Bout:
	var best: Bout = null
	for f: Fighter in mine:
		var b := Camp.bout_of(w, f)
		if b != null and b.week > w.week and (best == null or b.week < best.week):
			best = b
	return best


## Quem precisa de atenção primeiro: lesão, cansaço, luta perto.
func _by_need(w: GameWorld, mine: Array) -> Array:
	var list := mine.duplicate()
	var weight := func(f: Fighter) -> float:
		if not f.injury.is_empty() or f.suspension > 0:
			return -200.0
		var b := w.bout(f.bout_id)
		return f.condition - (100.0 - minf(60.0, (b.week - w.week) * 6.0) if b != null and b.status == "marcada" else 0.0)
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool: return weight.call(a) < weight.call(b))
	return list.slice(0, 10)


## Os amadores livres de maior nível, para quem ainda não tem ninguém.
func _free(w: GameWorld) -> Array:
	var y := w.year()
	var m := w.month()
	var list: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "amador")
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	return list.slice(0, 6)


## A coletiva da semana: o adversário fala e o seu atleta responde.
func _presser(b: Bout) -> void:
	var w := world()
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(PressKit.presser_block(w, b, refresh, true))
	UIManager.show_modal(v, true)


## Resolve a luta na hora, com o plano do técnico, e mostra o resultado.
func _simulate(b: Bout) -> void:
	var w := world()
	if b == null or b.status != "marcada":
		refresh()
		return
	var side := 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if side == 0 else b.b)
	var opp := w.fighter(b.b if side == 0 else b.a)
	var e := Career.engine_for(w, b, true)
	e.set_plan(side, FightPlan.suggest(me, opp))
	var res := e.run_all()
	Career.resolve(w, b, res, e)
	FightScreen.keep_log(b, e)
	GameManager.save_now()
	UIManager.push("fight", {"bout": b.id, "fresh": true})
