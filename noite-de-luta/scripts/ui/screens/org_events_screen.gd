extends BaseScreen
## Agenda da presidência. A edição para PC reutiliza os filtros, o confronto
## e os dados financeiros e mantém uma prévia selecionável ao lado da agenda.
const Index := preload("res://scripts/ui/components/league_index.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
var _view := "next"
var _series := "all"
var _chosen := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Eventos"


func _filter(value: String, series: bool) -> void:
	if series:
		_series = value
	else:
		_view = value
	_jump(0)


func _jump(index: int) -> void:
	_chosen = index
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _filters(c: VBoxContainer, w: GameWorld) -> void:
	var wide := content_width() >= 950
	var first := UIKit.hbox(12 if wide else 5)
	var when := Index.choices([["next","Próximas"],["past","Anteriores"]], _view, _filter.bind(false), 24)
	first.add_child(when)
	c.add_child(first)
	var group: HBoxContainer
	if w.plays_ufc():
		var edition := "Nightfall" if MirrorWorld.is_mirror(w) else "Fight Night"
		group = Index.choices([["all","Todos"],["numbered","Numerados"],["fn",edition]], _series, _filter.bind(true))
		if wide:
			first.add_child(UIKit.gap(18))
			first.add_child(group)
		else:
			c.add_child(group)
	if _view == "next":
		first.add_child(UIKit.spacer())
		var fill := CheckButton.new()
		fill.text = I18n.t("Completar vagas")
		fill.accessibility_name = I18n.t("Matchmaker completa as vagas")
		fill.tooltip_text = fill.accessibility_name
		fill.button_pressed = w.delegate_cards
		fill.custom_minimum_size.y = UITokens.H_BUTTON_SM
		fill.add_theme_font_override(&"font", Index.Type.font("label"))
		fill.add_theme_font_size_override(&"font_size", 22 if wide else 20)
		fill.toggled.connect(func(on: bool):
			w.delegate_cards = on
			GameManager.save_now())
		first.add_child(fill)
		var tip := UIKit.help("Matchmaker completa as vagas", "O matchmaker fecha o que faltar %d semanas antes da noite. Cinturão e luta principal são seus." % Org.DELEGATE_WEEKS)
		tip.custom_minimum_size = Vector2(48, 60)
		first.add_child(tip)
	c.add_child(Index.rule())


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", 5)
	_filters(c, w)
	var events := Org.upcoming_events(w) if _view == "next" else Org.past_events(w)
	if w.plays_ufc() and _series != "all":
		events = events.filter(func(e: FightEvent) -> bool: return e.ppv == (_series == "numbered"))
	if events.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma noite marcada" if _view == "next" else "Nenhuma noite fechada ainda"))
	else:
		_list(c, w, events)
	TutorialKit.tip(self, "events")


## Evita montar todos os retratos de temporadas antigas para abrir a agenda.
func _list(c: VBoxContainer, w: GameWorld, events: Array) -> void:
	var page := Progressive.new()
	c.add_child(page)
	var fill := func(rows: Container, i: int):
		var ev: FightEvent = events[i]
		var action := UIManager.push.bind("org_event", {"id":ev.id})
		var row := _feature(w, ev, action) if i == 0 else _entry(w, ev, action)
		rows.add_child(row)
	page.start(scroll(), UIKit.vbox(0), events.size(), fill, int(get_meta(&"scroll_y", 0)))


func _principal(w: GameWorld, bouts: Array) -> Bout:
	for bout: Bout in bouts:
		if bout.main_event and w.fighter(bout.a) != null and w.fighter(bout.b) != null:
			return bout
	return null


func _edition(w: GameWorld, ev: FightEvent) -> String:
	var text := RealOrgs.title_of(w, ev, false)
	return text.trim_suffix(" · " + ev.city)


func _duel(w: GameWorld, main: Bout) -> String:
	if main == null:
		return I18n.t("Luta principal a definir")
	return "%s vs %s" % [w.fighter(main.a).short_name(), w.fighter(main.b).short_name()]


func _stakes(w: GameWorld, main: Bout) -> String:
	if main == null:
		return ""
	var division := Matchmaker.division_title(main.division)
	if main.bmf:
		return I18n.t("Cinturão BMF") + "   /   " + division
	if main.interim or main.title:
		return EventKit.bout_tag(w, main)[0] + "   /   " + division
	return division


func _business(w: GameWorld, ev: FightEvent, count: int) -> HBoxContainer:
	var data := UIKit.hbox(12)
	var slots := Index.line("%d/%d %s" % [count, ev.slots, I18n.t("lutas")], 20, UIColors.TEXT if count >= ev.slots else UIColors.ORANGE, "number")
	data.add_child(slots)
	if count > 0:
		var heat := float(ev.report.get("draw", 0.0)) if ev.closed else Hype.event_value(w, ev)
		var value := Index.line("Hype %d  ·  %s" % [roundi(heat), Hype.label(heat)], 20, UIColors.MUTED)
		value.size_flags_stretch_ratio = 1.6
		data.add_child(value)
	var profit := float(ev.report.get("profit", 0.0)) if ev.closed else float(Org.projection(w, ev).profit)
	var label := I18n.t("Lucro") if ev.closed else I18n.t("Previsão")
	var money := Index.line("%s  %s" % [label, Fmt.money(profit)], 21, UIColors.GREEN if profit >= 0 else UIColors.RED, "number")
	money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.size_flags_stretch_ratio = 2.1
	data.add_child(money)
	return data


func _feature(w: GameWorld, ev: FightEvent, open: Callable) -> PanelContainer:
	var bouts := Org.event_bouts(w, ev)
	var main := _principal(w, bouts)
	var body := UIKit.vbox(9)
	var caption := UIKit.hbox(10)
	caption.add_child(Index.line(_edition(w, ev).to_upper(), 26, UIColors.TEXT, "headline"))
	var date := Index.line(GameWorld.fight_date_text(ev.week).to_upper(), 23, UIColors.TEXT, "headline")
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_child(date)
	body.add_child(caption)
	if main != null:
		var a := w.fighter(main.a)
		var b := w.fighter(main.b)
		var head := UIKit.hbox(6)
		var size := 206 if content_width() >= 1000 else 148
		head.add_child(Index.face(w, a, size, size))
		var duel := UIKit.vbox(-2)
		duel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		duel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for name_text: String in [a.short_name(), "vs", b.short_name()]:
			var vs := name_text == "vs"
			var word := Index.line(name_text.to_upper(), 21 if vs else 42, UIColors.MUTED if vs else UIColors.TEXT, "headline" if vs else "poster", 18)
			word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			duel.add_child(word)
		var records := Index.line(a.record_text() + "    /    " + b.record_text(), 20, UIColors.MUTED, "number")
		records.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duel.add_child(UIKit.margin(records, 0, 8, 0, 0))
		head.add_child(duel)
		head.add_child(Index.face(w, b, size, size, true))
		body.add_child(head)
		var subtitle := Circuit.result_line(w, main) if ev.closed and not main.result.is_empty() else _stakes(w, main)
		var weight := Index.line(subtitle.to_upper(), 22, UIColors.TEXT, "headline")
		weight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(weight)
	else:
		body.add_child(UIKit.margin(Index.line(_duel(w, main).to_upper(), 36, UIColors.TEXT, "headline"), 0, 18, 0, 18))
	var venue := UIKit.hbox(8)
	var flag := UIKit.flag(ev.nation, 30)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	venue.add_child(flag)
	venue.add_child(Index.line(Index.place(w, ev), 22, UIColors.TEXT))
	var how_soon := Index.line(w.weeks_from_now(ev.week), 20, UIColors.MUTED)
	how_soon.size_flags_stretch_ratio = 0.5
	how_soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	venue.add_child(how_soon)
	body.add_child(venue)
	body.add_child(_business(w, ev, bouts.size()))
	var row := Index.link(UIKit.margin(body, 0, 14, 0, 18), open, RealOrgs.title_of(w, ev))
	row.set_meta(&"event_id", ev.id)
	return row


func _calendar_day(ev: FightEvent, compact: bool) -> VBoxContainer:
	var stamp := GameWorld.date_of(ev.week, 5)
	var box := UIKit.vbox(-9 if compact else -4)
	box.custom_minimum_size.x = 68
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var day := Index.line("%02d" % stamp.day, 34 if compact else 39, UIColors.TEXT, "poster")
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(day)
	var month := Index.line(Fmt.month(stamp.month).to_upper(), 20 if compact else 23, UIColors.TEXT, "headline")
	month.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(month)
	var year := Index.line(str(stamp.year), 18, UIColors.MUTED, "number")
	year.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(year)
	return box


func _entry(w: GameWorld, ev: FightEvent, open: Callable, compact := false) -> PanelContainer:
	var bouts := Org.event_bouts(w, ev)
	var main := _principal(w, bouts)
	var row := UIKit.hbox(14)
	row.add_child(_calendar_day(ev, compact))
	if main != null:
		row.add_child(Index.pair(w, main, 70 if compact else 94))
	var info := UIKit.vbox(0)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(Index.line(_edition(w, ev).to_upper(), 19, UIColors.MUTED, "headline"))
	info.add_child(Index.line(_duel(w, main).to_upper(), 29 if compact else 32, UIColors.TEXT, "headline", 18))
	var place := "%s   ·   %d/%d %s" % [ev.city, bouts.size(), ev.slots, I18n.t("lutas")] if compact else Index.place(w, ev)
	info.add_child(Index.line(place, 20, UIColors.MUTED))
	if not compact and main != null:
		if ev.closed and not main.result.is_empty():
			info.add_child(Index.line(Circuit.result_line(w, main), 20, UIColors.TEXT))
		elif main.title or main.interim or main.bmf:
			info.add_child(Index.line(_stakes(w, main), 19, UIColors.TEXT))
	row.add_child(info)
	var body := UIKit.vbox(6)
	body.add_child(row)
	if not compact:
		body.add_child(_business(w, ev, bouts.size()))
	var pad := 3 if compact else 16
	var hit := Index.link(UIKit.margin(body, 0, pad, 0, pad), open, RealOrgs.title_of(w, ev))
	hit.set_meta(&"event_id", ev.id)
	return hit
