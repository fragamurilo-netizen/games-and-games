extends BaseScreen
## Organização (presidente). No Panorama, o cartaz da casa com os campeões impressos e as linhas do que sustenta a liga
## (TV, reality, liga rival, as últimas noites); em Divisões, quem precisa de luta de cinturão; no Caixa, as próximas
## semanas, a reserva e o extrato. Com `div`, a mesa daquela categoria (Divisions).

const CashBoard := preload("res://scripts/ui/cash_board.gd")
const Divisions := preload("res://scripts/ui/org_divisions.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")
const Events := preload("res://scripts/ui/screens/org_events_screen.gd")
const NIGHTS := 6
var _tab := "geral"
var _desk: Divisions


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Organização"
	max_content_width = 1700.0
	_tab = String(p.get("tab", "geral"))
	# O saldo do alto da tela abre aqui: o extrato é uma linha do Caixa.
	if _tab == "extrato":
		_tab = "caixa"
	var div := String(p.get("div", ""))
	if div == "" or world() == null:
		return
	_desk = Divisions.new(world(), div)
	var proposed := int(p.get("defense_candidate", -1))
	if proposed >= 0:
		_desk.propose(proposed)
	screen_title = Matchmaker.division_title(div)
	show_nav = false


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	if _desk != null:
		_desk.build(self)
		return
	sections([["geral", "Panorama"], ["divisoes", "Divisões"], ["caixa", "Caixa"]], _tab, func(k: String):
		_tab = k
		set_meta(&"scroll_y", 0)
		refresh())
	match _tab:
		"divisoes":
			Divisions.list(self, w)
		"caixa":
			_cash(w, w.user_team())
		_:
			_overview(w, w.user_team())
			TutorialKit.tip(self, "org")


# --- Panorama -----------------------------------------------------------------------------

func _overview(w: GameWorld, t: Team) -> void:
	var parts: Array = [[HubKit.LOOK, _house(w, t)], [HubKit.ACT, _lines(w, t)], [HubKit.ACT, _past(w)]]
	if Org.real_presidency(w):
		var v := OptionList.new()
		v.add(OptionRow.pick(I18n.t("Presidente"), [["dana", "Dana White"], ["player", I18n.t("Eu mesmo")]], "dana" if w.support.get("dana", true) else "player", func(k: String):
			w.support["dana"] = k == "dana"
			GameManager.save_now()))
		parts.append([HubKit.ACT, v])
	HubKit.arrange(content(), parts)


## O cartaz da casa: o nome em letra de madeira e os donos dos cinturões.
func _house(w: GameWorld, t: Team) -> Control:
	var kings: Array = []
	for d: Dictionary in Promotions.divisions(w):
		var f := w.fighter(int(w.champions.get(String(d["id"]), -1)))
		if f != null:
			kings.append(f)
	var belts := kings.size()
	if kings.size() < 6:
		var stars := w.fighters.values().filter(func(f: Fighter) -> bool: return Org.eligible(w, f) and f not in kings)
		stars.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.popularity > y.popularity)
		kings.append_array(stars.slice(0, 6 - kings.size()))
	var p := CrowdPoster.make(w, kings, null, I18n.t(w.league_name()), OrgLook.of(OrgLook.top_ident(w)),
		[I18n.t("Prestígio %d") % roundi(t.reputation), Fmt.money(t.balance)], Fmt.plural(belts, "campeão", "campeões"))
	p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 12.0, 260.0, 780.0) if HubKit.wide() else clampf(UILayout.viewport.y * 0.5, 520.0, 680.0)
	return p


func _lines(w: GameWorld, t: Team) -> Control:
	TVDeal.ensure(w)
	var left := TVDeal.weeks_left(w)
	var out: Array = [ProgrammeLine.make(I18n.t("Contrato de TV"), Fmt.plural(w.tv_offers.size(), "proposta", "propostas") if TVDeal.pending(w) else "%s · %s" % [TVDeal.partner_of(w)["name"], I18n.t("%d sem.") % left],
		UIManager.push.bind("tv"), UIColors.RED if TVDeal.pending(w) else (UIColors.ORANGE if left <= TVDeal.NOTICE else Color(0, 0, 0, 0)))]
	var show := Reality.state(w)
	out.append(ProgrammeLine.make(I18n.t(Reality.SHOW), {"escolha": I18n.t("Escolher os técnicos"), "casa": I18n.t("No ar"), "final": I18n.t("Final")}.get(show, I18n.t("Em fevereiro")),
		RealitySheet.show.bind(w, refresh), UIColors.RED if show == "escolha" else Color(0, 0, 0, 0)))
	if not w.rival.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Liga rival"), Rival.name(w) if Rival.alive(w) else I18n.t("Fechou"), _rival.bind(w, t)))
	if w.plays_ufc():
		out.append(ProgrammeLine.make(I18n.t("Mercado UFC"), I18n.t("Buscar talentos"), UIManager.push.bind("talentos", {"ufc": true})))
	var abroad := Publico.destaque(w)
	if not abroad.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Popularidade no mundo"), (I18n.t("Em alta: %s") if abroad[1] else "%s") % Publico.nome(abroad[0]), UIManager.push.bind("mapa", {"land": abroad[0]}), UIColors.GREEN if abroad[1] else Color(0, 0, 0, 0)))
	out.append(ProgrammeLine.make(I18n.t("O que mexe no prestígio"), "", _prestige.bind(w, t)))
	return HubKit.index(out)


## O prestígio e o que a última noite fez com ele: em verde o que ajudou, em vermelho o que pesou.
func _prestige(w: GameWorld, t: Team) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Prestígio %d") % roundi(t.reputation), "Section"))
	v.add_child(UIKit.meter(t.reputation, 10))
	v.add_child(UIKit.label(I18n.t("Vai até 100 e atrai público, patrocínio e TV."), "", true))
	var past := Org.past_events(w).filter(func(ev: FightEvent) -> bool: return float(ev.report.get("draw", 0.0)) > 0.0)
	if not past.is_empty():
		var ev: FightEvent = past[0]
		var r := ev.report
		var draw := float(r["draw"])
		var ends := int(r.get("finishes", 0))
		var holes := maxi(0, ev.slots - Org.event_bouts(w, ev).size())
		var crowd := Venue.fill_rep(ev, int(r.get("crowd", 0)))
		v.add_child(UIKit.gap(4))
		v.add_child(UIKit.label(RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), "Section"))
		v.add_child(DuelSheet.facts([
			[I18n.t("Interesse do card"), str(roundi(draw)), UIColors.GREEN if draw >= 50.0 else UIColors.RED],
			[I18n.t("Finalizações e nocautes"), str(ends), UIColors.GREEN if ends > 0 else UIColors.TEXT],
			[I18n.t("Vagas sem luta"), str(holes) if holes > 0 else "", UIColors.RED],
			[I18n.t("Casa"), "%d%%" % roundi(100.0 * float(r.get("crowd", 0)) / maxf(1.0, float(r.get("capacity", 1)))), UIColors.GREEN if crowd > 0.0 else (UIColors.RED if crowd < 0.0 else UIColors.TEXT)]]))
	UIManager.show_modal(v, true)


## As últimas noites em cartazes, com quem venceu a luta principal e o que cada uma deixou no caixa.
func _past(w: GameWorld) -> Control:
	var past := Org.past_events(w)
	if past.is_empty():
		return null
	var v := UIKit.vbox(8)
	v.add_child(UIKit.section_header(I18n.t("Últimas noites"), I18n.t("Contas"), _nights.bind(w, past)))
	var strip := HubKit._strip(v)
	for ev: FightEvent in past.slice(0, NIGHTS):
		var one := UIKit.vbox(2)
		var p := FightPoster.of_bout(w, Events.headliner(w, ev), ev, true).open(UIManager.push.bind("org_event", {"id": ev.id}))
		p.custom_minimum_size = Vector2(186, 250)
		one.add_child(p)
		var profit := float(ev.report.get("profit", 0.0))
		var money := UIKit.colored(("+" if profit > 0.0 else "") + Fmt.money(profit), UIColors.GREEN if profit >= 0.0 else UIColors.RED, "Small")
		money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		one.add_child(money)
		strip.add_child(one)
	return v


## As noites que já fecharam: a luta principal e o que cada uma deixou.
func _nights(w: GameWorld, past: Array) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Últimas noites"), "Section"))
	var list := UIKit.vbox(0)
	for ev: FightEvent in past.slice(0, NIGHTS * 2):
		var profit := float(ev.report.get("profit", 0.0))
		list.add_child(ProgrammeLine.say(RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), ("+" if profit > 0.0 else "") + Fmt.money(profit), func():
			UIManager.close_modal()
			UIManager.push("org_event", {"id": ev.id}), GameWorld.fight_date_text(ev.week, true, ev.weekday()), UIColors.GREEN if profit >= 0.0 else UIColors.RED))
	v.add_child(list)
	UIManager.show_modal(v, true)


## A liga rival lado a lado com a casa, quem ela levou e a próxima noite dela.
func _rival(w: GameWorld, t: Team) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	if not Rival.alive(w):
		v.add_child(UIKit.label(Rival.name(w), "Section"))
		v.add_child(UIKit.label(I18n.t("Fechou as portas em %s. Quem lutava lá voltou ao ranking.") % GameWorld.week_text(int(w.rival["closed"])), "", true))
		UIManager.show_modal(v, true)
		return
	var next: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == "rival" and e.week >= w.week and not e.done and (next == null or e.week < next.week):
			next = e
	if next != null:
		var p := HubKit.sized(FightPoster.of_bout(w, Circuit.spotlight(w, next), next))
		p.custom_minimum_size.y = 420.0
		v.add_child(p)
	var theirs := Rival.roster(w)
	var house := w.fighters.values().filter(func(f: Fighter) -> bool: return Org.eligible(w, f)).size()
	v.add_child(PaperSheet.of(PaperTable.make("", [w.league_short(), Rival.short(w)], [
		[I18n.t("Prestígio"), str(roundi(t.reputation)), str(roundi(Rival.pres(w)))],
		[I18n.t("Caixa"), Fmt.money(t.balance), Fmt.money(float(w.rival.get("cash", 0.0)))],
		[I18n.t("Elenco"), str(house), str(theirs.size())]], FightPoster.INK).versus()))
	var k := Rival.market_k(w)
	v.add_child(DuelSheet.facts([
		[I18n.t("Estrelas que ela levou"), str(int(w.rival.get("taken", 0)))],
		[I18n.t("Estrelas que você segurou"), str(int(w.rival.get("kept", 0)))],
		[I18n.t("Pay-per-view e patrocínio"), "-%d%%" % roundi((1.0 - k) * 100.0) if k < 0.999 else "", UIColors.RED]]))
	var gone: Array = theirs.filter(func(f: Fighter) -> bool: return f.promo.has("rvo"))
	if not gone.is_empty():
		var rows := UIKit.vbox(0)
		for f: Fighter in gone.slice(0, 5):
			var r := PaperRow.of(w, f, func():
				UIManager.close_modal()
				UIManager.push("fighter", {"id": f.id}))
			r.under = Matchmaker.division_name(f.division)
			r.side = GameWorld.week_short(int(f.promo["rv"]))
			r.low = I18n.t("pode voltar")
			rows.add_child(r)
		v.add_child(UIKit.label(I18n.t("Saíram daqui"), "Section"))
		v.add_child(PaperSheet.of(rows))
	UIManager.show_modal(v, true)


# --- Caixa --------------------------------------------------------------------------------

func _cash(w: GameWorld, t: Team) -> void:
	var board := CashBoard.new()
	board.setup(w)
	var page := beside(board, 1.0)
	var weeks := maxf(0.0, t.balance) / maxf(1.0, Org.budget(w))
	var full := weeks >= Org.RESERVE_WEEKS
	var v := UIKit.vbox(6)
	v.add_child(UIKit.section_header(I18n.t("Reserva da liga")))
	v.add_child(UIKit.meter(clampf(weeks / Org.RESERVE_WEEKS, 0.0, 1.0) * 100.0, 10))
	var saving := Org.budget(w) - Org.overhead(w)
	v.add_child(DuelSheet.facts([
		[I18n.t("Dura %s") % Fmt.plural(floori(weeks), "semana", "semanas"), I18n.t("Meta de %d") % roundi(Org.RESERVE_WEEKS), UIColors.GREEN if full else UIColors.ORANGE],
		[I18n.t("Custo desta semana"), Fmt.money(Org.overhead(w))],
		[I18n.t("Economia da semana"), Fmt.money(saving) if saving > 0.0 else "", UIColors.GREEN],
		[I18n.t("Bônus por noite"), "4 × " + Fmt.money(Org.BONUS)]]))
	if not full:
		v.add_child(UIKit.label(I18n.t("Abaixo da meta, a liga corta campanhas e adia expansões."), "Small", true))
	page.add_child(v)
	var lines: Array = [ProgrammeLine.make(I18n.t("Extrato"), "", _ledger.bind(t))]
	for ev: FightEvent in Org.upcoming_events(w).slice(0, 2):
		lines.append(ProgrammeLine.make(I18n.t("Sede de %s") % RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), ev.city, UIManager.push.bind("venue", {"id": ev.id})))
	page.add_child(HubKit.index(lines))


func _ledger(t: Team) -> void:
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S3)
		v.add_child(UIKit.label(I18n.t("Extrato"), "Section"))
		v.add_child(CashBoard.ledger(t))
		return v)
