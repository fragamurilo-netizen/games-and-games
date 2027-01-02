extends BaseScreen
## Uma só programação. O jogo abre a TV na capa, no card ou no canal do atleta.

const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const TV := preload("res://scripts/ui/cagepulse_tv.gd")
const Special := preload("res://scripts/systems/tv_specials.gd")
const PAGE := 12
var _mode := "home"
var _filter := "all"
var _page := 0
var _query := ""
var _words := PackedStringArray()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = TV.NAME
	_filter = String(p.get("filter", "all"))
	_mode = "fights" if _channel() or _filter != "all" else "home"
	scroll().follow_focus = true


func _stamp() -> String:
	return "%s|%d" % [super._stamp(), TV.revision]


func _channel() -> bool:
	return params.has("event") or params.has("athlete")


func _matches(w: GameWorld, b: Bout) -> bool:
	if not Reel.playable(w, b):
		return false
	if params.has("event") and b.event_id != int(params.event):
		return false
	if params.has("athlete") and b.a != int(params.athlete) and b.b != int(params.athlete):
		return false
	if _mode == "list" and not TV.saved(w, b):
		return false
	if _mode == "notable" and Reel.notable(b, w.event(b.event_id)).is_empty():
		return false
	if not _words.is_empty():
		var a := w.fighter(b.a)
		var d := w.fighter(b.b)
		var ev := w.event(b.event_id)
		var text := Sections.search_key("%s %s %s %s %s %s %s" % [a.display_name(), a.nickname, d.display_name(),
			d.nickname, ev.name, ev.city, Matchmaker.division_short(b.division)])
		for word: String in _words:
			if not text.contains(word):
				return false
	match _filter:
		"mine": return b.home_reel
		"ko": return b.result.get("method") in ["TKO", "KO"]
		"sub": return b.result.get("method") == "FIN"
		"title": return b.title or b.interim or b.belt != ""
	return true


func _search(text: String) -> void:
	_query = text.strip_edges()
	_words = Sections.search_key(_query).split(" ", false)
	_turn(0)


func _search_bar() -> HBoxContainer:
	var bar := UIKit.hbox(UITokens.S1)
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar atleta ou evento")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text = _query
	field.text_submitted.connect(_search)
	field.add_theme_font_size_override(&"font_size", UITokens.F_BODY)
	bar.add_child(field)
	if not _query.is_empty():
		bar.add_child(UIKit.icon_button("close", _search.bind(""), I18n.t("Limpar busca")))
	bar.add_child(UIKit.icon_button("search", func(): _search(field.text), I18n.t("Buscar")))
	return bar


func _select(key: String) -> void:
	if _mode == "home":
		_mode = "fights"
	_filter = key
	_turn(0)


func _switch(key: String) -> void:
	_mode = key
	_filter = "all"
	_search("")


func _turn(index: int) -> void:
	_page = index
	refresh()
	scroll().scroll_vertical = 0


func _channel_links(c: VBoxContainer, w: GameWorld, ev: FightEvent, f: Fighter) -> void:
	var bar := UIKit.hbox(UITokens.S2)
	bar.add_child(UIKit.icon_button("home", TV.browse, TV.NAME))
	if ev != null:
		var btn := UIKit.button(I18n.t("Card e resultados"), "GhostButton", _card.bind(w, ev), "list")
		UIKit.shrink_button(btn)
		bar.add_child(btn)
	elif f != null:
		bar.add_child(FightKit.cutout(w, f, UITokens.H_BUTTON))
		var btn := UIKit.button(f.display_name(), "GhostButton", func():
			UIManager.push("fighter", {"id": f.id, "tab": "carreira"}), "user")
		UIKit.shrink_button(btn)
		bar.add_child(btn)
	c.add_child(bar)


func refresh() -> void:
	var w := world()
	var c := reset()
	if w == null:
		return
	var ev := w.event(int(params.get("event", -1)))
	var f := w.fighter(int(params.get("athlete", -1)))
	screen_subtitle = I18n.t("Melhores momentos")
	if ev != null:
		screen_subtitle = ev.name
	elif f != null:
		screen_subtitle = f.display_name()
	UIManager.refresh_chrome()
	if _channel():
		_channel_links(c, w, ev, f)
	else:
		var tabs := [["home", I18n.t("Início")], ["fights", I18n.t("Lutas")],
			["events", I18n.t("Eventos")], ["list", I18n.t("Minha lista")]]
		c.add_child(UIKit.tabs(tabs, "fights" if _mode == "notable" else _mode, _switch))
		if _mode != "home":
			c.add_child(_search_bar())
	if _mode != "home":
		var opts := [["all", I18n.t("Todas")], ["mine", I18n.t("Minhas")],
			["ko", "KO/TKO"], ["sub", "FIN"], ["title", I18n.t("Cinturão")]]
		c.add_child(UIKit.segment(opts, _filter, _select))
		if _mode in ["fights", "notable"] and not _channel():
			c.add_child(UIKit.segment([["fights", I18n.t("Acervo")], ["notable", I18n.t("Marcantes")]],
				_mode, func(k: String):
					_mode = k
					_turn(0)))
	var bouts := []
	for b: Bout in w.bouts.values():
		if _matches(w, b):
			bouts.append(b)
	if bouts.is_empty():
		if _mode == "home":
			_specials(c)
			_up_next(c, w)
		var msg := I18n.t("As próximas lutas da carreira ficam aqui. Lutas antigas sem gravação mantêm os resultados.")
		if _filter != "all" or not _words.is_empty() or _mode == "notable":
			msg = I18n.t("Nenhuma luta gravada com este filtro.")
		elif _mode == "list":
			msg = I18n.t("Toque no coração para guardar uma luta.")
		c.add_child(UIKit.state_block("empty", I18n.t("Sem gravações"), msg))
		return
	bouts.sort_custom(func(a: Bout, b: Bout) -> bool:
		if a.week != b.week:
			return a.week > b.week
		if a.title != b.title:
			return a.title
		if a.main_event != b.main_event:
			return a.main_event
		return a.id > b.id)
	match _mode:
		"home": _home(c, w, bouts)
		"events": _events(c, w, bouts)
		_: _archive(c, w, bouts, ev)


func _specials(c: VBoxContainer) -> void:
	c.add_child(UIKit.menu_row("trophy", I18n.t("Especiais"), Special.headline(GameManager.slot, TV.key(world())),
		func(): UIManager.push("tv_specials")))


func _home(c: VBoxContainer, w: GameWorld, bouts: Array) -> void:
	var lead: Bout = bouts[0]
	var lead_score := -1
	var following: Array = []
	var standouts: Array = []
	for b: Bout in bouts:
		var ev := w.event(b.event_id)
		var special := not Reel.notable(b, ev).is_empty()
		var followed := w.followed.has(b.a) or w.followed.has(b.b)
		if followed or b.home_reel:
			following.append(b)
		if special:
			standouts.append(b)
		if b.week == bouts[0].week:
			var score := int(followed or b.home_reel) * 12 + int(b.title) * 8 + int(b.main_event) * 4 + ev.tier + int(special)
			if score > lead_score:
				lead = b
				lead_score = score
	var left := UIKit.vbox(UITokens.S3)
	var right := UIKit.vbox(UITokens.S3)
	if content_width() > 910.0:
		var columns := UIKit.hbox(UITokens.S4)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(left)
		columns.add_child(right)
		c.add_child(columns)
	else:
		c.add_child(left)
		c.add_child(right)
	left.add_child(_cover(w, lead))
	var resume := TV.resume(w)
	if not resume.is_empty():
		var b := w.bout(int(resume.bout))
		var info := "%s  ·  R%d" % [I18n.t("Continuar assistindo"), int(b.reel[int(resume.clip)][0])]
		left.add_child(TV.listing(w, b, TV.names(w, b), info, func(): UIManager.push("replay", resume)))
	_specials(left)
	# Evita repetir o mesmo confronto entre as três seleções editoriais.
	var recent := []
	following.erase(lead)
	following.resize(mini(following.size(), 3))
	standouts.erase(lead)
	for b: Bout in following:
		standouts.erase(b)
	standouts.resize(mini(standouts.size(), 3))
	for b: Bout in bouts:
		if b != lead and not following.has(b) and not standouts.has(b):
			recent.append(b)
			if recent.size() == 3:
				break
	if not following.is_empty():
		right.add_child(UIKit.section_header(I18n.t("No seu radar")))
		_shelf(right, w, following, false)
	if not standouts.is_empty():
		right.add_child(UIKit.section_header(I18n.t("Marcantes"), I18n.t("Ver todas"), _switch.bind("notable")))
		_shelf(right, w, standouts, true)
	if not recent.is_empty():
		right.add_child(UIKit.section_header(I18n.t("Últimas lutas"), I18n.t("Ver todas"), _switch.bind("fights")))
		_shelf(right, w, recent, false)
	_up_next(left if content_width() > 910.0 else right, w)


## A grade da TV também leva aos cards que já têm atletas confirmados.
func _up_next(c: VBoxContainer, w: GameWorld) -> void:
	var rows := []
	for week in range(w.week, w.week + 4):
		for ev: FightEvent in Calendar.events_in_week(w, week):
			if ev.done or ev.closed:
				continue
			for i in range(ev.bouts.size() - 1, -1, -1):
				var b := w.bout(int(ev.bouts[i]))
				if b == null or b.status != "marcada" or w.fighter(b.a) == null or w.fighter(b.b) == null:
					continue
				var info := "%s  ·  %s" % [ev.name, GameWorld.fight_date_text(ev.week, true, ev.weekday())]
				rows.append(TV.listing(w, b, TV.names(w, b), info, _card.bind(w, ev), "forward"))
				break
			if rows.size() == 2:
				break
		if rows.size() == 2:
			break
	if not rows.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Próximos eventos")))
		c.add_child(UIKit.menu_group(rows))


func _card(w: GameWorld, ev: FightEvent) -> void:
	var route := "org_event" if w.is_president() and ev.tier == 2 and not Leagues.is_league_event(ev) else "event"
	if UIManager.stack.size() >= 2:
		var prev: BaseScreen = UIManager.stack[-2]
		if prev.screen_name == route and int(prev.params.get("id", -1)) == ev.id:
			UIManager.back()
			return
	UIManager.push(route, {"id": ev.id})


func _shelf(c: VBoxContainer, w: GameWorld, bouts: Array, notable: bool) -> void:
	var rows := []
	for b: Bout in bouts.slice(0, 3):
		var ev := w.event(b.event_id)
		var info := Reel.notable(b, ev) if notable else "%s  ·  %s" % [ev.name, Matchmaker.division_short(b.division)]
		rows.append(TV.listing(w, b, TV.names(w, b), info, _open.bind(b)))
	c.add_child(UIKit.menu_group(rows))


func _cover(w: GameWorld, b: Bout) -> Control:
	var ev := w.event(b.event_id)
	var title := b.title or b.interim or b.belt != ""
	var head := UIKit.hbox(UITokens.S2)
	head.add_child(UIKit.icon_rect("belt" if title else "glove", 32, UIColors.D_GOLD if title else Color.WHITE))
	var event_name := UIKit.fit_font(UIKit.label(ev.name.to_upper(), "Section"), UITokens.F_META)
	event_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(event_name)
	head.add_child(UIKit.label(Matchmaker.division_short(b.division), "Caps"))
	var size_px := 258 if content_width() > 680 else 228
	if UILayout.is_short():
		size_px = clampi(int(UILayout.viewport.y) - 442, 150, 228)
	var art := TV.matchup(w, b, size_px)
	var vs := UIKit.hbox(UITokens.S2)
	for i in 3:
		var txt := w.fighter(b.a).short_name() if i == 0 else ("VS" if i == 1 else w.fighter(b.b).short_name())
		var l := UIKit.label(txt.to_upper(), "Section")
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if i == 1:
			l.add_theme_color_override(&"font_color", UIColors.INK_ACCENT)
		else:
			l.add_theme_font_override(&"font", BrandLogo.font(900, 68))
			l.add_theme_font_size_override(&"font_size", UITokens.F_SCREEN if UILayout.is_short() else UITokens.F_ENTITY)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIKit.fit_font(l, UITokens.F_BODY)
		vs.add_child(l)
	var buttons := UIKit.hbox(UITokens.S2)
	var watch := UIKit.button(I18n.t("Assistir"), "PrimaryButton", _open.bind(b))
	UIKit.shrink_button(watch)
	buttons.add_child(watch)
	if not params.has("event"):
		var card := UIKit.button(I18n.t("Ver evento"), "GhostButton", TV.browse.bind({"event": ev.id}))
		UIKit.shrink_button(card)
		buttons.add_child(card)
	buttons.add_child(TV.favorite(w, b))
	var body := UIKit.vbox(UITokens.S1)
	body.add_child(head)
	body.add_child(art)
	body.add_child(vs)
	body.add_child(buttons)
	return body


func _archive(c: VBoxContainer, w: GameWorld, bouts: Array, ev: FightEvent) -> void:
	_page = mini(_page, (bouts.size() - 1) / PAGE)
	var first := _page * PAGE
	var lead: Bout = bouts[first]
	var sequence := []
	if ev != null:
		var selected := {}
		for b: Bout in bouts:
			selected[b.id] = true
		sequence = Reel.event_order(w, ev, selected)
	else:
		for b: Bout in bouts.slice(first, first + PAGE):
			sequence.append(b.id)
		if params.has("athlete"):
			sequence.reverse()
	if _channel():
		c.add_child(_cover(w, lead))
	if sequence.size() > 1:
		var play := UIKit.button(I18n.t("Em sequência · %d lutas") % sequence.size(), "GhostButton", func():
			UIManager.push("replay", {"bout": sequence[0], "queue": sequence}), "play")
		UIKit.shrink_button(play)
		c.add_child(play)
	var rows := []
	for b: Bout in bouts.slice(first + int(_channel()), first + PAGE):
		var event := w.event(b.event_id)
		var info := "%s  ·  %s" % [event.name, GameWorld.fight_date_text(b.week)]
		if ev != null:
			info = Matchmaker.division_short(b.division)
		elif _mode == "notable":
			info = Reel.notable(b, event)
		rows.append(TV.listing(w, b, TV.names(w, b), info, _open.bind(b)))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
	_pager(c, bouts.size())


## Busca pelo atleta encontra o card inteiro. A sessão respeita a ordem da noite.
func _events(c: VBoxContainer, w: GameWorld, bouts: Array) -> void:
	var nights := {}
	for b: Bout in bouts:
		if not nights.has(b.event_id):
			nights[b.event_id] = b
	var ids := nights.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x := w.event(a)
		var y := w.event(b)
		if x.week != y.week:
			return x.week > y.week
		if x.tier != y.tier:
			return x.tier > y.tier
		return x.id > y.id)
	_page = mini(_page, (ids.size() - 1) / PAGE)
	var rows := []
	for id: int in ids.slice(_page * PAGE, (_page + 1) * PAGE):
		var ev := w.event(id)
		var info := "%s  ·  %s" % [ev.city, GameWorld.fight_date_text(ev.week, true, ev.weekday())]
		rows.append(TV.listing(w, nights[id], ev.name, info, TV.browse.bind({"event": id, "filter": _filter}), "forward"))
	c.add_child(UIKit.menu_group(rows))
	_pager(c, ids.size())


func _pager(c: VBoxContainer, count: int) -> void:
	if count > PAGE:
		var nav := UIKit.hbox(UITokens.S2)
		var prev := UIKit.button(I18n.t("Recentes"), "GhostButton", _turn.bind(_page - 1), "back")
		prev.disabled = _page == 0
		nav.add_child(prev)
		nav.add_child(UIKit.spacer())
		var counter := UIKit.label("%d / %d" % [_page + 1, ceili(float(count) / PAGE)], "Meta")
		counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nav.add_child(counter)
		nav.add_child(UIKit.spacer())
		var next := UIKit.button(I18n.t("Anteriores"), "GhostButton", _turn.bind(_page + 1), "forward")
		next.disabled = (_page + 1) * PAGE >= count
		nav.add_child(next)
		c.add_child(nav)


func _open(b: Bout) -> void:
	UIManager.push("replay", {"bout": b.id})
