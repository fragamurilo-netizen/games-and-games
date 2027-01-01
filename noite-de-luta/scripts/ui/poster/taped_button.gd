class_name TapedButton
extends Button
## O que se aperta com letra impressa e sem caixa: a fita aparece, colada da esquerda para a direita, na linha
## tocada ou escolhida. É a base das linhas do menu, dos ajustes e do programa.

const HOVER := Color("#2B2B2D")

## Escolhida: fica com a fita mesmo sem foco (no computador uma lista sempre tem uma linha escolhida).
var chosen := false:
	set(v):
		if chosen != v:
			chosen = v
			_stick()
var _grow := 0.0
var _tw: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var bare := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, bare)
	resized.connect(queue_redraw)
	focus_entered.connect(_stick)
	focus_exited.connect(_stick)
	button_down.connect(_stick)
	button_up.connect(_stick)


func _taped() -> bool:
	return chosen or has_focus(true) or button_pressed or is_pressed()


func _stick() -> void:
	var goal := 1.0 if _taped() else 0.0
	if _tw != null:
		_tw.kill()
	if not is_inside_tree() or not Anim.on() or goal < _grow:
		_grow = goal
		queue_redraw()
		return
	if is_equal_approx(_grow, goal):
		queue_redraw()
		return
	_tw = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tw.tween_method(func(v: float):
		_grow = v
		queue_redraw(), _grow, goal, 0.13)


## Quanto da fita já foi colado (0 a 1), para o `_draw` de quem herda.
func _stuck() -> float:
	if _taped() and _grow <= 0.0 and (_tw == null or not _tw.is_valid()):
		_grow = 1.0
	return _grow


## Escreve apertando a letra até caber: primeiro a largura, depois o tamanho. Devolve a largura ocupada.
func write(words: String, box: Rect2, px: int, weight: float, tint: Color, side := HORIZONTAL_ALIGNMENT_LEFT, widest := 100.0) -> float:
	var font: Font
	var w := 0.0
	for wide: float in [widest, widest * 0.88, widest * 0.76, 66.0]:
		font = Fonts.cut(weight, wide)
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if w <= box.size.x:
			break
	while w > box.size.x and px > 13:
		px -= 1
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := box.position.x
	if side == HORIZONTAL_ALIGNMENT_CENTER:
		x += (box.size.x - w) * 0.5
	elif side == HORIZONTAL_ALIGNMENT_RIGHT:
		x += box.size.x - w
	draw_string(font, Vector2(roundf(x), roundf(box.get_center().y + px * PosterLabel.CAP * 0.5)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return w


## Corta a frase na palavra que ainda cabe, já com a letra apertada que `write` pode usar.
static func clip(words: String, px: int, weight: float, widest: float, room: float) -> String:
	var font := Fonts.cut(weight, maxf(66.0, widest * 0.76))
	if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
		return words
	var parts := words.split(" ")
	while parts.size() > 1:
		parts.resize(parts.size() - 1)
		var less := " ".join(parts).trim_suffix(",").trim_suffix(" ·") + "…"
		if font.get_string_size(less, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
			return less
	return words
