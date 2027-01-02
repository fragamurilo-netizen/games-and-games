class_name PaperStrip
extends Control
## Uma tira de papel com uma palavra em tipo de madeira e uma linha impressa em cima e outra embaixo. Abre as telas que
## não são de uma luta nem de um atleta: a temporada, uma liga, um contrato.

var headline := ""
## Em cima, esquerda e direita. Embaixo, esquerda, meio e direita.
var over: Array = ["", ""]
var foot: Array = ["", "", ""]
var second := Color("#B5100F")

var _type: Control
## A altura em que as linhas foram medidas, quando a tira é mais baixa que ela.
var _tall := 0.0


static func make(words: String, high: Array, low: Array, look := {}) -> PaperStrip:
	var p := PaperStrip.new()
	p.headline = words
	p.over = high
	p.foot = low
	if not look.is_empty():
		p.second = FightPoster.inks(look)["second"]
	# Sem a linha de baixo, a tira fecha logo depois da palavra.
	if low.all(func(x: String) -> bool: return x == ""):
		p._tall = p.custom_minimum_size.y
		p.custom_minimum_size.y = roundf(p._tall * 0.8)
	p.accessibility_name = ", ".join(([words] + high + low).filter(func(x: String) -> bool: return x != ""))
	return p


## A tira inteira vira botão.
func open(go: Callable) -> PaperStrip:
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "CoverOverlay"
	tap.accessibility_name = accessibility_name
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
	return self


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 196 if AppSettings.only_3d() else 178
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"torn", Vector4(0, 7, 0, 9))
	material = m
	_type = Control.new()
	_type.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_type.draw.connect(_print)
	add_child(_type)
	resized.connect(func():
		m.set_shader_parameter(&"extent", size)
		queue_redraw()
		_type.queue_redraw())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _print() -> void:
	var h := size.y / 0.8 if _tall > 0.0 else size.y
	var pad := 20.0
	var room := size.x - pad * 2.0
	var line := h * 0.145
	_line(Rect2(pad, h * 0.10, room * (1.0 if over[1] == "" else 0.6), line), over[0], line * 1.12, FightPoster.INK, 92.0)
	_line(Rect2(pad + room * 0.5, h * 0.10, room * 0.5, line), over[1], line * 1.0, second, 84.0, HORIZONTAL_ALIGNMENT_RIGHT)
	# Com a tela larga a palavra não vira faixa: para onde a letra mais larga acaba.
	var accent := _accented(headline)
	_line(Rect2(pad, h * (0.29 if accent else 0.26), room, h * 0.46), headline, h * (0.52 if accent else 0.62), FightPoster.INK, 118.0)
	var alone: bool = foot[1] == "" and foot[2] == ""
	_line(Rect2(pad, h * 0.75, room * (1.0 if alone else 0.45), line), foot[0], line * 1.04, FightPoster.INK, 80.0)
	_line(Rect2(pad + room * 0.32, h * 0.75, room * 0.36, line), foot[1], line * 1.04, second, 76.0, HORIZONTAL_ALIGNMENT_CENTER)
	_line(Rect2(pad + room * 0.5, h * 0.75, room * 0.5, line), foot[2], line * 1.04, FightPoster.INK, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)


## Com acento na maiúscula (ou cifrão), a palavra encolhe um pouco para ele não bater na linha de cima.
static func _accented(words: String) -> bool:
	for ch in words.to_upper():
		if ch in "$ÁÀÂÃÄÅÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÝŠŽČŘĚŇŤĎŁŃŚŹŻ":
			return true
	return false


func _line(box: Rect2, words: Variant, px: float, tint: Color, widest: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if String(words) != "":
		PosterLabel.print_line(_type, box, String(words).to_upper(), maxi(11, roundi(px)), tint, widest, side)
