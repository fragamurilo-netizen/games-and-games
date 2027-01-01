class_name BeltArt
extends Control
## Cinturão de campeão desenhado para cada organização (1.62.0), a partir do pacote de OrgLook:
## o couro na cor escura da casa com a costura, as placas laterais de metal, a placa do meio no
## formato da casa (redonda, octógono, escudo, losango, hexágono ou estrela) com o filete, a pedra e
## a marca gravada. Serve à tela de cinturões, à página da competição e ao cartaz.

var look: Dictionary = {}
var vacant := false
## "duro" ou "boxe0" a "boxe3" (ver BeltDesigns.of).
var kind := ""
## Só a placa do meio, sem o couro.
var only_plate := false
var _photo: Texture2D


static func make(p_look: Dictionary, width: float = 150.0, p_vacant: bool = false, p_kind := "") -> BeltArt:
	var b := BeltArt.new()
	b.look = p_look
	b.vacant = p_vacant
	b.kind = p_kind
	b.custom_minimum_size = Vector2(width, width * 0.36)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func plate(p_look: Dictionary, width: float, p_kind := "") -> BeltArt:
	var b := make(p_look, width, false, p_kind)
	b.only_plate = true
	b.custom_minimum_size = Vector2(width, width * .9)
	return b


func _draw() -> void:
	if look.is_empty():
		return
	if only_plate and BeltStudio.available():
		var w := minf(size.x, size.y / .9)
		var photo := BeltStudio.photo(look, {"shot": "placa", "px": roundi(w * dense(self)), "kind": kind, "vacant": vacant})
		if photo == null:
			BeltStudio.wait(self)
		else:
			_photo = photo
			draw_texture_rect(photo, Rect2((size - Vector2(w, w * .9)) * .5, Vector2(w, w * .9)), false)
		return
	draw_belt(self, Rect2(Vector2.ZERO, size), look, vacant, kind)


## O cinturão dentro de `r` (a largura manda; a altura usa 0,36 da largura).
static func draw_belt(ci: CanvasItem, r: Rect2, lk: Dictionary, vacant: bool = false, kind := "") -> void:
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
	var want := {"px": roundi(w * dense(ci)), "vacant": vacant, "kind": kind}
	var photo := BeltStudio.photo(lk, want)
	if photo != null:
		if ci is BeltArt:
			ci._photo = photo
		ci.draw_texture_rect(photo, Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), false)
		return
	if BeltStudio.coming(lk, want):
		_rest(ci, c, w, strap)
		BeltStudio.wait(ci)
		return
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
	# Rebites nas duas pontas do couro, com a face polida acima do encaixe.
	for sign_x: float in [-1.0, 1.0]:
		for offset: float in [-0.19, 0.19]:
			var center := c + Vector2(sign_x * (w * 0.5 + sh * 0.17), sh * offset)
			ChampBelt.jewel(ci, center, sh * 0.089, metal.darkened(0.28), metal)
	# Placas laterais: duas de cada lado, de metal com a pedra pequena.
	for sg: float in [-1.0, 1.0]:
		for k in 2:
			var px := c.x + sg * (w * (0.28 + 0.13 * float(k)))
			var pw := h * (0.36 - 0.06 * float(k))
			var ph := sh * 1.18
			var pr := Rect2(px - pw * 0.5, c.y - ph * 0.5, pw, ph)
			var xf := Transform2D(sg * (0.06 + k * 0.08), pr.get_center())
			var shape := ChampBelt._octo(pw * 0.46, ph * 0.50, 0.31)
			ci.draw_colored_polygon(_shift(xf * shape, Vector2(0, ph * 0.095)), Color(0, 0, 0, 0.55))
			ChampBelt._gradient_poly(ci, xf, shape, ph * 0.5, metal.lightened(0.62), metal, metal.darkened(0.52))
			ci.draw_colored_polygon(xf * ChampBelt._octo(pw * 0.32, ph * 0.38, 0.28), strap.lightened(0.06))
			ChampBelt.jewel(ci, pr.get_center(), pw * 0.18, gem, metal)
	# Placa do meio.
	if plate in ["one", "pfl"]:
		var texture := league_plate(plate)
		if texture != null:
			var hh := h if plate == "one" else h * 1.09
			OrgMarks.draw_centered(ci, texture, c + Vector2(0, h * 0.04), hh, Color(0,0,0,0.71))
			OrgMarks.draw_centered(ci, texture, c, hh, Color(0.72,0.74,0.77) if vacant else Color.WHITE)
			return
	var pr2 := h * 0.5
	var outer := _plate_shape(plate, c, pr2 * 1.0)
	var inner := _plate_shape(plate, c, pr2 * 0.86)
	var core := _plate_shape(plate, c, pr2 * 0.66)
	ci.draw_colored_polygon(_shift(outer, Vector2(0, pr2 * 0.08)), Color(0, 0, 0, 0.3))
	ci.draw_colored_polygon(outer, metal.darkened(0.3))
	ChampBelt.bevel(ci, outer, c, metal, 0.14)
	ci.draw_colored_polygon(inner, metal)
	ChampBelt.bevel(ci, inner, c, metal, 0.12)
	ci.draw_colored_polygon(core, gem.darkened(0.15) if not vacant else metal.darkened(0.15))
	ChampBelt.bevel(ci, core, c, metal, 0.07)
	# A marca da casa gravada no miolo.
	var tex := OrgLook.mark(lk, 96, true)
	if tex != null:
		var mh := pr2 * 0.78
		var mw := mh * OrgMarks.aspect(tex)
		if mw > pr2 * 1.3:
			mw = pr2 * 1.3
			mh = mw / OrgMarks.aspect(tex)
		ci.draw_texture_rect(tex, Rect2(c - Vector2(mw, mh) * 0.5 + Vector2(0, mh * 0.07), Vector2(mw, mh)), false, Color(0, 0, 0, 0.68))
		ci.draw_texture_rect(tex, Rect2(c - Vector2(mw, mh) * 0.5, Vector2(mw, mh)), false, Color(metal.lightened(0.55), 0.95))
	# Coroa de pedras em volta da placa.
	for i in 8:
		var center := ChampBelt._along(inner, (float(i) + 0.5) / 8.0)
		ChampBelt.jewel(ci, center.lerp(c, 0.08), pr2 * 0.058, gem, metal)


## O vulto do couro enquanto a foto não sai: a correia que afina nas pontas e a folha da placa.
static func _rest(ci: CanvasItem, c: Vector2, w: float, strap: Color) -> void:
	var up := PackedVector2Array()
	for i in 41:
		var t := float(i) / 40.0 * 2.0 - 1.0
		var lobe := maxf(0.0, 1.0 - pow(t / .32, 2.0))
		up.append(Vector2(t * .47, -lerpf(.062, .165, sqrt(lobe))) * w)
	var shape := PackedVector2Array()
	for p: Vector2 in up:
		shape.append(c + p)
	for i in up.size():
		var p := up[up.size() - 1 - i]
		shape.append(c + Vector2(p.x, -p.y))
	ci.draw_colored_polygon(shape, Color(strap.lightened(.08), .55))


## Quantos pontos da tela valem uma unidade de desenho.
static func dense(ci: CanvasItem) -> float:
	return maxf(1.0, ci.get_global_transform_with_canvas().get_scale().x * (ci.get_viewport().get_screen_transform().get_scale().x if ci.is_inside_tree() else 1.0))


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

## Matriz da cunhagem. A mesma placa serve ao cartaz e à entrega no centro da arena.
## O SVG é convertido uma vez por liga e tem mipmaps para os planos distantes.
static var _plates := {}


static func league_plate(code: String) -> Texture2D:
	if _plates.has(code):
		return _plates[code]
	var one := code == "one"
	var face := "M-212 -42L-195 -89L-134 -96Q0 -210 134 -96L195 -89L212 -42V42L195 89L134 96Q0 210 -134 96L-195 89L-212 42Z" if one else "M-180 -48L-148 -101L-66 -139H66L148 -101L180 -48V48L148 101L66 139H-66L-148 101L-180 48Z"
	var svg := ('<svg xmlns="http://www.w3.org/2000/svg" width="440" height="320" viewBox="-220 -160 440 320">'
		+ '<defs><linearGradient id="brass" x1="20%" y1="0%" x2="60%" y2="100%">'
		+ '<stop stop-color="#a46522"/><stop offset=".19" stop-color="#ffebb3"/><stop offset=".34" stop-color="#bf8331"/>'
		+ '<stop offset=".49" stop-color="#fbce73"/><stop offset=".66" stop-color="#704220"/><stop offset=".85" stop-color="#e1a539"/>'
		+ '<stop offset="1" stop-color="#fff1b9"/></linearGradient>'
		+ '<radialGradient id="dome"><stop stop-color="#ab7738"/><stop offset=".75" stop-color="#473220"/><stop offset="1" stop-color="#160f0c"/></radialGradient></defs>')
	for i in 5:
		svg += '<path d="%s" fill="%s" stroke="%s" stroke-width="3" transform="scale(%s)"/>' % [face,
			["#2f1d0b","url(#brass)","#3c210e","url(#brass)","url(#dome)"][i],
			["#241502","#ffe2a0","#7d4919","#ffe1a0","#5e3812"][i], [1.0,0.975,0.925,0.89,0.83][i]]
	if one:
		# Folhas em relevo nas abas de metal.
		for side in [-1, 1]:
			svg += '<g transform="scale(%s 1)" fill="url(#brass)" stroke="#3c1c08" stroke-width="1">' % side
			for j in 7:
				svg += '<path d="M147 75Q179 42 163 -60Q183 -67 189 -58Q182 -45 181 -38Q178 46 147 75Z" transform="rotate(%s 143 44)"/>' % (j * 8 - 38)
			svg += '</g>'
	svg += '<ellipse rx="137" ry="109" fill="url(#dome)" stroke="url(#brass)" stroke-width="9"/>'
	for j in 60:
		var theta := TAU * j / 60.0
		var p := Vector2(127.0 * cos(theta), 98.0 * sin(theta))
		svg += '<circle cx="%.2f" cy="%.2f" r="3.2" fill="url(#brass)" stroke="#fbe3a4" stroke-width=".75"/>' % [p.x,p.y]
	svg += '<ellipse rx="116" ry="83" fill="#16100f" stroke="url(#brass)" stroke-width="4"/>'
	# Rosácea de linhas cruzadas sob a marca.
	for j in 24:
		svg += '<path d="M-106 0Q-56 -34 0 0T106 0Q56 34 0 0T-106 0Z" transform="scale(1 .72) rotate(%s)" stroke="#bb7c2a" stroke-width="1.8" fill="none"/>' % (j * 7.5)
	var plate := "M-173 0L-136 -51L-51 -56L0 -73L51 -56L136 -51L173 0L136 51L51 56L0 73L-51 56L-136 51Z" if one else "M-154 -24L-126 -63H126L154 -24V24L126 63H-126L-154 24Z"
	svg += '<path d="%s" stroke="url(#brass)" stroke-width="8" fill="#1a120e"/>' % plate
	if not one:
		svg += '<path d="M-114 46H114M-114 -46H-40M40 -46H114" stroke="#c59b51" stroke-width="2"/>'
	var scale := 0.708 if one else 0.67
	svg += '<g transform="scale(%s) translate(-160 -66)">' % scale
	svg += '<g transform="translate(0 4)">' + OrgMarks.league_paths(code,"#7d5121","#6d3412") + '</g>'
	svg += OrgMarks.league_paths(code, "url(#brass)", "#ffc969") + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg, 1.5) != OK:
		return null
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_plates[code] = tex
	return tex
