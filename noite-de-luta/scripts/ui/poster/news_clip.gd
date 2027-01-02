class_name NewsClip
extends PanelContainer
## Recorte de jornal: a manchete da semana em papel rasgado, com a foto de quem é notícia impressa ao lado.

var _paper: ShaderMaterial


static func of_story(w: GameWorld, story: Dictionary, go: Callable) -> NewsClip:
	var c := NewsClip.new()
	var people: Array[Fighter] = Newspaper.subjects(w, story)
	c._build(w, String(story.get("t", "")), "", people[0] if not people.is_empty() else null, go)
	return c


## Recorte de uma reportagem sobre alguém: a manchete, o começo do texto e a foto.
static func of_words(w: GameWorld, f: Fighter, headline: String, lead: String, go: Callable) -> NewsClip:
	var c := NewsClip.new()
	c._build(w, headline, lead, f, go)
	return c


## Bilhete: o recado inteiro em papel, com quem manda no pé. Não se aperta.
static func letter(title: String, text: String, from: String) -> NewsClip:
	var c := NewsClip.new()
	c._build(null, title, text, null, Callable())
	var texts := c.find_child("Words", true, false) as VBoxContainer
	for i in 2:
		var words := texts.get_child(i) as Label
		words.max_lines_visible = -1
		# Com reticências o texto não pede altura, e o bilhete saía em branco.
		words.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	(texts.get_child(1) as Label).theme_type_variation = &"Body"
	texts.add_theme_constant_override(&"separation", 14)
	var sign_ := UIKit.label(from, "Section")
	sign_.add_theme_color_override(&"font_color", FightPoster.INK)
	sign_.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	texts.add_child(sign_)
	return c


func _init() -> void:
	_paper = ShaderMaterial.new()
	_paper.shader = FightPoster.SHEET
	_paper.set_shader_parameter(&"paper", Newspaper.PAPER)
	_paper.set_shader_parameter(&"torn", Vector4(7, 8, 6, 10))
	var bare := StyleBoxEmpty.new()
	add_theme_stylebox_override(&"panel", bare)


func _build(w: GameWorld, headline: String, lead: String, who: Fighter, go: Callable) -> void:
	var sheet := Control.new()
	sheet.material = _paper
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(func(): sheet.draw_rect(Rect2(Vector2.ZERO, sheet.size), Color.WHITE))
	sheet.resized.connect(func():
		_paper.set_shader_parameter(&"extent", sheet.size)
		sheet.queue_redraw())
	add_child(sheet)
	var h := UIKit.hbox(8)
	var texts := UIKit.vbox(4)
	texts.name = "Words"
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := UIKit.label(headline, "", true)
	head.add_theme_font_override(&"font", Fonts.cut(880.0, 72.0))
	head.add_theme_font_size_override(&"font_size", 29)
	head.add_theme_constant_override(&"line_spacing", -3)
	head.add_theme_color_override(&"font_color", FightPoster.INK)
	head.max_lines_visible = 4
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(head)
	if lead != "":
		var body := UIKit.label(lead, "Small", true)
		body.add_theme_color_override(&"font_color", Color("#3F3C37"))
		body.max_lines_visible = 3
		body.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		texts.add_child(body)
	var column := UIKit.margin(texts, 22, 16, 0 if who != null else 20, 18)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(column)
	if who != null:
		var face := Portrait.new()
		face.cutout = true
		face.inked = true
		face.setup(Portraits.spec_of(w, who), 150)
		face.custom_minimum_size = Vector2(150, 150)
		face.size_flags_vertical = Control.SIZE_SHRINK_END
		var photo := UIKit.margin(face, 0, 10, 14, 7)
		photo.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(photo)
	UIKit._ignore_mouse(h)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	if not go.is_valid():
		return
	var tap := Button.new()
	tap.theme_type_variation = "CoverOverlay"
	tap.name = "Tap"
	tap.accessibility_name = I18n.t(headline)
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
