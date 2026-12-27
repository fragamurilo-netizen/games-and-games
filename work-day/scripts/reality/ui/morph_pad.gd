extends Control


const K = preload("res://scripts/reality/ui/kit.gd")
signal edited(point: Vector2)
var cursor := Vector2.ZERO
var origin := Vector2.ZERO
var dragging := false
var labels: Array


func _init(axes: Array, value: Vector2, initial: Vector2) -> void:
	labels = axes
	cursor = value
	origin = initial
	custom_minimum_size.y = 262.0
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_CROSS
	tooltip_text = "Arraste ou use as setas. Shift para ajuste fino. Clique duplo para centralizar."
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _point(v: Vector2) -> Vector2:
	return size * 0.5 + (size * 0.5 - Vector2(46, 42)) * Vector2(v.x, -v.y)


func _draw() -> void:
	draw_style_box(K.box(K.DEEP, 10, 2, K.CYAN if has_focus() else K.LINE, 0), Rect2(Vector2.ZERO, size))
	for i in range(-4, 5):
		var a := i / 4.0
		var color := Color(K.SOFT, 0.38 if i == 0 else 0.13)
		draw_line(_point(Vector2(a, -1)), _point(Vector2(a, 1)), color, 1.0)
		draw_line(_point(Vector2(-1, a)), _point(Vector2(1, a)), color, 1.0)
		for j in range(-4, 5):
			draw_circle(_point(Vector2(a, j / 4.0)), 1.65, Color(K.SOFT, 0.42))
	var p := _point(cursor)
	draw_line(_point(origin), p, K.PINK, 2.5, true)
	draw_circle(_point(origin), 6.0, K.PINK, false, 2.0, true)
	draw_circle(p, 16.0, Color(K.CYAN, 0.2), true, -1, true)
	draw_circle(p, 8.0, K.CYAN, true, -1, true)
	draw_circle(p, 3.0, K.DEEP, true, -1, true)
	draw_string(K.HEAD, Vector2(16, 27), labels[1].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, K.SOFT)
	draw_string(K.HEAD, Vector2(16, size.y - 13), labels[0].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, K.SOFT)
	draw_string(K.MONO, Vector2(size.x - 200, size.y - 13), "%+d  /  %+d" % [roundi(cursor.x * 100), roundi(cursor.y * 100)], HORIZONTAL_ALIGNMENT_RIGHT, 185, 18, K.CYAN)


func move(point: Vector2) -> void:
	cursor = point.clamp(Vector2.ONE * -1.0, Vector2.ONE).snapped(Vector2.ONE * 0.01)
	edited.emit(cursor)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		if not dragging: return
		grab_focus()
		if e.double_click:
			move(Vector2.ZERO)
			accept_event()
			return
	elif e is InputEventKey and e.pressed:
		var d := Vector2.ZERO
		match e.keycode:
			KEY_UP: d.y = 1.0
			KEY_DOWN: d.y = -1.0
			KEY_LEFT: d.x = -1.0
			KEY_RIGHT: d.x = 1.0
			_: return
		move(cursor + d * (0.01 if e.shift_pressed else 0.05))
		accept_event()
		return
	elif not (dragging and e is InputEventMouseMotion): return
	move((e.position - size * 0.5) / (size * 0.5 - Vector2(46, 42)) * Vector2(1, -1))
	accept_event()
