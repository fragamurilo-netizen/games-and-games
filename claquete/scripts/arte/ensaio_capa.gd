extends RefCounted
## Matrizes originais para impressão. Uma única silhueta por clipPath, inclusive no ThorVG.
## A mesma matriz alimenta a folha, a mídia doméstica e o painel da plataforma.
const NOMES := {"sombra": "Sombra de quem partiu", "cadeira": "Lugar reservado", "ausencia": "A imagem que falta"}
const PALETAS := [["181c29", "73584c", "ffdeb3", "ec5134"], ["111228", "464069", "ffe4ac", "ea5544"], ["082127", "326767", "d6e5c2", "fdb04d"]]


static func desenha(s: Svg, e: Dictionary, c: Array) -> void:
	var tom: Color = c[clampi(e.mc, 0, 3)].lerp(c[2], float(e.get("mistura", 0)))
	var p := float(e.get("perspectiva", 0))
	var rec := String(e.get("recorte", "livre"))
	s.em(Vector2(e.mx, e.my), e.mt, 0, e.lado < 0)
	match rec:
		"iris": s.recorta(Svg.oval(Vector2.ZERO, 0.84, 0.84))
		"janela": s.recorta(Svg.ret(-0.64, -0.88, 1.28, 1.76, 0.07))
		"facho": s.recorta("M-110,-90 L95,-75 70,73 -79,96Z")
	match e.ideia_visual:
		"sombra": _sombra(s, e.motivo, c, tom, p)
		"cadeira": _cadeira(s, e.motivo, c, tom, p)
		"ausencia": _ausencia(s, e.motivo, c, tom, p)
	if rec != "livre": s.fecha()
	s.fecha()


static func _sombra(s: Svg, motivo: String, c: Array, tinta: Color, p: float) -> void:
	var a := Vector2(0.12 + p * 0.28, -0.20)
	s.pinta(Svg.oval(a, 0.73, 0.73), c[2])
	s.recorta(Svg.oval(a, 0.73, 0.73))
	s.em(Vector2(-0.21, 0.47), 1.0, 18 + 22 * p)
	s.pinta("M-29,15 L-30,-78 Q-34,-105 -9,-114 L-7,-123 9,-125 10,-114 Q32,-110 30,-78 L23,-54 31,-23 14,-13 19,7Z", c[0])
	s.pinta("M-18,-129 Q-23,-157 -2,-159 Q17,-160 16,-141 L20,-135 16,-134 13,-120 6,-119 -3,-119Z", c[0])
	s.pinta("M10,-114 L17,-105 15,-87 6,-77Z", c[1])
	s.fecha()
	s.fecha()
	s.em(Vector2(-0.24, 0.38), 0.92, -16)
	Motivos.desenha(s, motivo, tinta, c[2], c[0])
	s.fecha()


static func _cadeira(s: Svg, motivo: String, c: Array, tinta: Color, p: float) -> void:
	var origem := Vector2(-1.08 - p * 0.4, -1.21)
	var feixe := Svg.reta(PackedVector2Array([origem, Vector2(0.81, 0.68), Vector2(-0.42, 0.68)]))
	s.forma(feixe, s.linear(origem, Vector2(0.14, 0.8), [[0.0, Color(c[2], 0.1)], [0.84, c[2]], [1.0, c[1]]]))
	s.pinta(Svg.oval(Vector2(0.2, 0.68), 0.62, 0.065), c[2])
	s.em(Vector2(0.17, 0.09), 1.0, 0)
	for i in [-1, 1]: s.pinta(Svg.ret(i * 0.295 - 0.034, 0.36, 0.068, 0.25, 0.015), c[0])
	s.pinta(Svg.ret(-0.37, -0.46, 0.74, 0.85, 0.15), c[0])
	s.pinta(Svg.ret(-0.34, -0.43, 0.68, 0.76, 0.128), tinta.darkened(0.28))
	s.pinta(Svg.ret(-0.34, -0.43, 0.58, 0.72, 0.128), tinta)
	for i in 4: s.pinta(Svg.oval(Vector2(i * 0.126 - 0.23, -0.26), 0.014, 0.014), c[0])
	s.pinta(Svg.ret(-0.39, 0.15, 0.78, 0.33, 0.065), c[0])
	s.pinta(Svg.ret(-0.31, 0.21, 0.62, 0.13, 0.043), c[2])
	s.pinta(Svg.ret(-0.31, 0.28, 0.62, 0.13, 0.045), tinta.darkened(0.16))
	for i in [-1, 1]:
		s.pinta(Svg.ret(i * 0.39 - 0.068, 0.025, 0.136, 0.41, 0.06), c[0])
		s.pinta(Svg.ret(i * 0.39 - 0.056, 0.04, 0.112, 0.12, 0.035), c[2])
	if motivo != "rolo":
		s.em(Vector2(0, -0.06), 0.31, 8)
		Motivos.desenha(s, motivo, c[2], c[1], c[0])
		s.fecha()
	s.fecha()


static func _ausencia(s: Svg, motivo: String, c: Array, tinta: Color, p: float) -> void:
	s.em(Vector2(0, -0.03), 1.0, -28 + 19 * p)
	s.pinta(Svg.ret(-1.23, -0.39, 2.46, 0.78), c[2])
	for y in [-0.34, 0.34]:
		for i in 20: s.pinta(Svg.ret(-1.19 + i * 0.12, y - 0.024, 0.088, 0.048, 0.009), c[0])
	for i in [-1, 1]:
		s.em(Vector2(i * 0.74, 0), 1, 0, i > 0)
		s.pinta(Svg.ret(-0.347, -0.29, 0.694, 0.58, 0.015), c[1])
		s.recorta(Svg.ret(-0.347, -0.29, 0.694, 0.58, 0.015))
		s.em(Vector2(-0.05, 0.10), 0.97, 12)
		Motivos.desenha(s, motivo, c[0], c[2], c[1])
		s.fecha()
		s.fecha()
		s.fecha()
	s.pinta("M-34,-29 L-11,-29 -9,-24 -6,-28 7,-28 8,-23 13,-29 34,-29 34,29 12,29 9,27 3,31 -1,26 -10,28 -13,26 -23,29 -34,29Z", c[0])
	s.fecha()
	s.em(Vector2(-0.21, 0.67), 0.68, 13 + p * 9)
	s.pinta("M-34,-29 L-11,-29 -9,-24 -6,-28 7,-28 8,-23 13,-29 34,-29 34,29 12,29 9,27 3,31 -1,26 -10,28 -13,26 -23,29 -34,29Z", tinta)
	s.pinta(Svg.oval(Vector2(-0.13, -0.10), 0.075, 0.093), c[0])
	s.pinta("M-30,29 Q-30,-5 -13,-4 Q4,-3 3,29Z", c[0])
	s.fecha()
