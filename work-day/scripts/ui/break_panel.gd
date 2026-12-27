extends CanvasLayer
## Comanda da pausa. O preço, as necessidades e o risco do local são
## prévias da simulação até a confirmação.
const Art := preload("res://scripts/ui/break_icons.gd")
const DISPLAY := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const RUST := Color("a13c26")
const TRACK := Color("cfc3a6")
const UI := preload("res://scripts/ui/office_theme.gd")
var panel := ColorRect.new()
var game: Node
var sim: OfficeSim
var station: RefCounted
var _prices := {}
var _effects := {}
var _sheet: Control
var _prior_speed := 1
var _kind := "coffee"
var _tone := "quiet"
var _items := {}
var _tones := {}
var _clock: Label
var _caption: Label
var _sample: Label
var _context: Label
var _room: Label
var _witnesses: Label
var _order: Label
var _price: Label
var _expense: Label
var _reason: Label
var _proceed: Button
var _summary: Control


func bind(host: Node) -> void:
	game = host
	sim = game.sim
	layer = 19
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.theme = UI.create()
	panel.color = Color("03171bc7")
	panel.mouse_force_pass_scroll_events = false
	panel.hide()


func open() -> void:
	if panel.visible:
		_close(false)
		return
	if game.hud.modal_open() or sim.day_over or not sim.pending_event.is_empty() or sim.response.serving() or not sim.visit.guest.is_empty():
		return
	station = sim.breaks
	for key: String in station.data.items:
		_prices[key] = station.preview(key, "quiet").price
	if not _sheet:
		_build()
	_prior_speed = game.hud.speed_i
	game.hud.set_speed(0)
	game.rig.set_world_input_blocked(true)
	game.story.ticket.hide()
	panel.show()
	_tone = "quiet"
	_refresh()
	_items[_kind].grab_focus()
	_sheet.pivot_offset = _sheet.size * 0.5
	_sheet.create_tween().tween_property(_sheet, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close(started: bool) -> void:
	panel.hide()
	game.hud.set_speed(1 if started else _prior_speed)
	game.rig.set_world_input_blocked(false)
	if started:
		game._select("")
		game.structure_panel.set_open(false)
		if game.hud._team.visible:
			game.hud._close_team()
		game.rig.frame_group(sim.boss.pos)
		game.rig.follow = game.boss_w


func _confirm() -> void:
	if not panel.visible or _proceed.disabled:
		return
	var error: String = station.start(_kind, _tone)
	if error.is_empty():
		_close(true)
	else:
		_refresh()
		_reason.text = error
		_reason.add_theme_color_override("font_color", RUST)


func _input(event: InputEvent) -> void:
	if not panel.visible or not event is InputEventKey or event.echo or not event.pressed:
		return
	var key: int = event.keycode
	if key == KEY_ESCAPE or key == KEY_X:
		_close(false)
	elif key >= KEY_1 and key < KEY_1 + _items.size():
		_choose(_items.keys()[key - KEY_1])
		_items[_kind].grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _label(parent: Control, value: String, box: Rect2, px: int, tint: Color, font: Font = UI.FACE) -> Label:
	var text := Label.new()
	parent.add_child(text)
	text.position = box.position
	text.size = box.size
	text.text = value
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_override("font", font)
	text.add_theme_font_size_override("font_size", px)
	text.add_theme_color_override("font_color", tint)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text


func _button(key: String, value: String, box: Rect2, callback: Callable, px := 25) -> Button:
	var btn := Button.new()
	btn.name = key
	btn.text = value
	btn.position = box.position
	btn.size = box.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(callback)
	btn.add_theme_font_size_override("font_size", px)
	btn.add_theme_font_override("font", UI.TITLE)
	_sheet.add_child(btn)
	return btn


func _build() -> void:
	_sheet = Control.new()
	_sheet.name = "Counter"
	panel.add_child(_sheet)
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.size = Vector2(1436, 850)
	_sheet.position = (panel.size - _sheet.size) * 0.5
	_sheet.draw.connect(_counter)
	_label(_sheet, "INTERVALO", Rect2(48, 29, 487, 106), 80, UI.GOLD, DISPLAY)
	_clock = _label(_sheet, "", Rect2(495, 54, 246, 52), 22, UI.PAPER, UI.NUMBERS)
	_button("LeaveBreak", "Fechar    Esc", Rect2(752, 52, 158, 54), _close.bind(false), 22)
	_label(_sheet, "01    O QUE VAI SER?", Rect2(50, 143, 730, 47), 23, UI.MINT, UI.NUMBERS)
	for key: String in station.data.items:
		var i := _items.size()
		var item: Dictionary = station.data.items[key]
		var button := _button("Item_" + key, "", Rect2(49 + i * 174, 202, 163, 201), _choose.bind(key))
		_items[key] = button
		button.accessibility_name = str(item.name) + ", " + _money(_prices[key])
		button.tooltip_text = str(item.note)
		button.draw.connect(_product.bind(button, key, i + 1))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
	_caption = _label(_sheet, "", Rect2(50, 411, 852, 64), 21, UI.PAPER)
	_label(_sheet, "02    QUAL É O CLIMA?", Rect2(50, 483, 852, 49), 23, UI.MINT, UI.NUMBERS)
	for key: String in station.data.tones:
		var i := _tones.size()
		var tone: Dictionary = station.data.tones[key]
		var b := _button("Tone_" + key, tone.name, Rect2(49 + (i % 3) * 290, 543 + (i / 3) * 63, 279, 54), _set_tone.bind(key), 24)
		b.tooltip_text = tone.note
		_tones[key] = b
	_sample = _label(_sheet, "", Rect2(76, 684, 812, 67), 25, UI.PAPER)
	_context = _label(_sheet, "", Rect2(76, 750, 812, 68), 20, UI.MINT)
	_label(_sheet, "COMANDA", Rect2(1005, 43, 310, 77), 58, UI.INK, DISPLAY)
	_room = _label(_sheet, "", Rect2(1008, 123, 370, 45), 27, RUST, UI.TITLE)
	_witnesses = _label(_sheet, "", Rect2(1008, 166, 375, 34), 19, UI.INK)
	_order = _label(_sheet, "", Rect2(1008, 226, 242, 46), 25, UI.INK, UI.TITLE)
	_price = _label(_sheet, "", Rect2(1245, 226, 128, 46), 24, RUST, UI.NUMBERS)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_expense = _label(_sheet, "", Rect2(1008, 273, 370, 64), 18, UI.INK)
	_label(_sheet, "EFEITOS PREVISTOS", Rect2(1008, 350, 375, 39), 20, RUST, UI.NUMBERS)
	_summary = Control.new()
	_summary.position = Vector2(1008, 399)
	_summary.size = Vector2(366, 192)
	_summary.draw.connect(_meters)
	_sheet.add_child(_summary)
	_reason = _label(_sheet, "", Rect2(1008, 606, 365, 101), 20, RUST)
	_proceed = _button("StartBreak", "", Rect2(1006, 727, 370, 69), _confirm, 26)
	_proceed.add_theme_stylebox_override("normal", UI.box(UI.INK, 1))
	_proceed.add_theme_stylebox_override("hover", UI.box(Color("205055"), 1))
	_proceed.add_theme_color_override("font_color", UI.GOLD)
	_proceed.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, 1, RUST))


func _money(price: int) -> String:
	return "Grátis" if price == 0 else "R$ %d" % price


func _choose(key: String) -> void:
	_kind = key
	_refresh()


func _set_tone(key: String) -> void:
	_tone = key
	_refresh()


func _refresh() -> void:
	for key: String in _items:
		var b: Button = _items[key]
		b.add_theme_stylebox_override("normal", UI.box(UI.GOLD if key == _kind else UI.WELL, 2, UI.LINE))
		b.add_theme_stylebox_override("hover", UI.box(UI.GOLD if key == _kind else Color("205055"), 2, UI.MINT))
		b.accessibility_name = str(station.data.items[key].name) + ", " + _money(_prices[key])
		b.queue_redraw()
	for key: String in _tones:
		var b: Button = _tones[key]
		b.add_theme_stylebox_override("normal", UI.box(UI.MINT if key == _tone else Color("204147"), 1))
		b.add_theme_stylebox_override("hover", UI.box(UI.MINT.lightened(0.15) if key == _tone else Color("33585c"), 1))
		for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(state, UI.INK if key == _tone else UI.PAPER)
	var item: Dictionary = station.data.items[_kind]
	var tone: Dictionary = station.data.tones[_tone]
	var info: Dictionary = station.preview(_kind, _tone)
	_clock.text = "DIA %02d    %s" % [sim.day, sim.clock_text()]
	_caption.text = item.note
	_sample.text = "“%s”" % tone.line if not str(tone.line).is_empty() else tone.name
	_context.text = tone.note
	_room.text = info.room
	_witnesses.text = "1 pessoa por perto" if info.people == 1 else "%d pessoas por perto" % info.people
	_order.text = "%s   /   %d min" % [item.name, item.minutes]
	_price.text = _money(info.price)
	_expense.text = "Gasto pessoal acumulado    R$ %d\nCervejas hoje    %d" % [info.expense, info.beers]
	_reason.text = info.reason if info.reason != "" else info.alert
	_reason.add_theme_color_override("font_color", RUST if info.reason != "" or _kind in ["smoke", "beer"] else UI.INK)
	_proceed.disabled = info.reason != ""
	_proceed.text = "Indisponível" if _proceed.disabled else "Fazer pausa   /   " + _money(info.price + info.taxi)
	if info.taxi > 0:
		_expense.text += "      Táxi  +R$ %d" % info.taxi
	_effects = info.needs
	_summary.queue_redraw()


func _product(canvas: Button, key: String, index: int) -> void:
	var active := key == _kind or canvas.button_pressed
	var tint := UI.INK if active else UI.PAPER
	var item: Dictionary = station.data.items[key]
	Art.draw(canvas, key, Vector2(23, 10 if canvas.is_hovered() else 14), active)
	canvas.draw_string(UI.NUMBERS, Vector2(12, 23), str(index), HORIZONTAL_ALIGNMENT_LEFT, 24, 16, tint)
	canvas.draw_string(UI.TITLE, Vector2(0, 152), item.name, HORIZONTAL_ALIGNMENT_CENTER, 163, 27, tint)
	canvas.draw_string(UI.NUMBERS, Vector2(0, 181), _money(_prices[key]), HORIZONTAL_ALIGNMENT_CENTER, 163, 18, tint if active else UI.MINT)


func _counter() -> void:
	_sheet.draw_rect(Rect2(4, 8, 1436, 850), Color("021114bd"))
	_sheet.draw_rect(Rect2(0, 0, 1436, 850), UI.INK)
	for i in 36:
		_sheet.draw_colored_polygon(PackedVector2Array([Vector2(12 + i * 26, 0), Vector2(38 + i * 26, 0),
			Vector2(26 + i * 26, 18), Vector2(i * 26, 18)]), UI.VERMILION if i % 2 else UI.PAPER)
	_sheet.draw_line(Vector2(53, 688), Vector2(53, 811), UI.GOLD, 5)
	_sheet.draw_rect(Rect2(962, 19, 454, 812), UI.PAPER)
	for i in 23:
		for y in [19, 831]:
			_sheet.draw_circle(Vector2(970 + i * 20, y), 5, UI.INK, true, -1, true)
	for y in [213, 343, 594, 712]:
		_sheet.draw_dashed_line(Vector2(1008, y), Vector2(1372, y), TRACK, 2, 7)
	for i in 19:
		_sheet.draw_rect(Rect2(1281 + 5 * i, 67, 1 + i % 4, 38), UI.INK)


func _meters() -> void:
	var i := 0
	for key: String in _effects:
		var before := Campanha.need(key)
		var after := clampf(before + float(_effects[key]), 0.0, 1.0)
		var benefit := after < before if key in ["fome", "sede", "estresse", "bexiga"] else after > before
		var color := Color("167463") if benefit else RUST
		var y := 30 + 47 * i
		_summary.draw_string(UI.FACE, Vector2(0, y), key.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 94, 19, UI.INK)
		_summary.draw_rect(Rect2(100, y - 13, 130, 10), TRACK)
		_summary.draw_rect(Rect2(100, y - 13, 130 * minf(before, after), 10), UI.INK)
		_summary.draw_rect(Rect2(100 + 130 * minf(before, after), y - 13, 130 * absf(after - before), 10), color)
		_summary.draw_line(Vector2(100 + 130 * after, y - 17), Vector2(100 + 130 * after, y + 1), color, 3)
		var values := "%d → %d%%" % [roundi(before * 100), roundi(after * 100)]
		_summary.draw_string(UI.NUMBERS, Vector2(236, y), values, HORIZONTAL_ALIGNMENT_RIGHT, 130, 18, color)
		i += 1
