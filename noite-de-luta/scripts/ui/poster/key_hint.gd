class_name KeyHint
extends TapedButton
## Uma ação pequena escrita por extenso ("Procurar", "Sortear"). Com teclado ou controle, a tecla vem desenhada antes do
## nome e a linha inteira serve de legenda; no toque fica só a palavra, com altura de dedo.

const PAD_PX := 27.0

var words := ""
## Nomes das teclas do teclado e peças do controle (PadIcons).
var keys: Array = []
var pad: Array = []
var px := 22


static func make(name_: String, go: Callable, keyboard: Array = [], pieces: Array = []) -> KeyHint:
	var h := KeyHint.new()
	h.words = name_
	h.keys = keyboard
	h.pad = pieces
	h.px = 19 if AppSettings.only_3d() else 22
	h.accessibility_name = name_
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Quem tem tecla própria não entra na fila do foco: o direcional fica para o que se escolhe.
	if not pieces.is_empty():
		h.focus_mode = Control.FOCUS_NONE
	if go.is_valid():
		h.pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h._fit()
	return h


func _enter_tree() -> void:
	if not Input.joy_connection_changed.is_connected(_changed):
		Input.joy_connection_changed.connect(_changed)
	_fit()


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_changed):
		Input.joy_connection_changed.disconnect(_changed)


func _changed(_id: int, _on: bool) -> void:
	_fit()


static func with_pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


func _caps() -> Array:
	if with_pad() and not pad.is_empty():
		return pad
	return keys if AppSettings.only_3d() and not with_pad() else []


func _cap_width(cap: String) -> float:
	if with_pad():
		return PadIcons.width(cap, PAD_PX)
	return maxf(PAD_PX, Fonts.cut(700.0, 86.0).get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14.0)


func _fit() -> void:
	var w := Fonts.cut(640.0, 92.0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 20.0
	var caps := _caps()
	for cap: String in caps:
		w += _cap_width(cap) + 5.0
	custom_minimum_size = Vector2(ceilf(w), 38 if AppSettings.only_3d() else 54)
	queue_redraw()


func _draw() -> void:
	var on := _stuck() > 0.0
	if on or is_hovered():
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -3, 0, -3), UIColors.L_RED if on else HOVER, 5.0, 0.0, 0.0, true, Vector2.ZERO, _grow if on else 1.0)
	var mid := size.y * 0.5
	var x := 10.0
	var font := Fonts.cut(700.0, 86.0)
	for cap: String in _caps():
		var w := _cap_width(cap)
		if with_pad():
			PadIcons.paint(self, cap, Vector2(x + w * 0.5, mid), PAD_PX)
		else:
			var box := Rect2(x, mid - PAD_PX * 0.5, w, PAD_PX)
			draw_rect(box, Color("#232325"))
			draw_rect(Rect2(box.position + Vector2(0, box.size.y - 3), Vector2(w, 3)), Color("#4A4A4E"))
			var tw := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, Vector2(x + (w - tw) * 0.5, mid + 5.0), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIColors.TEXT)
		x += w + 5.0
	write(words, Rect2(x, 0, size.x - x - 8.0, size.y), px, 640.0, Color.WHITE if on else (UIColors.TEXT if _caps().is_empty() else UIColors.MUTED), HORIZONTAL_ALIGNMENT_LEFT, 92.0)
