class_name Caixa
extends RefCounted
## Edições para ter em casa: a capa vira fita, disco, lata de aço, caixa de coleção ou cartaz emoldurado, em perspectiva.
## A capa entra pronta (Capa.monta) e sai no mesmo tamanho. A ficha pede com a chave `caixa`.

const NOMES := {"fita": "Fita VHS", "disco": "Disco em casa", "lata": "Lata de aço", "colecao": "Caixa da coleção", "moldura": "Cartaz na parede", "ponto": "Ponto de ônibus"}
const DESDE := {"fita": 1979, "disco": 1998, "lata": 2008, "colecao": 1986, "moldura": 1920, "ponto": 1965}
const ATE := {"fita": 2006}


static func existe(tipo: String, ano: int) -> bool:
	return ano >= DESDE.get(tipo, 9999) and ano <= ATE.get(tipo, 9999)


## Encolhe as colunas aos poucos: o lado de lá da face fica menor, como numa caixa vista de quina.
static func _face(im: Image, a: Image, x0: int, larg: int, y0: int, alt: int, esq: float, dir: float) -> void:
	var g: Image = a.duplicate()
	g.convert(Image.FORMAT_RGBA8)
	g.resize(maxi(1, larg), maxi(1, alt), Image.INTERPOLATE_LANCZOS)
	for x in larg:
		var k := lerpf(esq, dir, x / float(maxi(1, larg - 1)))
		var h := maxi(1, int(alt * k))
		var col := g.get_region(Rect2i(x, 0, 1, alt))
		if h != alt: col.resize(1, h, Image.INTERPOLATE_BILINEAR)
		im.blend_rect(col, Rect2i(0, 0, 1, h), Vector2i(x0 + x, y0 + (alt - h) / 2))


static func _lombada(e: Dictionary, c: Array, tipo: String, w: int, h: int) -> Image:
	var s := Svg.new()
	var L := 3.0 * w / h
	var fundo: Color = c[0].darkened(0.25) if tipo != "lata" else c[0].lerp(Color("8d949b"), 0.45)
	s.forma(Svg.ret(0, 0, L, 3), s.linear(Vector2(0, 0), Vector2(L, 0), [[0.0, fundo.darkened(0.35)], [0.6, fundo], [1.0, fundo.lightened(0.12)]]))
	s.pinta(Svg.ret(0, 0, L, 0.3), c[3])
	s.pinta(Letras.caminho({"fita": "VHS", "disco": "HD", "lata": "4K", "colecao": "1·2·3"}.get(tipo, ""), "LibreFranklin:wght=800", L * 0.36, Vector2(L / 2, 0.21), 0.5), c[0])
	var tam := L * 0.6
	var lg := Letras.largura(String(e.titulo).to_upper(), e.fonte, tam, 0.02)
	if lg > 2.0: tam *= 2.0 / lg
	s.em(Vector2(L * 0.5 - tam * 0.36, 1.55), 1.0, 90)
	s.pinta(Letras.caminho(String(e.titulo).to_upper(), e.fonte, tam, Vector2.ZERO, 0.5, 0.02), c[2])
	s.fecha()
	Capa._cabe(s, String(e.estudio).to_upper(), "LibreFranklin:wght=600", L * 0.17, Vector2(L / 2, 2.9), L * 0.86, c[2])
	var im := s.imagem(w, h, Rect2(0, 0, L, 3), false)
	im.convert(Image.FORMAT_RGBA8)
	return im


static func monta(capa: Image, e: Dictionary, tipo: String) -> Image:
	var w := capa.get_width()
	var h := capa.get_height()
	var c := Capa.cores(e)
	var s := Svg.new()
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	if tipo == "moldura": return _moldura(im, capa, c, w, h)
	if tipo == "ponto": return _ponto(im, capa, c, w, h)
	if w < 700:   # desenha grande e encolhe: a borda inclinada sai lisa
		var grande: Image = capa.duplicate()
		grande.resize(w * 2 if w >= 350 else 700, h * 2 if w >= 350 else 1050, Image.INTERPOLATE_BILINEAR)
		grande = monta(grande, e, tipo)
		grande.resize(w, h, Image.INTERPOLATE_LANCZOS)
		return grande
	var mesa: Color = c[1].lerp(Color("c9c2b6"), 0.72)
	im.fill(mesa)
	s.forma(Svg.ret(0, 0, 2, 2.35), s.linear(Vector2(0, 0), Vector2(0, 2.35), [[0.0, mesa.darkened(0.32)], [1.0, mesa.lightened(0.16)]]))
	s.forma(Svg.ret(0, 2.35, 2, 0.7), s.linear(Vector2(0, 2.35), Vector2(0, 3), [[0.0, mesa.darkened(0.3)], [1.0, mesa.darkened(0.02)]]))
	s.borrao(Vector2(1.12, 2.66), 0.95, 0.1, Color(0, 0, 0, 0.6))
	s.borrao(Vector2(1.72, 1.6), 0.35, 1.0, Color(0, 0, 0, 0.22))
	CapaReal._folha(im, s, w, h)
	var prop: Array = {"fita": [0.27, 1.16, 1.8], "disco": [0.13, 1.3, 1.78], "lata": [0.12, 1.32, 1.8], "colecao": [0.5, 1.02, 1.62]}.get(tipo, [0.2, 1.2, 1.8])
	var u := w * 0.5
	var lx := int(prop[0] * u)
	var fx := int(prop[1] * u)
	var alt := int(prop[2] * u * 1.17)
	var x0 := (w - lx - fx) / 2
	var y0 := int(2.64 * u) - alt
	var face: Image = capa.duplicate()
	face.convert(Image.FORMAT_RGBA8)
	var b := Svg.new()    # acabamento da frente
	match tipo:
		"fita":
			b.traco(Svg.ret(0.02, 0.02, 1.96, 2.96), Color(1, 1, 1, 0.35), 0.03)
			b.pinta(Svg.ret(0, 2.76, 2, 0.24), Color(c[0].darkened(0.4), 0.94))
			b.pinta(Letras.caminho("VHS", "Michroma", 0.13, Vector2(0.12, 2.93), 0.0), Color.WHITE)
			b.pinta(Letras.caminho("HI-FI  ESTÉREO", "LibreFranklin:wght=600", 0.09, Vector2(1.88, 2.92), 1.0), c[3])
			b.pinta(Svg.oval(Vector2(1.68, 0.36), 0.2, 0.2), Color("f3d43a"))
			b.pinta(Letras.caminho("ALUGUE", "LibreFranklin:wght=800", 0.08, Vector2(1.68, 0.36), 0.5), Color("1b1b1b"))
			b.pinta(Letras.caminho("48 HORAS", "LibreFranklin:wght=800", 0.062, Vector2(1.68, 0.44), 0.5), Color("1b1b1b"))
		"disco":
			b.pinta(Svg.ret(0, 0, 2, 0.17), c[3].darkened(0.1))
			b.pinta(Letras.caminho("DISCO DE ALTA DEFINIÇÃO", "LibreFranklin:wght=700", 0.078, Vector2(1, 0.115), 0.5, 0.05), Color.WHITE)
			b.traco(Svg.ret(0.01, 0.01, 1.98, 2.98, 0.03), Color(1, 1, 1, 0.4), 0.022)
		"lata":
			for i in 5: b.traco(Svg.ret(0.03 + i * 0.008, 0.03 + i * 0.008, 1.94 - i * 0.016, 2.94 - i * 0.016, 0.06), Color(1, 1, 1, 0.16 - i * 0.03), 0.02)
			b.forma(Svg.reta(CapaAutor._p([0.1, 0, 0.9, 0, 0.3, 3, -0.5, 3])), "#ffffff", 0.13)
		"colecao":
			b.pinta(Svg.ret(0, 0, 2, 0.3), c[3])
			b.pinta(Letras.caminho("A COLEÇÃO COMPLETA", "LibreFranklin:wght=800", 0.13, Vector2(1, 0.2), 0.5, 0.05), c[0])
			b.traco(Svg.ret(0.05, 0.05, 1.9, 2.9), c[3], 0.025)
	b.forma(Svg.reta(CapaAutor._p([1.2, 0, 1.75, 0, 0.75, 3, 0.2, 3])), b.linear(Vector2(0, 0), Vector2(0, 3), [[0.0, Color(1, 1, 1, 0.16)], [1.0, Color(1, 1, 1, 0.02)]]))
	CapaReal._folha(face, b, w, h)
	if tipo == "colecao":   # três lombadas, uma por capítulo
		var parte := lx / 3
		for i in 3:
			var cs := c.map(func(x: Color): return Color.from_hsv(fposmod(x.h + i * 0.13, 1.0), x.s, x.v))
			_face(im, _lombada(e, cs, tipo, maxi(6, parte), alt), x0 + i * parte, parte, y0, alt, 0.9 + i * 0.033, 0.933 + i * 0.033)
		lx = parte * 3
	else: _face(im, _lombada(e, c, tipo, maxi(6, lx), alt), x0, lx, y0, alt, 0.93, 1.0)
	_face(im, face, x0 + lx, fx, y0, alt, 1.0, 0.95)
	var q := Svg.new()
	var qx := (x0 + lx) / u
	q.forma(Svg.ret(qx - 0.05, y0 / u, 0.05, alt / u), q.linear(Vector2(qx - 0.05, 0), Vector2(qx, 0), [[0.0, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.35)]]))
	q.pinta(Svg.ret(qx, y0 / u, 0.008, alt / u), Color(1, 1, 1, 0.4))
	CapaReal._folha(im, q, w, h)
	return im


static func _moldura(im: Image, capa: Image, c: Array, w: int, h: int) -> Image:
	var par: Color = c[1].lerp(Color("8f8a80"), 0.55)
	im.fill(par)
	var s := Svg.new()
	s.forma(Svg.ret(0, 0, 2, 3), s.radial(Vector2(1, 0.4), 2.4, [[0.0, Color(1, 0.95, 0.82, 0.55)], [0.5, Color(1, 1, 1, 0.05)], [1.0, Color(0, 0, 0, 0.45)]]))
	s.pinta(Svg.ret(0, 2.78, 2, 0.22), par.darkened(0.55))
	s.pinta(Svg.ret(0, 2.76, 2, 0.025), par.lightened(0.25))
	s.borrao(Vector2(1.05, 1.55), 0.85, 1.2, Color(0, 0, 0, 0.5))
	s.forma(Svg.ret(0.24, 0.3, 1.52, 2.24), s.linear(Vector2(0.24, 0.3), Vector2(1.76, 2.54), [[0.0, Color("2c2622")], [0.5, Color("0f0d0c")], [1.0, Color("332b26")]]))
	s.pinta(Svg.ret(0.3, 0.36, 1.4, 2.12), Color("f4f0e6"))
	CapaReal._folha(im, s, w, h)
	var g: Image = capa.duplicate()
	g.convert(Image.FORMAT_RGBA8)
	g.resize(int(w * 0.62), int(w * 0.93), Image.INTERPOLATE_LANCZOS)
	im.blit_rect(g, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(int(w * 0.19), int(w * 0.245)))
	s = Svg.new()
	s.forma(Svg.reta(CapaAutor._p([0.3, 0.36, 1.1, 0.36, 0.3, 1.7])), "#ffffff", 0.1)
	s.forma(Svg.ret(0.24, 0.3, 1.52, 0.02), "#ffffff", 0.35)
	CapaReal._folha(im, s, w, h)
	return im


static func _ponto(im: Image, capa: Image, c: Array, w: int, h: int) -> Image:
	var noite: Color = c[0].lerp(Color("10141c"), 0.6)
	im.fill(noite)
	var s := Svg.new()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 26: s.borrao(Vector2(r.randf() * 2, 0.5 + r.randf() * 1.6), r.randf_range(0.05, 0.13), r.randf_range(0.05, 0.13), Color([c[3], c[2], Color("ffb35c")][i % 3], 0.4))
	s.forma(Svg.ret(0, 2.5, 2, 0.5), s.linear(Vector2(0, 2.5), Vector2(0, 3), [[0.0, noite.lightened(0.2)], [1.0, noite.darkened(0.3)]]))
	s.borrao(Vector2(1, 2.68), 0.95, 0.13, Color(c[2], 0.5))
	s.borrao(Vector2(1, 1.4), 1.0, 1.45, Color(c[2], 0.32))
	s.pinta(Svg.ret(0.26, 2.4, 0.07, 0.3) + Svg.ret(1.67, 2.4, 0.07, 0.3), Color("20242a"))
	s.forma(Svg.ret(0.24, 0.24, 1.52, 2.24, 0.05), s.linear(Vector2(0.24, 0), Vector2(1.76, 0), [[0.0, Color("565d66")], [0.5, Color("262a30")], [1.0, Color("4a5058")]]))
	CapaReal._folha(im, s, w, h)
	var g: Image = capa.duplicate()
	g.convert(Image.FORMAT_RGBA8)
	g.resize(int(w * 0.68), int(w * 1.02), Image.INTERPOLATE_LANCZOS)
	g.adjust_bcs(1.12, 1.0, 1.05)
	im.blit_rect(g, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(int(w * 0.16), int(w * 0.165)))
	s = Svg.new()
	s.forma(Svg.reta(CapaAutor._p([1.0, 0.33, 1.5, 0.33, 0.7, 2.37, 0.32, 2.37, 0.32, 2.0])), "#ffffff", 0.08)
	CapaReal._folha(im, s, w, h)
	return im
