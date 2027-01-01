class_name NewsClip
extends PanelContainer
## Recorte de jornal: a manchete da semana em papel rasgado, com a foto de quem é notícia impressa ao lado.

var _paper: ShaderMaterial


static func of_story(w: GameWorld, story: Dictionary, go: Callable) -> NewsClip:
	var c := NewsClip.new()
	c._build(w, story, go)
	return c


func _init() -> void:
	_paper = ShaderMaterial.new()
	_paper.shader = FightPoster.SHEET
	_paper.set_shader_parameter(&"paper", Color("#DDD9D0"))
	_paper.set_shader_parameter(&"torn", Vector4(7, 8, 6, 10))
	var bare := StyleBoxEmpty.new()
	add_theme_stylebox_override(&"panel", bare)


func _build(w: GameWorld, story: Dictionary, go: Callable) -> void:
	var sheet := Control.new()
	sheet.material = _paper
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(func(): sheet.draw_rect(Rect2(Vector2.ZERO, sheet.size), Color.WHITE))
	sheet.resized.connect(func():
		_paper.set_shader_parameter(&"extent", sheet.size)
		sheet.queue_redraw())
	add_child(sheet)
	var people: Array[Fighter] = preload("res://scripts/ui/components/combate_photo.gd").subjects(w, story)
	var h := UIKit.hbox(8)
	var texts := UIKit.vbox(4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kind := UIKit.label(Combate.kind_name(String(story.get("k", ""))), "Small")
	kind.add_theme_color_override(&"font_color", Color("#5A5750"))
	texts.add_child(kind)
	var head := UIKit.label(String(story.get("t", "")), "", true)
	head.add_theme_font_override(&"font", Fonts.cut(880.0, 72.0))
	head.add_theme_font_size_override(&"font_size", 29)
	head.add_theme_constant_override(&"line_spacing", -3)
	head.add_theme_color_override(&"font_color", FightPoster.INK)
	head.max_lines_visible = 4
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(head)
	var column := UIKit.margin(texts, 22, 16, 0, 18)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(column)
	if not people.is_empty():
		var face := Portrait.new()
		face.cutout = true
		face.inked = true
		face.setup(Portraits.spec_of(w, people[0]), 150)
		face.custom_minimum_size = Vector2(150, 150)
		face.size_flags_vertical = Control.SIZE_SHRINK_END
		var photo := UIKit.margin(face, 0, 10, 14, 7)
		photo.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(photo)
	UIKit._ignore_mouse(h)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.name = "Tap"
	tap.accessibility_name = I18n.t(String(story.get("t", "")))
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
