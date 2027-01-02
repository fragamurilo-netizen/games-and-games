extends RefCounted
## As noites de uma liga: o cartaz da próxima, o aviso pelo correio, a parede das seguintes e os resultados, com quem
## venceu a principal de cada uma.

const LeagueFile := preload("res://scripts/ui/components/league_file.gd")
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const GAP := 12
## Quantos resultados aparecem antes de pedir mais.
const LAST := 6


static func build(s: BaseScreen, lg: LeagueFile, state: Dictionary, again: Callable) -> void:
	var w := lg.w
	var shown: FightEvent = lg.lead if lg.lead != null else (lg.past.front() if not lg.past.is_empty() else null)
	var page := s.beside(bill(s, w, shown) if shown != null else nothing(s, lg), 0.92)
	page.add_child(notices(lg, again))
	# Em pé a próxima noite já está no cartaz grande.
	var coming := lg.next if s.look != null else lg.next.slice(1)
	if not coming.is_empty():
		page.add_child(UIKit.section_header("Próximas noites"))
		_wall(s, w, page, coming)
	_results(s, lg, state, page, lg.past if lg.lead != null or s.look != null else lg.past.slice(1), again)


static func _go(ev: FightEvent) -> Callable:
	return UIManager.push.bind("event", {"id": ev.id})


## Uma noite grande: o cartaz, quando é e onde passa.
static func bill(s: BaseScreen, w: GameWorld, ev: FightEvent) -> Control:
	var v := UIKit.vbox(10)
	var poster := HubKit.sized(FightPoster.of_bout(w, Guide.main(w, ev), ev).open(_go(ev)))
	if UILayout.side_by_side():
		poster.custom_minimum_size.y = clampf(LeagueMast.free_height() - 96.0, 220.0, 680.0)
	v.add_child(poster)
	var n := Card.bouts(w, ev).filter(func(b: Bout) -> bool: return b.status != "cancelada").size()
	var air := LeagueFile.channel_of(OrgLook.of_event(w, ev))
	v.add_child(DuelSheet.facts([
		[SeasonKit.cap(I18n.t(w.weeks_from_now(ev.week))), Fmt.plural(n, "luta", "lutas") if n > 0 else I18n.t("Card em montagem")],
		[I18n.t("Transmissão"), air]]))
	return v


## Sem noite marcada nem passada: a capa da casa sozinha.
static func nothing(s: BaseScreen, lg: LeagueFile) -> Control:
	var p := LeaguePoster.make(lg.w, lg.look, lg.star(), lg.short(), I18n.t("Sem noite marcada"))
	p.custom_minimum_size.y = clampf(LeagueMast.free_height(), 260.0, 620.0) if UILayout.side_by_side() else s.content_width() * 0.98
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## O que chega no correio desta liga.
static func notices(lg: LeagueFile, again: Callable) -> Control:
	var cfg := Watch.settings(lg.w, lg.route)
	var v := OptionList.new()
	v.add(OptionRow.pick(I18n.t("Avisar no correio"), [["off", I18n.t("Nada")], ["belts", I18n.t("Lutas de cinturão")], ["cards", I18n.t("Todas as noites")], ["targets", I18n.t("Quem eu sigo")]],
		String(cfg.get("mode", "off")), func(mode: String):
			Watch.configure(lg.w, lg.route, mode, String(cfg.get("div", "")))
			GameManager.save_now()))
	return v


static func _wall(s: BaseScreen, w: GameWorld, page: VBoxContainer, nights: Array) -> void:
	var room := s.content_width()
	var grid := GridContainer.new()
	grid.columns = clampi(roundi(room / (270.0 if AppSettings.only_3d() else 235.0)), 2, 5)
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	page.add_child(grid)
	var each := floorf((room - GAP * (grid.columns - 1)) / grid.columns)
	# Uma fileira cheia basta; a agenda inteira tem a página dela.
	var n := mini(nights.size(), grid.columns * 2)
	for ev: FightEvent in nights.slice(0, n):
		var p := FightPoster.of_bout(w, Guide.main(w, ev), ev, true).open(_go(ev))
		p.custom_minimum_size = Vector2(each, roundf(each * 1.28))
		grid.add_child(p)
		if s.look != null:
			s.look.follow(p.find_child("Tap", true, false) as BaseButton, str(ev.id), bill.bind(s, w, ev))


static func _results(s: BaseScreen, lg: LeagueFile, state: Dictionary, page: VBoxContainer, nights: Array, again: Callable) -> void:
	if nights.is_empty():
		return
	page.add_child(UIKit.section_header("Resultados"))
	var rows := UIKit.vbox(0)
	var n := mini(nights.size(), int(state.get("limit", LAST)))
	for ev: FightEvent in nights.slice(0, n):
		rows.add_child(result(s, lg.w, ev, lg.second()))
	page.add_child(PaperSheet.of(rows, 0))
	if nights.size() > n:
		page.add_child(UIKit.button("Ver mais", "GhostButton", func():
			state["limit"] = n + 12
			again.call()))


## A principal de uma noite que já foi: quem venceu, como, e qual era a noite.
static func result(s: BaseScreen, w: GameWorld, ev: FightEvent, second: Color) -> Control:
	var b := Guide.main(w, ev)
	var what := "%s · %s" % [RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), GameWorld.week_short(ev.week)]
	if b == null:
		var row := PaperRow.plain(what, _go(ev))
		row.under = ev.city
		return row
	var line := CardBill.Row.new().setup(w, b, func(_b: Bout): _go(ev).call(), true, second).about(what)
	if s.look != null:
		s.look.follow(line, str(ev.id), bill.bind(s, w, ev))
	return line
