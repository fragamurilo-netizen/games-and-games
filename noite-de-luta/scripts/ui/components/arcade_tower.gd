extends VBoxContainer
## A torre do Arcade impressa como um card: o chefe no alto, em letra de luta principal, e cada andar abaixo um pouco
## menor. O andar da vez leva a fita; quem já caiu perde tinta e é riscado.
signal chosen(floor: int)

const Arcade := preload("res://scripts/systems/arcade_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
var _floors: Array[Floor] = []


## `room` é a altura que a torre tem para encher.
func _init(run: Arcade, room: float) -> void:
	add_theme_constant_override(&"separation", 0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n: int = run.state.floors.size()
	# Do primeiro andar ao chefe a linha dobra de altura.
	var base := clampf(room / (n * 1.34), 58.0, 84.0)
	for i in range(n - 1, -1, -1):
		var tall := roundf(base * (1.0 + 0.55 * pow(float(i) / maxf(1.0, n - 1.0), 1.6) + (0.45 if i == n - 1 else 0.0)))
		var row := Floor.new().of(run, i, tall)
		row.pressed.connect(func():
			Sfx.click()
			chosen.emit(i))
		_floors.append(row)
		add_child(row)


## O andar da vez, para a tela rolar até ele.
func now() -> Control:
	for f in _floors:
		if f.chosen:
			return f
	return _floors[0]


class Floor extends TapedButton:
	var _n := 0
	var _name := ""
	var _under := ""
	var _beaten := false
	var _boss := false
	var _tall := 60.0
	var _face: Portrait

	func of(run: Arcade, i: int, tall: float) -> Floor:
		var row: Dictionary = run.state.floors[i]
		var f := run.rival(i)
		_n = i + 1
		_tall = tall
		_boss = row.rule == "chefe"
		_beaten = i < int(run.state.floor)
		chosen = i == int(run.state.floor) and not run.state.over
		_name = (f.display_name() if _boss else f.short_name()).to_upper()
		_under = String(row.org) if row.rule == "" or _beaten else I18n.t(Arcade.RULES[row.rule][0])
		custom_minimum_size.y = tall
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		accessibility_name = "%d. %s" % [_n, f.display_name()]
		accessibility_description = I18n.t("Vencido") if _beaten else _under
		_face = Portrait.new()
		_face.cutout = true
		_face.inked = true
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.setup(Portraits.spec_of(Roster.world(), f), 128)
		_face.custom_minimum_size = Vector2.ZERO
		_face.size = Vector2(tall, tall) * 0.96
		_face.modulate.a = 0.4 if _beaten else 1.0
		add_child(_face)
		resized.connect(func():
			_face.position = Vector2(58, size.y - _face.size.y)
			queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		if size.x < 80.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			var tape := Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK)
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(-6, 2), size - Vector2(-12, 4)), tape, 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		elif _n > 1:
			draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), Color(FightPoster.INK, 0.22))
		var full := Color.WHITE if on else FightPoster.INK
		var ink := Color(full, 0.55) if _beaten else full
		var second := Color.WHITE if on else UIColors.L_RED
		var k := _tall / 60.0
		PosterLabel.print_line(self, Rect2(0, 0, 50, size.y), str(_n), roundi(30.0 * minf(k, 1.7)), second if _boss and not _beaten else Color(ink, ink.a * 0.8), 94.0, HORIZONTAL_ALIGNMENT_CENTER)
		var x := 58.0 + _face.size.x + 10.0
		var room := size.x - x - 8.0
		var big := 34.0 * minf(k, 1.9)
		var block := big + 6.0 + 19.0
		var y := (size.y - block) * 0.5
		var wide := PosterLabel.print_line(self, Rect2(x, y, room, big), _name, roundi(big), ink, 106.0)
		write(_under, Rect2(x, y + big + 5.0, room, 20.0), 18, 700.0, (second if _under != "" and not _beaten and (_boss or on) else Color(ink, ink.a * 0.78)), HORIZONTAL_ALIGNMENT_LEFT, 88.0)
		if _beaten:
			TapeBox.paint(get_canvas_item(), Rect2(x - 5.0, y + big * 0.5 - 1.0, wide + 10.0, 4.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
