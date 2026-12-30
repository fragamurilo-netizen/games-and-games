extends Button
## Coluna de rostos da seleção de lutador: a escolha fica maior, no centro, com a moldura do
## canto. Roda com direcional, teclado, roda do mouse, arrasto do dedo ou toque num rosto.
## Os quadros são poucos e reaproveitados, então um elenco de cem nomes custa o mesmo que um de dez.

signal picked(index: int)
signal confirmed
## Esquerda e direita (−1 ou 1): a tela decide o que troca.
signal stepped(direction: int)

const GAP := 7.0
const REST := 0.80
## Rostos para cada lado do centro que ainda recebem quadro.
const REACH := 4
const Roster := preload("res://scripts/systems/exhibition_roster.gd")

var tint := Color("#EF1934")
var index := 0
## Travado: a escolha já foi confirmada e o direcional não gira mais.
var locked := false:
	set(v):
		locked = v
		_frame.queue_redraw()
var _list: Array = []
var _world_of := Callable()
var _pos := 0.0
var _slots: Array[Portrait] = []
var _slot_item := PackedInt32Array()
var _frame := Control.new()
var _drag := -1.0
var _drag_from := 0.0
var _moved := false
var _pressed_at := Vector2.ZERO


func _init(color: Color) -> void:
	tint = color
	flat = true
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	resized.connect(_rebuild)
	for change: Signal in [focus_entered, focus_exited, mouse_entered, mouse_exited]:
		change.connect(_frame.queue_redraw)
	pressed.connect(func():
		# O A do controle e o Enter chegam por aqui; o dedo é tratado em `_gui_input`.
		if _drag < 0.0:
			confirmed.emit())
	ready.connect(set_process.bind(false))


## `world_of(f)` devolve o mundo de onde o rosto deve ser lido.
func fill(list: Array, at: int, world_of: Callable) -> void:
	_list = list
	_world_of = world_of
	index = clampi(at, 0, maxi(0, list.size() - 1))
	_pos = index
	_slot_item.fill(-1)
	_place()
	_name()


func go(at: int, slow := false) -> void:
	var target := clampi(at, 0, _list.size() - 1)
	if target == index or _list.is_empty():
		return
	index = target
	if absf(_pos - index) > 9.0:
		_pos = index + 9.0 * signf(_pos - index)
	if not Anim.on() and not slow:
		_pos = index
	set_process(true)
	_name()
	picked.emit(index)
	_place()


func step(d: int) -> bool:
	if locked or index + d < 0 or index + d >= _list.size():
		return false
	Sfx.play("tab", -9.0)
	go(index + d)
	return true


func _name() -> void:
	accessibility_name = (_list[index] as Fighter).display_name() if index < _list.size() else ""


## Chamado pelo controle: cima e baixo giram, os lados trocam de organização.
func pad_move(side: int) -> bool:
	if locked:
		return false
	match side:
		SIDE_TOP: return step(-1)
		SIDE_BOTTOM: return step(1)
		SIDE_LEFT: stepped.emit(-1)
		SIDE_RIGHT: stepped.emit(1)
	return true


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		var side := -1
		for entry: Array in [[&"ui_up", SIDE_TOP], [&"ui_down", SIDE_BOTTOM], [&"ui_left", SIDE_LEFT], [&"ui_right", SIDE_RIGHT]]:
			if ev.is_action(entry[0]):
				side = entry[1]
		if side >= 0 and pad_move(side):
			accept_event()
		return
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				accept_event()
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_drag = ev.position.y
					_drag_from = _pos
					_moved = false
					_pressed_at = ev.position
				elif _drag >= 0.0:
					var tapped := not _moved
					var at := _pressed_at
					set_deferred(&"_drag", -1.0)
					if tapped:
						_tap(at.y)
					else:
						_settle()
				accept_event()
	elif ev is InputEventMouseMotion and _drag >= 0.0 and not locked:
		var travel: float = ev.position.y - _drag
		if absf(travel) > 12.0:
			_moved = true
		if _moved:
			_pos = clampf(_drag_from - travel / (_rest() + GAP), -0.4, _list.size() - 0.6)
			var near := clampi(roundi(_pos), 0, maxi(0, _list.size() - 1))
			if near != index and not _list.is_empty():
				index = near
				Sfx.play("tab", -12.0)
				_name()
				picked.emit(index)
			_place()
		accept_event()


func _settle() -> void:
	set_process(true)


func _tap(y: float) -> void:
	if locked:
		confirmed.emit()
		return
	for d in range(-REACH, REACH + 1):
		var item := index + d
		if item < 0 or item >= _list.size():
			continue
		var edge := _edge(float(d))
		if absf(y - size.y * 0.5 - _center(float(d))) <= edge * 0.5 + GAP * 0.5:
			if d == 0:
				confirmed.emit()
			else:
				Sfx.play("tab", -9.0)
				go(item)
			return


func _process(delta: float) -> void:
	if _drag >= 0.0 and _moved:
		return
	_pos = lerpf(_pos, index, 1.0 - exp(-delta * 17.0))
	if absf(_pos - index) < 0.004:
		_pos = index
		set_process(false)
	_place()


func _rest() -> float:
	return size.x * REST


func _edge(d: float) -> float:
	return lerpf(size.x, _rest(), minf(absf(d), 1.0))


## Distância do centro da coluna ao centro do rosto que está a `d` posições da escolha.
func _center(d: float) -> float:
	var one := (size.x + _rest()) * 0.5 + GAP
	var away := absf(d)
	return signf(d) * (one * away if away <= 1.0 else one + (away - 1.0) * (_rest() + GAP))


func _rebuild() -> void:
	if size.x < 8.0:
		return
	for s in _slots:
		s.queue_free()
	_slots.clear()
	for i in REACH * 2 + 1:
		var p := Portrait.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.setup({}, int(size.x))
		add_child(p)
		_slots.append(p)
	move_child(_frame, -1)
	_slot_item.resize(_slots.size())
	_slot_item.fill(-1)
	_place()


func _place() -> void:
	if _slots.is_empty():
		return
	var first := roundi(_pos) - REACH
	var side := size.x
	for k in _slots.size():
		var item := first + k
		var p := _slots[posmod(item, _slots.size())]
		var d := item - _pos
		var edge := _edge(d)
		var y := size.y * 0.5 + _center(d) - edge * 0.5
		var show := item >= 0 and item < _list.size() and y < size.y and y + edge > 0.0
		p.visible = show
		if not show:
			continue
		var slot := posmod(item, _slots.size())
		if _slot_item[slot] != item:
			_slot_item[slot] = item
			var f: Fighter = _list[item]
			p.setup(Portraits.spec_of(_world_of.call(f), f), int(side))
			p.size = Vector2(side, side)
		p.scale = Vector2.ONE * edge / side
		p.position = Vector2((side - edge) * 0.5, y)
		p.modulate = Color.WHITE.lerp(Color(0.52, 0.53, 0.58), minf(absf(d), 1.0))
	_frame.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0B0C10A8"))


func _draw_frame() -> void:
	if _list.is_empty():
		return
	var font := Fonts.condensed(700)
	for k in _slots.size():
		var item := roundi(_pos) - REACH + k
		if item < 0 or item >= _list.size():
			continue
		var d := item - _pos
		var edge := _edge(d)
		var box := Rect2((size.x - edge) * 0.5, size.y * 0.5 + _center(d) - edge * 0.5, edge, edge)
		if box.end.y < 0.0 or box.position.y > size.y:
			continue
		var tag := Roster.tag(_list[item])
		if tag != "":
			var px := 19
			var width := font.get_string_size(tag, 0, -1, px).x + 12.0
			var plate := Rect2(box.position + Vector2(2, box.size.y - 26), Vector2(width, 24))
			_frame.draw_rect(plate, Color("#C99B00") if tag == "C" else Color("#0B0C10D8"))
			_frame.draw_string(font, plate.position + Vector2(6, 19), tag, 0, -1, px, Color.WHITE)
	var mid := Rect2(0, (size.y - size.x) * 0.5, size.x, size.x)
	var lit := has_focus() or is_hovered()
	_frame.draw_rect(mid.grow(-2.0), Color("#FFD43B") if locked else tint, false, 4.0)
	if lit:
		_frame.draw_rect(mid.grow(-5.5), Color(1, 1, 1, 0.9), false, 1.5)
	# O elenco continua para cima e para baixo.
	var x := size.x * 0.5
	for up in [true, false]:
		if (index == 0) if up else (index >= _list.size() - 1):
			continue
		var y := 9.0 if up else size.y - 9.0
		var s := -1.0 if up else 1.0
		_frame.draw_colored_polygon(PackedVector2Array([Vector2(x - 12, y - 5 * s), Vector2(x + 12, y - 5 * s), Vector2(x, y + 7 * s)]), Color(1, 1, 1, 0.85))
