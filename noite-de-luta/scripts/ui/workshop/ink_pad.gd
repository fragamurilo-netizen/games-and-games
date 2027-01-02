class_name InkPad
extends TilePad
## Escolher uma tatuagem entre as do catálogo: pela parte do corpo, pelo tamanho, pelo tema ou pelo nome. O desenho entra na
## grade quando ela passa por perto dele.

const SIZES := [["p", "Pequena", 0.0, 6.0], ["m", "Média", 6.0, 13.0], ["g", "Grande", 13.0, 999.0]]
const AHEAD := 0.5

var _zone := ""
var _span := ""
var _theme := ""
var _closed: Array = []
var _bar: VBoxContainer
var _tools: HBoxContainer
var _line: LineEdit
var _none: Label
var _scroll: ScrollContainer
var _cards := {}
var _waiting := {}
var _was := [-1, -1.0]


## `act` recebe o desenho e o lugar escolhido no filtro ("" para qualquer um). `closed`: lugares que este corpo não mostra.
static func pick(now: String, zone: String, closed: Array, column: float, act: Callable) -> InkPad:
	var v := InkPad.new()
	v._zone = zone if zone not in closed else ""
	v._closed = closed
	for c: Dictionary in InkCatalog.all():
		v._cards[c.id] = c
	v._fill({"k": "m", "ops": InkDesign.drawings(), "mini": func(id: String) -> Texture2D: return InkPlate.thumb(id), "nomes": true}, now, column,
		func(id: String): act.call(id, v._zone))
	v._waiting = {}
	for it: Array in v._queue:
		v._waiting[it[0]] = it[1]
	v._queue = []
	v._none = UIKit.label(I18n.t("Nenhum desenho assim. Tire um dos filtros."), "Body", true)
	v.add_child(v._none)
	v._sift()
	return v


func _least(_drawn: bool, _named: bool) -> float:
	return 124.0


func _tile(op: Array, drawn: bool, named: bool, wide: float) -> void:
	super([op[0], op[1]], drawn, named, wide)
	var it: Array = _tiles.back()
	var b: Button = it[0]
	var words := I18n.tc("tinta", String(op[1]))
	b.text = words
	b.tooltip_text = words
	b.accessibility_name = words
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_constant_override(&"icon_max_width", roundi(wide * 0.62))
	it[2] = (words + " " + I18n.tc("tinta", String(op[2]))).to_lower()
	# Tinta é clara no fundo escuro e escura no papel da escolhida.
	for state: StringName in [&"icon_pressed_color", &"icon_hover_pressed_color"]:
		b.add_theme_color_override(state, Color("#17181c"))


## A busca divide a linha com os tamanhos: no celular cada linha a menos é uma fileira de desenhos a mais.
func _search() -> void:
	super()
	_line = get_child(get_child_count() - 1)
	remove_child(_line)
	_line.custom_minimum_size = Vector2(120, 46)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _families(_ops: Array) -> void:
	_bar = UIKit.vbox(8)
	add_child(_bar)
	_tools = UIKit.hbox(8)
	_tools.add_child(_line)
	add_child(_tools)
	_sync_bar()


func _sync_bar() -> void:
	UIKit.clear(_bar)
	var zones := [["", "Corpo todo"]] + InkCatalog.ZONES.keys().filter(func(z: String) -> bool: return z not in _closed).map(func(z: String) -> Array: return [z, InkCatalog.ZONES[z]])
	_bar.add_child(UIKit.scroll_tabs(zones, _zone, func(z: String):
		_zone = z
		_sync_bar()
		_sift()))
	for old in _tools.get_children():
		if old != _line:
			_tools.remove_child(old)
			old.queue_free()
	var row := _tools
	for s: Array in SIZES:
		row.add_child(_chip(I18n.t(s[1]), _span == s[0], func():
			_span = s[0] if _span != s[0] else ""))
	row.add_child(_chip(I18n.t("Tema") if _theme == "" else I18n.tc("tinta", _theme).capitalize(), _theme != "", func():
		if _theme != "":
			_theme = ""
			return
		var names := []
		for op: Array in InkDesign.drawings():
			if op[2] not in names and _fits(_cards[op[0]], ""):
				names.append(op[2])
		names.sort_custom(func(a: String, b: String) -> bool: return I18n.tc("tinta", a).naturalnocasecmp_to(I18n.tc("tinta", b)) < 0)
		PickSheet.open("Tema", names.map(func(n: String) -> Array: return [n, I18n.tc("tinta", n).capitalize()]), "", func(key: String):
			_theme = key
			_sync_bar()
			_sift())))


func _chip(words: String, on: bool, go: Callable) -> Button:
	var b := UIKit.button(words, "ChipButton")
	b.toggle_mode = true
	b.button_pressed = on
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size.y = 46
	b.pressed.connect(func():
		go.call()
		_sync_bar.call_deferred()
		_sift())
	return b


func _fits(c: Dictionary, theme_: String) -> bool:
	if _zone != "" and _zone not in c.partes or _zone == "" and (c.partes as Array).all(func(z: String) -> bool: return z in _closed):
		return false
	if theme_ != "" and c.tema != theme_:
		return false
	for s: Array in SIZES:
		if s[0] == _span and (float(c.cm) <= s[2] or float(c.cm) > s[3]):
			return false
	return true


func _sift() -> void:
	var any := false
	for it: Array in _tiles:
		var on: bool = (_want == "" or String(it[2]).contains(_want)) and _fits(_cards[it[1]], _theme)
		(it[0] as Button).visible = on
		any = any or on
	if _none != null:
		_none.visible = not any
	_was = [-1, -1.0]
	set_process(true)


## Só os desenhos à vista, e os da próxima tela.
func _process(_delta: float) -> void:
	if _scroll == null:
		var up := get_parent()
		while up != null and not up is ScrollContainer:
			up = up.get_parent()
		_scroll = up
	if _scroll == null or not is_visible_in_tree():
		return
	var mark := [_scroll.scroll_vertical, size.y]
	if mark == _was:
		return
	var view := _scroll.get_global_rect()
	var near := view.grow(view.size.y * AHEAD)
	var start := Time.get_ticks_usec()
	for it: Array in _tiles:
		var b: Button = it[0]
		if not _waiting.has(b) or not b.visible or not near.intersects(b.get_global_rect()):
			continue
		b.icon = _draw_one.call(_waiting[b])
		_waiting.erase(b)
		if Time.get_ticks_usec() - start > 6000:
			return
	_was = mark
