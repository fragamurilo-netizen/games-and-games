class_name ChoiceCard
extends Button
## Cartão grande de escolha (ícone, título e explicação), usado em "onde começar" e na tela de
## volta depois de apagar. Funciona com mouse, teclado e controle; "picked" marca o escolhido.

const UI := preload("res://scripts/ui/aurora.gd")

var icon_kind := "info"
var title := ""
var detail := ""
var picked := false:
	set(v):
		picked = v
		queue_redraw()


func _init(kind: String, t: String, d: String, w := 300.0, h := 250.0) -> void:
	icon_kind = kind
	title = t
	detail = d
	custom_minimum_size = Vector2(w, h)
	theme = UI.theme()
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = t
	flat = true
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var hot := has_focus() or is_hovered()
	var edge := UI.TEAL if picked else (UI.TXT if hot else UI.EDGE)
	var bg := UI.tile(Color("17394a") if picked else (Color("1c3448") if hot else UI.TILE), edge)
	bg.set_border_width_all(3 if (picked or hot) else 1)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var top := 26.0
	var c := Vector2(size.x * 0.5, top + 38.0)
	draw_circle(c, 38.0, Color(UI.TEAL if picked else UI.EDGE, 0.28))
	HudIcons.draw(self, icon_kind, c, 40.0, UI.TEAL if picked else UI.TXT)
	var y := top + 96.0
	var fh := UI.HEAD
	draw_string(fh, Vector2(16, y + 26), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 32, 30, UI.TXT)
	var lines := _wrap(detail, size.x - 40, 19)
	for i in lines.size():
		draw_string(UI.BODY, Vector2(20, y + 58 + i * 24), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x - 40, 19, UI.DIM)


func _wrap(text: String, width: float, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var test := word if line.is_empty() else line + " " + word
		if UI.BODY.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and not line.is_empty():
			out.append(line)
			line = word
		else:
			line = test
	if not line.is_empty():
		out.append(line)
	return out
