extends Control
## Conversa em pé, cara a cara: quem fala, o que fala e o que dá para responder. Serve para o técnico, a família, o
## empresário e qualquer pessoa que apareça num lugar. Não decide nada: devolve a escolha para quem abriu.
##
## Cena: {"name","role","lines": [texto ou {"t","me": bool}], "options": [{"k","t","hint"?,"off"?}]}
signal speaking(on: bool, mine: bool)

const RED := Color("#D20A0A")
var _scene := {}
var _pick := Callable()
var _done := Callable()
var _at := 0
var _shown := 0.0
var _text := ""
var _plate: PanelContainer
var _name: Label
var _role: Label
var _line: Label
var _rows: VBoxContainer
var _tip: Label
var _asking := false
var _born := 0
var _settle := 0 ## quadros em que a caixa ainda se ajeita (o texto quebrado só sabe a altura depois de medido)
var pad := false
var touch := true


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_plate = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.045, 0.048, 0.056, 0.94)
	box.border_color = RED
	box.border_width_left = 5
	box.content_margin_left = 26
	box.content_margin_right = 24
	box.content_margin_top = 18
	box.content_margin_bottom = 18
	_plate.add_theme_stylebox_override(&"panel", box)
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 12)
	v.add_child(head)
	_name = _make(UfcTv.heavy(), 27, Color.WHITE)
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_name)
	_role = _make(Fonts.ui(600, 88), 18, Color(1, 1, 1, 0.66))
	_role.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_role)
	_line = _make(Fonts.ui(600, 100), 24, Color(1, 1, 1, 0.97))
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(_line)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 7)
	v.add_child(_rows)
	_tip = _make(Fonts.ui(600, 88), 17, Color(1, 1, 1, 0.55))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_tip)


func _make(font: Font, px: int, tint: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", tint)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


func open(scene: Dictionary, pick: Callable, done: Callable) -> void:
	_scene = scene
	_pick = pick
	_done = done
	_at = -1
	visible = true
	_born = Time.get_ticks_msec()
	_name.text = String(scene.get("name", ""))
	_role.text = I18n.t(String(scene.get("role", "")))
	_next()


func close() -> void:
	if not visible:
		return
	visible = false
	speaking.emit(false, false)
	var cb := _done
	_done = Callable()
	if cb.is_valid():
		cb.call()


func _next() -> void:
	UIKit.clear(_rows)
	_asking = false
	var lines: Array = _scene.get("lines", [])
	_at += 1
	if _at >= lines.size():
		_ask()
		return
	var row: Variant = lines[_at]
	var mine := row is Dictionary and bool((row as Dictionary).get("me", false))
	_text = String((row as Dictionary).t) if row is Dictionary else String(row)
	_shown = 0.0
	_line.visible = true
	_line.text = _text
	_line.visible_characters = 0
	_line.add_theme_color_override(&"font_color", Color("#FFD9A8") if mine else Color(1, 1, 1, 0.97))
	_tip.text = ""
	_settle = 3
	speaking.emit(true, mine)


func _ask() -> void:
	speaking.emit(false, false)
	var options: Array = _scene.get("options", [])
	if options.is_empty():
		close()
		return
	_asking = true
	_tip.text = ""
	# Pergunta sem fala: só o nome e as respostas.
	_line.visible = not (_scene.get("lines", []) as Array).is_empty()
	var first: Button = null
	for i in options.size():
		var o: Dictionary = options[i]
		var b := _row(i, o)
		_rows.add_child(b)
		if first == null and not b.disabled:
			first = b
	if first != null and not touch:
		first.grab_focus.call_deferred()
	_settle = 3


func _row(i: int, o: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size.y = 54
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.text = ("%d.  " % (i + 1) if not touch and not pad else "") + String(o.t)
	b.disabled = bool(o.get("off", false))
	b.add_theme_font_override(&"font", Fonts.ui(700, 88))
	b.add_theme_font_size_override(&"font_size", 21)
	var looks := {"normal": Color(1, 1, 1, 0.10), "hover": Color(1, 1, 1, 0.20), "pressed": RED, "focus": Color(0, 0, 0, 0), "disabled": Color(1, 1, 1, 0.05)}
	for key: String in looks:
		var st := StyleBoxFlat.new()
		st.bg_color = looks[key]
		st.content_margin_left = 16
		st.content_margin_right = 14
		st.content_margin_top = 9
		st.content_margin_bottom = 9
		if key == "focus":
			st.draw_center = false
			st.border_color = Color.WHITE
			st.set_border_width_all(2)
		b.add_theme_stylebox_override(key, st)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color.WHITE)
	b.add_theme_color_override(&"font_disabled_color", Color(1, 1, 1, 0.40))
	b.pressed.connect(_choose.bind(i))
	return b


func _choose(i: int) -> void:
	var options: Array = _scene.get("options", [])
	if not _asking or i >= options.size() or bool((options[i] as Dictionary).get("off", false)):
		return
	_asking = false
	AudioManager.click()
	var got: Variant = _pick.call(String((options[i] as Dictionary).k))
	if got is Dictionary and not (got as Dictionary).is_empty():
		var who := _scene
		_scene = got
		if not _scene.has("name"):
			_scene["name"] = who.get("name", "")
			_scene["role"] = who.get("role", "")
		_name.text = String(_scene.get("name", ""))
		_role.text = I18n.t(String(_scene.get("role", "")))
		_at = -1
		_next()
	else:
		close()


func _process(delta: float) -> void:
	if not visible:
		return
	if _settle > 0:
		_settle -= 1
		_place()
		_plate.modulate.a = 1.0 if _settle < 2 else 0.0
	if not _asking and _line.visible_characters >= 0:
		_shown += delta * 62.0
		if int(_shown) >= _text.length():
			_line.visible_characters = -1
			speaking.emit(false, false)
			_tip.text = "▸" if touch else ("A" if pad else "E")
		else:
			_line.visible_characters = int(_shown)


func advance() -> void:
	if _asking or Time.get_ticks_msec() - _born < 160:
		return
	if _line.visible_characters >= 0:
		_shown = 99999.0
		_line.visible_characters = -1
		speaking.emit(false, false)
		_tip.text = "▸" if touch else ("A" if pad else "E")
		return
	_next()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		touch = e.device == InputEvent.DEVICE_ID_EMULATION
		advance()
		accept_event()
	elif e is InputEventScreenTouch:
		touch = true
		accept_event()


func _input(e: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		touch = false
		pad = false
		var n: int = e.keycode - KEY_1
		if _asking and n >= 0 and n < (_scene.get("options", []) as Array).size():
			_choose(n)
			get_viewport().set_input_as_handled()
		elif not _asking and e.keycode in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
			advance()
			get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		touch = false
		pad = true
		if not _asking and e.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]:
			advance()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place()


## Falando, a caixa fica no pé da tela. Na hora de escolher, deitado, ela vai para a esquerda: o rosto de quem espera a
## resposta continua à vista na direita.
func _place() -> void:
	if _plate == null or size.x < 10.0:
		return
	var tall := size.y > size.x
	var wide := minf(size.x - 32.0, 760.0) if tall else (clampf(size.x * 0.43, 420.0, 640.0) if _asking else minf(size.x * 0.66, 760.0))
	_plate.custom_minimum_size = Vector2(wide, 0)
	_plate.reset_size()
	var x := 34.0 if _asking and not tall else (size.x - _plate.size.x) * 0.5
	_plate.position = Vector2(x, size.y - _plate.size.y - (40.0 if tall else 26.0))
