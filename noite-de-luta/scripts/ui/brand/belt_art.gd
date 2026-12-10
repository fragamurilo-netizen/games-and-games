class_name BeltArt
extends Control
## Cinturão de campeão desenhado para cada organização (1.61.0), a partir do pacote de OrgLook:
## o couro na cor escura da casa com a costura, as placas laterais de metal, a placa do meio no
## formato da casa (redonda, octógono, escudo, losango, hexágono ou estrela) com o filete, a pedra e
## a marca gravada. Serve à tela de cinturões, à página da competição e ao cartaz.

var look: Dictionary = {}
var vacant := false


static func make(p_look: Dictionary, width: float = 150.0, p_vacant: bool = false) -> BeltArt:
	var b := BeltArt.new()
	b.look = p_look
	b.vacant = p_vacant
	b.custom_minimum_size = Vector2(width, width * 0.36)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _draw() -> void:
	if look.is_empty():
		return
	draw_belt(self, Rect2(Vector2.ZERO, size), look, vacant)


## O cinturão dentro de `r` (a largura manda; a altura usa 0,36 da largura).
static func draw_belt(ci: CanvasItem, r: Rect2, lk: Dictionary, vacant: bool = false) -> void:
	var bt: Dictionary = lk.get("belt", {})
	var strap: Color = bt.get("strap", Color("#141416"))
	var metal: Color = bt.get("metal", Color("#D4B15A"))
	var gem: Color = bt.get("gem", lk.get("c1", Color.RED))
	var plate := String(bt.get("plate", "redonda"))
	if vacant:
		metal = metal.lerp(Color(0.55, 0.55, 0.57), 0.65)
		gem = gem.lerp(Color(0.4, 0.4, 0.42), 0.7)
	var w := minf(r.size.x, r.size.y / 0.36)
	var h := w * 0.36
	var c := r.get_center()
	var sh := h * 0.42
	# Couro: faixa com as pontas arredondadas pelo lado, a costura e um brilho em cima.
	var sr := Rect2(c.x - w * 0.5, c.y - sh * 0.5, w, sh)
	ci.draw_rect(Rect2(sr.position + Vector2(0, sh * 0.12), sr.size), Color(0, 0, 0, 0.25))
	ci.draw_rect(sr, strap)
	ci.draw_circle(Vector2(sr.position.x, c.y), sh * 0.5, strap)
	ci.draw_circle(Vector2(sr.end.x, c.y), sh * 0.5, strap)
	ci.draw_rect(Rect2(sr.position.x, sr.position.y, w, sh * 0.18), strap.lightened(0.14))
	var stitch := strap.lightened(0.38)
	var x := sr.position.x + sh * 0.2
	while x < sr.end.x - sh * 0.3:
		ci.draw_line(Vector2(x, sr.position.y + sh * 0.12), Vector2(x + sh * 0.14, sr.position.y + sh * 0.12), stitch, 1.0)
		ci.draw_line(Vector2(x, sr.end.y - sh * 0.12), Vector2(x + sh * 0.14, sr.end.y - sh * 0.12), stitch, 1.0)
		x += sh * 0.26
	# Placas laterais: duas de cada lado, de metal com a pedra pequena.
	for sg: float in [-1.0, 1.0]:
		for k in 2:
			var px := c.x + sg * (w * (0.28 + 0.13 * float(k)))
			var pw := h * (0.36 - 0.06 * float(k))
			var ph := sh * 1.18
			var pr := Rect2(px - pw * 0.5, c.y - ph * 0.5, pw, ph)
			ci.draw_rect(pr, metal.darkened(0.25))
			ci.draw_rect(pr.grow(-maxf(1.0, pw * 0.08)), metal)
			ci.draw_rect(Rect2(pr.position + Vector2(pw * 0.1, ph * 0.1), Vector2(pw * 0.8, ph * 0.18)), metal.lightened(0.35))
			ci.draw_circle(pr.get_center(), pw * 0.16, gem)
			ci.draw_circle(pr.get_center() - Vector2(pw * 0.05, pw * 0.05), pw * 0.05, Color(1, 1, 1, 0.6))
	# Placa do meio.
	var pr2 := h * 0.5
	var outer := _plate_shape(plate, c, pr2 * 1.0)
	var inner := _plate_shape(plate, c, pr2 * 0.86)
	var core := _plate_shape(plate, c, pr2 * 0.66)
	ci.draw_colored_polygon(_shift(outer, Vector2(0, pr2 * 0.08)), Color(0, 0, 0, 0.3))
	ci.draw_colored_polygon(outer, metal.darkened(0.3))
	ci.draw_colored_polygon(inner, metal)
	ci.draw_colored_polygon(core, gem.darkened(0.15) if not vacant else metal.darkened(0.15))
	# Brilho do metal em cima.
	var shine := _plate_shape(plate, c - Vector2(0, pr2 * 0.3), pr2 * 0.42)
	ci.draw_colored_polygon(shine, Color(1, 1, 1, 0.14))
	# A marca da casa gravada no miolo.
	var tex := OrgLook.mark(lk, 96, true)
	if tex != null:
		var mh := pr2 * 0.78
		var mw := mh * OrgMarks.aspect(tex)
		if mw > pr2 * 1.3:
			mw = pr2 * 1.3
			mh = mw / OrgMarks.aspect(tex)
		ci.draw_texture_rect(tex, Rect2(c - Vector2(mw, mh) * 0.5, Vector2(mw, mh)), false, Color(metal.lightened(0.55), 0.95))
	# Coroa de pedras em volta da placa.
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		ci.draw_circle(c + Vector2(cos(a) * 1.1, sin(a)) * pr2 * 0.93, pr2 * 0.065, gem.lightened(0.25))


static func _shift(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p + d)
	return out


static func _plate_shape(kind: String, c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		"octogono":
			for i in 8:
				var a := TAU * (float(i) + 0.5) / 8.0
				pts.append(c + Vector2(cos(a) * 1.18, sin(a)) * r)
		"hexagono":
			for i in 6:
				var a := TAU * float(i) / 6.0
				pts.append(c + Vector2(cos(a) * 1.22, sin(a) * 1.04) * r)
		"escudo":
			pts = PackedVector2Array([c + Vector2(-r * 1.05, -r), c + Vector2(r * 1.05, -r), c + Vector2(r * 1.05, r * 0.15), c + Vector2(0, r * 1.05), c + Vector2(-r * 1.05, r * 0.15)])
		"losango":
			pts = PackedVector2Array([c + Vector2(0, -r * 1.05), c + Vector2(r * 1.4, 0), c + Vector2(0, r * 1.05), c + Vector2(-r * 1.4, 0)])
		"estrela":
			for i in 10:
				var a := TAU * float(i) / 10.0 - PI * 0.5
				var rr := r * 1.1 if i % 2 == 0 else r * 0.62
				pts.append(c + Vector2(cos(a) * 1.15, sin(a)) * rr)
		_:
			for i in 28:
				var a := TAU * float(i) / 28.0
				pts.append(c + Vector2(cos(a) * 1.16, sin(a)) * r)
	return pts
