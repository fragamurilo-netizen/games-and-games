class_name PaperTable
extends Control
## Uma tabela impressa no papel: a classificação da temporada, o placar do arcade, a soma dos pontos. O nome vai em letra
## de cartaz, os números alinhados à direita, com um fio fino entre as linhas.

var _title := ""
var _heads: Array = []
var _lines: Array = []
var _ink := FightPoster.INK
var _second := FightPoster.INK
var _mine := -1
var _cut := -1
var _ranked := true
## Duas casas lado a lado: nenhuma coluna pesa mais que a outra.
var _even := false
var _row := 48.0
## Quanto da largura uma coluna pode tomar.
var _most := 0.34
## Posição de cada linha quando há empate; vazio, é a ordem.
var _places: Array = []


## Cada linha é [nome, valor, valor…]; `heads` dá o nome de cada valor.
static func make(title: String, heads: Array, rows: Array, second := UIColors.L_RED) -> PaperTable:
	var t := PaperTable.new()
	t._title = title.to_upper()
	t._heads = heads
	t._lines = rows
	t._second = second
	t.custom_minimum_size.y = t._high() + rows.size() * t._row
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.resized.connect(t.queue_redraw)
	return t


## `mine` leva o traço de fita; o fio grosso vem depois de `cut` linhas (quem passa de fase).
func marks(mine: int, cut := -1) -> PaperTable:
	_mine = mine
	_cut = cut
	return self


func places(list: Array) -> PaperTable:
	_places = list
	return self


## Sem a coluna da posição; a última linha é a soma.
func bill() -> PaperTable:
	_ranked = false
	_cut = _lines.size() - 1
	_row = 40.0
	custom_minimum_size.y = _high() + _lines.size() * _row
	return self


## A altura do cabeçalho; sem título nem nome de coluna, a tabela começa na primeira linha.
func _high() -> float:
	return 44.0 if _title != "" or _heads.any(func(h: Variant) -> bool: return String(h) != "") else 2.0


## Um nome e o que vale para ele (o regulamento): sem posição nem soma, e o valor pode tomar metade da folha.
func facts() -> PaperTable:
	_ranked = false
	_even = true
	_most = 0.66
	_row = 46.0
	custom_minimum_size.y = _high() + _lines.size() * _row
	return self


## Duas casas comparadas: sem posição, sem soma, e a maior de cada linha em tinta cheia.
func versus() -> PaperTable:
	_ranked = false
	_even = true
	return self


func _draw() -> void:
	var w := size.x
	if w < 80.0:
		return
	var n := _heads.size()
	# A coluna cresce com o número mais comprido, para o placar caber inteiro.
	var cols: Array[float] = []
	var used := 0.0
	for k in n:
		var need := PosterLabel.span(String(_heads[k]).to_upper(), 21, w, 84.0)
		for r: Array in _lines:
			need = maxf(need, PosterLabel.span(String(r[k + 1]), 31 if k == n - 1 else 26, w, 94.0))
		cols.append(clampf(need + 20.0, 52.0, w * _most))
		used += cols[k]
	PosterLabel.print_line(self, Rect2(0, 0, w - used, 36), _title, 27, _second, 96.0)
	var x := w - used
	for k in n:
		PosterLabel.print_line(self, Rect2(x, 0, cols[k], 36), String(_heads[k]).to_upper(), 21, Color(_ink, 0.62), 84.0, HORIZONTAL_ALIGNMENT_RIGHT)
		x += cols[k]
	var left := 38.0 if _ranked else 0.0
	var high := _high() - 2.0
	for i in _lines.size():
		var r: Array = _lines[i]
		var y := high + i * _row
		var heavy := i == _cut
		if y > 0.0:
			draw_rect(Rect2(0, y, w, 3.0 if heavy else 1.0), Color(_ink, 0.9 if heavy else 0.22))
		if _ranked:
			PosterLabel.print_line(self, Rect2(0, y, 32, _row), str(_places[i] if not _places.is_empty() else i + 1), 26, Color(_ink, 0.62), 90.0)
		var tall := 33 if _ranked else (30 if heavy else 26)
		var span := PosterLabel.print_line(self, Rect2(left, y, w - used - left - 8.0, _row), String(r[0]).to_upper(), tall, _ink, 100.0)
		if i == _mine:
			TapeBox.paint(get_canvas_item(), Rect2(left, y + _row - 9.0, span, 5), UIColors.L_RED, 2.0, 0.0, 0.0, false)
		x = w - used
		for k in n:
			var strong := k == n - 1 or _even
			PosterLabel.print_line(self, Rect2(x, y, cols[k], _row), String(r[k + 1]), (31 if _ranked or heavy else 27) if strong else 26, _ink if strong else Color(_ink, 0.72), 94.0, HORIZONTAL_ALIGNMENT_RIGHT)
			x += cols[k]
