extends Control
## Letra de cartaz (4.21.0): o nome ocupa a caixa inteira, deitado, em pé, letra por letra na
## vertical ou repetido como textura de fundo.

enum Way { FLAT, RISE, FALL, TOWER, WALL }
const CAP := 0.72

var value := ""
var face: Font
var ink := Color.WHITE
var way: Way = Way.FLAT
var plate := Color.TRANSPARENT
var edge := Color.TRANSPARENT


static func make(text: String, font: Font, box: Rect2, color: Color, direction := Way.FLAT) -> Control:
	var t := new() as Control
	t.name = "NightType"
	t.value = text.to_upper()
	t.face = font
	t.ink = color
	t.way = direction
	t.position = box.position
	t.size = box.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _draw() -> void:
	if value.is_empty() or size.x < 4.0 or size.y < 4.0:
		return
	if plate.a > 0.0:
		var bite := size.y * 0.16
		draw_colored_polygon(PackedVector2Array([Vector2(-bite, -bite), Vector2(size.x + bite * 2.0, -bite * 0.4),
			Vector2(size.x + bite, size.y + bite), Vector2(-bite * 2.0, size.y + bite * 0.5)]), plate)
	match way:
		Way.FLAT:
			_line(value, Rect2(Vector2.ZERO, size), 0.0)
		Way.RISE:
			_line(value, Rect2(0, 0, size.y, size.x), -PI * 0.5, Vector2(0, size.y))
		Way.FALL:
			_line(value, Rect2(0, 0, size.y, size.x), PI * 0.5, Vector2(size.x, 0))
		Way.TOWER:
			var step := size.y / maxf(1.0, value.length())
			for i in value.length():
				_line(value[i], Rect2(0, step * i + step * 0.10, size.x, step * 0.80), 0.0, Vector2.ZERO, 1.7)
		Way.WALL:
			var rows := 7
			var tall := size.y / rows
			for i in rows:
				var off := -size.x * (0.05 + 0.32 * float(i % 3))
				for k in 3:
					_line(value, Rect2(off + size.x * 0.86 * k, tall * i + tall * 0.10, size.x * 0.82, tall * 0.80), 0.0)


## Encaixa a palavra na caixa: a altura manda e a largura aperta ou abre a letra até o limite.
func _line(text: String, box: Rect2, turn: float, origin := Vector2.ZERO, open := 1.22) -> void:
	# Tamanho de letra perto do que vai para a tela: letra grande encolhida sumia nas linhas pequenas.
	var px := clampi(roundi(box.size.y / CAP), 10, 160)
	var wide := maxf(1.0, face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var ky := box.size.y / (px * CAP)
	var kx := minf(box.size.x / wide, ky * open)
	# Nome comprido abaixa antes de virar um risco ilegível.
	ky = minf(ky, kx * 1.9)
	var at := box.position + Vector2((box.size.x - wide * kx) * 0.5, (box.size.y + px * CAP * ky) * 0.5)
	draw_set_transform_matrix(Transform2D(turn, origin) * Transform2D(0.0, Vector2(kx, ky), 0.0, at))
	if edge.a > 0.0:
		draw_string_outline(face, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(3, px / 11), edge)
	draw_string(face, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	draw_set_transform_matrix(Transform2D.IDENTITY)
