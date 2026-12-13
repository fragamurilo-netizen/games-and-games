class_name Ringside
extends RefCounted
## Geometria dos cartazes da liga. Só repinta quando a superfície muda de tamanho.


static func slash(c: Control, x: float, top: float, width: float, height: float, color: Color, slope := 0.29) -> void:
	var a := Vector2(x, top)
	var b := Vector2(x - slope * height, top + height)
	var d := Vector2(width, 0)
	c.draw_colored_polygon(PackedVector2Array([a, a + d, b + d, b]), color)


static func mesh(c: Control, alpha: float) -> void:
	var h := c.size.y
	var step := clampf(h * 0.12, 18, 52)
	for i in range(-ceili(h / step), ceili((c.size.x + h) / step)):
		var x := step * i
		for sign_x in [-1, 1]:
			c.draw_line(Vector2(x, 0), Vector2(x + h * 0.86 * float(sign_x), h), Color(Color.WHITE, alpha), 1.2, true)


## Recorte gráfico na lateral do busto. A área do nome fica livre mesmo em tela estreita.
static func backdrop(stage: Control, accent: Color, width: float) -> void:
	stage.draw.connect(func():
		var x := maxf(stage.size.x * 0.56, stage.size.x - width * 0.82)
		var h := stage.size.y
		slash(stage, x, 0, width + h, h, UIColors.INK_LINE)
		slash(stage, x + 16, 0, width * 0.46, h, accent.darkened(0.22))
		slash(stage, x + width * 0.54, 0, 5, h, accent)
		var center := stage.size - Vector2(width * 0.32, h * 0.48)
		for k in 3:
			var pts := PackedVector2Array()
			for j in 9:
				pts.append(center + Vector2.from_angle((j + 0.5) * PI / 4.0) * width * (0.42 + k * 0.04))
			stage.draw_polyline(pts, Color(Color.WHITE, 0.13), 2, true))


static func poster(c: Control, left: Color, right: Color, arena := false) -> void:
	var h := c.size.y
	var w := c.size.x
	var x := w * 0.5 + h * 0.145
	c.draw_rect(Rect2(Vector2.ZERO, c.size), UIColors.INK)
	for i in 2:
		var accent := left if i == 0 else right
		var dx := -1.0 if i == 0 else 1.0
		slash(c, x - w if i == 0 else x, 0, w, h, accent.darkened(0.72))
		slash(c, x - w * 0.42 if i == 0 else x + w * 0.11, 0, w * 0.31, h, accent.darkened(0.36))
		for j in 3:
			slash(c, x + dx * w * (0.43 + 0.018 * j), 0, w * 0.007, h, accent)
	mesh(c, 0.078)
	slash(c, x - 6, 0, 12, h, UIColors.INK)
	if not arena:
		return
	# Arquibancada em sombra, duas linhas de refletores. O plano fica atrás da guarda.
	for i in 2:
		for j in 6:
			var p := Vector2((0.012 + 0.047 * j) * w, (0.15 - 0.02 * j) * h)
			if i == 1:
				p.x = w - p.x
			for r in [0.085, 0.042, 0.022]:
				c.draw_circle(p, float(r) * w, Color(1, 0.91, 0.82, 0.06))
			c.draw_circle(p, 0.009 * w, Color(1, 0.97, 0.93), true, -1, true)
	# Painel baixo de LED e arquibancada recortada por trás da lona.
	c.draw_rect(Rect2(0, h * 0.875, w, h * 0.125), UIColors.INK)
	for j in 68:
		var x0 := float(j) * w / 67
		var y := h * (0.86 + 0.024 * sin(j * 4.31))
		c.draw_circle(Vector2(x0, y), w * 0.012, UIColors.INK)
		c.draw_circle(Vector2(x0, y + 0.03 * w), w * 0.027, UIColors.INK)
	c.draw_rect(Rect2(0, h * 0.91, w, 3), UIColors.INK_LINE)
	c.draw_rect(Rect2(0, h * 0.94, w, h * 0.06), UIColors.INK_LINE)
	for j in 36:
		c.draw_rect(Rect2(w * j / 36, h * 0.905, w / 44, 4), left if j < 18 else right)


static func corner_marks(c: Control, color: Color) -> void:
	# A marca continua visível com o botão pressionado. Em botões curtos preserva o texto.
	c.draw.connect(func():
		if c.size.x > 174:
			for i in 3:
				slash(c, c.size.x - 33 + 9 * i, 0, 4, 19, color))
