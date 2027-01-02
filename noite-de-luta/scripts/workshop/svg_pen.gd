class_name SvgPen
extends RefCounted
## Faz de conta que é uma tela: recebe os mesmos pedidos de desenho de um CanvasItem e escreve um SVG. Com ela a
## miniatura de uma transmissão sai do mesmo código que desenha a luta, com a letra de verdade.

static var _glyphs := {}

var body := ""


static func _ink(c: Color, name := "fill") -> String:
	return '%s="#%s"%s' % [name, c.to_html(false), ' %s-opacity="%.3f"' % [name, c.a] if c.a < 0.999 else ""]


func draw_rect(r: Rect2, c: Color, filled := true, width := 1.0, _aa := false) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0 or c.a <= 0.0:
		return
	body += '<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" %s/>' % [r.position.x, r.position.y, r.size.x, r.size.y,
		_ink(c) if filled else 'fill="none" stroke-width="%.2f" %s' % [width, _ink(c, "stroke")]]


static func _points(pts: PackedVector2Array) -> String:
	var out := PackedStringArray()
	for p in pts:
		out.append("%.2f,%.2f" % [p.x, p.y])
	return " ".join(out)


func draw_colored_polygon(pts: PackedVector2Array, c: Color) -> void:
	if c.a > 0.0:
		body += '<polygon points="%s" %s/>' % [_points(pts), _ink(c)]


## Um polígono com uma cor por ponta: o degradê corre no sentido em que a cor muda, de cima para baixo ou de lado.
func draw_polygon(pts: PackedVector2Array, colors: PackedColorArray) -> void:
	if pts.size() < 3 or colors.is_empty():
		return
	var at := [0, 0, 0, 0]
	for i in pts.size():
		at[0] = i if pts[i].y < pts[at[0]].y else at[0]
		at[1] = i if pts[i].y > pts[at[1]].y else at[1]
		at[2] = i if pts[i].x < pts[at[2]].x else at[2]
		at[3] = i if pts[i].x > pts[at[3]].x else at[3]
	var tone := func(i: int) -> Color: return colors[mini(i, colors.size() - 1)]
	var down := _apart(tone.call(at[0]), tone.call(at[1]))
	var side := _apart(tone.call(at[2]), tone.call(at[3]))
	if maxf(down, side) < 0.02:
		draw_colored_polygon(pts, tone.call(0))
		return
	var a: int = at[0] if down >= side else at[2]
	var b: int = at[1] if down >= side else at[3]
	var from := Vector2(0.0, pts[a].y) if down >= side else Vector2(pts[a].x, 0.0)
	var to := Vector2(0.0, pts[b].y) if down >= side else Vector2(pts[b].x, 0.0)
	_ramps += 1
	body += '<defs><linearGradient id="g%d" gradientUnits="userSpaceOnUse" x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f">' % [_ramps, from.x, from.y, to.x, to.y]
	for it: Array in [[0, a], [1, b]]:
		var c: Color = tone.call(it[1])
		body += '<stop offset="%d" stop-color="#%s" stop-opacity="%.3f"/>' % [it[0], c.to_html(false), c.a]
	body += '</linearGradient></defs><polygon points="%s" fill="url(#g%d)"/>' % [_points(pts), _ramps]


var _ramps := 0


static func _apart(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))


func draw_polyline_colors(_pts: PackedVector2Array, _c: PackedColorArray, _width := 1.0, _aa := false) -> void:
	pass # alisa a borda na tela; o SVG já é liso


func draw_style_box(_box: StyleBox, _r: Rect2) -> void:
	pass


func draw_polyline(_pts: PackedVector2Array, _c: Color, _width := 1.0, _aa := false) -> void:
	pass # só alisa a borda de um polígono na tela: o SVG já é liso


func draw_line(a: Vector2, b: Vector2, c: Color, width := 1.0, _aa := false) -> void:
	body += '<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke-width="%.2f" %s/>' % [a.x, a.y, b.x, b.y, width, _ink(c, "stroke")]


func draw_circle(at: Vector2, radius: float, c: Color, _filled := true, _width := -1.0, _aa := false) -> void:
	body += '<circle cx="%.2f" cy="%.2f" r="%.2f" %s/>' % [at.x, at.y, radius, _ink(c)]


func draw_arc(at: Vector2, radius: float, from: float, to: float, _n: int, c: Color, width := 1.0, _aa := false) -> void:
	if absf(to - from) >= TAU - 0.01:
		body += '<circle cx="%.2f" cy="%.2f" r="%.2f" fill="none" stroke-width="%.2f" %s/>' % [at.x, at.y, radius, width, _ink(c, "stroke")]
		return
	var a := at + Vector2.from_angle(from) * radius
	var b := at + Vector2.from_angle(to) * radius
	body += '<path d="M%.2f %.2fA%.2f %.2f 0 %d 1 %.2f %.2f" fill="none" stroke-width="%.2f" %s/>' % [a.x, a.y, radius, radius, 1 if to - from > PI else 0, b.x, b.y, width, _ink(c, "stroke")]


func draw_texture_rect(_tex: Texture2D, _r: Rect2, _tile: bool, _c := Color.WHITE) -> void:
	pass


func draw_string(font: Font, at: Vector2, words: String, _align := 0, _width := -1.0, px := 16, c := Color.WHITE) -> void:
	_write(font, at, words, px, _ink(c))


func draw_string_outline(font: Font, at: Vector2, words: String, _align := 0, _width := -1.0, px := 16, thick := 1, c := Color.WHITE) -> void:
	_write(font, at, words, px, 'fill="none" stroke-linejoin="round" stroke-width="%.1f" %s' % [thick * 100.0 / px, _ink(c, "stroke")])


func _write(font: Font, at: Vector2, words: String, px: int, paint: String) -> void:
	if words.strip_edges() == "":
		return
	var key := "%d|%d|%s" % [font.get_instance_id(), px, words]
	if not _glyphs.has(key):
		if _glyphs.size() > 160:
			_glyphs.clear()
		_glyphs[key] = _outline(font, words, px)
	body += '<path transform="translate(%.2f %.2f) scale(%.4f)" d="%s" %s/>' % [at.x, at.y, px / 100.0, _glyphs[key], paint]


## O traçado da palavra na letra dada, num corpo de 100 pontos, com o espaço entre letras que ela tem em `px`.
static func _outline(font: Font, words: String, px: int) -> String:
	var line := TextLine.new()
	line.add_string(words, font, px)
	var ts := TextServerManager.get_primary_interface()
	var lean := (font as FontVariation).variation_transform.x.y if font is FontVariation else 0.0
	var k := 100.0 / px
	var pen := 0.0
	var out := ""
	for g: Dictionary in ts.shaped_text_get_glyphs(line.get_rid()):
		var rid: RID = g.get("font_rid", RID())
		if rid.is_valid() and int(g.index) != 0:
			var got := ts.font_get_glyph_contours(rid, 100, int(g.index))
			out += KitArt._outline(_placed(got, Vector2(pen * k, 0.0), lean))
		pen += float(g.advance) * maxi(1, int(g.get("repeat", 1)))
	return out


static func _placed(got: Dictionary, by: Vector2, lean: float) -> Dictionary:
	var pts: PackedVector3Array = got.get("points", PackedVector3Array())
	var moved := PackedVector3Array()
	for p in pts:
		moved.append(Vector3(p.x - p.y * lean + by.x, p.y + by.y, p.z))
	return {"points": moved, "contours": got.get("contours", PackedInt32Array())}


## `view`: o tamanho do quadro desenhado; `px`: o da imagem pronta.
func image(view: Vector2, px: Vector2i) -> Texture2D:
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %.1f %.1f">%s</svg>' % [px.x, px.y, view.x, view.y, body]
	return ImageTexture.create_from_image(img) if img.load_svg_from_string(svg, 1.0) == OK else null
