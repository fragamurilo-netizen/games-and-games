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


## Um polígono com uma cor por ponta vira o tom médio dele: a miniatura não precisa do degradê.
func draw_polygon(pts: PackedVector2Array, colors: PackedColorArray) -> void:
	var sum := Color(0, 0, 0, 0)
	for c in colors:
		sum += c
	draw_colored_polygon(pts, sum / maxf(1.0, colors.size()))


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
