extends BaseScreen
const Desk := preload("res://scripts/ui/season_desk.gd")
var _desk_open := false
var _desk_goal := ""
var _desk_event := -1
const MenuArt := preload("res://scripts/ui/components/menu_art.gd")
const MenuKit := preload("res://scripts/ui/career_menu.gd")
const Secretary := preload("res://scripts/ui/assistant_link.gd")
## Início da academia. Prioriza a luta da semana, mostra a equipe nas semanas sem
## compromisso e mantém as decisões e o botão de fechar a semana no mesmo lugar.

func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"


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
	screen_subtitle = "Semana de " + GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var t := w.user_team()
	var mine := w.user_fighters()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	_margin_node.add_theme_constant_override(&"margin_bottom", UITokens.S2)
	# Primeiro o que a semana pede: a luta de hoje (ou a próxima), o passo do guia e o que espera
	# decisão, com os botões no cartão. A casa em três números; o resto no Mundo.
	var pending := Career.pending_user_bouts(w)
	for b: Bout in pending:
		c.add_child(_fight_night(w, b))
	var hero := 0
	if pending.is_empty():
		var nxt := _next_fight(w, mine)
		if nxt != null:
			c.add_child(nxt)
			hero = 1
	var guide := TutorialKit.hub_card(w, refresh)
	var market_step := guide != null and mine.is_empty() and String(Tutorial.current(w)[4]) == "area:market"
	var has_bout := not pending.is_empty() or hero == 1
	if not has_bout:
		c.add_child(_lineup(w, t, mine, market_step))
	if guide != null:
		c.add_child(guide)
	c.add_child(Desk.shortcut(w, _toggle_desk, _desk_open))
	if _desk_open:
		var desk := Desk.new()
		c.add_child(desk)
		desk.setup(w, _refresh_desk, _desk_goal, _desk_event)
	var covered := []
	if not pending.is_empty():
		covered.append("noite")
	# O guia já traz o botão do Mercado. A mensagem completa continua na caixa.
	if market_step:
		covered.append("vazio")
	c.add_child(MenuKit.decisions(w, refresh, 1 if has_bout or guide != null else 2, covered))
	if not Assistant.who(w).is_empty():
		c.add_child(Secretary.make(w))
	c.add_child(_world_link(w, t, mine))
	columnize(c, 0, 2, pending.size() + hero)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)
	var foot := footer()
	if pending.is_empty():
		# Semana sem luta: fechar uma, ou adiantar até aparecer algo para decidir. (Com o guia dos
		# primeiros passos na tela fica só o botão de uma semana.)
		var adv := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		if guide != null:
			foot.add_child(adv)
		else:
			var arow := UIKit.hbox(UITokens.S2)
			var skip := UIKit.button("Adiantar", "GhostButton", func(): DashKit.close_week(self, true), "skip")
			skip.custom_minimum_size.y = 76
			skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skip.size_flags_stretch_ratio = 0.6
			arow.add_child(skip)
			adv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			arow.add_child(adv)
			foot.add_child(arow)
	elif Assistant.on(w, "lutas"):
		# Córner com o assistente: a semana fecha e ele leva a luta; dá para ir assistir mesmo assim.
		var b1: Bout = pending[0]
		var row1 := UIKit.hbox(UITokens.S2)
		var watch := UIKit.button("Ir para a luta", "GhostButton", func(): UIManager.push("fight_plan", {"bout": b1.id}))
		watch.custom_minimum_size.y = 76
		watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		watch.size_flags_stretch_ratio = 0.8
		row1.add_child(watch)
		var adv1 := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		adv1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_child(adv1)
		foot.add_child(row1)
	else:
		# Luta da casa nesta semana: assistir (com o plano) ou resolver na hora. Sem botão travado.
		var b0: Bout = pending[0]
		var row := UIKit.hbox(UITokens.S2)
		var sim := UIKit.button("Simular", "GhostButton", func(): _simulate(b0))
		sim.custom_minimum_size.y = 76
		sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sim.size_flags_stretch_ratio = 0.6
		row.add_child(sim)
		var go := UIKit.button("Ir para a luta", "PrimaryButton", func(): UIManager.push("fight_plan", {"bout": b0.id}))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
		foot.add_child(row)
	# A equipe e os campeões ficam prontos em segundo plano: abrir Equipe e Rankings não espera.
	Portraits.prewarm(w, mine)
	var champs: Array = []
	for div: String in w.champions:
		champs.append(w.fighter(int(w.champions[div])))
	Portraits.prewarm(w, champs)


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


func _fight_night(w: GameWorld, b: Bout) -> Control:
	var panel := UIKit.ink_card(func(card: VBoxContainer): _fight_night_body(w, b, card), UITokens.S1)
	MenuArt.photo(panel, MenuArt.ARENA, Color(0.31, 0.31, 0.34))
	return panel


func _fight_night_body(w: GameWorld, b: Bout, card: VBoxContainer) -> void:
	var ev := w.event(b.event_id)
	var head := UIKit.hbox(8)
	var k := UIKit.kicker(I18n.t("Noite de luta"), UIColors.ON_INK)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	if b.title or b.interim:
		head.add_child(UIKit.pill("Cinturão" if b.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.live_tag(I18n.t("Hoje")))
	card.add_child(head)
	var t := UIKit.label(RealOrgs.title_of(w, ev, false), "Title")
	t.uppercase = true
	card.add_child(UIKit.fit_font(t, 28))
	var place := "" if ev.city.is_empty() or t.text.contains(ev.city) else " · " + ev.city
	var info := GameWorld.fight_date_text(b.week) + place + " · " + Matchmaker.division_short(b.division)
	card.add_child(UIKit.fit_font(UIKit.label(info, "Small"), UITokens.F_CAPTION))
	card.add_child(UIKit.gap(4))
	card.add_child(MenuArt.duel(w, b, 168 if UILayout.is_short() else 204))
	# A coletiva da semana da luta: o adversário fala, o seu lutador responde (Press).
	var press := PressKit.presser_block(w, b, refresh)
	if press != null:
		card.add_child(UIKit.gap(4))
		card.add_child(press)


## Sem luta nesta semana: a próxima da equipe, com a contagem e o camp.
func _next_fight(w: GameWorld, mine: Array) -> Control:
	var best: Bout = null
	var who: Fighter = null
	for f: Fighter in mine:
		var b := Camp.bout_of(w, f)
		if b != null and b.week > w.week and (best == null or b.week < best.week):
			best = b
			who = f
	if best == null:
		return null
	var ev := w.event(best.event_id)
	var left := best.week - w.week
	var p := UIKit.ink_card(func(card: VBoxContainer): _next_fight_body(w, best, who, ev, left, card), UITokens.S1)
	MenuArt.photo(p, MenuArt.ARENA, Color(0.20, 0.24, 0.29))
	var fid := who.id
	var tap := Button.new()
	tap.accessibility_name = I18n.t("Treino de %s") % who.display_name()
	tap.theme_type_variation = "RowOverlay"
	tap.pressed.connect(func():
		Sfx.click()
		UIManager.push("fighter", {"id": fid, "tab": "treino"}))
	UIKit.attach_row_overlay(p, tap)
	return p


func _next_fight_body(w: GameWorld, best: Bout, who: Fighter, ev: FightEvent, left: int, card: VBoxContainer) -> void:
	var head := UIKit.hbox(8)
	var el := UIKit.kicker(I18n.t("Próxima luta"), UIColors.ON_INK)
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(el)
	if best.title or best.interim:
		head.add_child(UIKit.pill("Cinturão" if best.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.kicker(I18n.t("Em %s") % Fmt.plural(left, "semana", "semanas"), UIColors.ON_INK))
	card.add_child(head)
	var title := RealOrgs.title_of(w, ev, false)
	if ev != null:
		var en := UIKit.label(title, "Title")
		en.uppercase = true
		card.add_child(UIKit.fit_font(en, 22))
	var place := "" if ev == null or ev.city.is_empty() or title.contains(ev.city) else " · " + ev.city
	var info := UIKit.fit_font(UIKit.colored(GameWorld.fight_date_text(best.week, false) + place + " · " + Matchmaker.division_short(best.division), UIColors.ON_INK, "Small"), UITokens.F_CAPTION)
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(info)
	card.add_child(UIKit.gap(2))
	card.add_child(MenuArt.duel(w, best, 154 if UILayout.is_short() else 194))
	if Camp.in_window(w, who) or float(who.camp.get("pts", 0.0)) > 0.0:
		var pts := float(Camp.ensure(w, who).get("pts", 0.0))
		var row := UIKit.hbox(UITokens.S2)
		row.add_child(UIKit.label("Camp", "Caps"))
		var bar := UIKit.bar(0.0, 100.0, UIColors.ACCENT, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Anim.grow(bar, "value", pts, 0.4, 0.05)
		row.add_child(bar)
		row.add_child(UIKit.label("%d%% · %s" % [int(round(pts)), Camp.label(pts).to_lower()], "Caps"))
		card.add_child(row)
	elif Camp.starts_in(w, who) > 0:
		var cl := UIKit.label("O camp de %s começa em %s." % [who.short_name(), Fmt.plural(Camp.starts_in(w, who), "semana", "semanas")], "Small")
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(cl)


## No começo, até quatro dos amadores livres de maior nível, como na primeira aba
## do Mercado. Depois, a condição de quem está na equipe, começando pelos lesionados.
func _lineup(w: GameWorld, t: Team, mine: Array, market_step: bool) -> Control:
	var free := mine.is_empty()
	var group := mine.duplicate()
	if free:
		var y := w.year()
		var m := w.month()
		for f: Fighter in w.fighters.values():
			if f.team_id >= 0 or f.retired or f.stage(y, m) != "amador":
				continue
			var pos := group.bsearch_custom(f, func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level(), false)
			if pos < 4:
				group.insert(pos, f)
				if group.size() > 4:
					group.pop_back()
	else:
		group.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			if a.injury.is_empty() != b.injury.is_empty():
				return b.injury.is_empty()
			return a.condition < b.condition)
		group = group.slice(0, 4)
	var width := content_width() / 2.0 - 60 if UILayout.columns_for(content_width()) > 1 else content_width() - 40
	var panel := UIKit.ink_card(func(card: VBoxContainer):
		var head := UIKit.hbox(UITokens.S2)
		var badge := TeamBadge.new()
		badge.team = t
		badge.custom_minimum_size = Vector2(68, 68)
		head.add_child(badge)
		var labels := UIKit.vbox(0)
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.add_child(UIKit.fit_font(UIKit.label(t.name, "Screen"), UITokens.F_BODY))
		var sub := I18n.t("Amadores livres") if free else I18n.t("Condição da equipe")
		labels.add_child(UIKit.kicker(sub, UIColors.ON_INK_MUTED))
		head.add_child(labels)
		if market_step:
			head.add_child(UIKit.flag(t.nation, 48))
		else:
			var open := UIKit.button(I18n.t("Mercado") if free else I18n.t("Equipe"), "GhostButton",
				func(): UIManager.switch_area("market" if free else "team"))
			open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(open)
		card.add_child(head)
		if not group.is_empty():
			card.add_child(MenuKit.faces(w, group, width, "free" if free else "team"))
	, UITokens.S1)
	MenuArt.photo(panel, MenuArt.GYM, Color(0.23, 0.23, 0.25))
	return panel


func _world_link(w: GameWorld, t: Team, mine: Array) -> Control:
	var net := Career.weekly_net(w)
	var rank := DashKit.best_rank(w, mine)
	if rank == "sem":
		rank = "—"
	var v := UIKit.vbox(UITokens.S1)
	var goal := Scenarios.line(w)
	var items := [["globe", I18n.t("Mundo"), UIManager.push.bind("hub_world"), I18n.t("Temporada, agenda, Combate e notícias")]]
	items.append(["belt", "Circuito mundial", UIManager.push.bind("circuito"), "Agenciar lutas e ver cards"])
	items.append(["play", "CagePulse TV", UIManager.push.bind("highlights"), I18n.t("Lutas e especiais")])
	if Assistant.who(w).is_empty():
		items.push_front(["user", I18n.t("Assistente"), UIManager.push.bind("assistant"), I18n.t("Agenda e candidatos")])
	var actions := MenuKit.grid(items, content_width())
	v.add_child(actions)
	var summary := UIKit.vbox(UITokens.S1)
	if goal != "":
		summary.add_child(UIKit.colored(goal, UIColors.GOLD if Scenarios.state(w) == "ok" else UIColors.ACCENT, "Small", true))
	var numbers := UIKit.hbox(UITokens.S2)
	for item: Array in [[Fmt.money(t.balance), I18n.t("Caixa"), UIColors.RED if t.balance < 0 else UIColors.TEXT],
			[("+" if net > 0 else "") + Fmt.money(net), I18n.t("Fixo por semana"), UIColors.RED if net < 0 else UIColors.GREEN],
			[rank, I18n.t("Melhor ranking"), UIColors.GOLD if rank == "Campeão" else UIColors.TEXT]]:
		var stat := UIKit.vbox(0)
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat.add_child(UIKit.fit_font(UIKit.colored(item[0], item[2], "Section"), UITokens.F_BODY_SMALL))
		stat.add_child(UIKit.fit_font(UIKit.label(item[1], "Caps"), UITokens.F_CAPTION))
		numbers.add_child(stat)
	summary.add_child(numbers)
	var stats := UIKit.tap_row(UIKit.margin(summary, 14, 6, 14, 6), func(): UIManager.push("hub_world"))
	stats.find_child("Tap", true, false).accessibility_name = I18n.t("Mundo")
	stats.custom_minimum_size.y = UITokens.H_BUTTON
	v.add_child(stats)
	return v

func _toggle_desk() -> void:
	_desk_open = not _desk_open
	refresh()


func _refresh_desk(goal: String, event_id: int) -> void:
	_desk_goal = goal
	_desk_event = event_id
	refresh()
