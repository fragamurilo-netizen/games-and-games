extends RefCounted
## As peças da página dos patrocínios: a linha de um lugar do corpo, a proposta com o logotipo e a forma de pagar.


## Uma marca: o logotipo como ele sai no pano, o que ela quer e quanto paga. Serve ao lugar vendido e à proposta.
class Mark extends TapedButton:
	var art: Texture2D
	var title := ""
	var under := ""
	var price := ""
	var warn := false ## falta pouco para o combinado vencer
	var dim := false

	static func make(logo: Texture2D, name_: String, below: String, value: String, high := 68) -> Mark:
		var r := Mark.new()
		r.art = logo
		r.title = name_
		r.under = below
		r.price = value
		r.custom_minimum_size.y = high
		r.accessibility_name = ", ".join([name_, below, value].filter(func(x: String) -> bool: return x != ""))
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var tone := Color(1, 1, 1, 0.55 if dim and not on else 1.0)
		var soft := Color(1, 1, 1, 0.88 if on else (0.44 if dim else 0.64))
		var right := clampf(size.x * 0.27, 112.0, 176.0) if price != "" else 0.0
		var room := size.x - right - 14.0
		var top := Rect2(0, size.y * 0.12, room, size.y * 0.42)
		var x := 0.0
		if art != null:
			draw_texture_rect(art, Rect2(0, top.position.y, top.size.y, top.size.y), false, tone)
			x = top.size.y + 10.0
		write(title.to_upper(), Rect2(x, size.y * 0.10, room - x, size.y * 0.46), roundi(size.y * 0.38), 830.0, tone, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		write(under, Rect2(0, size.y * 0.56, size.x, size.y * 0.36), maxi(17, roundi(size.y * 0.27)), 540.0, UIColors.ink(UIColors.RED) if warn and not on else soft, HORIZONTAL_ALIGNMENT_LEFT, 90.0)
		if right > 0.0:
			write(price, Rect2(size.x - right, size.y * 0.10, right, size.y * 0.46), maxi(19, roundi(size.y * 0.32)), 720.0, tone, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)


## Um lugar do corpo dentro da proposta: nome, quem está lá e quanto esta marca paga por ele.
class Spot extends TapedButton:
	var title := ""
	var who := ""
	var price := ""
	var best := false

	static func make(name_: String, now: String, value: String, top: bool, high := 46) -> Spot:
		var r := Spot.new()
		r.title = name_
		r.who = now
		r.price = value
		r.best = top
		r.custom_minimum_size.y = high
		r.accessibility_name = ", ".join([name_, now, value].filter(func(x: String) -> bool: return x != ""))
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var px := maxi(19, roundi(size.y * 0.44))
		var far := write(price, Rect2(size.x * 0.6, 0, size.x * 0.4, size.y), px, 760.0, Color.WHITE if on else (UIColors.ink(UIColors.GREEN) if best else Color.WHITE), HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		var w := write(title, Rect2(0, 0, size.x - far - 16.0, size.y), px, 640.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		var left := size.x - far - w - 34.0
		if who != "" and left > 60.0:
			write(who, Rect2(w + 16.0, 1, left, size.y), maxi(17, roundi(size.y * 0.37)), 520.0, Color(1, 1, 1, 0.88 if on else 0.60), HORIZONTAL_ALIGNMENT_LEFT, 90.0)


## Como a marca paga: três tiras lado a lado, o nome em cima e o valor embaixo.
class Way extends TapedButton:
	var title := ""
	var value := ""

	static func make(name_: String, money: String, high := 66) -> Way:
		var r := Way.new()
		r.title = name_
		r.value = money
		r.custom_minimum_size = Vector2(96, high)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.accessibility_name = name_ + ", " + money
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(4, 4), _grow if on else 1.0)
		else:
			draw_rect(Rect2(0, size.y - 3.0, size.x, 3.0), Color(1, 1, 1, 0.20))
		write(title, Rect2(8, size.y * 0.08, size.x - 16, size.y * 0.42), maxi(17, roundi(size.y * 0.27)), 560.0, Color(1, 1, 1, 0.9 if on else 0.66), HORIZONTAL_ALIGNMENT_CENTER, 88.0)
		write(value, Rect2(8, size.y * 0.46, size.x - 16, size.y * 0.46), maxi(19, roundi(size.y * 0.33)), 800.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 88.0)
