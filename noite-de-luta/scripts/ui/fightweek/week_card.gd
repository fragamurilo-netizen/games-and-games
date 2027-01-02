extends Control
## O que ficou da cena: a manchete, o que mudou de verdade, a marca e o próximo compromisso da semana.
signal go(next: bool)

const RED := Color("#D20A0A")
const PAPER := Color("#ECEAE4")
const INK := Color(0.040, 0.042, 0.050, 0.95)
const GREEN := Color("#3CCB7F")

var step_name := ""
var head := ""
var news := ""
var rows: Array = [] ## [[nome, valor, bom?], ...]
var mark := 0.0
var best := 0.0
var unit := ""
var record := false
var stamp := "" ## carimbo da coleção: "Caderno 14/216"
var next_name := ""
var touch := true
var pad := false
var _t := 0.0
var _cells: Array = []
var _down := -1
var _bold := Fonts.cut(900.0, 70.0)
var _mid := Fonts.ui(750, 84)
var _text := Fonts.ui(600, 92)


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func step(delta: float) -> void:
	_t += delta
	queue_redraw()


## Segundos têm décimo; ponto é número inteiro.
func _say_mark(v: float) -> String:
	return (Fmt.dec(v, 1) if unit.strip_edges() == "s" else Fmt.thousands(roundi(v))) + unit


func k() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)


func _take(i: int) -> void:
	if _t < 0.4:
		return
	AudioManager.click()
	go.emit(i == 0 and next_name != "")


func _hit(at: Vector2) -> int:
	for i in _cells.size():
		if (_cells[i] as Rect2).grow(6.0).has_point(at):
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT):
		touch = e is InputEventScreenTouch
		if e.pressed:
			_down = _hit(e.position)
		else:
			if _down >= 0 and _hit(e.position) == _down:
				_take(_down)
			_down = -1
		accept_event()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.has_modal():
		return
	var i := -1
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ENTER, KEY_SPACE, KEY_E, KEY_KP_ENTER]:
			i = 0
		elif e.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
			i = 1
		touch = false
		pad = false
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_A:
			i = 0
		elif e.button_index == JOY_BUTTON_B:
			i = 1
		touch = false
		pad = true
	if i >= 0:
		_take(i)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var s := k()
	var tall := size.y > size.x
	var w := size.x - 32.0 * s if tall else minf(size.x * 0.44, 500.0 * s)
	var side := 24.0 * s
	var inner := w - side * 2.0
	var px := roundi((21.0 if tall else 19.0) * s)
	var told := _text.get_multiline_string_size(news, HORIZONTAL_ALIGNMENT_LEFT, inner, px, 5).y if news != "" else 0.0
	var line := (36.0 if tall else 32.0) * s
	var h := 104.0 * s + told + (14.0 * s if told > 0.0 else 0.0) + line * rows.size() + (58.0 * s if mark > 0.0 else 0.0) + (34.0 * s if stamp != "" else 0.0) + 18.0 * s + 54.0 * s + (54.0 * s if next_name != "" else 0.0) + 14.0 * s
	var slide := 1.0 - pow(1.0 - clampf(_t / 0.28, 0.0, 1.0), 3.0)
	var x := 16.0 * s if tall else size.x - (w + 28.0 * s) * slide
	var y := size.y - (h + 26.0 * s) * slide if tall else maxf(12.0 * s, (size.y - h) * 0.5)
	draw_rect(Rect2(x, y, w, h), INK)
	draw_rect(Rect2(x, y, w, 5.0 * s), RED)
	var at := y + 34.0 * s
	draw_string(_mid, Vector2(x + side, at), step_name, HORIZONTAL_ALIGNMENT_LEFT, inner, roundi(18.0 * s), Color(1, 1, 1, 0.66))
	PosterLabel.print_line(self, Rect2(x + side, at + 8.0 * s, inner, 52.0 * s), head.to_upper(), roundi(50.0 * s), Color.WHITE, 105.0)
	at += 70.0 * s
	if told > 0.0:
		draw_multiline_string(_text, Vector2(x + side, at + _text.get_ascent(px)), news, HORIZONTAL_ALIGNMENT_LEFT, inner, px, 5, Color(1, 1, 1, 0.92))
		at += told + 14.0 * s
	for i in rows.size():
		var r: Array = rows[i]
		var a := clampf((_t - 0.35 - 0.10 * i) / 0.25, 0.0, 1.0)
		draw_rect(Rect2(x + side, at + line - 2.0 * s, inner, 1.0), Color(1, 1, 1, 0.14))
		draw_string(_text, Vector2(x + side, at + line * 0.68), String(r[0]), HORIZONTAL_ALIGNMENT_LEFT, inner * 0.66, roundi(19.0 * s), Color(1, 1, 1, 0.86 * a))
		draw_string(_bold, Vector2(x + side, at + line * 0.70), String(r[1]), HORIZONTAL_ALIGNMENT_RIGHT, inner, roundi(22.0 * s), Color(GREEN if bool(r[2]) else Color("#FF6F61"), a))
		at += line
	if mark > 0.0:
		var grow := smoothstep(0.5, 1.3, _t)
		var now := mark * grow
		draw_string(_bold, Vector2(x + side, at + 42.0 * s), _say_mark(now), HORIZONTAL_ALIGNMENT_LEFT, inner, roundi(42.0 * s), Color.WHITE)
		if record and _t > 1.3:
			var box := Rect2(x + w - side - 190.0 * s, at + 9.0 * s, 190.0 * s, 38.0 * s)
			var pop := 1.0 + 0.4 * (1.0 - smoothstep(1.3, 1.5, _t))
			draw_set_transform(box.get_center(), -0.045, Vector2(pop, pop))
			draw_rect(Rect2(-box.size * 0.5, box.size), Color(RED, 0.95), false, 3.0 * s)
			PosterLabel.print_line(self, Rect2(-box.size * 0.5 + Vector2(8.0 * s, 0), box.size - Vector2(16.0 * s, 0)), I18n.t("Novo recorde").to_upper(), roundi(25.0 * s), RED.lightened(0.15), 100.0, HORIZONTAL_ALIGNMENT_CENTER)
			draw_set_transform(Vector2.ZERO)
		elif best > 0.0 and not record:
			draw_string(_mid, Vector2(x + side, at + 38.0 * s), I18n.t("Recorde %s") % _say_mark(best), HORIZONTAL_ALIGNMENT_RIGHT, inner, roundi(19.0 * s), Color(1, 1, 1, 0.6))
		at += 58.0 * s
	if stamp != "":
		draw_string(_mid, Vector2(x + side, at + 22.0 * s), stamp, HORIZONTAL_ALIGNMENT_LEFT, inner, roundi(19.0 * s), Color("#F2C14E"))
		at += 34.0 * s
	at += 18.0 * s
	_cells.clear()
	for i in (2 if next_name != "" else 1):
		var first := i == 0 and next_name != ""
		var box := Rect2(x + side, at, inner, (50.0 if first else 46.0) * s)
		_cells.append(box)
		if first or next_name == "":
			TapeBox.paint(get_canvas_item(), box, RED.darkened(0.2) if _down == i else RED, 7.0 * s)
		else:
			draw_rect(box, Color(1, 1, 1, 0.16 if _down == i else 0.08))
		var words := next_name if first else (I18n.t("Voltar") if next_name == "" else I18n.t("Depois"))
		PosterLabel.print_line(self, Rect2(box.position + Vector2(18.0 * s, 0), box.size - Vector2(36.0 * s, 0)), words.to_upper(), roundi((26.0 if first or next_name == "" else 21.0) * s), Color.WHITE, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
		at += box.size.y + 8.0 * s


## Um toque só na tela sem próximo compromisso fecha o cartão.
func only_back() -> bool:
	return next_name == ""
