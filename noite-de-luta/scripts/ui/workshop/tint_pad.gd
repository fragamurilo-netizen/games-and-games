class_name TintPad
extends VBoxContainer
## Cor livre: o quadro de saturação e brilho, a régua do matiz, as cores prontas e o código #rrggbb.

signal picked(hex: String)

const SPIN := preload("res://scripts/ui/workshop/matiz.gdshader")
const READY := ["#f5f3ee", "#c8ccd2", "#8a8f98", "#4b5058", "#1d1f24", "#08080a", "#e81e28", "#8e1220", "#f0641e", "#f5a623",
	"#f2d32c", "#b8d433", "#2f9e44", "#0f5132", "#17a398", "#35b6e6", "#1f6fd1", "#12306b", "#5b3cc4", "#9b59d0", "#e0489b", "#7a4a2b", "#c9a468", "#d9c7a3"]

var hue := 0.0
var sat := 0.0
var val := 0.0
var _square: Spot
var _bar: Spot
var _code: LineEdit
var _tiles: Array[Button] = []


## `width` é a coluna onde ele entra: dela sai quantas amostras cabem por linha.
static func make(hex: String, more: Array, width: float, act: Callable) -> TintPad:
	var p := TintPad.new()
	p.add_theme_constant_override(&"separation", 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p._square = Spot.new()
	p._square.custom_minimum_size.y = 210
	p._square.moved.connect(func(at: Vector2) -> void:
		p.sat = at.x
		p.val = 1.0 - at.y
		p._say())
	p.add_child(p._square)
	p._bar = Spot.new()
	p._bar.line = true
	p._bar.custom_minimum_size.y = 46
	p._bar.moved.connect(func(at: Vector2) -> void:
		p.hue = minf(at.x, 0.9999)
		p._say())
	p.add_child(p._bar)
	var grid := GridContainer.new()
	grid.columns = clampi(floori((width + 4.0) / 48.0), 6, 16)
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 4)
	var seen := []
	for c: String in more + READY:
		if c not in seen and seen.size() < 32:
			seen.append(c)
			grid.add_child(p._tile(c))
	p.add_child(grid)
	p._code = LineEdit.new()
	p._code.max_length = 7
	p._code.custom_minimum_size.y = 56
	p._code.placeholder_text = "#rrggbb"
	p._code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	p._code.text_changed.connect(func(words: String) -> void:
		if words.trim_prefix("#").length() == 6 and DesignSpec.hex(words) != null:
			p.show_color(DesignSpec.hex(words), false)
			p.picked.emit(DesignSpec.hex(words)))
	p.add_child(p._code)
	p.show_color(hex)
	p.picked.connect(act)
	return p


func _tile(hex: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = hex
	b.focus_mode = Control.FOCUS_ALL
	var box := StyleBoxFlat.new()
	box.bg_color = Color(hex)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(func() -> void:
		Sfx.click()
		show_color(hex)
		picked.emit(hex))
	return b


func show_color(hex: String, write := true) -> void:
	var c := Color(hex)
	# No cinza e no preto o matiz não existe: o de antes continua na régua.
	if c.s > 0.004 and c.v > 0.004:
		hue = c.h
	if c.v > 0.004:
		sat = c.s
	val = c.v
	_sync(write)


func _say() -> void:
	_sync(true)
	picked.emit("#" + Color.from_hsv(hue, sat, val).to_html(false))


func _sync(write: bool) -> void:
	_square.place(Vector2(sat, 1.0 - val), hue)
	_bar.place(Vector2(hue, 0.5), hue)
	if write:
		_code.text = "#" + Color.from_hsv(hue, sat, val).to_html(false)


## Um campo que devolve onde foi tocado, de 0 a 1. Serve ao dedo, ao mouse, ao teclado e ao controle.
class Spot extends Control:
	signal moved(at: Vector2)
	var line := false
	var _at := Vector2.ZERO
	var _held := false

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		var back := ColorRect.new()
		back.show_behind_parent = true
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = SPIN
		back.material = mat
		add_child(back)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func place(at: Vector2, hue_: float) -> void:
		_at = at
		var mat := (get_child(0) as ColorRect).material as ShaderMaterial
		mat.set_shader_parameter(&"hue", hue_)
		mat.set_shader_parameter(&"bar", 1.0 if line else 0.0)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_held = event.pressed
			if _held:
				grab_focus()
				_touch(event.position)
			accept_event()
		elif event is InputEventMouseMotion and _held:
			_touch(event.position)
			accept_event()
		elif event is InputEventKey and event.pressed:
			for it: Array in [[&"ui_left", SIDE_LEFT], [&"ui_right", SIDE_RIGHT], [&"ui_up", SIDE_TOP], [&"ui_down", SIDE_BOTTOM]]:
				if event.is_action(it[0]) and pad_move(it[1]):
					accept_event()

	func _touch(p: Vector2) -> void:
		moved.emit((p / size).clamp(Vector2.ZERO, Vector2.ONE))

	## O direcional anda com a mira; no fim do quadro, o foco segue para o vizinho.
	func pad_move(side: int) -> bool:
		var step: Vector2 = {SIDE_LEFT: Vector2(-0.03, 0), SIDE_RIGHT: Vector2(0.03, 0), SIDE_TOP: Vector2(0, -0.04), SIDE_BOTTOM: Vector2(0, 0.04)}[side]
		if line and step.y != 0.0:
			return false
		var to := (_at + step).clamp(Vector2.ZERO, Vector2.ONE)
		if to.is_equal_approx(_at):
			return false
		moved.emit(to)
		return true

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size).grow(2.0), UIColors.TEXT, false, 3.0)
		var p := _at * size
		if line:
			var x := clampf(p.x, 4.0, size.x - 4.0)
			draw_rect(Rect2(x - 5.0, -3.0, 10.0, size.y + 6.0), Color.BLACK)
			draw_rect(Rect2(x - 3.0, -1.0, 6.0, size.y + 2.0), Color.WHITE)
		else:
			p = p.clamp(Vector2(9, 9), size - Vector2(9, 9))
			draw_arc(p, 10.0, 0.0, TAU, 32, Color.BLACK, 5.0, true)
			draw_arc(p, 10.0, 0.0, TAU, 32, Color.WHITE, 2.5, true)
