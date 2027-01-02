extends RefCounted
## Gráficos do dossiê do olheiro (4.21.0): a faixa de cada área e o caminho dos próximos anos.


## Uma área: a faixa que a equipe enxerga, o ponto mais provável e o risco do top 15.
class Band:
	extends Control
	var row: Dictionary = {}

	func _x(v: float) -> float:
		return clampf((v - 35.0) / 60.0, 0.0, 1.0) * size.x

	func _draw() -> void:
		var y := size.y * 0.5
		var ahead := float(row.mid) >= float(row.bar)
		var tint := UIColors.GREEN if ahead else (UIColors.ORANGE if float(row.bar) - float(row.mid) < 8.0 else UIColors.RED)
		draw_rect(Rect2(0, y - 3, size.x, 6), Color(UIColors.TEXT, 0.16))
		draw_rect(Rect2(_x(row.lo), y - 6, maxf(4.0, _x(row.hi) - _x(row.lo)), 12), Color(tint, 0.42))
		draw_rect(Rect2(clampf(_x(row.mid) - 3, 0, size.x - 6), y - 9, 6, 18), tint)
		draw_rect(Rect2(clampf(_x(row.bar) - 1, 0, size.x - 2), y - 12, 2, 24), UIColors.TEXT)


## O caminho do nível: hoje, a linha provável e a faixa, ano a ano.
class Path:
	extends Control
	var steps: Array = []

	func _draw() -> void:
		var font := get_theme_font(&"font", &"Caps")
		var px := 17
		var lo := 99.0
		var hi := 0.0
		for s: Dictionary in steps:
			lo = minf(lo, s.lo)
			hi = maxf(hi, s.hi)
		lo = floorf(lo / 5.0) * 5.0 - 2.0
		hi = ceilf(hi / 5.0) * 5.0 + 2.0
		var box := Rect2(8, 14, size.x - 16, size.y - 44)
		var at := func(i: int, v: float) -> Vector2: return Vector2(box.position.x + 14 + (box.size.x - 28) * i / float(steps.size() - 1), box.end.y - (v - lo) / maxf(1.0, hi - lo) * box.size.y)
		draw_rect(Rect2(box.position.x, box.end.y, box.size.x, 1), Color(UIColors.TEXT, 0.3))
		var fan := PackedVector2Array()
		for i in steps.size():
			fan.append(at.call(i, steps[i].hi))
		for i in range(steps.size() - 1, 0, -1):
			fan.append(at.call(i, steps[i].lo))
		if absf(float(steps.back().hi) - float(steps.back().lo)) > 0.3 and not Geometry2D.triangulate_polygon(fan).is_empty():
			draw_colored_polygon(fan, Color(UIColors.TEXT, 0.22))
		var line := PackedVector2Array()
		for i in steps.size():
			line.append(at.call(i, steps[i].mid))
		draw_polyline(line, UIColors.TEXT, 3.0, true)
		for i in steps.size():
			var p: Vector2 = line[i]
			draw_circle(p, 5.0, UIColors.L_RED if i == 0 else UIColors.TEXT, true, -1.0, true)
			var n := str(roundi(steps[i].mid))
			draw_string(font, p + Vector2(-font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, -10), n, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIColors.TEXT)
			var years := str(int(steps[i].age))
			draw_string(font, Vector2(p.x - font.get_string_size(years, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, size.y - 10), years, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIColors.MUTED)


static func band(row: Dictionary) -> HBoxContainer:
	var h := UIKit.hbox(12)
	var name := UIKit.colored(String(row.name), UIColors.TEXT, "Body")
	name.custom_minimum_size.x = 104
	h.add_child(name)
	var b := Band.new()
	b.row = row
	b.custom_minimum_size.y = 28
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(b)
	var n := "%d" % roundi(row.mid) if float(row.hi) - float(row.lo) < 2.0 else "%d-%d" % [roundi(row.lo), roundi(row.hi)]
	var value := UIKit.colored(n, UIColors.TEXT, "Value")
	value.custom_minimum_size.x = 70
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(value)
	return h


static func path(steps: Array) -> Control:
	var p := Path.new()
	p.steps = steps
	p.custom_minimum_size.y = 190
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
