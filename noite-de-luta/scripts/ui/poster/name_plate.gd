class_name NamePlate
extends PosterLabel
## O nome do atleta numa lista, em letra de cartaz. A fita cobre o nome quando a linha está apertada ou escolhida,
## a mesma marca do cartaz e do menu.

var _tap: BaseButton


static func of(words: String, height: int, widest := 100.0) -> NamePlate:
	var l := NamePlate.new()
	l.text = words
	l.px = height
	l.color = UIColors.TEXT
	l.most = widest
	l.air = 0.42
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A linha que este nome representa.
func watch(tap: BaseButton) -> void:
	_tap = tap
	for s: Signal in [tap.focus_entered, tap.focus_exited, tap.mouse_entered, tap.mouse_exited, tap.button_down, tap.button_up, tap.toggled]:
		s.connect(func(_v: Variant = null): queue_redraw())


func _draw() -> void:
	if text == "":
		return
	var words := text.to_upper()
	# Em lista de marcar, a fita branca fica em quem está marcado; a vermelha é só de onde se está.
	var marked := _tap != null and _tap.toggle_mode and _tap.button_pressed
	var on := _tap != null and not marked and (_tap.has_focus(true) or _tap.button_pressed or _tap.is_pressed())
	if on or marked or (_tap != null and _tap.is_hovered()):
		var wide := span(words, px, size.x, most)
		var tint := UIColors.TEXT if marked else (UIColors.L_RED if on else TapedButton.HOVER)
		TapeBox.paint(get_canvas_item(), Rect2(-10, 1, minf(wide + 20.0, size.x + 14.0), size.y - 2.0), tint, 6.0, 0.0, 0.0, on or marked)
	print_line(self, Rect2(Vector2.ZERO, size), words, px, UIColors.BG if marked else (Color.WHITE if on else color), most, align)
