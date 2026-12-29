class_name Mapa
extends Control
## Mapa-múndi: países pintados por valor, marcas clicáveis e rotas.

var valores := {}          ## iso -> 0..1 para a rampa; ausente fica apagado
var cores := {}            ## iso -> cor fixa (vence valores)
var dicas := {}            ## iso -> texto
var marcas := []           ## [{lat, lon, cor, txt, r, acao, icone}]
var rotas := []            ## [[lat, lon, lat, lon, cor]]
var clique := Callable()   ## clique(iso)
var _sobre := ""
var _marca := -1
static var _formas := {}   ## iso -> [PackedVector2Array de 0 a 1]
static var _tri := {}


static func novo(altura := 380.0) -> Mapa:
	var x := Mapa.new()
	x.custom_minimum_size = Vector2(altura * 1.4, altura)
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	x.clip_contents = true
	return x


## Projeção cilíndrica simples de 78 graus norte a 56 sul, de 0 a 1.
static func proj(lat: float, lon: float) -> Vector2:
	return Vector2((lon + 170.0) / 360.0 if lon >= -170.0 else (lon + 530.0) / 360.0, (78.0 - lat) / 134.0)


static func _carrega() -> void:
	if _formas.size(): return
	for iso in Banco.mapa:
		var l := []
		var t := []
		for anel in Banco.mapa[iso]:
			var p := PackedVector2Array()
			for i in range(0, anel.size(), 2): p.append(Vector2((anel[i] / 10.0 + 170.0) / 360.0, (78.0 - anel[i + 1] / 10.0) / 134.0))
			if p.size() > 2 and p[0].is_equal_approx(p[-1]): p.remove_at(p.size() - 1)
			var limpo := PackedVector2Array()
			for v in p: if limpo.is_empty() or not limpo[-1].is_equal_approx(v): limpo.append(v)
			var tr := Geometry2D.triangulate_polygon(limpo)
			if limpo.size() < 3 or tr.is_empty(): continue
			l.append(limpo)
			t.append(tr)
		_formas[iso] = l
		_tri[iso] = t


func _quadro() -> Rect2:
	var prop := 360.0 / 134.0 * 0.86
	var w := size.x
	var h := w / prop
	if h > size.y:
		h = size.y
		w = h * prop
	return Rect2((size.x - w) * 0.5, (size.y - h) * 0.5, w, h)


func _ready() -> void:
	_carrega()


func ponto(lat: float, lon: float) -> Vector2:
	var q := _quadro()
	return q.position + proj(lat, lon) * q.size


func _cor(iso: String) -> Color:
	if cores.has(iso): return cores[iso]
	if valores.has(iso):
		var v := clampf(valores[iso], 0.0, 1.0) * 4.0
		if Ui.claro: v = 4.0 - v   # no modo claro, mais forte é mais escuro
		return Grafico.RAMPA[int(v)].lerp(Grafico.RAMPA[mini(int(v) + 1, 4)], v - int(v))
	return Ui.TERRA


func _draw() -> void:
	var q := _quadro()
	draw_rect(Rect2(Vector2.ZERO, size), Ui.MAR)
	for i in 5:
		var y := q.position.y + q.size.y * (0.12 + i * 0.19)
		draw_line(Vector2(0, y), Vector2(size.x, y), Ui.LINHA, 1)
	draw_set_transform(q.position, 0, q.size)
	for iso in _formas:
		var c := _cor(iso)
		if iso == _sobre: c = c.lightened(0.28)
		for i in _formas[iso].size():
			var p: PackedVector2Array = _formas[iso][i]
			var t: PackedInt32Array = _tri[iso][i]
			var cs := PackedColorArray()
			cs.resize(p.size())
			cs.fill(c)
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), t, p, cs)
	draw_set_transform(Vector2.ZERO)
	for iso in _formas:
		for p in _formas[iso]:
			var v := PackedVector2Array()
			for z in p: v.append(q.position + z * q.size)
			v.append(v[0])
			draw_polyline(v, Ui.MAR, 1.0, true)
	for r in rotas:
		var a := ponto(r[0], r[1])
		var b := ponto(r[2], r[3])
		draw_polyline(Svg.quad(a, (a + b) * 0.5 - Vector2(0, a.distance_to(b) * 0.22), b, 24), r[4], 2.0, true)
	for i in marcas.size():
		var k: Dictionary = marcas[i]
		var p := ponto(k.lat, k.lon)
		var r: float = k.get("r", 6.0) + (2.0 if i == _marca else 0.0)
		draw_circle(p, r + 2.0, Ui.MAR, true, -1, true)
		draw_circle(p, r, k.get("cor", Ui.AMARELO), true, -1, true)
	var txt := ""
	var onde := get_local_mouse_position()
	if _marca >= 0:
		txt = marcas[_marca].get("txt", "")
		onde = ponto(marcas[_marca].lat, marcas[_marca].lon)
	elif _sobre != "": txt = dicas.get(_sobre, Banco.pais(_sobre))
	if txt != "":
		var ls := txt.split("\n")
		var w := 0.0
		for l in ls: w = maxf(w, Ui.forte.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		var c := (onde + Vector2(14, -ls.size() * 20.0 - 18)).clamp(Vector2(4, 4), size - Vector2(w + 24, ls.size() * 20 + 14))
		draw_style_box(Ui.caixa(Ui.PAINEL, 4, 0, Ui.BORDA), Rect2(c, Vector2(w + 20, ls.size() * 20 + 10)))
		for i in ls.size(): draw_string(Ui.forte if i == 0 else Ui.texto, c + Vector2(10, 21 + i * 20), ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.TINTA if i == 0 else Ui.CINZA)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var antes := [_sobre, _marca]
		_marca = -1
		for i in marcas.size():
			if ponto(marcas[i].lat, marcas[i].lon).distance_to(e.position) < marcas[i].get("r", 6.0) + 5.0: _marca = i
		_sobre = "" if _marca >= 0 else _pais_em(e.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if (_marca >= 0 and marcas[_marca].has("acao")) or (_sobre != "" and clique.is_valid()) else CURSOR_ARROW
		if antes != [_sobre, _marca]: queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _marca >= 0 and marcas[_marca].has("acao"): marcas[_marca].acao.call()
		elif _sobre != "" and clique.is_valid(): clique.call(_sobre)


func _notification(o: int) -> void:
	if o == NOTIFICATION_MOUSE_EXIT:
		_sobre = ""
		_marca = -1
		queue_redraw()


func _pais_em(p: Vector2) -> String:
	var q := _quadro()
	var u := (p - q.position) / q.size
	for iso in _formas:
		for f in _formas[iso]: if Geometry2D.is_point_in_polygon(u, f): return iso
	return ""
