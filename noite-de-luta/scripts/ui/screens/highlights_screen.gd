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
		"notable": return not Reel.notable(b, w.event(b.event_id)).is_empty()
		"mine": return b.home_reel
		"ko": return b.result.get("method") in ["TKO", "KO"]
		"sub": return b.result.get("method") == "FIN"
		"title": return b.title or b.interim or b.belt != ""
	return true


func _search(text: String) -> void:
	_query = text.strip_edges()
	_words = Sections.search_key(_query).split(" ", false)
	_turn(0)


func _search_bar() -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar atleta ou evento")
	field.clear_button_enabled = true
	field.text = _query
	field.text_submitted.connect(_search)
	field.text_changed.connect(func(t: String):
		if t == "" and _query != "":
			_search.call_deferred(""))
	return field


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


func refresh() -> void:
	var w := world()
	var c := reset()
	if w == null:
		return
	c.add_theme_constant_override(&"separation", 20)
	var ev := w.event(int(params.get("event", -1)))
	var f := w.fighter(int(params.get("athlete", -1)))
	screen_subtitle = I18n.t("Melhores momentos")
	if ev != null:
		screen_subtitle = ev.name
	elif f != null:
		screen_subtitle = f.display_name()
	UIManager.refresh_chrome()
	if not _channel():
		var tabs := [["home", I18n.t("Início")], ["fights", I18n.t("Lutas")],
			["events", I18n.t("Eventos")], ["list", I18n.t("Minha lista")]]
		sections(tabs, "fights" if _mode == "notable" else _mode, _switch)
	if _mode != "home":
		var tools := UILayout.side_by_side()
		var bar: BoxContainer = UIKit.hbox(UITokens.S4) if tools else UIKit.vbox(UITokens.S1)
		if not _channel():
			bar.add_child(_search_bar())
		bar.add_child(OptionRow.pick(I18n.t("Mostrar"), [["all", I18n.t("Todas")], ["notable", I18n.t("Marcantes")], ["mine", I18n.t("Minhas")],
			["ko", I18n.t("Nocautes")], ["sub", I18n.t("Finalizações")], ["title", I18n.t("Cinturão")]],
			"notable" if _mode == "notable" else _filter, func(key: String):
				if _mode == "notable":
					_mode = "fights"
				_select.call_deferred(key)))
		for one: Control in bar.get_children():
			one.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_child(bar)
	var bouts := []
	for b: Bout in w.bouts.values():
		if _matches(w, b):
			bouts.append(b)
	if bouts.is_empty():
		var msg := I18n.t("As próximas lutas da carreira ficam gravadas aqui.")
		if _mode == "list":
			msg = I18n.t("Guarde uma luta enquanto assiste e ela aparece aqui.")
		if _mode == "home":
			c.add_child(HubKit.idle(I18n.t("Sem gravações"), "octogono"))
			c.add_child(UIKit.label(msg, "", true))
			c.add_child(_menu(w))
			_up_next(c, w)
		elif _filter != "all" or not _words.is_empty() or _mode == "notable":
			c.add_child(UIKit.label(I18n.t("Nenhuma luta gravada com este filtro."), "H3", true))
		else:
			c.add_child(UIKit.label(msg, "H3", true))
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


## O que a TV tem além das lutas: continuar de onde parou e a noite de exibição.
func _menu(w: GameWorld) -> Control:
	var lines := []
	var resume := TV.resume(w)
	if not resume.is_empty():
		var b := w.bout(int(resume.bout))
		lines.append(ProgrammeLine.say(I18n.t("Continuar assistindo"), I18n.t("Round %d") % int(b.reel[int(resume.clip)][0]), UIManager.push.bind("replay", resume), TV.names(w, b)))
	lines.append(ProgrammeLine.say(I18n.t("Noite de exibição"), "", UIManager.push.bind("tv_specials"), I18n.t(Special.headline(GameManager.slot, TV.key(w))).replace("  ·  ", ", ")))
	return HubKit.index(lines)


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
	# Evita repetir o mesmo confronto entre as três seleções editoriais.
	var recent := []
	following.erase(lead)
	following.resize(mini(following.size(), 8))
	standouts.erase(lead)
	for b: Bout in following:
		standouts.erase(b)
	standouts.resize(mini(standouts.size(), 8))
	for b: Bout in bouts:
		if b != lead and not following.has(b) and not standouts.has(b):
			recent.append(b)
			if recent.size() == 8:
				break
	var column := UIKit.vbox(20)
	HubKit.arrange(c, [[HubKit.LOOK, _cover(w, lead)], [HubKit.ACT, _menu(w)], [HubKit.ACT, column]])
	# Deitado, os cartazes das outras lutas correm embaixo, na largura toda.
	var host := c if HubKit.wide() else column
	if not following.is_empty():
		_shelf(host, w, I18n.t("No seu radar"), following, Callable())
	if not standouts.is_empty():
		_shelf(host, w, I18n.t("Marcantes"), standouts, func():
			_mode = "fights"
			_select("notable"))
	if not recent.is_empty():
		_shelf(host, w, I18n.t("Últimas lutas"), recent, _switch.bind("fights"))
	_up_next(column, w)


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
				rows.append(ProgrammeLine.say(TV.names(w, b), GameWorld.fight_date_text(ev.week, false, ev.weekday()), _card.bind(w, ev), ev.name))
				break
			if rows.size() == 4:
				break
		if rows.size() == 4:
			break
	if not rows.is_empty():
		var v := UIKit.vbox(0)
		v.add_child(UIKit.section_header(I18n.t("Próximos eventos")))
		for row: Control in rows:
			v.add_child(row)
		c.add_child(v)


func _card(w: GameWorld, ev: FightEvent) -> void:
	var route := "org_event" if w.is_president() and ev.tier == 2 and not Leagues.is_league_event(ev) else "event"
	if UIManager.stack.size() >= 2:
		var prev: BaseScreen = UIManager.stack[-2]
		if prev.screen_name == route and int(prev.params.get("id", -1)) == ev.id:
			UIManager.back()
			return
	UIManager.push(route, {"id": ev.id})


## O cartaz de uma luta gravada. Não conta quem venceu: isso é o que a pessoa veio assistir.
func _print(w: GameWorld, b: Bout, low: String, small := true) -> FightPoster:
	var ev := w.event(b.event_id)
	return FightPoster.of_pair(w, w.fighter(b.a), w.fighter(b.b), RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), low, OrgLook.of_event(w, ev), small).open(_open.bind(b))


func _shelf(c: Container, w: GameWorld, title: String, bouts: Array, all: Callable) -> void:
	var v := UIKit.vbox(8)
	v.add_child(UIKit.section_header(title, I18n.t("Ver todas") if all.is_valid() else "", all))
	var strip := HubKit._strip(v)
	for b: Bout in bouts:
		var p := _print(w, b, Matchmaker.division_short(b.division))
		p.custom_minimum_size = Vector2(186, 250)
		strip.add_child(p)
	c.add_child(v)


func _cover(w: GameWorld, b: Bout) -> Control:
	var ev := w.event(b.event_id)
	var v := UIKit.vbox(UITokens.S2)
	var prize := I18n.t("Cinturão") + " · " if b.title or b.interim or b.belt != "" else ""
	v.add_child(HubKit.sized(_print(w, b, prize + Matchmaker.division_short(b.division), false)))
	var saved := TV.saved(w, b)
	var tapes := [[I18n.t("Assistir"), "InkButton", _open.bind(b)]]
	if not params.has("event"):
		tapes.append([I18n.t("Ver evento"), "GhostButton", TV.browse.bind({"event": ev.id})])
	tapes.append([I18n.t("Tirar da lista") if saved else I18n.t("Guardar"), "GhostButton", func():
		TV._toggle(w, b)
		refresh.call_deferred()])
	v.add_child(HubKit.tapes(tapes))
	return v


func _sheet(w: GameWorld, bouts: Array, named: Callable) -> Control:
	var wall := GridContainer.new()
	var room := content_width()
	wall.columns = clampi(floori(room / 250.0), 2, 6)
	wall.add_theme_constant_override(&"h_separation", 12)
	wall.add_theme_constant_override(&"v_separation", 14)
	var wide := (room - 12.0 * (wall.columns - 1)) / wall.columns
	for b: Bout in bouts:
		var p := _print(w, b, named.call(b))
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, roundf(wide * 1.28))
		wall.add_child(p)
	return wall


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
		var links := []
		if ev != null:
			links.append(ProgrammeLine.make(I18n.t("Card e resultados"), ev.name, _card.bind(w, ev)))
		else:
			var f := w.fighter(int(params.athlete))
			links.append(ProgrammeLine.make(I18n.t("Ficha"), f.display_name(), UIManager.push.bind("fighter", {"id": f.id, "tab": "carreira"})))
		links.append(ProgrammeLine.make(I18n.t("Todas as lutas"), TV.NAME, TV.browse))
		HubKit.arrange(c, [[HubKit.LOOK, _cover(w, lead)], [HubKit.ACT, HubKit.index(links)]])
	if sequence.size() > 1:
		c.add_child(UIKit.button(I18n.t("Em sequência · %d lutas") % sequence.size(), "GhostButton", func():
			UIManager.push("replay", {"bout": sequence[0], "queue": sequence})))
	var rest := bouts.slice(first + int(_channel()), first + PAGE)
	if not rest.is_empty():
		c.add_child(_sheet(w, rest, func(b: Bout) -> String:
			return Matchmaker.division_short(b.division) if ev != null else GameWorld.week_short(b.week)))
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
	var v := UIKit.vbox(0)
	for id: int in ids.slice(_page * PAGE, (_page + 1) * PAGE):
		var ev := w.event(id)
		v.add_child(TV.listing(w, nights[id], ev.name, "%s, %s" % [ev.city, GameWorld.fight_date_text(ev.week, true, ev.weekday())], TV.browse.bind({"event": id, "filter": _filter})))
	c.add_child(v)
	_pager(c, ids.size())


func _pager(c: VBoxContainer, count: int) -> void:
	if count <= PAGE:
		return
	var nav := UIKit.hbox(UITokens.S2)
	for step: int in [-1, 0, 1]:
		if step == 0:
			var at := UIKit.label(I18n.t("%d de %d") % [_page + 1, ceili(float(count) / PAGE)], "Small")
			at.size_flags_vertical = SIZE_SHRINK_CENTER
			nav.add_child(at)
			continue
		var b := UIKit.button(I18n.t("Mais novas") if step < 0 else I18n.t("Mais antigas"), "GhostButton", _turn.bind(_page + step))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = _page == 0 if step < 0 else (_page + 1) * PAGE >= count
		nav.add_child(b)
	c.add_child(nav)


func _open(b: Bout) -> void:
	UIManager.push("replay", {"bout": b.id})
