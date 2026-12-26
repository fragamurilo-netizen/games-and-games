extends BaseScreen
## Organização (presidente): prestígio, caixa, o que entra e o que sai por noite e por semana,
## as últimas noites e os lançamentos.


const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
const CashBoard := preload("res://scripts/ui/cash_board.gd")
const Divisions := preload("res://scripts/ui/org_divisions.gd")
var _tab := "geral"
var _division := ""
var _kind := ""
var _selected: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Organização"
	_tab = String(p.get("tab", "geral"))
	_division = String(p.get("div", ""))
	var proposed := int(p.get("defense_candidate",-1))
	if _division != "" and proposed >= 0:
		_kind = "title"
		_selected = [proposed]
	if _division != "":
		screen_title = Matchmaker.division_title(_division)
		show_nav = false


func _select(key: String) -> void:
	_tab = key
	refresh()
	scroll_to_top()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var t := w.user_team()
	screen_subtitle = t.name
	UIManager.refresh_chrome()
	var c := reset()
	if w.is_president() and _division != "":
		Divisions.detail(self, w, c, _division)
		return
	sections([["geral", "Panorama"], ["divisoes", "Divisões"], ["caixa", "Caixa"], ["extrato", "Extrato"]], _tab, func(k: String):
		_tab = k
		refresh())
	if _tab == "divisoes":
		Divisions.list(w, c)
		columnize(c, 2, 2)
		return
	if _tab == "extrato":
		c.add_child(UIKit.kv("Saldo em caixa", Fmt.money(t.balance)))
		c.add_child(CashBoard.ledger(t))
		return
	if _tab == "caixa":
		var board := CashBoard.new()
		board.setup(w)
		c.add_child(board)
		var budget := UIKit.card("Card", 6)
		var heading := UIKit.hbox(6)
		var label := UIKit.label(I18n.t("Reserva operacional"), "Section")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(label)
		heading.add_child(UIKit.help(I18n.t("Dividendos e projeções"), I18n.t("A distribuição de lucros preserva seis semanas de orçamento. A projeção usa o prestígio atual e exclui dividendos futuros.")))
		budget.add_child(heading)
		budget.add_child(UIKit.kv("Em caixa", Fmt.money(t.balance)))
		budget.add_child(UIKit.kv("Meta de 8 semanas", Fmt.money(Org.budget(w) * Org.RESERVE_WEEKS)))
		budget.add_child(UIKit.bar(t.balance, Org.budget(w) * Org.RESERVE_WEEKS, UIColors.GREEN))
		budget.add_child(UIKit.kv("Custo desta semana", Fmt.money(Org.overhead(w))))
		for ev: FightEvent in Org.upcoming_events(w).slice(0, 2):
			var id := ev.id
			budget.add_child(UIKit.menu_row("money", ev.name, "Sede, ingressos e loja", func(): UIManager.push("venue", {"id": id})))
		c.add_child(UIKit.card_panel(budget))
		columnize(c, 1, 2)
		return
	var past := Org.past_events(w)
	var identity := UIKit.ink_card(_identity.bind(w, t), 12)
	ArenaArt.house(identity, t)
	c.add_child(identity)
	var fin := UIKit.card("Card", UITokens.S2)
	fin.add_child(UIKit.section_header(I18n.t("Finanças"), I18n.t("Extrato"), _select.bind("extrato")))
	var figures := UIKit.hbox(6)
	figures.add_child(Metrics.number(Fmt.money(t.balance), I18n.t("Caixa"), UIColors.GREEN if t.balance >= 0 else UIColors.RED))
	figures.add_child(Metrics.number(Fmt.money(-Org.overhead(w)), I18n.t("Custo semanal")))
	figures.add_child(Metrics.number("4 × " + Fmt.money(Org.BONUS), I18n.t("Bônus da noite")))
	fin.add_child(figures)
	var goal := Org.budget(w) * Org.RESERVE_WEEKS
	if goal > 0:
		var reserve := UIKit.hbox(10)
		reserve.add_child(UIKit.label(I18n.t("Reserva"), "Caps"))
		var bar := UIKit.bar(t.balance, goal, UIColors.GREEN if t.balance >= goal else UIColors.ORANGE)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reserve.add_child(bar)
		reserve.add_child(UIKit.label(I18n.t("%d sem.") % floori(maxf(0.0, t.balance) / Org.budget(w)), "Value"))
		reserve.add_child(UIKit.help(I18n.t("Reserva operacional"), I18n.t("Meta de %d semanas. Abaixo da meta, a liga reduz campanhas e adia expansões. Bolsas e bônus são mantidos.") % Org.RESERVE_WEEKS))
		fin.add_child(reserve)
	var saving := Org.budget(w) - Org.overhead(w)
	if saving > 0.0:
		fin.add_child(Metrics.line("shield", I18n.t("Economia de %s por semana") % Fmt.money(saving), UIColors.GREEN))
	if not past.is_empty():
		var total := 0.0
		for ev: FightEvent in past.slice(0, 6):
			total += float(ev.report.get("profit", 0.0))
		fin.add_child(UIKit.kv(I18n.t("Últimas %d noites") % mini(6, past.size()), Fmt.money(total), UIColors.GREEN if total >= 0.0 else UIColors.RED))
	c.add_child(UIKit.card_panel(fin))
	c.add_child(EventKit.tv_card(w, func(): UIManager.push("tv")))
	c.add_child(UIKit.card_panel(_reality_card(w)))
	if not w.rival.is_empty():
		c.add_child(UIKit.card_panel(_rival_card(w)))
	if not past.is_empty():
		c.add_child(UIKit.section_header("Últimas noites", "Todas", func(): UIManager.switch_area("events")))
		for ev: FightEvent in past.slice(0, 3):
			var id := ev.id
			c.add_child(OrgKit.event_card(w, ev, func(): UIManager.push("org_event", {"id": id})))
	columnize(c, 1, 2, 1)
	if Org.real_presidency(w):
		c.add_child(UIKit.setting("Presidente", UIKit.segment([["dana","Dana White"],["player",I18n.t("Eu mesmo")]], "dana" if w.support.get("dana", true) else "player", func(k: String):
			w.support["dana"] = k == "dana"
			GameManager.save_now()
			refresh())))
	TutorialKit.tip(self, "org")


func _identity(card: VBoxContainer, w: GameWorld, t: Team) -> void:
	var head := UIKit.hbox(16)
	head.custom_minimum_size.y = 146
	var badge := TeamBadge.new()
	badge.team = t
	badge.custom_minimum_size = Vector2(104, 104)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(badge)
	var bio := UIKit.vbox(4)
	bio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio.alignment = BoxContainer.ALIGNMENT_CENTER
	bio.add_child(UIKit.fit_font(UIKit.label(t.name, "Title"), 22))
	var location := UIKit.hbox(9)
	location.add_child(Flag.make(t.nation, 30))
	var hq := UIKit.fit_font(UIKit.label(DataDB.nation_name(t.nation), "Small"), 17)
	hq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location.add_child(hq)
	bio.add_child(location)
	head.add_child(bio)
	var prestige := UIKit.vbox(0)
	prestige.alignment = BoxContainer.ALIGNMENT_CENTER
	var score := UIKit.colored(str(roundi(t.reputation)), UIColors.TEXT, "Stat")
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prestige.add_child(score)
	prestige.add_child(UIKit.label(I18n.t("Prestígio"), "Caps"))
	head.add_child(prestige)
	head.add_child(UIKit.help(I18n.t("Prestígio"), I18n.t("A escala vai até 100. Estrelas e finalizações ajudam a atrair público, patrocínio e TV. Cancelamentos e cards vazios reduzem o prestígio.")))
	card.add_child(head)
	card.add_child(UIKit.bar(t.reputation, 100, UIColors.L_RED, 6))
	var actions := UIKit.hbox(8)
	var routes := [
		["belt", I18n.t("Divisões"), _select.bind("divisoes")],
		["glove", I18n.t("Eventos"), UIManager.switch_area.bind("events")],
	]
	if w.plays_ufc():
		routes.push_front(["search", I18n.t("Mercado"), UIManager.push.bind("talentos", {"ufc":true})])
	for action: Array in routes:
		var item := UIKit.hbox(7)
		item.alignment = BoxContainer.ALIGNMENT_CENTER
		item.add_child(UIKit.icon_rect(action[0], 24, UIColors.ON_INK))
		var title := UIKit.colored(action[1], UIColors.ON_INK, "Caps")
		title.add_theme_font_size_override(&"font_size", 21)
		title.uppercase = true
		item.add_child(title)
		var target := UIKit.tap_row(item, action[2], "CardFlat")
		target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		target.custom_minimum_size.y = 66
		target.find_child("Tap", true, false).accessibility_name = action[1]
		actions.add_child(target)
	card.add_child(actions)


## O reality (Reality): a escolha dos técnicos, o placar dos times, quem segue na casa, a final e
## os campeões das temporadas passadas.
func _reality_card(w: GameWorld) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var s := Reality.season(w)
	var st := Reality.state(w)
	var head := UIKit.hbox(UITokens.S1)
	var nm := UIKit.label(Reality.SHOW + (" %d" % int(s["n"]) if not s.is_empty() else ""), "Section")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	var tag: String = {"escolha": "Escolha", "casa": "No ar", "final": "Final"}.get(st, "Reality")
	head.add_child(UIKit.pill(tag, UIColors.RED if st in ["escolha", "casa", "final"] else UIColors.MUTED))
	card.add_child(head)
	match st:
		"escolha":
			card.add_child(UIKit.label("Escolha a dupla de técnicos até %s. Sem escolha, vai a primeira." % GameWorld.week_text(int(s["until"])), "Small", true))
			card.add_child(UIKit.button("Escolher os técnicos", "InkButton", func(): RealitySheet.open(w, refresh)))
		"casa", "final":
			var ca := w.fighter(int(s["c"][0]))
			var cb := w.fighter(int(s["c"][1]))
			var teams := UIKit.hbox(10)
			var red := FightKit.cutout(w, ca, 88)
			var blue := FightKit.cutout(w, cb, 88, true)
			if not UIColors.light:
				BrandBackdrop.portrait_panel(red)
				BrandBackdrop.portrait_panel(blue)
			teams.add_child(red)
			teams.add_child(Metrics.number(str(int(s.score[0])), ca.short_name()))
			teams.add_child(UIKit.label("×", "Section"))
			teams.add_child(Metrics.number(str(int(s.score[1])), cb.short_name()))
			teams.add_child(blue)
			card.add_child(teams)
			card.add_child(UIKit.kv("Categoria", Matchmaker.division_name(String(s["div"]), true)))
			if st == "casa":
				card.add_child(UIKit.kv("Rodada", Reality.round_name(int(s["round"]))))
				var alive := Reality.alive(w)
				card.add_child(UIKit.kv("Na casa", Fmt.plural(alive.size(), "prospecto", "prospectos")))
				var nxt := Reality.next_episode(w)
				if nxt != null:
					card.add_child(UIKit.label("Próximo episódio: %s." % GameWorld.fight_date_text(nxt.week), "Muted", true))
			else:
				var fb := w.bout(int(s.get("fb", -1)))
				var ev := w.event(int(s.get("fin", -1)))
				if fb != null and ev != null:
					var id := ev.id
					card.add_child(UIKit.tap_row(UIKit.label("Final: %s vs %s na %s, %s" % [w.fighter(fb.a).short_name(), w.fighter(fb.b).short_name(), ev.name, GameWorld.fight_date_text(ev.week)], "Small", true),
						func(): UIManager.push("org_event", {"id": id}), "CardFlat"))
		_:
			card.add_child(Metrics.line("trophy", I18n.t("Fevereiro  ·  Contrato para quem vencer")))
	var past: Array = w.reality.get("past", [])
	for i in range(past.size() - 1, maxi(-1, past.size() - 4), -1):
		var p: Dictionary = past[i]
		var wid := int(p["win"])
		card.add_child(UIKit.tap_row(UIKit.label("%d · %s, do time de %s" % [int(p["y"]), String(p["name"]), String(p.get("wc", ""))], "Small", true),
			func(): UIManager.push("fighter", {"id": wid}), "CardFlat"))
	return card


## A liga rival (Rival): prestígio, caixa, quem ela levou da organização e a próxima noite.
func _rival_card(w: GameWorld) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(UITokens.S1)
	var nm := UIKit.label("Liga rival", "Section")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	head.add_child(UIKit.pill(Rival.name(w) if Rival.alive(w) else "Fechou", UIColors.RED if Rival.alive(w) else UIColors.MUTED))
	card.add_child(head)
	if not Rival.alive(w):
		card.add_child(UIKit.label("A %s fechou as portas em %s. Quem lutava lá voltou ao ranking." % [Rival.name(w), GameWorld.week_text(int(w.rival["closed"]))], "Small", true))
		return card
	var lst := Rival.roster(w)
	var mine: Array = lst.filter(func(f: Fighter) -> bool: return f.promo.has("rvo"))
	card.add_child(UIKit.kv("Prestígio", str(int(round(Rival.pres(w))))))
	card.add_child(UIKit.kv("Caixa", Fmt.money(float(w.rival.get("cash", 0.0)))))
	card.add_child(UIKit.kv("Elenco", Fmt.plural(lst.size(), "lutador", "lutadores")))
	card.add_child(UIKit.kv("Estrelas levadas e seguradas", "%d e %d" % [int(w.rival.get("taken", 0)), int(w.rival.get("kept", 0))]))
	var k := Rival.market_k(w)
	if k < 0.999:
		card.add_child(UIKit.kv("Pay-per-view e patrocínio", "-%d%%" % int(round((1.0 - k) * 100.0)), UIColors.RED))
	for f: Fighter in mine.slice(0, 3):
		var id := f.id
		card.add_child(UIKit.tap_row(UIKit.label("%s · volta em %s" % [f.display_name(), GameWorld.week_text(int(f.promo["rv"]))], "Small", true), func(): UIManager.push("fighter", {"id": id}), "CardFlat"))
	var nxt: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == "rival" and e.week >= w.week and not e.done and (nxt == null or e.week < nxt.week):
			nxt = e
	if nxt != null:
		card.add_child(Metrics.line("card", "%s  ·  %s  ·  %s" % [nxt.name, GameWorld.fight_date_text(nxt.week), nxt.city]))
	return card
