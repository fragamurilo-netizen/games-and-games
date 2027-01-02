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
var _face: Control
## O que a estrela de seguir toma da ponta direita.
var _tail := 0.0


static func of(w: GameWorld, f: Fighter, go := Callable()) -> PaperRow:
	var r := _blank(f.short_name(), f.display_name(), go)
	(r._face as Portrait).setup(Portraits.spec_of(w, f), 128)
	r._face.custom_minimum_size = Vector2.ZERO
	return r


## O lugar sem dono (um cinturão vago): a silhueta e o que escrever no lugar do nome.
static func nobody(words: String, go := Callable()) -> PaperRow:
	var r := _blank(words, words, go)
	(r._face as Portrait).nobody()
	return r


## Só letra: um reinado de antes do jogo, uma noite sem luta principal.
static func plain(words: String, go := Callable()) -> PaperRow:
	return _blank(words, words, go, false)


## Uma ficha de fora da carreira, com o rosto já montado por quem chama.
static func known(words: String, face: Portrait, go := Callable()) -> PaperRow:
	var r := _blank(words, words, go, false)
	r._wear(face)
	return r


## Uma casa: o logo no lugar do rosto.
static func house(club: Team, go := Callable()) -> PaperRow:
	var r := _blank(club.name, club.name, go, false)
	var badge := TeamBadge.new()
	badge.team = club
	r._wear(badge)
	return r


func _wear(face: Control) -> void:
	_face = face
	if face is Portrait:
		(face as Portrait).cutout = true
		(face as Portrait).inked = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = Vector2.ZERO
	add_child(face)
	resized.connect(_seat)


static func _blank(words: String, spoken: String, go: Callable, faced := true) -> PaperRow:
	var r := PaperRow.new()
	r.title = words
	r.accessibility_name = spoken
	r.custom_minimum_size.y = tall()
	if faced:
		r._wear(Portrait.new())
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


## Uma estrela na ponta para seguir a pessoa sem abrir a ficha. `turn` troca e devolve o estado novo.
func star(on: bool, turn: Callable) -> PaperRow:
	var s := Star.new()
	s.of(on, accessibility_name, turn)
	_tail = 62.0 if AppSettings.only_3d() else 70.0
	s.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	s.offset_left = -_tail
	add_child(s)
	for change: Signal in [focus_entered, focus_exited, button_down, button_up]:
		change.connect(s.queue_redraw)
	return self


func _init() -> void:
	super()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _seat() -> void:
	var tall := 0.95 if _face is Portrait else 0.74
	_face.size = Vector2(size.y, size.y) * tall
	_face.position = Vector2(_start(), (size.y - _face.size.y) * (1.0 if _face is Portrait else 0.5))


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
	var x := _face.position.x + _face.size.x + 12.0 if _face != null else maxf(_start() + 4.0, 8.0)
	var stop := size.x - _tail
	var room := stop - x - 10.0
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
		var end := stop - far - 6.0
		var high := 14.0 if level < 0.0 or low != "" else 24.0
		PosterLabel.print_line(self, Rect2(end, high * k, far, 30.0 * k), side.to_upper(), roundi(27 * k), ink, 90.0, HORIZONTAL_ALIGNMENT_RIGHT)
		write(low, Rect2(end, (46.0 if level >= 0.0 else 52.0) * k, far, 22.0 * k), maxi(15, roundi(18 * k)), 640.0, soft, HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
		if level >= 0.0:
			draw_rect(Rect2(end, 69.0 * k, far, 7.0 * k), Color(ink, 0.22))
			draw_rect(Rect2(end, 69.0 * k, far * level, 7.0 * k), ink if level >= 0.7 or on else UIColors.L_RED)
	var span := PosterLabel.print_line(self, Rect2(x, 11.0 * k, room, 38.0 * k), title.to_upper(), roundi(37 * k), ink, 104.0)
	if mine and not on:
		TapeBox.paint(get_canvas_item(), Rect2(x, 47.0 * k, span, 5.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
	var heavy := 700.0 if loud else 640.0
	write(clip(under, 16, heavy, 90.0, room), Rect2(x, 54.0 * k, room, 22.0 * k), maxi(15, roundi(19 * k)), heavy, soft if not loud or on else Color("#A30808"), HORIZONTAL_ALIGNMENT_LEFT, 90.0)


## A estrela: cheia quando a pessoa é seguida.
class Star extends TapedButton:
	var _on := false

	func of(on: bool, who: String, turn: Callable) -> void:
		_on = on
		name = "Star"
		size_flags_horizontal = Control.SIZE_FILL
		accessibility_name = "%s %s" % [I18n.t("Deixar de seguir") if on else I18n.t("Seguir"), who]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func():
			Sfx.click()
			_on = bool(turn.call())
			accessibility_name = "%s %s" % [I18n.t("Deixar de seguir") if _on else I18n.t("Seguir"), who]
			queue_redraw())

	func _draw() -> void:
		var hot := has_focus(true) or is_pressed()
		if hot or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(3, 6), size - Vector2(6, 12)), UIColors.L_RED if hot else Color("#CBC2AE"), 5.0, 0.0, 0.0, hot)
		var row := get_parent() as PaperRow
		var ink := Color.WHITE if hot or (row != null and row._stuck() > 0.0) else FightPoster.INK
		var mid := size * 0.5 + Vector2(0, 1)
		var far := minf(size.x, size.y) * 0.21
		var points := PackedVector2Array()
		for i in 11:
			points.append(mid + Vector2.from_angle(-PI * 0.5 + PI * 0.2 * i) * (far if i % 2 == 0 else far * 0.45))
		if _on:
			draw_colored_polygon(points.slice(0, 10), ink)
		else:
			draw_polyline(points, Color(ink, 0.75), 2.0, true)
