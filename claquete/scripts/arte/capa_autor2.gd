class_name CapaAutor2
extends RefCounted
## Segunda leva das ideias de autor: palco, corredor, vertigem, carta, mapa do metrô, cinema de rua, investigação, cabine de fotos,
## papel em camadas, iceberg, porta para outro mundo, radar, cédula, folha de contato... CapaAutor chama daqui o que não é dele.

## Estas recebem a revelação de cinema (brilho, vinheta e cor única) no fim.
const FILMADAS := ["au_holofote", "au_corredor", "au_monstro", "au_porta", "au_fundo", "au_baloes", "au_trilho", "au_iceberg", "au_fosforos", "au_marquise", "au_synth", "au_elevador"]
const SEM_NOMES := ["au_livro", "au_contato", "au_arcade", "au_marquise", "au_cabine", "au_celular", "au_envelope", "au_metro", "au_figurinha", "au_cedula"]
const CARAS := ["neutro", "sorriso", "surpresa", "furia", "tristeza", "medo", "riso", "olhos_fechados", "charme", "grito"]


## [índice, x, y da cabeça, escala (meia cabeça), giro do rosto, corpo inteiro]
static func lugares(comp: String, n: int) -> Array:
	var v := []
	match comp:
		"au_holofote": v = [[0, 1.0, 2.06 - 14.6 * 0.056, 0.056, 0, true]]
		"au_corredor": v = [[0, 1.0, 1.62 - 14.6 * 0.034, 0.034, 0, true]]
		"au_espiral": v = [[0, 1.0, 1.36 - 14.6 * 0.03, 0.03, 0, true]]
		"au_teclado": v = [[0, 1.0, 1.72 - 14.6 * 0.058, 0.058, 14, true]]
		"au_elevador": v = [[1, 1.17, 1.02, 0.25, -16, false], [0, 0.84, 1.12, 0.27, 14, false]]
		"au_tabuleiro": for i in mini(n, 4): v.append([i, [0.96, 1.52, 0.42, 1.2][i], [2.34, 1.94, 1.78, 1.52][i] - 14.6 * [0.078, 0.06, 0.053, 0.042][i], [0.078, 0.06, 0.053, 0.042][i], [8, -14, 14, 0][i], true])
		"au_marquise": for i in mini(n, 3): v.append([i, [0.98, 1.26, 0.7][i], 2.5 - 14.6 * 0.048, 0.048, [0, -16, 16][i], true])
		"au_monstro": v = [[0, 1.0, 2.36 - 14.6 * 0.03, 0.03, 0, true]]
		"au_livro": v = [[0, 1.0, 1.72, 0.34, 16, false]]
		"au_domino": v = [[0, 0.32, 1.42 - 14.6 * 0.031, 0.031, 18, true]]
		"au_tarja": v = [[0, 1.0, 1.24, 0.92, 0, false]]
		"au_synth": v = [[0, 1.0, 2.3 - 14.6 * 0.056, 0.056, 0, true]]
		"au_camadas": v = [[0, 1.0, 1.5 - 14.6 * 0.03, 0.03, 0, true]]
		"au_porta": v = [[0, 1.0, 2.0 - 14.6 * 0.042, 0.042, 0, true]]
		"au_barras": v = [[0, 1.0, 1.08, 0.66, 8, false]]
		"au_iceberg": v = [[0, 1.0, 0.63 - 14.6 * 0.019, 0.019, 0, true]]
		"au_celular": v = [[0, 1.0, 1.0, 0.3, 10, false]]
		"au_arcade": v = [[0, 0.72, 2.32 - 14.6 * 0.09, 0.09, 14, true]]
		"au_cedula": v = [[0, 1.0, 1.1, 0.42, 14, false]]
		"au_fundo": v = [[0, 1.0, 1.62, 0.042, 12, true]]
		"au_radar": v = [[0, 1.0, 1.1, 0.5, 0, false]]
		"au_raiox": v = [[0, 1.0, 1.02, 0.6, 14, false]]
		"au_teia": v = [[0, 1.0, 1.04, 0.24, 6, false]]
		"au_baloes": v = [[0, 1.0, 1.5, 0.044, 0, true]]
		"au_figurinha": v = [[0, 1.0, 1.06, 0.38, 12, false]]
		"au_trilho": v = [[0, 1.0, 2.12 - 14.6 * 0.05, 0.05, 0, true]]
	return v


static func _sela(im: Image, s: Svg, w: int, h: int) -> Svg:
	CapaReal._folha(im, s, w, h)
	return Svg.new()


## Um rosto em quadro próprio, já do tamanho certo: serve para foto, medalhão, tira e celular.
static func _foto(e: Dictionary, c: Array, i: int, a: Rect2, w: int, fundo: Color, op := {}, zoom := 1.0, cinza := false) -> Image:
	var lw := maxi(8, int(ceilf(a.size.x * w * 0.5)))
	var lh := lw * 3 / 2
	var alt := mini(lh, int(ceilf(a.size.y * w * 0.5)))
	var meio := alt / float(lw)     # metade da altura útil, em unidades da folha
	var im := Image.create_empty(lw, lh, false, Image.FORMAT_RGBA8)
	im.fill(fundo)
	var g: Dictionary = e.pers[i % e.pers.size()].duplicate()
	g.op = g.op.duplicate()
	g.op.merge(op, true)
	var q := [0, 1.0 + op.get("dx", 0.0), meio * 0.96, 0.62 * zoom * minf(1.0, meio), op.get("giro", 0), false]
	CapaReal._poe(im, CapaReal._gente({"pers": [g], "trato": "pb" if cinza else e.trato}, c, q, lw, lh, "estudio", e.lado, 0.3))
	if cinza: im.adjust_bcs(1.0, 1.1, 0.0)
	return im.get_region(Rect2i(0, 0, lw, alt))


static func _cola(im: Image, g: Image, a: Rect2, w: int) -> void:
	im.blit_rect(g, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(a.position * w * 0.5))


static func _oval_foto(im: Image, g: Image, a: Rect2, w: int) -> void:
	var s := Svg.new()
	s.pinta(Svg.oval(Vector2(1, float(g.get_height()) / g.get_width()), 0.98, 0.98 * float(g.get_height()) / g.get_width()), Color.WHITE)
	var m := s.imagem(g.get_width(), g.get_height(), Rect2(0, 0, 2, 2.0 * g.get_height() / g.get_width()), false)
	m.convert(Image.FORMAT_RGBA8)
	im.blend_rect_mask(g, m, Rect2i(0, 0, g.get_width(), g.get_height()), Vector2i(a.position * w * 0.5))


static func _p(v: Array) -> PackedVector2Array:
	return CapaAutor._p(v)


## Mancha irregular fechada, em volta de um ponto.
static func _mancha(r: RandomNumberGenerator, o: Vector2, rx: float, ry: float, n: int, treme: float) -> String:
	var p := PackedVector2Array()
	var f := r.randf() * TAU
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + sin(a * 3.0 + f) * treme * 0.6 + r.randf_range(-treme, treme) * 0.6
		p.append(o + Vector2(cos(a) * rx, sin(a) * ry) * k)
	return Svg.curva(p, true)


static func _pes(e: Dictionary, i: int, pose: String) -> Dictionary:
	return CapaAutor._com_pose(e, i, pose)


static func _corpo(im: Image, e: Dictionary, c: Array, q: Array, pose: String, luz: String, w: int, h: int, forca := 0.5) -> void:
	var x := _pes(e, q[0], pose)
	CapaReal._poe(im, CapaReal._gente({"pers": x.pers, "trato": e.trato}, c, q, w, h, luz, e.lado, forca))


static func _breu(im: Image, e: Dictionary, q: Array, pose: String, cor: Color, w: int, h: int) -> void:
	CapaReal._poe(im, CapaAutor._vulto(_pes(e, q[0], pose), q, cor, w, h))


static func cena(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> Image:
	var s := Svg.new()
	var claro: Color = c[2]
	var breu: Color = c[0].darkened(0.55)
	var P := CapaAutor._papel(e, c)
	match e.comp:
		"au_holofote":
			im.fill(breu)
			var pano: Color = c[3].lerp(Color("a01826"), 0.35).darkened(0.25)
			for i in 26:
				var x := i * 0.08
				s.forma(Svg.ret(x, 0, 0.083, 2.0), s.linear(Vector2(x, 0), Vector2(x + 0.08, 0), [[0.0, pano.darkened(0.75)], [0.45 + 0.2 * sin(i * 2.1), pano], [1.0, pano.darkened(0.8)]]))
			s.forma(Svg.ret(0, 0, 2, 2.0), s.linear(Vector2(0, 0), Vector2(0, 2.0), [[0.0, Color(breu, 0.95)], [0.5, Color(breu, 0.35)], [1.0, Color(breu, 0.75)]]))
			var tabua := Color("6b4226").lerp(c[1], 0.3)
			s.forma(Svg.ret(0, 1.9, 2, 1.1), s.linear(Vector2(0, 1.9), Vector2(0, 3), [[0.0, tabua.darkened(0.45)], [1.0, tabua.darkened(0.8)]]))
			for i in 15: s.traco(Svg.reta(_p([1.0 + (i - 7) * 0.13, 1.9, 1.0 + (i - 7) * 0.42, 3.0]), false), Color(0, 0, 0, 0.35), 0.007)
			var luz: Color = claro.lerp(Color.WHITE, 0.4)
			var topo: float = 1.0 + e.lado * 0.62
			s.forma(Svg.reta(_p([topo - 0.05, -0.05, topo + 0.05, -0.05, 1.56, 2.08, 0.44, 2.08])), s.linear(Vector2(topo, 0), Vector2(1, 2.1), [[0.0, Color(luz, 0.75)], [1.0, Color(luz, 0.12)]]))
			s.borrao(Vector2(1, 2.08), 0.78, 0.22, Color(luz, 0.75))
			s.pinta(Svg.oval(Vector2(1, 2.08), 0.56, 0.115), Color(luz, 0.62))
			s = _sela(im, s, w, h)
			for q in qs:
				s.borrao(Vector2(1.0 - e.lado * 0.12, 2.08), 0.3, 0.035, Color(0, 0, 0, 0.7))
				s = _sela(im, s, w, h)
				_corpo(im, e, c, q, ["aceno", "danca", "vitoria", "relaxado"][int(e.semente) % 4], "cinema", w, h)
			for i in 9: s.pinta(Svg.oval(Vector2(0.1 + i * 0.225, 3.0), 0.1, 0.13), breu.darkened(0.5))
		"au_corredor":
			var o := Vector2(1.0, 1.2)
			var par: Color = c[1].lerp(c[0], 0.35)
			im.fill(breu)
			var pt := func(x: float, y: float, z: float) -> Vector2: return o + Vector2(x, y) / z
			var n := 9
			for i in range(n, 0, -1):
				var z0 := 1.0 + (i - 1) * 0.72
				var z1 := 1.0 + i * 0.72
				var es := float(i) / n
				var cl := par.lerp(claro, es * 0.55)
				s.pinta(Svg.reta(PackedVector2Array([pt.call(-1.3, 1.7, z0), pt.call(1.3, 1.7, z0), pt.call(1.3, 1.7, z1), pt.call(-1.3, 1.7, z1)])), (c[3] if i % 2 else c[3].darkened(0.3)).lerp(claro, es * 0.25))
				s.pinta(Svg.reta(PackedVector2Array([pt.call(-1.3, -2.0, z0), pt.call(1.3, -2.0, z0), pt.call(1.3, -2.0, z1), pt.call(-1.3, -2.0, z1)])), cl.darkened(0.45))
				for k in [-1.0, 1.0]:
					s.pinta(Svg.reta(PackedVector2Array([pt.call(1.3 * k, -2.0, z0), pt.call(1.3 * k, 1.7, z0), pt.call(1.3 * k, 1.7, z1), pt.call(1.3 * k, -2.0, z1)])), cl.darkened(0.1 if k > 0 else 0.25))
					var a := lerpf(z0, z1, 0.22)
					var b := lerpf(z0, z1, 0.78)
					var aberta: bool = r.randf() < 0.24
					s.pinta(Svg.reta(PackedVector2Array([pt.call(1.29 * k, -1.0, a), pt.call(1.29 * k, 1.7, a), pt.call(1.29 * k, 1.7, b), pt.call(1.29 * k, -1.0, b)])), claro if aberta else cl.darkened(0.55))
					if not aberta: s.pinta(Svg.oval(pt.call(1.28 * k, 0.45, lerpf(a, b, 0.2)), 0.02 / a, 0.02 / a), claro)
			var fz := 1.0 + n * 0.72
			var ini: Vector2 = pt.call(-1.3, -2.0, fz)
			s.pinta(Svg.ret(ini.x, ini.y, 2.6 / fz, 3.7 / fz), claro.lerp(Color.WHITE, 0.5))
			s.borrao(o, 0.55, 0.75, Color(claro.lerp(Color.WHITE, 0.4), 0.75))
			s.forma(Svg.ret(0, 0, 2, 3), s.radial(o, 1.9, [[0.0, Color(breu, 0.0)], [0.35, Color(breu, 0.12)], [1.0, Color(breu, 0.93)]]))
			s = _sela(im, s, w, h)
			for q in qs:
				s.forma(Svg.reta(_p([0.93, 1.62, 1.07, 1.62, 1.3, 2.5, 0.7, 2.5])), s.linear(Vector2(0, 1.6), Vector2(0, 2.5), [[0.0, Color(breu, 0.85)], [1.0, Color(breu, 0.0)]]))
				s = _sela(im, s, w, h)
				_breu(im, e, q, "parado", breu, w, h)
		"au_espiral":
			im.fill(P[0])
			var o := Vector2(1.0, 1.15)
			var gira := r.randf() * TAU
			for b in 5:   # braços da espiral, que engrossam para fora
				var fora := PackedVector2Array()
				var dentro := PackedVector2Array()
				for k in 80:
					var t := k / 79.0
					var raio := 0.075 * exp(t * 3.45)
					var a: float = gira + TAU * b / 5.0 + t * 5.2 * e.lado
					fora.append(o + Vector2.from_angle(a) * raio)
					dentro.append(o + Vector2.from_angle(a + TAU / 10.0) * raio)
				dentro.reverse()
				fora.append_array(dentro)
				s.pinta(Svg.reta(fora), P[1] if b != 2 else c[3])
			s.borrao(o, 0.4, 0.4, Color(P[0], 0.55))
			s = _sela(im, s, w, h)
			for q in qs: _breu(im, e, q, ["danca", "vitoria", "recua"][int(e.semente) % 3], c[0].darkened(0.3) if P[0].get_luminance() > 0.3 else c[3].lightened(0.2), w, h)
		"au_envelope":
			var kraft: Color = Color("e9dcc0").lerp(claro, 0.3)
			im.fill(c[1])
			s.borrao(Vector2(1.03, 1.42), 1.0, 1.4, Color(0, 0, 0, 0.45))
			s.pinta(Svg.ret(0.13, 0.17, 1.74, 2.36, 0.03), kraft)
			s.recorta(Svg.ret(0.13, 0.17, 1.74, 2.36, 0.03) )
			for i in 60:   # listras do correio aéreo
				var cor: Color = [c[3], kraft, c[0], kraft][i % 4]
				var t := i * 0.16
				s.pinta(Svg.reta(_p([t - 1.2, 0.17, t - 1.12, 0.17, t - 1.2, 0.27, t - 1.28, 0.27])) + Svg.reta(_p([t - 1.2, 2.43, t - 1.12, 2.43, t - 1.2, 2.53, t - 1.28, 2.53])), cor)
				s.pinta(Svg.reta(_p([0.13, t, 0.23, t - 0.08, 0.23, t, 0.13, t + 0.08])) + Svg.reta(_p([1.77, t, 1.87, t - 0.08, 1.87, t, 1.77, t + 0.08])), cor)
			s.fecha()
			for y in [0.62, 0.72, 0.82]: s.traco(Svg.reta(_p([0.34, y, 0.84 - (y - 0.6), y]), false), Color(c[0], 0.5), 0.007)
			s.pinta(Letras.caminho("POR AVIÃO", "LibreFranklin:wght=800", 0.08, Vector2(0.34, 0.5), 0.0, 0.06), c[3])
			var a := Rect2(1.06, 0.42, 0.6, 0.76)
			s.pinta(Svg.ret(a.position.x + 0.015, a.position.y + 0.02, a.size.x, a.size.y), Color(0, 0, 0, 0.25))
			var den := Svg.ret(a.position.x, a.position.y, a.size.x, a.size.y)
			s.pinta(den, Color("fbf7ec"))
			for i in 11: for y in [a.position.y, a.end.y]: s.pinta(Svg.oval(Vector2(a.position.x + 0.03 + i * 0.054, y), 0.016, 0.016), kraft)
			for i in 14: for x in [a.position.x, a.end.x]: s.pinta(Svg.oval(Vector2(x, a.position.y + 0.03 + i * 0.054), 0.016, 0.016), kraft)
			for i in 5: s.traco(Svg.reta(_p([0.4, 1.86 + i * 0.13 , 1.6 , 1.86 + i * 0.13]), false), Color(c[0], 0.0), 0.004)
			s = _sela(im, s, w, h)
			var f := Rect2(1.11, 0.47, 0.5, 0.66)
			_cola(im, _foto(e, c, 0, f, w, c[1].lerp(c[2], 0.35), {"giro": 14}, 0.95), f, w)
			rostos.append(Rect2(1.18, 0.55, 0.36, 0.5))
			quem.append(0)
			var ti := Color(c[0], 0.72)
			s.em(Vector2(0.98, 0.9), 1.0, -14)
			s.traco(Svg.oval(Vector2.ZERO, 0.23, 0.23) + Svg.oval(Vector2.ZERO, 0.155, 0.155), ti, 0.012)
			s.pinta(Letras.caminho(str(e.get("ano", "EXPRESSO")), "SpecialElite", 0.07, Vector2(0, 0.022), 0.5), ti)
			for i in 5:
				var pts := PackedVector2Array()
				for k in 9: pts.append(Vector2(0.24 + k * 0.075, -0.15 + i * 0.07 + sin(k * 1.5) * 0.018))
				s.traco(Svg.curva(pts), ti, 0.011)
			s.fecha()
			if e.semente % 2: CapaAutor._simbolo(s, "coracao", Vector2(0.52, 1.42), 0.3, c[3].darkened(0.15), c[3], c[0], -12)
			else: CapaAutor._simbolo(s, "aviao", Vector2(0.52, 1.4), 0.42, c[0], c[3], c[1], -16)
		"au_mapa": _mapa(im, e, c, r, w, h, rostos, quem)
		"au_teclado":
			im.fill(P[0])
			s.borrao(Vector2(1, 1.1), 1.2, 1.1, Color(c[3], 0.35))
			s = _sela(im, s, w, h)
			for i in 8:   # teclas em perspectiva
				var x0 := 1.0 + (i - 4) * 0.22
				var x1 := 1.0 + (i - 4) * 0.42
				var tom: Color = Color("f7f2e6").lerp(claro, 0.25)
				if i == 4 + int(e.semente) % 2 - 1: tom = c[3]
				s.forma(Svg.reta(_p([x0 + 0.004, 1.62, x0 + 0.216, 1.62, x1 + 0.41, 3.1, x1 + 0.01, 3.1])), s.linear(Vector2(0, 1.62), Vector2(0, 3), [[0.0, tom.darkened(0.3)], [0.3, tom], [1.0, tom.darkened(0.12)]]))
			for i: int in [1, 2, 4, 5, 6, 8]:
				var x0 := 1.0 + (i - 4) * 0.22
				var x1 := 1.0 + (i - 4) * 0.33
				s.pinta(Svg.reta(_p([x0 - 0.05, 1.62, x0 + 0.09, 1.62, x1 + 0.14, 2.42, x1 - 0.07, 2.42])), Color(0, 0, 0, 0.35))
				s.pinta(Svg.reta(_p([x0 - 0.07, 1.6, x0 + 0.07, 1.6, x1 + 0.1, 2.36, x1 - 0.1, 2.36])), Color("0b0b0e"))
				s.forma(Svg.reta(_p([x0 - 0.05, 1.6, x0 + 0.05, 1.6, x1 + 0.07, 2.28, x1 - 0.07, 2.28])), s.linear(Vector2(0, 1.6), Vector2(0, 2.3), [[0.0, Color(1, 1, 1, 0.02)], [1.0, Color(1, 1, 1, 0.22)]]))
			s = _sela(im, s, w, h)
			for q in qs: _corpo(im, e, c, q, ["danca", "corre", "relaxado"][int(e.semente) % 3], "estudio", w, h, 0.4)
		"au_elevador":
			im.fill(c[1].lerp(claro, 0.25))
			CapaReal._claro(im, Vector2(1, 0.6), Vector2(0.7, 0.7), Color(claro, 0.8), w, h)
			for q in qs: CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.6))
			var aco: Color = Color("9aa3ab").lerp(c[1], 0.35)
			for k in [0, 1]:
				var x: float = [-0.02, 1.38][k]
				s.forma(Svg.ret(x, 0.5, 0.64, 2.6), s.linear(Vector2(x, 0), Vector2(x + 0.64, 0), [[0.0, aco.darkened(0.5)], [0.35, aco.lightened(0.15)], [0.6, aco.darkened(0.1)], [1.0, aco.darkened(0.45)]]))
				for i in 26: s.traco(Svg.reta(_p([x + r.randf() * 0.64, 0.5, x + r.randf() * 0.64, 3.0]), false), Color(1, 1, 1, 0.045), 0.004)
				s.forma(Svg.ret([0.62, 1.26][k], 0.5, 0.12, 2.6), s.linear(Vector2([0.62, 1.38][k], 0), Vector2([0.74, 1.26][k], 0), [[0.0, Color(0, 0, 0, 0.6)], [1.0, Color(0, 0, 0, 0)]]))
			s.forma(Svg.ret(0, 0, 2, 0.5), s.linear(Vector2(0, 0), Vector2(0, 0.5), [[0.0, breu], [1.0, c[0].lerp(aco, 0.25)]]))
			s.pinta(Svg.ret(0.72, 0.14, 0.56, 0.25, 0.02), Color("0a0a0c"))
			s.pinta(Letras.caminho(["13", "7", "S2", "21", "4"][int(e.semente) % 5], "VT323", 0.27, Vector2(1.08, 0.35), 0.5), Color("ff5136"))
			s.pinta(Svg.reta(_p([0.8, 0.3, 0.87, 0.2, 0.94, 0.3]) if e.lado > 0 else _p([0.8, 0.22, 0.87, 0.32, 0.94, 0.22])), Color("ff5136"))
			s.borrao(Vector2(1, 0.27), 0.5, 0.22, Color("ff5136", 0.25))
			s.forma(Svg.ret(0, 1.95, 2, 1.1), s.linear(Vector2(0, 1.95), Vector2(0, 2.45), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.92)]]))
		"au_metro": _metro(s, im, c, P, r)
		"au_tabuleiro":
			im.fill(P[0])
			var hz := 1.06
			s.forma(Svg.ret(0, 0, 2, hz + 0.02), s.linear(Vector2(0, 0), Vector2(0, hz), [[0.0, c[0].darkened(0.2)], [1.0, c[1]]]))
			s.borrao(Vector2(1.0, hz), 1.3, 0.4, Color(c[3], 0.7))
			s.pinta(Svg.ret(0, hz, 2, 2), claro.lerp(c[1], 0.15))
			for j in 12:
				var z0 := 0.32 * pow(1.36, j) * 0.115
				var z1 := 0.32 * pow(1.36, j + 1) * 0.115
				for i in range(-9, 9):
					if (i + j) % 2 == 0: continue
					s.pinta(Svg.reta(_p([1.0 + i * z0 * 1.9, hz + z0 * 1.55, 1.0 + (i + 1) * z0 * 1.9, hz + z0 * 1.55, 1.0 + (i + 1) * z1 * 1.9, hz + z1 * 1.55, 1.0 + i * z1 * 1.9, hz + z1 * 1.55])), c[0].darkened(0.2))
			s = _sela(im, s, w, h)
			for i in range(qs.size() - 1, -1, -1):
				var q: Array = qs[i]
				var y: float = q[2] + 14.6 * q[3]
				var k: float = q[3]
				s.forma(Svg.reta(PackedVector2Array([Vector2(q[1] - k * 1.6, y), Vector2(q[1] + k * 1.6, y), Vector2(q[1] + k * 2.2 - e.lado * k * 9, y + k * 5.4), Vector2(q[1] - k * 2.6 - e.lado * k * 9, y + k * 5.4)])), s.linear(Vector2(0, y), Vector2(0, y + k * 5.4), [[0.0, Color(0, 0, 0, 0.62)], [1.0, Color(0, 0, 0, 0)]]))
				s = _sela(im, s, w, h)
				_corpo(im, e, c, q, ["heroi", "cruzados", "sentinela", "uma_mao"][i], "contra", w, h, 0.45)
		"au_marquise": _marquise(im, e, c, qs, r, w, h)
		"au_monstro":
			im = CapaReal._tela(amb, c, e.semente, 2.1, w, h)
			CapaReal.revela(im, c, 0.4, e.trato == "pb")
			CapaReal._claro(im, Vector2(1, 1.25), Vector2(1.15, 1.2), Color(claro.lerp(c[3], 0.35), 0.75), w, h)
			var bicho: String = e.motivo if e.motivo in ["polvo", "aranha", "robo", "lobo", "coruja", "cobra", "tigre", "caveira", "corvo", "morcego", "elefante", "baleia", "coroa", "relogio", "olho", "gato", "mao"] else ["polvo", "aranha", "robo", "lobo", "coruja", "caveira"][int(e.semente) / 3 % 6]
			var tom: Color = breu.lerp(c[1], 0.3)
			CapaAutor._simbolo(s, bicho, Vector2(1, 1.24), 1.75, tom, c[3].lightened(0.25), tom.darkened(0.3))
			s = _sela(im, s, w, h)
			for i in 5: s.borrao(Vector2(r.randf() * 2, 1.75 + r.randf() * 0.35), 0.8, 0.14, Color(c[1].lerp(claro, 0.5), 0.45))
			s.pinta(Svg.curva(_p([-0.2, 2.52, 0.4, 2.4, 1.0, 2.345, 1.6, 2.42, 2.2, 2.5, 2.2, 3.2, -0.2, 3.2]), true), breu.darkened(0.3))
			for i in 60:
				var x := r.randf() * 2
				s.traco(Svg.reta(_p([x, 2.46, x + r.randf_range(-0.03, 0.03), 2.4 - r.randf() * 0.05]), false), breu.darkened(0.3), 0.008)
			s = _sela(im, s, w, h)
			for q in qs: _breu(im, e, q, "sentinela", breu.darkened(0.3), w, h)
		"au_livro": im = _livro(e, c, qs, amb, r, w, h)
		"au_domino":
			im.fill(P[0])
			s.forma(Svg.ret(0, 1.35, 2, 1.7), s.linear(Vector2(0, 1.35), Vector2(0, 3), [[0.0, P[0].darkened(0.3)], [0.4, P[0].darkened(0.08)], [1.0, P[0]]]))
			if e.lado < 0.0: s.abre('transform="translate(2,0) scale(-1,1)"')
			for i in 9:
				var t := i / 8.0
				var k := lerpf(0.14, 0.66, t * t * 0.6 + t * 0.4)
				var pe := Vector2(lerpf(0.52, 1.62, t), lerpf(1.46, 2.62, t * t * 0.55 + t * 0.45))
				var gira := lerpf(4, -34, t)
				s.borrao(pe + Vector2(-k * 0.5, 0.01), k * 0.9, k * 0.13, Color(0, 0, 0, 0.45))
				s.em(pe, k, gira)
				s.pinta(Svg.ret(-0.24, -1.62, 0.16, 1.62, 0.05), c[0].darkened(0.2))
				s.pinta(Svg.ret(-0.14, -1.6, 0.8, 1.6, 0.09), c[3] if i == 8 else (claro if P[0] != claro else c[0]))
				var pinta: Color = c[0] if i == 8 or P[0] != claro else claro
				s.pinta(Svg.ret(-0.06, -0.82, 0.64, 0.03), pinta)
				for m in 2: for q in {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, 1], [-1, 1], [1, -1]], 5: [[-1, -1], [1, 1], [-1, 1], [1, -1], [0, 0]]}[1 + r.randi() % 5]: s.pinta(Svg.oval(Vector2(0.26 + q[0] * 0.19, -1.21 + m * 0.8 + q[1] * 0.21), 0.07, 0.07), pinta)
				s.fecha()
			if e.lado < 0.0: s.fecha()
			s = _sela(im, s, w, h)
			for q in qs: _breu(im, e, q, "recua" if e.semente % 2 else "corre", c[0].darkened(0.3) if P[0].get_luminance() > 0.3 else c[2], w, h)
		"au_investigacao": _investigacao(im, e, c, r, w, h, rostos, quem)
		"au_cabine":
			im.fill([c[3], c[1], c[2]][int(e.semente) % 3])
			var n: int = e.pers.size()
			var gx := 0.47
			s.borrao(Vector2(1.06, 1.3), 0.72, 1.4, Color(0, 0, 0, 0.42))
			s.pinta(Svg.ret(gx, 0.12, 1.06, 2.14, 0.012), Color("f8f4ea"))
			s = _sela(im, s, w, h)
			var cinza: bool = int(e.semente) / 3 % 2 == 0 or e.trato == "pb"
			var campo: Color = c[1].lerp(claro, 0.45) if not cinza else Color("b9b6b0")
			var caras := CARAS.duplicate()
			for i in 4:
				var a := Rect2(gx + 0.06, 0.18 + i * 0.505, 0.94, 0.48)
				var g := _foto(e, c, 0, a, w, campo, {"expr": caras.pop_at(r.randi() % caras.size()), "giro": r.randf_range(-22, 22), "dx": -0.32 if n > 1 and i != 2 else 0.0}, 0.92, cinza)
				if n > 1 and i != 2:
					var g2 := _foto(e, c, 1, a, w, Color(0, 0, 0, 0), {"expr": caras[r.randi() % caras.size()], "giro": r.randf_range(-24, 4), "dx": 0.36}, 0.88, cinza)
					g.blend_rect(g2, Rect2i(0, 0, g2.get_width(), g2.get_height()), Vector2i.ZERO)
				_cola(im, g, a, w)
				rostos.append(a.grow(-0.06))
				quem.append(0)
			if cinza: s.pinta(Svg.ret(gx, 0.12, 1.06, 2.14), Color(c[1], 0.1))
		"au_tarja":
			im.fill(P[0])
			var g := CapaAutor._base(e, c, qs, w, h, c[1].lerp(c[0], 0.4), "cinema")
			g.adjust_bcs(1.02, 1.15, 0.12)
			im.blit_rect(g, Rect2i(0, 0, w, h), Vector2i.ZERO)
			var gr: float = [-4.0, 0.0, 3.0][int(e.semente) % 3]
			s.em(Vector2(1, 1.02), 1.0, gr)
			s.pinta(Svg.ret(-1.4, -0.27, 2.8, 0.54), c[3])
			s.pinta(Svg.ret(-1.4, -0.31, 2.8, 0.018) + Svg.ret(-1.4, 0.292, 2.8, 0.018), c[3])
			s.fecha()
			s.forma(Svg.ret(0, 2.2, 2, 0.8), s.linear(Vector2(0, 2.1), Vector2(0, 2.9), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.95)]]))
			rostos.clear()
			quem.clear()
		"au_synth": _synth(im, e, c, qs, r, w, h)
		"au_camadas":
			var n := 7
			for i in n:
				var t := i / float(n - 1)
				var cor: Color = c[0].darkened(0.25).lerp(c[1], t * 2.0) if t < 0.5 else c[1].lerp(claro.lerp(c[3], 0.25), (t - 0.5) * 2.0)
				if i == 0:
					im.fill(cor)
					continue
				var o := Vector2(1.0, 1.14)
				var d := _mancha(r, o, lerpf(1.0, 0.36, t), lerpf(1.16, 0.48, t), 13 + i % 3, 0.085)
				s.pinta(d, cor)
				s.recorta(d)
				for k in 5: s.traco(d, Color(0, 0, 0, 0.1), 0.03 + k * 0.035, 'transform="translate(%s)"' % Svg.pt(Vector2(-0.012, 0.018)))
				s.fecha()
				s.traco(d, Color(1, 1, 1, 0.13), 0.005)
			s.pinta(Svg.oval(Vector2(1.0 + e.lado * 0.09, 1.0), 0.17, 0.17), c[3])
			var d2 := Svg.curva(_p([0.5, 1.6, 0.72, 1.5, 0.98, 1.485, 1.3, 1.54, 1.5, 1.62, 1.4, 1.75, 0.6, 1.75]), true)
			s.recorta(_mancha(r, Vector2(1, 1.14), 0.37, 0.5, 14, 0.03))
			s.pinta(d2, c[0].darkened(0.2))
			s.fecha()
			s = _sela(im, s, w, h)
			for q in qs: _breu(im, e, q, "parado", c[0].darkened(0.3), w, h)
		"au_guardachuvas":
			im.fill(c[1].lerp(c[0], 0.55))
			for i in 90: s.traco(Svg.reta(_p([r.randf() * 2, r.randf() * 3, r.randf() * 2, r.randf() * 3]), false), Color(claro, 0.012), 0.05)
			var alvo := 8 + int(e.semente) % 4
			var k := 0
			for y in 7: for x in 5:
				var o := Vector2(0.02 + x * 0.5 + 0.25 * (y % 2) + r.randf_range(-0.06, 0.06), 0.1 + y * 0.44 + r.randf_range(-0.05, 0.05))
				var tom: Color = c[0].darkened(r.randf_range(0.0, 0.4)) if k != alvo else c[3]
				var raio := r.randf_range(0.25, 0.3) if k != alvo else 0.33
				k += 1
				var a0 := r.randf() * TAU
				s.borrao(o + Vector2(0.05, 0.08), raio * 1.25, raio * 1.2, Color(0, 0, 0, 0.45))
				for i in 8:
					var a := a0 + TAU * i / 8
					var p1 := o + Vector2.from_angle(a) * raio
					var p2 := o + Vector2.from_angle(a + TAU / 8) * raio
					var m := o + Vector2.from_angle(a + TAU / 16) * raio * 0.86
					s.pinta("M%s L%s Q%s %s Z" % [Svg.pt(o), Svg.pt(p1), Svg.pt(m), Svg.pt(p2)], tom.lightened(0.05 + 0.13 * (0.5 + 0.5 * cos(a + 0.8))))
					s.traco(Svg.reta(PackedVector2Array([o, p1]), false), Color(1, 1, 1, 0.13), 0.005)
				s.pinta(Svg.oval(o, 0.014, 0.014), claro)
			for i in 260:
				var o := Vector2(r.randf() * 2, r.randf() * 3)
				s.traco(Svg.reta(PackedVector2Array([o, o + Vector2(0.012, 0.075)]), false), Color(claro, r.randf_range(0.15, 0.5)), 0.005)
			s.forma(Svg.ret(0, 2.1, 2, 0.9), s.linear(Vector2(0, 2.0), Vector2(0, 2.5), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.9)]]))
		"au_fosforos":
			im.fill(breu)
			var ac := 2 + int(e.semente) % 3
			var fx := 0.28 + ac * 0.24
			s.borrao(Vector2(fx, 1.05), 1.3, 1.2, Color(c[3], 0.55))
			for i in 7:
				var x := 0.28 + i * 0.24
				var perto := 1.0 - minf(1.0, absf(i - ac) * 0.24)
				var pau: Color = Color("d8b27a").lerp(breu, 0.75 - perto * 0.65)
				s.forma(Svg.ret(x - 0.035, 1.2, 0.07, 2.0), s.linear(Vector2(x - 0.035, 0), Vector2(x + 0.035, 0), [[0.0, pau.darkened(0.35)], [0.4, pau], [1.0, pau.darkened(0.45)]]))
				if i < ac:   # já queimados
					s.pinta(Svg.curva(_p([x - 0.035, 1.75, x - 0.03, 1.4, x - 0.02, 1.22, x + 0.03 + i * 0.012, 1.1, x + 0.05, 1.2, x + 0.032, 1.42, x + 0.035, 1.72]), true), Color("0c0909"))
					for k in 3: s.borrao(Vector2(x + 0.03 + k * 0.03, 0.95 - k * 0.2), 0.05 + k * 0.03, 0.16, Color(claro, 0.09))
				else: s.forma(Svg.oval(Vector2(x, 1.17), 0.062, 0.1), s.radial(Vector2(x - 0.02, 1.13), 0.12, [[0.0, Color(c[3].lerp(Color("c22a1c"), 0.5)).lightened(0.25 * perto)], [1.0, Color("5a0f0b").lerp(breu, 0.6 - perto * 0.5)]]))
				if i == ac:
					s.borrao(Vector2(x, 0.95), 0.34, 0.5, Color("ff9a2e", 0.75))
					for z in [[0.19, 0.72, "ff7a1a"], [0.13, 0.56, "ffc04a"], [0.07, 0.36, "fff6d0"]]: s.pinta(Svg.curva(_p([x, 1.24 - z[1], x + z[0] * 0.55, 1.24 - z[1] * 0.55, x + z[0], 1.24 - z[1] * 0.2, x, 1.27, x - z[0], 1.24 - z[1] * 0.2, x - z[0] * 0.45, 1.24 - z[1] * 0.6]), true), Color(z[2], 0.92))
		"au_porta":
			im = CapaReal._tela(amb, c, e.semente, 1.72, w, h)
			CapaReal.revela(im, c, 0.45, e.trato == "pb")
			im.adjust_bcs(0.62, 1.02, 0.7)
			var outro: String = ["filme_campo", "filme_espaco", "filme_mar", "filme_floresta", "filme_cidade", "filme_neve"].filter(func(x): return x != amb)[int(e.semente) % 5]
			var viva := [c[1].lerp(Color("2c6fb0"), 0.4), c[1].lerp(c[3], 0.4), claro.lerp(Color.WHITE, 0.2), c[3].lightened(0.1)]
			var la := CapaReal._tela(outro, viva, e.semente + 9, 1.7, w, h)
			la.adjust_bcs(1.25, 1.05, 1.25)
			var a := Rect2(0.62, 0.62, 0.76, 1.42)
			s.borrao(Vector2(1, 1.3), 0.85, 1.05, Color(claro, 0.55))
			s.forma(Svg.reta(_p([0.62, 2.04, 1.38, 2.04, 1.72, 2.62, 0.28, 2.62])), s.linear(Vector2(0, 2.04), Vector2(0, 2.62), [[0.0, Color(claro.lerp(Color.WHITE, 0.3), 0.85)], [1.0, Color(claro, 0.0)]]))
			s = _sela(im, s, w, h)
			CapaAutor._colar(im, la, Svg.ret(a.position.x, a.position.y, a.size.x, a.size.y), w, h)
			var bat: Color = Color("5b3a22").lerp(c[0], 0.3)
			s.pinta(Svg.ret(0.55, 0.54, 0.9, 0.08) + Svg.ret(0.55, 0.54, 0.075, 1.5) + Svg.ret(1.375, 0.54, 0.075, 1.5), bat)
			var k: float = e.lado
			var x0: float = 1.0 + k * 0.38
			s.pinta(Svg.reta(_p([x0, 0.62, x0 + k * 0.42, 0.5, x0 + k * 0.42, 2.24, x0, 2.04])), bat.lightened(0.12))
			for z in [[0.1, 0.42], [0.5, 0.9]]: s.traco(Svg.reta(_p([x0 + k * 0.07, lerpf(0.62, 2.04, z[0]), x0 + k * 0.35, lerpf(0.52, 2.21, z[0]), x0 + k * 0.35, lerpf(0.52, 2.21, z[1]), x0 + k * 0.07, lerpf(0.62, 2.04, z[1])])), bat.darkened(0.3), 0.014)
			s.pinta(Svg.oval(Vector2(x0 + k * 0.36, 1.4), 0.025, 0.03), Color("e8c25a"))
			s = _sela(im, s, w, h)
			for q in qs:
				s.forma(Svg.reta(_p([0.94, 2.0, 1.06, 2.0, 1.16, 2.5, 0.84, 2.5])), s.linear(Vector2(0, 2.0), Vector2(0, 2.5), [[0.0, Color(0, 0, 0, 0.75)], [1.0, Color(0, 0, 0, 0)]]))
				s = _sela(im, s, w, h)
				_breu(im, e, q, "parado", breu, w, h)
		"au_barras":
			var pap: Color = claro.lerp(Color.WHITE, 0.35)
			im.fill(pap)
			var g := CapaAutor._base(e, c, qs, w, h, pap.darkened(0.12), "estudio")
			var x := 0.16
			var d := ""
			var barras := []
			while x < 1.84:
				var z: float = [0.02, 0.035, 0.055, 0.085][r.randi() % 4]
				z = minf(z, 1.84 - x)
				if barras.size() % 2 == 0 or r.randf() < 0.5: d += Svg.ret(x, 0.22, z, 1.76 + (0.12 if barras.size() in [0, 1, 14, 15, 30, 31] else 0.0))
				barras.append(x)
				x += z + [0.014, 0.022, 0.034][r.randi() % 3]
			g.adjust_bcs(0.78, 1.25, 0.55)
			CapaAutor._colar(im, g, d, w, h)
			s.pinta(d, Color(c[0], 0.34))
			s.pinta(Letras.caminho("%d  %06d  %06d  %d" % [r.randi() % 9 + 1, r.randi() % 999999, r.randi() % 999999, r.randi() % 9], "LibreFranklin:wght=600", 0.13, Vector2(1, 2.14), 0.5, 0.08), c[0])
			s.pinta(Svg.ret(0.0, 1.38, 2, 0.018), Color(c[3], 0.95))
			s.borrao(Vector2(1, 1.39), 1.2, 0.08, Color(c[3], 0.7))
		"au_tinta":
			im.fill(claro.lerp(Color.WHITE, 0.2))
			s.borrao(Vector2(1, 1.1), 1.4, 1.6, Color(c[1], 0.12))
			s.traco(Svg.reta(_p([1, 0, 1, 3]), false), Color(0, 0, 0, 0.12), 0.012)
			for z in 2:
				var tom: Color = [c[0], c[3]][z]
				var q := []
				for i in [26, 9][z]:
					var y := r.randf_range(0.32, 1.95)
					var x: float = absf(r.randfn(0.0, 0.3)) * (1.2 - absf(y - 1.1) * 0.6)
					var raio: float = r.randf_range(0.05, 0.24) * [1.0, 0.6][z]
					q.append([Vector2(x, y), raio, _mancha(r, Vector2.ZERO, raio, raio * r.randf_range(0.6, 1.5), 11, 0.24)])
				for i in [80, 22][z]: q.append([Vector2(r.randf() * 0.85, r.randf_range(0.2, 2.2)), 0.02, Svg.oval(Vector2.ZERO, r.randf_range(0.003, 0.02), r.randf_range(0.003, 0.02))])
				for lado in [1.0, -1.0]: for i in q:
					s.em(Vector2(1.0 + i[0].x * lado, i[0].y), 1.0, 0.0, lado < 0.0)
					s.pinta(i[2], Color(tom, 0.93 if z == 0 else 0.86))
					s.fecha()
			for k in [1.0, -1.0]: for i in 14:
				var o := Vector2(1.0 + k * (0.1 + i * 0.03), 1.0 + sin(i * 1.7) * 0.6)
				s.borrao(o, 0.1, 0.12, Color(claro, 0.09))
		"au_placa":
			im = CapaReal._tela(amb, c, e.semente, 2.3, w, h)
			CapaReal.revela(im, c, 0.4, e.trato == "pb")
			var tom: Color = c[3].lerp(Color("f4b81e"), 0.45)
			s.forma(Svg.ret(0.94, 1.6, 0.12, 1.5), s.linear(Vector2(0.94, 0), Vector2(1.06, 0), [[0.0, Color("3d4145")], [0.4, Color("a9b0b5")], [1.0, Color("2f3336")]]))
			s.em(Vector2(1, 1.06), 1.0, 45 + r.randf_range(-3, 3))
			s.pinta(Svg.ret(-0.6, -0.6, 1.24, 1.24, 0.09), Color(0, 0, 0, 0.35))
			s.forma(Svg.ret(-0.62, -0.62, 1.24, 1.24, 0.09), s.linear(Vector2(-0.6, -0.6), Vector2(0.6, 0.6), [[0.0, tom.lightened(0.22)], [1.0, tom.darkened(0.18)]]))
			s.traco(Svg.ret(-0.565, -0.565, 1.13, 1.13, 0.07), Color("15130f"), 0.028)
			s.fecha()
			CapaAutor._simbolo(s, e.motivo if e.motivo != "" else "corvo", Vector2(1, 1.07), 0.98, Color("15130f"), tom, Color("15130f"))
			for i in 3 + int(e.semente) % 3:
				var o := Vector2(1, 1.06) + Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.35, 0.35))
				s.pinta(Svg.oval(o, 0.034, 0.034), Color("8d8f90"))
				s.pinta(Svg.oval(o, 0.02, 0.02), Color("0b0b0b"))
			for z in [[1, 0.24], [1, 1.88]]: s.pinta(Svg.oval(Vector2(z[0], z[1]), 0.018, 0.018), Color("cfd3d6"))
			s.forma(Svg.ret(0, 2.05, 2, 1), s.linear(Vector2(0, 2.05), Vector2(0, 2.5), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.88)]]))
		"au_iceberg": _iceberg(im, e, c, qs, amb, r, w, h)
		"au_varal":
			im.fill(claro.lerp(c[1], 0.12))
			s.borrao(Vector2(1.0 + e.lado * 0.6, 0.4), 1.2, 1.0, Color(c[3], 0.35))
			s = _sela(im, s, w, h)
			var n: int = e.pers.size()
			var k := 0
			for f in 3:
				var y0 := 0.2 + f * 0.635
				var pts := Svg.quad(Vector2(-0.1, y0), Vector2(1, y0 + 0.2), Vector2(2.1, y0 - 0.04 + f * 0.03), 20)
				s.traco(Svg.curva(pts), c[0], 0.012)
				for i in 3:
					var x := 0.38 + i * 0.62 + (0.0 if f % 2 == 0 else -0.05)
					var y := pts[int(clampf((x + 0.1) / 2.2, 0, 1) * 20)].y
					var a := Rect2(x - 0.2, y + 0.03, 0.4, 0.5)
					s.borrao(a.get_center() + Vector2(0.03, 0.04), 0.27, 0.32, Color(0, 0, 0, 0.25))
					s.pinta(Svg.ret(a.position.x, a.position.y, 0.4, 0.5), Color("fbf8f0"))
					s = _sela(im, s, w, h)
					var b := Rect2(a.position + Vector2(0.03, 0.03), Vector2(0.34, 0.36))
					var fd: Color = [c[1], c[3], c[1].lerp(claro, 0.5)][(i + f) % 3]
					if (i * 2 + f * 3 + int(e.semente)) % 4 != 0 or k < mini(n, 3):
						_cola(im, _foto(e, c, k % n, b, w, fd, {"expr": CARAS[(k * 3 + int(e.semente)) % CARAS.size()], "giro": r.randf_range(-20, 20)}, 0.95, k % 4 == 3), b, w)
						rostos.append(b)
						quem.append(k % n)
						k += 1
					else:
						s.pinta(Svg.ret(b.position.x, b.position.y, 0.34, 0.36), fd)
						CapaAutor._simbolo(s, CapaAutor._motivos(e, r, 3)[r.randi() % 3], b.get_center(), 0.28, claro, c[0], c[0])
					s.pinta(Svg.ret(x - 0.018, y - 0.035, 0.036, 0.1, 0.008), Color("c99a5b"))
			s.forma(Svg.ret(0, 2.12, 2, 0.9), s.linear(Vector2(0, 2.12), Vector2(0, 2.4), [[0.0, Color(claro, 0)], [1.0, Color(claro.lerp(c[1], 0.12), 0.95)]]))
		"au_celular": _celular(im, e, c, qs, r, w, h, rostos, quem)
		"au_arcade": im = _arcade(e, c, qs, amb, r, w, h)
		"au_cedula": _cedula(im, e, c, qs, r, w, h)
		"au_fundo":
			var raso: Color = c[1].lerp(Color("2a9db0"), 0.35).lightened(0.25)
			var fundo: Color = c[0].lerp(Color("04182a"), 0.5).darkened(0.35)
			s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2(0, 0), Vector2(0, 3), [[0.0, raso.lightened(0.35)], [0.25, raso], [0.62, raso.lerp(fundo, 0.75)], [1.0, fundo]]))
			for i in 9:
				var x := 1.0 + (i - 4) * 0.16
				var g := 0.05 + r.randf() * 0.1
				s.forma(Svg.reta(PackedVector2Array([Vector2(x - g * 0.4, -0.05), Vector2(x + g * 0.4, -0.05), Vector2(1 + (x - 1) * 3.0 + g * 1.6, 2.2), Vector2(1 + (x - 1) * 3.0 - g * 1.6, 2.2)])), s.linear(Vector2(0, 0), Vector2(0, 2.1), [[0.0, Color(1, 1, 1, 0.34)], [1.0, Color(1, 1, 1, 0)]]))
			for b in 3:
				var o := Vector2(r.randf_range(0.3, 1.7), r.randf_range(0.8, 1.5))
				for i in 26:
					var p := o + Vector2(r.randfn(0, 0.24), r.randfn(0, 0.1))
					s.pinta(Svg.curva(PackedVector2Array([p, p + Vector2(0.02, -0.008), p + Vector2(0.04, 0), p + Vector2(0.055, -0.01), p + Vector2(0.055, 0.01), p + Vector2(0.04, 0), p + Vector2(0.02, 0.008)]), true), Color(fundo, 0.6))
			for i in 90: s.traco(Svg.oval(Vector2(r.randf() * 2, r.randf() * 2.6), 0.008, 0.008) if i % 3 else Svg.oval(Vector2(1 + r.randfn(0, 0.06), 1.5 - r.randf() * 1.2), 0.012, 0.012), Color(1, 1, 1, 0.45), 0.003)
			s = _sela(im, s, w, h)
			for q in qs: _breu(im, e, q, ["danca", "corre", "vitoria"][int(e.semente) % 3], fundo.lerp(raso, 0.12), w, h)
			for k in [0.0, 2.0]: for i in 12:
				var x: float = k + (1 if k == 0.0 else -1) * r.randf() * 0.5
				var alt := r.randf_range(0.25, 0.8)
				s.traco(Svg.curva(PackedVector2Array([Vector2(x, 3.05), Vector2(x + 0.04, 3.0 - alt * 0.35), Vector2(x - 0.04, 3.0 - alt * 0.7), Vector2(x + 0.03, 3.0 - alt)])), fundo.darkened(0.45), r.randf_range(0.02, 0.05))
		"au_radar": _radar(im, e, c, qs, r, w, h)
		"au_contato":
			im.fill(Color("0b0b0c"))
			var n: int = e.pers.size()
			var marca := Vector2i(r.randi() % 3, 1 + r.randi() % 2)
			for y in 4: for x in 3:
				var a := Rect2(0.09 + x * 0.615, 0.13 + y * 0.56, 0.59, 0.4)
				var i := 0 if Vector2i(x, y) == marca else (x + y * 3 + int(e.semente)) % mini(n, 2)
				var cz := Color("8f8d88").lerp(Color("4c4b49"), r.randf())
				_cola(im, _foto(e, c, i, a, w, cz, {"expr": CARAS[r.randi() % CARAS.size()], "giro": r.randf_range(-34, 34), "dx": r.randf_range(-0.24, 0.24)}, r.randf_range(0.8, 1.55), true), a, w)
				rostos.append(a.grow(-0.08))
				quem.append(i)
				s.pinta(Letras.caminho("%d%s" % [y * 3 + x + 1, "A" if (x + y) % 2 else ""], "LibreFranklin:wght=600", 0.045, Vector2(a.position.x + 0.05, a.end.y + 0.075), 0.0), Color("e8a33c"))
				for k in 9: s.pinta(Svg.ret(a.position.x + 0.02 + k * 0.066, a.position.y - 0.05, 0.034, 0.03, 0.006) + Svg.ret(a.position.x + 0.02 + k * 0.066, a.end.y + 0.09, 0.034, 0.03, 0.006), Color("dedbd3"))
			var o := Vector2(0.385 + marca.x * 0.615, 0.33 + marca.y * 0.56)
			for k in 2:
				var pts := PackedVector2Array()
				for i in 15: pts.append(o + Vector2.from_angle(-1.9 + i * 0.47) * Vector2(0.34, 0.27) * (1.0 + k * 0.07 + r.randf_range(-0.03, 0.03)))
				s.traco(Svg.curva(pts), Color(c[3].lerp(Color("e3261f"), 0.5), 0.92), 0.02)
			var z := Vector2(0.385 + ((marca.x + 1) % 3) * 0.615, 0.33 + ((marca.y + 1) % 4) * 0.56)
			s.traco(Svg.reta(PackedVector2Array([z - Vector2(0.24, 0.17), z + Vector2(0.24, 0.17)]), false) + Svg.reta(PackedVector2Array([z + Vector2(-0.24, 0.17), z + Vector2(0.24, -0.17)]), false), Color(c[3].lerp(Color("e3261f"), 0.5), 0.85), 0.017)
		"au_raiox":
			var luz := CapaAutor._luzes(CapaAutor._base(e, c, qs, w, h, Color(0.93, 0.93, 0.93), "estudio"))
			var ramp := [Color("eaf7ff"), Color("9fd2ea"), Color("3f86ad"), Color("123c58"), Color("04121d")]
			_pinta_luz(im, luz, ramp, w, h)
			for q in qs:   # os ossos por baixo da pele
				var o := Vector2(q[1], q[2])
				var k: float = q[3]
				var osso := Color(0.92, 0.98, 1.0, 0.3)
				for x in [-1.0, 1.0]:
					s.borrao(o + Vector2(x * 0.34 * k, -0.06 * k), 0.26 * k, 0.24 * k, Color("03101a", 0.75))
					s.traco(Svg.oval(o + Vector2(x * 0.34 * k, -0.06 * k), 0.23 * k, 0.21 * k), osso, 0.03)
				s.borrao(o + Vector2(0, 0.24 * k), 0.13 * k, 0.17 * k, Color("03101a", 0.7))
				for i in 8: s.pinta(Svg.ret(o.x + (i - 4) * 0.105 * k, o.y + 0.5 * k, 0.09 * k, 0.12 * k, 0.02) + Svg.ret(o.x + (i - 4) * 0.105 * k, o.y + 0.64 * k, 0.09 * k, 0.11 * k, 0.02), osso)
				s.traco(Svg.curva(PackedVector2Array([o + Vector2(-0.86, -0.5) * k, o + Vector2(-0.6, -1.1) * k, o + Vector2(0, -1.34) * k, o + Vector2(0.6, -1.1) * k, o + Vector2(0.86, -0.5) * k])), osso, 0.05)
				for i in 6: s.pinta(Svg.ret(o.x - 0.17 * k, o.y + (1.18 + i * 0.2) * k, 0.34 * k, 0.14 * k, 0.03), osso)
			s.pinta(Letras.caminho("R" if e.lado > 0 else "L", "LibreFranklin:wght=800", 0.2, Vector2(1.72, 0.36), 0.5), Color(1, 1, 1, 0.9))
			s.pinta(Letras.caminho("%02d/%02d   %05d" % [1 + r.randi() % 28, 1 + r.randi() % 12, r.randi() % 99999], "VT323", 0.11, Vector2(0.14, 0.24), 0.0), Color(1, 1, 1, 0.7))
			for x in [0.5, 1.5]: s.pinta(Svg.ret(x - 0.09, -0.02, 0.18, 0.1, 0.01), Color("c8ced2"))
			s.forma(Svg.ret(0, 2.0, 2, 1), s.linear(Vector2(0, 2.0), Vector2(0, 2.45), [[0.0, Color("04121d", 0)], [1.0, Color("04121d", 0.9)]]))
		"au_teia": _teia(im, e, c, r, w, h, rostos, quem)
		"au_arvore": _arvore(im, e, c, r, w, h, rostos, quem)
		"au_baloes":
			im = CapaReal._tela("filme_ceu" if amb in ["filme_rua", "filme_floresta", "filme_castelo", "filme_espaco"] else amb, c, e.semente, 2.55, w, h)
			CapaReal.revela(im, c, 0.25, e.trato == "pb")
			var mao := Vector2(1.0 + 0.16, 1.18)
			var bs := []
			for i in 34:
				var a := r.randf() * TAU
				bs.append(Vector2(1.06, 0.55) + Vector2(cos(a) * 0.5, sin(a) * 0.36) * sqrt(r.randf()))
			bs.sort_custom(func(a, b): return a.y > b.y)
			for b in bs: s.traco(Svg.curva(Svg.quad(b, Vector2(lerpf(b.x, mao.x, 0.7), lerpf(b.y, mao.y, 0.6)), mao)), Color(c[0], 0.6), 0.004)
			for b in bs:
				var cor: Color = [c[3], c[1], claro, c[3].lightened(0.25), c[1].lightened(0.25)][r.randi() % 5]
				var k := r.randf_range(0.1, 0.14)
				s.pinta(Svg.reta(PackedVector2Array([b + Vector2(0, k * 1.1), b + Vector2(-0.016, k * 1.32), b + Vector2(0.016, k * 1.32)])), cor.darkened(0.2))
				s.forma(Svg.oval(b, k, k * 1.18), s.radial(b + Vector2(-k * 0.3, -k * 0.4), k * 1.7, [[0.0, cor.lightened(0.45)], [0.35, cor], [1.0, cor.darkened(0.35)]]))
			s = _sela(im, s, w, h)
			for q in qs: _corpo(im, e, c, q, "trofeu", "cinema", w, h, 0.5)
			for i in 6: s.borrao(Vector2(r.randf() * 2, 2.5 + r.randf() * 0.4), 0.6, 0.16, Color(1, 1, 1, 0.3))
		"au_figurinha": _figurinha(im, e, c, qs, r, w, h)
		"au_estrada":
			var chao: Color = c[1].lerp(c[3], 0.12)
			im.fill(chao)
			for i in 40: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.1, 0.4), r.randf_range(0.1, 0.4), Color([c[0], claro][i % 2], 0.13))
			var pts := PackedVector2Array()
			var f := r.randf() * 2.0
			for i in 15: pts.append(Vector2(1.0 + sin(i * 0.62 + f) * 0.58, -0.3 + i * 0.26))
			var d := Svg.curva(pts)
			s.traco(d, Color(claro, 0.28), 0.4)
			s.traco(d, Color("2a2b30").lerp(c[0], 0.4), 0.31)
			s.traco(d, claro, 0.012, 'stroke-dasharray="0.09 0.07"')
			for i in 170:
				var o := Vector2(r.randf() * 2, r.randf() * 2.9)
				var perto := 9.0
				for p in pts: perto = minf(perto, o.distance_to(p))
				if perto < 0.27: continue
				var k := r.randf_range(0.04, 0.11)
				s.borrao(o + Vector2(0.05, 0.05), k * 1.3, k * 1.3, Color(0, 0, 0, 0.35))
				var cor := c[0].lerp(c[1], r.randf_range(0.2, 0.7)) as Color
				if i % 23 == 0: cor = c[3]
				s.pinta(_mancha(r, o, k, k, 9, 0.14), cor)
				s.pinta(_mancha(r, o + Vector2(-k, -k) * 0.22, k * 0.6, k * 0.6, 8, 0.14), cor.lightened(0.14))
			var j := 5
			var o := pts[j].lerp(pts[j + 1], 0.5) + Vector2(0.06, 0)
			s.em(o, 1.0, rad_to_deg((pts[j + 1] - pts[j]).angle()) + 90)
			s.pinta(Svg.ret(-0.05, -0.1, 0.13, 0.23, 0.04), Color(0, 0, 0, 0.4))
			s.pinta(Svg.ret(-0.06, -0.115, 0.12, 0.23, 0.035), c[3].lightened(0.1))
			s.pinta(Svg.ret(-0.046, -0.05, 0.092, 0.04, 0.01) + Svg.ret(-0.046, 0.055, 0.092, 0.03, 0.01), Color("15171c"))
			s.forma(Svg.reta(_p([-0.05, -0.12, 0.05, -0.12, 0.17, -0.5, -0.17, -0.5])), s.linear(Vector2(0, -0.12), Vector2(0, -0.5), [[0.0, Color("fff3c0", 0.75)], [1.0, Color("fff3c0", 0)]]))
			s.fecha()
			s.forma(Svg.ret(0, 2.1, 2, 1), s.linear(Vector2(0, 2.1), Vector2(0, 2.5), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.8)]]))
		"au_trilho":
			im = CapaReal._tela("filme_campo" if amb in ["filme_mar", "filme_lago", "filme_espaco", "filme_rua"] else amb, c, e.semente, 1.42, w, h)
			CapaReal.revela(im, c, 0.3, e.trato == "pb")
			var o := Vector2(1.0, 1.4)
			s.borrao(o, 0.9, 0.5, Color(claro.lerp(c[3], 0.2), 0.85))
			s.forma(Svg.reta(_p([0.985, 1.41, 1.015, 1.41, 2.3, 3.1, -0.3, 3.1])), s.linear(Vector2(0, 1.4), Vector2(0, 3), [[0.0, Color("6d6258").lerp(claro, 0.4)], [1.0, Color("2b2623").lerp(c[0], 0.4)]]))
			var y := 1.43
			var passo := 0.012
			while y < 3.1:
				var k := (y - 1.4) / 1.6
				s.pinta(Svg.reta(PackedVector2Array([Vector2(1 - k * 0.92, y), Vector2(1 + k * 0.92, y), Vector2(1 + k * 0.96, y + passo * 0.5), Vector2(1 - k * 0.96, y + passo * 0.5)])), Color("3a2a20").lerp(c[0], 0.35))
				y += passo
				passo *= 1.2
			for k in [-1.0, 1.0]:
				s.pinta(Svg.reta(PackedVector2Array([o + Vector2(k * 0.004, 0), o + Vector2(k * 0.62, 1.7), o + Vector2(k * 0.72, 1.7), o + Vector2(k * 0.008, 0)])), Color("1b1715"))
				s.pinta(Svg.reta(PackedVector2Array([o + Vector2(k * 0.004, 0), o + Vector2(k * 0.64, 1.7), o + Vector2(k * 0.68, 1.7), o + Vector2(k * 0.006, 0)])), claro)
			s = _sela(im, s, w, h)
			for q in qs:
				s.forma(Svg.reta(_p([0.93, 2.1, 1.07, 2.1, 1.22, 2.75, 0.78, 2.75])), s.linear(Vector2(0, 2.1), Vector2(0, 2.75), [[0.0, Color(0, 0, 0, 0.75)], [1.0, Color(0, 0, 0, 0)]]))
				s = _sela(im, s, w, h)
				_corpo(im, e, c, q, ["relaxado", "parado", "uma_mao"][int(e.semente) % 3], "contra", w, h, 0.75)
	CapaReal._folha(im, s, w, h)
	return im


## Troca cada valor de luz pela cor da rampa.
static func _pinta_luz(im: Image, luz: PackedByteArray, ramp: Array, w: int, h: int) -> void:
	var tab := PackedByteArray()
	for i in 256:
		var q := Impressao._rampa(ramp, i / 255.0)
		tab.append_array([q.r8, q.g8, q.b8])
	var d := PackedByteArray()
	d.resize(w * h * 4)
	for i in luz.size():
		var j := luz[i] * 3
		var k := i * 4
		d[k] = tab[j]; d[k + 1] = tab[j + 1]; d[k + 2] = tab[j + 2]; d[k + 3] = 255
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


static func _mapa(im: Image, e: Dictionary, c: Array, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> void:
	var pap: Color = Color("e6d3a6").lerp(c[2], 0.3)
	var ti: Color = Color("4b321c").lerp(c[0], 0.4)
	im.fill(pap)
	var s := Svg.new()
	for i in 26: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.2, 0.6), r.randf_range(0.2, 0.6), Color(ti, 0.06))
	for i in 8: s.traco(Svg.reta(_p([0, i * 0.375, 2, i * 0.375]), false) + Svg.reta(_p([i * 0.3, 0, i * 0.3, 3]), false), Color(ti, 0.13), 0.004)
	for z in 4:
		var o := Vector2([0.5, 1.55, 1.2, 0.35][z], [0.75, 0.6, 1.75, 1.95][z]) + Vector2(r.randf_range(-0.1, 0.1), r.randf_range(-0.1, 0.1))
		var semente := r.randi()
		for k in 6:   # curvas de nível
			var q := RandomNumberGenerator.new()
			q.seed = semente
			var d := _mancha(q, o, 0.62 - k * 0.085, 0.5 - k * 0.07, 15, 0.18)
			if k == 0:
				for t in 3: s.traco(d, Color(c[1], 0.16), 0.05 + t * 0.05)
				s.pinta(d, pap.lerp(c[1], 0.28))
			s.traco(d, Color(ti, 0.75 if k == 0 else 0.25), 0.011 if k == 0 else 0.005)
	for i in 14:   # morrinhos e árvores
		var o := Vector2(r.randf_range(0.15, 1.85), r.randf_range(0.4, 2.1))
		s.traco(Svg.reta(PackedVector2Array([o, o + Vector2(0.05, -0.08), o + Vector2(0.1, 0)]), false), Color(ti, 0.6), 0.009)
	var rota := PackedVector2Array([Vector2(0.3, 2.12), Vector2(0.62, 1.86), Vector2(0.42, 1.5), Vector2(0.9, 1.36), Vector2(1.3, 1.6), Vector2(1.66, 1.28), Vector2(1.4, 0.92), Vector2(1.62, 0.6)])
	for i in rota.size(): rota[i] += Vector2(r.randf_range(-0.06, 0.06), r.randf_range(-0.06, 0.06))
	var dt := Svg.curva(rota)
	s.traco(dt, c[3].darkened(0.1), 0.022, 'stroke-dasharray="0.06 0.045"')
	s.pinta(Svg.oval(rota[0], 0.035, 0.035), c[3].darkened(0.1))
	var f := rota[-1]
	s.traco(Svg.reta(PackedVector2Array([f - Vector2(0.08, 0.08), f + Vector2(0.08, 0.08)]), false) + Svg.reta(PackedVector2Array([f + Vector2(-0.08, 0.08), f + Vector2(0.08, -0.08)]), false), c[3].darkened(0.1), 0.035)
	var b := Vector2(0.34, 0.4)   # rosa dos ventos
	for i in 8: s.pinta(Svg.reta(PackedVector2Array([b, b + Vector2.from_angle(TAU * i / 8 - 0.22) * 0.06, b + Vector2.from_angle(TAU * i / 8) * (0.24 if i % 2 == 0 else 0.14)])), ti if i % 2 == 0 else c[3])
	s.traco(Svg.oval(b, 0.17, 0.17), ti, 0.008)
	if e.motivo != "": CapaAutor._simbolo(s, e.motivo, Vector2(1.5, 2.0), 0.36, ti, c[3], ti)
	for x in [0.667, 1.333]: s.forma(Svg.ret(x - 0.05, 0, 0.1, 3), s.linear(Vector2(x - 0.05, 0), Vector2(x + 0.05, 0), [[0.0, Color(0, 0, 0, 0)], [0.49, Color(0, 0, 0, 0.16)], [0.51, Color(1, 1, 1, 0.22)], [1.0, Color(1, 1, 1, 0)]]))
	for i in mini(2, e.pers.size()):   # fotos presas com clipe
		var a := Rect2([0.92, 0.12][i], [0.98, 0.92][i], 0.42, 0.5)
		s.borrao(a.get_center() + Vector2(0.03, 0.04), 0.29, 0.34, Color(0, 0, 0, 0.4))
		s.pinta(Svg.ret(a.position.x, a.position.y, a.size.x, a.size.y), Color("f7f3e8"))
		s = _sela(im, s, w, h)
		var g := Rect2(a.position + Vector2(0.03, 0.03), Vector2(0.36, 0.38))
		_cola(im, _foto(e, c, i, g, w, c[1].lerp(c[2], 0.4), {"giro": [12, -12][i]}, 0.95, e.semente % 2 == 0), g, w)
		rostos.append(g)
		quem.append(i)
		s.traco(Svg.curva(_p([a.position.x + 0.1, a.position.y + 0.08, a.position.x + 0.1, a.position.y - 0.05, a.position.x + 0.14, a.position.y - 0.05, a.position.x + 0.14, a.position.y + 0.1])), Color("6f767c"), 0.01)
	_sela(im, s, w, h)


static func _metro(s: Svg, im: Image, c: Array, P: Array, r: RandomNumberGenerator) -> void:
	im.fill(P[0])
	var cs := [c[3], P[1], c[1] if P[0] != c[1] else c[3].lightened(0.3), c[3].darkened(0.35), P[1].lerp(c[3], 0.5)]
	var passo := 0.2
	var linhas := []
	for i in 6:   # linhas que só dobram em 45 graus
		var p := Vector2(r.randi() % 9 + 1, 0) * passo if i % 2 == 0 else Vector2(0, r.randi() % 9 + 2) * passo
		p -= Vector2(0, passo) if i % 2 == 0 else Vector2(passo, 0)
		var d := 2 if i % 2 == 0 else 0
		var pts := PackedVector2Array([p])
		for k in 8:
			var n := r.randi_range(1, 3)
			p += Vector2.from_angle(d * PI / 4.0).sign() * passo * n
			pts.append(p)
			d = clampi(d + [-1, 1, 0][r.randi() % 3], 1 if i % 2 == 0 else -1, 3 if i % 2 == 0 else 1)
		linhas.append(pts)
		s.traco(Svg.reta(pts, false), P[0], 0.1, 'stroke-linejoin="round"')
		s.traco(Svg.reta(pts, false), cs[i % 5], 0.062, 'stroke-linejoin="round"')
	var nomes := ["Matriz", "Teatro", "Cais", "Central", "Jardim", "Mercado", "Ponte", "Arsenal", "Lapa Velha", "Museu", "Farol", "Estádio", "Boa Vista", "Norte", "Última Parada"]
	var usados := {}
	for pts in linhas: for p in pts:
		var z := Vector2i((p / passo).round())
		if usados.has(z) or p.x < 0.08 or p.x > 1.9 or p.y > 2.1: continue
		usados[z] = true
		var grande: bool = r.randf() < 0.22
		s.pinta(Svg.oval(p, 0.062 if grande else 0.04, 0.062 if grande else 0.04), P[1])
		s.pinta(Svg.oval(p, 0.042 if grande else 0.024, 0.042 if grande else 0.024), P[0])
		if grande and nomes.size():
			var n: String = nomes.pop_at(r.randi() % nomes.size())
			var lado := 0.0 if p.x < 1.3 else 1.0
			var tam := 0.07
			var lg := Letras.largura(n, "LibreFranklin:wght=600", tam)
			s.pinta(Svg.ret(p.x + (0.08 if lado == 0.0 else -0.12 - lg), p.y - 0.09, lg + 0.04, 0.09, 0.01), P[0])
			s.pinta(Letras.caminho(n, "LibreFranklin:wght=600", tam, p + Vector2(0.1 if lado == 0.0 else -0.1, -0.02), lado), P[1])
	s.forma(Svg.ret(0, 2.05, 2, 1), s.linear(Vector2(0, 2.02), Vector2(0, 2.26), [[0.0, Color(P[0], 0)], [1.0, P[0]]]))


static func _marquise(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var noite: Color = c[0].darkened(0.4)
	var luz: Color = Color("ffd98a").lerp(c[2], 0.4)
	var s := Svg.new()
	s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2(0, 0), Vector2(0, 2), [[0.0, noite.darkened(0.3)], [1.0, c[1].darkened(0.35)]]))
	for i in 40: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 0.7), 0.004, 0.004), Color(1, 1, 1, r.randf()))
	s.pinta(Svg.ret(0.12, 0.42, 1.76, 2.1), c[1].darkened(0.55))
	for i in 7: s.pinta(Svg.ret(0.2 + i * 0.25, 0.46, 0.05, 0.3), c[1].darkened(0.3))
	s.borrao(Vector2(1, 1.0), 1.25, 0.6, Color(luz, 0.4))
	# entrada iluminada
	s.forma(Svg.ret(0.2, 1.4, 1.6, 1.12), s.linear(Vector2(0, 1.4), Vector2(0, 2.52), [[0.0, luz], [1.0, luz.darkened(0.45)]]))
	for i in 5:
		s.pinta(Svg.ret(0.36 + i * 0.27, 1.62, 0.2, 0.9), c[1].darkened(0.2))
		s.pinta(Svg.ret(0.385 + i * 0.27, 1.66, 0.15, 0.6), luz.lerp(c[3], 0.25))
		s.pinta(Svg.ret(0.5 + i * 0.27, 2.02, 0.012, 0.12), Color("f4d27a"))
	for x in [0.14, 1.66]:
		s.pinta(Svg.ret(x, 1.5, 0.2, 1.02), c[0].darkened(0.1))
		s.pinta(Svg.ret(x + 0.02, 1.6, 0.16, 0.26), c[3])
		s.pinta(Svg.ret(x + 0.02, 1.92, 0.16, 0.26), c[2])
	# letreiro
	s.pinta(Svg.reta(_p([0.06, 1.26, 1.94, 1.26, 1.8, 1.46, 0.2, 1.46])), c[3].darkened(0.45))
	for i in 16: s.pinta(Svg.oval(Vector2(0.26 + i * 0.099, 1.36), 0.022, 0.022), luz.lightened(0.5))
	s.pinta(Svg.ret(0.02, 0.68, 1.96, 0.62, 0.02), c[3].darkened(0.15))
	s.forma(Svg.ret(0.1, 0.75, 1.8, 0.48), s.linear(Vector2(0, 0.75), Vector2(0, 1.23), [[0.0, Color("fffdf2")], [1.0, luz.lightened(0.55)]]))
	for i in 4: s.traco(Svg.reta(_p([0.1, 0.87 + i * 0.12, 1.9, 0.87 + i * 0.12]), false), Color(0, 0, 0, 0.09), 0.006)
	for i in 28: for y in [0.715, 1.265]: s.pinta(Svg.oval(Vector2(0.06 + i * 0.0696, y), 0.017, 0.017), Color("fff6cf") if (i + int(y)) % 2 else Color("ffcf6a"))
	# torre vertical com o nome da sala
	s.pinta(Svg.ret(0.86, 0.06, 0.28, 0.62, 0.03), c[3])
	s.traco(Svg.ret(0.885, 0.085, 0.23, 0.57, 0.02), luz.lightened(0.4), 0.012)
	var nome := "CINE"
	for i in 4: s.pinta(Letras.caminho(nome[i], "BebasNeue", 0.15, Vector2(1, 0.215 + i * 0.13), 0.5), luz.lightened(0.6))
	s.borrao(Vector2(1, 0.36), 0.4, 0.5, Color(c[3], 0.3))
	# calçada molhada
	s.forma(Svg.ret(0, 2.5, 2, 0.6), s.linear(Vector2(0, 2.5), Vector2(0, 3), [[0.0, noite.lerp(luz, 0.4)], [0.4, noite.lerp(c[3], 0.15)], [1.0, noite]]))
	for i in 40:
		var x := r.randf() * 2
		s.borrao(Vector2(x, 2.62 + r.randf() * 0.3), r.randf_range(0.02, 0.08), 0.12, Color(luz if i % 3 else c[3], 0.14))
	s = _sela(im, s, w, h)
	for q in qs:
		s.borrao(Vector2(q[1], 2.52), 0.17, 0.025, Color(0, 0, 0, 0.6))
		s = _sela(im, s, w, h)
		_breu(im, e, q, ["parado", "uma_mao", "relaxado"][q[0] % 3], noite.darkened(0.4), w, h)


static func _livro(e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
	var foto := CapaReal._tela(amb, c, e.semente, 2.2, w, h)
	Luz.desfoca(foto, 0.01)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "estudio", e.lado, 0.5))
	Impressao.aplica(foto, ["chapada", "gravura", "aquarela"][int(e.semente) / 3 % 3], c, e.semente)
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	im.fill(campo)
	im.blit_rect(foto, CapaAutor._px(Rect2(0, 1.02, 2, 1.52), w), CapaAutor._px(Rect2(0, 1.02, 2, 1.52), w).position)
	var s := Svg.new()
	var ti: Color = c[0] if campo.get_luminance() > 0.35 else c[2]
	s.pinta(Svg.ret(0, 0.99, 2, 0.03) + Svg.ret(0, 2.54, 2, 0.03), ti)
	s.pinta(Svg.ret(0, 0.0, 2, 0.2), c[0])
	s.pinta(Letras.caminho("COLEÇÃO  SESSÃO  DA  NOITE", "LibreFranklin:wght=600", 0.062, Vector2(0.14, 0.125), 0.0, 0.04), c[2])
	s.pinta(Letras.caminho("Nº %d" % (r.randi() % 380 + 12), "LibreFranklin:wght=800", 0.075, Vector2(1.86, 0.128), 1.0), c[3])
	s.pinta(Svg.oval(Vector2(1.7, 1.18), 0.17, 0.17), c[3] if campo != c[3] else c[2])
	s.pinta(Letras.caminho("O LIVRO", "LibreFranklin:wght=800", 0.052, Vector2(1.7, 1.17), 0.5), c[0])
	s.pinta(Letras.caminho("DO FILME", "LibreFranklin:wght=800", 0.052, Vector2(1.7, 1.23), 0.5), c[0])
	# lombada gasta, vincos e cantos comidos
	s.forma(Svg.ret(0, 0, 0.12, 3), s.linear(Vector2(0, 0), Vector2(0.12, 0), [[0.0, Color(0, 0, 0, 0.4)], [0.55, Color(1, 1, 1, 0.18)], [0.75, Color(0, 0, 0, 0.25)], [1.0, Color(0, 0, 0, 0)]]))
	var gasto := Color("f3ecdb")
	for i in 4:
		var p := Vector2(0.14 + r.randf() * 0.1, r.randf() * 3)
		var pts := PackedVector2Array([p])
		for k in 5:
			p += Vector2(r.randf_range(0.02, 0.09), r.randf_range(-0.06, 0.06))
			pts.append(p)
		s.traco(Svg.curva(pts), Color(gasto, 0.5), 0.006)
	for z in [Vector2(2, 0), Vector2(2, 3), Vector2(0, 3)]: s.pinta(_mancha(r, z, 0.1 + r.randf() * 0.08, 0.08 + r.randf() * 0.06, 9, 0.25), gasto)
	for i in 40: s.pinta(_mancha(r, Vector2([2.0, r.randf() * 2][i % 2], [r.randf() * 3, 3.0][i % 2]), r.randf() * 0.025, r.randf() * 0.025, 6, 0.3), gasto)
	CapaReal._folha(im, s, w, h)
	return im


static func _investigacao(im: Image, e: Dictionary, c: Array, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> void:
	var cort: Color = Color("a67846").lerp(c[1], 0.25).darkened(0.18)
	im.fill(cort)
	var s := Svg.new()
	for i in 520: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.004, 0.015), r.randf_range(0.003, 0.01)), Color(cort.darkened(0.45) if i % 2 else cort.lightened(0.22), 0.5))
	s.forma(Svg.ret(0, 0, 2, 3), s.radial(Vector2(1, 1.0), 1.9, [[0.0, Color(1, 0.95, 0.8, 0.22)], [0.4, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.6)]]))
	var n: int = mini(e.pers.size(), 5)
	var lug := [Vector2(1.0, 0.98), Vector2(0.38, 0.5), Vector2(1.62, 0.52), Vector2(0.36, 1.62), Vector2(1.64, 1.64)]
	var pinos := PackedVector2Array()
	# papéis soltos
	for z in [[Vector2(1.0, 0.32), 0.34, 0.26], [Vector2(1.02, 1.82), 0.46, 0.34]]:
		s.em(z[0], 1.0, r.randf_range(-7, 7))
		s.pinta(Svg.ret(-z[1] / 2 + 0.015, -z[2] / 2 + 0.02, z[1], z[2]), Color(0, 0, 0, 0.35))
		s.pinta(Svg.ret(-z[1] / 2, -z[2] / 2, z[1], z[2]), Color("f1ead8"))
		for i in 5: s.pinta(Svg.ret(-z[1] / 2 + 0.03, -z[2] / 2 + 0.05 + i * z[2] * 0.17, (z[1] - 0.06) * r.randf_range(0.5, 1.0), 0.012), Color(0.1, 0.1, 0.1, 0.55 if i != 2 else 0.95))
		s.fecha()
		pinos.append(z[0] - Vector2(0, z[2] / 2 - 0.02))
	if e.motivo != "":
		s.pinta(Svg.ret(1.2, 1.7, 0.3, 0.3), Color("f3dc6b"))
		CapaAutor._simbolo(s, e.motivo, Vector2(1.35, 1.85), 0.23, c[0], Color("f3dc6b"), c[0])
	for i in 5:
		var o: Vector2 = lug[i]
		var k := 0.62 if i == 0 else 0.44
		var a := Rect2(o - Vector2(k, k * 1.16) / 2, Vector2(k, k * 1.16))
		s.borrao(o + Vector2(0.03, 0.05), k * 0.68, k * 0.76, Color(0, 0, 0, 0.45))
		s.pinta(Svg.ret(a.position.x, a.position.y, a.size.x, a.size.y), Color("f5f1e6"))
		s = _sela(im, s, w, h)
		var b := Rect2(a.position + Vector2(0.03, 0.03), Vector2(k - 0.06, k * 0.92))
		if i < n:
			_cola(im, _foto(e, c, i, b, w, Color("8d8a84") if i else c[1].lerp(c[2], 0.35), {"giro": r.randf_range(-24, 24)}, 0.98, i > 0), b, w)
			rostos.append(b)
			quem.append(i)
			if i > 0 and r.randf() < 0.45: s.traco(Svg.reta(PackedVector2Array([b.position + Vector2(0.03, 0.03), b.end - Vector2(0.03, 0.03)]), false) + Svg.reta(PackedVector2Array([Vector2(b.end.x - 0.03, b.position.y + 0.03), Vector2(b.position.x + 0.03, b.end.y - 0.03)]), false), Color("c81e1e", 0.85), 0.022)
		else:   # suspeito desconhecido
			s.pinta(Svg.ret(b.position.x, b.position.y, b.size.x, b.size.y), Color("55534f"))
			s.pinta(Letras.caminho("?", "SpecialElite", k * 0.8, o + Vector2(0, k * 0.2), 0.5), Color("e9e4d6"))
		pinos.append(Vector2(o.x, a.position.y + 0.015))
	var fio: Color = c[3].lerp(Color("cf1d1d"), 0.6)
	for z in [[2, 3], [2, 4], [2, 5], [2, 6], [0, 2], [1, 5], [3, 5], [4, 6], [1, 2]]:
		s.traco(Svg.reta(PackedVector2Array([pinos[z[0]] + Vector2(0.01, 0.02), pinos[z[1]] + Vector2(0.01, 0.02)]), false), Color(0, 0, 0, 0.35), 0.011)
		s.traco(Svg.reta(PackedVector2Array([pinos[z[0]], pinos[z[1]]]), false), fio, 0.01)
	for p in pinos: s.forma(Svg.oval(p, 0.027, 0.027), s.radial(p - Vector2(0.008, 0.01), 0.035, [[0.0, fio.lightened(0.5)], [1.0, fio.darkened(0.2)]]))
	s.forma(Svg.ret(0, 2.02, 2, 1), s.linear(Vector2(0, 2.02), Vector2(0, 2.4), [[0.0, Color(c[0].darkened(0.5), 0)], [1.0, Color(c[0].darkened(0.5), 0.92)]]))
	CapaReal._folha(im, s, w, h)


static func _synth(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var ceu: Color = c[0].lerp(Color("1a0a3c"), 0.5)
	var rosa: Color = c[3].lerp(Color("ff3fa4"), 0.4)
	var ciano: Color = c[1].lerp(Color("28d7ff"), 0.5).lightened(0.15)
	var hz := 1.72
	var s := Svg.new()
	s.forma(Svg.ret(0, 0, 2, hz), s.linear(Vector2(0, 0), Vector2(0, hz), [[0.0, ceu.darkened(0.4)], [0.6, ceu], [1.0, rosa.darkened(0.25)]]))
	for i in 80: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 1.3), 0.004, 0.004), Color(1, 1, 1, r.randf()))
	var o := Vector2(1, 1.22)
	s.borrao(o, 1.0, 1.0, Color(rosa, 0.5))
	s.recorta(Svg.oval(o, 0.6, 0.6))
	var g := s.linear(Vector2(0, 0.62), Vector2(0, 1.82), [[0.0, Color("ffe36b").lerp(c[2], 0.3)], [0.55, rosa], [1.0, rosa.darkened(0.2)]])
	var y := 0.6
	for i in 12:
		var a := 0.42 if i == 0 else 0.1
		s.forma(Svg.ret(0.3, y, 1.4, a), g)
		y += a + 0.008 + i * 0.0075
	s.fecha()
	for k in 2:
		var pts := PackedVector2Array([Vector2(-0.1, hz + 0.05)])
		for i in 14: pts.append(Vector2(-0.05 + i * 0.165, hz - (absf(i - 6.5) / 6.5) * r.randf_range(0.18, 0.5) * (1.0 - k * 0.35) - 0.02))
		pts.append(Vector2(2.1, hz + 0.05))
		s.pinta(Svg.reta(pts), ceu.darkened(0.35 + k * 0.25))
		s.traco(Svg.reta(pts, false), Color(ciano, 0.85 - k * 0.3), 0.007)
	s.forma(Svg.ret(0, hz, 2, 1.4), s.linear(Vector2(0, hz), Vector2(0, 3), [[0.0, rosa.lerp(ceu, 0.55)], [0.25, ceu.darkened(0.3)], [1.0, ceu.darkened(0.6)]]))
	for i in range(-14, 15): s.traco(Svg.reta(PackedVector2Array([Vector2(1 + i * 0.075, hz), Vector2(1 + i * 0.42, 3.05)]), false), Color(ciano, 0.7), 0.007)
	for i in 11: s.traco(Svg.reta(PackedVector2Array([Vector2(0, hz + 0.02 * pow(1.52, i)), Vector2(2, hz + 0.02 * pow(1.52, i))]), false), Color(ciano, 0.75), 0.004 + i * 0.0006)
	s.borrao(Vector2(1, hz), 1.3, 0.09, Color(ciano.lightened(0.4), 0.7))
	s = _sela(im, s, w, h)
	for q in qs: _corpo(im, e, [ceu.darkened(0.4), ciano, Color.WHITE, rosa], q, ["heroi", "guarda", "relaxado"][int(e.semente) % 3], "contra", w, h, 0.9)


static func _iceberg(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var ceu := CapaReal._tela("filme_ceu" if amb != "filme_tempestade" else amb, c, e.semente, 1.6, w, h)
	CapaReal.revela(ceu, c, 0.4, e.trato == "pb")
	im.blit_rect(ceu, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var mar: Color = c[1].lerp(Color("0f5876"), 0.45)
	var fundo: Color = c[0].lerp(Color("021222"), 0.5).darkened(0.35)
	var gelo: Color = Color("dff1f7").lerp(c[2], 0.25)
	var s := Svg.new()
	var na := 0.86
	s.forma(Svg.ret(0, na, 2, 2.2), s.linear(Vector2(0, na), Vector2(0, 2.7), [[0.0, mar.lightened(0.12)], [0.35, mar.darkened(0.25)], [1.0, fundo]]))
	var cima := _p([0.62, na, 0.72, 0.74, 0.86, 0.7, 0.92, 0.635, 1.08, 0.63, 1.16, 0.72, 1.3, 0.77, 1.4, na])
	var baixo := _p([0.55, na, 1.47, na, 1.72, 1.06, 1.66, 1.4, 1.5, 1.72, 1.28, 2.0, 1.04, 2.24, 0.86, 2.06, 0.6, 1.84, 0.36, 1.46, 0.3, 1.1])
	for i in baixo.size(): if i > 1: baixo[i] += Vector2(r.randf_range(-0.05, 0.05), r.randf_range(-0.04, 0.04))
	s.pinta(Svg.reta(cima), gelo)
	var topo := Vector2(1.0, 0.7)
	for i in cima.size() - 1: s.pinta(Svg.reta(PackedVector2Array([cima[i], cima[i + 1], topo + Vector2(0.03 * i - 0.1, 0.08)])), Color(mar, 0.05 + 0.32 * (i / 7.0 if e.lado > 0 else 1.0 - i / 7.0)))
	s.borrao(Vector2(1, 1.4), 1.1, 1.0, Color(gelo, 0.3))
	s.forma(Svg.reta(baixo), s.linear(Vector2(0, na), Vector2(0, 2.25), [[0.0, gelo.lerp(mar, 0.3)], [0.5, gelo.lerp(mar, 0.62)], [1.0, mar.lerp(fundo, 0.55)]]))
	var meio := Vector2(1, 1.36)
	for i in baixo.size():
		var a := baixo[i]
		var b := baixo[(i + 1) % baixo.size()]
		var m := meio + Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3))
		s.pinta(Svg.reta(PackedVector2Array([a, b, m])), Color([gelo, fundo][i % 2], r.randf_range(0.06, 0.24)))
	s = _sela(im, s, w, h)
	# o rosto escondido na parte de baixo
	var g := CapaReal._gente(e, c, [0, 1.0, 1.4, 0.36, 10 * e.lado, false], w, h, "cinema", e.lado, 0.6)
	g.adjust_bcs(1.05, 1.1, 0.15)
	CapaReal._dissolve(g, 1.72, 2.1, Vector2(1, 1.4), Vector2(0.62, 0.72), 0.5)
	CapaReal._poe(im, g)
	for i in 7: s.forma(Svg.reta(PackedVector2Array([Vector2(0.2 + i * 0.27, na), Vector2(0.3 + i * 0.27, na), Vector2(0.1 + i * 0.32, 2.4), Vector2(-0.1 + i * 0.32, 2.4)])), s.linear(Vector2(0, na), Vector2(0, 2.4), [[0.0, Color(1, 1, 1, 0.13)], [1.0, Color(1, 1, 1, 0)]]))
	s.pinta(Svg.ret(0, na - 0.006, 2, 0.013), Color(1, 1, 1, 0.75))
	s.borrao(Vector2(1, na), 1.2, 0.03, Color(1, 1, 1, 0.5))
	s = _sela(im, s, w, h)
	for q in qs: _breu(im, e, q, "sentinela", c[0].darkened(0.4), w, h)


static func _celular(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> void:
	var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
	im.fill(campo)
	var s := Svg.new()
	s.borrao(Vector2(1.06, 1.32), 0.85, 1.4, Color(0, 0, 0, 0.4))
	s.pinta(Svg.ret(0.37, 0.1, 1.26, 2.16, 0.17), Color("0a0a0d"))
	s.traco(Svg.ret(0.38, 0.11, 1.24, 2.14, 0.16), Color("8b9097"), 0.012)
	s = _sela(im, s, w, h)
	var tela := Rect2(0.43, 0.16, 1.14, 2.04)
	var foto := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	foto.fill(c[0].lerp(c[1], 0.5))
	s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2(0, 0), Vector2(0, 2.4), [[0.0, c[1].lerp(c[2], 0.35)], [1.0, c[0]]]))
	s = _sela(foto, s, w, h)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, [q[0], 1.0, 0.86, 0.34, 8, false], w, h, "cinema", e.lado, 0.45))
	CapaAutor._colar(im, foto, Svg.ret(tela.position.x, tela.position.y, tela.size.x, tela.size.y, 0.12), w, h)
	rostos.append(Rect2(0.74, 0.5, 0.52, 0.72))
	quem.append(0)
	s.pinta(Svg.ret(0.84, 0.2, 0.32, 0.075, 0.037), Color("0a0a0d"))
	s.pinta(Letras.caminho("%02d:%02d" % [r.randi() % 24, r.randi() % 60], "LibreFranklin:wght=600", 0.062, Vector2(0.53, 0.262), 0.0), Color.WHITE)
	s.pinta(Svg.ret(1.36, 0.222, 0.1, 0.045, 0.01), Color.WHITE)
	var falas: Array = {"terror": ["Você está em casa?", "Estou", "Então quem abriu a porta?"], "suspense": ["Não responda ninguém", "O que houve?", "Eles sabem"], "romance": ["Cheguei", "Eu também", "Olha para trás"], "comedia": ["Tá tudo sob controle", "Isso é fumaça?", "Pouca"], "ficcao": ["Que ano é aí?", "O mesmo de sempre", "Resposta errada"]}.get(e.get("genero", ""), [["Precisamos conversar", "Agora?", "Ontem"], ["Você contou para ela?", "Ainda não", "Ela acabou de ler"], ["Onde você está?", "Perto", "Não venha"]][int(e.semente) % 3])
	var y := 1.34
	for i in 3:
		var meu := i % 2 == 1
		var lg := Letras.largura(falas[i], "LibreFranklin:wght=500", 0.068) + 0.12
		var x := 1.51 - lg if meu else 0.49
		s.pinta(Svg.ret(x, y, lg, 0.155, 0.07), c[3] if meu else Color(1, 1, 1, 0.94))
		s.pinta(Letras.caminho(falas[i], "LibreFranklin:wght=500", 0.068, Vector2(x + 0.06, y + 0.1), 0.0), (Color.WHITE if c[3].get_luminance() < 0.5 else c[0].darkened(0.4)) if meu else Color("17181c"))
		y += 0.2
	s.pinta(Svg.ret(0.49, 2.0, 1.02, 0.12, 0.06), Color(1, 1, 1, 0.2))
	for i in 3: s.pinta(Svg.oval(Vector2(0.6 + i * 0.05, 2.06), 0.014, 0.014), Color.WHITE)
	s.forma(Svg.reta(_p([0.43, 0.3, 0.43, 0.2, 1.2, 0.16, 0.43, 1.5])), "#ffffff", 0.05)
	CapaReal._folha(im, s, w, h)


static func _arcade(e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var im := CapaReal._tela(amb, c, e.semente, 1.8, w, h)
	CapaReal.revela(im, c, 0.4, e.trato == "pb")
	var s := Svg.new()
	var bl: Color = c[1].darkened(0.2)
	for x in 13: for y in 5:
		var a := Vector2(x * 0.16 - 0.04, 2.32 + y * 0.16)
		s.pinta(Svg.ret(a.x, a.y, 0.15, 0.15), bl if y else c[3])
		s.pinta(Svg.ret(a.x, a.y, 0.15, 0.03), (bl if y else c[3]).lightened(0.3))
	for i in 3: s.pinta(Svg.ret(1.0 + e.lado * 0.4 - 0.2 + i * 0.16, 1.62, 0.15, 0.15), bl.lightened(0.1))
	for i in 3: s.pinta(Svg.oval(Vector2(1.0 + e.lado * 0.4 - 0.125 + i * 0.16, 1.5), 0.045, 0.06), Color("ffd23c"))
	CapaAutor._simbolo(s, ["caveira", "fantasma", "robo", "aranha"][int(e.semente) % 4], Vector2(1.0 + e.lado * 0.66, 2.14), 0.42, c[3], c[2], c[0])
	s = _sela(im, s, w, h)
	for q in qs: _corpo(im, e, c, q, ["corre", "guarda", "soco"][int(e.semente) % 3], "estudio", w, h, 0.4)
	# baixa resolução de verdade: encolhe, limita as cores e cresce sem suavizar
	var pq := Impressao._simples(im, 96)
	pq.convert(Image.FORMAT_RGB8)
	pq.resize(96, 144, Image.INTERPOLATE_BILINEAR)
	pq.adjust_bcs(1.05, 1.2, 1.3)
	var d := pq.get_data()
	for i in d.size():
		var x := (i / 3) % 96
		var y := (i / 3) / 96
		d[i] = clampi(int(roundf((d[i] + ((x + y) % 2) * 18 - 9) / 36.0)) * 36, 0, 255)
	pq = Image.create_from_data(96, 144, false, Image.FORMAT_RGB8, d)
	pq.resize(w, h, Image.INTERPOLATE_NEAREST)
	pq.convert(Image.FORMAT_RGBA8)
	var br := Color("ffffff")
	s.pinta(Letras.caminho("PONTOS %06d" % (r.randi() % 999999), "VT323", 0.15, Vector2(0.1, 0.17), 0.0), br)
	s.pinta(Letras.caminho("FASE %d-%d" % [1 + r.randi() % 8, 1 + r.randi() % 4], "VT323", 0.15, Vector2(1.9, 0.17), 1.0), Color("ffd23c"))
	for i in 3: CapaAutor._simbolo(s, "coracao", Vector2(0.15 + i * 0.13, 0.26), 0.13, Color("ff3b4a") if i < 2 else Color(1, 1, 1, 0.3), Color("ff8b8b"), Color("7a0f18"))
	for i in 75: s.pinta(Svg.ret(0, i * 0.04, 2, 0.012), Color(0, 0, 0, 0.13))
	CapaReal._folha(pq, s, w, h)
	return pq


static func _cedula(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var pap: Color = Color("e4e8d6").lerp(c[2], 0.3)
	var ti: Color = c[1].darkened(0.35) if c[1].get_luminance() > 0.12 else c[1].lerp(Color("1f5a45"), 0.45)
	im.fill(pap)
	var s := Svg.new()
	for i in 46:
		var pts := PackedVector2Array()
		for k in 50: pts.append(Vector2(k * 2.0 / 49.0, 0.05 + i * 0.066 + sin(k * 0.5 + i * 0.35) * 0.05))
		s.traco(Svg.curva(pts), Color(ti if i % 2 else c[3], 0.24), 0.004)
	# rosetas
	for z in [[Vector2(1, 1.08), 0.74], [Vector2(0.3, 0.36), 0.25], [Vector2(1.7, 0.36), 0.25], [Vector2(0.3, 2.68), 0.22], [Vector2(1.7, 2.68), 0.22]]:
		s.pinta(Svg.oval(z[0], z[1], z[1]), Color(pap, 0.75))
		for a in 3:
			var pts := PackedVector2Array()
			var m := [9, 12, 15][a] as int
			for k in 181:
				var t := TAU * k / 180.0
				pts.append(z[0] + Vector2.from_angle(t) * z[1] * (0.84 + 0.13 * sin(t * m + a * 0.8)))
			s.traco(Svg.reta(pts), Color([ti, c[3], ti][a], 0.8), 0.006)
			var q := PackedVector2Array()
			for k in 181:
				var t := TAU * k / 180.0
				q.append(z[0] + Vector2.from_angle(t) * z[1] * (0.72 + 0.1 * cos(t * m * 1.5 + a)))
			s.traco(Svg.reta(q), Color([ti, c[3], ti][a], 0.5), 0.004)
	s.traco(Svg.ret(0.07, 0.07, 1.86, 2.86), ti, 0.022)
	s.traco(Svg.ret(0.11, 0.11, 1.78, 2.78), ti, 0.007)
	var valor: String = ["100", "50", "500", "20", "1000"][int(e.semente) % 5]
	for z in [Vector2(0.3, 0.43), Vector2(1.7, 0.43)]: Capa._cabe(s, valor, "AbrilFatface", 0.19, z, 0.32, ti)
	s.pinta(Letras.caminho("BANCO CENTRAL DO CINEMA", "LibreFranklin:wght=600", 0.056, Vector2(1, 0.24), 0.5, 0.02), ti)
	s.pinta(Letras.caminho("%s %08d" % [["A", "C", "F", "K"][r.randi() % 4], r.randi() % 99999999], "SpecialElite", 0.08, Vector2(1.84, 2.0), 1.0), c[3].darkened(0.1))
	s = _sela(im, s, w, h)
	# o retrato gravado em linhas finas
	var g := CapaAutor._base(e, [Color.BLACK, Color.GRAY, Color.WHITE, Color.WHITE], qs, w, h, pap.lightened(0.05), "estudio")
	Impressao.aplica(g, "gravura", [ti.darkened(0.3), ti, pap.lightened(0.08), ti], e.semente)
	g.convert(Image.FORMAT_RGBA8)
	CapaAutor._colar(im, g, Svg.oval(Vector2(1, 1.08), 0.5, 0.6), w, h)
	s.traco(Svg.oval(Vector2(1, 1.08), 0.5, 0.6), ti, 0.022)
	s.traco(Svg.oval(Vector2(1, 1.08), 0.535, 0.635), ti, 0.007)
	CapaReal._folha(im, s, w, h)


static func _radar(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var verde: Color = c[3].lerp(Color("4dff9a"), 0.55)
	var luz := CapaAutor._luzes(CapaAutor._base(e, c, qs, w, h, Color.BLACK, "cinema"))
	_pinta_luz(im, luz, [Color("020806"), verde.darkened(0.82), verde.darkened(0.55), verde.darkened(0.25), verde], w, h)
	var s := Svg.new()
	var o := Vector2(1, 1.12)
	for i in 100: s.pinta(Svg.ret(0, i * 0.03, 2, 0.011), Color(0, 0, 0, 0.3))
	for i in 5: s.traco(Svg.oval(o, 0.18 + i * 0.18, 0.18 + i * 0.18), Color(verde, 0.6 if i == 4 else 0.35), 0.012 if i == 4 else 0.006)
	s.traco(Svg.reta(_p([0.1, 1.12, 1.9, 1.12]), false) + Svg.reta(_p([1, 0.22, 1, 2.02]), false), Color(verde, 0.35), 0.005)
	for i in 72:
		var d := Vector2.from_angle(TAU * i / 72)
		s.traco(Svg.reta(PackedVector2Array([o + d * 0.9, o + d * (0.93 if i % 6 else 0.97)]), false), Color(verde, 0.7), 0.006)
		if i % 6 == 0 and absf(d.x) < 0.9: s.pinta(Letras.caminho("%03d" % ((i * 5 + 90) % 360), "VT323", 0.08, o + d * 1.02 + Vector2(0, 0.025), 0.5), Color(verde, 0.8)) 
	var a0 := r.randf() * TAU
	for i in 16:
		var a := a0 - i * 0.05
		s.forma(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a) * 0.9, o + Vector2.from_angle(a - 0.052) * 0.9])), Svg.hexa(verde), 0.42 * pow(1.0 - i / 16.0, 1.6))
	s.traco(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a0) * 0.9]), false), verde.lightened(0.4), 0.011)
	for i in 6:
		var p := o + Vector2.from_angle(a0 - r.randf() * 2.4) * r.randf_range(0.3, 0.84)
		s.borrao(p, 0.07, 0.07, Color(verde.lightened(0.4), 0.75))
		s.pinta(Svg.oval(p, 0.019, 0.019), Color.WHITE)
	s.forma(Svg.ret(0, 0, 2, 3), s.radial(o, 1.9, [[0.0, Color(0, 0, 0, 0)], [0.5, Color(0, 0, 0, 0.12)], [0.85, Color(0.004, 0.02, 0.014, 0.96)]]))
	CapaReal._folha(im, s, w, h)


static func _teia(im: Image, e: Dictionary, c: Array, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> void:
	var breu: Color = c[0].darkened(0.5)
	im.fill(breu)
	var s := Svg.new()
	var o := Vector2(1, 1.06)
	s.borrao(o, 1.3, 1.4, Color(c[1], 0.7))
	s.borrao(o, 0.6, 0.6, Color(c[3], 0.3))
	var fio: Color = c[2]
	var ang := []
	for i in 14: ang.append(TAU * i / 14 + r.randf_range(-0.07, 0.07))
	for a in ang: s.traco(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a) * 2.6]), false), Color(fio, 0.75), 0.006)
	for k in 13:
		var raio := 0.3 + k * 0.125 + k * k * 0.004
		for i in 14:
			var p1 := o + Vector2.from_angle(ang[i]) * raio
			var p2: Vector2 = o + Vector2.from_angle(ang[(i + 1) % 14]) * (raio + 0.02 * sin(i))
			s.traco("M%s Q%s %s" % [Svg.pt(p1), Svg.pt((p1 + p2) / 2.0 * 0.86 + o * 0.14), Svg.pt(p2)], Color(fio, 0.55), 0.005)
			if r.randf() < 0.2: s.pinta(Svg.oval(p1, 0.011, 0.011), Color(1, 1, 1, 0.85))
	s = _sela(im, s, w, h)
	var n: int = e.pers.size()
	for i in range(mini(n, 5) - 1, -1, -1):
		var p: Vector2 = o if i == 0 else o + Vector2.from_angle(ang[[0, 10, 7, 3, 12][i]]) * 0.76
		var k := 0.62 if i == 0 else 0.34
		var a := Rect2(p - Vector2(k, k * 1.2) / 2, Vector2(k, k * 1.2))
		s.borrao(p + Vector2(0.02, 0.03), k * 0.75, k * 0.85, Color(0, 0, 0, 0.7))
		s = _sela(im, s, w, h)
		_oval_foto(im, _foto(e, c, i, a, w, c[1].lerp(c[2], 0.2) if i else c[3].darkened(0.3), {"giro": clampf((o.x - p.x) * 40, -26, 26)}, 0.95, i > 0), a, w)
		s.traco(Svg.oval(p, k / 2, k * 0.6), fio, 0.012 if i == 0 else 0.007)
		rostos.append(a)
		quem.append(i)
	var ar := o + Vector2.from_angle(ang[5]) * 0.95
	s.traco(Svg.reta(PackedVector2Array([Vector2(ar.x, -0.1), ar]), false), Color(fio, 0.6), 0.005)
	CapaAutor._simbolo(s, "aranha", ar, 0.36, breu.darkened(0.5), c[3], breu.darkened(0.5), 180)
	s.forma(Svg.ret(0, 2.0, 2, 1), s.linear(Vector2(0, 2.0), Vector2(0, 2.4), [[0.0, Color(breu, 0)], [1.0, Color(breu, 0.92)]]))
	CapaReal._folha(im, s, w, h)


static func _arvore(im: Image, e: Dictionary, c: Array, r: RandomNumberGenerator, w: int, h: int, rostos: Array, quem: Array) -> void:
	var pap: Color = Color("eadfc4").lerp(c[2], 0.35)
	var tr: Color = Color("4a2f1c").lerp(c[0], 0.4)
	im.fill(pap)
	var s := Svg.new()
	for i in 24: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), 0.5, 0.5, Color(tr, 0.045))
	var n: int = mini(e.pers.size(), 7)
	var lug := [Vector2(1.0, 1.46), Vector2(0.45, 1.16), Vector2(1.55, 1.16), Vector2(1.0, 0.86), Vector2(0.36, 0.52), Vector2(1.64, 0.52), Vector2(1.0, 0.34)]
	var base := Vector2(1, 2.3)
	s.pinta(Svg.curva(_p([0.86, 2.36, 0.9, 1.9, 0.93, 1.5, 0.96, 0.9, 1.04, 0.9, 1.07, 1.5, 1.1, 1.9, 1.16, 2.36, 1.4, 2.46, 1.05, 2.38, 0.95, 2.38, 0.6, 2.46]), true), tr)
	for i in range(1, 7):
		var o: Vector2 = lug[i]
		var de := Vector2(1, o.y + 0.5)
		if i == 3 or i == 6: de = Vector2(1, o.y + 0.4)
		s.traco(Svg.curva(Svg.quad(de, Vector2(lerpf(1, o.x, 0.6), o.y + 0.36), o)), tr, 0.05 if i < 4 else 0.035)
		for k in 5:
			var q := o + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.28, 0.42)
			s.traco(Svg.curva(Svg.quad(o, (o + q) / 2 + Vector2(0.04, -0.04), q)), tr, 0.012)
	for i in 420:   # folhas
		var o: Vector2 = lug[r.randi() % 7]
		var q := o + Vector2(r.randfn(0, 0.24), r.randfn(-0.03, 0.2))
		if q.y > 1.8: continue
		var cor: Color = [c[1], c[1].lightened(0.2), c[1].darkened(0.25), c[3]][0 if i % 9 else 3] if i % 3 else c[1].lightened(0.16)
		s.em(q, r.randf_range(0.6, 1.2), r.randf() * 360)
		s.pinta("M0 0 Q0.022 -0.02 0.055 0 Q0.022 0.02 0 0 Z", Color(cor, 0.9))
		s.fecha()
	s = _sela(im, s, w, h)
	for i in 7:
		var o: Vector2 = lug[i]
		var k := 0.4 if i == 0 else 0.31
		var a := Rect2(o - Vector2(k, k * 1.24) / 2, Vector2(k, k * 1.24))
		s.borrao(o + Vector2(0.02, 0.03), k * 0.75, k * 0.88, Color(0, 0, 0, 0.4))
		s = _sela(im, s, w, h)
		if i < n:
			_oval_foto(im, _foto(e, c, i, a, w, c[1].lerp(c[2], 0.5), {"giro": clampf((1.0 - o.x) * 30, -18, 18)}, 0.94, i > 3), a, w)
			rostos.append(a)
			quem.append(i)
		else:
			s.pinta(Svg.oval(o, k / 2, k * 0.62), c[0].lerp(pap, 0.2))
			s.pinta(Letras.caminho("?", "AbrilFatface", 0.24, o + Vector2(0, 0.08), 0.5), Color(pap, 0.7))
		s.traco(Svg.oval(o, k / 2, k * 0.62), Color("b8892f"), 0.028)
		s.traco(Svg.oval(o, k / 2 + 0.01, k * 0.62 + 0.01), Color("f1d58a"), 0.007)
	s.forma(Svg.ret(0, 2.25, 2, 0.8), s.linear(Vector2(0, 2.2), Vector2(0, 2.45), [[0.0, Color(pap, 0)], [1.0, Color(pap, 0.95)]]))
	CapaReal._folha(im, s, w, h)


static func _figurinha(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var campo: Color = [c[1], c[0], c[3]][int(e.semente) % 3]
	im.fill(campo)
	var s := Svg.new()
	for i in 14: for k in 10: if (i + k) % 2: s.pinta(Bandeira.estrela(Vector2(k * 0.24, i * 0.24), 0.035, 0), Color(1, 1, 1, 0.09))
	s.borrao(Vector2(1.05, 1.52), 1.0, 1.5, Color(0, 0, 0, 0.45))
	s.pinta(Svg.ret(0.16, 0.16, 1.68, 2.62, 0.1), Color("fbf8ef"))
	s.pinta(Svg.ret(0.22, 0.22, 1.56, 2.5, 0.07), c[3])
	s = _sela(im, s, w, h)
	var foto := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	foto.fill(c[1])
	for i in 24:
		var a := TAU * i / 24
		if i % 2: s.pinta(Svg.reta(PackedVector2Array([Vector2(1, 1.1), Vector2(1, 1.1) + Vector2.from_angle(a) * 2, Vector2(1, 1.1) + Vector2.from_angle(a + TAU / 24) * 2])), Color(c[2], 0.75))
	s.borrao(Vector2(1, 1.1), 0.9, 0.9, Color(c[2], 0.6))
	s = _sela(foto, s, w, h)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "estudio", e.lado, 0.35))
	CapaAutor._colar(im, foto, Svg.ret(0.3, 0.44, 1.4, 1.52, 0.05), w, h)
	s.traco(Svg.ret(0.3, 0.44, 1.4, 1.52, 0.05), Color("fbf8ef"), 0.02)
	var ti: Color = c[0] if c[3].get_luminance() > 0.3 else c[2]
	s.pinta(Letras.caminho("Nº %d" % (1 + r.randi() % 640), "BebasNeue", 0.13, Vector2(0.32, 0.375), 0.0), ti)
	for i in 5: s.pinta(Bandeira.estrela(Vector2(1.3 + i * 0.085, 0.33), 0.04, 0), ti if i < 4 else Color(ti, 0.3))
	for i in 3:
		var y := 2.5 + i * 0.075
		s.pinta(Letras.caminho(["CARISMA", "CORAGEM", "SORTE"][i], "LibreFranklin:wght=800", 0.05, Vector2(0.34, y + 0.036), 0.0), ti)
		s.pinta(Svg.ret(0.72, y, 0.94, 0.036, 0.018), Color(ti, 0.25))
		s.pinta(Svg.ret(0.72, y, 0.94 * r.randf_range(0.35, 1.0), 0.036, 0.018), ti)
	s.forma(Svg.reta(_p([0.3, 1.96, 0.9, 0.44, 1.25, 0.44, 0.65, 1.96])), "#ffffff", 0.1)
	CapaReal._folha(im, s, w, h)
