@tool
class_name TapeBox
extends StyleBox
## Tira de fita esparadrapo, a que fecha a luva no punho: as duas pontas rasgadas e a trama aparecendo
## de leve. É a marca do que se aperta e de onde se está: vermelha na ação principal e na escolha do
## menu, branca nas escolhas pequenas. Nenhum outro elemento da tela usa fita.
## Desenhada em vetor: nítida em qualquer escala, sem imagem no pacote.

@export var color := Color("#D20A0A")
## Quanto a ponta rasgada entra e sai, em px. Zero = corte reto.
@export var tooth := 7.0
## Maior que zero: só uma tira fina, dessa altura, no pé da caixa (a marca da aba).
@export var strip := 0.0
## Afastamento da tira fina em relação aos lados da caixa.
@export var inset := 0.0
## A trama some nas tiras finas e nos botões desligados.
@export var weave := true
## Quanto a fita passa dos lados da caixa (a da lista do menu começa fora da coluna).
@export var spill := Vector2.ZERO


static func make(c: Color, mx: int, my: int, teeth: float = 7.0) -> TapeBox:
	var b := TapeBox.new()
	b.color = c
	b.tooth = teeth
	b.content_margin_left = mx
	b.content_margin_right = mx
	b.content_margin_top = my
	b.content_margin_bottom = my
	return b


static func mark(c: Color, height: float, side: float, mx: int, my: int) -> TapeBox:
	var b := make(c, mx, my, 3.0)
	b.strip = height
	b.inset = side
	b.weave = false
	return b


func _draw(ci: RID, rect: Rect2) -> void:
	paint(ci, rect, color, tooth, strip, inset, weave, spill)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow_individual(spill.x, 0, spill.y, 0)


## Desenha a fita em qualquer item do canvas. `grow` (0 a 1) é quanto dela já foi colado, da esquerda
## para a direita.
static func paint(ci: RID, rect: Rect2, tint: Color, teeth := 7.0, thin := 0.0, side := 0.0, threads := true, over := Vector2.ZERO, grow := 1.0) -> void:
	var r := Rect2(rect.position.x + side - over.x, rect.position.y, rect.size.x - side * 2.0 + over.x + over.y, rect.size.y)
	if thin > 0.0:
		r.position.y = r.end.y - thin
		r.size.y = thin
	r.size.x *= clampf(grow, 0.0, 1.0)
	if r.size.x < 2.0 or r.size.y < 1.0:
		return
	var t := minf(teeth, minf(r.size.x * 0.2, r.size.y * 0.5))
	var step := clampf(r.size.y / 20.0, 1.5, 3.5)
	var rows := maxi(2, ceili(r.size.y / step))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in rows + 1:
		var y := minf(r.position.y + i * step, r.end.y)
		left.append(Vector2(r.position.x + _tear(i, 3) * t, y))
		right.append(Vector2(r.end.x - _tear(i, 11) * t, y))
	right.reverse()
	var shape := left
	shape.append_array(right)
	RenderingServer.canvas_item_add_polygon(ci, shape, PackedColorArray([tint]))
	if not threads or r.size.y < 24.0:
		return
	# A trama: fios deitados quase invisíveis e a borda de baixo mais escura, onde a fita faz volume.
	var a := r.position.x + t
	var b := r.end.x - t
	var lines := PackedVector2Array()
	var y := r.position.y + 4.0
	while y < r.end.y - 4.0:
		lines.append(Vector2(a, y))
		lines.append(Vector2(b, y))
		y += 6.0
	var light := tint.get_luminance() > 0.5
	RenderingServer.canvas_item_add_multiline(ci, lines, PackedColorArray([Color(0, 0, 0, 0.028) if light else Color(1, 1, 1, 0.045)]), 1.0)
	RenderingServer.canvas_item_add_rect(ci, Rect2(a, r.end.y - 2.0, b - a, 2.0), Color(0, 0, 0, 0.16 if light else 0.22))


## Recorte da ponta, entre 0 e 1: dentes miúdos sobre uma linha que entra e sai devagar, com um ou outro
## fio mais comprido. Sempre o mesmo para a mesma linha: a fita não treme ao redesenhar.
static func _tear(i: int, salt: int) -> float:
	var v := sin(float(i * 37 + salt * 101)) * 43758.5453
	v -= floorf(v)
	var slow := 0.5 + 0.5 * sin(float(i) * 0.47 + salt * 1.7)
	return clampf(0.62 * slow + 0.30 * v + (0.0 if v < 0.86 else -0.5), 0.0, 1.0)
