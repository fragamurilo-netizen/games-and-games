extends Control
## O hexágono do Fighter Stats: cada ponta é a posição do lutador na categoria (centro = pior,
## borda = melhor). O anel do meio é a média; o segundo lutador, quando há, entra por cima.

const Stats := preload("res://scripts/systems/fighter_stats.gd")
var shares: Array = [] # [[0..1 por ponta], ...], um por lutador
var tints: Array = []
var grown := 1.0:
	set(v):
		grown = v
		queue_redraw()


static func make(rows: Dictionary, ids: Array, colors: Array) -> Control:
	var wheel: Control = new()
	for id: int in ids:
		var line: Array = []
		for it: Array in Stats.WHEEL:
			line.append(float(Stats.standing(rows, id, String(it[0])).get("share", 0.0)))
		wheel.shares.append(line)
	wheel.tints = colors
	wheel.custom_minimum_size = Vector2(300, 330)
	wheel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Anim.on():
		Anim.grow(wheel, "grown", 1.0, 0.5, 0.1, 0.0)
	return wheel


func _spot(k: int, r: float) -> Vector2:
	var n := Stats.WHEEL.size()
	return size * 0.5 + Vector2.from_angle(-PI * 0.5 + TAU * k / n) * r


func _draw() -> void:
	var n := Stats.WHEEL.size()
	var font := get_theme_font(&"font", &"Caps")
	var px := get_theme_font_size(&"font_size", &"Caps")
	var reach := minf(size.y * 0.5 - px * 1.7, size.x * 0.5 - 96.0)
	for ring in 4:
		var line := PackedVector2Array()
		for k in n + 1:
			line.append(_spot(k % n, reach * (ring + 1) / 4.0))
		if ring == 3:
			draw_colored_polygon(line.slice(0, n), UIColors.SURFACE_2)
	for ring in 4:
		var line := PackedVector2Array()
		for k in n + 1:
			line.append(_spot(k % n, reach * (ring + 1) / 4.0))
		draw_polyline(line, UIColors.MUTED if ring == 1 else UIColors.LINE, 2.0 if ring == 1 else 1.0, true)
	for k in n:
		draw_line(size * 0.5, _spot(k, reach), UIColors.LINE, 1.0, true)
	for who in shares.size():
		var shape := PackedVector2Array()
		for k in n:
			shape.append(_spot(k, reach * lerpf(0.06, 1.0, float(shares[who][k])) * grown))
		var tint: Color = tints[who]
		draw_colored_polygon(shape, Color(tint, 0.24))
		for k in n:
			draw_line(shape[k], shape[(k + 1) % n], tint, 3.0, true)
			draw_circle(shape[k], 5.0, tint)
	for k in n:
		var word := I18n.t(String(Stats.WHEEL[k][1])).to_upper()
		var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := _spot(k, reach + 12.0)
		var way := (at - size * 0.5).normalized()
		at.x += -w * 0.5 + way.x * w * 0.56
		at.y += px * (0.36 + way.y * 0.5)
		at.x = clampf(at.x, 0.0, maxf(0.0, size.x - w))
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIColors.TEXT)
