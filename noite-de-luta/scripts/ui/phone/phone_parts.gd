extends RefCounted
## As peças do celular do atleta: a linha de quem escreveu, o bilhete de cada mensagem e a resposta pronta para mandar.
## Papel e tinta, como o resto dos menus: sem balão redondo, sem ícone.
const PAPER := Color("#ECEAE4")
const INK := Color("#121110")
const PLATE := Color("#2B2B2D")
const RED := Color("#D20A0A")


static func pc() -> bool:
	return AppSettings.only_3d()


## Corta a frase com reticências até caber. Devolve o que coube.
static func cut(font: Font, words: String, px: int, room: float) -> String:
	if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
		return words
	var low := 0
	var high := words.length()
	while low < high:
		var mid := (low + high + 1) >> 1
		if font.get_string_size(words.substr(0, mid).strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
			low = mid
		else:
			high = mid - 1
	return words.substr(0, low).strip_edges() + "…"


## Quem escreveu: rosto, nome, a última frase e quantas faltam ler.
class Row extends TapedButton:
	var title := ""
	var line := ""
	var when := ""
	var count := 0
	var gone := false
	var mark := Color(0, 0, 0, 0)
	var _face: Control

	static func make(name_: String, last: String, time: String, unread: int, face: Control, go: Callable) -> Row:
		var r := Row.new()
		r.title = name_
		r.line = last
		r.when = time
		r.count = unread
		r._face = face
		r.custom_minimum_size.y = 68 if AppSettings.only_3d() else 88
		r.accessibility_name = name_
		r.accessibility_description = last
		if face != null:
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.add_child(face)
		r.pressed.connect(func() -> void:
			Sfx.click()
			go.call())
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -3, 0, -3), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(10, 10), _grow if on else 1.0)
		var big := AppSettings.only_3d()
		var side := size.y - 14.0
		if _face != null:
			_face.position = Vector2(4, 7)
			_face.size = Vector2(side, side)
		var x := side + 18.0
		var ink := Color.WHITE if on else (UIColors.MUTED if gone else UIColors.TEXT)
		var right := size.x - 6.0
		var px := 21 if big else 26
		var small := 16 if big else 20
		var used := write(when, Rect2(right - 150.0, size.y * 0.12, 150.0, size.y * 0.36), small, 500.0, Color(ink, 0.8) if on else UIColors.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 92.0) if when != "" else 0.0
		write(title, Rect2(x, size.y * 0.10, right - used - 12.0 - x, size.y * 0.40), px, 860.0 if count > 0 else 760.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		var room := right - x
		if count > 0:
			var box := Rect2(right - 28.0, size.y * 0.54, 28.0, 26.0)
			draw_rect(box, Color.WHITE if on else UIColors.L_RED)
			write(str(count), box, 19, 860.0, UIColors.L_RED if on else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 92.0)
			room -= 40.0
		var font := Fonts.cut(600.0 if count > 0 else 460.0, 96.0)
		var px2 := 18 if big else 22
		var words := (load("res://scripts/ui/phone/phone_parts.gd")).cut(font, line, px2, room) as String
		draw_string(font, Vector2(x, roundf(size.y * 0.70 + px2 * 0.34)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px2, Color(ink, 0.86) if on else (UIColors.TEXT if count > 0 else UIColors.MUTED))


## Uma resposta pronta, na voz do atleta. Quebra em quantas linhas precisar; sem dinheiro, diz quanto falta.
class Reply extends TapedButton:
	var words := ""
	var note := ""
	var strong := false
	## A foto que vai junto, na ponta direita.
	var thumb: Texture2D
	var _lines: PackedStringArray = []

	static func make(text_: String, sub: String, go: Callable, first := false) -> Reply:
		var r := Reply.new()
		r.words = text_
		r.note = sub
		r.strong = first
		r.accessibility_name = text_
		r.accessibility_description = sub
		r.pressed.connect(func() -> void:
			go.call())
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		r.resized.connect(r._wrap)
		return r

	func _px() -> int:
		return 20 if AppSettings.only_3d() else 24

	func _font() -> Font:
		return Fonts.cut(660.0, 96.0)

	func _wrap() -> void:
		if size.x < 40.0:
			return
		var room := size.x - 36.0 - (74.0 if thumb != null else 0.0)
		_lines.clear()
		var row := ""
		for word: String in words.split(" "):
			var more := word if row == "" else row + " " + word
			if row != "" and _font().get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, _px()).x > room:
				_lines.append(row)
				row = word
			else:
				row = more
		_lines.append(row)
		var h := 20.0 + _lines.size() * _px() * 1.24 + (float(_px()) if note != "" else 0.0)
		custom_minimum_size.y = maxf(46.0 if AppSettings.only_3d() else 60.0, h)
		queue_redraw()

	func _draw() -> void:
		if size.x < 40.0 or _lines.is_empty():
			return
		var on := _stuck() > 0.0 and not disabled
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color(PLATE, 0.45) if disabled else (UIColors.L_RED if strong else (Color("#3A3A3D") if is_hovered() else PLATE)))
		if on:
			TapeBox.paint(get_canvas_item(), box, (UIColors.L_RED.darkened(0.18) if strong else UIColors.L_RED), 7.0, 0.0, 0.0, true, Vector2(8, 8), _grow)
		var tint := Color(1, 1, 1, 0.45) if disabled else Color.WHITE
		var px := _px()
		var total := _lines.size() * px * 1.24 + (px * 1.0 if note != "" else 0.0)
		var y := (size.y - total) * 0.5 + px * 0.96
		for row: String in _lines:
			draw_string(_font(), Vector2(18, roundf(y)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
			y += px * 1.24
		if thumb != null:
			var t := thumb.get_size()
			var side := minf(size.y - 12.0, 74.0)
			var cut := minf(t.x, t.y)
			draw_texture_rect_region(thumb, Rect2(size.x - side - 8.0, (size.y - side) * 0.5, side, side), Rect2((t.x - cut) * 0.5, (t.y - cut) * (0.5 if t.x > t.y else 0.14), cut, cut))
		if note != "":
			write(note, Rect2(18, y - px * 0.86, size.x - 36, px), px - 4, 520.0, Color("#FF9D7A") if disabled else Color(1, 1, 1, 0.72), HORIZONTAL_ALIGNMENT_LEFT, 92.0)


## Uma mensagem em papel. A minha é tinta escura, à direita; a de lá é papel claro, à esquerda.
class Note extends MarginContainer:
	var label: Label
	var _mine := false

	static func make(text_: String, mine: bool, tight: bool) -> Note:
		var n := Note.new()
		n._mine = mine
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_theme_constant_override(&"margin_top", 3 if tight else 12)
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
		var st := StyleBoxFlat.new()
		var dark := UIColors.TEXT.get_luminance() > 0.5
		st.bg_color = PLATE if mine else (PAPER if dark else Color("#FFFFFF"))
		st.content_margin_left = 16
		st.content_margin_right = 16
		st.content_margin_top = 9
		st.content_margin_bottom = 10
		box.add_theme_stylebox_override(&"panel", st)
		n.add_child(box)
		var l := Label.new()
		l.text = text_
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_override(&"font", Fonts.cut(540.0, 97.0))
		l.add_theme_font_size_override(&"font_size", 21 if AppSettings.only_3d() else 25)
		l.add_theme_color_override(&"font_color", Color.WHITE if mine else INK)
		l.add_theme_constant_override(&"line_spacing", 2)
		box.add_child(l)
		n.label = l
		n.resized.connect(n._fit)
		return n

	## A largura é a da frase, até quatro quintos da coluna.
	func _fit() -> void:
		var most := size.x * (0.72 if size.x > 620.0 else 0.84) - 32.0
		if most < 60.0:
			return
		var px := label.get_theme_font_size(&"font_size")
		var natural := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0
		var long := natural > most
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = most if long else 0.0


## A letra no lugar do rosto (criança, comissão, quem ainda não tem foto).
class Letter extends Control:
	var words := "?"
	var plate := PLATE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), plate)
		PosterLabel.print_line(self, Rect2(size.x * 0.1, 0, size.x * 0.8, size.y), words.to_upper(), roundi(size.y * 0.66), Color.WHITE, 90.0, HORIZONTAL_ALIGNMENT_CENTER)
