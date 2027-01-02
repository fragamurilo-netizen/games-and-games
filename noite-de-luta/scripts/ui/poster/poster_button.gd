class_name PosterButton
extends TapedButton
## Uma linha do menu em letra de cartaz. A escolhida ganha a fita vermelha, colada da esquerda para a direita;
## não há outro sinal de seleção (sem contorno, sem seta). Serve ao dedo, ao teclado e ao controle.

var title := "":
	set(v):
		title = v
		accessibility_name = v
		queue_redraw()
var px := 64:
	set(v):
		px = v
		_fit_height()
		queue_redraw()
## Até onde a letra alarga para encher a linha.
var most := 125.0
var ink := UIColors.D_TEXT
var tape := UIColors.L_RED
## Quanto a fita passa da coluna para os lados.
var spill := Vector2(14, 14)
## Folga acima e abaixo da maiúscula, em fração do corpo.
var air := 0.36:
	set(v):
		air = v
		_fit_height()


static func make(words: String, height: int, go: Callable, first := false) -> PosterButton:
	var b := PosterButton.new()
	b.title = words
	b.px = height
	b.chosen = first
	if go.is_valid():
		b.pressed.connect(func():
			Sfx.click()
			go.call())
	return b


func _init() -> void:
	super()
	_fit_height()


## Largura natural da linha na letra mais estreita: é ela que reparte dois nomes na mesma linha.
func natural_width() -> float:
	return Fonts.cut(900.0, Fonts.NARROW).get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## O Button calcula a própria altura mínima pelo texto dele, que aqui é vazio.
func _fit_height() -> void:
	custom_minimum_size.y = roundi(px * (PosterLabel.CAP + air))


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	if _stuck() > 0.0:
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), tape.darkened(0.16) if is_pressed() else tape, clampf(size.y * 0.13, 4.0, 11.0), 0.0, 0.0, true, spill, _grow)
	var tint := Color(ink, 0.36) if disabled else (Color.WHITE if _grow > 0.0 else ink)
	PosterLabel.print_line(self, Rect2(Vector2.ZERO, size), title.to_upper(), px, tint, most)
