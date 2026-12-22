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


## Fundo do busto no perfil: painel de transmissão. Campeão leva bronze com luz de cima;
## as outras cores da casa usam o mesmo desenho, só no tom delas.
static func backdrop(stage: Control, accent: Color, width: float) -> void:
	stage.draw.connect(func():
		var x := maxf(stage.size.x * 0.4, stage.size.x - width * 1.2)
		var box := Rect2(x, 0, stage.size.x - x, stage.size.y)
		var gold := accent.r > 0.65 and accent.g > 0.45 and accent.b < 0.5
		var deep := Color("#3A2A12") if gold else accent.darkened(0.72)
		var lit := Color("#C4A15A") if gold else accent.lightened(0.15)
		stage.draw_rect(box, deep)
		var glow := Vector2(box.position.x + box.size.x * 0.62, box.size.y * 0.28)
		for i in 5:
			var t := float(i) / 4.0
			stage.draw_circle(glow, box.size.x * (0.22 + t * 0.55), Color(lit, 0.16 * (1.0 - t)))
		stage.draw_rect(Rect2(box.position.x, box.size.y * 0.72, box.size.x, box.size.y * 0.28), Color(Color.BLACK, 0.28))
		stage.draw_rect(Rect2(box.position.x, 0, 3, box.size.y), Color(lit, 0.85))
		stage.draw_rect(Rect2(box.position.x, box.size.y - 3, box.size.x, 3), Color(lit, 0.55)))


## Fundo do frente a frente: azul e vermelho de transmissão, com luz em cada canto e um vão
## escuro no meio. O retrato continua o desenho; o fundo é que ganha profundidade.
static func poster(c: Control, left: Color, right: Color, arena := false) -> void:
	var h := c.size.y
	var w := c.size.x
	var mid := w * 0.5
	c.draw_rect(Rect2(Vector2.ZERO, c.size), UIColors.INK)
	c.draw_rect(Rect2(0, 0, mid - 6, h), left.darkened(0.62))
	c.draw_rect(Rect2(mid + 6, 0, w - mid - 6, h), right.darkened(0.62))
	c.draw_rect(Rect2(mid - 6, 0, 12, h), Color(Color.BLACK, 0.72))
	c.draw_rect(Rect2(mid - 1, 0, 2, h), Color(1, 0.95, 0.88, 0.35))
	var lamps := [Vector2(w * 0.22, h * 0.18), Vector2(w * 0.78, h * 0.18)]
	var tones := [left.lightened(0.35), right.lightened(0.35)]
	for i in 2:
		for k in 4:
			var t := float(k) / 3.0
			c.draw_circle(lamps[i], w * (0.08 + t * 0.22), Color(tones[i], 0.14 * (1.0 - t)))
	c.draw_rect(Rect2(0, h * 0.78, w, h * 0.22), Color(Color.BLACK, 0.35))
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
