extends GridContainer
## As semanas do camp impressas na folha: o trabalho de cada uma, as que já foram riscadas e quanto cansaço o corpo leva
## até ali. Tocar numa semana que ainda não veio escolhe ela.
signal tapped(index: int)

const Me := preload("res://scripts/ui/boxing/life/week_sheet.gd")
const Kit := preload("res://scripts/ui/boxing/life/kit.gd")


## `loads` é o cansaço no fim de cada semana (0 a 100); `now` é a semana escolhida.
static func make(camp: Dictionary, loads: Array, now: int) -> GridContainer:
	var g := Me.new()
	var n := int(camp.weeks)
	g.columns = n if n <= 5 else (6 if HubKit.wide() and n > 8 else (4 if n > 6 or n == 4 else 3))
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override(&"h_separation", 6)
	g.add_theme_constant_override(&"v_separation", 4)
	for i in n:
		var cell := Week.new().of(i, String(camp.plan[i]), float(loads[i]), i < int(camp.done), i == int(camp.done))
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
	var _past := false
	var _today := false

	func of(index: int, kind: String, tired: float, past: bool, today: bool) -> Week:
		_n = index + 1
		_tag = I18n.t(String(Kit.CAMP[kind]))
		_load = clampf(tired / 100.0, 0.0, 1.0)
		_past = past
		_today = today
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 78 if AppSettings.only_3d() else 92
		accessibility_name = I18n.t("Semana %d") % _n + ": " + _tag
		if past:
			focus_mode = Control.FOCUS_NONE
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK), 4.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		var ink := Color.WHITE if on else (Color(FightPoster.INK, 0.42) if _past else FightPoster.INK)
		var room := size.x - 16.0
		write(I18n.t("Esta semana") if _today else str(_n), Rect2(8, 5, room, 20), 17, 700.0, Color(ink, 0.9 if _today else 0.66), HORIZONTAL_ALIGNMENT_LEFT, 84.0)
		var tall := size.y - 60.0
		var span := PosterLabel.print_line(self, Rect2(8, 26, room, tall), _tag.to_upper(), roundi(tall * 0.94), ink, 96.0)
		if _past:
			draw_line(Vector2(6, 26 + tall * 0.5), Vector2(12 + span, 26 + tall * 0.46), Color(FightPoster.INK, 0.55), 3.0, true)
		draw_rect(Rect2(8, size.y - 17, room, 7), Color(ink, 0.2))
		draw_rect(Rect2(8, size.y - 17, room * _load, 7), ink if _load < 0.55 or on else UIColors.L_RED)
