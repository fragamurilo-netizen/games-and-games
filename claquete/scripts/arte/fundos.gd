class_name Fundos
extends RefCounted
## Cenários de cartaz. Cada função desenha numa folha de 2 por 3 unidades (y para baixo) com a paleta recebida:
## c[0] escuro, c[1] meio, c[2] claro, c[3] destaque. h é a linha do horizonte.

const NOMES := {"liso": "Clarão", "claro": "Fundo claro", "raios": "Raios", "listras": "Listras", "formas": "Papel recortado", "espiral": "Espiral", "leque": "Leques déco", "xadrez": "Piso xadrez", "papel": "Papel antigo", "mapa": "Mapa de viagem", "flores": "Florido",
	"cidade": "Cidade à noite", "rua": "Rua sem saída", "morro": "Morro colorido", "chuva": "Chuva e luzes", "janela": "Luz da persiana", "palco": "Palco", "arena": "Estádio", "grade": "Grade néon", "nave": "Corredor da nave",
	"montanhas": "Montanhas", "mar": "Mar aberto", "praia": "Praia", "floresta": "Floresta", "deserto": "Deserto", "sertao": "Sertão", "neve": "Neve", "campo": "Campo", "estrada": "Estrada", "castelo": "Castelo", "templo": "Telhados do Oriente",
	"casa": "Casa na colina", "espaco": "Espaço", "fogo": "Brasas", "trincheira": "Fumaça e arame",
	"lugar_corredor": "Corredor de hotel", "lugar_hospital": "Hospital", "lugar_sala": "Sala de estar", "lugar_escritorio": "Escritório", "lugar_quarto": "Quarto", "lugar_delegacia": "Delegacia", "lugar_galpao": "Galpão", "lugar_salao": "Salão de baile",
	"lugar_restaurante": "Restaurante", "lugar_cafe": "Café", "lugar_bar": "Bar", "lugar_cozinha": "Cozinha", "lugar_laboratorio": "Laboratório", "lugar_mercado": "Mercado", "lugar_porao": "Porão", "lugar_tribunal": "Tribunal", "lugar_parlamento": "Parlamento",
	"lugar_estacao": "Estação", "lugar_aeroporto": "Aeroporto", "lugar_camarim": "Camarim", "lugar_banheiro": "Banheiro", "lugar_cofre": "Cofre", "lugar_igreja": "Igreja", "lugar_telhado": "Telhado"}


static func nome(k: String) -> String:
	return Banco.locacao(k.trim_prefix("postal_")).nome if k.begins_with("postal_") else String(NOMES.get(k, Paisagem.NOMES.get(k, ""))).to_lower()


static func desenha(s: Svg, nome: String, c: Array, semente: int, h := 1.9, px := 300) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	if nome.begins_with("filme_"):
		Paisagem.desenha(s, nome, c, semente, h, px)
		return
	if nome.begins_with("lugar_"):
		_lugar(s, nome.trim_prefix("lugar_"), c, semente)
		return
	if nome.begins_with("postal_"):
		_postal(s, nome.trim_prefix("postal_"), c, h)
		return
	match nome:
		"claro":
			_ceu(s, c[2].lightened(0.25), c[2].darkened(0.06))
			s.borrao(Vector2(1, 1.2), 1.5, 1.6, Color(1, 1, 1, 0.5))
		"raios": _raios(s, c, h)
		"listras": _listras(s, c, r)
		"formas": _formas(s, c, r)
		"espiral": _espiral(s, c)
		"leque": _leque(s, c)
		"xadrez": _xadrez(s, c, h)
		"papel": _papel(s, c, r)
		"mapa": _mapa(s, c, r)
		"flores": _flores(s, c, r)
		"cidade": _cidade(s, c, r, h)
		"rua": _rua(s, c, r)
		"morro": _morro(s, c, r, h)
		"chuva": _chuva(s, c, r)
		"janela": _janela(s, c)
		"palco": _palco(s, c)
		"arena": _arena(s, c, r, h)
		"grade": _grade(s, c, r, h)
		"nave": _nave(s, c)
		"montanhas": _montanhas(s, c, r, h)
		"mar": _mar(s, c, r, h)
		"praia": _praia(s, c, r, h)
		"floresta": _floresta(s, c, r, h)
		"deserto": _deserto(s, c, r, h)
		"sertao": _sertao(s, c, r, h)
		"neve": _neve(s, c, r, h)
		"campo": _campo(s, c, r, h)
		"estrada": _estrada(s, c, r, h)
		"castelo": _castelo(s, c, r, h)
		"templo": _templo(s, c, r, h)
		"casa": _casa(s, c, r, h)
		"espaco": _espaco(s, c, r)
		"fogo": _fogo(s, c, r)
		"trincheira": _trincheira(s, c, r, h)
		_: _liso(s, c)


## Um dos lugares dos filmes, esticado para a folha em pé: a cena fica embaixo e a parede sobe até o alto.
## A cidade ou paisagem da história, em corte vertical e puxada para a paleta da capa.
static func _postal(s: Svg, id: String, c: Array, h: float) -> void:
	var corpo := s.corpo.size()
	var defs := s.defs.size()
	var y := h - 1.35 * 1.12
	var p: Array = Postal.TONS[Postal.LUGARES.get(id, "dia")].map(func(x): return Color(x))
	s.pinta(Svg.ret(0, 0, 2, 3), p[0])
	s.pinta(Svg.ret(0, y + 2.1, 2, 3), p[2])
	s.abre('transform="translate(%s) scale(1.12)"' % Svg.pt(Vector2(1.0 - 1.12 * clampf(Postal.FOCO.get(id, 1.5), 1.0, 2.0), y)))
	Postal.desenha(s, id)
	s.fecha()
	s.troca(func(x: Color) -> Color:
		var l := x.get_luminance()
		var q: Color = c[0].darkened(0.2).lerp(c[1], l / 0.45) if l < 0.45 else c[1].lerp(c[2], (l - 0.45) / 0.55)
		return x.lerp(q, 0.5), corpo, defs)
	s.forma(Svg.ret(0, 0, 2, 1.0), s.linear(Vector2.ZERO, Vector2(0, 1.0), [[0.0, Color(c[0], 0.75)], [1.0, Color(c[0], 0.0)]]))
	s.forma(Svg.ret(0, 2.2, 2, 0.8), s.linear(Vector2(0, 2.2), Vector2(0, 3), [[0.0, Color(c[0], 0.0)], [1.0, Color(c[0].darkened(0.3), 0.92)]]))


static func _lugar(s: Svg, nome: String, c: Array, semente: int) -> void:
	var noite := semente % 3 != 0
	s.pinta(Svg.ret(0, 0, 2, 3), c[0])
	s.abre('transform="translate(%s) scale(1.72)"' % Svg.pt(Vector2(-0.72, -1.02)))
	Cenarios.desenha(s, nome, c, semente, noite)
	s.fecha()
	s.forma(Svg.ret(0, 0, 2, 1.1), s.linear(Vector2.ZERO, Vector2(0, 1.1), [[0.0, c[0].darkened(0.25)], [0.42, c[0].darkened(0.1)], [1.0, Color(c[0], 0.0)]]))
	s.forma(Svg.ret(0, 2.3, 2, 0.7), s.linear(Vector2(0, 2.3), Vector2(0, 3), [[0.0, Color(c[0], 0.0)], [1.0, Color(c[0].darkened(0.3), 0.9)]]))


static func _ceu(s: Svg, a: Color, b: Color, h := 3.0, m = null) -> void:
	s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2(0, 0), Vector2(0, h), [[0.0, a], [1.0, b]] if m == null else [[0.0, a], [0.55, m], [1.0, b]]))


static func _sol(s: Svg, x: float, y: float, r: float, cor: Color, halo := 2.6) -> void:
	s.borrao(Vector2(x, y), r * halo, r * halo, Color(cor, 0.55))
	s.pinta(Svg.oval(Vector2(x, y), r, r), cor)


static func _serra(r: RandomNumberGenerator, y: float, alt: float, n: int, agudo := false) -> String:
	var p := PackedVector2Array([Vector2(-0.1, 3.1), Vector2(-0.1, 3.1)])
	for i in n + 1:
		p.append(Vector2(-0.1 + 2.2 * i / n, y - alt * r.randf() * (1.0 if i % 2 else 0.25)))
	p.append(Vector2(2.1, 3.1)); p.append(Vector2(2.1, 3.1))
	return Svg.reta(p) if agudo else Svg.curva(p, true)


static func _estrelas(s: Svg, r: RandomNumberGenerator, n: int, ate: float, cor := Color.WHITE) -> void:
	for i in n:
		var t := r.randf_range(0.004, 0.011)
		s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * ate), t, t), Color(cor, r.randf_range(0.35, 0.95)))


static func _liso(s: Svg, c: Array) -> void:
	_ceu(s, c[0].lerp(c[1], 0.55), c[0])
	s.borrao(Vector2(1, 1.15), 1.5, 1.5, Color(c[2], 0.75))


static func _raios(s: Svg, c: Array, h: float) -> void:
	_ceu(s, c[1], c[1].lerp(c[2], 0.35))
	var o := Vector2(1, h * 0.72)
	for i in 14:
		var a := TAU * i / 14.0
		s.pinta(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a) * 4.0, o + Vector2.from_angle(a + TAU / 28.0) * 4.0])), Color(c[2], 0.85))
	s.borrao(o, 1.3, 1.3, Color(c[3], 0.55))
	s.borrao(Vector2(1, 3.1), 2.2, 0.9, Color(c[0], 0.7))


static func _listras(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[1])
	var x := -3.0
	var k := 0
	while x < 2.4:
		var w := r.randf_range(0.1, 0.42)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(x + 3, 0), Vector2(x + 3 + w, 0), Vector2(x + w, 3), Vector2(x, 3)])), [c[0], c[2], c[3], c[1]][k % 4])
		x += w
		k += 1


static func _formas(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[2])
	for i in 7:
		var o := Vector2(r.randf_range(-0.1, 1.9), r.randf_range(-0.1, 2.9))
		var t := r.randf_range(0.35, 1.05)
		var p := PackedVector2Array()
		var n := r.randi_range(4, 6)
		for k in n: p.append(o + Vector2.from_angle(TAU * k / n + r.randf_range(-0.3, 0.3)) * t * r.randf_range(0.6, 1.1))
		s.pinta(Svg.reta(p), [c[0], c[3], c[1], c[0]][i % 4])


static func _espiral(s: Svg, c: Array) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[3])
	for b in 2:
		var p := PackedVector2Array()
		for i in 150:
			var a := i * 0.21 + b * PI
			p.append(Vector2(1, 1.3) + Vector2.from_angle(a) * (0.02 + i * 0.0145))
		s.traco(Svg.curva(p), c[0] if b == 0 else c[2], 0.075)


static func _leque(s: Svg, c: Array) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[0])
	var l := 0
	var y := 3.3
	while y > -0.3:
		for i in range(-1, 6):
			var o := Vector2(i * 0.5 + (0.25 if l % 2 else 0.0), y)
			for k in 4:
				var q := 0.25 - k * 0.06
				s.pinta(Svg.oval(o, q, q), [c[0], c[1], c[0], c[3]][k])
				s.traco(Svg.oval(o, q, q), Color(c[3], 0.9), 0.007)
		y -= 0.125
		l += 1


static func _xadrez(s: Svg, c: Array, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	var f := Vector2(1, h)
	for j in 9:
		var y0 := h + (3.0 - h) * pow(j / 9.0, 2.0) + 0.02
		var y1 := h + (3.0 - h) * pow((j + 1) / 9.0, 2.0) + 0.02
		for i in range(-9, 9):
			if (i + j) % 2: continue
			var q := func(k: int, y: float) -> Vector2: return Vector2(1 + k * 0.34 * (y - f.y + 0.04) / (3.0 - f.y), y)
			s.pinta(Svg.reta(PackedVector2Array([q.call(i, y0), q.call(i + 1, y0), q.call(i + 1, y1), q.call(i, y1)])), c[2])
	s.borrao(Vector2(1, h), 1.6, 0.35, Color(c[0], 0.9))


static func _papel(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_ceu(s, c[2], c[2].darkened(0.12))
	for i in 9: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.2, 0.8), r.randf_range(0.2, 0.7), Color(c[1], r.randf_range(0.05, 0.16)))
	for q in [[Vector2(1, -0.1), 1.6, 0.35], [Vector2(1, 3.1), 1.6, 0.35], [Vector2(-0.1, 1.5), 0.3, 2.0], [Vector2(2.1, 1.5), 0.3, 2.0]]: s.borrao(q[0], q[1], q[2], Color(c[0], 0.4))


static func _mapa(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_papel(s, c, r)
	for k in 4:
		var p := PackedVector2Array()
		var o := Vector2(r.randf_range(0.1, 1.9), r.randf_range(0.2, 2.8))
		for i in 11: p.append(o + Vector2.from_angle(TAU * i / 11.0) * r.randf_range(0.28, 0.62))
		s.pinta(Svg.curva(p, true), Color(c[1], 0.45))
		s.traco(Svg.curva(p, true), Color(c[0], 0.6), 0.012)
	for i in 5: s.traco(Svg.reta(PackedVector2Array([Vector2(0, 0.3 + i * 0.6), Vector2(2, 0.3 + i * 0.6)]), false) + Svg.reta(PackedVector2Array([Vector2(0.2 + i * 0.4, 0), Vector2(0.2 + i * 0.4, 3)]), false), Color(c[0], 0.22), 0.007)
	s.traco(Svg.curva(PackedVector2Array([Vector2(0.2, 2.6), Vector2(0.6, 2.1), Vector2(0.9, 1.5), Vector2(1.5, 1.2), Vector2(1.7, 0.5)])), c[3], 0.028, 'stroke-dasharray="%s %s"' % [Svg.f(0.07), Svg.f(0.05)])
	for a in 8: s.pinta(Svg.reta(PackedVector2Array([Vector2(1.6, 2.5) + Vector2.from_angle(TAU * a / 8.0) * (0.26 if a % 2 == 0 else 0.15), Vector2(1.6, 2.5) + Vector2.from_angle(TAU * a / 8.0 + 0.4) * 0.05, Vector2(1.6, 2.5) + Vector2.from_angle(TAU * a / 8.0 - 0.4) * 0.05])), c[0])


static func _flor(s: Svg, o: Vector2, t: float, a: Color, b: Color, n := 5, giro := 0.0) -> void:
	for i in n:
		var v := Vector2.from_angle(giro + TAU * i / n)
		s.forma(Svg.curva(PackedVector2Array([o, o + v.rotated(-0.5) * t * 0.75, o + v * t, o + v.rotated(0.5) * t * 0.75, o]), true), s.radial(o, t, [[0.0, a.darkened(0.3)], [1.0, a]]))
	s.pinta(Svg.oval(o, t * 0.2, t * 0.2), b)


static func _flores(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_ceu(s, c[2].lerp(c[1], 0.15), c[2])
	for i in 34:
		var b := r.randf() * TAU
		var o := Vector2(1, 1.4) + Vector2(cos(b) * r.randf_range(0.8, 1.25), sin(b) * r.randf_range(1.15, 1.75))
		var v := Vector2.from_angle(r.randf() * TAU)
		s.pinta(Svg.curva(PackedVector2Array([o, o + v.rotated(-0.5) * 0.16, o + v * 0.34, o + v.rotated(0.5) * 0.16]), true), c[0].lerp(Color("3d6b45"), 0.65))
		_flor(s, o, r.randf_range(0.1, 0.25), c[3] if i % 3 else c[1], c[2].lightened(0.3), 5 + i % 2, b)


static func _predios(s: Svg, r: RandomNumberGenerator, y: float, alt: float, cor: Color, luz: Color, dens: float) -> void:
	var x := -0.05
	while x < 2.05:
		var w := r.randf_range(0.12, 0.3)
		var a := alt * r.randf_range(0.35, 1.0)
		s.pinta(Svg.ret(x, y - a, w + 0.01, 3.2 - y + a), cor)
		if r.randf() < 0.3: s.pinta(Svg.ret(x + w * 0.45, y - a - 0.13, 0.012, 0.13), cor)
		var d := ""
		var yy := y - a + 0.05
		while yy < y + 0.6:
			var xx := x + 0.025
			while xx < x + w - 0.03:
				if r.randf() < dens: d += Svg.ret(xx, yy, 0.018, 0.026)
				xx += 0.035
			yy += 0.055
		if d: s.pinta(d, Color(luz, 0.85))
		x += w


static func _cidade(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h, c[0].lerp(c[1], 0.45))
	_estrelas(s, r, 40, 1.0)
	_sol(s, r.randf_range(0.5, 1.5), 0.75, 0.3, c[2], 2.2)
	_predios(s, r, h + 0.1, 0.95, c[1].lerp(c[0], 0.45), c[3], 0.12)
	s.borrao(Vector2(1, h + 0.1), 1.6, 0.4, Color(c[1], 0.5))
	_predios(s, r, h + 0.45, 0.8, c[0].darkened(0.35), c[3], 0.3)


static func _rua(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[0])
	var f := Vector2(1, 1.55)
	s.pinta(Svg.reta(PackedVector2Array([Vector2(0.55, 0), Vector2(1.45, 0), Vector2(1.12, 1.55), Vector2(0.88, 1.55)])), c[1])
	s.borrao(f, 0.8, 1.2, Color(c[2], 0.95))
	s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.3, 3), Vector2(2.3, 3), Vector2(1.12, 1.55), Vector2(0.88, 1.55)])), c[0].lerp(c[1], 0.35))
	for l in [-1.0, 1.0]:
		var o: Color = c[0].darkened(0.25)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(1 + l * 1.05, 0), Vector2(1 + l * 0.5, 0), Vector2(1 + l * 0.13, 1.5), Vector2(1 + l * 0.13, 1.57), Vector2(1 + l * 1.05, 2.8)])), o)
		for i in 7:
			var k := pow(i / 7.0, 0.7)
			for j in 5:
				if r.randf() < 0.45: continue
				var x := lerpf(1.02, 0.17, k)
				var x2 := lerpf(1.02, 0.17, pow((i + 0.55) / 7.0, 0.7))
				var y := lerpf(0.05 + j * 0.42, 1.44 + j * 0.02, k)
				var y2 := lerpf(0.05 + j * 0.42, 1.44 + j * 0.02, pow((i + 0.55) / 7.0, 0.7))
				var e := lerpf(0.24, 0.012, k)
				s.pinta(Svg.reta(PackedVector2Array([Vector2(1 + l * x, y), Vector2(1 + l * x2, y2), Vector2(1 + l * x2, y2 + e * 0.8), Vector2(1 + l * x, y + e)])), Color(c[3], r.randf_range(0.35, 0.9)))
	s.borrao(Vector2(1, 2.1), 0.45, 0.8, Color(c[2], 0.4))


static func _morro(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, 1.5, 0.6, 0.2, c[2].lightened(0.3))
	s.pinta(_serra(r, h - 0.5, 0.5, 4), Color(c[1].lerp(c[2], 0.4), 1.0))
	var cores := [c[3], c[2], c[1].lightened(0.25), c[3].lerp(c[2], 0.5), Color("d98a5b"), Color("e8d2a8"), c[1]]
	for l in 13:
		var y := h - 0.55 + l * 0.15
		var x := -0.1 + r.randf() * 0.1
		while x < 2.05:
			var w := r.randf_range(0.12, 0.22)
			var yy := y + 0.28 * absf(x - 1.35) + r.randf_range(-0.03, 0.03)
			var cc: Color = cores[r.randi() % cores.size()]
			cc = cc.lerp(c[0], 0.12 + 0.03 * (13 - l) * 0.3)
			s.pinta(Svg.ret(x, yy, w, 0.5), cc)
			s.pinta(Svg.ret(x + w * 0.72, yy, w * 0.28, 0.5), Color(c[0], 0.3))
			s.pinta(Svg.ret(x - 0.01, yy - 0.012, w + 0.02, 0.022), Color(c[0], 0.6))
			s.pinta(Svg.ret(x + w * 0.2, yy + 0.05, 0.035, 0.045), Color(c[0], 0.85) if r.randf() < 0.6 else Color("ffe9a8"))
			x += w + r.randf_range(0.0, 0.03)


static func _chuva(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_ceu(s, c[0], c[1], 3.0)
	for i in 38:
		var o := Vector2(r.randf() * 2, r.randf_range(0.2, 2.9))
		var t := r.randf_range(0.05, 0.22)
		var k: Color = [c[3], c[2], c[1].lightened(0.3)][i % 3]
		s.pinta(Svg.oval(o, t, t), Color(k, r.randf_range(0.12, 0.4)))
		s.traco(Svg.oval(o, t, t), Color(k, 0.35), 0.008)
	for i in 80:
		var x := r.randf_range(-0.1, 2.3)
		var y := r.randf_range(-0.2, 3)
		s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x - 0.045, y + r.randf_range(0.12, 0.3))]), false), Color(c[2].lightened(0.4), r.randf_range(0.15, 0.5)), 0.008)


static func _janela(s: Svg, c: Array) -> void:
	_ceu(s, c[0], c[0].darkened(0.3))
	for i in 13:
		var y := 0.2 + i * 0.2
		s.forma(Svg.reta(PackedVector2Array([Vector2(0.05, y), Vector2(1.95, y - 0.35), Vector2(1.95, y - 0.24), Vector2(0.05, y + 0.12)])), s.linear(Vector2(0, 0), Vector2(2, 0), [[0.0, Color(c[2], 0.0)], [0.3, Color(c[2], 0.85)], [0.8, Color(c[3], 0.6)], [1.0, Color(c[3], 0.0)]]))


static func _palco(s: Svg, c: Array) -> void:
	_ceu(s, c[0].darkened(0.4), c[0])
	for l in [-1.0, 1.0]:
		for i in 6:
			var x: float = 1 + l * (1.05 - i * 0.1)
			s.forma(Svg.curva(PackedVector2Array([Vector2(x, -0.1), Vector2(x - l * 0.02, 1.2), Vector2(x + l * 0.05, 2.6), Vector2(x - l * 0.13, 2.6), Vector2(x - l * 0.12, 1.2), Vector2(x - l * 0.16, -0.1)]), true), s.linear(Vector2(x, 0), Vector2(x - l * 0.14, 0), [[0.0, c[3].darkened(0.55)], [0.5, c[3]], [1.0, c[3].darkened(0.5)]]))
	for i in 9:
		s.forma(Svg.curva(PackedVector2Array([Vector2(-0.1 + i * 0.25, -0.1), Vector2(-0.08 + i * 0.25, 0.22), Vector2(0.03 + i * 0.25, 0.34), Vector2(0.14 + i * 0.25, 0.22), Vector2(0.16 + i * 0.25, -0.1)]), true), s.linear(Vector2(0, 0), Vector2(0, 0.34), [[0.0, c[3].darkened(0.5)], [1.0, c[3]]]))
	s.pinta(Svg.ret(0, 2.5, 2, 0.6), c[1].darkened(0.45))
	s.forma(Svg.reta(PackedVector2Array([Vector2(0.92, -0.1), Vector2(1.08, -0.1), Vector2(1.6, 2.62), Vector2(0.4, 2.62)])), s.linear(Vector2(1, 0), Vector2(1, 2.7), [[0.0, Color(c[2], 0.55)], [1.0, Color(c[2], 0.14)]]))
	s.pinta(Svg.oval(Vector2(1, 2.64), 0.66, 0.14), Color(c[2], 0.75))


static func _arena(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	for l in 4:
		s.pinta(Svg.oval(Vector2(1, h + 0.15 + l * 0.14), 1.7 - l * 0.12, 0.42), c[0].lerp(c[1], 0.12 * l))
		for i in 70: s.pinta(Svg.oval(Vector2(r.randf() * 2, h - 0.12 + l * 0.14 + r.randf() * 0.1), 0.012, 0.012), Color(c[2], r.randf_range(0.2, 0.9)))
	s.forma(Svg.oval(Vector2(1, h + 1.2), 1.7, 0.8), s.radial(Vector2(1, h + 0.9), 1.4, [[0.0, Color("5fae5a")], [1.0, Color("1f4d2c")]]))
	for x in [0.15, 0.62, 1.38, 1.85]:
		s.borrao(Vector2(x, 0.5), 0.42, 0.42, Color(c[2], 0.8))
		for i in 6: s.pinta(Svg.oval(Vector2(x - 0.05 + (i % 3) * 0.05, 0.47 + (i / 3) * 0.05), 0.02, 0.02), Color.WHITE)
		s.forma(Svg.reta(PackedVector2Array([Vector2(x, 0.5), Vector2(1 + (x - 1) * 0.2 - 0.5, h + 0.9), Vector2(1 + (x - 1) * 0.2 + 0.5, h + 0.9)])), s.linear(Vector2(x, 0.5), Vector2(1, h + 0.9), [[0.0, Color(c[2], 0.4)], [1.0, Color(c[2], 0.0)]]))


static func _grade(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	_estrelas(s, r, 60, h * 0.8)
	s.forma(Svg.oval(Vector2(1, h - 0.42), 0.62, 0.62), s.linear(Vector2(1, h - 1), Vector2(1, h + 0.1), [[0.0, c[2]], [1.0, c[3]]]))
	for i in 6: s.pinta(Svg.ret(0.3, h - 0.42 + i * 0.1, 1.4, 0.015 + i * 0.008), c[1])
	s.pinta(Svg.ret(0, h, 2, 3 - h), c[0].darkened(0.3))
	var d := ""
	for i in 13: d += Svg.reta(PackedVector2Array([Vector2(1 + (i - 6) * 0.07, h), Vector2(1 + (i - 6) * 0.8, 3.05)]), false)
	for i in 9: d += Svg.reta(PackedVector2Array([Vector2(0, h + (3 - h) * pow(i / 8.0, 2.1)), Vector2(2, h + (3 - h) * pow(i / 8.0, 2.1))]), false)
	s.traco(d, Color(c[3], 0.3), 0.035)
	s.traco(d, c[3].lightened(0.3), 0.011)


static func _nave(s: Svg, c: Array) -> void:
	s.pinta(Svg.ret(0, 0, 2, 3), c[0])
	var f := Vector2(1, 1.35)
	for i in 8:
		var k := pow(1.0 - i / 8.0, 1.6) * 1.55 + 0.05
		var p := PackedVector2Array()
		for q in [Vector2(-0.45, -1), Vector2(0.45, -1), Vector2(0.75, -0.45), Vector2(0.75, 0.5), Vector2(0.45, 1), Vector2(-0.45, 1), Vector2(-0.75, 0.5), Vector2(-0.75, -0.45)]: p.append(f + q * k)
		s.pinta(Svg.reta(p), c[0].lerp(c[1], 0.12 + 0.75 * i / 8.0))
		s.traco(Svg.reta(p), c[3] if i % 2 else c[2], 0.008 + 0.012 * k)
		for l in [-1.0, 1.0]: s.pinta(Svg.ret(f.x + l * 0.68 * k - 0.02 * k, f.y - 0.2 * k, 0.04 * k, 0.36 * k), Color(c[2], 0.85))
	s.borrao(f, 0.5, 0.6, Color(c[2].lightened(0.4), 0.95))


static func _montanhas(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, r.randf_range(0.5, 1.5), h * 0.45, 0.22, c[2].lightened(0.35))
	for i in 5:
		var k := i / 4.0
		s.pinta(_serra(r, h - 0.35 + k * 0.75, 0.95 - k * 0.45, 9 - i, true), c[2].lerp(c[1], 0.45 + 0.3 * k).lerp(c[0], k))
		s.borrao(Vector2(1, h - 0.15 + k * 0.75), 1.6, 0.16, Color(c[2], 0.35 * (1.0 - k)))


static func _mar(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, 1.0, h - 0.18, 0.3, c[3])
	for i in 5: s.borrao(Vector2(r.randf() * 2, r.randf_range(0.2, h - 0.6)), r.randf_range(0.3, 0.7), 0.06, Color(c[2].lightened(0.4), 0.6))
	s.forma(Svg.ret(0, h, 2, 3 - h), s.linear(Vector2(0, h), Vector2(0, 3), [[0.0, c[1]], [1.0, c[0]]]))
	for i in 60:
		var k := pow(r.randf(), 1.5)
		var y := h + 0.02 + k * (3 - h)
		var perto := r.randf() < 0.55
		var x := 1 + r.randfn(0, 0.12 + k * 0.25) if perto else r.randf() * 2
		var w := 0.04 + k * 0.28
		s.traco(Svg.curva(PackedVector2Array([Vector2(x - w, y), Vector2(x - w * 0.3, y - 0.012 - k * 0.02), Vector2(x + w * 0.4, y + 0.008), Vector2(x + w, y)])), Color(c[3] if perto else c[2], 0.75 if perto else 0.25), 0.008 + k * 0.014)


static func _palmeira(s: Svg, x: float, y: float, t: float, inc: float, cor: Color) -> void:
	var topo := Vector2(x + inc, y - t)
	s.pinta(Svg.fita(Svg.quad(Vector2(x, y), Vector2(x + inc * 0.2, y - t * 0.6), topo, 10), PackedFloat32Array([0.06 * t, 0.03 * t])), cor)
	for a in [-2.9, -2.45, -1.9, -1.2, -0.65, -0.2, 0.25, 3.3]:
		var v := Vector2.from_angle(a)
		var fim := topo + v * t * 0.42 + Vector2(0, t * 0.17)
		s.pinta(Svg.fita(Svg.quad(topo, topo + v * t * 0.3 - Vector2(0, t * 0.05), fim, 8), PackedFloat32Array([0.02, t * 0.085, t * 0.07, 0.005])), cor)


static func _praia(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_mar(s, c, r, h - 0.15)
	s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.1, h + 0.75), Vector2(0.7, h + 0.62), Vector2(1.4, h + 0.8), Vector2(2.1, h + 0.55), Vector2(2.1, 3.1), Vector2(-0.1, 3.1)]), true), Color("e8cf9d").lerp(c[2], 0.25))
	_palmeira(s, 0.12, h + 0.95, 1.65, 0.28, c[0])
	_palmeira(s, 1.95, h + 0.85, 1.3, -0.3, c[0])


static func _floresta(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h + 0.6)
	s.borrao(Vector2(1, h - 0.3), 0.7, 1.0, Color(c[2].lightened(0.35), 0.9))
	for k in 4:
		var cor: Color = c[2].lerp(c[1], 0.4).lerp(c[0].darkened(0.2), k / 3.0)
		for i in 9 - k:
			var x := r.randf_range(-0.05, 2.05)
			if k > 1 and absf(x - 1) < 0.4: x += 0.6 * signf(x - 1.0)
			var w := (0.025 + 0.035 * k) * r.randf_range(0.7, 1.3)
			s.pinta(Svg.fita(PackedVector2Array([Vector2(x, h + 0.35 + k * 0.28), Vector2(x + r.randf_range(-0.03, 0.03), h * 0.5), Vector2(x + r.randf_range(-0.08, 0.08), -0.1)]), PackedFloat32Array([w * 1.7, w, w * 0.7])), cor)
			for j in 3:
				var y := r.randf_range(0.1, h * 0.7)
				var l := -1.0 if r.randf() < 0.5 else 1.0
				s.pinta(Svg.fita(Svg.quad(Vector2(x, y), Vector2(x + l * 0.12, y - 0.05), Vector2(x + l * r.randf_range(0.15, 0.32), y - r.randf_range(0.1, 0.25))), PackedFloat32Array([w * 0.5, 0.004])), cor)
		s.pinta(_serra(r, h + 0.4 + k * 0.25, 0.1, 7), cor)
		s.borrao(Vector2(1, h + 0.35 + k * 0.25), 1.4, 0.14, Color(c[2], 0.3 - 0.07 * k))


static func _deserto(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, 1.35, h * 0.5, 0.42, c[3].lightened(0.15), 2.0)
	for i in 4:
		var y := h - 0.05 + i * 0.3
		var x := r.randf_range(0.3, 1.6)
		var cor: Color = c[3].lerp(c[2], 0.35).lerp(c[0], 0.12 + i * 0.2)
		s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, y + 0.18), Vector2(x * 0.5, y + 0.05), Vector2(x, y - 0.18), Vector2(x, y - 0.18), Vector2((x + 2.2) * 0.5, y + 0.02), Vector2(2.2, y + 0.1), Vector2(2.2, 3.1), Vector2(-0.2, 3.1)]), true), cor)
		s.pinta(Svg.curva(PackedVector2Array([Vector2(x, y - 0.18), Vector2(x - 0.12, y + 0.1), Vector2(x + 0.05, y + 0.5), Vector2(x + 0.9, y + 0.6), Vector2(2.2, y + 0.4), Vector2(2.2, y + 0.1), Vector2((x + 2.2) * 0.5, y + 0.02)]), true), Color(c[0], 0.22))


static func _cacto(s: Svg, x: float, y: float, t: float, cor: Color) -> void:
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x, y - t)]), false), cor, t * 0.17)
	for l in [[-1.0, 0.45, 0.8], [1.0, 0.3, 0.65]]: s.traco(Svg.curva(PackedVector2Array([Vector2(x, y - t * l[1]), Vector2(x + l[0] * t * 0.25, y - t * l[1]), Vector2(x + l[0] * t * 0.3, y - t * l[2])])), cor, t * 0.12)


static func _sertao(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, 0.65, h * 0.42, 0.34, c[3], 2.2)
	s.pinta(_serra(r, h - 0.05, 0.3, 5), c[1].lerp(c[0], 0.45))
	s.pinta(Svg.ret(0, h, 2, 3 - h), c[3].lerp(c[0], 0.45))
	for i in 26:
		var y := h + 0.08 + r.randf() * (2.9 - h)
		var x := r.randf() * 2
		var k := 0.05 + (y - h) * 0.2
		s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x + k, y + k * 0.3), Vector2(x + k * 0.7, y + k * 0.9)]), false) + Svg.reta(PackedVector2Array([Vector2(x + k, y + k * 0.3), Vector2(x + k * 1.9, y + k * 0.15)]), false), Color(c[0], 0.5), 0.009)
	_cacto(s, 1.6, h + 0.45, 0.95, c[0])
	_cacto(s, 0.2, h + 0.2, 0.5, c[0])


static func _pinheiro(s: Svg, x: float, y: float, t: float, cor: Color, neve: Color) -> void:
	for i in 4:
		var a := y - t * (0.12 + i * 0.2)
		var w := t * (0.3 - i * 0.055)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(x - w, a), Vector2(x, a - t * 0.36), Vector2(x + w, a)])), cor)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(x - w * 0.55, a - t * 0.16), Vector2(x, a - t * 0.36), Vector2(x + w * 0.2, a - t * 0.28), Vector2(x - w * 0.1, a - t * 0.18)])), neve)


static func _neve(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_montanhas(s, c, r, h - 0.2)
	s.pinta(_serra(r, h + 0.25, 0.15, 5), Color("eaf1f6").lerp(c[2], 0.3))
	for i in 9: _pinheiro(s, r.randf() * 2, h + r.randf_range(0.2, 0.6), r.randf_range(0.4, 0.95), c[0].lerp(c[1], 0.2), Color("eaf1f6"))
	s.pinta(_serra(r, h + 0.75, 0.12, 4), Color("f6fafc"))
	for i in 90: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 3), 0.006 + r.randf() * 0.012, 0.006 + r.randf() * 0.012), Color(1, 1, 1, r.randf_range(0.4, 0.95)))


static func _campo(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	for i in 6: s.borrao(Vector2(r.randf() * 2, r.randf_range(0.2, h - 0.5)), r.randf_range(0.3, 0.6), r.randf_range(0.06, 0.14), Color(1, 1, 1, 0.5))
	s.pinta(_serra(r, h, 0.2, 4), c[1].lerp(c[0], 0.35))
	s.pinta(Svg.ret(1.35, h - 0.22, 0.32, 0.26), c[0])
	s.pinta(Svg.reta(PackedVector2Array([Vector2(1.3, h - 0.2), Vector2(1.51, h - 0.38), Vector2(1.72, h - 0.2)])), c[0].darkened(0.2))
	s.forma(Svg.ret(0, h + 0.02, 2, 3 - h), s.linear(Vector2(0, h), Vector2(0, 3), [[0.0, c[3].lerp(c[2], 0.3)], [1.0, c[3].lerp(c[0], 0.4)]]))
	for i in 130:
		var k := r.randf()
		var x := r.randf() * 2
		var y := h + 0.1 + k * (3.05 - h)
		s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x + r.randf_range(-0.03, 0.05), y - 0.06 - k * 0.2)]), false), Color(c[2] if i % 3 else c[0], 0.6), 0.006 + k * 0.012)


static func _estrada(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[1], c[2], h)
	_sol(s, 1.0, h - 0.05, 0.36, c[3], 2.4)
	s.pinta(_serra(r, h, 0.32, 8, true), c[1].lerp(c[0], 0.6))
	s.pinta(Svg.ret(0, h, 2, 3 - h), c[0].lerp(c[3], 0.25))
	s.pinta(Svg.reta(PackedVector2Array([Vector2(0.96, h), Vector2(1.04, h), Vector2(1.95, 3.05), Vector2(0.05, 3.05)])), c[0].darkened(0.25))
	for i in 7:
		var a := pow(i / 7.0, 2.0)
		var b := pow((i + 0.5) / 7.0, 2.0)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(1 - 0.003 - a * 0.035, h + a * (3 - h)), Vector2(1 + 0.003 + a * 0.035, h + a * (3 - h)), Vector2(1 + 0.003 + b * 0.035, h + b * (3 - h)), Vector2(1 - 0.003 - b * 0.035, h + b * (3 - h))])), c[3].lightened(0.3))
	for i in 6:
		var k := pow(i / 6.0, 1.8) + 0.02
		var x := 1.05 + k * 1.15
		s.pinta(Svg.ret(x, h - k * 1.3, 0.008 + 0.03 * k, k * 1.5), c[0].darkened(0.3))
		s.pinta(Svg.ret(x - 0.09 * k, h - k * 1.22, 0.22 * k, 0.008 + 0.02 * k), c[0].darkened(0.3))


static func _castelo(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	_sol(s, 0.75, 0.75, 0.42, c[2], 1.9)
	s.pinta(_serra(r, h, 0.4, 6, true), c[1].lerp(c[0], 0.4))
	var o: Color = c[0].darkened(0.3)
	s.pinta(Svg.curva(PackedVector2Array([Vector2(0.2, h + 0.7), Vector2(0.75, h - 0.1), Vector2(1.05, h - 0.2), Vector2(1.55, h - 0.15), Vector2(2.2, h + 0.7), Vector2(2.2, 3.1), Vector2(-0.1, 3.1)]), true), o)
	for t in [[0.8, 0.16, 0.6], [1.02, 0.22, 0.95], [1.3, 0.2, 0.7], [1.52, 0.13, 0.5], [0.66, 0.1, 0.38]]:
		s.pinta(Svg.ret(t[0], h - 0.1 - t[2], t[1], t[2] + 0.2), o)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(t[0] - 0.03, h - 0.1 - t[2]), Vector2(t[0] + t[1] * 0.5, h - 0.1 - t[2] - t[1] * 1.9), Vector2(t[0] + t[1] + 0.03, h - 0.1 - t[2])])), o)
		s.pinta(Svg.ret(t[0] + t[1] * 0.4, h - 0.02 - t[2], 0.025, 0.06), c[3])
	s.pinta(Svg.ret(0.7, h - 0.35, 0.9, 0.35), o)
	for i in 7:
		var p := Vector2(r.randf_range(0.3, 1.7), r.randf_range(0.3, 1.0))
		s.traco(Svg.curva(PackedVector2Array([p - Vector2(0.06, 0.02), p - Vector2(0.03, 0.035), p, p + Vector2(0.03, -0.035), p + Vector2(0.06, -0.02)])), o, 0.012)


static func _templo(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	_sol(s, 1.3, 0.85, 0.48, c[2], 1.8)
	s.pinta(_serra(r, h, 0.55, 5), c[1].lerp(c[0], 0.35))
	var o: Color = c[0].darkened(0.35)
	for t in [[0.55, h + 0.5, 1.0, 4], [1.6, h + 0.65, 0.75, 2]]:
		for i in t[3]:
			var w: float = t[2] * (0.5 - i * 0.075)
			var y: float = t[1] - i * t[2] * 0.33
			s.pinta(Svg.curva(PackedVector2Array([Vector2(t[0] - w * 1.25, y - 0.07), Vector2(t[0] - w * 0.8, y), Vector2(t[0], y), Vector2(t[0] + w * 0.8, y), Vector2(t[0] + w * 1.25, y - 0.07), Vector2(t[0] + w * 0.75, y - 0.12), Vector2(t[0] + w * 0.45, y - 0.2), Vector2(t[0] - w * 0.45, y - 0.2), Vector2(t[0] - w * 0.75, y - 0.12)]), true), o)
			s.pinta(Svg.ret(t[0] - w * 0.6, y - 0.03, w * 1.2, t[2] * 0.2), o.lerp(c[3], 0.15))
			for k in 4: s.pinta(Svg.ret(t[0] - w * 0.5 + k * w * 0.29, y + 0.02, w * 0.16, t[2] * 0.1), Color(c[3], 0.85))
	s.pinta(Svg.ret(0, h + 0.7, 2, 1.5), o)
	for i in 26:
		var p := Vector2(r.randf_range(1.2, 2.05), r.randf_range(-0.05, 0.6))
		_flor(s, p, 0.045, c[3].lightened(0.35), c[2], 5, r.randf() * TAU)


static func _casa(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h)
	_sol(s, 1.4, 0.7, 0.34, c[2], 2.0)
	for i in 5: s.borrao(Vector2(r.randf() * 2, r.randf_range(0.4, 1.2)), r.randf_range(0.4, 0.8), 0.07, Color(c[0], 0.5))
	var o: Color = c[0].darkened(0.45)
	s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.1, h + 0.55), Vector2(0.5, h + 0.25), Vector2(1.0, h), Vector2(1.5, h + 0.25), Vector2(2.1, h + 0.6), Vector2(2.1, 3.1), Vector2(-0.1, 3.1)]), true), o)
	s.pinta(Svg.reta(PackedVector2Array([Vector2(0.72, h + 0.15), Vector2(0.72, h - 0.4), Vector2(0.67, h - 0.4), Vector2(0.86, h - 0.68), Vector2(0.95, h - 0.55), Vector2(1.03, h - 0.85), Vector2(1.11, h - 0.55), Vector2(1.34, h - 0.4), Vector2(1.29, h - 0.4), Vector2(1.29, h + 0.15)])), o)
	for q in [Vector2(0.8, h - 0.3), Vector2(1.0, h - 0.66), Vector2(1.15, h - 0.28), Vector2(0.98, h - 0.1)]: s.pinta(Svg.ret(q.x, q.y, 0.06, 0.09), c[3])
	s.borrao(Vector2(1.02, h - 0.2), 0.5, 0.4, Color(c[3], 0.22))
	for a in [[-0.5, 0.4], [0.1, 0.55], [0.5, 0.35], [-0.15, 0.3]]: s.pinta(Svg.fita(Svg.quad(Vector2(0.36, h + 0.35), Vector2(0.36 + a[0] * 0.2, h - 0.2), Vector2(0.36 + a[0], h - 0.2 - a[1])), PackedFloat32Array([0.07, 0.03, 0.004])), o)


static func _espaco(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_ceu(s, c[0].darkened(0.4), c[0])
	for i in 5: s.borrao(Vector2(r.randf() * 2, r.randf() * 2.6), r.randf_range(0.5, 1.0), r.randf_range(0.3, 0.7), Color([c[1], c[3]][i % 2], 0.35), r.randf() * 180)
	_estrelas(s, r, 190, 3.0)
	var o := Vector2(r.randf_range(0.5, 1.5), 1.05)
	s.borrao(o, 0.85, 0.85, Color(c[2], 0.45))
	s.forma(Svg.oval(o, 0.55, 0.55), s.radial(o + Vector2(-0.25, -0.25), 0.95, [[0.0, c[2]], [0.45, c[1]], [1.0, c[0].darkened(0.5)]]))
	s.abre('transform="rotate(-18 %s)"' % Svg.pt(o))
	s.traco("M%sA%s %s 0 0 0 %s" % [Svg.pt(o + Vector2(-0.52, 0.03)), Svg.f(0.95), Svg.f(0.2), Svg.pt(o + Vector2(0.52, 0.03))], Color(c[3], 0.85), 0.035)
	s.fecha()


static func _fogo(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_ceu(s, c[0].darkened(0.3), c[1], 3.0)
	s.borrao(Vector2(1, 3.0), 1.7, 1.5, Color(c[3], 0.95))
	for i in 9: s.borrao(Vector2(r.randf() * 2, r.randf_range(0.3, 2.2)), r.randf_range(0.3, 0.7), r.randf_range(0.2, 0.5), Color(c[0], 0.4), r.randf() * 180)
	for i in 120:
		var y := 3.0 - pow(r.randf(), 1.4) * 3.0
		var t := r.randf_range(0.005, 0.02)
		s.pinta(Svg.oval(Vector2(r.randf() * 2, y), t, t * r.randf_range(1.0, 2.2)), Color(c[2] if i % 2 else c[3].lightened(0.3), r.randf_range(0.4, 1.0)))


static func _trincheira(s: Svg, c: Array, r: RandomNumberGenerator, h: float) -> void:
	_ceu(s, c[0], c[1], h, c[1].lerp(c[0], 0.5))
	for i in 11: s.borrao(Vector2(r.randf() * 2, r.randf_range(0.5, h + 0.2)), r.randf_range(0.25, 0.7), r.randf_range(0.2, 0.5), Color([c[2], c[0], c[3]][i % 3], 0.32))
	s.pinta(_serra(r, h + 0.3, 0.2, 9), c[0].darkened(0.2))
	for i in 5:
		var x := 0.15 + i * 0.44 + r.randf_range(-0.05, 0.05)
		s.pinta(Svg.fita(PackedVector2Array([Vector2(x, h + 0.75), Vector2(x + r.randf_range(-0.06, 0.06), h + 0.1)]), PackedFloat32Array([0.05, 0.035])), c[0].darkened(0.55))
	for k in 3:
		var p := PackedVector2Array()
		for i in 15: p.append(Vector2(-0.1 + i * 0.157, h + 0.2 + k * 0.14 + r.randf_range(-0.025, 0.025)))
		s.traco(Svg.curva(p), c[0].darkened(0.6), 0.012)
		for q in p: s.traco(Svg.reta(PackedVector2Array([q - Vector2(0.03, 0.03), q + Vector2(0.03, 0.03)]), false) + Svg.reta(PackedVector2Array([q - Vector2(-0.03, 0.03), q + Vector2(-0.03, 0.03)]), false), c[0].darkened(0.6), 0.009)
	s.pinta(_serra(r, h + 0.85, 0.12, 6), c[0].darkened(0.55))
