class_name MapaMundi
extends Control
## Mapa-múndi das telas de escolha do país. Fica por trás do texto do Hud, com as bordas que se desmancham no cenário.
## Cada delegação é uma malha 2D pronta (data/mapa.json, gerado por tools/mapa_mundi.py); a câmera do mapa desliza de uma
## região para a outra e se aproxima do país escolhido.

const VISTA := [Rect2(-175, -115, 160, 185), Rect2(-27, -95, 94, 56), Rect2(-26, -46, 90, 88), Rect2(28, -82, 122, 98), Rect2(108, -26, 108, 88)]      # Américas, Europa, África, Ásia, Oceania
const MAR := Color("#0d2030")
const TERRA := Color("#2a3b4a")

static var _dados := {}
static var _malhas := {}           # código: [cheio, contorno, caixa]
static var _resto: Array = []      # terras sem delegação

var cod := ""
var regiao := 0
var _vista := Rect2()
var _t := 0.0


static func dados() -> Dictionary:
	if _dados.is_empty():
		_dados = DB.read("mapa")
	return _dados


static func regioes() -> Array:
	return dados()["regioes"]


static func regiao_de(c: String) -> int:
	return int((dados()["paises"] as Dictionary).get(c, {}).get("r", 0))


## Índices de DB.ordem dos países da região, em ordem alfabética.
static func da_regiao(r: int) -> Array:
	return range(DB.ordem.size()).filter(func(i: int) -> bool: return regiao_de(str(DB.ordem[i]["cod"])) == r)


static func centro(c: String) -> Vector2:
	var q: Array = dados()["paises"].get(c, {}).get("c", [0, 0])
	return Vector2(float(q[0]), float(q[1])) * 0.01


static func _malha(formas: Array) -> Array:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var li := PackedVector3Array()
	var caixa := Rect2()
	for f: Array in formas:
		var p := PackedVector2Array()
		for i in f.size() / 2:
			p.append(Vector2(float(f[i * 2]), float(f[i * 2 + 1])) * 0.01)
		var tr := Geometry2D.triangulate_polygon(p)
		var de := v.size()
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			v.append(Vector3(a.x, a.y, 0))
			li.append(Vector3(a.x, a.y, 0))
			li.append(Vector3(b.x, b.y, 0))
		for i in tr:
			ix.append(de + i)
		if f == formas[0]:
			caixa = Rect2(p[0], Vector2.ZERO)
			for a in p:
				caixa = caixa.expand(a)
	if ix.is_empty():
		return []
	var cheio := ArrayMesh.new()
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_INDEX] = ix
	cheio.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var fio := ArrayMesh.new()
	ar = []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = li
	fio.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, ar)
	return [cheio, fio, caixa]


static func prepara() -> void:
	if not _malhas.is_empty():
		return
	for c: String in dados()["paises"]:
		var m := _malha(dados()["paises"][c]["f"])
		if not m.is_empty():
			_malhas[c] = m
	for f: Array in dados()["outros"]:
		var m := _malha([f])
		if not m.is_empty():
			_resto.append(m)


## O mapa deste Hud; nasce na primeira vez que a tela abre.
static func no(h: Hud) -> MapaMundi:
	var m := h.get_node_or_null("Mapa") as MapaMundi
	if m == null:
		prepara()
		m = MapaMundi.new()
		m.name = "Mapa"
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.show_behind_parent = true
		m.clip_contents = true
		m.visible = false
		var mt := ShaderMaterial.new()
		mt.shader = load("res://assets/shaders/mapa.gdshader")
		m.material = mt
		h.add_child(m)
	return m


func mostra(r: Rect2, c: String) -> void:
	position = r.position
	size = r.size
	cod = c
	regiao = regiao_de(c)
	if not visible:
		_vista = Rect2()
		visible = true
		get_viewport().msaa_2d = Viewport.MSAA_4X
	_t = 0.0


func _process(dt: float) -> void:
	# a tela que usa o mapa chama `mostra` a cada quadro; sem ela, o mapa se recolhe
	_t += dt
	if not visible:
		return
	if _t > 0.25:
		visible = false
		get_viewport().msaa_2d = Viewport.MSAA_DISABLED
		return
	var alvo := _alvo()
	var k := 1.0 if Hud.calm or _vista.size == Vector2.ZERO else 1.0 - exp(-4.5 * dt)
	_vista = Rect2(_vista.position.lerp(alvo.position, k), _vista.size.lerp(alvo.size, k))
	queue_redraw()


## A região inteira, puxada para o país escolhido; quanto menor o país, mais perto.
func _alvo() -> Rect2:
	var v: Rect2 = VISTA[regiao]
	var c := _perto(centro(cod), v.get_center().x)
	var l := 0.0
	if _malhas.has(cod):
		l = maxf((_malhas[cod][2] as Rect2).size.x, (_malhas[cod][2] as Rect2).size.y)
	var z := clampf(l * 2.2 / v.size.x, 0.24, 0.72)
	var s := v.size * z
	return Rect2(v.get_center().lerp(c, 0.80) - s * 0.5, s)


func _perto(c: Vector2, x: float) -> Vector2:
	return c + Vector2(360.0 * roundf((x - c.x) / 360.0), 0)


func _transforma() -> Transform2D:
	var k := minf(size.x * 0.66 / maxf(1.0, _vista.size.x), size.y * 0.86 / maxf(1.0, _vista.size.y))
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2(size.x * 0.36, size.y * 0.50) - _vista.get_center() * k)


## Lugar do país na tela, nas coordenadas do Hud.
func lugar(c: String) -> Vector2:
	return position + _transforma() * _perto(centro(c), _vista.get_center().x)


## País debaixo do ponto (coordenadas do Hud); vazio no mar.
func em(p: Vector2) -> String:
	var q := _transforma().affine_inverse() * (p - position)
	for c: String in _malhas:
		for f: Array in dados()["paises"][c]["f"]:
			for volta: float in [0.0, 360.0]:
				var u := (q - Vector2(volta, 0)) * 100.0
				if absf(u.x - float(f[0])) > 9000.0:
					continue
				var pl := PackedVector2Array()
				for i in f.size() / 2:
					pl.append(Vector2(float(f[i * 2]), float(f[i * 2 + 1])))
				if Geometry2D.is_point_in_polygon(u, pl):
					return c
	return ""


static func cor_de(c: String) -> Color:
	var a := Person.col(c, 0)
	if a.get_luminance() < 0.07 or a.get_luminance() > 0.85:
		a = Person.col(c, 1)
	return a


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MAR)
	var tr := _transforma()
	var k := tr.get_scale().x
	# meridianos e paralelos
	for i in range(-13, 26):
		var x := tr * Vector2(i * 15.0, 0)
		if x.x > 0.0 and x.x < size.x:
			draw_line(Vector2(x.x, 0), Vector2(x.x, size.y), Color(1, 1, 1, 0.045), 1.0)
	for i in range(-9, 10):
		var y := tr * Vector2(0, i * 15.0)
		if y.y > 0.0 and y.y < size.y:
			draw_line(Vector2(0, y.y), Vector2(size.x, y.y), Color(1, 1, 1, 0.045), 1.0)
	for volta: float in [0.0, 360.0]:
		var t2 := tr.translated_local(Vector2(volta, 0))
		if volta > 0.0 and (t2 * Vector2(-180, 0)).x > size.x:
			continue
		for m: Array in _resto:
			draw_mesh(m[0], null, t2, TERRA)
		for c: String in _malhas:
			if c == cod:
				continue
			var meu := regiao_de(c) == regiao
			var cor := cor_de(c)
			cor = TERRA.lerp(Color.from_hsv(cor.h, cor.s * 0.62, clampf(cor.v, 0.35, 0.62)), 0.62) if meu else TERRA
			draw_mesh(_malhas[c][0], null, t2, cor)
			draw_mesh(_malhas[c][1], null, t2, Color(MAR, 0.9))
		if not _malhas.has(cod):
			continue
		# o escolhido sobe do mapa: sombra, cor viva e contorno claro
		draw_mesh(_malhas[cod][0], null, t2.translated(Vector2(5, 7)), Color(0, 0, 0, 0.45))
		draw_mesh(_malhas[cod][0], null, t2, cor_de(cod).lightened(0.10))
		for f: Array in (dados()["paises"][cod]["f"] as Array).slice(0, 12):
			var p := PackedVector2Array()
			for i in f.size() / 2 + 1:
				var j := i % (f.size() / 2)
				p.append(t2 * (Vector2(float(f[j * 2]), float(f[j * 2 + 1])) * 0.01))
			draw_polyline(p, Hud.CHALK, clampf(k * 0.10, 1.6, 3.0), true)
