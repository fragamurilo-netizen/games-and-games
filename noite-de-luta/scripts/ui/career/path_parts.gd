extends RefCounted
## As peças da trajetória: a linha de cada luta, a de cada campeonato, a de cada atributo e a curva dele com as lutas
## marcadas no dia em que aconteceram.
const MedalArt := preload("res://scripts/ui/amateur/medal_art.gd")
const WIN := Color("#3CCB7F")
const LOSS := Color("#D8413A")
const EVEN := Color("#8D9196")
const TINT := {"V": WIN, "D": LOSS}


## Base de toda linha daqui: a fita quando é a vez dela e o rodapé menor.
class Line extends TapedButton:
	var title := ""
	var under := ""
	var right := ""
	var right_tint := Color(0, 0, 0, 0)
	var pad := 0.0
	var wide := 0.24

	func setup(name_: String, below: String, end: String, high: int) -> void:
		title = name_
		under = below
		right = end
		custom_minimum_size.y = high
		accessibility_name = ", ".join([name_, below, end].filter(func(x: String) -> bool: return x != ""))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _on() -> bool:
		return _stuck() > 0.0

	func _tape() -> void:
		if _on() or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if _on() else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if _on() else 1.0)

	func _draw() -> void:
		if size.x < 60.0:
			return
		_tape()
		_mark()
		var soft := Color(1, 1, 1, 0.86 if _on() else 0.62)
		var end := clampf(size.x * wide, 90.0, 190.0) if right != "" else 0.0
		var room := size.x - pad - (end + 14.0 if end > 0.0 else 0.0)
		if under == "":
			write(title.to_upper(), Rect2(pad, 0, room, size.y), roundi(size.y * 0.46), 830.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		else:
			write(title.to_upper(), Rect2(pad, size.y * 0.09, room, size.y * 0.46), roundi(size.y * 0.39), 830.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
			write(under, Rect2(pad, size.y * 0.54, size.x - pad, size.y * 0.36), maxi(17, roundi(size.y * 0.28)), 540.0, soft, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		if end > 0.0:
			write(right, Rect2(size.x - end, size.y * (0.09 if under != "" else 0.0), end, size.y * (0.46 if under != "" else 1.0)), maxi(18, roundi(size.y * 0.30)), 680.0, Color.WHITE if _on() else (right_tint if right_tint.a > 0.0 else soft), HORIZONTAL_ALIGNMENT_RIGHT, 92.0)

	## O que vai na ponta esquerda.
	func _mark() -> void:
		pass


## Uma luta: V, D ou E na cor do resultado, quem era, como acabou.
class FightRow extends Line:
	var res := "V"

	func _init() -> void:
		super()
		pad = 54.0

	func _mark() -> void:
		var s := minf(40.0, size.y - 20.0)
		var box := Rect2(2, (size.y - s) * 0.5, s, s)
		draw_rect(box, Color("#121110") if _on() else (TINT.get(res, EVEN) as Color))
		write(res, box, roundi(s * 0.66), 860.0, Color.WHITE if _on() else Color("#0B0B0C"), HORIZONTAL_ALIGNMENT_CENTER, 90.0)


## Um campeonato de amador: a medalha, ou o lugar em que ficou.
class CupRow extends Line:
	var place := 0
	var ribbon := Color("#D20A0A")

	func _init() -> void:
		super()
		pad = 54.0

	func _mark() -> void:
		if place >= 1 and place <= 3:
			MedalArt.paint(self, Vector2(22, 4), Vector2(22, size.y * 0.60), minf(0.66, size.y / 100.0), ribbon, place)


## Um atributo: o valor de hoje, a barra e o que mudou no ano.
class SkillRow extends Line:
	var score := 0.0
	var change := 0
	var tag := ""

	func _draw() -> void:
		if size.x < 60.0:
			return
		_tape()
		var on := _on()
		var big := roundi(minf(size.y * 0.50, 26.0))
		var end := 52.0
		var bar := clampf(size.x * 0.30, 110.0, 190.0)
		var x := size.x - end - bar - 16.0
		var used := write(title, Rect2(0, 0, x - 50.0, size.y), big, 700.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		if tag != "" and used + 150.0 < x - 50.0:
			write(tag, Rect2(used + 12.0, 0, x - 62.0 - used, size.y), roundi(big * 0.78), 560.0, Color(1, 1, 1, 0.86 if on else 0.55), HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		if change != 0:
			write("%+d" % change, Rect2(x - 50.0, 0, 40.0, size.y), roundi(big * 0.86), 700.0, Color.WHITE if on else (WIN if change > 0 else LOSS), HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		var line := Rect2(x, size.y * 0.5 - 3.0, bar, 6.0)
		draw_rect(line, Color(1, 1, 1, 0.28 if on else 0.16))
		draw_rect(Rect2(line.position, Vector2(bar * clampf(score / 100.0, 0.0, 1.0), 6.0)), Color(1, 1, 1, 0.94))
		write(str(roundi(score)), Rect2(size.x - end, 0, end, size.y), big, 820.0, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 90.0)


## A curva de um atributo desde o começo, com cada luta no dia em que foi.
class Chart extends Control:
	var line: Array = [] ## [[semana, valor], ...]
	var bouts: Array = [] ## [[semana, "V" | "D" | "E", nome], ...]
	var start_text := ""
	var end_text := ""

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func put(points: Array, fights: Array, from: String, to: String) -> void:
		line = points
		bouts = fights
		start_text = from
		end_text = to
		queue_redraw()

	func _at(week: float, v: float, box: Rect2, t0: float, t1: float, v0: float, v1: float) -> Vector2:
		return Vector2(lerpf(box.position.x, box.end.x, clampf(inverse_lerp(t0, t1, week), 0.0, 1.0)), lerpf(box.end.y, box.position.y, inverse_lerp(v0, v1, v)))

	func _value(week: float) -> float:
		for i in range(1, line.size()):
			if week <= float(line[i][0]):
				var span := maxf(1.0, float(line[i][0]) - float(line[i - 1][0]))
				return lerpf(float(line[i - 1][1]), float(line[i][1]), clampf((week - float(line[i - 1][0])) / span, 0.0, 1.0))
		return float((line.back() as Array)[1])

	func _draw() -> void:
		if size.x < 120.0 or size.y < 100.0 or line.is_empty():
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#141416"))
		var px := clampi(roundi(size.y * 0.05), 17, 24)
		var box := Rect2(size.x * 0.05 + 30.0, size.y * 0.14, size.x * 0.84 - 30.0, size.y * 0.66)
		var low := 100.0
		var top := 0.0
		for p: Array in line:
			low = minf(low, float(p[1]))
			top = maxf(top, float(p[1]))
		var v0 := maxf(0.0, floorf((low - 4.0) / 5.0) * 5.0)
		var v1 := minf(100.0, ceilf((top + 4.0) / 5.0) * 5.0)
		if v1 - v0 < 15.0:
			v0 = maxf(0.0, v1 - 15.0)
		var t0 := float(line[0][0])
		var t1 := maxf(t0 + 1.0, float((line.back() as Array)[0]))
		var thin := Fonts.cut(560.0, 92.0)
		var bold := Fonts.cut(820.0, 88.0)
		var step := 5.0 if v1 - v0 <= 25.0 else 10.0
		var v := ceilf(v0 / step) * step
		while v <= v1 + 0.1:
			var y := roundf(_at(t0, v, box, t0, t1, v0, v1).y)
			draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color(1, 1, 1, 0.10), 1.0)
			draw_string(thin, Vector2(box.position.x - 50.0, y + px * 0.34), str(roundi(v)), HORIZONTAL_ALIGNMENT_RIGHT, 38, px - 2, Color(1, 1, 1, 0.5))
			v += step
		var pts := PackedVector2Array()
		for p: Array in line:
			pts.append(_at(float(p[0]), float(p[1]), box, t0, t1, v0, v1))
		if pts.size() > 1:
			draw_polyline(pts, Color("#E0D8C6"), 4.0, true)
		# Cada luta no lugar dela: a linha desce até o chão e a letra diz como foi.
		var last_x := -99.0
		for b: Array in bouts:
			if float(b[0]) < t0:
				continue
			var at := _at(float(b[0]), _value(float(b[0])), box, t0, t1, v0, v1)
			var tint: Color = (TINT.get(String(b[1]), EVEN) as Color)
			draw_line(at, Vector2(at.x, box.end.y), Color(tint, 0.34), 2.0)
			draw_circle(at, 6.0, tint, true, -1.0, true)
			if at.x - last_x > px * 1.1:
				draw_string(bold, Vector2(at.x - px, box.end.y + px * 1.15), String(b[1]), HORIZONTAL_ALIGNMENT_CENTER, px * 2, px, tint)
				last_x = at.x
		var end: Vector2 = pts[pts.size() - 1]
		draw_circle(end, 8.0, Color.WHITE, true, -1.0, true)
		draw_string(bold, end + Vector2(14, px * 0.5), str(roundi(float((line.back() as Array)[1]))), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * 1.5), Color.WHITE)
		draw_string(thin, Vector2(box.position.x, size.y - px * 0.8), start_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px - 1, Color(1, 1, 1, 0.62))
		draw_string(thin, Vector2(box.position.x, size.y - px * 0.8), end_text, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, px - 1, Color(1, 1, 1, 0.62))
