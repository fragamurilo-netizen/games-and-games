class_name OptionRow
extends Button
## Uma linha de ajuste, como nos jogos de luta: o nome à esquerda e o valor à direita, entre duas setas.
## Esquerda e direita (tecla, direcional, analógico ou toque de cada lado do valor) trocam na hora.
## A linha escolhida ganha a fita; a frase que explica o ajuste vai para o pé da página (OptionList).

signal selected(row: OptionRow)

enum Kind { PICK, GAUGE, GO }

const TICKS := 10

var title := ""
var hint := ""
var kind := Kind.PICK
## [[valor, nome já traduzido], ...]
var values: Array = []
var index := 0
var level := 0
var chosen := false:
	set(v):
		if chosen != v:
			chosen = v
			_stick()
var _act := Callable()
var _at := -1.0
var _grow := 0.0
var _tw: Tween


## Lista de valores. `act` recebe o valor novo.
static func pick(name_: String, options: Array, now: Variant, act: Callable, note := "") -> OptionRow:
	var r := OptionRow.new()
	r.title = name_
	r.hint = note
	r.values = options
	r._act = act
	r.set_value(now)
	return r


static func toggle(name_: String, on: bool, act: Callable, note := "") -> OptionRow:
	return pick(name_, [[false, I18n.t("Desligado")], [true, I18n.t("Ligado")]], on, act, note)


## De 0 a 100, em dez traços.
static func gauge(name_: String, now: int, act: Callable, note := "") -> OptionRow:
	var r := OptionRow.new()
	r.kind = Kind.GAUGE
	r.title = name_
	r.hint = note
	r.level = clampi(roundi(now / 10.0) * 10, 0, 100)
	r._act = act
	r._tell()
	return r


## Só abre ou faz alguma coisa. `now` é o que aparece à direita (o idioma em uso, a versão).
static func go(name_: String, act: Callable, note := "", now := "") -> OptionRow:
	var r := OptionRow.new()
	r.kind = Kind.GO
	r.title = name_
	r.hint = note
	r.values = [[0, now]]
	r._act = act
	r._tell()
	return r


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size.y = tall()
	var bare := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, bare)
	resized.connect(queue_redraw)
	focus_entered.connect(_take)
	focus_exited.connect(_stick)
	button_down.connect(_stick)
	button_up.connect(_stick)
	pressed.connect(_tapped)
	mouse_entered.connect(_hover)


## Dedo pede altura; mouse, teclado e controle não.
static func tall() -> int:
	return 50 if AppSettings.only_3d() else 66


func set_value(now: Variant) -> void:
	index = 0
	for i in values.size():
		if typeof(values[i][0]) == typeof(now) and values[i][0] == now:
			index = i
	_tell()


func value() -> Variant:
	return level if kind == Kind.GAUGE else values[index][0]


func value_name() -> String:
	if kind == Kind.GAUGE:
		return "%d%%" % level
	return String(values[index][1]) if not values.is_empty() else ""


func _tell() -> void:
	accessibility_name = title if value_name() == "" else title + ": " + value_name()
	queue_redraw()


## Um passo para o lado. Listas dão a volta; a régua para nas pontas.
func nudge(dir: int) -> void:
	match kind:
		Kind.GO:
			return
		Kind.GAUGE:
			_set_level(level + dir * 10)
		_:
			if values.size() < 2:
				return
			index = posmod(index + dir, values.size())
			Sfx.click()
			_tell()
			_act.call(values[index][0])


func _set_level(to: int) -> void:
	to = clampi(to, 0, 100)
	if to == level:
		return
	level = to
	_tell()
	_act.call(level)


## Controle: esquerda e direita mudam o valor em vez de trocar de linha.
func pad_move(side: int) -> bool:
	if kind == Kind.GO or side not in [SIDE_LEFT, SIDE_RIGHT]:
		return false
	nudge(-1 if side == SIDE_LEFT else 1)
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_at = event.position.x
	elif event is InputEventMouseMotion and _at >= 0.0 and event.button_mask & MOUSE_BUTTON_MASK_LEFT and kind == Kind.GAUGE:
		var box := _value_box()
		if _at >= box.position.x:
			_slide(event.position.x)
	elif event is InputEventKey and event.pressed and kind != Kind.GO:
		if event.is_action(&"ui_left"):
			nudge(-1)
			accept_event()
		elif event.is_action(&"ui_right"):
			nudge(1)
			accept_event()


func _tapped() -> void:
	var x := _at
	_at = -1.0
	_take()
	if kind == Kind.GO:
		Sfx.click()
		_act.call()
		return
	if x < 0.0:
		if kind == Kind.PICK:
			nudge(1)
		return
	var box := _value_box()
	if kind == Kind.GAUGE:
		if x < box.position.x:
			return
		if x < box.position.x + 34.0:
			nudge(-1)
		elif x > box.end.x - 34.0:
			nudge(1)
		else:
			_slide(x)
		Sfx.click()
	else:
		nudge(-1 if x >= box.position.x and x < box.get_center().x else 1)


func _slide(x: float) -> void:
	var bars := _value_box().grow_individual(-34.0, 0.0, -34.0, 0.0)
	_set_level(ceili(clampf((x - bars.position.x) / bars.size.x, 0.0, 1.0) * TICKS) * 10)


func _hover() -> void:
	if not DisplayServer.is_touchscreen_available() and not disabled:
		grab_focus()


func _take() -> void:
	chosen = true
	selected.emit(self)
	_stick()


func _taped() -> bool:
	return chosen or has_focus() or button_pressed or is_pressed()


func _stick() -> void:
	var goal := 1.0 if _taped() else 0.0
	if _tw != null:
		_tw.kill()
	if not is_inside_tree() or not Anim.on() or goal < _grow:
		_grow = goal
		queue_redraw()
		return
	_tw = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tw.tween_method(func(v: float):
		_grow = v
		queue_redraw(), _grow, goal, 0.12)


func _value_box() -> Rect2:
	var w := clampf(size.x * 0.45, 190.0, 330.0)
	return Rect2(size.x - w, 0.0, w, size.y)


func _draw() -> void:
	if size.x < 40.0:
		return
	if _grow > 0.0:
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow)
	var ink := Color.WHITE if _grow > 0.0 else UIColors.TEXT
	if disabled:
		ink = Color(ink, 0.38)
	var box := _value_box()
	var mid := size.y * 0.5
	var px := 22 if AppSettings.only_3d() else 24
	var room := size.x - (box.size.x + 14.0 if kind != Kind.GO or value_name() != "" else 0.0)
	_line(title, Rect2(0, 0, room, size.y), px, 640.0, ink, HORIZONTAL_ALIGNMENT_LEFT)
	if kind == Kind.GO:
		if value_name() != "":
			_line(value_name(), box, px, 560.0, Color(ink, 0.72), HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var can_less := kind != Kind.GAUGE or level > 0
	var can_more := kind != Kind.GAUGE or level < 100
	_arrow(Vector2(box.position.x + 14.0, mid), -1.0, Color(ink, 0.85 if can_less else 0.25))
	_arrow(Vector2(box.end.x - 14.0, mid), 1.0, Color(ink, 0.85 if can_more else 0.25))
	var inner := box.grow_individual(-34.0, 0.0, -34.0, 0.0)
	if kind == Kind.GAUGE:
		if level == 0:
			_line(I18n.t("Desligado"), inner, px, 760.0, ink, HORIZONTAL_ALIGNMENT_CENTER)
			return
		var step := inner.size.x / TICKS
		for i in TICKS:
			var on := i < level / 10
			draw_rect(Rect2(roundf(inner.position.x + i * step + 1.5), mid - 9.0, roundf(step - 4.0), 18.0), ink if on else Color(ink, 0.24))
		return
	var many := values.size() > 2 and values.size() <= 10
	_line(value_name(), Rect2(inner.position.x, -4.0 if many else 0.0, inner.size.x, size.y), px, 780.0, ink, HORIZONTAL_ALIGNMENT_CENTER)
	if many:
		# Onde o valor está entre os outros.
		var w := minf(16.0, inner.size.x / values.size() - 3.0)
		var left := inner.get_center().x - (w + 3.0) * values.size() * 0.5
		for i in values.size():
			draw_rect(Rect2(roundf(left + i * (w + 3.0)), mid + px * 0.62, roundf(w), 3.0), ink if i == index else Color(ink, 0.28))


## Escreve apertando a letra até caber: primeiro a largura, depois o tamanho.
func _line(words: String, box: Rect2, px: int, weight: float, tint: Color, side: HorizontalAlignment) -> void:
	var font: Font
	var w := 0.0
	for wide: float in [100.0, 88.0, 76.0, 66.0]:
		font = Fonts.cut(weight, wide)
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if w <= box.size.x:
			break
	while w > box.size.x and px > 13:
		px -= 1
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := box.position.x
	if side == HORIZONTAL_ALIGNMENT_CENTER:
		x += (box.size.x - w) * 0.5
	elif side == HORIZONTAL_ALIGNMENT_RIGHT:
		x += box.size.x - w
	draw_string(font, Vector2(roundf(x), roundf(box.get_center().y + px * PosterLabel.CAP * 0.5)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _arrow(at: Vector2, dir: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(5.0 * dir, 0), at + Vector2(-4.0 * dir, -7), at + Vector2(-4.0 * dir, 7)]), tint)
