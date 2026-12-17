extends BaseScreen
## Organização (presidente): prestígio, caixa, o que entra e o que sai por noite e por semana,
## as últimas noites e os lançamentos.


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
	c.add_child(UIKit.tabs([["geral", "Panorama"], ["divisoes", "Divisões"], ["caixa", "Caixa"], ["extrato", "Extrato"]], _tab, _select))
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
		budget.add_child(UIKit.label("Reserva operacional", "Section"))
		budget.add_child(UIKit.kv("Em caixa", Fmt.money(t.balance)))
		budget.add_child(UIKit.kv("Meta de 8 semanas", Fmt.money(Org.budget(w) * Org.RESERVE_WEEKS)))
		budget.add_child(UIKit.bar(t.balance, Org.budget(w) * Org.RESERVE_WEEKS, UIColors.GREEN))
		budget.add_child(UIKit.kv("Custo desta semana", Fmt.money(Org.overhead(w))))
		budget.add_child(UIKit.label("Os dividendos preservam seis semanas de orçamento. Os cenários mantêm o prestígio atual e não antecipam distribuição de lucros.", "Small", true))
		for ev: FightEvent in Org.upcoming_events(w).slice(0, 2):
			var id := ev.id
			budget.add_child(UIKit.menu_row("money", ev.name, "Sede, ingressos e loja", func(): UIManager.push("venue", {"id": id})))
		c.add_child(UIKit.card_panel(budget))
		columnize(c, 1, 2)
		return
	var card := UIKit.card("CardHighlight", UITokens.S2)
	var h := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.team = t
	badge.custom_minimum_size = Vector2(88, 88)
	h.add_child(badge)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(t.name, "Section", true))
	v.add_child(UIKit.label("Sigla %s · sede em %s" % [t.short, DataDB.nation_name(t.nation)], "Small"))
	var st := StarsView.new()
	st.star_size = 18
	st.stars = StarsView.from_value(t.reputation)
	v.add_child(st)
	h.add_child(v)
	card.add_child(h)
	card.add_child(UIKit.label("Prestígio %d de 100: atrai público, patrocínio, contrato de TV e compras de pay-per-view. Cresce com noites cheias de estrelas e finalizações; cai com cards vazios, lutas tiradas e noites canceladas." % int(t.reputation), "Small", true))
	c.add_child(UIKit.card_panel(card))
	var fin := UIKit.card("Card", UITokens.S1)
	fin.add_child(UIKit.label("Finanças", "Section"))
	fin.add_child(UIKit.kv("Caixa", Fmt.money(t.balance), UIColors.GREEN if t.balance >= 0.0 else UIColors.RED))
	fin.add_child(UIKit.kv("Folha e estrutura", Fmt.money(-Org.overhead(w)) + "/sem.", UIColors.RED))
	var saving := Org.budget(w) - Org.overhead(w)
	if saving > 0.0:
		fin.add_child(UIKit.kv("Economia semanal", Fmt.money(saving), UIColors.GREEN))
		fin.add_child(UIKit.label("Com menos de oito semanas de reserva, a liga reduz campanhas e adia a expansão. Bolsas e bônus são mantidos.", "Small", true))
	fin.add_child(UIKit.kv("Bônus da noite", "4 × " + Fmt.money(Org.BONUS)))
	var past := Org.past_events(w)
	var total := 0.0
	for ev: FightEvent in past.slice(0, 6):
		total += float(ev.report.get("profit", 0.0))
	if not past.is_empty():
		fin.add_child(UIKit.kv("Últimas %d noites" % mini(6, past.size()), Fmt.money(total), UIColors.GREEN if total >= 0.0 else UIColors.RED))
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
	c.add_child(UIKit.button("Abrir extrato", "GhostButton", func(): _select("extrato")))
	columnize(c, 1, 2, 1)
	TutorialKit.tip(self, "org")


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
			card.add_child(UIKit.kv("Times", "%s %d × %d %s" % [ca.short_name(), int(s["score"][0]), int(s["score"][1]), cb.short_name()]))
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
			card.add_child(UIKit.label("Uma temporada por ano, aberta em fevereiro. Quem vence a final ganha lugar na liga.", "Small", true))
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
		card.add_child(UIKit.label("Próxima noite: %s, %s, em %s." % [nxt.name, GameWorld.fight_date_text(nxt.week), nxt.city], "Muted", true))
	return card
