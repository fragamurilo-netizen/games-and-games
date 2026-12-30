extends Control
## A chave do mata-mata: uma coluna por fase, com as linhas que ligam uma luta à seguinte.
## Cada confronto é um botão, então a chave funciona com o dedo, o mouse e o controle.
signal chosen(match: Dictionary)

const Cup := preload("res://scripts/systems/cup_run.gd")
const GOLD := Color("#FFCF4A")
const HEAD := 34.0
var _run: Cup
var _pick := {}
var _wide := 0.0
var _cells: Array = []


func _init(run: Cup, width: float, pick: Dictionary) -> void:
	_run = run
	_pick = pick
	_wide = width
	var first: int = run.state.cards.size() / 2
	var line := clampf((UILayout.viewport.y - 330.0) / first, 74.0, 112.0) if UILayout.is_landscape() else 78.0
	custom_minimum_size = Vector2(width, HEAD + first * line)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total := run.stage_total()
	var gap := 14.0 if width < 700 else 34.0
	var cw := (width - gap * (total - 1)) / total
	for s in total:
		var count := first >> s
		var column := []
		var step := (custom_minimum_size.y - HEAD) / count
		for i in count:
			var known: bool = s < run.state.stages.size()
			var m: Dictionary = run.state.stages[s][i] if known else {}
			var box := Rect2(s * (cw + gap), HEAD + step * (i + 0.5) - 33.0, cw, 66.0)
			column.append(box)
			var b := Button.new()
			for mode: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
				b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
			b.position = box.position
			b.size = box.size
			b.disabled = m.is_empty()
			b.focus_mode = Control.FOCUS_NONE if m.is_empty() else Control.FOCUS_ALL
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if not m.is_empty():
				b.accessibility_name = "%s × %s" % [run.fighter(m.a).short_name(), run.fighter(m.b).short_name()]
			b.draw.connect(_draw_match.bind(b, m))
			for change: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
				change.connect(b.queue_redraw)
			b.pressed.connect(func():
				Sfx.play("tab", -6.0)
				chosen.emit(m))
			add_child(b)
		_cells.append(column)


func _draw() -> void:
	var font := Fonts.ui(640, 88)
	for s in _cells.size():
		var column: Array = _cells[s]
		var head: Rect2 = column[0]
		var on := s == _run.stage() and not _run.finished()
		var px := 19
		var text := _run.stage_name(s).to_upper()
		while px > 13 and font.get_string_size(text, 0, -1, px).x > head.size.x:
			px -= 1
		draw_string(font, Vector2(head.position.x, 22), text, 0, head.size.x, px, GOLD if on else UIColors.MUTED)
		if s == 0:
			continue
		for i in column.size():
			var to: Rect2 = column[i]
			var x := to.position.x
			for k in 2:
				var from: Rect2 = _cells[s - 1][i * 2 + k]
				var bend := (from.end.x + x) * 0.5
				draw_polyline(PackedVector2Array([Vector2(from.end.x, from.get_center().y), Vector2(bend, from.get_center().y),
					Vector2(bend, to.get_center().y), Vector2(x, to.get_center().y)]), Color(1, 1, 1, 0.28), 2.0)


func _draw_match(b: Button, m: Dictionary) -> void:
	var s := b.size
	var picked: bool = not m.is_empty() and m == _pick
	var lit := b.is_hovered() or b.has_focus()
	b.draw_rect(Rect2(Vector2.ZERO, s), Color("#2D323C") if lit or picked else Color("#171A21"))
	if picked:
		b.draw_rect(Rect2(0, 0, 5, s.y), Color("#EF1934"))
	b.draw_line(Vector2(6, s.y * 0.5), Vector2(s.x - 6, s.y * 0.5), Color(1, 1, 1, 0.13), 1.0)
	if m.is_empty():
		return
	var font := Fonts.condensed(700)
	for k in 2:
		var i: int = m.a if k == 0 else m.b
		var won: bool = m.has("w") and int(m.w) == i
		var lost: bool = m.has("w") and not won
		var color := GOLD if won else (Color("#8A8F9A") if lost else Color.WHITE)
		var y := s.y * (0.25 + 0.5 * k) + 8.0
		var mine: bool = i == _run.state.me
		if mine:
			b.draw_rect(Rect2(8, y - 14, 5, 15), Color("#EF1934"))
		b.draw_string(font, Vector2(19, y), _run.fighter(i).short_name().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, s.x - 24, 22, color)
