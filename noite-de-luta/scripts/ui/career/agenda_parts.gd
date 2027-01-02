extends RefCounted
## A linha de uma semana da agenda: a data em letra de cartaz, o que ele vai fazer e o que cai naquela semana.


class Week extends TapedButton:
	var day := ""
	var month := ""
	var title := ""
	var under := ""
	var loud := false ## semana de luta ou prazo de marca

	static func make(number: String, month_: String, what: String, mark: String, hot: bool, high := 62) -> Week:
		var r := Week.new()
		r.day = number
		r.month = month_
		r.title = what
		r.under = mark
		r.loud = hot
		r.custom_minimum_size.y = high
		r.accessibility_name = ", ".join([number + " " + month_, what, mark].filter(func(x: String) -> bool: return x != ""))
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var big := roundi(size.y * 0.62)
		var x := size.y * 0.98
		write(day, Rect2(0, 0, x, size.y), big, 860.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 84.0)
		write(month, Rect2(x, size.y * 0.02, size.y * 0.9, size.y), maxi(18, roundi(size.y * 0.30)), 560.0, Color(1, 1, 1, 0.9 if on else 0.62), HORIZONTAL_ALIGNMENT_LEFT, 90.0)
		x += size.y * 0.92
		var room := size.x - x
		if under == "":
			write(title, Rect2(x, 0, room, size.y), roundi(size.y * 0.38), 700.0, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
			return
		write(title, Rect2(x, size.y * 0.08, room, size.y * 0.48), roundi(size.y * 0.36), 700.0, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		write(under, Rect2(x, size.y * 0.54, room, size.y * 0.36), maxi(17, roundi(size.y * 0.27)), 600.0, Color.WHITE if on else (Color("#FF6A5E") if loud else Color(1, 1, 1, 0.62)), HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
