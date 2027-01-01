extends Control
## Fim do treino: a nota em palavras de ginásio, o que pesou nela e as habilidades subindo na hora.
signal closed

const RED := Color("#D20A0A")
const INK := Color(0.045, 0.048, 0.056, 0.94)

var title := ""
var verdict := ""
var parts: Array = []
var gains: Array = [] ## [[nome, antes, depois], ...]
var note := ""
var touch := true
var pad := false
var _t := 0.0
var _go := Rect2()
var _down := false
var _bold := Fonts.cut(900.0, 68.0)
var _mid := Fonts.ui(700, 80)
var _text := Fonts.ui(600, 88)


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func step(delta: float) -> void:
	_t += delta
	queue_redraw()


func k() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)


func _done() -> void:
	if _t > 0.45:
		AudioManager.click()
		closed.emit()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT):
		if e.pressed:
			_down = _go.grow(12).has_point(e.position)
		elif _down and _go.grow(12).has_point(e.position):
			_done()
		accept_event()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var ok := false
	if e is InputEventKey and e.pressed and not e.echo:
		ok = e.keycode in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER, KEY_ESCAPE]
	elif e is InputEventJoypadButton and e.pressed:
		ok = e.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]
	if ok:
		_done()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var s := k()
	var tall := size.y > size.x
	var w := size.x - 40 * s if tall else minf(size.x * 0.44, 470 * s)
	var rows := gains.size()
	var h := (122 + 32 * parts.size() + 46 * rows + (30 if note != "" else 0) + 78) * s
	var slide := 1.0 - pow(1.0 - clampf(_t / 0.30, 0.0, 1.0), 3.0)
	var x := 20 * s if tall else size.x - (w + 30 * s) * slide
	var y := size.y - (h + 26 * s) * slide if tall else (size.y - h) * 0.5
	draw_rect(Rect2(x, y, w, h), INK)
	draw_rect(Rect2(x, y, w, 5 * s), RED)
	var side := 24 * s
	draw_string(_text, Vector2(x + side, y + 36 * s), title, HORIZONTAL_ALIGNMENT_LEFT, w - side * 2, roundi(19 * s), Color(1, 1, 1, 0.7))
	var big := verdict.to_upper()
	draw_string(_bold, Vector2(x + side, y + 80 * s), big, HORIZONTAL_ALIGNMENT_LEFT, -1, UfcTv.fit(_bold, big, roundi(43 * s), w - side * 2), Color.WHITE)
	var at := y + 108 * s
	for i in parts.size():
		var p: Array = parts[i]
		var grow := clampf((_t - 0.25 - 0.12 * i) / 0.5, 0.0, 1.0)
		draw_string(_text, Vector2(x + side, at + 15 * s), String(p[0]), HORIZONTAL_ALIGNMENT_LEFT, w * 0.36, roundi(18 * s), Color(1, 1, 1, 0.86))
		var bar := Rect2(x + side + w * 0.36, at + 4 * s, w * 0.64 - side * 2, 10 * s)
		draw_rect(bar, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(p[1]) * grow, bar.size.y)), Color.WHITE)
		at += 32 * s
	at += 10 * s
	for i in rows:
		var g: Array = gains[i]
		var grow := smoothstep(0.0, 1.0, clampf((_t - 0.75 - 0.18 * i) / 0.8, 0.0, 1.0))
		var was := float(g[1])
		var now := lerpf(was, float(g[2]), grow)
		draw_string(_mid, Vector2(x + side, at + 18 * s), String(g[0]), HORIZONTAL_ALIGNMENT_LEFT, w * 0.7, roundi(20 * s), Color.WHITE)
		var up := floorf(now) > floorf(was)
		draw_string(_bold, Vector2(x + side, at + 19 * s), str(int(floorf(now))), HORIZONTAL_ALIGNMENT_RIGHT, w - side * 2, roundi(25 * s), Color("#3CCB7F") if up else Color.WHITE)
		# A barra mostra o caminho até o próximo ponto: o que já havia e o que este treino somou.
		var bar := Rect2(x + side, at + 27 * s, w - side * 2, 7 * s)
		draw_rect(bar, Color(1, 1, 1, 0.16))
		var old := fposmod(was, 1.0) if not up else 0.0
		var part := fposmod(now, 1.0) if now < 99.99 else 1.0
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * old, bar.size.y)), Color(1, 1, 1, 0.55))
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * old, 0), Vector2(bar.size.x * maxf(0.0, part - old), bar.size.y)), Color("#3CCB7F"))
		at += 46 * s
	if note != "":
		draw_string(_text, Vector2(x + side, at + 17 * s), note, HORIZONTAL_ALIGNMENT_LEFT, w - side * 2, roundi(18 * s), Color(1, 1, 1, 0.8))
		at += 30 * s
	_go = Rect2(x + side, y + h - 66 * s, w - side * 2, 48 * s)
	draw_rect(_go, RED.darkened(0.2) if _down else RED)
	var label := I18n.t("Continuar").to_upper()
	draw_string(_bold, Vector2(_go.position.x, _go.get_center().y + 9 * s), label, HORIZONTAL_ALIGNMENT_CENTER, _go.size.x, roundi(25 * s), Color.WHITE)
