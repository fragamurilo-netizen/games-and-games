extends Control
## O quadro da câmera da produção por cima do treino filmado: quatro cantos, o ponto vermelho e o relógio da fita.
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var k := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
	var edge := 26.0 * k
	var arm := 46.0 * k
	var tint := Color(1, 1, 1, 0.72)
	# No celular em pé o placar do treino fica no alto: o quadro desce para não brigar com ele.
	var top := size.y * 0.16 if size.y > size.x else edge
	var box := Rect2(edge, top, size.x - edge * 2.0, size.y * 0.66 - top if size.y > size.x else size.y - edge * 2.0)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := box.position + box.size * c
		var way := Vector2(1.0 - c.x * 2.0, 1.0 - c.y * 2.0)
		draw_line(at, at + Vector2(arm * way.x, 0), tint, 3.0 * k)
		draw_line(at, at + Vector2(0, arm * way.y), tint, 3.0 * k)
	var font := Fonts.cut(760.0, 96.0)
	var px := roundi(22 * k)
	var at2 := box.position + Vector2(18, 20) * k
	if fmod(_t, 1.0) < 0.6:
		draw_circle(at2 + Vector2(7, 7) * k, 7.0 * k, Color("#E3190F"))
	var n := int(_t)
	draw_string_outline(font, at2 + Vector2(22, 15) * k, "REC  %02d:%02d" % [n / 60, n % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(5 * k), Color(0, 0, 0, 0.6))
	draw_string(font, at2 + Vector2(22, 15) * k, "REC  %02d:%02d" % [n / 60, n % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
