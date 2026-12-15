class_name SlantButton
extends Button
## Linha do menu de criar e editar lutador, no jeito dos jogos de luta de console: faixa
## inclinada escura, o nome da seção em caixa alta condensada à esquerda e o valor de agora à
## direita, em cinza. Fica vermelha quando está em foco, sob o dedo ou marcada como destaque
## (Concluir). O texto é desenhado à mão para a faixa poder ser inclinada; `text` guarda o
## título para leitores de tela e testes.

const H := 58.0
const DARK := Color("#1C1C1F")
const EDGE := Color("#2E2E33")

var title := ""
var value := ""
var hot := false
var _f_title: Font
var _f_value: Font


func _init(p_title: String, p_value: String, cb: Callable, p_hot: bool = false) -> void:
	title = I18n.t(p_title)
	value = p_value
	hot = p_hot
	text = title
	add_theme_color_override(&"font_color", Color(0, 0, 0, 0))
	add_theme_color_override(&"font_hover_color", Color(0, 0, 0, 0))
	add_theme_color_override(&"font_pressed_color", Color(0, 0, 0, 0))
	add_theme_color_override(&"font_focus_color", Color(0, 0, 0, 0))
	add_theme_color_override(&"font_hover_pressed_color", Color(0, 0, 0, 0))
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size = Vector2(0, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_f_title = BrandLogo.font(860, 72)
	_f_value = BrandLogo.font(560, 100)
	if cb.is_valid():
		pressed.connect(cb)
	for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		sig.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var sk := h * 0.3
	var on := hot or is_hovered() or has_focus() or is_pressed()
	var bg := OrgMarks.UFC_RED if on else DARK
	if is_pressed():
		bg = bg.darkened(0.15)
	draw_colored_polygon(PackedVector2Array([Vector2(sk, 0), Vector2(w, 0), Vector2(w - sk, h), Vector2(0, h)]), bg)
	if not on:
		# O filete vermelho na ponta, como a marca de seção.
		draw_colored_polygon(PackedVector2Array([Vector2(sk, 0), Vector2(sk + 6, 0), Vector2(6, h), Vector2(0, h)]), OrgMarks.UFC_RED)
		draw_line(Vector2(sk, 0), Vector2(w, 0), EDGE, 1.0)
	var px := 25
	var room := w * (0.62 if value != "" else 0.9) - sk
	while px > 16 and _f_title.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var base := h * 0.5 + px * 0.35
	draw_string(_f_title, Vector2(sk + 12, base), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, room, px, Color.WHITE)
	if value != "":
		var vpx := 18
		var vroom := w * 0.38 - sk * 0.5
		var right := w - sk - 14
		draw_string(_f_value, Vector2(right - vroom, h * 0.5 + vpx * 0.35), value, HORIZONTAL_ALIGNMENT_RIGHT, vroom, vpx,
			Color(1, 1, 1, 0.95 if on else 0.68))
