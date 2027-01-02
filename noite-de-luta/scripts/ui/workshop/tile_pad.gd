class_name TilePad
extends VBoxContainer
## Muitas opções de uma vez, numa grade: com desenho (formas, tatuagens, malhas, bandeiras, letras) ou só com
## o nome. Tocar já troca. Os desenhos entram aos poucos, sem travar a tela, e listas longas têm busca.

const SEARCH_FROM := 40

var _act := Callable()
var _draw_one := Callable()
var _now: Variant
var _tiles: Array = []
var _queue: Array = []
var _grid: GridContainer
var _want := ""
var _family := ""
## O desenho já tem as cores dele: não escurece na opção escolhida.
var colored := false
## Desenho com detalhe, que pede uma peça maior.
var _roomy := false


## `draw_one`: opção -> Texture2D, ou Callable() para grade só de nomes.
static func make(f: Dictionary, now: Variant, column: float, act: Callable) -> TilePad:
	return TilePad.new()._fill(f, now, column, act)


func _fill(f: Dictionary, now: Variant, column: float, act: Callable) -> TilePad:
	add_theme_constant_override(&"separation", 10)
	_act = act
	_now = now
	_draw_one = f.get("mini", Callable())
	var ops: Array = f.ops
	if ops.size() > SEARCH_FROM:
		_search()
		_families(ops)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 8)
	var drawn: bool = _draw_one.is_valid()
	var named: bool = drawn and bool(f.get("nomes", false))
	colored = bool(f.get("colorido", false))
	_roomy = bool(f.get("largo", false))
	_grid.columns = maxi(2, floori((column + 8.0) / (_least(drawn, named) + 8.0)))
	add_child(_grid)
	for op: Array in ops:
		_tile(op, drawn, named, (column - 8.0 * (_grid.columns - 1)) / _grid.columns)
	set_process(not _queue.is_empty())
	return self


## Largura mínima de uma peça da grade.
func _least(drawn: bool, named: bool) -> float:
	return 150.0 if not drawn else (118.0 if _roomy else 112.0 if named else 84.0)


func _tile(op: Array, drawn: bool, named: bool, wide: float) -> void:
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.toggle_mode = true
	b.button_pressed = DesignSpec.same(op[0], _now)
	var words := DesignSpec.word(String(op[1]))
	b.accessibility_name = words
	b.tooltip_text = words
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not drawn or named:
		b.text = words
	if drawn:
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if named else VERTICAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(0, roundf(wide * (1.0 if _roomy else (0.86 if named else 0.92))))
		b.add_theme_constant_override(&"icon_max_width", roundi(wide * (0.64 if _roomy else (0.5 if named else 0.74))))
		# O desenho claro escurece na opção escolhida, que é papel; a bandeira fica com as cores dela.
		var on := Color.WHITE if named or colored else Color("#17181c")
		for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_focus_color"]:
			b.add_theme_color_override(state, Color.WHITE)
		for state: StringName in [&"icon_pressed_color", &"icon_hover_pressed_color"]:
			b.add_theme_color_override(state, on)
		if named:
			b.add_theme_font_size_override(&"font_size", 17)
		_queue.append([b, op[0]])
	else:
		b.custom_minimum_size.y = UITokens.H_BUTTON_SM
	b.pressed.connect(_choose.bind(b, op[0]))
	_grid.add_child(b)
	_tiles.append([b, op[0], words.to_lower(), String(op[2]) if op.size() > 2 else ""])


func _choose(_b: Button, v: Variant) -> void:
	show_value(v)
	Sfx.play("tab", -6.0)
	_act.call(v)


func _search() -> void:
	var line := LineEdit.new()
	line.name = "Busca"
	line.placeholder_text = I18n.t("Buscar")
	line.accessibility_name = line.placeholder_text
	line.custom_minimum_size.y = 56
	line.clear_button_enabled = true
	line.text_changed.connect(func(words: String):
		_want = words.strip_edges().to_lower()
		_sift())
	add_child(line)


func _sift() -> void:
	for it: Array in _tiles:
		(it[0] as Button).visible = (_want == "" or String(it[2]).contains(_want)) and (_family == "" or it[3] == _family)


## Opção com família (golpe de mão, chute, joelho, cotovelo) ganha um botão por família.
func _families(ops: Array) -> void:
	var names: Array[String] = []
	for op: Array in ops:
		if op.size() > 2 and not String(op[2]) in names:
			names.append(op[2])
	if names.size() < 2:
		return
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 8)
	row.add_theme_constant_override(&"v_separation", 8)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for name_ in names:
		var b := UIKit.button(I18n.t(name_), "ChipButton")
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.y = 46
		b.toggled.connect(func(on: bool):
			if on or _family == name_:
				_family = name_ if on else ""
				_sift())
		row.add_child(b)
	add_child(row)


func show_value(v: Variant) -> void:
	_now = v
	for it: Array in _tiles:
		(it[0] as Button).set_pressed_no_signal(DesignSpec.same(it[1], v))


func first() -> Control:
	for it: Array in _tiles:
		if (it[0] as Button).button_pressed:
			return it[0]
	return _tiles[0][0] if not _tiles.is_empty() else null


func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - start < 6000:
		var it: Array = _queue.pop_front()
		(it[0] as Button).icon = _draw_one.call(it[1])
	if _queue.is_empty():
		set_process(false)
