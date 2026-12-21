extends RefCounted
## Desenhos da lanchonete. A unidade de desenho é um azulejo de 120 x 116.
const UI := preload("res://scripts/ui/office_theme.gd")
const DARK := Color("152e32")
const CREAM := Color("fff2ce")
const AMBER := Color("ef923e")
const TEAL := Color("64c6c0")
const RUST := Color("c44c32")


static func _shape(canvas: Control, points: Array, fill: Color, outline := true) -> void:
	var polygon := PackedVector2Array()
	for i in range(0, points.size(), 2):
		polygon.append(Vector2(points[i], points[i + 1]))
	canvas.draw_colored_polygon(polygon, fill)
	if outline:
		polygon.append(polygon[0])
		canvas.draw_polyline(polygon, DARK, 3.0, true)


static func _steam(canvas: Control, p: Vector2, ink: Color) -> void:
	var curve := Curve2D.new()
	curve.add_point(p, Vector2.ZERO, Vector2(-15, -14))
	curve.add_point(p + Vector2(0, -26), Vector2(12, 15))
	canvas.draw_polyline(curve.get_baked_points(), ink, 3.0, true)


static func draw(c: Control, kind: String, base: Vector2, selected: bool) -> void:
	var contrast := DARK if selected else UI.MINT
	c.draw_set_transform(base, 0)
	c.draw_set_transform(base, 0, Vector2(1, 0.18))
	c.draw_circle(Vector2(60, 538), 48, Color("001b237a"), true, -1, true)
	c.draw_set_transform(base, 0)
	match kind:
		"coffee":
			c.draw_arc(Vector2(87, 60), 16, -1.7, 1.7, 25, CREAM, 9, true)
			_shape(c, [18, 42, 91, 42, 87, 77, 76, 88, 34, 88, 23, 77], CREAM)
			_shape(c, [24, 46, 33, 77, 42, 85, 34, 85, 25, 76], TEAL, false)
			_shape(c, [16, 90, 99, 90, 91, 98, 26, 98], TEAL)
			c.draw_line(Vector2(25, 43), Vector2(84, 43), Color("68391f"), 5)
			for i in 3:
				_steam(c, Vector2(36 + i * 19, 34 - i % 2 * 6), contrast)
			c.draw_circle(Vector2(58, 65), 10, RUST, true, -1, true)
			c.draw_line(Vector2(52, 67), Vector2(64, 63), CREAM, 3, true)
		"beer":
			c.draw_arc(Vector2(79, 60), 23, -1.5, 1.5, 25, CREAM, 9, true)
			_shape(c, [22, 22, 83, 22, 83, 97, 22, 97], CREAM)
			_shape(c, [27, 28, 78, 28, 78, 89, 27, 89], AMBER, false)
			for x in [34, 51, 68]:
				c.draw_line(Vector2(x, 38), Vector2(x, 83), UI.GOLD, 8)
			for point: Vector2 in [Vector2(36, 55), Vector2(42, 66), Vector2(65, 75), Vector2(54, 49)]:
				c.draw_circle(point, 2.5, CREAM, true, -1, true)
			for point: Vector2 in [Vector2(30, 25), Vector2(46, 17), Vector2(61, 21), Vector2(74, 25)]:
				c.draw_circle(point, 14, CREAM, true, -1, true)
			c.draw_line(Vector2(36, 25), Vector2(36, 48), CREAM, 7)
		"smoke":
			_shape(c, [14, 79, 106, 79, 100, 94, 22, 94], TEAL)
			_shape(c, [18, 68, 32, 67, 40, 74, 73, 74, 80, 67, 104, 69, 106, 79, 14, 79], CREAM)
			_shape(c, [21, 57, 93, 31, 98, 43, 26, 69], CREAM)
			_shape(c, [72, 40, 92, 33, 96, 42, 76, 49], AMBER, false)
			c.draw_line(Vector2(23, 56), Vector2(28, 68), UI.VERMILION, 7, true)
			_steam(c, Vector2(24, 48), contrast)
			_steam(c, Vector2(35, 38), contrast)
		"snack":
			_shape(c, [13, 66, 108, 66, 100, 91, 94, 95, 28, 95, 20, 91], AMBER)
			_shape(c, [14, 62, 106, 58, 108, 73, 14, 76], Color("883e2e"))
			_shape(c, [13, 48, 110, 52, 104, 64, 78, 64, 59, 76, 42, 64, 20, 65], UI.GOLD)
			_shape(c, [14, 45, 104, 43, 111, 53, 93, 59, 78, 54, 54, 60, 38, 54, 16, 59, 9, 53], Color("79b557"))
			_shape(c, [13, 45, 19, 29, 35, 18, 55, 14, 75, 15, 93, 22, 103, 32, 107, 45], Color("f4b259"))
			for point: Vector2 in [Vector2(59, 31), Vector2(40, 26), Vector2(76, 25), Vector2(32, 36), Vector2(88, 36)]:
				c.draw_line(point - Vector2(3, -1), point + Vector2(3, -1), CREAM, 3, true)
		"water":
			_shape(c, [27, 22, 93, 22, 82, 98, 38, 98], CREAM)
			_shape(c, [35, 43, 52, 42, 70, 49, 86, 44, 78, 91, 42, 91], Color("36b9cb"), false)
			_shape(c, [40, 53, 60, 49, 63, 66, 43, 71], Color("99f2e1"), false)
			_shape(c, [65, 35, 82, 40, 78, 57, 62, 52], Color("99f2e1"), false)
			c.draw_line(Vector2(36, 29), Vector2(44, 83), Color("ffffffb0"), 4, true)
			c.draw_circle(Vector2(88, 30), 18, Color("e7ee79"), true, -1, true)
			c.draw_arc(Vector2(88, 30), 17, 0, TAU, 32, Color("71ad45"), 4, true)
			for i in 6:
				c.draw_line(Vector2(88, 30), Vector2(88, 30) + Vector2(0, 15).rotated(i * TAU / 6.0), CREAM, 2, true)
	c.draw_set_transform(Vector2.ZERO)
