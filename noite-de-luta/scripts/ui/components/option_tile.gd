extends Button
## Uma regra da luta: o nome pequeno em cima e a escolha embaixo. Toque ou A avança (ou abre a
## lista); no controle e no teclado, esquerda e direita trocam sem sair do lugar.

signal turned(direction: int)

var caption := ""
var value := "":
	set(v):
		value = v
		accessibility_name = caption + ": " + v
		queue_redraw()
## Falso quando a escolha abre uma lista: os lados voltam a mover o foco.
var cycles := true
var hot := false:
	set(v):
		hot = v
		queue_redraw()


func _init(title: String, text: String, action := Callable()) -> void:
	caption = title
	value = text
	cycles = not action.is_valid()
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for mode: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		change.connect(queue_redraw)
	pressed.connect(func():
		Sfx.play("tab", -6.0)
		if action.is_valid():
			action.call()
		else:
			turned.emit(1))


func pad_move(side: int) -> bool:
	if not cycles or side not in [SIDE_LEFT, SIDE_RIGHT]:
		return false
	Sfx.play("tab", -8.0)
	turned.emit(1 if side == SIDE_RIGHT else -1)
	return true


## Largura que o nome e a escolha pedem sem encolher demais, para a fileira repartir o espaço.
func need() -> float:
	return 44.0 + maxf(Fonts.ui(620, 88).get_string_size(caption, 0, -1, 17).x, Fonts.condensed(700).get_string_size(value.to_upper(), 0, -1, 20).x)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var lit := is_hovered() or has_focus()
	var lean := minf(h * 0.16, 11.0)
	var ground := Color("#2B2F38") if lit else Color("#181B21F2")
	if hot:
		ground = Color("#5A1520") if not lit else Color("#7A1A29")
	draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(w, 0), Vector2(w - lean, h), Vector2(0, h)]), ground)
	if has_focus():
		draw_polyline(PackedVector2Array([Vector2(lean, 1), Vector2(w - 1, 1), Vector2(w - lean, h - 1), Vector2(1, h - 1), Vector2(lean, 1)]), Color.WHITE, 2.0, true)
	var small := Fonts.ui(620, 88)
	var big := Fonts.condensed(700)
	var x := lean + 9.0
	var room := w - x - lean - 6.0
	var top := 18
	while top > 12 and small.get_string_size(caption, 0, -1, top).x > room:
		top -= 1
	var px := 25
	while px > 15 and big.get_string_size(value.to_upper(), 0, -1, px).x > room:
		px -= 1
	var y := h * 0.5
	draw_string(small, Vector2(x, y - 6), caption, HORIZONTAL_ALIGNMENT_LEFT, room, top, Color("#B8BDC8"))
	draw_string(big, Vector2(x, y + 21), value.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, room, px, Color.WHITE)
