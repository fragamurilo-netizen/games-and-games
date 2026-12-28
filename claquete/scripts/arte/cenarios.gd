class_name Cenarios
extends RefCounted
## Cenários de cena, em quadro deitado: os interiores do filme. O quadro visível vai de x 0 a 2 e de y 0,9 a 2,025;
## o chão começa em PISO. c[0] escuro, c[1] meio, c[2] claro, c[3] destaque, como nos fundos de cartaz.

const PISO := 1.66
const FORA := {"rua": "rua", "horizonte": "montanhas", "patio": "campo", "praia": "praia", "telhado": "cidade", "ruinas": "templo", "campo": "campo", "castelo": "castelo", "nave": "nave", "palco": "palco", "teatro": "palco"}
## Externas pintadas ponto a ponto (Paisagem), no lugar do cenário desenhado.
const FILME := {"rua": ["filme_rua"], "montanhas": ["filme_montanhas", "filme_ceu", "filme_neve"], "campo": ["filme_campo", "filme_ceu"], "praia": ["filme_mar"], "mar": ["filme_mar"], "cidade": ["filme_cidade"], "castelo": ["filme_castelo"], "palco": ["filme_palco"], "deserto": ["filme_deserto"],
	"sertao": ["filme_sertao"], "neve": ["filme_neve"], "floresta": ["filme_floresta"], "espaco": ["filme_espaco"], "trincheira": ["filme_trincheira"], "fogo": ["filme_fogo"], "estrada": ["filme_ceu", "filme_deserto"]}
const HORIZONTE := {"telhado": 2.0, "horizonte": 1.78, "praia": 1.72, "campo": 1.74, "castelo": 1.84, "ruinas": 1.84, "patio": 1.74}


static func desenha(s: Svg, set_: String, c: Array, semente: int, noite: bool, d := {}) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	if FORA.has(set_):
		var nome: String = FORA[set_]
		if set_ == "horizonte" and d.get("fundo", "") != "": nome = d.fundo
		if set_ == "rua" and d.get("epoca", "atual") in ["antiguidade", "medieval", "colonial", "fabula"]: nome = "castelo" if d.epoca != "antiguidade" else "templo"
		if FILME.has(nome) and d.get("px", 0) > 0: nome = FILME[nome][semente % FILME[nome].size()]
		Fundos.desenha(s, nome, c, semente, HORIZONTE.get(set_, 1.8), d.get("px", 300))
		if set_ == "telhado": _mureta(s, c)
		elif set_ == "patio": _varal(s, c, r)
		elif set_ in ["palco", "teatro"]: _tablado(s, c)
		elif set_ == "praia":
			var a := PackedVector2Array([Vector2(-0.2, 2.2), Vector2(-0.2, 1.82), Vector2(0.4, 1.86), Vector2(1.0, 1.82), Vector2(1.6, 1.86), Vector2(2.2, 1.81), Vector2(2.2, 2.2)])
			s.traco(Svg.curva(a, true), Color(1, 1, 1, 0.75), 0.03)
			s.forma(Svg.curva(a, true), s.linear(Vector2(0, 1.8), Vector2(0, 2.03), [[0.0, c[2].lerp(c[3], 0.25)], [1.0, c[2].lerp(c[0], 0.35)]]))
		return
	match set_:
		"corredor", "hospital", "nave": _corredor(s, c, r, noite, set_)
		"sala": _sala(s, c, r, noite)
		"escritorio": _escritorio(s, c, r, noite)
		"quarto": _quarto(s, c, r, noite)
		"delegacia": _delegacia(s, c)
		"galpao": _galpao(s, c, r, noite)
		"salao", "restaurante": _salao(s, c, r, noite, set_)
		"cafe", "bar": _bar(s, c, r, noite, set_)
		"cozinha": _cozinha(s, c, r, noite)
		"laboratorio": _laboratorio(s, c, r)
		"mercado": _mercado(s, c, r)
		"porao": _porao(s, c, r)
		"tribunal", "parlamento": _tribunal(s, c, r, set_)
		"estacao", "aeroporto": _estacao(s, c, r, noite, set_)
		"camarim", "banheiro": _espelho(s, c, r, set_)
		"cofre": _cofre(s, c, r)
		"igreja": _igreja(s, c, r, noite)
		_: _sala(s, c, r, noite)


# ---------------------------------------------------------------- peças

static func _luz_de(c: Array, noite: bool) -> Color:
	return c[2].lerp(Color("bcd0ff"), 0.45) if noite else c[2].lightened(0.25)


## Parede e chão. piso: tabua, taco, azulejo, xadrez, cimento.
static func _caixa(s: Svg, c: Array, parede: Color, chao: Color, piso := "tabua", y := PISO) -> void:
	s.forma(Svg.ret(-0.2, 0.7, 2.4, y - 0.7), s.linear(Vector2(0, 0.85), Vector2(0, y), [[0.0, parede.darkened(0.45)], [0.6, parede], [1.0, parede.darkened(0.12)]]))
	s.forma(Svg.ret(-0.2, y, 2.4, 0.6), s.linear(Vector2(0, y), Vector2(0, 2.05), [[0.0, chao.darkened(0.35)], [0.3, chao], [1.0, chao.darkened(0.5)]]))
	var l := chao.darkened(0.55)
	match piso:
		"tabua": for i in 17: s.traco(Svg.reta(PackedVector2Array([Vector2(1.0 + (i - 8) * 0.11, y), Vector2(1.0 + (i - 8) * 0.34, 2.06)]), false), Color(l, 0.6), 0.005)
		"xadrez":
			var ys := [0.0, 0.035, 0.085, 0.16, 0.265, 0.41]
			for j in 5:
				for i in range(-12, 12):
					if (i + j) % 2 == 0: continue
					var a := func(q: int, z: int) -> Vector2: return Vector2(1.0 + q * (0.1 + ys[z] * 0.62), y + ys[z])
					s.pinta(Svg.reta(PackedVector2Array([a.call(i, j), a.call(i + 1, j), a.call(i + 1, j + 1), a.call(i, j + 1)])), Color(c[2], 0.34))
		"azulejo":
			for i in 17: s.traco(Svg.reta(PackedVector2Array([Vector2(1.0 + (i - 8) * 0.13, y), Vector2(1.0 + (i - 8) * 0.38, 2.06)]), false), Color(c[2], 0.2), 0.004)
			for k in [0.03, 0.08, 0.15, 0.26]: s.traco(Svg.reta(PackedVector2Array([Vector2(-0.2, y + k), Vector2(2.2, y + k)]), false), Color(c[2], 0.2), 0.004)
	s.pinta(Svg.ret(-0.2, y - 0.045, 2.4, 0.045), parede.darkened(0.5))


## Janela com luz que entra e deita no chão.
static func _janela(s: Svg, c: Array, x: float, y: float, w: float, h: float, noite: bool, tipo := "lisa", lado := 1.0) -> void:
	var lu := _luz_de(c, noite)
	var fora: Color = lu if not noite else c[1].lerp(Color("22345c"), 0.6)
	var forma := Svg.ret(x, y, w, h)
	if tipo in ["alta", "gotica"]:
		var a := PackedVector2Array([Vector2(x, y + h)])
		for i in 17:
			var t := i / 16.0
			var topo := sin(PI * t) if tipo == "alta" else (1.0 - pow(absf(t * 2.0 - 1.0), 1.5))
			a.append(Vector2(x + w * t, y + w * 0.5 * (1.0 - topo * (1.0 if tipo == "alta" else 1.5))))
		a.append(Vector2(x + w, y + h))
		forma = Svg.reta(a)
	s.borrao(Vector2(x + w * 0.5, y + h * 0.5), w * 1.3, h * 1.1, Color(lu, 0.34 if not noite else 0.2))
	s.forma(forma, s.linear(Vector2(0, y), Vector2(0, y + h), [[0.0, fora], [1.0, fora.lerp(c[3], 0.25) if not noite else fora.lightened(0.18)]]))
	if noite and tipo == "lisa":
		for i in 9: s.pinta(Svg.ret(x + w * (0.08 + (i * 37 % 80) / 100.0), y + h * (0.55 + (i * 23 % 35) / 100.0), 0.012, 0.016), Color(c[3], 0.8))
	var m: Color = c[0].lerp(c[1], 0.2)
	match tipo:
		"persiana":
			var n := int(h / 0.032)
			for i in n: s.pinta(Svg.ret(x, y + i * h / n, w, h / n * 0.55), m)
		"gotica":
			for i in 4: s.traco(Svg.reta(PackedVector2Array([Vector2(x + w * (i + 0.5) / 4.0, y), Vector2(x + w * (i + 0.5) / 4.0, y + h)]), false), m, 0.008)
			var cs := [c[3], c[1].lightened(0.2), c[2]]
			for j in 7:
				for i in 3: s.pinta(Svg.oval(Vector2(x + w * (i + 1) / 4.0, y + h * (0.24 + j * 0.11)), w * 0.09, w * 0.09), Color(cs[(i + j) % 3], 0.75))
		_:
			for i in range(1, 3): s.traco(Svg.reta(PackedVector2Array([Vector2(x + w * i / 3.0, y), Vector2(x + w * i / 3.0, y + h)]), false), m, 0.01)
			s.traco(Svg.reta(PackedVector2Array([Vector2(x, y + h * 0.45), Vector2(x + w, y + h * 0.45)]), false), m, 0.01)
	s.traco(forma, m, 0.022)
	# o retângulo de luz no piso
	var dx := 0.35 * lado
	var p := PackedVector2Array([Vector2(x + dx, PISO + 0.03), Vector2(x + w + dx, PISO + 0.03), Vector2(x + w * 1.5 + dx * 2.2, 2.05), Vector2(x - w * 0.1 + dx * 2.2, 2.05)])
	s.pinta(Svg.reta(p), Color(lu, 0.3 if not noite else 0.17))
	s.forma(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), p[2], p[3]])), s.linear(Vector2(x, y), Vector2(x + dx * 2.0, 2.05), [[0.0, Color(lu, 0.24 if not noite else 0.14)], [1.0, Color(lu, 0.0)]]))


static func _cortina(s: Svg, x: float, y: float, w: float, h: float, cor: Color) -> void:
	var n := maxi(3, int(w / 0.035))
	for i in n: s.forma(Svg.ret(x + w * i / n, y, w / n + 0.002, h), s.linear(Vector2(x + w * i / n, 0), Vector2(x + w * (i + 1) / n, 0), [[0.0, cor.darkened(0.45)], [0.5, cor.lightened(0.08)], [1.0, cor.darkened(0.4)]]))


## Lâmpada pendurada com o cone de luz embaixo.
static func _pende(s: Svg, c: Array, x: float, y: float, t := 0.09, forca := 0.5) -> void:
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, 0.85), Vector2(x, y)]), false), c[0], 0.006)
	s.forma(Svg.reta(PackedVector2Array([Vector2(x - t * 0.7, y + t * 0.55), Vector2(x + t * 0.7, y + t * 0.55), Vector2(x + t * 5.0, 2.05), Vector2(x - t * 5.0, 2.05)])), s.linear(Vector2(0, y), Vector2(0, 2.0), [[0.0, Color(c[2].lerp(c[3], 0.35), forca)], [0.5, Color(c[2].lerp(c[3], 0.4), forca * 0.35)], [1.0, Color(c[3], 0.02)]]))
	s.pinta(Svg.reta(PackedVector2Array([Vector2(x - t * 0.18, y), Vector2(x + t * 0.18, y), Vector2(x + t, y + t * 0.6), Vector2(x - t, y + t * 0.6)])), c[0].lerp(c[3], 0.25))
	s.borrao(Vector2(x, y + t * 0.62), t * 1.8, t * 1.0, Color(c[2].lerp(c[3], 0.3), 0.85))
	s.pinta(Svg.oval(Vector2(x, y + t * 0.6), t * 0.42, t * 0.16), Color.WHITE)


static func _mesa(s: Svg, x: float, y: float, w: float, h: float, cor: Color, fechada := false) -> void:
	s.borrao(Vector2(x + w * 0.5, y + h), w * 0.62, 0.035, Color(0, 0, 0, 0.5))
	if fechada: s.forma(Svg.ret(x + 0.012, y, w - 0.024, h), s.linear(Vector2(x, 0), Vector2(x + w, 0), [[0.0, cor.darkened(0.2)], [1.0, cor.darkened(0.55)]]))
	else: for k in [0.03, w - 0.055]: s.pinta(Svg.ret(x + k, y, 0.025, h), cor.darkened(0.5))
	s.pinta(Svg.ret(x, y - 0.022, w, 0.032, 0.006), cor.lightened(0.12))


static func _cadeira(s: Svg, x: float, y: float, t: float, cor: Color) -> void:
	s.pinta(Svg.ret(x - t * 0.24, y - t, t * 0.48, t * 0.42, t * 0.05), cor)
	s.pinta(Svg.ret(x - t * 0.27, y - t * 0.5, t * 0.54, t * 0.09, t * 0.03), cor.lightened(0.1))
	for k in [-0.22, 0.17]: s.pinta(Svg.ret(x + t * k, y - t * 0.6, t * 0.05, t * 0.6), cor.darkened(0.25))


## Estante cheia: livros, garrafas, caixas ou frascos.
static func _estante(s: Svg, c: Array, r: RandomNumberGenerator, x: float, y: float, w: float, h: float, tipo := "livros", n := 4) -> void:
	var mad: Color = c[0].lerp(c[1], 0.35)
	s.pinta(Svg.ret(x, y, w, h), mad.darkened(0.45))
	var ah := h / n
	var cs := [c[1], c[3].darkened(0.25), c[2].darkened(0.3), c[1].darkened(0.3), c[0].lightened(0.2)]
	for j in n:
		var px := x + 0.012
		var base := y + ah * (j + 1) - 0.01
		while px < x + w - 0.03:
			var cor: Color = cs[r.randi() % 5]
			match tipo:
				"livros":
					var e := r.randf_range(0.012, 0.026)
					var a := ah * r.randf_range(0.6, 0.86)
					s.pinta(Svg.ret(px, base - a, e, a), cor)
					px += e + 0.002
				"garrafas":
					var a := ah * r.randf_range(0.55, 0.8)
					s.pinta(Svg.ret(px, base - a * 0.62, 0.024, a * 0.62, 0.005), Color(cor.lightened(0.1), 0.95))
					s.pinta(Svg.ret(px + 0.008, base - a, 0.008, a * 0.42), cor.lightened(0.15))
					s.pinta(Svg.ret(px + 0.004, base - a * 0.55, 0.004, a * 0.42), Color(1, 1, 1, 0.5))
					px += 0.034
				"frascos":
					var a := ah * r.randf_range(0.35, 0.6)
					s.pinta(Svg.ret(px, base - a, 0.04, a, 0.008), Color(c[2], 0.35))
					s.pinta(Svg.ret(px, base - a * 0.6, 0.04, a * 0.6, 0.008), Color(cor.lightened(0.25), 0.85))
					px += 0.056
				_:
					var e := r.randf_range(0.06, 0.12)
					var a := ah * r.randf_range(0.45, 0.8)
					s.pinta(Svg.ret(px, base - a, e, a), cor.darkened(0.1))
					s.traco(Svg.reta(PackedVector2Array([Vector2(px + e * 0.5, base - a), Vector2(px + e * 0.5, base)]), false), cor.darkened(0.4), 0.005)
					px += e + 0.01
		s.pinta(Svg.ret(x, base, w, 0.012), mad.lightened(0.06))
	s.traco(Svg.ret(x, y, w, h), mad, 0.016)


static func _coluna(s: Svg, x: float, w: float, cor: Color, y0 := 0.8, y1 := PISO + 0.03) -> void:
	s.forma(Svg.ret(x, y0, w, y1 - y0), s.linear(Vector2(x, 0), Vector2(x + w, 0), [[0.0, cor.darkened(0.5)], [0.35, cor.lightened(0.15)], [1.0, cor.darkened(0.55)]]))
	for k in 3: s.traco(Svg.reta(PackedVector2Array([Vector2(x + w * (k + 1) / 4.0, y0), Vector2(x + w * (k + 1) / 4.0, y1)]), false), Color(0, 0, 0, 0.18), 0.005)
	s.pinta(Svg.ret(x - w * 0.18, y1 - 0.05, w * 1.36, 0.05), cor.darkened(0.1))


static func _porta(s: Svg, x: float, w: float, h: float, cor: Color) -> void:
	s.pinta(Svg.ret(x - 0.015, PISO - h - 0.015, w + 0.03, h + 0.015), cor.darkened(0.5))
	s.pinta(Svg.ret(x, PISO - h, w, h), cor)
	for q in [[0.12, 0.06], [0.12, 0.54]]: s.traco(Svg.ret(x + w * 0.16, PISO - h + h * q[1], w * 0.68, h * 0.38), cor.darkened(0.35), 0.008)
	s.pinta(Svg.oval(Vector2(x + w * 0.88, PISO - h * 0.48), 0.01, 0.01), Color("d9b45a"))


static func _quadro(s: Svg, c: Array, r: RandomNumberGenerator, x: float, y: float, w: float, h: float) -> void:
	s.pinta(Svg.ret(x + 0.008, y + 0.012, w, h), Color(0, 0, 0, 0.35))
	s.pinta(Svg.ret(x, y, w, h), c[3].darkened(0.45))
	s.forma(Svg.ret(x + 0.014, y + 0.014, w - 0.028, h - 0.028), s.linear(Vector2(0, y), Vector2(0, y + h), [[0.0, c[2].darkened(0.15)], [1.0, c[1]]]))
	s.pinta(Svg.oval(Vector2(x + w * r.randf_range(0.3, 0.7), y + h * 0.42), w * 0.12, w * 0.12), Color(c[3], 0.7))
	s.pinta(Svg.ret(x + 0.014, y + h * 0.62, w - 0.028, h * 0.38 - 0.014), c[0].lerp(c[1], 0.4))


static func _abajur(s: Svg, c: Array, x: float, y: float, t: float) -> void:
	s.borrao(Vector2(x, y - t), t * 3.6, t * 3.2, Color(c[2].lerp(c[3], 0.45), 0.5))
	s.pinta(Svg.ret(x - 0.006, y - t * 0.8, 0.012, t * 0.8), c[0])
	s.pinta(Svg.reta(PackedVector2Array([Vector2(x - t * 0.3, y - t * 1.5), Vector2(x + t * 0.3, y - t * 1.5), Vector2(x + t * 0.52, y - t * 0.75), Vector2(x - t * 0.52, y - t * 0.75)])), c[2].lerp(c[3], 0.35))


static func _planta(s: Svg, r: RandomNumberGenerator, x: float, y: float, t: float, cor: Color) -> void:
	for i in 9:
		var a := lerpf(-1.25, 1.25, i / 8.0) + r.randfn(0, 0.08)
		var p := Vector2(x, y - t * 0.3)
		var f := p + Vector2(sin(a), -cos(a) * 1.1) * t * r.randf_range(0.65, 1.0)
		s.pinta(Svg.fita(PackedVector2Array([p, p.lerp(f, 0.5) + Vector2(0, -t * 0.12), f]), PackedFloat32Array([t * 0.03, t * 0.13, 0.002])), cor.lerp(Color.BLACK, r.randf() * 0.35))
	s.pinta(Svg.reta(PackedVector2Array([Vector2(x - t * 0.2, y - t * 0.32), Vector2(x + t * 0.2, y - t * 0.32), Vector2(x + t * 0.14, y), Vector2(x - t * 0.14, y)])), Color("8a5a3c"))


static func _lustre(s: Svg, c: Array, x: float, y: float, t: float) -> void:
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, 0.8), Vector2(x, y)]), false), c[3].darkened(0.4), 0.008)
	s.borrao(Vector2(x, y + t * 0.1), t * 2.6, t * 1.7, Color(c[2].lerp(c[3], 0.4), 0.55))
	for k in [[1.0, 0.0], [0.62, -0.26]]:
		s.traco(Svg.curva(PackedVector2Array([Vector2(x - t * k[0], y + t * k[1]), Vector2(x, y + t * (k[1] + 0.3 * k[0])), Vector2(x + t * k[0], y + t * k[1])])), c[3].darkened(0.15), 0.012)
		for i in 7:
			var px := lerpf(-k[0], k[0], i / 6.0)
			var py: float = k[1] + 0.3 * k[0] * (1.0 - pow(px / k[0], 2.0)) * 0.75
			s.pinta(Svg.ret(x + t * px - 0.005, y + t * py - 0.045, 0.01, 0.045), c[2])
			s.borrao(Vector2(x + t * px, y + t * py - 0.055), 0.026, 0.034, Color(1.0, 0.93, 0.72, 0.95))


# ---------------------------------------------------------------- lugares

static func _mureta(s: Svg, c: Array) -> void:
	s.forma(Svg.ret(-0.2, 1.8, 2.4, 0.4), s.linear(Vector2(0, 1.8), Vector2(0, 2.05), [[0.0, c[0].lerp(c[1], 0.35)], [0.12, c[0].darkened(0.1)], [1.0, c[0].darkened(0.5)]]))
	s.pinta(Svg.ret(-0.2, 1.78, 2.4, 0.03), c[0].lerp(c[1], 0.6))
	s.pinta(Svg.ret(1.62, 1.5, 0.2, 0.3), c[0].darkened(0.25))
	s.pinta(Svg.reta(PackedVector2Array([Vector2(1.6, 1.5), Vector2(1.72, 1.4), Vector2(1.84, 1.5)])), c[0].darkened(0.1))
	for k in [0.18, 0.3]: s.traco(Svg.reta(PackedVector2Array([Vector2(k, 1.8), Vector2(k, 1.42 + k * 0.3)]), false), c[0].darkened(0.3), 0.01)


## Boca de cena: tábuas, ribalta acesa e dois canhões de luz.
static func _tablado(s: Svg, c: Array) -> void:
	s.forma(Svg.ret(-0.2, 1.74, 2.4, 0.4), s.linear(Vector2(0, 1.74), Vector2(0, 2.03), [[0.0, c[3].lerp(c[0], 0.6)], [0.5, c[3].lerp(c[0], 0.4)], [1.0, c[0].darkened(0.3)]]))
	for i in 19: s.traco(Svg.reta(PackedVector2Array([Vector2(1.0 + (i - 9) * 0.11, 1.74), Vector2(1.0 + (i - 9) * 0.26, 2.04)]), false), Color(c[0].darkened(0.4), 0.55), 0.005)
	for x in [0.35, 1.65]: s.forma(Svg.reta(PackedVector2Array([Vector2(x - 0.03, 0.85), Vector2(x + 0.03, 0.85), Vector2(1.28 + (x - 1.0) * -0.1, 1.86), Vector2(0.72 + (x - 1.0) * -0.1, 1.86)])), s.linear(Vector2(x, 0.85), Vector2(1.0, 1.9), [[0.0, Color(c[2], 0.55)], [1.0, Color(c[2], 0.08)]]))
	s.pinta(Svg.oval(Vector2(1.0, 1.86), 0.36, 0.05), Color(c[2], 0.6))
	for i in 15:
		var x := 0.1 + i * 0.129
		s.borrao(Vector2(x, 1.985), 0.06, 0.05, Color(c[2].lerp(c[3], 0.4), 0.7))
		s.pinta(Svg.oval(Vector2(x, 1.99), 0.018, 0.012), Color("fff6d8"))


static func _varal(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	s.traco(Svg.curva(PackedVector2Array([Vector2(-0.1, 1.2), Vector2(1.0, 1.29), Vector2(2.1, 1.18)])), c[0], 0.006)
	for i in 8:
		var x := 0.1 + i * 0.24
		var y := 1.2 + 0.085 * (1.0 - pow((x - 1.0), 2.0))
		s.pinta(Svg.ret(x, y, 0.13, r.randf_range(0.12, 0.22), 0.01), [c[2], c[3], c[1].lightened(0.3)][i % 3])


static func _corredor(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool, set_: String) -> void:
	var par: Color = c[1].darkened(0.25) if set_ != "hospital" else c[1].lerp(Color("cfe3df"), 0.5)
	var o := Vector2(1.0, 1.42)
	var fim := Rect2(0.86, 1.24, 0.28, 0.34)
	s.pinta(Svg.ret(-0.2, 0.7, 2.4, 1.5), par.darkened(0.4))
	var q := func(x: float, y: float, p: float) -> Vector2: return o + (Vector2(x, y) - o) * p
	s.forma(Svg.reta(PackedVector2Array([Vector2(-0.4, 0.5), fim.position, Vector2(fim.position.x, fim.end.y), Vector2(-0.4, 2.4)])), s.linear(Vector2(-0.1, 0), Vector2(0.86, 0), [[0.0, par.darkened(0.5)], [1.0, par.lightened(0.1)]]))
	s.forma(Svg.reta(PackedVector2Array([Vector2(2.4, 0.5), Vector2(fim.end.x, fim.position.y), fim.end, Vector2(2.4, 2.4)])), s.linear(Vector2(2.1, 0), Vector2(1.14, 0), [[0.0, par.darkened(0.6)], [1.0, par]]))
	s.forma(Svg.reta(PackedVector2Array([Vector2(fim.position.x, fim.end.y), fim.end, Vector2(2.6, 2.5), Vector2(-0.6, 2.5)])), s.linear(Vector2(0, 1.58), Vector2(0, 2.05), [[0.0, c[2].darkened(0.25)], [0.4, par.darkened(0.45)], [1.0, c[0].darkened(0.3)]]))
	# portas em fuga
	for lado in [-1.0, 1.0]:
		for i in 3:
			var a: float = [0.24, 0.42, 0.8][i]
			var b: float = [0.33, 0.6, 1.2][i]
			var x: float = o.x + lado * 1.0
			var pts := PackedVector2Array([q.call(x, 0.78, a), q.call(x, 0.78, b), q.call(x, 2.62, b), q.call(x, 2.62, a)])
			s.pinta(Svg.reta(pts), c[0].lerp(c[3], 0.16) if set_ != "hospital" else Color("8fb3b8").darkened(0.2))
			s.traco(Svg.reta(pts), c[0].darkened(0.3), 0.01)
	# luminárias do teto
	for p in [0.3, 0.52, 0.95]: s.pinta(Svg.reta(PackedVector2Array([q.call(0.78, 0.62, p), q.call(1.22, 0.62, p), q.call(1.26, 0.62, p * 1.22), q.call(0.74, 0.62, p * 1.22)])), Color(c[2].lightened(0.3), 0.95 if set_ == "hospital" or r.randf() < 0.6 else 0.2))
	s.forma(Svg.ret(fim.position.x, fim.position.y, fim.size.x, fim.size.y), s.linear(Vector2(0, 1.24), Vector2(0, 1.58), [[0.0, _luz_de(c, noite)], [1.0, c[2].lerp(c[3], 0.4)]]))
	s.borrao(o, 0.6, 0.55, Color(_luz_de(c, noite), 0.55))
	if set_ == "hospital":
		s.pinta(Svg.ret(1.42, 1.62, 0.42, 0.05, 0.015), Color("eef4f3"))
		s.pinta(Svg.ret(1.42, 1.56, 0.1, 0.07, 0.02), Color("ffffff"))
		for k in [1.46, 1.78]:
			s.pinta(Svg.ret(k, 1.67, 0.012, 0.16), Color("9fb0b3"))
			s.pinta(Svg.oval(Vector2(k + 0.006, 1.84), 0.018, 0.018), c[0])


static func _sala(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[1].darkened(0.12), c[3].lerp(c[0], 0.62))
	for i in 24: s.pinta(Svg.ret(-0.05 + i * 0.09, 0.8, 0.035, PISO - 0.84), Color(c[2], 0.05))
	_janela(s, c, 0.28, 1.02, 0.42, 0.46, noite)
	_cortina(s, 0.16, 0.96, 0.14, 0.68, c[3].darkened(0.2))
	_cortina(s, 0.68, 0.96, 0.14, 0.68, c[3].darkened(0.2))
	_quadro(s, c, r, 0.98, 1.06, 0.26, 0.2)
	_quadro(s, c, r, 1.29, 1.1, 0.13, 0.16)
	_estante(s, c, r, 1.58, 0.98, 0.36, 0.7)
	var sf: Color = c[1].lerp(c[3], 0.35).darkened(0.25)
	s.borrao(Vector2(1.18, 1.78), 0.42, 0.04, Color(0, 0, 0, 0.5))
	s.pinta(Svg.ret(0.86, 1.46, 0.64, 0.22, 0.05), sf)
	s.pinta(Svg.ret(0.84, 1.6, 0.68, 0.15, 0.03), sf.lightened(0.09))
	for x in [0.8, 1.46]: s.pinta(Svg.ret(x, 1.53, 0.1, 0.23, 0.04), sf.darkened(0.14))
	_abajur(s, c, 0.9, 1.56, 0.12) if r.randf() < 0.0 else _abajur(s, c, 1.54, 1.52, 0.14)
	_planta(s, r, 0.1, 1.76, 0.26, Color("3f6b46"))


static func _escritorio(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[1].darkened(0.3), c[0].lerp(c[1], 0.45), "taco")
	_janela(s, c, 0.62, 0.98, 0.76, 0.48, noite, "persiana", 0.6)
	_estante(s, c, r, 0.06, 0.94, 0.42, 0.76)
	_estante(s, c, r, 1.66, 1.2, 0.3, 0.48, "caixas", 3)
	_quadro(s, c, r, 1.68, 0.98, 0.2, 0.16)
	_mesa(s, 0.7, 1.62, 0.66, 0.2, c[3].lerp(c[0], 0.6), true)
	_abajur(s, c, 0.8, 1.6, 0.1)
	for i in 4: s.pinta(Svg.ret(1.08, 1.588 - i * 0.012, 0.12 + (i % 2) * 0.01, 0.011), c[2].darkened(0.1 * (i % 3)))
	s.pinta(Svg.ret(0.95, 1.56, 0.07, 0.04, 0.006), c[0].darkened(0.3))


static func _quarto(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[1].darkened(0.28), c[3].lerp(c[0], 0.7))
	_janela(s, c, 1.3, 1.0, 0.38, 0.46, noite, "lisa", -1.0)
	_cortina(s, 1.2, 0.95, 0.12, 0.7, c[2].darkened(0.3))
	_cortina(s, 1.66, 0.95, 0.12, 0.7, c[2].darkened(0.3))
	_quadro(s, c, r, 0.46, 1.0, 0.24, 0.18)
	s.pinta(Svg.ret(0.24, 1.3, 0.68, 0.4, 0.05), c[3].lerp(c[0], 0.55))
	s.pinta(Svg.ret(0.24, 1.56, 0.68, 0.26, 0.03), c[2].darkened(0.12))
	for x in [0.29, 0.6]: s.pinta(Svg.ret(x, 1.48, 0.26, 0.11, 0.045), c[2].lightened(0.2))
	s.forma(Svg.ret(0.22, 1.64, 0.72, 0.22, 0.03), s.linear(Vector2(0, 1.64), Vector2(0, 1.86), [[0.0, c[3].lerp(c[1], 0.4)], [1.0, c[3].lerp(c[0], 0.55)]]))
	_mesa(s, 0.98, 1.6, 0.16, 0.18, c[3].lerp(c[0], 0.6), true)
	_abajur(s, c, 1.06, 1.58, 0.11)
	_porta(s, 1.82, 0.24, 0.62, c[0].lerp(c[1], 0.3))


static func _delegacia(s: Svg, c: Array) -> void:
	_caixa(s, c, c[1].darkened(0.42), c[0].lerp(c[1], 0.3), "azulejo")
	for i in 26: for j in 4: if (i + j) % 2 == 0: s.pinta(Svg.ret(-0.1 + i * 0.09, 1.3 + j * 0.09, 0.088, 0.088), Color(1, 1, 1, 0.025))
	s.pinta(Svg.ret(0.42, 1.0, 1.16, 0.36), c[0].darkened(0.4))
	s.forma(Svg.ret(0.45, 1.03, 1.1, 0.3), s.linear(Vector2(0.45, 1.03), Vector2(1.55, 1.33), [[0.0, c[0].darkened(0.1)], [0.45, c[1].darkened(0.2)], [0.5, c[1]], [0.55, c[1].darkened(0.2)], [1.0, c[0].darkened(0.2)]]))
	_porta(s, 1.72, 0.26, 0.62, c[1].darkened(0.55))
	_pende(s, c, 1.0, 1.08, 0.1, 0.62)
	_mesa(s, 0.66, 1.66, 0.68, 0.24, Color("8d949a").lerp(c[1], 0.4))
	_cadeira(s, 0.5, 1.94, 0.4, c[0].darkened(0.1))
	_cadeira(s, 1.5, 1.94, 0.4, c[0].darkened(0.1))


static func _galpao(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[1].darkened(0.4), c[0].lerp(c[1], 0.32), "cimento")
	for i in 3: _janela(s, c, 0.16 + i * 0.62, 0.94, 0.44, 0.22, noite, "lisa", 0.4)
	for i in 5:
		var x := -0.05 + i * 0.5
		s.traco(Svg.reta(PackedVector2Array([Vector2(x, 0.92), Vector2(x + 0.25, 0.8), Vector2(x + 0.5, 0.92), Vector2(x, 0.92)]), false), c[0].darkened(0.2), 0.016)
		s.pinta(Svg.ret(x - 0.02, 0.9, 0.04, PISO - 0.88), c[0].darkened(0.15))
	for q in [[0.04, 1.42, 0.3], [0.34, 1.52, 0.2], [0.1, 1.22, 0.2], [1.5, 1.4, 0.28], [1.76, 1.48, 0.22], [1.58, 1.2, 0.2]]:
		var cor: Color = c[3].lerp(c[0], r.randf_range(0.45, 0.65))
		s.pinta(Svg.ret(q[0], q[1], q[2], 1.72 - q[1] if q[1] > 1.3 else 0.2), cor)
		s.traco(Svg.ret(q[0], q[1], q[2], 1.72 - q[1] if q[1] > 1.3 else 0.2) + "M%s L%s" % [Svg.pt(Vector2(q[0], q[1])), Svg.pt(Vector2(q[0] + q[2], minf(1.72, q[1] + (1.72 - q[1] if q[1] > 1.3 else 0.2))))], cor.darkened(0.4), 0.012)
	_pende(s, c, 1.0, 1.16, 0.09, 0.5)


static func _salao(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool, set_: String) -> void:
	_caixa(s, c, c[1].lerp(c[3], 0.25).darkened(0.18), c[0].lerp(c[3], 0.35), "xadrez")
	for i in 3: _janela(s, c, 0.25 + i * 0.6, 0.98, 0.3, 0.6, noite, "alta", 0.2)
	for i in 4:
		_coluna(s, 0.08 + i * 0.6 - 0.03, 0.1, c[2].darkened(0.18))
		if i < 3:
			_cortina(s, 0.21 + i * 0.6, 0.94, 0.07, 0.7, c[3].darkened(0.3))
			_cortina(s, 0.52 + i * 0.6, 0.94, 0.07, 0.7, c[3].darkened(0.3))
	if set_ == "salao":
		_lustre(s, c, 1.0, 1.06, 0.24)
		_lustre(s, c, 0.3, 1.0, 0.13)
		_lustre(s, c, 1.7, 1.0, 0.13)
	else:
		for q in [[0.1, 1.66, 0.3], [1.55, 1.66, 0.3], [0.72, 1.72, 0.56]]:
			s.pinta(Svg.reta(PackedVector2Array([Vector2(q[0], q[1]), Vector2(q[0] + q[2], q[1]), Vector2(q[0] + q[2] + 0.02, q[1] + 0.22), Vector2(q[0] - 0.02, q[1] + 0.22)])), c[2].lightened(0.1))
			for i in 7: s.traco(Svg.reta(PackedVector2Array([Vector2(q[0] + q[2] * i / 6.0, q[1] + 0.03), Vector2(q[0] + q[2] * i / 6.0, q[1] + 0.22)]), false), Color(0, 0, 0, 0.1), 0.008)
			var x: float = q[0] + q[2] * 0.5
			s.pinta(Svg.ret(x - 0.006, q[1] - 0.09, 0.012, 0.09), Color.WHITE)
			s.borrao(Vector2(x, q[1] - 0.11), 0.09, 0.1, Color(1.0, 0.82, 0.45, 0.75))
			s.pinta(Svg.oval(Vector2(x, q[1] - 0.105), 0.006, 0.014), Color("fff4c8"))


static func _bar(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool, set_: String) -> void:
	_caixa(s, c, c[1].darkened(0.32), c[3].lerp(c[0], 0.68), "tabua" if set_ == "bar" else "xadrez")
	if set_ == "bar":
		_estante(s, c, r, 0.4, 0.98, 1.2, 0.46, "garrafas", 3)
		s.borrao(Vector2(1.0, 1.2), 0.9, 0.35, Color(c[3], 0.3))
		var neon := Letras.caminho("BAR", "Pacifico", 0.15, Vector2(1.78, 1.2), 0.5)
		for k in [[0.05, 0.12], [0.026, 0.25]]: s.traco(neon, Color(c[3].lightened(0.2), k[1]), k[0])
		s.traco(neon, c[3].lightened(0.55), 0.008)
		for i in 3: _pende(s, c, 0.5 + i * 0.5, 1.06, 0.06, 0.28)
		_mesa(s, 0.14, 1.56, 1.6, 0.3, c[3].lerp(c[0], 0.5), true)
		for i in 7: s.traco(Svg.ret(0.2 + i * 0.22, 1.62, 0.18, 0.18), c[0].darkened(0.1), 0.008)
		for i in 4: s.pinta(Svg.ret(0.3 + i * 0.4, 1.78, 0.14, 0.03, 0.012), c[3].darkened(0.3)); s.pinta(Svg.ret(0.36 + i * 0.4, 1.8, 0.02, 0.22), c[0])
	else:
		_janela(s, c, 0.36, 0.98, 1.0, 0.5, noite)
		s.pinta(Letras.caminho("CAFÉ", "Limelight", 0.2, Vector2(0.86, 1.22), 0.5), Color(c[0], 0.65), 'transform="translate(%s 0) scale(-1 1)"' % Svg.g(172.0))
		_estante(s, c, r, 1.5, 1.0, 0.4, 0.4, "frascos", 3)
		_mesa(s, 1.46, 1.48, 0.5, 0.3, c[3].lerp(c[0], 0.5), true)
		for i in 3: _pende(s, c, 0.4 + i * 0.44, 1.04, 0.06, 0.24)
		for x in [0.2, 0.86]:
			_cadeira(s, x - 0.04, 1.9, 0.3, c[0].lerp(c[3], 0.3))
			_cadeira(s, x + 0.36, 1.9, 0.3, c[0].lerp(c[3], 0.3))
			s.pinta(Svg.ret(x + 0.15, 1.7, 0.02, 0.2), c[0])
			s.pinta(Svg.oval(Vector2(x + 0.16, 1.7), 0.15, 0.026), c[2].darkened(0.1))
			s.pinta(Svg.ret(x + 0.12, 1.665, 0.035, 0.03, 0.008), Color.WHITE)


static func _cozinha(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[2].darkened(0.38), c[1].darkened(0.3), "xadrez")
	for i in 24: for j in 3: s.traco(Svg.ret(-0.05 + i * 0.09, 1.24 + j * 0.07, 0.09, 0.07), Color(1, 1, 1, 0.12), 0.004)
	for x in [0.06, 0.28, 1.42, 1.64]:
		s.pinta(Svg.ret(x, 0.94, 0.21, 0.28, 0.01), c[1].lerp(c[3], 0.2))
		s.traco(Svg.ret(x + 0.025, 0.965, 0.16, 0.23), c[1].darkened(0.3), 0.007)
	_janela(s, c, 0.72, 0.98, 0.52, 0.34, noite, "lisa", 0.2)
	_mesa(s, 0.04, 1.44, 1.92, 0.28, c[1].lerp(c[3], 0.15), true)
	for i in 8: s.traco(Svg.ret(0.09 + i * 0.235, 1.48, 0.2, 0.2), c[1].darkened(0.4), 0.007)
	s.pinta(Svg.ret(1.5, 1.4, 0.3, 0.04), c[0])
	s.pinta(Svg.ret(1.56, 1.31, 0.12, 0.09, 0.015), c[3])
	for i in 4: s.borrao(Vector2(1.62 + sin(i * 1.7) * 0.02, 1.26 - i * 0.06), 0.05 + i * 0.012, 0.05, Color(1, 1, 1, 0.2))
	_pende(s, c, 1.0, 1.1, 0.11, 0.45)
	_mesa(s, 0.56, 1.76, 0.88, 0.22, c[3].lerp(c[0], 0.45))
	for i in 3: s.pinta(Svg.oval(Vector2(0.72 + i * 0.28, 1.738), 0.07, 0.012), Color.WHITE)


static func _laboratorio(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_caixa(s, c, c[1].lerp(Color("9fc4c9"), 0.3).darkened(0.25), c[1].darkened(0.5), "azulejo")
	for i in 3:
		s.pinta(Svg.ret(0.2 + i * 0.62, 0.93, 0.36, 0.025), Color(1, 1, 1, 0.95))
		s.borrao(Vector2(0.38 + i * 0.62, 0.97), 0.34, 0.14, Color(c[2].lightened(0.3), 0.6))
	_estante(s, c, r, 0.08, 1.06, 0.5, 0.5, "frascos", 3)
	for i in 3:
		var x := 0.74 + i * 0.4
		s.pinta(Svg.ret(x, 1.1, 0.34, 0.24, 0.012), c[0].darkened(0.4))
		s.forma(Svg.ret(x + 0.015, 1.115, 0.31, 0.21), s.linear(Vector2(0, 1.1), Vector2(0, 1.34), [[0.0, c[3].lerp(c[1], 0.6).darkened(0.3)], [1.0, c[1].darkened(0.4)]]))
		var p := PackedVector2Array()
		for k in 12: p.append(Vector2(x + 0.03 + k * 0.025, 1.22 + r.randfn(0, 0.03) * (1.0 if i != 1 else 1.8)))
		s.traco(Svg.reta(p, false), c[3].lightened(0.35), 0.007)
	_mesa(s, 0.1, 1.62, 1.8, 0.24, Color("c9d3d6").lerp(c[1], 0.35), true)
	for q in [[0.4, 0.06, c[3]], [0.56, 0.08, c[1].lightened(0.3)], [1.42, 0.07, c[3].lightened(0.2)]]:
		s.pinta(Svg.reta(PackedVector2Array([Vector2(q[0] - q[1] * 0.2, 1.46), Vector2(q[0] + q[1] * 0.2, 1.46), Vector2(q[0] + q[1], 1.6), Vector2(q[0] - q[1], 1.6)])), Color(1, 1, 1, 0.3))
		s.pinta(Svg.reta(PackedVector2Array([Vector2(q[0] - q[1] * 0.55, 1.54), Vector2(q[0] + q[1] * 0.55, 1.54), Vector2(q[0] + q[1], 1.6), Vector2(q[0] - q[1], 1.6)])), Color(q[2], 0.9))
		s.borrao(Vector2(q[0], 1.56), 0.12, 0.1, Color(q[2], 0.4))
	s.pinta(Svg.ret(1.02, 1.5, 0.05, 0.1), c[0]); s.traco(Svg.reta(PackedVector2Array([Vector2(1.045, 1.5), Vector2(1.1, 1.42)]), false), c[0], 0.03)


static func _mercado(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	Fundos.desenha(s, "campo", c, 5, 1.62)
	for i in 5:
		var x := -0.1 + i * 0.45
		var a := 0.55 + (i % 2) * 0.1
		s.forma(Svg.ret(x, 1.6 - a, 0.43, a), s.linear(Vector2(0, 1.6 - a), Vector2(0, 1.6), [[0.0, c[2].darkened(0.1 + 0.08 * (i % 3))], [1.0, c[3].lerp(c[2], 0.4).darkened(0.2)]]))
		for j in 2: s.pinta(Svg.ret(x + 0.08 + j * 0.17, 1.65 - a + 0.05, 0.08, 0.12, 0.03), c[0].lerp(c[1], 0.3))
	s.pinta(Svg.ret(-0.2, 1.6, 2.4, 0.5), c[3].lerp(c[2], 0.5).darkened(0.35))
	for i in 4:
		var x := -0.04 + i * 0.54
		var cor: Color = [c[3], c[1], c[3].lerp(c[1], 0.5), c[1].lightened(0.15)][i]
		for k in [x + 0.02, x + 0.42]: s.pinta(Svg.ret(k, 1.3, 0.014, 0.5), c[0])
		for j in 6: s.pinta(Svg.reta(PackedVector2Array([Vector2(x + 0.03 + j * 0.065, 1.24), Vector2(x + 0.095 + j * 0.065, 1.24), Vector2(x + 0.076 * (j + 1), 1.38), Vector2(x + 0.076 * j, 1.38)])), cor if j % 2 == 0 else c[2])
		s.pinta(Svg.ret(x, 1.64, 0.46, 0.14), c[3].lerp(c[0], 0.6))
		for j in 11: s.pinta(Svg.oval(Vector2(x + 0.03 + j * 0.04, 1.63 + (j % 2) * 0.012), 0.024, 0.024), [Color("d9512c"), Color("e8a33d"), Color("6f8f3a"), Color("8c2f39")][(i + j / 3) % 4])


static func _porao(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_caixa(s, c, c[1].darkened(0.62), c[0].darkened(0.1), "cimento")
	for j in 9: for i in 14: if r.randf() < 0.6: s.traco(Svg.ret(-0.06 + i * 0.16 + (0.08 if j % 2 else 0.0), 0.92 + j * 0.08, 0.155, 0.075, 0.008), Color(c[2], 0.07), 0.006)
	for y in [0.96, 1.03]: s.traco(Svg.reta(PackedVector2Array([Vector2(-0.1, y), Vector2(1.4, y), Vector2(1.4, 1.5 + y * 0.1)]), false), c[1].darkened(0.35), 0.024)
	for i in 8: s.pinta(Svg.ret(1.52 + i * 0.07, 1.62 - i * 0.09, 0.6, 0.095), c[0].lerp(c[1], 0.15 + 0.05 * (i % 2)))
	s.borrao(Vector2(2.0, 0.92), 0.5, 0.4, Color(c[2], 0.5))
	_estante(s, c, r, 0.08, 1.2, 0.44, 0.48, "caixas", 2)
	s.traco(Svg.reta(PackedVector2Array([Vector2(0.95, 0.85), Vector2(0.95, 1.14)]), false), c[0], 0.005)
	s.borrao(Vector2(0.95, 1.18), 0.62, 0.55, Color(c[2].lerp(c[3], 0.4), 0.42))
	s.borrao(Vector2(0.95, 1.17), 0.07, 0.08, Color(1.0, 0.95, 0.8, 1.0))


static func _tribunal(s: Svg, c: Array, r: RandomNumberGenerator, set_: String) -> void:
	var mad: Color = c[3].lerp(c[0], 0.55)
	_caixa(s, c, mad.lightened(0.05), mad.darkened(0.3))
	for i in 9: s.traco(Svg.ret(-0.02 + i * 0.235, 0.98, 0.2, 0.5), mad.darkened(0.35), 0.012)
	if set_ == "tribunal":
		for x in [0.24, 1.66]: _coluna(s, x, 0.1, c[2].darkened(0.25))
		s.pinta(Svg.oval(Vector2(1.0, 1.1), 0.12, 0.12), c[3].darkened(0.1))
		s.traco(Svg.oval(Vector2(1.0, 1.1), 0.1, 0.1), c[3].lightened(0.3), 0.008)
		_mesa(s, 0.62, 1.42, 0.76, 0.34, mad.lightened(0.12), true)
		_mesa(s, 0.42, 1.58, 0.24, 0.24, mad.lightened(0.04), true)
		_mesa(s, 1.34, 1.58, 0.24, 0.24, mad.lightened(0.04), true)
		s.pinta(Svg.ret(1.2, 1.375, 0.08, 0.025, 0.01), c[0]); s.pinta(Svg.ret(1.235, 1.33, 0.012, 0.05), c[0])
	else:
		for i in 5: _coluna(s, 0.04 + i * 0.46, 0.08, c[2].darkened(0.2))
		for j in 3:
			var raio := 0.95 - j * 0.2
			for i in 22 - j * 4:
				var a := PI * (i + 0.5) / (22 - j * 4)
				var p := Vector2(1.0 - cos(a) * raio * 1.15, 1.36 + j * 0.14 - sin(a) * 0.05)
				s.pinta(Svg.oval(p - Vector2(0, 0.045), 0.02, 0.024), c[0].lerp(c[1], r.randf() * 0.5))
				s.pinta(Svg.ret(p.x - 0.034, p.y - 0.024, 0.068, 0.06, 0.02), c[0].lerp(c[1], r.randf() * 0.4))
			s.pinta(Svg.ret(1.0 - raio * 1.2, 1.38 + j * 0.14, raio * 2.4, 0.08), mad.lightened(0.05 * j))
		_mesa(s, 0.84, 1.66, 0.32, 0.26, mad.lightened(0.16), true)
	s.forma(Svg.reta(PackedVector2Array([Vector2(0.5, 0.8), Vector2(0.9, 0.8), Vector2(1.7, 2.05), Vector2(0.8, 2.05)])), s.linear(Vector2(0, 0.8), Vector2(0, 2.0), [[0.0, Color(c[2], 0.28)], [1.0, Color(c[2], 0.0)]]))


static func _estacao(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool, set_: String) -> void:
	_caixa(s, c, c[1].darkened(0.15), c[2].darkened(0.5), "azulejo")
	var lu := _luz_de(c, noite)
	if set_ == "estacao":
		var arco := PackedVector2Array([Vector2(0.1, PISO)])
		for i in 25: arco.append(Vector2(1.0 - cos(PI * i / 24.0) * 0.9, 1.45 - sin(PI * i / 24.0) * 0.52))
		arco.append(Vector2(1.9, PISO))
		s.forma(Svg.reta(arco), s.linear(Vector2(0, 0.95), Vector2(0, PISO), [[0.0, lu.darkened(0.1)], [1.0, lu.lerp(c[3], 0.3)]]))
		for i in 11: s.traco(Svg.reta(PackedVector2Array([Vector2(1.0, 1.5), Vector2(1.0 - cos(PI * i / 10.0) * 0.9, 1.45 - sin(PI * i / 10.0) * 0.52)]), false), Color(c[0], 0.6), 0.01)
		for k in [0.35, 0.65, 1.0]:
			var a := PackedVector2Array()
			for i in 25: a.append(Vector2(1.0 - cos(PI * i / 24.0) * 0.9 * k, 1.45 - sin(PI * i / 24.0) * 0.52 * k))
			s.traco(Svg.reta(a, false), c[0], 0.014)
		s.forma(Svg.reta(PackedVector2Array([Vector2(1.18, 1.34), Vector2(2.2, 1.1), Vector2(2.2, 1.86), Vector2(1.18, 1.68)])), s.linear(Vector2(0, 1.2), Vector2(0, 1.8), [[0.0, c[3].darkened(0.25)], [1.0, c[3].lerp(c[0], 0.7)]]))
		for i in 4: s.pinta(Svg.reta(PackedVector2Array([Vector2(1.26 + i * 0.24, 1.385 - i * 0.05), Vector2(1.4 + i * 0.24, 1.35 - i * 0.05), Vector2(1.4 + i * 0.24, 1.5 - i * 0.02), Vector2(1.26 + i * 0.24, 1.51 - i * 0.018)])), c[2].lerp(c[3], 0.2))
		s.pinta(Svg.oval(Vector2(0.6, 1.1), 0.085, 0.085), c[0]); s.pinta(Svg.oval(Vector2(0.6, 1.1), 0.07, 0.07), c[2].lightened(0.3))
		s.traco(Svg.reta(PackedVector2Array([Vector2(0.6, 1.05), Vector2(0.6, 1.1), Vector2(0.635, 1.12)]), false), c[0], 0.009)
		for i in 9: s.borrao(Vector2(r.randf_range(0.9, 2.0), r.randf_range(1.5, 1.95)), 0.26, 0.1, Color(1, 1, 1, 0.22))
	else:
		s.forma(Svg.ret(-0.1, 1.0, 2.2, 0.58), s.linear(Vector2(0, 1.0), Vector2(0, 1.58), [[0.0, lu.lerp(c[1], 0.35)], [1.0, lu.lerp(c[3], 0.4)]]))
		var av: Color = c[2].lightened(0.35)
		s.pinta(Svg.curva(PackedVector2Array([Vector2(0.5, 1.42), Vector2(0.62, 1.35), Vector2(1.3, 1.34), Vector2(1.52, 1.4), Vector2(1.3, 1.46), Vector2(0.62, 1.46)]), true), av)
		s.pinta(Svg.reta(PackedVector2Array([Vector2(0.52, 1.4), Vector2(0.46, 1.2), Vector2(0.55, 1.2), Vector2(0.68, 1.36)])), c[3])
		s.pinta(Svg.reta(PackedVector2Array([Vector2(0.9, 1.42), Vector2(0.78, 1.53), Vector2(0.86, 1.53), Vector2(1.1, 1.43)])), av.darkened(0.25))
		for i in 7: s.pinta(Svg.ret(-0.05 + i * 0.34, 0.98, 0.022, 0.62), c[0])
		s.pinta(Svg.ret(-0.1, 1.56, 2.2, 0.03), c[0]); s.pinta(Svg.ret(1.36, 0.94, 0.46, 0.22, 0.01), c[0].darkened(0.4))
		for i in 5: for j in 9: if r.randf() < 0.8: s.pinta(Svg.ret(1.39 + j * 0.045, 0.965 + i * 0.037, 0.034, 0.018), Color(c[3].lightened(0.3), 0.9))
		for x in [0.12, 0.5]: _cadeira(s, x + 0.1, 1.94, 0.34, c[1].darkened(0.4)); _cadeira(s, x + 0.28, 1.94, 0.34, c[1].darkened(0.4))


static func _espelho(s: Svg, c: Array, r: RandomNumberGenerator, set_: String) -> void:
	if set_ == "camarim":
		_caixa(s, c, c[1].darkened(0.35), c[3].lerp(c[0], 0.65))
		s.pinta(Svg.ret(0.62, 1.0, 0.76, 0.5, 0.02), c[0])
		s.forma(Svg.ret(0.67, 1.05, 0.66, 0.4), s.linear(Vector2(0.67, 1.05), Vector2(1.33, 1.45), [[0.0, c[2].darkened(0.2)], [0.5, c[1].lightened(0.15)], [1.0, c[1].darkened(0.2)]]))
		for i in 16:
			var p := Vector2(0.645 + 0.71 * (i / 6.0), 1.025) if i < 7 else (Vector2(0.645, 1.08 + (i - 7) * 0.09) if i < 11 else (Vector2(1.355, 1.08 + (i - 11) * 0.09)))
			s.borrao(p, 0.06, 0.06, Color(c[2].lerp(c[3], 0.35), 0.75)); s.pinta(Svg.oval(p, 0.014, 0.014), Color("fffbe8"))
		_mesa(s, 0.54, 1.58, 0.92, 0.22, c[3].lerp(c[0], 0.45), true)
		s.traco(Svg.reta(PackedVector2Array([Vector2(0.04, 1.14), Vector2(0.5, 1.14)]), false), c[2].darkened(0.3), 0.012)
		for i in 7: s.pinta(Svg.reta(PackedVector2Array([Vector2(0.08 + i * 0.06, 1.15), Vector2(0.115 + i * 0.06, 1.15), Vector2(0.14 + i * 0.06, 1.6 + 0.06 * (i % 3)), Vector2(0.05 + i * 0.06, 1.6 + 0.06 * (i % 3))])), [c[3], c[2].darkened(0.2), c[1].lightened(0.15), c[3].darkened(0.4)][i % 4])
		for i in 5: s.pinta(Svg.ret(0.62 + i * 0.09, 1.52 - 0.02 * (i % 2), 0.03, 0.05 + 0.02 * (i % 2), 0.006), [c[3], c[2], c[1]][i % 3])
		_quadro(s, c, r, 1.58, 1.04, 0.2, 0.3)
	else:
		_caixa(s, c, c[1].lerp(Color("a9c4c4"), 0.35).darkened(0.25), c[0].lerp(c[1], 0.4), "azulejo")
		for i in 22: for j in 8: s.traco(Svg.ret(-0.05 + i * 0.1, 0.9 + j * 0.095, 0.1, 0.095), Color(1, 1, 1, 0.09), 0.004)
		s.pinta(Svg.ret(0.7, 1.0, 0.6, 0.42, 0.02), c[0])
		s.forma(Svg.ret(0.72, 1.02, 0.56, 0.38, 0.015), s.linear(Vector2(0.72, 1.02), Vector2(1.28, 1.4), [[0.0, c[2].darkened(0.25)], [0.48, c[1]], [0.52, c[1].lightened(0.25)], [1.0, c[1].darkened(0.35)]]))
		s.pinta(Svg.ret(0.76, 0.955, 0.48, 0.022), Color.WHITE); s.borrao(Vector2(1.0, 1.0), 0.6, 0.3, Color(c[2].lightened(0.2), 0.5))
		_mesa(s, 0.62, 1.5, 0.76, 0.1, Color("e6ebea").darkened(0.1), true)
		s.traco(Svg.curva(PackedVector2Array([Vector2(1.0, 1.48), Vector2(1.0, 1.42), Vector2(1.04, 1.42), Vector2(1.04, 1.45)])), Color("b9c2c6"), 0.012)
		_porta(s, 1.62, 0.28, 0.64, c[0].lerp(c[1], 0.25))
		_cortina(s, 0.0, 0.92, 0.42, 0.8, c[2].darkened(0.2))


static func _cofre(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	_caixa(s, c, c[1].darkened(0.35), c[0].lerp(c[1], 0.3), "azulejo")
	for i in 5: for j in 9:
		for lado in [0.02, 1.52]:
			s.pinta(Svg.ret(lado + i * 0.095, 0.94 + j * 0.08, 0.088, 0.073, 0.005), c[1].lerp(c[2], r.randf() * 0.18).darkened(0.1))
			s.pinta(Svg.oval(Vector2(lado + i * 0.095 + 0.07, 0.976 + j * 0.08), 0.005, 0.005), c[3])
	var o := Vector2(1.0, 1.32)
	s.pinta(Svg.oval(o, 0.4, 0.4), c[0].darkened(0.3))
	for q in [[0.37, 0.45], [0.31, 0.15], [0.27, 0.5]]: s.forma(Svg.oval(o, q[0], q[0]), s.linear(o - Vector2(q[0], q[0]), o + Vector2(q[0], q[0]), [[0.0, c[2].darkened(q[1] * 0.5)], [0.5, c[1].darkened(q[1])], [1.0, c[2].darkened(q[1] * 0.8)]]))
	for i in 12: s.pinta(Svg.oval(o + Vector2.from_angle(TAU * i / 12.0) * 0.34, 0.02, 0.02), c[0].lerp(c[2], 0.5))
	for i in 5: s.traco(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(TAU * i / 5.0 + 0.3) * 0.17]), false), c[3], 0.022)
	s.traco(Svg.oval(o, 0.17, 0.17), c[3], 0.016); s.pinta(Svg.oval(o, 0.05, 0.05), c[3].lightened(0.2))
	s.borrao(o - Vector2(0.12, 0.16), 0.3, 0.24, Color(1, 1, 1, 0.22))


static func _igreja(s: Svg, c: Array, r: RandomNumberGenerator, noite: bool) -> void:
	_caixa(s, c, c[1].darkened(0.45), c[0].lerp(c[1], 0.3), "azulejo")
	_janela(s, c, 0.82, 0.98, 0.36, 0.56, noite, "gotica", 0.0)
	_janela(s, c, 0.32, 1.08, 0.2, 0.42, noite, "gotica", 0.5)
	_janela(s, c, 1.48, 1.08, 0.2, 0.42, noite, "gotica", -0.5)
	for x in [0.1, 0.62, 1.28, 1.8]: _coluna(s, x, 0.1, c[2].darkened(0.4))
	_mesa(s, 0.8, 1.58, 0.4, 0.14, c[2].darkened(0.15), true)
	for i in 14:
		var x := (0.2 + i * 0.045) if i < 7 else (1.5 + (i - 7) * 0.045)
		var a := 0.05 + 0.05 * r.randf()
		s.pinta(Svg.ret(x, 1.68 - a, 0.014, a), c[2])
		s.borrao(Vector2(x + 0.007, 1.66 - a), 0.045, 0.055, Color(1.0, 0.78, 0.38, 0.7)); s.pinta(Svg.oval(Vector2(x + 0.007, 1.665 - a), 0.005, 0.012), Color("fff3c4"))
	for j in 2:
		for lado in [0.0, 1.0]:
			var x: float = lerpf(0.02, 1.28, lado) - (0.1 if lado == 0.0 else 0.0) * j + 0.06 * j * lado
			s.pinta(Svg.ret(x, 1.76 + j * 0.13, 0.7, 0.05, 0.01), c[3].lerp(c[0], 0.6 + 0.12 * j)); s.pinta(Svg.ret(x, 1.81 + j * 0.13, 0.7, 0.1), c[3].lerp(c[0], 0.78))


# ---------------------------------------------------------------- primeiro plano

## Vultos desfocados na beira do quadro, perto da câmera: dão profundidade quando ela anda.
static func frente(s: Svg, set_: String, c: Array, r: RandomNumberGenerator, lado: float) -> void:
	var cor: Color = c[0].darkened(0.5)
	var x := 0.06 if lado < 0 else 1.94
	match set_:
		"sala", "quarto", "patio", "praia", "horizonte", "campo", "ruinas", "mercado":
			for i in 7:
				var a := lerpf(-0.3, 1.3, i / 6.0) * -lado
				var p := Vector2(x + 0.05 * lado, 2.1)
				s.pinta(Svg.fita(PackedVector2Array([p, p + Vector2(sin(a) * 0.22, -0.34), p + Vector2(sin(a) * 0.5, -0.5 - 0.2 * cos(a))]), PackedFloat32Array([0.02, 0.09, 0.004])), cor)
		"rua", "telhado", "castelo", "estacao", "salao", "igreja", "tribunal", "parlamento", "teatro", "palco": s.pinta(Svg.ret(x - 0.12, 0.8, 0.24, 1.4), cor)
		"delegacia", "escritorio", "corredor", "hospital", "aeroporto", "cofre", "nave", "laboratorio":
			s.pinta(Svg.ret(x - 0.1, 0.8, 0.2, 1.4), cor)
			s.pinta(Svg.ret(-0.2, 0.8, 2.4, 0.13), Color(cor, 0.85))
		"bar", "cafe", "restaurante", "cozinha":
			for i in 3: s.pinta(Svg.ret(x - (0.05 + i * 0.1) * lado - 0.03, 1.72 + 0.05 * (i % 2), 0.06, 0.4, 0.02), Color(cor.lerp(c[3], 0.2), 0.95))
		_: s.pinta(Svg.ret(x - 0.09, 0.8, 0.18, 1.4), cor)
