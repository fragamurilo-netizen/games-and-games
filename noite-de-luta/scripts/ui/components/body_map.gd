class_name BodyMap
extends Control
## Silhueta comum à distribuição de acertos e à avaliação de lesões.
const NEUTRAL := Color("#56616D")
var _font := BrandLogo.font(800, 72)


func _shape(face: Color, trunk: Color, leg: Color) -> void:
	var line := Color(UIColors.INK, 0.58)
	for side in [-1, 1]:
		var s := float(side)
		_part([0,0, 10,2, 15,9, 15,17, 17,18, 16,25, 13,26, 11,34, 5,39, 0,39], s, face)
		_part([0,41, 8,39, 8,44, 28,51, 39,54, 46,63, 48,78, 52,90, 52,102, 57,110, 61,135, 65,146, 65,158, 59,162, 53,159, 50,144, 41,121, 40,108, 33,92, 27,107, 26,121, 31,138, 0,138], s, trunk)
		_part([0,140, 31,140, 33,159, 32,176, 29,199, 30,211, 33,229, 31,247, 28,269, 29,282, 37,293, 37,300, 20,300, 15,295, 16,275, 11,248, 11,227, 13,215, 8,201, 3,169, 0,164], s, leg)
		_part([1,52, 27,56, 36,65, 31,84, 12,87, 1,82], s, trunk.lightened(0.14))
		_part([3,164, 22,149, 29,158, 24,196, 16,201], s, leg.lightened(0.13))
		_part([20,220, 27,221, 29,237, 23,272], s, leg.lightened(0.17))
		_part([15,90, 32,84, 24,109, 21,125, 15,130], s, trunk.darkened(0.26))
		_part([34,60, 43,64, 46,76, 39,78, 34,71], s, trunk.lightened(0.12))
		_part([14,207, 21,202, 28,205, 25,214, 17,215], s, leg.darkened(0.28))
		for j in 4:
			var y := 89 + j * 11
			_part([1,y, 12,y, 12,y + 6, 1,y + 9], s, trunk.lightened(0.10))
		draw_line(Vector2(0, 16), Vector2(s * 11, 15), line, 2, true)
		draw_line(Vector2(0, 28), Vector2(s * 6, 28), line, 1, true)
		draw_line(Vector2(0, 68), Vector2(s * 16, 50), line, 1, true)
		draw_line(Vector2(0, 84), Vector2(s * 30, 87), line, 1.5, true)


func _part(coords: Array, side: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		pts.append(Vector2(coords[i] * side, coords[i + 1]))
	draw_colored_polygon(pts, col)
