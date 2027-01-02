class_name DuelTable
extends Control
## Os dois atletas medidos lado a lado, como na ficha da transmissão: o assunto no meio e os valores nas pontas. O que é
## disputa ganha um cabo de guerra nas cores dos córneres; o que é só fato (base, estilo) fica em letra.

const CORNERS := [Color("#D20A0A"), Color("#1F55B4")]

## [[assunto, valor do vermelho, valor do azul, força do vermelho, força do azul], ...]. As forças são opcionais.
var rows: Array = []
var names: Array = ["", ""]


static func make(red: String, blue: String, list: Array) -> DuelTable:
	var t := DuelTable.new()
	t.names = [red, blue]
	t.rows = list
	t.custom_minimum_size.y = t._head() + list.size() * t._row()
	return t


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _head() -> float:
	return 58.0 if names[0] != "" else 0.0


func _row() -> float:
	return 46.0 if AppSettings.only_3d() else 54.0


func _draw() -> void:
	var s := size
	if s.x < 80.0:
		return
	var y := _head()
	if y > 0.0:
		var half := s.x * 0.5 - 18.0
		for i in 2:
			draw_rect(Rect2(0.0 if i == 0 else s.x - 14.0, y * 0.5 - 7.0, 14, 14), CORNERS[i])
			PosterLabel.print_line(self, Rect2(24.0 if i == 0 else s.x * 0.5 + 18.0, 0, half - 24.0, y), String(names[i]).to_upper(), 38, UIColors.TEXT, 104.0, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	for r: Array in rows:
		_line(r, y)
		y += _row()


func _line(r: Array, y: float) -> void:
	var s := size
	var h := _row()
	var pulls := r.size() > 4
	var a := float(r[3]) if pulls else 0.0
	var b := float(r[4]) if pulls else 0.0
	# Número é curto e sai em letra de cartaz; frase ganha mais espaço e letra menor.
	var long := maxi(String(r[1]).length(), String(r[2]).length()) > 7
	var end := s.x * (0.34 if long else 0.22)
	for i in 2:
		var weak := pulls and (a < b if i == 0 else b < a)
		var tint := UIColors.MUTED if weak else UIColors.TEXT
		var box := Rect2(0.0 if i == 0 else s.x - end, y, end, h)
		var side := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		if long:
			_words(String(r[i + 1]), box, 22, 720.0, tint, side)
		else:
			PosterLabel.print_line(self, box, String(r[i + 1]), 30, tint, 104.0, side)
	var mid := Rect2(end + 12.0, y, s.x - end * 2.0 - 24.0, h)
	if not pulls:
		_words(String(r[0]), mid, 20, 560.0, UIColors.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_words(String(r[0]), Rect2(mid.position.x, y, mid.size.x, h * 0.62), 20, 600.0, UIColors.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	# A diferença puxa a emenda das duas cores para um lado.
	var total := maxf(1.0, a + b)
	var cut := clampf(0.5 + (a - b) / total * 2.2, 0.08, 0.92)
	var bar := Rect2(mid.position.x, roundf(y + h * 0.70), mid.size.x, 5.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * cut) - 2.0, bar.size.y)), CORNERS[0])
	draw_rect(Rect2(Vector2(bar.position.x + roundf(bar.size.x * cut) + 2.0, bar.position.y), Vector2(bar.size.x - roundf(bar.size.x * cut) - 2.0, bar.size.y)), CORNERS[1])


func _words(words: String, box: Rect2, px: int, weight: float, tint: Color, side: HorizontalAlignment) -> void:
	var font: Font
	var w := 0.0
	for wide: float in [96.0, 86.0, 76.0, 66.0]:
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
