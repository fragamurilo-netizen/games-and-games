class_name AnswerRow
extends TapedButton
## Uma resposta possível: a escolha em letra de cartaz, a frase inteira embaixo e, em palavras coloridas, o que ela
## mexe. Sem caixa e sem ícone: a fita aparece na que está sendo apertada.

const PAD := 13.0

var title := ""
## O que fica na outra ponta do nome: o preço, "Padrão", o pedido do atleta.
var side := ""
var tint := Color(0, 0, 0, 0)
## [[texto, bom?], ...]: verde sobe, vermelho desce.
var effects: Array = []
var _text := TextParagraph.new()
var _words := ""


static func make(name_: String, said: String, go: Callable, fx: Array = [], end := "", color := Color(0, 0, 0, 0)) -> AnswerRow:
	var r := AnswerRow.new()
	r.title = name_
	r._words = said
	r.effects = fx
	r.side = end
	r.tint = color
	r.accessibility_name = name_ if end == "" else "%s, %s" % [name_, end]
	r.accessibility_description = ". ".join([said] + fx.map(func(e: Array) -> String: return ("+" if e[1] else "−") + I18n.t(String(e[0])))).trim_prefix(". ")
	r._set_words()
	if go.is_valid():
		r.pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		r.focus_mode = Control.FOCUS_NONE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _init() -> void:
	super()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(_measure)


static func _small() -> int:
	return 18 if AppSettings.only_3d() else 21


func _set_words() -> void:
	_text.clear()
	_text.line_spacing = 3.0
	_text.add_string(_words, Fonts.cut(480.0, 94.0), 20 if AppSettings.only_3d() else 23)
	custom_minimum_size.y = 96.0
	_measure()


func _head() -> float:
	return 26.0 if AppSettings.only_3d() else 30.0


## A altura acompanha a frase, que quebra conforme a largura.
func _measure() -> void:
	if size.x < 60.0:
		return
	_text.width = size.x - 16.0
	var tall := PAD * 2.0 + _head()
	if _words != "":
		tall += 5.0 + _text.get_size().y
	if not effects.is_empty():
		tall += 7.0 + _flow(0.0, false)
	tall = ceilf(tall)
	if not is_equal_approx(custom_minimum_size.y, tall):
		custom_minimum_size.y = tall
	queue_redraw()


## Escreve os efeitos um atrás do outro, quebrando a linha. Devolve a altura ocupada.
func _flow(top: float, ink: bool, on := false) -> float:
	var font := Fonts.cut(680.0, 90.0)
	var px := _small()
	var x := 0.0
	var y := top
	for e: Array in effects:
		var words := ("+ " if e[1] else "− ") + I18n.t(String(e[0]))
		var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if x > 0.0 and x + w > size.x - 8.0:
			x = 0.0
			y += px + 7.0
		if ink:
			draw_string(font, Vector2(roundf(x), roundf(y + px)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE if on else UIColors.ink(UIColors.GREEN if e[1] else UIColors.RED))
		x += w + 20.0
	return y - top + px + 5.0


func _draw() -> void:
	if size.x < 60.0:
		return
	var on := _stuck() > 0.0
	if on or is_hovered():
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
	else:
		draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), UIColors.LINE)
	var ink := Color.WHITE if on else UIColors.TEXT
	var room := size.x - 4.0
	var tall := _head()
	if side != "":
		var far := write(side, Rect2(size.x * 0.5, PAD, size.x * 0.5 - 4.0, tall), _small(), 640.0, ink if on else (UIColors.ink(tint) if tint.a > 0.0 else UIColors.MUTED), HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
		room -= far + 16.0
	PosterLabel.print_line(self, Rect2(0, PAD, room, tall), title.to_upper(), roundi(tall * 1.04), ink, 92.0)
	var y := PAD + tall + 5.0
	if _words != "":
		_text.draw(get_canvas_item(), Vector2(0, y), Color(ink, 0.92) if on else Color(UIColors.TEXT, 0.82))
		y += _text.get_size().y
	if not effects.is_empty():
		_flow(y + 4.0, true, on)
