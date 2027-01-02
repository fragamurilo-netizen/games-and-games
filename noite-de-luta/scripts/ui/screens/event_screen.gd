extends BaseScreen
const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
static var _studio_runtime: GDScript
## Card de uma noite visto de fora (empresário, fã): o termômetro de hype com os motivos e as
## lutas em blocos, da principal para as preliminares, com o resultado quando já foi. Tocar numa
## luta mostra por que ela vende e leva ao perfil dos dois.


const Pack := preload("res://scripts/ui/brand/org_package.gd")
const Desk := preload("res://scripts/ui/components/competition_desk.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")
const UfcCard := preload("res://scripts/ui/ufc_card.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
const Diary := preload("res://scripts/ui/card_diary_kit.gd")
const Tournament := preload("res://scripts/ui/tournament_path_kit.gd")
const ScaleKit = preload("res://scripts/ui/scale_kit.gd")
const ReignArt := preload("res://scripts/ui/title_art_kit.gd")
const Report := preload("res://scripts/systems/post_fight_report.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1380


func _cover(c: VBoxContainer, w: GameWorld, ev: FightEvent, p: Dictionary) -> void:
	var series := Promotions.series_route(p.ident)
	var wide := content_width() >= 1080
	var origin := UIManager.push.bind("competicao", {"series":series})
	var cols := Desk.columns(c,wide,1.5)
	# Preserva a arte de abertura e os horários da grade licenciada.
	if OrgMarks.logo(p.ident) != null:
		cols[0].add_child(EventPoster.make(w,ev))
	else:
		cols[0].add_child(Desk.Cover.new().setup(w,p,ev,356 if wide else 326))
		cols[0].add_child(Editorial.details(w,ev,p.ident))
	var caption := String(p.channel) + "    /    " + I18n.t("Ver liga")
	cols[1].add_child(Desk.mast(p,origin,caption))
	if wide:
		var links := []
		for it: Array in [["radar","Radar","Observar os atletas desta liga","search"],["forma","Balanço","Resultados por categoria","chart"],["video","Vídeos","Rever lutas da organização","play"]]:
			var cb := UIManager.push.bind("competicao",{"series":series,"tab":it[0]})
			links.append(UIKit.menu_row(it[3],I18n.t(it[1]),I18n.t(it[2]),cb))
		cols[1].add_child(UIKit.menu_group(links))


func refresh() -> void:
	var w := world()
	var ev := w.event(int(params["id"]))
	var c := reset()
	if ev == null:
		c.add_child(UIKit.state_block("empty", "Evento não encontrado"))
		return
	screen_title = RealOrgs.title_of(w, ev)
	screen_subtitle = "%s · %s" % [ev.city, GameWorld.fight_date_text(ev.week, true, ev.weekday())]
	UIManager.refresh_chrome()
	var lst := Card.bouts(w, ev)
	# Cartaz da noite (logo, nome, luta principal e grade da transmissão) e, embaixo, a ficha da
	# organização com as regras da casa.
	var pack := Pack.of(OrgLook.of_event(w,ev))
	_cover(c,w,ev,pack)
	# A noite do Contender Series é uma cena só: quem ficou com contrato, na mesma tela em que se escolhe (presidente).
	var series := ContenderKit.cabe(w, ev)
	if series:
		c.add_child(ContenderKit.noite(w, ev, content_width(), func(b: Bout): _bout_sheet(w, ev, b), refresh))
	_event_reigns(w, ev, lst, c)
	var journal := Diary.section(w,ev,bool(params.get("diary",false)),func():
		params["diary"] = not bool(params.get("diary",false))
		refresh())
	if journal != null:
		c.add_child(journal)
	var chosen := w.bout(int(params.get("bout",-1)))
	if Tournament.Path.valid(chosen) and chosen.event_id == ev.id and ev.kind == "vfl" and ev.bouts.has(chosen.id) \
			and chosen.status in ["marcada","feita"] and w.fighter(chosen.a) != null and w.fighter(chosen.b) != null:
		c.add_child(Tournament.featured(w,ev,chosen))
	elif not series:
		var featured := Cycle.featured(w,ev,Cycle.spotlight(w,ev,int(params.get("bout",-1))))
		if featured != null:
			c.add_child(featured)
	if lst.any(func(b: Bout) -> bool: return not b.reel.is_empty()):
		c.add_child(UIKit.button("CagePulse TV", "InkButton", func(): UIManager.push("highlights", {"event": ev.id})))
	var ufc := Promotions.org_key(w, ev) == "ufc"
	var groups := Card.air_blocks(w, ev) if ufc else {}
	var selection := "ufc_tab" if ufc else "event_tab"
	if ufc:
		c.add_child(UfcCard.tabs(groups, params, "Evento", refresh))
	else:
		var items := [] if series else [["main", "Resultados" if ev.done else "Card"]]
		var has_draw := ev.kind == "vfl" and lst.any(func(b: Bout) -> bool: return b.lg.begins_with("vfl:"))
		if has_draw:
			items.append(["bracket", "Torneio"])
		elif params.get(selection) == "bracket":
			params[selection] = "main"
		items.append(["info", "Evento"])
		if items.size() > 1:
			var tabs := UIKit.tabs(items, String(params.get(selection, "main")), func(key: String):
				params[selection] = key
				refresh())
			Desk.style_tabs(tabs,pack)
			c.add_child(tabs)
	var tab := "info" if series else String(params.get(selection, "main"))
	if tab == "info":
		if ufc:
			UfcCard.agenda_link(c, w, ev)
		_details(c, w, ev, lst)
		if not lst.is_empty() and not ev.done and ev.week >= w.week:
			c.add_child(EventKit.thermometer(Hype.event(w, ev)))
		return
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Card ainda vazio", "As lutas desta noite ainda não foram anunciadas."))
		return
	if ev.done and ev.week < w.week - 38 and not (w.is_president() and ev.tier == 2 and ev.week >= w.week - 104):
		if ev.kind == "vfl":
			c.add_child(UIKit.label("Card antigo: as finais da temporada ficam no arquivo por cinco anos.", "Muted", true))
		else:
			c.add_child(UIKit.label("Noite antiga: do card ficam guardadas as lutas de cinturão%s." % ("" if w.is_president() else " e as da sua equipe"), "Muted", true))
	var show_fight := func(b: Bout): _bout_sheet(w, ev, b)
	if ufc:
		c.add_child(UfcCard.fights(w, ev, tab, groups[tab], show_fight))
	elif tab == "bracket":
		c.add_child(EventKit.tournament(w, ev, show_fight))
	else:
		c.add_child(EventKit.card_blocks(w, ev, show_fight))


func _event_reigns(w: GameWorld, ev: FightEvent, bouts: Array, c: VBoxContainer) -> void:
	if not ev.done:
		return
	var shown := 0
	for b: Bout in bouts:
		if b.status != "feita":
			continue
		var track := Report.title(w, b)
		if track.is_empty() or not bool(track.known) or bool(track.void):
			continue
		for action: Array in track.events:
			var kind := String(action[0])
			if kind not in ["won", "defended", "retained"]:
				continue
			var f := w.fighter(int(action[1]))
			if f == null:
				continue
			c.add_child(ReignArt.band(kind, ReignArt.result_headline(kind, f.display_name()), String(track.label), true))
			shown += 1
			if shown >= 2:
				return


func _bout_sheet(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var v := UIKit.vbox(UITokens.S2)
	var s: Dictionary = _studio().scope(Promotions.identity(w, ev))
	v.custom_minimum_size.x = minf(560.0, maxf(0.0, get_viewport_rect().size.x-80.0))
	_studio().header(v, s, Card.slot_name(Card.air_slot(w, ev, b)), "%s vs %s" % [fa.display_name(), fb.display_name()])
	if b.status == "feita" and (b.result.has("post_fight") or b.result.has("career_impact")):
		v.add_child(preload("res://scripts/ui/post_fight_kit.gd").build(w, b))
	if b.weigh.get("kg",[]).size() == 2 or (b.week == w.week and b.status == "marcada" and not FightWeek.has_incident(w,b.id)):
		v.add_child(ScaleKit.entry(w,b,refresh))
	if SemanaKit.tem(w, b):
		v.add_child(SemanaKit.entry(w, b, refresh))
	if b.status == "marcada":
		v.add_child(EventKit.thermometer(Hype.bout(w, b), "Hype da luta", "", false, 5))
		EventKit.add_journeys(v, w, b)
		v.add_child(ReadKit.matchup(w, b))
	var rows: Array = []
	if Tournament.Path.valid(b) and b.status == "feita":
		rows.append(UIKit.menu_row("list","Ver consequências", "", Tournament.show_result.bind(w,ev,b)))
	elif Tournament.can_prepare(w,ev,b):
		rows.append(UIKit.menu_row("glove","Preparar a luta",GameWorld.fight_date_text(b.week),Tournament.open_plan.bind(b)))
	elif Cycle.Impact.applies(w,ev,b) and b.status == "feita":
		v.add_child(Cycle.impact_rows(w,b))
	elif Cycle.openable(w,ev,b):
		rows.append(UIKit.menu_row("glove","Preparar a luta",GameWorld.fight_date_text(b.week),Cycle.prepare.bind(w,ev,b)))
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		rows.append(UIKit.menu_row("user", f.display_name(), "%s · %s" % [w.rank_text(f), f.record_text()], func():
			UIManager.close_modal()
			UIManager.push("fighter", {"id": fid})))
	if not b.reel.is_empty():
		rows.push_front(UIKit.menu_row("play", "CagePulse TV", "", func():
			UIManager.close_modal()
			UIManager.push("replay", {"bout": b.id})))
	v.add_child(UIKit.menu_group(rows))
	if b.result.has("damage"):
		v.add_child(UIKit.button(I18n.t("Mapa de danos"), "InkButton", func(): DamageMap.show_report(w, b, b.result["damage"])))
	UIManager.show_modal(v, true)


func _details(c: VBoxContainer, w: GameWorld, ev: FightEvent, lst: Array) -> void:
	var ident := Promotions.identity(w, ev)
	var head := UIKit.card("Card", UITokens.S1)
	var hh := UIKit.hbox(8)
	# Com o logo no cartaz, o nome da organização não se repete aqui: fica a contagem de lutas.
	var org_name := String(ident.get("name", Rankings.tier_name(ev.tier)))
	var tl := UIKit.label("Card da noite" if OrgMarks.logo(ident) != null else org_name, "Section")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hh.add_child(tl)
	hh.add_child(UIKit.label(Fmt.plural(lst.size(), "luta", "lutas"), "H3"))
	head.add_child(hh)
	if OrgMarks.logo(ident) == null:
		var look := OrgLook.of(ident)
		if not ev.done:
			head.add_child(UIKit.label("%s (%s)" % [Broadcast.schedule_line(ev, w), Broadcast.time_zone(w, ev)], "Meta", true))
			head.add_child(UIKit.label(Broadcast.week_line(w, ev), "Meta", true))
			if not String(look.channel).is_empty():
				head.add_child(UIKit.label(I18n.t("Ao vivo: %s") % look.channel, "Meta"))
		var phase := Leagues.event_line(w, ev)
		if phase != "":
			head.add_child(UIKit.label(phase, "Meta", true))
	var pl := Promotions.profile_line(w, ev)
	if pl != "":
		var pll := UIKit.label(pl, "Meta", true)
		pll.add_theme_color_override("font_color", UIColors.readable_on(ident.get("c1", UIColors.GOLD), [UIColors.SURFACE]))
		head.add_child(pll)
	head.add_child(UIKit.label(" · ".join(Promotions.rules_lines(Promotions.rules(w, ev))), "Small", true))
	var broadcast: String = [I18n.t("Transmissão regional"), I18n.t("Transmissão da arena"), I18n.t("Transmissão principal")][FightStage2D.production_for(w, ev)]
	head.add_child(UIKit.label("%s · %s" % [broadcast, I18n.t(w.weeks_from_now(ev.week))], "Meta"))
	# 1.62.0: a página da organização (história, cinturão, quem manda, próximas noites).
	var series := ev.name.rstrip("0123456789 ").strip_edges()
	var about := UIKit.button("Página da organização", "GhostButton",
		func(): UIManager.push("competicao", {"series": series}), "forward")
	about.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(about)
	c.add_child(UIKit.card_panel(head))


static func _studio() -> GDScript:
	if _studio_runtime == null:
		_studio_runtime = load("res://scripts/ui/studio/studio_ui.gd")
	return _studio_runtime
