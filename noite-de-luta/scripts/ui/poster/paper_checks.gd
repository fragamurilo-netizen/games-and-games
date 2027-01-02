class_name PaperChecks
extends Control
## Objetivos impressos no papel, com o quadradinho de cada um. O cumprido leva o risco de caneta vermelha.

const ROW := 46.0

var _title := ""
var _second := UIColors.L_RED
## [[texto, cumprido, agora mesmo], ...]
var _list: Array = []
var _pen := 1.0


static func make(title: String, list: Array, second := UIColors.L_RED) -> PaperChecks:
	var c := PaperChecks.new()
	c._title = title.to_upper()
	c._list = list
	c._second = second
	c.custom_minimum_size.y = 42.0 + list.size() * ROW
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.accessibility_name = title + ": " + ", ".join(list.map(func(r: Array) -> String: return String(r[0])))
	c.resized.connect(c.queue_redraw)
	if list.any(func(r: Array) -> bool: return r.size() > 2 and r[2]):
		c._pen = 0.0
		c.ready.connect(c._write)
	return c


## O risco é feito na frente do jogador quando o objetivo acabou de cair.
func _write() -> void:
	if not Anim.on():
		_pen = 1.0
		queue_redraw()
		return
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	tw.tween_method(func(v: float):
		_pen = v
		queue_redraw(), 0.0, 1.0, 0.35)


## O risco de quem confere uma lista, com o lado comprido mais grosso. `grow` vai de 0 a 1.
static func tick(ci: CanvasItem, box: Rect2, tint: Color, grow := 1.0) -> void:
	var p := [box.position + box.size * Vector2(0.02, 0.50), box.position + box.size * Vector2(0.38, 0.92), box.position + box.size * Vector2(1.22, -0.22)]
	var first := clampf(grow / 0.35, 0.0, 1.0)
	var second := clampf((grow - 0.35) / 0.65, 0.0, 1.0)
	var w := box.size.y * 0.24
	if first > 0.0:
		ci.draw_line(p[0], (p[0] as Vector2).lerp(p[1], first), tint, w, true)
	if second > 0.0:
		ci.draw_circle(p[1], w * 0.5, tint)
		ci.draw_line(p[1], (p[1] as Vector2).lerp(p[2], second), tint, w, true)


func _draw() -> void:
	PosterLabel.print_line(self, Rect2(0, 0, size.x, 34), _title, 27, _second, 96.0)
	for i in _list.size():
		var r: Array = _list[i]
		var y := 42.0 + i * ROW
		draw_rect(Rect2(0, y, size.x, 1.0), Color(FightPoster.INK, 0.22))
		var box := Rect2(2, y + (ROW - 22.0) * 0.5, 22, 22)
		draw_rect(box, Color(FightPoster.INK, 0.9), false, 3.0)
		PosterLabel.print_line(self, Rect2(40, y, size.x - 40, ROW), String(r[0]).to_upper(), 28, FightPoster.INK, 92.0)
		if r[1]:
			tick(self, box, UIColors.L_RED, _pen if r.size() > 2 and r[2] else 1.0)
