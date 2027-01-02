class_name PaperRow
extends TapedButton
## Uma pessoa numa folha impressa: o número, o rosto em tinta, o nome em letra de cartaz com uma linha de apoio e, na
## outra ponta, até dois valores (a bolsa e os rounds, o preço, a data) ou uma régua (o corpo com que se chega lá).

## A posição, à esquerda.
var lead := ""
var title := ""
var under := ""
var side := ""
var low := ""
## O apoio decide alguma coisa (um cinturão em jogo, uma defesa obrigatória): sai na segunda tinta.
var loud := false
## A régua embaixo do primeiro valor, de 0 a 1. Negativa, não tem.
var level := -1.0
## O atleta do jogador leva o traço de fita embaixo do nome.
var mine := false
var _face: Portrait


static func of(w: GameWorld, f: Fighter, go := Callable()) -> PaperRow:
	var r := _blank(f.short_name(), f.display_name(), go)
	r._face.setup(Portraits.spec_of(w, f), 128)
	r._face.custom_minimum_size = Vector2.ZERO
	return r


## O lugar sem dono (um cinturão vago): a silhueta e o que escrever no lugar do nome.
static func nobody(words: String, go := Callable()) -> PaperRow:
	var r := _blank(words, words, go)
	r._face.nobody()
	return r


static func _blank(words: String, spoken: String, go: Callable) -> PaperRow:
	var r := PaperRow.new()
	r.title = words
	r.accessibility_name = spoken
	r.custom_minimum_size.y = tall()
	r._face = Portrait.new()
	r._face.cutout = true
	r._face.inked = true
	r._face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(r._face)
	r.resized.connect(r._seat)
	if go.is_valid():
		r.pressed.connect(func():
			Sfx.click()
			go.call())
	else:
		r.focus_mode = Control.FOCUS_NONE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Dedo pede altura; mouse, teclado e controle não.
static func tall() -> int:
	return 70 if AppSettings.only_3d() else 88


func _init() -> void:
	super()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _seat() -> void:
	_face.size = Vector2(size.y, size.y) * 0.95
	_face.position = Vector2(_start(), size.y - _face.size.y)


func _start() -> float:
	return 4.0 if lead == "" else 8.0 + 44.0 * size.y / 88.0


func _draw() -> void:
	if size.x < 80.0:
		return
	accessibility_description = ", ".join([under, side, low].filter(func(t: String) -> bool: return t != ""))
	var on := _stuck() > 0.0
	if on or is_hovered():
		# Quem está escolhido fica em preto; o vermelho é de quem está sendo apertado ou tem o foco.
		var tape := Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK)
		TapeBox.paint(get_canvas_item(), Rect2(Vector2(-6, 2), size - Vector2(-12, 4)), tape, 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
	else:
		draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), Color(FightPoster.INK, 0.22))
	var k := size.y / 88.0
	var ink := Color.WHITE if on else FightPoster.INK
	var soft := Color(ink, 0.75)
	if lead != "":
		PosterLabel.print_line(self, Rect2(4, 0, 42.0 * k, size.y), lead, roundi(34 * k), soft, 88.0, HORIZONTAL_ALIGNMENT_CENTER)
	var x := _face.position.x + _face.size.x + 12.0
	var room := size.x - x - 10.0
	if side != "" or low != "" or level >= 0.0:
		var far := 0.0
		if side != "":
			far = PosterLabel.span(side.to_upper(), roundi(27 * k), size.x * 0.34, 90.0)
		if low != "":
			far = maxf(far, Fonts.cut(640.0, 90.0).get_string_size(low, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, roundi(18 * k))).x)
		if level >= 0.0:
			far = maxf(far, 148.0 * k)
		far = minf(far + 2.0, size.x * 0.34)
		room -= far + 14.0
		var end := size.x - far - 6.0
		var high := 14.0 if level < 0.0 or low != "" else 24.0
		PosterLabel.print_line(self, Rect2(end, high * k, far, 30.0 * k), side.to_upper(), roundi(27 * k), ink, 90.0, HORIZONTAL_ALIGNMENT_RIGHT)
		write(low, Rect2(end, (46.0 if level >= 0.0 else 52.0) * k, far, 22.0 * k), maxi(15, roundi(18 * k)), 640.0, soft, HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
		if level >= 0.0:
			draw_rect(Rect2(end, 69.0 * k, far, 7.0 * k), Color(ink, 0.22))
			draw_rect(Rect2(end, 69.0 * k, far * level, 7.0 * k), ink if level >= 0.7 or on else UIColors.L_RED)
	var span := PosterLabel.print_line(self, Rect2(x, 11.0 * k, room, 38.0 * k), title.to_upper(), roundi(37 * k), ink, 104.0)
	if mine and not on:
		TapeBox.paint(get_canvas_item(), Rect2(x, 47.0 * k, span, 5.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
	write(under, Rect2(x, 54.0 * k, room, 22.0 * k), maxi(15, roundi(19 * k)), 700.0 if loud else 640.0, soft if not loud or on else Color("#A30808"), HORIZONTAL_ALIGNMENT_LEFT, 90.0)
