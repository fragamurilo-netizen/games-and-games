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


## Fundo do busto: a cor da casa esmaecendo da direita para o preto, atrás do retrato. Sem
## cortes nem anéis (desde a 3.13): o retrato é o desenho.
static func backdrop(stage: Control, accent: Color, width: float) -> void:
	stage.draw.connect(func():
		var w := stage.size.x
		var h := stage.size.y
		var x := maxf(w * 0.3, w - width * 1.5)
		var on := Color(accent.darkened(0.4), 0.5)
		var off := Color(on, 0.0)
		stage.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(w, 0), Vector2(w, h), Vector2(x, h)]),
			PackedColorArray([off, on, on, off])))


## Fundo do frente a frente: o campo de cada corner esmaecendo até o preto no meio, como nos
## cartazes dos sites de luta. Sem cortes, listras nem trama (desde a 3.13).
static func poster(c: Control, left: Color, right: Color, arena := false) -> void:
	var h := c.size.y
	var w := c.size.x
	var mid := w * 0.5
	c.draw_rect(Rect2(Vector2.ZERO, c.size), UIColors.INK)
	for i in 2:
		var col: Color = left if i == 0 else right
		var edge := Color(col.darkened(0.3), 0.92)
		var clear := Color(col.darkened(0.6), 0.0)
		var x0 := 0.0 if i == 0 else w
		c.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(mid, 0), Vector2(mid, h), Vector2(x0, h)]),
			PackedColorArray([edge, clear, clear, edge]))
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
