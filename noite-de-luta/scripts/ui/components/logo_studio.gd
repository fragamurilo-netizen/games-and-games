extends VBoxContainer
## Identidade visual compartilhada pela fundação e pela troca de marca.
## Recebe um rascunho. Somente o chamador confirma a operação no save.

const PAGE := 12
const COLORS := ["12141C","283345","586882","AAB3C3","F8F4EA","FFFFFF",
	"771925","D41D38","FF5860","FF8C39","E8B448","FFE661",
	"0B403D","13815D","5BBA42","CAED43","12D9AD","12CBDC",
	"0A2453","1863BC","68ABFF","6842A1","AB4ACC","F03D86"]

var draft: Team
var tab := ""
var page := 0
var _color := 0
var _changed: Callable
var _hero: TeamBadge
var _caption: Label
var _line: Label
var _tray: VBoxContainer
var _options: VBoxContainer
var _undo: Array = []
var _rng := RandomNumberGenerator.new()


class Plate extends PanelContainer:
	var first: Color
	var second: Color

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#14171E"))
		draw_rect(Rect2(Vector2.ZERO, Vector2(10, size.y)), first)
		draw_rect(Rect2(10, 0, 4, size.y), second)
		for i in 6:
			var x := size.x - 6 - i * 22
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 6, 0),
				Vector2(x - 72, size.y), Vector2(x - 78, size.y)]), Color(second, 0.063))


func configure(team: Team, callback: Callable = Callable()) -> void:
	draft = team
	_changed = callback
	_rng.randomize()
	tab = "frame" if draft.kind == "organizacao" else "symbol"
	page = maxi(0, GymLogo.ICONS.find(GymLogo.icon_of(draft))) / PAGE if tab == "symbol" else 0
	add_theme_constant_override(&"separation", 10)
	UIKit.clear(self)
	_undo.clear()
	var panel := Plate.new()
	panel.name = "Marca"
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var row := UIKit.hbox(12)
	var margin := Control.new()
	margin.custom_minimum_size.x = 12
	row.add_child(margin)
	_hero = TeamBadge.new()
	_hero.custom_minimum_size = Vector2(180, 198)
	row.add_child(_hero)
	var text := UIKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_caption = UIKit.colored("", Color.WHITE, "Section")
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(UIKit.fit_font(_caption, 22))
	_line = UIKit.colored("", Color("#CFD6DF"), "Small", true)
	text.add_child(_line)
	var actions := UIKit.hbox(8)
	var roll := UIKit.button("Sortear", "ChipButton", _roll)
	roll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(roll)
	var undo := UIKit.button("Desfazer", "ChipButton", _restore)
	undo.name = "Reverter"
	undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(undo)
	text.add_child(actions)
	row.add_child(text)
	row.add_child(margin.duplicate())
	panel.add_child(row)
	add_child(panel)
	_tray = UIKit.vbox(8)
	add_child(_tray)
	_options = UIKit.vbox(8)
	add_child(_options)
	update_identity()


func update_identity() -> void:
	_hero.team = draft
	_caption.text = draft.name if draft.name != "" else draft.short
	var plate := get_node("Marca") as Plate
	plate.first = draft.color1
	plate.second = draft.color2
	plate.queue_redraw()
	(plate.find_child("Reverter", true, false) as Button).disabled = _undo.is_empty()
	var style := GymLogo.style_of(draft)
	_line.text = I18n.t(GymLogo.style_name(style)) + "  ·  " + (draft.short if GymLogo.is_league(style) else I18n.t(GymLogo.ICON_NAMES[GymLogo.icon_of(draft)]))
	UIKit.clear(_tray)
	var sections := [["frame","Moldura"], ["color","Cores"]]
	if draft.kind != "organizacao":
		sections.push_front(["symbol","Símbolo"])
	_tray.add_child(UIKit.segment(sections, tab, func(id: String):
		tab = id
		page = maxi(0, GymLogo.ICONS.find(GymLogo.icon_of(draft))) / PAGE if id == "symbol" else 0
		update_identity()))
	UIKit.clear(_options)
	if tab == "color":
		_palette()
	else:
		_gallery()


func _remember() -> void:
	_undo.append([draft.logo_style, draft.logo_icon, draft.color1, draft.color2])
	if _undo.size() > 20:
		_undo.pop_front()


func _apply() -> void:
	if _changed.is_valid():
		_changed.call(draft)
	if is_instance_valid(_hero):
		update_identity()


func _restore() -> void:
	if _undo.is_empty():
		return
	var old: Array = _undo.pop_back()
	draft.logo_style = int(old[0])
	draft.logo_icon = int(old[1])
	draft.color1 = old[2]
	draft.color2 = old[3]
	_reveal()
	_apply()


func _reveal() -> void:
	if tab == "symbol":
		page = maxi(0, GymLogo.ICONS.find(GymLogo.icon_of(draft))) / PAGE


func _roll() -> void:
	_remember()
	var styles := GymLogo.styles_for(draft)
	draft.logo_style = _rng.randi_range(0, styles.size() - 1)
	if draft.kind != "organizacao":
		draft.logo_icon = _rng.randi_range(0, GymLogo.ICONS.size() - 1)
	var pair: Array = WorldGenerator.TEAM_COLORS[_rng.randi() % WorldGenerator.TEAM_COLORS.size()]
	draft.color1 = Color(String(pair[0]))
	draft.color2 = Color(String(pair[1]))
	_reveal()
	_apply()


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override(&"h_separation", 8)
	g.add_theme_constant_override(&"v_separation", 8)
	_options.add_child(g)
	return g


func _tile(active: bool, h: float, hint: String, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = hint
	b.draw.connect(func():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), UIColors.SURFACE_2)
		b.draw_rect(Rect2(Vector2.ONE * 2.0, b.size - Vector2.ONE * 4.0),
			UIColors.ACCENT if active or b.has_focus() else UIColors.LINE, false, 4.0 if active else 1.0))
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		action.call())
	return b


func _gallery() -> void:
	var symbols := tab == "symbol"
	var items := GymLogo.ICONS if symbols else GymLogo.styles_for(draft)
	var current := GymLogo.icon_of(draft) if symbols else GymLogo.style_of(draft)
	var pages := ceili(items.size() / float(PAGE))
	if pages > 1:
		var bar := UIKit.hbox(6)
		bar.add_child(UIKit.button("Pelo nome", "ChipButton", _select.bind(-1)))
		bar.add_spacer(false)
		for dir: int in [-1,1]:
			if dir == 1:
				bar.add_child(UIKit.label("%d / %d" % [page + 1, pages], "Caps"))
			bar.add_child(UIKit.icon_button("back" if dir < 0 else "forward", func():
				page = posmod(page + dir, pages)
				update_identity()))
		_options.add_child(bar)
	var g := _grid(4)
	for i in range(page * PAGE, mini(items.size(), page * PAGE + PAGE)):
		var label := I18n.t(GymLogo.ICON_NAMES[items[i]] if symbols else GymLogo.style_name(items[i]))
		var b := _tile(current == items[i], 115.0, label, _select.bind(i))
		var t := Team.new()
		t.name = draft.name
		t.short = draft.short
		t.city = draft.city
		t.kind = draft.kind
		t.color1 = draft.color1
		t.color2 = draft.color2
		t.logo_icon = i if symbols else draft.logo_icon
		t.logo_style = -1 if symbols else i
		var example := TeamBadge.new()
		example.team = t
		example.symbol_only = symbols
		b.add_child(example)
		example.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		example.offset_top = 7
		example.offset_bottom = -30
		var caption := UIKit.label(label, "Caps")
		caption.add_theme_font_size_override(&"font_size", 19)
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top = -31
		caption.offset_bottom = -5
		g.add_child(b)


func _select(i: int) -> void:
	if i == (draft.logo_icon if tab == "symbol" else draft.logo_style):
		return
	_remember()
	if tab == "symbol":
		draft.logo_icon = i
		_reveal()
	else:
		draft.logo_style = i
	_apply()


func _palette() -> void:
	var line := UIKit.hbox(6)
	var tabs := UIKit.segment([["0","Fundo"],["1","Detalhe"]], str(_color), func(v: String):
		_color = int(v)
		update_identity())
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(tabs)
	line.add_child(UIKit.button("Inverter", "ChipButton", func():
		_remember()
		var swap := draft.color1
		draft.color1 = draft.color2
		draft.color2 = swap
		_apply()))
	_options.add_child(line)
	var value := draft.color1 if _color == 0 else draft.color2
	var row := UIKit.hbox(8)
	var entry := LineEdit.new()
	entry.text = "#" + value.to_html(false).to_upper()
	entry.max_length = 7
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(entry)
	var submit := func():
		var code := entry.text.strip_edges().trim_prefix("#")
		if code.length() != 6 or not Color.html_is_valid(code):
			UIManager.toast("Digite seis algarismos de cor, por exemplo #DE243C.", UIColors.RED)
			return
		_paint(Color.html(code))
	entry.text_submitted.connect(func(_v: String): submit.call())
	row.add_child(UIKit.button("Aplicar cor", "ChipButton", submit))
	_options.add_child(row)
	if UIColors.contrast(draft.color1, draft.color2) < 1.6:
		_options.add_child(UIKit.label("Pouco contraste. A marca usa um contorno de apoio.", "Small", true))
	var g := _grid(6)
	for hex: String in COLORS:
		var color := Color(hex)
		var b := _tile(color.is_equal_approx(value), 61.0, "#" + hex, _paint.bind(color))
		b.draw.connect(func(): b.draw_rect(Rect2(Vector2.ONE * 7, b.size - Vector2.ONE * 14), color))
		g.add_child(b)
	_options.add_child(UIKit.kicker("Combinações"))
	var pairs := _grid(6)
	for pair: Array in WorldGenerator.TEAM_COLORS:
		var a := Color(String(pair[0]))
		var b := Color(String(pair[1]))
		var sw := _tile(a.is_equal_approx(draft.color1) and b.is_equal_approx(draft.color2), 54.0, "Combinação", _pair.bind(a, b))
		sw.draw.connect(func():
			var box := Rect2(Vector2.ONE * 7, sw.size - Vector2.ONE * 14)
			sw.draw_rect(box, a)
			sw.draw_colored_polygon(PackedVector2Array([box.position + Vector2(box.size.x,0), box.end, box.position + Vector2(0,box.size.y)]), b))
		pairs.add_child(sw)


func _paint(c: Color) -> void:
	if _color == 0:
		_pair(c, draft.color2)
	else:
		_pair(draft.color1, c)


func _pair(a: Color, b: Color) -> void:
	if draft.color1.is_equal_approx(a) and draft.color2.is_equal_approx(b):
		return
	_remember()
	draft.color1 = a
	draft.color2 = b
	_apply()
