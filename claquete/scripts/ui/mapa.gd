class_name Mapa
extends Control
## Mapa-múndi: países pintados por valor, marcas clicáveis e rotas. Com "papel" ele vira o mapa de parede da sala de viagens:
## tinta sépia, tachinhas de latão, alfinete na escolhida e a linha tracejada da última viagem.

var valores := {}          ## iso -> 0..1 para a rampa; ausente fica apagado
var cores := {}            ## iso -> cor fixa (vence valores)
var dicas := {}            ## iso -> texto
var marcas := []           ## [{lat, lon, cor, txt, r, acao, icone}]
var rotas := []            ## [[lat, lon, lat, lon, cor]]
var clique := Callable()   ## clique(iso)
var papel := false
var folga := 0.0           ## faixa do alto que fica atrás de outra coisa
var titulo := ""           ## cartela no canto do mapa de papel
var voo := []              ## [de Vector2(lat, lon), para Vector2(lat, lon)]
var _voo := 1.0            ## 0 a 1, até onde a linha já foi desenhada
var _maquina: Font
var _letra: Font           ## fica na variável: fonte só na função morre antes de a tela pintar
var _sobre := ""
var _marca := -1
var _corre := -1.0        ## celular: 0 mostra a ponta oeste, 1 a leste
static var _formas := {}   ## iso -> [PackedVector2Array de 0 a 1]
static var _tri := {}


static func novo(altura := 380.0) -> Mapa:
	var x := Mapa.new()
	x.custom_minimum_size = Vector2(200, clampf(altura * 0.6, 200.0, 268.0)) if Ui.cel else Vector2(altura * 1.4, altura)
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	x.clip_contents = true
	if Ui.cel: x.mouse_filter = Control.MOUSE_FILTER_PASS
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


## Onde o mapa do celular abre: na marca escolhida, que é a última ou a maior.
func _abre_em() -> float:
	if marcas.is_empty(): return 0.42
	var k: Dictionary = marcas[0]
	for x in marcas: if float(x.get("r", 0.0)) >= float(k.get("r", 0.0)): k = x
	var prop := 360.0 / 134.0 * 0.86
	var w := maxf(size.x + 1.0, (size.y - folga) * prop)
	return clampf((proj(k.lat, k.lon).x * w - size.x * 0.5) / (w - size.x), 0.0, 1.0)


func _quadro() -> Rect2:
	if Ui.cel and _corre < 0.0 and size.x > 50.0: _corre = _abre_em()
	var prop := 360.0 / 134.0 * 0.86
	var area := Rect2(Vector2(0, folga), size - Vector2(0, folga))
	if papel: area = area.grow_individual(-18, -10, -18, -12)
	var w := area.size.x
	var h := w / prop
	if Ui.cel and h < area.size.y:   # em pé, o mapa ocupa a altura e corre para os lados com o dedo
		h = area.size.y
		w = h * prop
		return Rect2(area.position.x + (area.size.x - w) * _corre, area.position.y, w, h)
	if h > area.size.y:
		h = area.size.y
		w = h * prop
	return Rect2(area.position.x + (area.size.x - w) * 0.5, area.position.y + (area.size.y - h) * 0.5, w, h)


func _ready() -> void:
	_carrega()
	set_process(false)


## Traça a viagem de uma cidade a outra, com o avião na ponta.
func viaja(de: Vector2, para: Vector2) -> void:
	voo = [de, para]
	_voo = 1.0 if Ui.calmo or DisplayServer.get_name() == "headless" else 0.0
	set_process(_voo < 1.0)
	queue_redraw()


func _process(dt: float) -> void:
	_voo = minf(1.0, _voo + dt / 1.1)
	queue_redraw()
	if _voo >= 1.0: set_process(false)


func ponto(lat: float, lon: float) -> Vector2:
	var q := _quadro()
	return q.position + proj(lat, lon) * q.size


func _cor(iso: String) -> Color:
	if cores.has(iso): return cores[iso]
	if papel: return Color("dcc08a")
	if valores.has(iso):
		var v := clampf(valores[iso], 0.0, 1.0) * 4.0
		if Ui.claro: v = 4.0 - v   # no modo claro, mais forte é mais escuro
		return Grafico.RAMPA[int(v)].lerp(Grafico.RAMPA[mini(int(v) + 1, 4)], v - int(v))
	return Ui.TERRA


func _draw() -> void:
	var q := _quadro()
	var mar := Color("ecd9ab") if papel else Ui.MAR
	if papel: _pergaminho(q)
	else:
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
			draw_polyline(v, Color("8d6433", 0.75) if papel else mar, 1.0, true)
	for r in rotas:
		var a := ponto(r[0], r[1])
		var b := ponto(r[2], r[3])
		draw_polyline(Svg.quad(a, (a + b) * 0.5 - Vector2(0, a.distance_to(b) * 0.22), b, 24), r[4], 2.0, true)
	if papel and voo: _linha_do_voo()
	if papel: _poe_etiquetas()
	for i in marcas.size():
		var k: Dictionary = marcas[i]
		var p := ponto(k.lat, k.lon)
		var r: float = k.get("r", 6.0) + (2.0 if i == _marca else 0.0)
		if papel:
			_alfinete(p, r, k.get("cor", Color("b8493a")), k)
			continue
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
		for l in ls: w = maxf(w, Ui.forte.get_string_size(Fala.t(l), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		var c := (onde + Vector2(14, -ls.size() * 20.0 - 18)).clamp(Vector2(4, 4), size - Vector2(w + 24, ls.size() * 20 + 14))
		draw_style_box(Ui.caixa(Color("fbf3df"), 2, 0, Color("a8824d")) if papel else Ui.caixa(Ui.PAINEL, 4, 0, Ui.BORDA), Rect2(c, Vector2(w + 20, ls.size() * 20 + 10)))
		for i in ls.size(): draw_string(Ui.forte if i == 0 else Ui.texto, c + Vector2(10, 21 + i * 20), Fala.t(ls[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, (Color("3a2a18") if i == 0 else Color("7a6243")) if papel else (Ui.TINTA if i == 0 else Ui.CINZA))


# ---------------------------------------------------------------- mapa de parede

func _pergaminho(q: Rect2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("ecd9ab"))
	var meia := Color("e2c88f")
	for i in 14: draw_rect(Rect2(i * 5.0, i * 5.0, size.x - i * 10.0, size.y - i * 10.0), Color(meia, 0.13), false, 10.0)
	for i in 13:
		var x := q.position.x + q.size.x * i / 12.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color("b48a52", 0.30), 1.0)
	for i in 8:
		var y := q.position.y + q.size.y * i / 7.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("b48a52", 0.55 if i == 4 else 0.30), 1.0)
	for x in [0.265, 0.5, 0.735]:   # vincos de quem viaja dobrado
		draw_line(Vector2(size.x * x, 0), Vector2(size.x * x, size.y), Color("8a6536", 0.16), 3.0)
		draw_line(Vector2(size.x * x + 2.5, 0), Vector2(size.x * x + 2.5, size.y), Color("fff6dc", 0.32), 1.5)
	if titulo == "": return
	if _letra == null: _letra = load("res://assets/fontes/Cinzel.ttf")
	var f := _letra
	var o := Vector2(q.position.x + 22.0, q.end.y - 66.0)
	var w := f.get_string_size(Fala.t(titulo), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	draw_rect(Rect2(o + Vector2(-16, -30), Vector2(w + 32, 66)), Color("f3e4bd"))
	draw_rect(Rect2(o + Vector2(-16, -30), Vector2(w + 32, 66)), Color("8a6233"), false, 2.0)
	draw_rect(Rect2(o + Vector2(-11, -25), Vector2(w + 22, 56)), Color("8a6233", 0.6), false, 1.0)
	draw_string(f, o, Fala.t(titulo), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("4a2f16"))
	draw_string(load("res://assets/fontes/CourierPrime.ttf"), o + Vector2(0, 20), Fala.t("toque numa cidade ou num país" if Ui.cel else "clique numa cidade ou num país"), HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color("7a5a34"))
	var c := ponto(-37.0, -14.0)
	draw_arc(c, 23.0, 0, TAU, 40, Color("8a6233"), 1.2, true)
	draw_arc(c, 19.0, 0, TAU, 40, Color("8a6233", 0.6), 1.0, true)
	for i in 8:
		var a := i * TAU / 8.0 - PI * 0.5
		var l := 31.0 if i % 2 == 0 else 17.0
		var d := Vector2.from_angle(a)
		var n := d.orthogonal() * (4.6 if i % 2 == 0 else 3.2)
		draw_colored_polygon(PackedVector2Array([c + d * l, c + n, c]), Color("5a3a1c"))
		draw_colored_polygon(PackedVector2Array([c + d * l, c - n, c]), Color("c79a5a"))


## Tachinha para cidade comum; alfinete vermelho com etiqueta para a escolhida.
func _alfinete(p: Vector2, r: float, cor: Color, k: Dictionary) -> void:
	if r < 5.5:
		draw_circle(p + Vector2(1.2, 1.8), r, Color(0.2, 0.1, 0.0, 0.35), true, -1, true)
		draw_circle(p, r, cor, true, -1, true)
		draw_circle(p - Vector2(r, r) * 0.28, r * 0.36, Color(1, 1, 1, 0.75), true, -1, true)
		return
	var c := p + Vector2(4, -17)
	draw_line(p + Vector2(2, 2), p + Vector2(13, -6), Color(0.2, 0.1, 0.0, 0.28), 3.0, true)
	draw_line(p, c, Color("8f8f96"), 2.0, true)
	draw_circle(c + Vector2(1.5, 2.0), r + 1.0, Color(0.2, 0.1, 0.0, 0.3), true, -1, true)
	draw_circle(c, r + 1.0, cor, true, -1, true)
	draw_circle(c - Vector2(r, r) * 0.3, r * 0.34, Color(1, 1, 1, 0.8), true, -1, true)
	if not k.has("_lugar"): return
	var o: Rect2 = k._lugar
	draw_rect(Rect2(o.position + Vector2(2, 3), o.size), Color(0.2, 0.1, 0.0, 0.25))
	draw_rect(o, Color("fffaf0"))
	draw_rect(Rect2(o.position, Vector2(4, 22)), cor)
	draw_string(_maquina, o.position + Vector2(10, 16), Fala.t(k.etiqueta), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("3a2a18"))


## Cidades vizinhas não escrevem uma por cima da outra: a escolhida, que é a última, pega o lugar primeiro.
func _poe_etiquetas() -> void:
	if _maquina == null: _maquina = load("res://assets/fontes/CourierPrimeBold.ttf")
	var postas: Array[Rect2] = []
	for i in range(marcas.size() - 1, -1, -1):
		var k: Dictionary = marcas[i]
		if str(k.get("etiqueta", "")) == "": continue
		var r: float = k.get("r", 6.0)
		var c := ponto(k.lat, k.lon) + Vector2(4, -17)
		var w := _maquina.get_string_size(Fala.t(k.etiqueta), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
		var lugar := Rect2()
		for o in [Vector2(r + 7.0, -12.0), Vector2(-r - 7.0 - w, -12.0), Vector2(r + 7.0, -38.0), Vector2(-r - 7.0 - w, -38.0), Vector2(r + 7.0, 14.0), Vector2(-r - 7.0 - w, 14.0)]:
			lugar = Rect2(c + o, Vector2(w, 22))
			if lugar.position.x > 4.0 and lugar.end.x < size.x - 6.0 and not postas.any(func(x): return x.grow(3.0).intersects(lugar)): break
		postas.append(lugar)
		k._lugar = lugar


func _linha_do_voo() -> void:
	var a := ponto(voo[0].x, voo[0].y)
	var b := ponto(voo[1].x, voo[1].y)
	if a.distance_to(b) < 8.0: return
	var v := Svg.quad(a, (a + b) * 0.5 - Vector2(0, a.distance_to(b) * 0.26), b, 90)
	var ate := int((v.size() - 1) * ease(_voo, -1.8))
	for i in ate: if i % 3 != 2: draw_line(v[i], v[i + 1], Color("b5382c", 0.85), 2.4, true)
	if _voo >= 1.0 or ate < 1: return
	var d := (v[ate] - v[ate - 1]).angle()
	draw_set_transform(v[ate], d, Vector2.ONE * 1.25)
	draw_colored_polygon(PackedVector2Array([Vector2(13, 0), Vector2(8, 2.2), Vector2(3, 2.2), Vector2(-3, 11), Vector2(-6, 11), Vector2(-3, 2.2), Vector2(-9, 1.8), Vector2(-12, 5), Vector2(-14, 5), Vector2(-12, 0), Vector2(-14, -5), Vector2(-12, -5), Vector2(-9, -1.8), Vector2(-3, -2.2), Vector2(-6, -11), Vector2(-3, -11), Vector2(3, -2.2), Vector2(8, -2.2)]), Color("3a2a18"))
	draw_set_transform(Vector2.ZERO)


## No celular o dedo é grosso: vale a marca mais próxima, e arrastar de lado corre o mapa.
func _dedo(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var w := _quadro().size.x
		if w > size.x + 1.0:
			_corre = clampf(_corre - e.relative.x / (w - size.x), 0.0, 1.0)
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed or Ui.tocou(e):
		var perto := 26.0
		_marca = -1
		for i in marcas.size():
			var d := ponto(marcas[i].lat, marcas[i].lon).distance_to(e.position)
			if d < perto:
				perto = d
				_marca = i
		_sobre = "" if _marca >= 0 else _pais_em(e.position)
		queue_redraw()
		if e.pressed: Ui.tocou(e)
		elif _marca >= 0 and marcas[_marca].has("acao"): marcas[_marca].acao.call()
		elif _sobre != "" and clique.is_valid(): clique.call(_sobre)


func _gui_input(e: InputEvent) -> void:
	if Ui.cel:
		_dedo(e)
		return
	if e is InputEventMouseMotion:
		var antes := [_sobre, _marca]
		_marca = -1
		for i in marcas.size():
			if ponto(marcas[i].lat, marcas[i].lon).distance_to(e.position) < marcas[i].get("r", 6.0) + 5.0: _marca = i
		_sobre = "" if _marca >= 0 else _pais_em(e.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if (_marca >= 0 and marcas[_marca].has("acao")) or (_sobre != "" and clique.is_valid()) else CURSOR_ARROW
		if antes != [_sobre, _marca]: queue_redraw()
	elif Ui.tocou(e):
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
