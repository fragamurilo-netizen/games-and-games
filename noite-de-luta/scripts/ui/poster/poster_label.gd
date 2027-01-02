@tool
class_name PosterLabel
extends Control
## Uma linha de cartaz: a letra mantém a altura e muda de largura até encher a linha, como nos cartazes de
## luta impressos em tipos de madeira. Nome comprido aperta, nome curto alarga; só quando nem a letra mais
## estreita cabe é que o tamanho cai. Recebe o texto já traduzido.

## Altura da maiúscula da Archivo, em fração do corpo.
const CAP := 0.686

@export var text := "":
	set(v):
		text = v
		queue_redraw()
@export var px := 64:
	set(v):
		px = v
		update_minimum_size()
		queue_redraw()
@export var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()
## Até onde a letra pode alargar (62 a 125). Com `most` baixo ela para antes do fim da linha.
@export var most := 125.0
@export var align := HORIZONTAL_ALIGNMENT_LEFT
## Folga acima e abaixo da maiúscula, em fração do corpo (os acentos moram nela).
@export var air := 0.25


static func make(words: String, height: int, tint := Color(0, 0, 0, 0), widest := 125.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> PosterLabel:
	var l := PosterLabel.new()
	l.text = words
	l.px = height
	l.color = tint if tint.a > 0.0 else UIColors.TEXT
	l.most = widest
	l.align = side
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _get_minimum_size() -> Vector2:
	return Vector2(0, roundi(px * (CAP + air)))


func _draw() -> void:
	if text != "":
		print_line(self, Rect2(Vector2.ZERO, size), text.to_upper(), px, color, most, align)


## Quanto a linha ocupa quando escrita em `room` px.
static func span(words: String, height: int, room: float, widest := 125.0) -> float:
	return minf(room, Fonts.poster(words, height, room, widest).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x)


## Escreve a linha dentro de `box`, centrada na altura pela maiúscula. Devolve a largura ocupada.
static func print_line(ci: CanvasItem, box: Rect2, words: String, height: int, tint: Color, widest := 125.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	if box.size.x < 4.0 or words == "":
		return 0.0
	var font := Fonts.poster(words, height, box.size.x, widest)
	var at := height
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, at).x
	if w > box.size.x:
		at = maxi(9, floori(height * box.size.x / w))
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, at).x
	var x := box.position.x
	if side == HORIZONTAL_ALIGNMENT_CENTER:
		x += (box.size.x - w) * 0.5
	elif side == HORIZONTAL_ALIGNMENT_RIGHT:
		x += box.size.x - w
	var base := box.position.y + box.size.y * 0.5 + at * CAP * 0.5
	ci.draw_string(font, Vector2(roundf(x), roundf(base)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, at, tint)
	return w
