extends RefCounted
## Peça gráfica do boxe. A perspectiva do ringue é desenhada sobre o próprio
## painel. As cordas convergem para os dois córneres de trás.

static func draw(p: Control) -> void:
	var w := p.size.x
	var h := p.size.y
	if h < 1 or w < 1:
		return
	p.draw_rect(Rect2(Vector2.ZERO, p.size), Color("#090A0D"))
	var focus := Vector2(w * 0.73, h * 0.50)
	var r := minf(w * 0.29, h * 0.46)
	var gold := Color("#E2B657")
	Ringside.slash(p, focus.x - r * 0.63, 0, r * 1.96, h, Color("#211D17"))
	Ringside.slash(p, focus.x - r * 0.68, 0, r * 0.022, h, gold)
	var font := Fonts.ui(960, 62)
	var px := roundi(r * 0.64)
	p.draw_string(font, Vector2(focus.x - r, focus.y - r * 0.42), I18n.t("Boxe").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, gold)
	var points := PackedVector2Array([
		focus + Vector2(-0.08, 0.05) * r, focus + Vector2(0.97, 0.34) * r,
		focus + Vector2(0.16, 0.80) * r, focus + Vector2(-1.0, 0.39) * r])
	var apron := Vector2.DOWN * r * 0.15
	for i in [1, 2]:
		var a := points[i]
		var b := points[i + 1]
		p.draw_colored_polygon(PackedVector2Array([a, b, b + apron, a + apron]), Color("#12151E") if i == 2 else Color("#292D34"))
		p.draw_line(a + apron, b + apron, Color("#816433"), r * 0.006, true)
	p.draw_colored_polygon(points, Color("#BAB6AA"))
	p.draw_polyline(PackedVector2Array([points[3], points[2], points[1]]), Color("#F5EEDC"), r * 0.008, true)
	p.draw_texture_rect(BrandLogo.EMBLEM, Rect2(focus + Vector2(-0.21, 0.31) * r, Vector2(0.48, 0.20) * r), false, Color(1, 1, 1, 0.80))
	for i: int in [0, 3, 1, 2]:
		var a := points[i]
		var b := points[(i + 1) % 4]
		var start := a - Vector2.DOWN * r * (0.39 if i == 0 else 0.46)
		var end := b - Vector2.DOWN * r * (0.39 if i == 3 else 0.46)
		for k in 4:
			var t := 0.12 + k * 0.20
			var left := start.lerp(a, t)
			var right := end.lerp(b, t)
			var tone := Color("#BF122E") if k == 0 else Color("#EAE5D8") if k <= 2 else Color("#285294")
			p.draw_line(left, right, Color("#080910"), r * 0.020, true)
			p.draw_line(left, right, tone, r * 0.011, true)
	for i: int in [0, 3, 1, 2]:
		var a := points[i]
		var start := a - Vector2.DOWN * r * (0.39 if i == 0 else 0.46)
		var color := Color("#D01530") if i == 3 else Color("#29569D") if i == 1 else Color("#242831")
		p.draw_line(start, a, Color("#111014"), r * 0.068, true)
		p.draw_line(start, start.lerp(a, 0.84), color, r * 0.056, true)
		p.draw_line(start, start.lerp(a, 0.84), Color(1, 1, 1, 0.22), r * 0.008, true)
