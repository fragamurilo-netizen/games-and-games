class_name Svg
extends RefCounted
## Folha vetorial: junta formas e vira imagem pelo ThorVG. Não precisa de tela e pode rodar em qualquer thread.
## O desfoque do ThorVG ignora recorte. Dentro de recorte use borrao() e suave(), que são degradês.
## O ThorVG também some com traço mais fino que uns 0.03 na unidade do arquivo, por isso toda medida sai vezes U.

const U := 100.0

var defs := PackedStringArray()
var corpo := PackedStringArray()
var n := 0
var fotos := []           ## [Image, retângulo, opções]: pintura por ponto embutida no desenho, em PNG
var fineza := 1.0         ## afina e clareia os traços de contorno (até 0,05) quando há pintura por ponto embaixo
var _borroes := {}
var _escala := [1.0]      ## escala acumulada dos grupos abertos, para a pintura sair só com os pontos que o tamanho final pede
var _tam := []            ## largura de cada foto na folha, já com a escala
var _filtros := {}
var molde: Molde = null   ## ligado, cada peça desenhada também ganha espessura e material no mapa de alturas do corpo


## Medida do desenho.
static func f(x: float) -> String:
	return String.num(x * U, 1)


## Número puro: opacidade, ângulo, escala.
static func g(x: float) -> String:
	return String.num(x, 3)


static func pt(v: Vector2) -> String:
	return String.num(v.x * U, 1) + " " + String.num(v.y * U, 1)


static func hexa(c: Color) -> String:
	return "#" + c.to_html(false)


## Curva suave que passa por todos os pontos. Ponto repetido vira quina.
static func curva(p: PackedVector2Array, fechada := false, t := 0.1667) -> String:
	var s := PackedStringArray(["M" + pt(p[0])])
	var m := p.size()
	for i in (m if fechada else m - 1):
		var a := p[(i - 1 + m) % m] if fechada or i > 0 else p[0]
		var b := p[i]
		var c := p[(i + 1) % m]
		var d := p[(i + 2) % m] if fechada or i < m - 2 else p[m - 1]
		if b.is_equal_approx(c): continue
		s.append("C" + pt(b + (c - a) * t) + " " + pt(c - (d - b) * t) + " " + pt(c))
	if fechada:
		s.append("Z")
	return "".join(s)


static func reta(p: PackedVector2Array, fechada := true) -> String:
	var s := PackedStringArray()
	for v in p:
		s.append(("L" if s.size() else "M") + pt(v))
	return "".join(s) + ("Z" if fechada else "")


static func oval(c: Vector2, rx: float, ry: float) -> String:
	return "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0Z" % [f(c.x - rx), f(c.y), f(rx), f(ry), f(rx * 2), f(rx), f(ry), f(-rx * 2)]


static func ret(x: float, y: float, w: float, h: float, r := 0.0) -> String:
	if r <= 0.0:
		return "M%s %sh%sv%sh%sZ" % [f(x), f(y), f(w), f(h), f(-w)]
	r = minf(r, minf(w, h) * 0.5)
	return "M%s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sZ" % [f(x + r), f(y), f(w - 2 * r), f(r), f(r), f(r), f(r),
		f(h - 2 * r), f(r), f(r), f(-r), f(r), f(2 * r - w), f(r), f(r), f(-r), f(-r), f(2 * r - h), f(r), f(r), f(r), f(-r)]


## Pontos ao longo de uma curva quadrática.
static func quad(a: Vector2, b: Vector2, c: Vector2, k := 8) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in k + 1:
		var t := float(i) / k
		r.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return r


## Fita de largura variável ao longo de uma linha.
static func fita(p: PackedVector2Array, larguras: PackedFloat32Array) -> String:
	var e := PackedVector2Array()
	var d := PackedVector2Array()
	var m := p.size()
	for i in m:
		var g := (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(g.y, -g.x)
		var q := float(i) / (m - 1) * (larguras.size() - 1)
		var w := lerpf(larguras[int(q)], larguras[mini(int(q) + 1, larguras.size() - 1)], q - int(q)) * 0.5
		e.append(p[i] + nrm * w)
		d.append(p[i] - nrm * w)
	d.reverse()
	return curva(e) + "L" + curva(d).substr(1) + "Z"


func forma(d: String, preench: String, alfa := 1.0, extra := "") -> void:
	if molde: molde.forma(d, alfa)
	corpo.append('<path d="%s" fill="%s"%s %s/>' % [d, preench, "" if alfa >= 1.0 else ' fill-opacity="%s"' % g(alfa), extra])


func pinta(d: String, c: Color, extra := "") -> void:
	forma(d, hexa(c), c.a, extra)


func traco(d: String, c: Color, larg: float, extra := "") -> void:
	if molde: molde.traco(d, c, larg)
	if fineza < 1.0 and larg <= 0.051:
		larg *= fineza
		c.a *= 0.4 + 0.6 * fineza
	corpo.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s"%s stroke-linecap="round" stroke-linejoin="round" %s/>' % [
		d, hexa(c), f(larg), "" if c.a >= 1.0 else ' stroke-opacity="%s"' % g(c.a), extra])


func abre(extra := "") -> void:
	if molde: molde.grupo()
	_abre(extra)


func _abre(extra: String) -> void:
	corpo.append("<g %s>" % extra)
	_escala.append(_escala[-1])


func fecha(vezes := 1) -> void:
	for i in vezes:
		if molde: molde.fecha()
		corpo.append("</g>")
		if _escala.size() > 1: _escala.pop_back()


func em(pos: Vector2, escala := 1.0, giro := 0.0, espelho := false) -> void:
	if molde: molde.em(pos, escala, giro, espelho)
	_abre('transform="translate(%s) rotate(%s) scale(%s %s)"' % [pt(pos), g(giro), g(-escala if espelho else escala), g(escala)])
	_escala[-1] *= absf(escala)


## Grupo com inclinação: o quadril que pende para um lado, o ombro que desce.
func matriz(t: Transform2D) -> void:
	if molde: molde.matriz(t)
	_abre('transform="matrix(%s %s %s %s %s %s)"' % [String.num(t.x.x, 5), String.num(t.x.y, 5), String.num(t.y.x, 5), String.num(t.y.y, 5), f(t.origin.x), f(t.origin.y)])


func recorta(d: String) -> void:
	n += 1
	defs.append('<clipPath id="c%d"><path d="%s"/></clipPath>' % [n, d])
	if molde: molde.recorta(d)
	_abre('clip-path="url(#c%d)"' % n)


func _paradas(paradas: Array) -> String:
	var s := ""
	for p in paradas:
		s += '<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % [g(p[0]), hexa(p[1]), g(p[1].a)]
	return s


## Paradas: [[0.0, Color], [1.0, Color], ...]. Coordenadas no mesmo espaço do desenho.
func linear(a: Vector2, b: Vector2, paradas: Array) -> String:
	n += 1
	defs.append('<linearGradient id="g%d" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % [n, f(a.x), f(a.y), f(b.x), f(b.y), _paradas(paradas)])
	return "url(#g%d)" % n


func radial(c: Vector2, r: float, paradas: Array) -> String:
	n += 1
	defs.append('<radialGradient id="g%d" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">%s</radialGradient>' % [n, f(c.x), f(c.y), f(r), _paradas(paradas)])
	return "url(#g%d)" % n


## Mancha macia e oval, sem borda: sombra, brilho, rubor.
func borrao(c: Vector2, rx: float, ry: float, cor: Color, giro := 0.0) -> void:
	var k := cor.to_html()
	if not _borroes.has(k):
		n += 1
		_borroes[k] = "g%d" % n
		var s := []
		for q in [[0.0, 1.0], [0.25, 0.86], [0.45, 0.6], [0.65, 0.32], [0.82, 0.12], [1.0, 0.0]]:
			s.append([q[0], Color(cor, cor.a * q[1])])
		defs.append('<radialGradient id="g%d" cx=".5" cy=".5" r=".5">%s</radialGradient>' % [n, _paradas(s)])
	corpo.append('<path d="%s" fill="url(#%s)"%s/>' % [oval(c, rx, ry), _borroes[k], "" if giro == 0.0 else ' transform="rotate(%s %s)"' % [g(giro), pt(c)]])


## Traço de borda macia que respeita recorte: vários traços finos somados.
func suave(d: String, cor: Color, raio: float, passos := 5) -> void:
	var guarda := molde
	molde = null         # mancha pintada não é relevo
	for i in passos:
		traco(d, Color(cor, cor.a / passos * 1.35), raio * 2.0 * (1.0 - float(i) / passos))
	molde = guarda


## Pintura por ponto dentro do desenho: respeita recorte, giro e opacidade. A imagem só vira texto na hora de rasterizar.
func pintura(im: Image, r: Rect2, alfa := 1.0) -> void:
	var k := fotos.find(im)
	if k < 0:
		k = fotos.size()
		fotos.append(im)
		_tam.append(0.0)
	_tam[k] = maxf(_tam[k], r.size.x * _escala[-1])
	corpo.append('<image x="%s" y="%s" width="%s" height="%s" preserveAspectRatio="none"%s href="@%d@"/>' % [f(r.position.x), f(r.position.y), f(r.size.x), f(r.size.y), "" if alfa >= 1.0 else ' opacity="%s"' % g(alfa), k])


func filtro(raio: float) -> String:
	var k := f(raio)
	if not _filtros.has(k):
		n += 1
		_filtros[k] = 'filter="url(#b%d)"' % n
		defs.append('<filter id="b%d" x="-100%%" y="-100%%" width="300%%" height="300%%"><feGaussianBlur stdDeviation="%s"/></filter>' % [n, k])
	return _filtros[k]


func texto(w: float, h: float, vb: Rect2) -> String:
	if fotos.size():
		var dados := PackedStringArray()
		for k in fotos.size():
			var im: Image = fotos[k]
			var q := clampf(_tam[k] / vb.size.x * w * 1.15 / im.get_width(), 0.05, 1.0)
			if q < 0.85:
				im = im.duplicate()
				im.resize(maxi(int(im.get_width() * q), 4), maxi(int(im.get_height() * q), 4), Image.INTERPOLATE_TRILINEAR if q < 0.5 else Image.INTERPOLATE_BILINEAR)
			dados.append("data:image/webp;base64," + Marshalls.raw_to_base64(im.save_webp_to_buffer(im.detect_alpha() == Image.ALPHA_NONE, 0.96)))
		for i in corpo.size():
			if not corpo[i].begins_with("<image"): continue
			var a := corpo[i].find("href=\"@") + 7
			if a < 7: continue
			var fim := corpo[i].find("@", a)
			corpo[i] = corpo[i].left(a - 1) + dados[int(corpo[i].substr(a, fim - a))] + corpo[i].substr(fim + 1)
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s"><defs>%s</defs>%s</svg>' % [g(w), g(h),
		f(vb.position.x), f(vb.position.y), f(vb.size.x), f(vb.size.y), "".join(defs), "".join(corpo)]


func imagem(w: int, h: int, vb: Rect2, bordas := true) -> Image:
	var im := Image.new()
	var e := im.load_svg_from_string(texto(w, h, vb), 1.0)
	if e != OK:
		push_error("SVG inválido: %d" % e)
		return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	if bordas: im.fix_alpha_edges()
	return im


static var _cores := RegEx.create_from_string("#[0-9a-f]{6}")   ## pronta desde o começo: várias threads usam ao mesmo tempo


## Troca todas as cores do que já foi desenhado (a partir das posições dadas). fn(Color) -> Color.
func troca(fn: Callable, de_corpo := 0, de_defs := 0) -> void:
	var mapa := {}
	for i in range(de_corpo, corpo.size()):
		if corpo[i].begins_with("<image"):
			var a := corpo[i].find("href=\"@") + 7
			if a >= 7: _troca_foto(int(corpo[i].substr(a, corpo[i].find("@", a) - a)), fn)
			continue
		corpo[i] = _troca(corpo[i], fn, mapa)
	for i in range(de_defs, defs.size()):
		defs[i] = _troca(defs[i], fn, mapa)
	_borroes.clear()


## A mesma troca de cores, ponto a ponto. Cores próximas compartilham a conta.
func _troca_foto(k: int, fn: Callable) -> void:
	var im: Image = fotos[k].duplicate()
	var b := im.get_data()
	var mapa := {}
	for i in range(0, b.size(), 4):
		if b[i + 3] == 0: continue
		var c := (b[i] >> 2) << 16 | (b[i + 1] >> 2) << 8 | (b[i + 2] >> 2)
		if not mapa.has(c): mapa[c] = fn.call(Color8(b[i], b[i + 1], b[i + 2]))
		var q: Color = mapa[c]
		b[i] = q.r8
		b[i + 1] = q.g8
		b[i + 2] = q.b8
	fotos[k] = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, b)


static func _troca(t: String, fn: Callable, mapa: Dictionary) -> String:
	var a := _cores.search_all(t)
	if a.is_empty():
		return t
	var v := PackedStringArray()
	var ini := 0
	for q in a:
		var k: String = q.strings[0]
		if not mapa.has(k):
			mapa[k] = hexa(fn.call(Color(k)))
		v.append(t.substr(ini, q.get_start() - ini))
		v.append(mapa[k])
		ini = q.get_end()
	v.append(t.substr(ini))
	return "".join(v)
