extends BaseScreen
## O arquivo acompanha a vida das lutas no calendário, inclusive o circuito regional.

const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const PAGE := 12
var _mode := "fights"
var _filter := "all"
var _page := 0
var _query := ""
var _words := PackedStringArray()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Melhores momentos")
	_filter = String(p.get("filter", "all"))


func _matches(w: GameWorld, b: Bout) -> bool:
	if not Reel.playable(w, b):
		return false
	if params.has("event") and b.event_id != int(params.event):
		return false
	if _mode == "notable" and Reel.notable(b, w.event(b.event_id)).is_empty():
		return false
	if not _words.is_empty():
		var a := w.fighter(b.a)
		var d := w.fighter(b.b)
		var text := Sections.search_key("%s %s %s %s %s" % [a.display_name(), a.nickname, d.display_name(), d.nickname, w.event(b.event_id).name + " " + w.event(b.event_id).city])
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
	var bar := UIKit.hbox(6)
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar atleta ou evento")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text = _query
	field.text_submitted.connect(_search)
	field.add_theme_font_size_override(&"font_size", 24)
	bar.add_child(field)
	if not _query.is_empty():
		bar.add_child(UIKit.icon_button("close", _search.bind(""), I18n.t("Limpar busca")))
	bar.add_child(UIKit.icon_button("search", func(): _search(field.text), I18n.t("Buscar")))
	return bar


func _select(key: String) -> void:
	_filter = key
	_turn(0)


func _turn(index: int) -> void:
	_page = index
	refresh()
	scroll().scroll_vertical = 0


func refresh() -> void:
	var w := world()
	var c := reset()
	if w == null:
		return
	var ev := w.event(int(params.get("event", -1)))
	screen_subtitle = ev.name if ev != null else I18n.t("Todas as organizações")
	UIManager.refresh_chrome()
	var opts := [["all", I18n.t("Todas")], ["ko", "KO/TKO"], ["sub", I18n.t("Finalizações")], ["title", I18n.t("Cinturão")]]
	if ev == null:
		c.add_child(UIKit.tabs([["fights", I18n.t("Lutas")], ["events", I18n.t("Eventos")], ["notable", I18n.t("Marcantes")]], _mode, func(key: String):
			_mode = key
			_turn(0)))
		c.add_child(_search_bar())
	opts.insert(1, ["mine", I18n.t("Minhas")])
	c.add_child(UIKit.segment(opts, _filter, _select))
	var bouts: Array = []
	for b: Bout in w.bouts.values():
		if _matches(w, b):
			bouts.append(b)
	if bouts.is_empty():
		var msg := I18n.t("As próximas lutas da carreira ficam aqui. Lutas antigas sem gravação mantêm os resultados.")
		if _filter != "all" or not _words.is_empty() or _mode == "notable":
			msg = I18n.t("Nenhuma luta gravada com este filtro.")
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
	if _mode == "events":
		_events(c, w, bouts)
		return
	_page = mini(_page, (bouts.size() - 1) / PAGE)
	var first := _page * PAGE
	var lead: Bout = bouts[first]
	var sequence: Array = []
	if ev != null:
		var selected := {}
		for b: Bout in bouts:
			selected[b.id] = true
		sequence = Reel.event_order(w, ev, selected)
	elif _mode == "notable" or _filter != "all" or not _words.is_empty():
		for b: Bout in bouts.slice(first, first + PAGE):
			sequence.append(b.id)
	c.add_child(UIKit.ink_card(func(card: VBoxContainer):
		card.add_child(UIKit.fit_font(UIKit.label(_event(w, lead), "Caps"), 18))
		var h := UIKit.hbox(8)
		h.add_child(FightKit.cutout(w, w.fighter(lead.a), 124))
		var names := UIKit.vbox(0)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for txt: String in [w.fighter(lead.a).short_name(), w.fighter(lead.b).short_name()]:
			var nm := UIKit.fit_font(UIKit.label(txt, "H2"), 20)
			nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			names.add_child(nm)
		h.add_child(names)
		h.add_child(FightKit.cutout(w, w.fighter(lead.b), 124, true))
		card.add_child(h)
		if _mode == "notable":
			card.add_child(UIKit.label(Reel.notable(lead, w.event(lead.event_id)), "H3"))
		card.add_child(UIKit.button(I18n.t("Assistir") + "  ·  " + _meta(lead), "InkButton", _open.bind(lead)))
		if sequence.size() > 1:
			var play := UIKit.button(I18n.t("Em sequência · %d lutas") % sequence.size(), "GhostButton", func():
				UIManager.push("replay", {"bout": sequence[0], "queue": sequence}), "play")
			UIKit.shrink_button(play)
			card.add_child(play)))
	var rows: Array = []
	for i in range(first + 1, mini(first + PAGE, bouts.size())):
		var b: Bout = bouts[i]
		var title := "%s × %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]
		var line := Reel.notable(b, w.event(b.event_id)) if _mode == "notable" else _event(w, b)
		rows.append(UIKit.menu_row("play", title, line, _open.bind(b), UIKit.label(_meta(b), "Caps")))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
	_pager(c, bouts.size())


## Cada noite abre a seleção no próprio evento, da abertura à principal.
## A busca localiza a noite inteira mesmo quando a consulta é o sobrenome de um participante.
func _events(c: VBoxContainer, w: GameWorld, bouts: Array) -> void:
	var nights := {}
	for b: Bout in bouts:
		var ev := w.event(b.event_id)
		nights[ev.id] = ev
	var ids := nights.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x: FightEvent = nights[a]
		var y: FightEvent = nights[b]
		if x.week != y.week:
			return x.week > y.week
		if x.tier != y.tier:
			return x.tier > y.tier
		return x.id > y.id)
	_page = mini(_page, (ids.size() - 1) / PAGE)
	var rows := []
	for id: int in ids.slice(_page * PAGE, (_page + 1) * PAGE):
		var ev: FightEvent = nights[id]
		var info := "%s  ·  %s" % [ev.city, GameWorld.fight_date_text(ev.week)]
		rows.append(UIKit.menu_row("list", ev.name, info, func(): UIManager.push("highlights", {"event": id, "filter": _filter})))
	c.add_child(UIKit.menu_group(rows))
	_pager(c, ids.size())


func _pager(c: VBoxContainer, count: int) -> void:
	if count > PAGE:
		var nav := UIKit.hbox(10)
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


func _event(w: GameWorld, b: Bout) -> String:
	return "%s  ·  %s" % [w.event(b.event_id).name, GameWorld.fight_date_text(b.week)]


func _meta(b: Bout) -> String:
	return "%s  ·  R%d" % [String(b.result.get("method", "")), int(b.result.get("round", 1))]


func _open(b: Bout) -> void:
	UIManager.push("replay", {"bout": b.id})
