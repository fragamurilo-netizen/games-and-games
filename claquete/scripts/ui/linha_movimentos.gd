class_name LinhaMovimentos
extends Control
## Os movimentos do cinema em faixas ao longo do tempo, uma pista por região. Clicar escolhe.

const COR := {"norte": Color("338ced"), "latina": Color("00a888"), "europa": Color("d28e05"), "leste": Color("9887ef"), "asia": Color("e24d8b"), "sul": Color("e76624"), "africa": Color("0aac23")}
const ALT := 21.0
const ESQ := 150.0

var lista := []
var ate := 2026
var sel := ""
var clique := Callable()
var _pistas := []        ## [região, linha, movimento]
var _regioes := []       ## [região, primeira linha, quantas]
var _sobre := -1


static func novo(lista_: Array, ano: int, sel_: String, clique_: Callable) -> LinhaMovimentos:
	var l := LinhaMovimentos.new()
	l.lista = lista_
	l.ate = ano
	l.sel = sel_
	l.clique = clique_
	l.resized.connect(l._arruma)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


## Distribui em linhas pela largura de verdade: a barra e o nome dela precisam caber sem encostar na vizinha.
func _arruma() -> void:
	_pistas.clear()
	_regioes.clear()
	var y := 0
	for r in Banco.movimentos.regioes:
		var fins := []
		for x in lista.filter(func(q): return q.regiao == r):
			var a := _x(int(x.de))
			var fim := _x(mini(int(x.ate), ate) + 1)
			var w := Ui.forte.get_string_size(x.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var tx := a + 6
			var ini := a
			if w + 10 >= fim - a:
				tx = fim + 5
				if tx + w > size.x:
					tx = a - w - 5
					ini = tx
				else: fim = tx + w
			var k := 0
			while k < fins.size() and fins[k] > ini - 8: k += 1
			if k == fins.size(): fins.append(fim)
			else: fins[k] = fim
			_pistas.append([r, y + k, x, tx])
		if fins.is_empty(): continue
		_regioes.append([r, y, fins.size()])
		y += fins.size()
	custom_minimum_size = Vector2(500, y * ALT + _regioes.size() * 5 + 26)
	queue_redraw()


func _x(ano: float) -> float:
	return ESQ + (ano - 1910.0) / float(maxi(ate, 1935) + 1 - 1910) * (size.x - ESQ - 6)


func _y(linha: int) -> float:
	var s := 0
	for r in _regioes: if linha >= r[1]: s += 1
	return linha * ALT + (s - 1) * 5.0


func _caixa(p: Array) -> Rect2:
	var a := _x(int(p[2].de))
	return Rect2(a, _y(p[1]) + 2, maxf(8.0, _x(mini(int(p[2].ate), ate) + 1) - a), ALT - 4)


func _draw() -> void:
	var base := size.y - 22
	for d in range(1910, maxi(ate, 1935) + 1, 10):
		draw_line(Vector2(_x(d), 0), Vector2(_x(d), base), Ui.LINHA, 1)
		draw_string(Ui.texto, Vector2(_x(d) + 3, size.y - 5), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.CINZA)
	for r in _regioes:
		var y := _y(r[1])
		draw_string(Ui.forte, Vector2(0, y + 15), Banco.movimentos.regioes[r[0]], HORIZONTAL_ALIGNMENT_LEFT, ESQ - 8, 13, Ui.legivel(COR[r[0]].lightened(0.3)))
		if y > 1: draw_line(Vector2(0, y - 2), Vector2(size.x, y - 2), Ui.LINHA, 1)
	for i in _pistas.size():
		var p: Array = _pistas[i]
		var q := _caixa(p)
		var c: Color = COR[p[0]]
		var on: bool = p[2].id == sel
		draw_style_box(Ui.caixa(c if on else c.darkened(0.45 if i != _sobre else 0.2), 3, 0, Ui.TINTA if on else Color.TRANSPARENT), q)
		draw_string(Ui.forte, Vector2(p[3], q.position.y + 13), p[2].nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.CLARO if p[3] > q.position.x and p[3] < q.end.x else Ui.TINTA if on or i == _sobre else Ui.CINZA)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var a := _sobre
		_sobre = _em(e.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _sobre >= 0 else CURSOR_ARROW
		if a != _sobre: queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _em(e.position)
		if i >= 0 and clique.is_valid(): clique.call(_pistas[i][2].id)


func _em(p: Vector2) -> int:
	for i in _pistas.size():
		var q := _caixa(_pistas[i])
		q.size.x = maxf(q.size.x, 130.0)
		if q.has_point(p): return i
	return -1


func _notification(o: int) -> void:
	if o == NOTIFICATION_MOUSE_EXIT and _sobre >= 0:
		_sobre = -1
		queue_redraw()
