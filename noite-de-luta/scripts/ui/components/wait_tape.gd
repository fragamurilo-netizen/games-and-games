class_name WaitTape
extends Control
## Espera: a fita vermelha vai sendo colada da esquerda para a direita, no ritmo que essa mesma espera levou
## da última vez neste aparelho. Perto do fim ela desacelera e só completa quando acaba.

var expect := 900.0
## De 0 a 1 quando quem espera sabe o quanto já andou; negativo segue o relógio.
var fixed := -1.0
var _t0 := Time.get_ticks_msec()


static func make(ms: float) -> WaitTape:
	var t := WaitTape.new()
	t.expect = maxf(ms, 200.0)
	return t


func _init() -> void:
	custom_minimum_size = Vector2(0, 20)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var k := float(Time.get_ticks_msec() - _t0) / expect
	var p := k * 0.86 if k < 1.0 else 0.86 + 0.12 * (1.0 - exp(-(k - 1.0) * 1.2))
	if fixed >= 0.0:
		p = clampf(fixed, 0.0, 1.0)
	draw_rect(Rect2(0, size.y - 3, size.x, 3), Color(UIColors.TEXT, 0.16))
	TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(maxf(14.0, size.x * p), size.y)), UIColors.L_RED, 5.0, 0.0, 0.0, false)


## O miolo de uma tela de espera: a frase em letra de cartaz, a fita e, se houver, uma linha de apoio.
static func board(words: String, hint: String, ms: float, width: float) -> VBoxContainer:
	var v := UIKit.vbox(14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.custom_minimum_size.x = width
	var line := PosterLabel.make(words, clampi(roundi(width * 0.15), 52, 104), UIColors.D_TEXT, 104.0)
	line.name = "Frase"
	v.add_child(line)
	v.add_child(make(ms))
	if hint != "":
		var h := UIKit.colored(hint, UIColors.D_MUTED, "Meta", true)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(h)
	return v
