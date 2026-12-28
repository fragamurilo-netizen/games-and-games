class_name Grafico
extends Control
## Gráficos do jogo, com leitura ao passar o mouse: linhas, colunas, dispersão e radar.
## As oito cores de série foram conferidas para daltonismo sobre o fundo dos painéis; a ordem é fixa.

const SERIE := [Color("338ced"), Color("e76624"), Color("00a888"), Color("d28e05"), Color("e24d8b"), Color("0aac23"), Color("9887ef"), Color("eb6263")]
const RAMPA := [Color("1757ac"), Color("257de0"), Color("519ced"), Color("84b9f3"), Color("cce3fd")]
const GRADE := Color("2c3443")

var tipo := "linha"
var series := []           ## [{nome, v, cor}]; linha e pontos: v = [[x, y], ...]; colunas e radar: v = [y, ...]
var op := {}
var _a := Rect2()          ## área do desenho
var _fx: Callable
var _fy: Callable


static func _novo(tipo_: String, series_: Array, op_: Dictionary) -> Grafico:
	var g := Grafico.new()
	g.tipo = tipo_
	g.op = op_
	for i in series_.size():
		var s: Dictionary = series_[i]
		if not s.has("cor"): s.cor = SERIE[i % 8]
		g.series.append(s)
	g._fy = op_.get("fmt", func(v): return _num(v))
	g._fx = op_.get("fmt_x", func(v): return str(int(v)))
	g.custom_minimum_size = Vector2(op_.get("larg", 160), op_.get("alt", 160))
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_exited.connect(g.queue_redraw)
	if op_.has("acao"): g.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return g


## op: fmt, fmt_x, alt, marca (x com linha vertical), min, max, area
static func linha(series_: Array, op_ := {}) -> Control:
	var g := _novo("linha", series_, op_)
	return Ui.coluna([legenda(g.series), g], 4) if series_.size() > 1 else g


## v: valores; op: rotulos, fmt, alt, cor
static func colunas(v: Array, op_ := {}) -> Grafico:
	return _novo("colunas", [{"nome": "", "v": v, "cor": op_.get("cor", SERIE[0])}], op_)


## itens de cada série: [x, y, texto, dado]. op: nome_x, nome_y, fmt, fmt_x, acao(dado)
static func pontos(series_: Array, op_ := {}) -> Control:
	var g := _novo("pontos", series_, op_)
	return Ui.coluna([legenda(g.series), g], 4) if series_.size() > 1 else g


## Mapa de calor: v = [[valor por coluna] por linha]; op: linhas, colunas (nomes), fmt, nome (px do nome da linha), acao([linha, coluna]).
static func calor(v: Array, op_ := {}) -> Grafico:
	op_.alt = op_.get("alt", 26.0 * v.size() + 26.0)
	return _novo("calor", [{"nome": "", "v": v}], op_)


## eixos: nomes; cada série traz v de 0 a 100 na mesma ordem.
static func radar(eixos: Array, series_: Array, op_ := {}) -> Grafico:
	op_.eixos = eixos
	return _novo("radar", series_, op_)


static func legenda(series_: Array) -> Control:
	var l := Ui.fluxo([], 14)
	for s in series_:
		var q := ColorRect.new()
		q.color = s.cor
		q.custom_minimum_size = Vector2(12, 12)
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(Ui.linha([q, Ui.rot(s.nome, 13, Ui.CINZA)], 6))
	return l


## Barras deitadas com nome e valor: [nome, valor, (cor), (ação)].
static func barras(itens: Array, op_ := {}) -> VBoxContainer:
	var c := Ui.coluna([], op_.get("sep", 5))
	var topo := 0.0
	for i in itens: topo = maxf(topo, absf(float(i[1])))
	if op_.has("max"): topo = op_.max
	var fmt: Callable = op_.get("fmt", func(v): return _num(v))
	for i in itens:
		var b := Control.new()
		b.custom_minimum_size = Vector2(40, 14)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Ui.cresce(b)
		var cor: Color = i[2] if i.size() > 2 and i[2] is Color else SERIE[0]
		var k := absf(float(i[1])) / maxf(topo, 0.0001)
		b.draw.connect(func():
			b.draw_style_box(Ui.caixa(Color("0d1016"), 3), Rect2(0, 2, b.size.x, 10))
			if k > 0.004: b.draw_style_box(Ui.caixa(cor, 3), Rect2(0, 2, maxf(4, b.size.x * k), 10)))
		var l := Ui.linha([Ui.larg(Ui.corta(Ui.rot(i[0], 14)), op_.get("nome", 150)), b, Ui.larg(Ui.ao_lado(Ui.rot(fmt.call(i[1]), 14, Ui.TINTA, true)), op_.get("num", 60))], 10)
		l.get_child(0).size_flags_horizontal = Control.SIZE_FILL
		c.add_child(Ui.clicavel(l, i[3], false, 3) if i.size() > 3 and i[3] is Callable else l)
	return c


static func _num(v: float) -> String:
	if absf(v) >= 1000000.0: return ("%.1f mi" % (v / 1000000.0)).replace(".", ",")
	if absf(v) >= 10000.0: return ("%.0f mil" % (v / 1000.0))
	return ("%.1f" % v).replace(".", ",").trim_suffix(",0")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion: queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and op.has("acao"):
		var q: Variant = _perto()
		if q != null: op.acao.call(q)


func _dentro() -> bool:
	return Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()) and is_visible_in_tree()


func _letra(p: Vector2, t: String, cor: Color, tam := 13, onde := 0.0, fonte: Font = null) -> void:
	var f: Font = fonte if fonte else Ui.texto
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	p.x = clampf(p.x - w * onde, 0.0, maxf(0.0, size.x - w)) + w * onde
	draw_string(f, p - Vector2(w * onde, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _dica(p: Vector2, linhas: Array) -> void:
	var w := 0.0
	for l in linhas: w = maxf(w, Ui.forte.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + (18 if l.size() > 1 else 0))
	var h := linhas.size() * 20.0 + 10.0
	var q := Vector2(p.x + 14, p.y - h - 6)
	if q.x + w + 20 > size.x: q.x = p.x - w - 32
	q = q.clamp(Vector2(0, 0), Vector2(maxf(0, size.x - w - 20), maxf(0, size.y - h)))
	draw_style_box(Ui.caixa(Color("05070a"), 4, 0, Color("48536a")), Rect2(q, Vector2(w + 20, h)))
	for i in linhas.size():
		var x := q.x + 10
		if linhas[i].size() > 1:
			draw_rect(Rect2(x, q.y + 10 + i * 20, 10, 10), linhas[i][1])
			x += 18
		draw_string(Ui.forte, Vector2(x, q.y + 20 + i * 20), linhas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.TINTA)


func _draw() -> void:
	match tipo:
		"radar": _radar()
		"colunas": _colunas()
		"calor": _calor()
		_: _plano()


static func _passo(faixa: float, n: int) -> float:
	var b := faixa / maxi(n, 1)
	if b <= 0.0: return 1.0
	var e := pow(10.0, floor(log(b) / log(10.0)))
	for k in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if b <= k * e: return k * e
	return 10.0 * e


func _lim() -> Array:
	var x0 := INF; var x1 := -INF; var y0 := INF; var y1 := -INF
	for s in series:
		for q in s.v:
			x0 = minf(x0, q[0]); x1 = maxf(x1, q[0]); y0 = minf(y0, q[1]); y1 = maxf(y1, q[1])
	if x0 == INF: return []
	if x1 - x0 < 0.001: x0 -= 1.0; x1 += 1.0
	y0 = op.get("min", y0 if tipo == "pontos" else minf(0.0, y0))
	y1 = op.get("max", y1)
	if y1 - y0 < 0.001: y1 = y0 + 1.0
	if not op.has("max"): y1 += (y1 - y0) * 0.06
	return [x0, x1, y0, y1]


var _l := []


func _pos(q: Array) -> Vector2:
	return Vector2(_a.position.x + (q[0] - _l[0]) / (_l[1] - _l[0]) * _a.size.x, _a.end.y - (q[1] - _l[2]) / (_l[3] - _l[2]) * _a.size.y)


func _plano() -> void:
	_l = _lim()
	if _l.is_empty(): return
	var py := _passo(_l[3] - _l[2], 4)
	var esq := 10.0
	var y := ceilf(_l[2] / py) * py
	var ys := []
	while y <= _l[3] + 0.0001:
		ys.append(y)
		esq = maxf(esq, Ui.texto.get_string_size(_fy.call(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		y += py
	_a = Rect2(esq + 10, 10 if not op.has("nome_y") else 24, size.x - esq - 22, size.y - 34 - (14 if op.has("nome_y") else 0) - (16 if op.has("nome_x") else 0))
	for v in ys:
		var p := _pos([_l[0], v])
		draw_line(Vector2(_a.position.x, p.y), Vector2(_a.end.x, p.y), GRADE if absf(v) > 0.0001 else Color("48536a"), 1)
		_letra(Vector2(esq + 2, p.y + 5), _fy.call(v), Ui.CINZA, 13, 1.0)
	var px: float = op.get("passo_x", _passo(_l[1] - _l[0], int(_a.size.x / 74.0)))
	if not op.has("fmt_x"): px = maxf(1.0, px)
	var x := ceilf(_l[0] / px) * px
	while x <= _l[1] + 0.0001:
		var p := _pos([x, _l[2]])
		if tipo == "pontos": draw_line(Vector2(p.x, _a.position.y), Vector2(p.x, _a.end.y), GRADE, 1)
		_letra(Vector2(p.x, _a.end.y + 18), _fx.call(x), Ui.CINZA, 13, 0.5)
		x += px
	if op.has("nome_y"): _letra(Vector2(0, 13), op.nome_y, Ui.CINZA, 13)
	if op.has("nome_x"): _letra(Vector2(_a.end.x, size.y - 2), op.nome_x, Ui.CINZA, 13, 1.0)
	if op.has("marca") and op.marca >= _l[0] and op.marca <= _l[1]:
		var p := _pos([op.marca, _l[2]])
		draw_dashed_line(Vector2(p.x, _a.position.y), Vector2(p.x, _a.end.y), Ui.AMARELO, 1.0, 4.0)
	if tipo == "pontos":
		var perto: Variant = _perto_i()
		for s in series:
			for q in s.v: draw_circle(_pos(q), 4.0, Color(s.cor, 0.72), true, -1, true)
		if perto != null:
			var q: Array = series[perto[0]].v[perto[1]]
			draw_circle(_pos(q), 7.0, Ui.TINTA, false, 2.0, true)
			_dica(_pos(q), [[q[2]], ["%s: %s" % [op.get("nome_x", "x"), _fx.call(q[0])]], ["%s: %s" % [op.get("nome_y", "y"), _fy.call(q[1])]]])
		return
	for s in series:
		var pts := PackedVector2Array()
		for q in s.v: pts.append(_pos(q))
		if op.get("area", false) and pts.size() > 1:
			var pol := pts.duplicate()
			var b := _pos([_l[0], maxf(0.0, _l[2])]).y
			pol.append(Vector2(pts[-1].x, b)); pol.append(Vector2(pts[0].x, b))
			if Geometry2D.triangulate_polygon(pol).size() > 0: draw_colored_polygon(pol, Color(s.cor, 0.16))
		if pts.size() > 1: draw_polyline(pts, s.cor, 2.0, true)
		if pts.size() <= 14: for p in pts: draw_circle(p, 3.5, s.cor, true, -1, true)
	if _dentro():
		var mx := get_local_mouse_position()
		var ls := []
		var alvo := Vector2.ZERO
		var melhor := INF
		for s in series:
			for q in s.v:
				var d := absf(_pos(q).x - mx.x)
				if d < melhor: melhor = d; alvo = Vector2(q[0], q[1])
		for s in series:
			for q in s.v:
				if absf(q[0] - alvo.x) < 0.0001:
					draw_circle(_pos(q), 5.0, s.cor, true, -1, true)
					ls.append(["%s%s" % [s.nome + ": " if s.nome != "" and series.size() > 1 else "", _fy.call(q[1])], s.cor])
		if ls:
			var p := _pos([alvo.x, alvo.y])
			draw_line(Vector2(p.x, _a.position.y), Vector2(p.x, _a.end.y), Color("7b89a3"), 1)
			_dica(p, [[_fx.call(alvo.x)]] + ls)


func _perto_i() -> Variant:
	if not _dentro() or _l.is_empty(): return null
	var mx := get_local_mouse_position()
	var melhor := 18.0
	var r: Variant = null
	for i in series.size():
		for k in series[i].v.size():
			var d := _pos(series[i].v[k]).distance_to(mx)
			if d < melhor: melhor = d; r = [i, k]
	return r


func _calor() -> void:
	var v: Array = series[0].v
	if v.is_empty(): return
	var esq: float = op.get("nome", 110.0)
	var nc: int = v[0].size()
	_a = Rect2(esq, 0, size.x - esq, size.y - 24)
	var cel := Vector2(_a.size.x / nc, _a.size.y / v.size())
	var topo := 0.0001
	for l in v: topo = maxf(topo, l.max())
	var alvo := _celula()
	for i in v.size():
		_letra(Vector2(esq - 10, (i + 0.5) * cel.y + 5), op.linhas[i], Ui.TINTA, 14, 1.0)
		for k in nc:
			var q := clampf(v[i][k] / topo, 0.0, 1.0) * 3.999
			var cor: Color = RAMPA[int(q)].lerp(RAMPA[int(q) + 1], q - int(q))
			if q < 0.4: cor = Color("1a2230").lerp(cor, q / 0.4)
			var r := Rect2(_a.position + Vector2(k, i) * cel + Vector2(1, 1), cel - Vector2(2, 2))
			draw_rect(r, cor)
			if cel.x > 44.0 and v[i][k] > 0.0: _letra(r.get_center() + Vector2(0, 5), _fy.call(v[i][k]), Color("10151d") if q > 1.55 else Ui.TINTA, 13, 0.5)
			if alvo == Vector2i(k, i): draw_rect(r, Ui.AMARELO, false, 2.0)
	for k in nc: _letra(Vector2(_a.position.x + (k + 0.5) * cel.x, size.y - 5), op.colunas[k], Ui.CINZA, 13, 0.5)
	if alvo.x >= 0: _dica(get_local_mouse_position(), [[op.linhas[alvo.y] + ", " + op.colunas[alvo.x]], [_fy.call(v[alvo.y][alvo.x])]])


func _celula() -> Vector2i:
	var p := get_local_mouse_position() - _a.position
	if not _dentro() or p.x < 0.0 or p.y < 0.0 or p.y >= _a.size.y or p.x >= _a.size.x: return Vector2i(-1, -1)
	return Vector2i(int(p.x / _a.size.x * series[0].v[0].size()), int(p.y / _a.size.y * series[0].v.size()))


func _perto() -> Variant:
	if tipo == "calor":
		var c := _celula()
		return [c.y, c.x] if c.x >= 0 else null
	if tipo != "pontos": return null
	var r: Variant = _perto_i()
	if r == null: return null
	var q: Array = series[r[0]].v[r[1]]
	return q[3] if q.size() > 3 else null


func _colunas() -> void:
	var v: Array = series[0].v
	if v.is_empty(): return
	var topo: float = maxf(op.get("max", 0.0), maxf(0.0001, v.max()))
	var base: float = minf(0.0, v.min())
	var n := v.size()
	var ro: Array = op.get("rotulos", [])
	var py := _passo(topo - base, 3)
	var esq := 0.0
	var y := ceilf(base / py) * py
	var ys := []
	while y <= topo + 0.0001:
		ys.append(y)
		esq = maxf(esq, Ui.texto.get_string_size(_fy.call(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		y += py
	if op.get("limpo", false): esq = -10.0; ys = []
	_a = Rect2(esq + 10, 8, size.x - esq - 14, size.y - (30 if ro.size() else 14))
	var yy := func(q: float) -> float: return _a.end.y - (q - base) / (topo - base) * _a.size.y
	for q in ys:
		draw_line(Vector2(_a.position.x, yy.call(q)), Vector2(_a.end.x, yy.call(q)), GRADE if absf(q) > 0.0001 else Color("48536a"), 1)
		_letra(Vector2(esq + 2, yy.call(q) + 5), _fy.call(q), Ui.CINZA, 13, 1.0)
	var passo := _a.size.x / n
	var larg := clampf(passo * 0.74, 2.0, 44.0)
	var mx := get_local_mouse_position()
	var alvo := clampi(int((mx.x - _a.position.x) / passo), 0, n - 1) if _dentro() and mx.x > _a.position.x else -1
	var cada := maxi(1, int(ceilf(46.0 / passo)))
	for i in n:
		var x: float = _a.position.x + passo * i + (passo - larg) * 0.5
		var a: float = yy.call(maxf(v[i], 0.0))
		var b: float = yy.call(minf(v[i], 0.0))
		var cor: Color = op.cores[i] if op.has("cores") else series[0].cor
		if b - a > 0.5: draw_style_box(_topo(cor.lightened(0.25) if i == alvo else cor, v[i] < 0), Rect2(x, a, larg, b - a))
		if ro.size() and i % cada == 0: _letra(Vector2(x + larg * 0.5, _a.end.y + 17), str(ro[i]), Ui.CINZA, 13, 0.5)
	if op.has("marca"):
		var px: float = _a.position.x + passo * (float(op.marca) + 0.5)
		draw_dashed_line(Vector2(px, _a.position.y), Vector2(px, _a.end.y), Ui.AMARELO, 1.0, 4.0)
	if alvo >= 0:
		var t: String = str(op.dicas[alvo]) if op.has("dicas") else (str(ro[alvo]) if ro.size() else str(alvo + 1))
		_dica(Vector2(_a.position.x + passo * (alvo + 0.5), yy.call(v[alvo])), [[t], [_fy.call(v[alvo])]])


static func _topo(c: Color, abaixo: bool) -> StyleBoxFlat:
	var s := Ui.caixa(c, 0)
	if abaixo: s.corner_radius_bottom_left = 3; s.corner_radius_bottom_right = 3
	else: s.corner_radius_top_left = 3; s.corner_radius_top_right = 3
	return s


func _radar() -> void:
	var ex: Array = op.eixos
	var n := ex.size()
	if n < 3: return
	var c := size * 0.5 + Vector2(0, 4)
	var r := minf(size.x * 0.5 - 74.0, size.y * 0.5 - 24.0)
	var dir := func(i: int) -> Vector2: return Vector2.from_angle(-PI / 2 + TAU * i / n)
	for k in [0.25, 0.5, 0.75, 1.0]:
		var p := PackedVector2Array()
		for i in n + 1: p.append(c + dir.call(i % n) * r * k)
		draw_polyline(p, GRADE if k < 1.0 else Color("48536a"), 1.0, true)
	for i in n:
		draw_line(c, c + dir.call(i) * r, GRADE, 1.0, true)
	for s in series:
		var p := PackedVector2Array()
		for i in n: p.append(c + dir.call(i) * r * clampf(s.v[i] / 100.0, 0.04, 1.0))
		if Geometry2D.triangulate_polygon(p).size() > 0: draw_colored_polygon(p, Color(s.cor, 0.22))
		p.append(p[0])
		draw_polyline(p, s.cor, 2.0, true)
		for i in n: draw_circle(p[i], 3.5, s.cor, true, -1, true)
	for i in n:
		var d: Vector2 = dir.call(i)
		var q := c + d * (r + 12) + Vector2(0, 5)
		_letra(q, ex[i] + ("  %d" % int(round(series[0].v[i])) if series.size() == 1 else ""), Ui.CINZA, 13, 0.5 if absf(d.x) < 0.2 else (0.0 if d.x > 0 else 1.0))
