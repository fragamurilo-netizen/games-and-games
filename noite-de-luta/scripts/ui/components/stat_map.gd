extends Control
## Mapa de pontos (4.21.0): cada lutador é um ponto entre duas medidas. As linhas marcam a média e
## dividem o mapa em quatro cantos com nome. Tocar escolhe o ponto mais perto.

signal picked(id: int)
var points: Array = [] # [{id, x, y, tint, name, strong}]
var axis := ["", ""]
var corners := ["", "", "", ""] # em cima esq., em cima dir., embaixo esq., embaixo dir.
var chosen := -1
var flip_y := false
var dark := false
var _low := Vector2.ZERO
var _high := Vector2.ONE
var _mean := Vector2(0.5, 0.5)


func setup(list: Array, axes: Array, names: Array, less_is_better_y := false) -> void:
	points = list
	axis = axes
	corners = names
	flip_y = less_is_better_y
	if list.is_empty():
		return
	_low = Vector2(INF, INF)
	_high = Vector2(-INF, -INF)
	_mean = Vector2.ZERO
	for p: Dictionary in list:
		var v := Vector2(p.x, p.y)
		_low = _low.min(v)
		_high = _high.max(v)
		_mean += v / list.size()
	var pad := ((_high - _low) * 0.07).max(Vector2(0.001, 0.001))
	_low -= pad
	_high += pad
	custom_minimum_size.y = 330
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	queue_redraw()


func _field() -> Rect2:
	return Rect2(8, 8, size.x - 16, size.y - 40)


func spot(v: Vector2) -> Vector2:
	var f := _field()
	var t := (v - _low) / (_high - _low)
	return f.position + Vector2(t.x, t.y if flip_y else 1.0 - t.y) * f.size


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		var best := -1
		var near := 44.0
		for p: Dictionary in points:
			var d := spot(Vector2(p.x, p.y)).distance_to(e.position)
			if d < near:
				near = d
				best = int(p.id)
		if best >= 0:
			chosen = best
			queue_redraw()
			picked.emit(best)


func _draw() -> void:
	var f := _field()
	var ground := Color("#1B1D22") if dark else UIColors.SURFACE_2
	var line := Color("#3A3E46") if dark else UIColors.LINE
	var muted := UIColors.D_MUTED if dark else UIColors.MUTED
	var ink := UIColors.D_TEXT if dark else UIColors.TEXT
	draw_rect(f, ground)
	var m := spot(_mean)
	draw_line(Vector2(m.x, f.position.y), Vector2(m.x, f.end.y), line, 2.0)
	draw_line(Vector2(f.position.x, m.y), Vector2(f.end.x, m.y), line, 2.0)
	var font := get_theme_font(&"font", &"Caps")
	var px := maxi(13, get_theme_font_size(&"font_size", &"Caps") - 4)
	for i in 4:
		var word := I18n.t(String(corners[i])).to_upper()
		var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, Vector2(f.position.x + 8 if i % 2 == 0 else f.end.x - wide - 8, f.position.y + px + 5 if i < 2 else f.end.y - 8), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, muted)
	for step in 2:
		for p: Dictionary in points:
			if bool(p.get("strong", false)) == (step == 1):
				var at := spot(Vector2(p.x, p.y))
				draw_circle(at, 7.5 if step == 1 else 5.0, ground, true, -1.0, true)
				draw_circle(at, 6.0 if step == 1 else 4.0, p.tint, true, -1.0, true)
	for p: Dictionary in points:
		if int(p.id) == chosen:
			var at := spot(Vector2(p.x, p.y))
			draw_arc(at, 12.0, 0, TAU, 28, ink, 2.5, true)
			var wide := font.get_string_size(String(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, px + 2).x
			var x := clampf(at.x - wide * 0.5, f.position.x + 4, f.end.x - wide - 4)
			var y := at.y - 18.0 if at.y - 18.0 - px > f.position.y else at.y + 30.0
			draw_rect(Rect2(x - 5, y - px - 2, wide + 10, px + 8), ground)
			draw_string(font, Vector2(x, y), String(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, px + 2, ink)
	var across := I18n.t(String(axis[0])) + "  →"
	draw_string(font, Vector2(f.end.x - font.get_string_size(across, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, size.y - 8), across, HORIZONTAL_ALIGNMENT_LEFT, -1, px, muted)
	draw_string(font, Vector2(f.position.x, size.y - 8), "↑  " + I18n.t(String(axis[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, px, muted)
