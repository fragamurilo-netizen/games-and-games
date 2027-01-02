@tool
class_name FlagView
extends Control
## Bandeira procedural a partir da especificação em nations.json (padrão, cores, emblema, cantão).
## Desenhada em proporção 3:2 dentro do retângulo disponível, com contorno fino para bandeiras claras.

@export var code: String = "BRA":
	set(v):
		code = v
		_spec = DataDB.nation(v).get("flag", {}) if not Engine.is_editor_hint() else {}
		tooltip_text = DataDB.nation_name(v) if not Engine.is_editor_hint() else v
		queue_redraw()

var _spec: Dictionary = {}
## Onde desenhar: ela mesma, ou o CanvasItem de quem pede a bandeira emprestada (`paint_on`).
var _on: CanvasItem = null


func set_nation(c: String) -> void:
	code = c


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 3.0:
		return
	# Retângulo 3:2 centralizado
	var fw := minf(w, h * 1.5)
	var fh := fw / 1.5
	var r := Rect2((w - fw) * 0.5, (h - fh) * 0.5, fw, fh)
	_on = self
	_paint(r)


## Desenha a bandeira de `nat` no CanvasItem `ci`, no retângulo `r` (3:2), para quem desenha
## direto no próprio canvas (os gráficos de TV do palco da luta).
func paint_on(ci: CanvasItem, nat: String, r: Rect2) -> void:
	if code != nat:
		code = nat
	_on = ci
	_paint(r)
	_on = self


func _paint(r: Rect2) -> void:
	var fh := r.size.y
	var spec := _spec
	if spec.is_empty():
		# A federation without artwork is identified by its code, never a made-up flag.
		var font := ThemeDB.fallback_font
		var fs := maxi(8, int(fh * 0.55))
		var label_size := font.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		_on.draw_string(font, Vector2(r.get_center().x - label_size.x * 0.5, r.get_center().y + fs * 0.35), code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.TEXT)
		return
	var cols: Array = spec.get("c", ["#888888"])
	var p: String = spec.get("p", "solid")
	match p:
		"h":
			_bands(r, cols, spec.get("w", []), true)
		"v":
			_bands(r, cols, spec.get("w", []), false)
		"nordic":
			_on.draw_rect(r, Color(cols[0]))
			var cx := r.position.x + r.size.x * 0.36
			var t := r.size.y * 0.2
			_on.draw_rect(Rect2(cx - t * 0.5, r.position.y, t, r.size.y), Color(cols[1]))
			_on.draw_rect(Rect2(r.position.x, r.position.y + (r.size.y - t) * 0.5, r.size.x, t), Color(cols[1]))
			if cols.size() > 2:
				var t2 := t * 0.5
				_on.draw_rect(Rect2(cx - t2 * 0.5, r.position.y, t2, r.size.y), Color(cols[2]))
				_on.draw_rect(Rect2(r.position.x, r.position.y + (r.size.y - t2) * 0.5, r.size.x, t2), Color(cols[2]))
		"cross":
			_on.draw_rect(r, Color(cols[0]))
			var t := r.size.y * 0.2
			_on.draw_rect(Rect2(r.position.x + (r.size.x - t) * 0.5, r.position.y, t, r.size.y), Color(cols[1]))
			_on.draw_rect(Rect2(r.position.x, r.position.y + (r.size.y - t) * 0.5, r.size.x, t), Color(cols[1]))
			# As quatro cruzes menores distinguem a bandeira da Geórgia.
			if code == "GEO":
				var arm := fh * 0.113
				var stroke := maxf(1.0, fh * 0.06)
				for u: float in [0.2167, 0.7833]:
					for v: float in [0.2, 0.8]:
						var point := r.position + r.size * Vector2(u, v)
						_on.draw_line(point - Vector2.RIGHT * arm, point + Vector2.RIGHT * arm, Color(cols[1]), stroke)
						_on.draw_line(point - Vector2.DOWN * arm, point + Vector2.DOWN * arm, Color(cols[1]), stroke)
		"saltire":
			if cols.size() >= 4:
				# Triângulos alternados (Jamaica)
				var c := r.get_center()
				_on.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), c]), Color(cols[2]))
				_on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(0, r.size.y), r.end, c]), Color(cols[2]))
				_on.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(0, r.size.y), c]), Color(cols[3]))
				_on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x, 0), r.end, c]), Color(cols[3]))
			else:
				_on.draw_rect(r, Color(cols[0]))
			var lw := r.size.y * 0.16
			_on.draw_line(r.position, r.end, Color(cols[1]), lw, true)
			_on.draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(cols[1]), lw, true)
		"stripes":
			var n := int(spec.get("n", 9))
			for i in n:
				var y0 := r.position.y + r.size.y * i / n
				_on.draw_rect(Rect2(r.position.x, y0, r.size.x, r.size.y / n + 0.5), Color(cols[i % 2]))
		"tri":
			_bands(r, cols, [], true)
			var tc := Color(spec.get("t", "#000000"))
			_on.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5), r.position + Vector2(0, r.size.y)]), tc)
		"diamond":
			_on.draw_rect(r, Color(cols[0]))
			var c := r.get_center()
			var dx := r.size.x * 0.42
			var dy := r.size.y * 0.38
			_on.draw_colored_polygon(PackedVector2Array([c + Vector2(-dx, 0), c + Vector2(0, -dy), c + Vector2(dx, 0), c + Vector2(0, dy)]), Color(cols[1]))
			_on.draw_circle(c, r.size.y * 0.21, Color(cols[2]))
			if code == "BRA":
				_sky(c, r.size.y * 0.21, Color(cols[0]))
		"quarters":
			var hw := r.size.x * 0.5
			var hh := r.size.y * 0.5
			_on.draw_rect(Rect2(r.position, Vector2(hw, hh)), Color(cols[0]))
			_on.draw_rect(Rect2(r.position + Vector2(hw, 0), Vector2(hw, hh)), Color(cols[1]))
			_on.draw_rect(Rect2(r.position + Vector2(0, hh), Vector2(hw, hh)), Color(cols[2]))
			_on.draw_rect(Rect2(r.position + Vector2(hw, hh), Vector2(hw, hh)), Color(cols[3]))
			if spec.has("x"):
				# Cruz por cima dos quartos (República Dominicana).
				var xt := r.size.y * 0.16
				_on.draw_rect(Rect2(r.position.x + (r.size.x - xt) * 0.5, r.position.y, xt, r.size.y), Color(spec["x"]))
				_on.draw_rect(Rect2(r.position.x, r.position.y + (r.size.y - xt) * 0.5, r.size.x, xt), Color(spec["x"]))
		"pall":
			# Simplificação da bandeira sul-africana: faixas + "Y" verde + triângulo escuro.
			_on.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color(cols[0]))
			_on.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color(cols[1]))
			var c := r.position + Vector2(r.size.x * 0.42, r.size.y * 0.5)
			var lw := r.size.y * 0.3
			_on.draw_line(r.position, c, Color(cols[3]), lw * 1.35, true)
			_on.draw_line(r.position + Vector2(0, r.size.y), c, Color(cols[3]), lw * 1.35, true)
			_on.draw_rect(Rect2(c - Vector2(0, lw * 0.67), Vector2(r.end.x - c.x, lw * 1.35)), Color(cols[3]))
			_on.draw_line(r.position, c, Color(cols[2]), lw, true)
			_on.draw_line(r.position + Vector2(0, r.size.y), c, Color(cols[2]), lw, true)
			_on.draw_rect(Rect2(c - Vector2(0, lw * 0.5), Vector2(r.end.x - c.x, lw)), Color(cols[2]))
			_on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(0, r.size.y * 0.18), c - Vector2(r.size.x * 0.12, 0), r.position + Vector2(0, r.size.y * 0.82)]), Color(cols[4]))
			_on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(0, r.size.y * 0.26), c - Vector2(r.size.x * 0.2, 0), r.position + Vector2(0, r.size.y * 0.74)]), Color(cols[5]))
		"serrated":
			_on.draw_rect(r, Color(cols[1]))
			var x0 := r.position.x + r.size.x * 0.3
			var pts := PackedVector2Array([r.position, Vector2(x0, r.position.y)])
			var teeth := 9
			for i in teeth:
				var y := r.position.y + r.size.y * (i + 0.5) / teeth
				pts.append(Vector2(x0 + r.size.x * 0.08, y))
				pts.append(Vector2(x0, r.position.y + r.size.y * (i + 1) / teeth))
			pts.append(r.position + Vector2(0, r.size.y))
			_on.draw_colored_polygon(pts, Color(cols[0]))
		"vband":
			var bw := r.size.x * 0.28
			var rest := Rect2(r.position + Vector2(bw, 0), Vector2(r.size.x - bw, r.size.y))
			_bands(rest, cols.slice(1), [], true)
			_on.draw_rect(Rect2(r.position, Vector2(bw, r.size.y)), Color(cols[0]))
		"diag":
			_on.draw_rect(r, Color(cols[0]))
			var lw := r.size.y * 0.3
			_on.draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(cols[1]), lw, true)
			_on.draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(cols[2]), lw * 0.6, true)
		_:
			_on.draw_rect(r, Color(cols[0]))
	if spec.has("k"):
		var k: Dictionary = spec["k"]
		var kr := Rect2(r.position, Vector2(r.size.x * float(k.get("w", 0.4)), r.size.y * float(k.get("h", 0.5))))
		_on.draw_rect(kr, Color(k.get("c", "#000000")))
		if k.has("e"):
			_emblem(kr, k["e"])
	if spec.has("e"):
		_emblem(r, spec["e"])
	_on.draw_rect(r, Color(0, 0, 0, 0.35), false, 1.0)


func _bands(r: Rect2, cols: Array, weights: Array, horizontal: bool) -> void:
	var n := cols.size()
	var total := 0.0
	for i in n:
		total += float(weights[i]) if i < weights.size() else 1.0
	var acc := 0.0
	for i in n:
		var wv := float(weights[i]) if i < weights.size() else 1.0
		var a := acc / total
		acc += wv
		var b := acc / total
		var rr: Rect2
		if horizontal:
			rr = Rect2(r.position.x, r.position.y + r.size.y * a, r.size.x, r.size.y * (b - a) + 0.5)
		else:
			rr = Rect2(r.position.x + r.size.x * a, r.position.y, r.size.x * (b - a) + 0.5, r.size.y)
		_on.draw_rect(rr, Color(cols[i]))


## Emblema dentro de `r`: e = {t, c, c2?, x, y, s} (x, y relativos; s relativo à altura).
func _emblem(r: Rect2, e: Dictionary) -> void:
	var c := Color(e.get("c", "#FFFFFF"))
	var c2 := Color(e.get("c2", "#000000"))
	var center := r.position + Vector2(r.size.x * float(e.get("x", 0.5)), r.size.y * float(e.get("y", 0.5)))
	var rad := r.size.y * float(e.get("s", 0.3)) * 0.5
	match String(e.get("t", "disc")):
		"disc":
			_on.draw_circle(center, rad, c)
			if e.has("c2"):
				_on.draw_circle(center, rad * 0.62, c2)
		"star":
			_on.draw_colored_polygon(_star(center, rad, 5), c)
		"star_o":
			var pts := _star(center, rad, 5)
			pts.append(pts[0])
			_on.draw_polyline(pts, c, maxf(1.0, rad * 0.18), true)
		"crescent":
			var bg := _color_at(r, center + Vector2(rad * 1.2, 0))
			_on.draw_circle(center, rad, c)
			_on.draw_circle(center + Vector2(rad * 0.3, 0), rad * 0.8, bg)
			_on.draw_colored_polygon(_star(center + Vector2(rad * 1.15, 0), rad * 0.35, 5), c)
		"sun":
			for i in 12:
				var a := TAU * i / 12.0
				_on.draw_line(center, center + Vector2(cos(a), sin(a)) * rad * 1.35, c, maxf(1.0, rad * 0.14), true)
			_on.draw_circle(center, rad * 0.75, c)
		"leaf":
			_on.draw_colored_polygon(_star(center, rad, 7), c)
		"cross_sq":
			var t := rad * 0.45
			_on.draw_rect(Rect2(center.x - t * 0.5, center.y - rad, t, rad * 2.0), c)
			_on.draw_rect(Rect2(center.x - rad, center.y - t * 0.5, rad * 2.0, t), c)
		"checker":
			var cell := rad * 2.0 / 3.0
			for i in 3:
				for j in 3:
					_on.draw_rect(Rect2(center - Vector2(rad, rad) + Vector2(i * cell, j * cell), Vector2(cell, cell)), c if (i + j) % 2 == 0 else c2)
		"taeguk":
			_on.draw_circle(center, rad, c2)
			_on.draw_arc(center, rad * 0.5, PI, TAU, 16, c, rad, true)
			_on.draw_circle(center + Vector2(-rad * 0.5, 0), rad * 0.5, c)
			_on.draw_circle(center + Vector2(rad * 0.5, 0), rad * 0.5, c2)
		"stars_arc":
			for i in 8:
				var a := PI + PI * (i + 0.5) / 8.0
				_on.draw_colored_polygon(_star(center + Vector2(cos(a), sin(a) * 0.6) * rad * 1.6, rad * 0.22, 5), c)
		"stars_grid":
			for i in 5:
				for j in 4:
					_on.draw_circle(r.position + Vector2(r.size.x * (i + 0.5) / 5.0, r.size.y * (j + 0.5) / 4.0), maxf(0.6, rad * 0.12), c)
		"stars_ring":
			for i in 10:
				var a := TAU * i / 10.0
				_on.draw_circle(center + Vector2(cos(a), sin(a)) * rad, maxf(0.6, rad * 0.14), c)
		"stars_diag":
			for i in 6:
				var t2 := (i + 0.5) / 6.0
				_on.draw_circle(r.position + Vector2(r.size.x * (0.2 + t2 * 0.55), r.size.y * t2), maxf(0.6, r.size.y * 0.035), c)
		"stars_chn":
			var k := r.position + Vector2(r.size.x * 0.17, r.size.y * 0.27)
			_on.draw_colored_polygon(_star(k, r.size.y * 0.13, 5), c)
			for off in [Vector2(0.33, 0.1), Vector2(0.4, 0.2), Vector2(0.4, 0.35), Vector2(0.33, 0.45)]:
				_on.draw_colored_polygon(_star(r.position + Vector2(r.size.x * off.x, r.size.y * off.y), r.size.y * 0.045, 5), c)
		"stars_aus", "stars_nzl":
			for off in [Vector2(0.0, -0.8), Vector2(0.55, -0.2), Vector2(-0.45, 0.1), Vector2(0.05, 0.85)]:
				_on.draw_colored_polygon(_star(center + off * rad, rad * 0.22, 5), c)
		"union":
			var lw := r.size.y * 0.12
			_on.draw_line(r.position, r.end, c, lw, true)
			_on.draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), c, lw, true)
			_on.draw_rect(Rect2(r.position.x, r.get_center().y - lw * 0.8, r.size.x, lw * 1.6), c)
			_on.draw_rect(Rect2(r.get_center().x - lw * 0.8, r.position.y, lw * 1.6, r.size.y), c)
			_on.draw_rect(Rect2(r.position.x, r.get_center().y - lw * 0.45, r.size.x, lw * 0.9), c2)
			_on.draw_rect(Rect2(r.get_center().x - lw * 0.45, r.position.y, lw * 0.9, r.size.y), c2)
		"script":
			_on.draw_rect(Rect2(center.x - rad * 1.4, center.y - rad * 0.25, rad * 2.8, rad * 0.18), c)
			_on.draw_rect(Rect2(center.x - rad * 1.1, center.y + rad * 0.3, rad * 2.2, rad * 0.12), c)
		_:
			# Brasões (águia, escudo, dragão, mapa, engrenagem): silhueta simples.
			var pts := PackedVector2Array([center + Vector2(-rad * 0.8, -rad), center + Vector2(rad * 0.8, -rad),
				center + Vector2(rad * 0.8, rad * 0.2), center + Vector2(0, rad), center + Vector2(-rad * 0.8, rad * 0.2)])
			_on.draw_colored_polygon(pts, c)
			if e.has("c2"):
				_on.draw_circle(center, rad * 0.35, c2)


func _star(c: Vector2, r: float, points: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := -PI / 2.0 + PI * i / points
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


## Cor de fundo aproximada num ponto (para "recortar" o crescente).
func _color_at(r: Rect2, p: Vector2) -> Color:
	var cols: Array = _spec.get("c", ["#888888"])
	var pat := String(_spec.get("p", ""))
	if pat == "v" and cols.size() >= 2:
		return Color(cols[1])
	if pat == "h" and cols.size() >= 2 and r.size.y > 0.0:
		# Faixa horizontal em que o ponto cai (com os pesos das faixas).
		var ws: Array = _spec.get("w", [])
		var total := 0.0
		for i in cols.size():
			total += float(ws[i]) if i < ws.size() else 1.0
		var at := clampf((p.y - r.position.y) / r.size.y, 0.0, 0.999) * total
		var acc := 0.0
		for i in cols.size():
			acc += float(ws[i]) if i < ws.size() else 1.0
			if at < acc:
				return Color(cols[i])
	return Color(cols[0])


## Estrelas da bandeira do Brasil (x, y, tamanho), no raio do globo: a de cima da faixa e as constelações de baixo.
const SKY := [Vector3(0.30, -0.44, 1.0), Vector3(-0.74, 0.20, 1.1), Vector3(-0.60, 0.33, 0.7), Vector3(-0.68, 0.46, 0.8), Vector3(-0.50, 0.50, 0.9),
	Vector3(-0.40, 0.36, 0.6), Vector3(-0.22, 0.36, 0.7), Vector3(0.0, 0.22, 0.9), Vector3(0.0, 0.58, 1.1), Vector3(-0.15, 0.42, 0.9),
	Vector3(0.13, 0.38, 0.8), Vector3(0.06, 0.46, 0.5), Vector3(0.0, 0.84, 0.5), Vector3(-0.38, 0.72, 1.0), Vector3(0.30, 0.44, 0.8),
	Vector3(0.24, 0.60, 0.7), Vector3(0.38, 0.66, 0.7), Vector3(0.52, 0.24, 0.9), Vector3(0.66, 0.16, 0.8), Vector3(0.74, 0.28, 0.9),
	Vector3(0.70, 0.42, 0.7), Vector3(0.58, 0.52, 0.8), Vector3(0.46, 0.42, 0.7)]


## O céu da bandeira do Brasil: a faixa branca em arco, o lema e as estrelas. Na miniatura ficam só a faixa e o que se vê.
func _sky(c: Vector2, rad: float, green: Color) -> void:
	# A faixa é parte de um anel com centro embaixo e à esquerda do globo, como no desenho oficial.
	var hub := c + Vector2(-0.57, 2.285) * rad * 0.9
	var outer := rad * 2.43
	var inner := rad * 2.14
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 65:
		var ray := Vector2.from_angle(lerpf(-PI * 0.80, -PI * 0.16, i / 64.0))
		if (hub + ray * outer).distance_to(c) <= rad:
			top.append(hub + ray * outer)
		if (hub + ray * inner).distance_to(c) <= rad:
			low.append(hub + ray * inner)
	if top.size() < 2 or low.size() < 2:
		return
	var arc := top.size()
	low.reverse()
	top.append_array(low)
	_on.draw_colored_polygon(top, Color.WHITE)
	if rad < 9.0:
		return
	for s: Vector3 in SKY:
		_on.draw_colored_polygon(_star(c + Vector2(s.x, s.y) * rad, rad * 0.062 * s.z, 5), Color.WHITE)
	if rad < 40.0:
		return
	var font := ThemeDB.fallback_font
	var px := maxi(6, roundi(rad * 0.17))
	var motto := "ORDEM E PROGRESSO"
	var wide := font.get_string_size(motto, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var line := (outer + inner) * 0.5 - px * 0.35
	var middle := (top[0] + top[arc - 1]) * 0.5 - hub
	var at := middle.angle() - wide * 0.5 / line
	for i in motto.length():
		var step := font.get_string_size(motto[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var turn := at + step * 0.5 / line
		_on.draw_set_transform(hub + Vector2.from_angle(turn) * line, turn + PI * 0.5)
		_on.draw_string(font, Vector2(-step * 0.5, 0.0), motto[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, green)
		at += step / line
	_on.draw_set_transform(Vector2.ZERO)
