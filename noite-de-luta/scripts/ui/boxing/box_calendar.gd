extends GridContainer
## As semanas do camp impressas na folha: a sessão de cada uma e, embaixo, quanto o corpo carrega até ali. Tocar numa
## semana troca a sessão dela.
signal tapped(index: int)

const TAGS := {"base": "Base", "tech": "Técnica", "spar": "Sparring", "rest": "Descarga"}
const Me := preload("res://scripts/ui/boxing/box_calendar.gd")


## `now` é a semana escolhida; -1 imprime só para ler.
static func make(sessions: Array, now: int) -> GridContainer:
	var g := Me.new()
	g.columns = 5 if sessions.size() == 5 else (6 if HubKit.wide() and sessions.size() == 12 else 4)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override(&"h_separation", 6)
	g.add_theme_constant_override(&"v_separation", 6)
	for i in sessions.size():
		var cell := Week.new().of(i, sessions[i], now >= 0)
		cell.chosen = i == now
		cell.pressed.connect(func():
			Sfx.play("tab", -6.0)
			g.emit_signal(&"tapped", i))
		g.add_child(cell)
	return g


class Week extends TapedButton:
	var _n := 0
	var _tag := ""
	var _load := 0.0
	var _kg := ""

	func of(index: int, item: Dictionary, live: bool) -> Week:
		_n = index + 1
		_tag = I18n.t(String(TAGS[item.key]))
		_load = clampf(float(item.load) / 100.0, 0.0, 1.0)
		_kg = ("%.1f kg" % float(item.kg)).replace(".", ",")
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 92
		accessibility_name = I18n.t("Semana %d") % _n + ": " + _tag
		accessibility_description = "%s, %d%%" % [_kg, roundi(_load * 100.0)]
		if not live:
			focus_mode = Control.FOCUS_NONE
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK), 4.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		var ink := Color.WHITE if on else FightPoster.INK
		var room := size.x - 16.0
		write(str(_n), Rect2(8, 6, room * 0.4, 20), 18, 700.0, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 90.0)
		write(_kg, Rect2(8 + room * 0.3, 6, room * 0.7, 20), 17, 600.0, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 82.0)
		PosterLabel.print_line(self, Rect2(8, 28, room, 32), _tag.to_upper(), 29, ink, 96.0)
		draw_rect(Rect2(8, size.y - 18, room, 8), Color(ink, 0.2))
		draw_rect(Rect2(8, size.y - 18, room * _load, 8), ink if _load < 0.65 or on else UIColors.L_RED)
