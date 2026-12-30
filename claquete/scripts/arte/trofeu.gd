class_name Trofeu
extends RefCounted
## Estatuetas de cada premiação e festival. Desenho próprio, de pé sobre a base: chão em y=0, topo perto de y=-1.
## Quem ainda não ganhou vê só a silhueta.

const METAIS := {"ouro": ["6b4310", "c98f24", "ffe9a3", "f2c04a", "8a5a16"], "prata": ["3c4450", "98a4b3", "ffffff", "cfd8e2", "566070"], "bronze": ["3d1f12", "9a5a34", "f0c19a", "c07c50", "5a2f1c"],
	"cristal": ["2f5d78", "8fc3dc", "ffffff", "c9e8f5", "4d86a3"], "vidro": ["3a2a5c", "9a83d6", "ffffff", "cfc0f5", "5b4690"]}
const DE := {"globo": ["globo", "ouro"], "filmfare": ["dama", "bronze"], "goya": ["busto", "bronze"], "bafta": ["mascara", "bronze"], "cesar": ["bloco", "bronze"], "oscar": ["homem", "ouro"], "jap": ["roda", "ouro"],
	"hkfa": ["fita", "ouro"], "david": ["davi", "ouro"], "otelo": ["busto2", "ouro"], "ariel": ["salto", "bronze"], "emmy": ["alada", "ouro"], "galo": ["galo", "ouro"], "dragao": ["dragao", "prata"],
	"veneza": ["leao", "ouro"], "cannes": ["palma", "ouro"], "berlim": ["urso", "ouro"], "locarno": ["felino", "ouro"], "karlovy": ["esfera", "cristal"], "sansebastian": ["concha", "ouro"], "mardelplata": ["estrela", "ouro"],
	"moscou": ["cavaleiro", "ouro"], "sitges": ["robo", "prata"], "fespaco": ["cavalo", "ouro"], "roterda": ["felino2", "ouro"], "gramado": ["sorriso", "ouro"], "toronto": ["folha", "vidro"], "mostrasp": ["bandeira", "prata"],
	"hongkong": ["ave", "ouro"], "brasilia": ["dupla", "bronze"], "sundance": ["montanha", "cristal"], "toquio": ["cubo", "cristal"], "xangai": ["calice", "ouro"], "busan": ["onda", "prata"], "riofest": ["bracos", "prata"], "tribeca": ["torre", "vidro"]}


static func textura(id: String, alt: int, apagado := false) -> ImageTexture:
	return Fabrica.textura("trofeu|%s|%d|%s" % [id, alt, apagado], func():
		var q: Array = DE.get(id, ["estrela", "ouro"])
		var s := Svg.new()
		desenha(s, q[0], q[1])
		if apagado: s.troca(func(_c): return Color("28303f"))
		return s.imagem(int(alt * 0.72), alt, Rect2(-0.4, -1.06, 0.8, 1.111)))


static func no(id: String, alt := 120.0, apagado := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = textura(id, int(alt * 1.5), apagado)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(alt * 0.72, alt)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ---------------------------------------------------------------- ferramentas

class Oficina:
	var s: Svg
	var c: Array

	func _init(svg: Svg, metal: String) -> void:
		s = svg
		c = METAIS[metal].map(func(x): return Color(x))

	## Banho de metal: faixas de sombra e luz de um lado a outro da peça.
	func banho(x0: float, x1: float, lado := 1.0) -> String:
		var p := [[0.0, c[0]], [0.16, c[1]], [0.34, c[2]], [0.48, c[3]], [0.72, c[1]], [0.88, c[4]], [1.0, c[1]]]
		return s.linear(Vector2(x0, 0) if lado > 0 else Vector2(x1, 0), Vector2(x1, 0) if lado > 0 else Vector2(x0, 0), p)

	func peca(d: String, x0: float, x1: float, lado := 1.0) -> void:
		s.forma(d, banho(x0, x1, lado))
		s.traco(d, Color(c[0], 0.55), 0.007)

	func luz(p: Array, larg := 0.012, a := 0.85) -> void:
		s.traco(Svg.curva(PackedVector2Array(p)), Color(c[2], a), larg)

	func risco(p: Array, larg := 0.01, a := 0.7) -> void:
		s.traco(Svg.curva(PackedVector2Array(p)), Color(c[0], a), larg)

	func curva(p: Array) -> String: return Svg.curva(PackedVector2Array(p), true)

	## Base redonda de pedra com aro de metal.
	func base(w := 0.44, h := 0.13, cor := Color("17181c"), aro := true) -> float:
		var g := s.linear(Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), [[0.0, cor.darkened(0.4)], [0.3, cor.lightened(0.3)], [0.55, cor], [1.0, cor.darkened(0.55)]])
		s.borrao(Vector2(0, 0.0), w * 0.72, 0.04, Color(0, 0, 0, 0.55))
		s.forma("M%s %sL%s %sA%s %s 0 0 0 %s %sL%s %sZ" % [Svg.f(-w * 0.5), Svg.f(-h), Svg.f(-w * 0.5), Svg.f(-0.02), Svg.f(w * 0.5), Svg.f(0.045), Svg.f(w * 0.5), Svg.f(-0.02), Svg.f(w * 0.5), Svg.f(-h)], g)
		s.pinta(Svg.oval(Vector2(0, -h), w * 0.5, 0.042), cor.lightened(0.16))
		if aro:
			peca("M%s %sA%s %s 0 0 0 %s %sL%s %sA%s %s 0 0 1 %s %sZ" % [Svg.f(-w * 0.5 - 0.004), Svg.f(-h * 0.55), Svg.f(w * 0.5), Svg.f(0.045), Svg.f(w * 0.5 + 0.004), Svg.f(-h * 0.55), Svg.f(w * 0.5 + 0.004), Svg.f(-h * 0.3), Svg.f(w * 0.5), Svg.f(0.045), Svg.f(-w * 0.5 - 0.004), Svg.f(-h * 0.3)], -w * 0.5, w * 0.5)
		return -h

	## Base quadrada, com plaqueta.
	func bloco(w := 0.4, h := 0.15, cor := Color("1b1a1e")) -> float:
		s.borrao(Vector2(0, 0.005), w * 0.72, 0.035, Color(0, 0, 0, 0.55))
		s.pinta(Svg.reta(PackedVector2Array([Vector2(-w * 0.5, -h), Vector2(-w * 0.4, -h - 0.05), Vector2(w * 0.4, -h - 0.05), Vector2(w * 0.5, -h)])), cor.lightened(0.22))
		s.forma(Svg.ret(-w * 0.5, -h, w, h), s.linear(Vector2(0, -h), Vector2(0, 0), [[0.0, cor.lightened(0.12)], [1.0, cor.darkened(0.4)]]))
		peca(Svg.ret(-w * 0.27, -h * 0.72, w * 0.54, h * 0.44, 0.008), -w * 0.27, w * 0.27)
		return -h - 0.025


## Corpo humano estilizado em metal, de pé em y=pe. bracos: cruzados, alto, abertos, frente.
static func _gente(o: Oficina, pe: float, alt: float, bracos: String, saia := false, x := 0.0) -> void:
	var s := o.s
	s.em(Vector2(x, pe), alt)
	if saia:
		o.peca(o.curva([Vector2(-0.07, -0.55), Vector2(-0.1, -0.36), Vector2(-0.16, -0.1), Vector2(-0.18, 0.0), Vector2(-0.18, 0.0), Vector2(0.18, 0.0), Vector2(0.18, 0.0), Vector2(0.16, -0.1), Vector2(0.1, -0.36), Vector2(0.07, -0.55)]), -0.18, 0.18)
		for k in [-0.08, 0.0, 0.08]: o.risco([Vector2(k * 0.45, -0.5), Vector2(k * 1.0, -0.2), Vector2(k * 1.35, -0.01)], 0.01, 0.5)
	else:
		for l in [-1.0, 1.0]:
			o.peca(o.curva([Vector2(l * 0.005, -0.5), Vector2(l * 0.012, -0.28), Vector2(l * 0.012, -0.06), Vector2(l * 0.02, 0.0), Vector2(l * 0.075, 0.0), Vector2(l * 0.068, -0.1), Vector2(l * 0.092, -0.3), Vector2(l * 0.1, -0.5)]), -0.1, 0.1)
	# tronco
	var omb := 0.15 if not saia else 0.115
	o.peca(o.curva([Vector2(-0.085, -0.46), Vector2(-0.078, -0.57), Vector2(-omb * 0.86, -0.7), Vector2(-omb, -0.79), Vector2(-0.05, -0.835), Vector2(0.05, -0.835), Vector2(omb, -0.79), Vector2(omb * 0.86, -0.7), Vector2(0.078, -0.57), Vector2(0.085, -0.46)]), -omb, omb)
	if saia: o.risco([Vector2(-0.075, -0.56), Vector2(0, -0.545), Vector2(0.075, -0.56)], 0.014)
	else:
		o.risco([Vector2(0, -0.76), Vector2(0, -0.52)], 0.008, 0.45)
		o.risco([Vector2(-0.09, -0.7), Vector2(-0.04, -0.675), Vector2(0, -0.69), Vector2(0.04, -0.675), Vector2(0.09, -0.7)], 0.009, 0.5)
	# cabeça
	o.peca(Svg.ret(-0.03, -0.87, 0.06, 0.06), -0.03, 0.03)
	o.peca(o.curva([Vector2(0, -1.0), Vector2(0.058, -0.97), Vector2(0.056, -0.91), Vector2(0.03, -0.862), Vector2(0, -0.852), Vector2(-0.03, -0.862), Vector2(-0.056, -0.91), Vector2(-0.058, -0.97)]), -0.06, 0.06)
	if saia: o.peca(Svg.oval(Vector2(0, -1.0), 0.034, 0.026), -0.034, 0.034)
	# braços
	match bracos:
		"cruzados":
			for l in [-1.0, 1.0]:
				o.peca(Svg.fita(PackedVector2Array([Vector2(l * omb * 0.92, -0.77), Vector2(l * 0.155, -0.66), Vector2(l * 0.09, -0.615), Vector2(-l * 0.03, -0.63)]), PackedFloat32Array([0.06, 0.055, 0.05, 0.036])), -0.17, 0.17)
		"alto":
			for l in [-1.0, 1.0]: o.peca(Svg.fita(PackedVector2Array([Vector2(l * omb * 0.9, -0.785), Vector2(l * 0.19, -0.92), Vector2(l * 0.11, -1.1)]), PackedFloat32Array([0.055, 0.048, 0.034])), -0.2, 0.2)
		"abertos":
			for l in [-1.0, 1.0]: o.peca(Svg.fita(PackedVector2Array([Vector2(l * omb * 0.7, -0.785), Vector2(l * 0.28, -0.8), Vector2(l * 0.44, -0.81)]), PackedFloat32Array([0.07, 0.055, 0.03])), -0.45, 0.45)
		"frente":
			for l in [-1.0, 1.0]: o.peca(Svg.fita(PackedVector2Array([Vector2(l * omb * 0.92, -0.775), Vector2(l * 0.15, -0.64), Vector2(l * 0.1, -0.52)]), PackedFloat32Array([0.055, 0.046, 0.034])), -0.17, 0.17)
	s.fecha()


static func _felino(o: Oficina, y: float, listras: bool) -> void:
	var s := o.s
	s.em(Vector2(0, y))
	o.risco([Vector2(-0.27, -0.27), Vector2(-0.37, -0.36), Vector2(-0.33, -0.5), Vector2(-0.25, -0.5)], 0.035, 1.0)
	s.traco(Svg.curva(PackedVector2Array([Vector2(-0.27, -0.27), Vector2(-0.37, -0.36), Vector2(-0.33, -0.5), Vector2(-0.25, -0.5)])), o.c[3], 0.024)
	for q in [[-0.24, 0.0], [0.16, 0.05]]: o.peca(o.curva([Vector2(q[0], -0.22), Vector2(q[0] - 0.02, -0.1), Vector2(q[0] + q[1] - 0.02, 0), Vector2(q[0] + q[1] + 0.06, 0), Vector2(q[0] + 0.05, -0.1), Vector2(q[0] + 0.09, -0.22)]), -0.3, 0.3, -1.0)
	o.peca(o.curva([Vector2(-0.29, -0.2), Vector2(-0.27, -0.33), Vector2(-0.1, -0.33), Vector2(0.1, -0.35), Vector2(0.21, -0.38), Vector2(0.24, -0.25), Vector2(0.14, -0.15), Vector2(-0.06, -0.17), Vector2(-0.2, -0.13)]), -0.3, 0.27)
	for q in [[-0.17, -0.07], [0.09, 0.02]]: o.peca(o.curva([Vector2(q[0], -0.24), Vector2(q[0] - 0.01, -0.1), Vector2(q[0] + q[1], 0), Vector2(q[0] + q[1] + 0.085, 0), Vector2(q[0] + 0.065, -0.1), Vector2(q[0] + 0.11, -0.22)]), -0.2, 0.25)
	o.peca(o.curva([Vector2(0.15, -0.4), Vector2(0.17, -0.5), Vector2(0.215, -0.475), Vector2(0.27, -0.5), Vector2(0.3, -0.44), Vector2(0.37, -0.39), Vector2(0.36, -0.33), Vector2(0.27, -0.29), Vector2(0.17, -0.3)]), 0.14, 0.37)
	s.pinta(Svg.oval(Vector2(0.285, -0.415), 0.012, 0.014), o.c[0])
	o.risco([Vector2(0.37, -0.35), Vector2(0.33, -0.33), Vector2(0.29, -0.34)], 0.01)
	if listras:
		for i in 6: o.risco([Vector2(-0.2 + i * 0.07, -0.335), Vector2(-0.19 + i * 0.07, -0.27), Vector2(-0.21 + i * 0.07, -0.21)], 0.014, 0.75)
	else:
		for i in 16: s.traco(Svg.oval(Vector2(-0.22 + (i % 8) * 0.055 + (0.025 if i >= 8 else 0.0), -0.28 + (0.05 if i >= 8 else 0.0)), 0.011, 0.011), Color(o.c[0], 0.7), 0.008)
	s.fecha()


static func desenha(s: Svg, tipo: String, metal: String) -> void:
	var o := Oficina.new(s, metal)
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match tipo:
		"homem":
			var y := o.base(0.42, 0.15)
			o.peca(Svg.ret(-0.1, y - 0.05, 0.2, 0.05, 0.012), -0.1, 0.1)
			s.traco(Svg.reta(PackedVector2Array([V.call(0, y - 0.04), V.call(0, y - 0.46)]), false), o.c[1], 0.02)
			_gente(o, y - 0.045, 0.8, "cruzados")
		"davi":
			var y := o.bloco(0.36, 0.13, Color("1f3b2e"))
			_gente(o, y, 0.82, "frente")
			o.luz([V.call(0.1, y - 0.62), V.call(0.14, y - 0.5), V.call(0.08, y - 0.4)], 0.014)
		"dama":
			var y := o.bloco(0.36, 0.13, Color("3b2618"))
			_gente(o, y, 0.68, "alto", true)
			o.peca(Svg.oval(V.call(0, y - 0.79), 0.04, 0.04), -0.04, 0.04)
		"bracos":
			var y := o.bloco(0.34, 0.16, Color("2b3440"))
			s.em(Vector2(0, y), 0.78)
			o.peca(o.curva([V.call(-0.08, -0.84), V.call(-0.45, -0.86), V.call(-0.47, -0.79), V.call(-0.2, -0.72), V.call(-0.1, -0.6), V.call(-0.13, 0), V.call(-0.13, 0), V.call(0.13, 0), V.call(0.13, 0), V.call(0.1, -0.6), V.call(0.2, -0.72), V.call(0.47, -0.79), V.call(0.45, -0.86), V.call(0.08, -0.84)]), -0.4, 0.4)
			for k in [-0.06, 0.0, 0.06]: o.risco([V.call(k * 0.6, -0.66), V.call(k, -0.3), V.call(k * 1.3, -0.02)], 0.012, 0.45)
			o.peca(o.curva([V.call(0, -1.02), V.call(0.055, -0.98), V.call(0.05, -0.9), V.call(0, -0.85), V.call(-0.05, -0.9), V.call(-0.055, -0.98)]), -0.06, 0.06)
			s.fecha()
		"salto":
			var y := o.base(0.36, 0.12, Color("2a2019"))
			s.em(Vector2(-0.02, y - 0.02), 0.95, 0)
			o.peca(Svg.fita(PackedVector2Array([V.call(0.02, -0.42), V.call(-0.03, -0.2), V.call(0.0, 0.0)]), PackedFloat32Array([0.09, 0.06, 0.035])), -0.08, 0.08)
			o.peca(Svg.fita(PackedVector2Array([V.call(0.03, -0.42), V.call(-0.12, -0.36), V.call(-0.26, -0.28)]), PackedFloat32Array([0.09, 0.06, 0.03])), -0.26, 0.06)
			o.peca(Svg.fita(PackedVector2Array([V.call(0.02, -0.4), V.call(0.06, -0.55), V.call(0.14, -0.68)]), PackedFloat32Array([0.1, 0.12, 0.1])), 0.0, 0.18)
			for q in [[0.32, -0.84, 0.27, -0.74], [0.02, -0.86, 0.05, -0.75]]: o.peca(Svg.fita(PackedVector2Array([V.call(0.14, -0.67), V.call(q[2], q[3]), V.call(q[0], q[1])]), PackedFloat32Array([0.06, 0.05, 0.025])), 0.0, 0.33)
			o.peca(Svg.oval(V.call(0.19, -0.79), 0.052, 0.062), 0.13, 0.24)
			s.fecha()
		"dupla":
			var y := o.bloco(0.42, 0.12, Color("40342a"))
			for q in [[-0.1, 0.8], [0.1, 0.74]]:
				s.em(Vector2(q[0], y), q[1])
				for l in [-1.0, 1.0]: o.peca(Svg.fita(PackedVector2Array([V.call(l * 0.02, -0.5), V.call(l * 0.045, -0.25), V.call(l * 0.05, 0.0)]), PackedFloat32Array([0.04, 0.035, 0.045])), -0.07, 0.07)
				o.peca(o.curva([V.call(-0.05, -0.48), V.call(-0.06, -0.8), V.call(0, -0.86), V.call(0.06, -0.8), V.call(0.05, -0.48)]), -0.06, 0.06)
				o.peca(Svg.oval(V.call(0, -0.95), 0.05, 0.07), -0.05, 0.05)
				s.pinta(Svg.oval(V.call(0, -0.95), 0.018, 0.025), o.c[0])
				s.fecha()
			s.traco(Svg.curva(PackedVector2Array([V.call(-0.05, y - 0.6), V.call(0.0, y - 0.5), V.call(0.06, y - 0.56)])), o.c[3], 0.03)
			s.traco(Svg.curva(PackedVector2Array([V.call(0.23, y - 0.98), V.call(0.21, y - 0.5), V.call(0.22, y)])), o.c[1], 0.016)
		"busto", "busto2":
			var y := o.bloco(0.3, 0.16, Color("2c211b") if tipo == "busto" else Color("20242c"))
			o.peca(Svg.ret(-0.055, y - 0.1, 0.11, 0.11), -0.055, 0.055)
			s.em(Vector2(0, y - 0.08), 0.92 if tipo == "busto" else 0.87)
			o.peca(o.curva([V.call(-0.24, -0.06), V.call(-0.27, -0.2), V.call(-0.12, -0.3), V.call(-0.07, -0.42), V.call(0.07, -0.42), V.call(0.12, -0.3), V.call(0.27, -0.2), V.call(0.24, -0.06), V.call(0.0, 0.02)]), -0.27, 0.27)
			o.risco([V.call(-0.02, -0.28), V.call(-0.1, -0.12), V.call(-0.03, 0.0)], 0.012)
			o.risco([V.call(0.06, -0.28), V.call(0.08, -0.12), V.call(0.0, 0.0)], 0.012)
			o.peca(o.curva([V.call(-0.115, -0.62), V.call(-0.08, -0.74), V.call(0.0, -0.78), V.call(0.08, -0.74), V.call(0.115, -0.62), V.call(0.105, -0.48), V.call(0.05, -0.375), V.call(-0.05, -0.375), V.call(-0.105, -0.48)]), -0.12, 0.12)
			if tipo == "busto": o.peca(o.curva([V.call(-0.15, -0.5), V.call(-0.16, -0.68), V.call(-0.08, -0.82), V.call(0.06, -0.82), V.call(0.15, -0.72), V.call(0.14, -0.5), V.call(0.105, -0.55), V.call(0.09, -0.68), V.call(0.0, -0.7), V.call(-0.1, -0.67), V.call(-0.11, -0.54)]), -0.16, 0.16)
			else:
				for i in 11: o.peca(Svg.oval(V.call(-0.115 + i * 0.023, -0.69 - sin(PI * i / 10.0) * 0.095), 0.036, 0.034), -0.14, 0.14)
			for l in [-0.045, 0.045]:
				o.risco([V.call(l - 0.022, -0.575), V.call(l, -0.59), V.call(l + 0.022, -0.575)], 0.011)
				s.pinta(Svg.oval(V.call(l, -0.555), 0.012, 0.009), o.c[0])
			o.risco([V.call(0.004, -0.56), V.call(0.018, -0.5), V.call(-0.004, -0.49)], 0.009)
			if tipo == "busto2": s.pinta(Svg.curva(PackedVector2Array([V.call(-0.045, -0.455), V.call(0, -0.448), V.call(0.045, -0.455), V.call(0, -0.415)]), true), o.c[0])
			else: o.risco([V.call(-0.035, -0.445), V.call(0, -0.438), V.call(0.035, -0.445)], 0.012)
			s.fecha()
		"mascara":
			var y := o.bloco(0.34, 0.2, Color("4a4650"))
			s.em(Vector2(0, y - 0.34), 0.92)
			var d := o.curva([V.call(-0.24, -0.3), V.call(0, -0.4), V.call(0.24, -0.3), V.call(0.26, 0.0), V.call(0.14, 0.27), V.call(0, 0.36), V.call(-0.14, 0.27), V.call(-0.26, 0.0)])
			o.peca(d, -0.26, 0.26)
			o.risco([V.call(0, -0.4), V.call(0.01, -0.1), V.call(0, 0.36)], 0.006, 0.35)
			for l in [-1.0, 1.0]:
				s.pinta(Svg.curva(PackedVector2Array([V.call(l * 0.045, -0.07), V.call(l * 0.1, -0.13), V.call(l * 0.19, -0.09), V.call(l * 0.11, -0.04)]), true), Color("0c0a09"))
				o.risco([V.call(l * 0.035, -0.12), V.call(l * 0.11, -0.2), V.call(l * 0.21, -0.14)], 0.016)
			o.peca(o.curva([V.call(-0.03, -0.1), V.call(0.025, -0.1), V.call(0.045, 0.07), V.call(0, 0.09), V.call(-0.04, 0.07)]), -0.045, 0.045)
			s.pinta(Svg.curva(PackedVector2Array([V.call(-0.11, 0.14), V.call(-0.11, 0.14), V.call(0, 0.165), V.call(0.11, 0.14), V.call(0.11, 0.14), V.call(0.06, 0.225), V.call(-0.06, 0.225)]), true), Color("0c0a09"))
			o.luz([V.call(-0.2, -0.22), V.call(-0.215, -0.02), V.call(-0.13, 0.2)], 0.014, 0.7)
			s.fecha()
		"bloco":
			s.borrao(V.call(0, 0.0), 0.25, 0.04, Color(0, 0, 0, 0.55))
			var r := RandomNumberGenerator.new()
			r.seed = 5
			o.peca(Svg.ret(-0.17, -0.88, 0.34, 0.88, 0.02), -0.17, 0.17)
			for i in 26:
				var x := r.randf_range(-0.16, 0.06)
				var y := r.randf_range(-0.86, -0.12)
				var w := r.randf_range(0.05, 0.14)
				var h := r.randf_range(0.04, 0.15)
				var p := [V.call(x, y + r.randf_range(0, 0.03)), V.call(minf(0.165, x + w), y), V.call(minf(0.165, x + w), y + h), V.call(x + 0.02, y + h * 0.9)]
				s.pinta(Svg.reta(PackedVector2Array(p)), Color(o.c[[0, 2, 3, 4, 1][i % 5]], 0.55))
				o.risco([p[0], p[1]], 0.007, 0.5)
			o.luz([V.call(-0.155, -0.86), V.call(-0.155, -0.4), V.call(-0.155, -0.05)], 0.012, 0.8)
		"globo":
			var y := o.bloco(0.32, 0.2, Color("e8e4da"))
			o.peca(o.curva([V.call(-0.12, y), V.call(-0.045, y - 0.07), V.call(-0.04, y - 0.2), V.call(-0.11, y - 0.27), V.call(-0.11, y - 0.27), V.call(0.11, y - 0.27), V.call(0.11, y - 0.27), V.call(0.04, y - 0.2), V.call(0.045, y - 0.07), V.call(0.12, y)]), -0.12, 0.12)
			var c := Vector2(0, y - 0.48)
			s.forma(Svg.oval(c, 0.225, 0.225), s.radial(c + Vector2(-0.08, -0.09), 0.34, [[0.0, o.c[2]], [0.4, o.c[3]], [0.75, o.c[1]], [1.0, o.c[0]]]))
			s.recorta(Svg.oval(c, 0.225, 0.225))
			for q in [[-0.14, -0.1, 0.11, 0.075], [-0.06, 0.07, 0.055, 0.11], [0.08, -0.1, 0.09, 0.08], [0.1, 0.06, 0.07, 0.09], [0.2, 0.0, 0.05, 0.05]]: s.pinta(Svg.curva(PackedVector2Array([c + Vector2(q[0] - q[2], q[1]), c + Vector2(q[0] - q[2] * 0.3, q[1] - q[3]), c + Vector2(q[0] + q[2], q[1] - q[3] * 0.4), c + Vector2(q[0] + q[2] * 0.5, q[1] + q[3] * 0.6), c + Vector2(q[0] - q[2] * 0.2, q[1] + q[3])]), true), Color(o.c[4], 0.6))
			s.fecha()
			s.traco(Svg.curva(PackedVector2Array([c + Vector2(-0.27, 0.1), c + Vector2(-0.12, 0.2), c + Vector2(0.14, 0.12), c + Vector2(0.28, -0.08), c + Vector2(0.24, -0.2)])), o.c[3], 0.034)
			o.risco([c + Vector2(-0.26, 0.115), c + Vector2(-0.12, 0.215), c + Vector2(0.14, 0.135), c + Vector2(0.28, -0.065)], 0.006, 0.6)
		"alada":
			var y := o.base(0.36, 0.14, Color("241d14"))
			for l in [-1.0, 1.0]:
				o.peca(o.curva([V.call(l * 0.03, y - 0.52), V.call(l * 0.13, y - 0.72), V.call(l * 0.15, y - 0.88), V.call(l * 0.15, y - 0.88), V.call(l * 0.2, y - 0.66), V.call(l * 0.17, y - 0.42), V.call(l * 0.06, y - 0.36)]), -0.2, 0.2)
				for i in 3: o.risco([V.call(l * (0.05 + i * 0.03), y - 0.48 + i * 0.01), V.call(l * (0.11 + i * 0.022), y - 0.62), V.call(l * (0.145 + i * 0.012), y - 0.8 + i * 0.05)], 0.008, 0.55)
			_gente(o, y - 0.02, 0.58, "alto", true)
			var c := Vector2(0, y - 0.75)
			for i in 3: s.traco(Svg.oval(Vector2.ZERO, 0.1, 0.038), o.c[3], 0.012, 'transform="translate(%s) rotate(%d)"' % [Svg.pt(c), i * 60])
			o.peca(Svg.oval(c, 0.025, 0.025), -0.025, 0.025)
		"leao":
			var y := o.bloco(0.5, 0.15, Color("2b1a1a"))
			s.em(Vector2(-0.01, y), 1.02)
			o.peca(o.curva([V.call(-0.06, -0.38), V.call(-0.2, -0.56), V.call(-0.33, -0.76), V.call(-0.33, -0.76), V.call(-0.24, -0.72), V.call(-0.12, -0.7), V.call(0.0, -0.6), V.call(0.06, -0.42)]), -0.33, 0.06, -1.0)
			for i in 4: o.risco([V.call(-0.02 - i * 0.01, -0.42 - i * 0.03), V.call(-0.14 - i * 0.02, -0.52 - i * 0.045), V.call(-0.24 - i * 0.025, -0.65 - i * 0.03)], 0.009, 0.6)
			s.traco(Svg.curva(PackedVector2Array([V.call(-0.2, -0.08), V.call(-0.34, -0.06), V.call(-0.36, -0.2), V.call(-0.3, -0.26)])), o.c[1], 0.024)
			o.peca(Svg.oval(V.call(-0.3, -0.27), 0.035, 0.03), -0.34, -0.26)
			o.peca(o.curva([V.call(-0.24, 0.0), V.call(-0.26, -0.16), V.call(-0.14, -0.34), V.call(0.0, -0.46), V.call(0.14, -0.4), V.call(0.17, -0.2), V.call(0.2, 0.0)]), -0.26, 0.2)
			o.peca(o.curva([V.call(0.1, -0.3), V.call(0.09, -0.1), V.call(0.09, 0), V.call(0.24, 0), V.call(0.23, -0.04), V.call(0.17, -0.07), V.call(0.19, -0.3)]), 0.08, 0.24)
			o.peca(o.curva([V.call(-0.18, 0), V.call(-0.18, -0.13), V.call(-0.04, -0.16), V.call(0.03, -0.06), V.call(0.06, 0)]), -0.2, 0.06)
			var c := Vector2(0.12, -0.53)
			for i in 13:
				var a := TAU * i / 13.0
				o.peca(Svg.oval(c + Vector2(cos(a), sin(a)) * 0.115, 0.058, 0.05), c.x - 0.18, c.x + 0.18)
			o.peca(Svg.oval(c + Vector2(0.02, 0), 0.1, 0.105), c.x - 0.09, c.x + 0.13)
			o.peca(o.curva([c + Vector2(0.03, 0.0), c + Vector2(0.1, 0.0), c + Vector2(0.13, 0.05), c + Vector2(0.07, 0.09), c + Vector2(0.01, 0.07)]), c.x, c.x + 0.13)
			for l in [0.0, 0.08]: s.pinta(Svg.oval(c + Vector2(l, -0.025), 0.012, 0.014), o.c[0])
			s.pinta(Svg.oval(c + Vector2(0.105, 0.012), 0.018, 0.012), o.c[0])
			o.risco([c + Vector2(0.03, 0.06), c + Vector2(0.075, 0.066), c + Vector2(0.115, 0.05)], 0.01)
			s.fecha()
		"palma":
			var g := Oficina.new(s, "cristal")
			g.peca(o.curva([V.call(-0.26, 0), V.call(-0.29, -0.09), V.call(-0.22, -0.17), V.call(0.22, -0.17), V.call(0.29, -0.09), V.call(0.26, 0)]), -0.29, 0.29)
			for x in [-0.16, 0.02, 0.17]: s.traco(Svg.reta(PackedVector2Array([V.call(x, -0.165), V.call(x * 1.25, -0.09), V.call(x * 1.05, -0.005)]), false), Color(1, 1, 1, 0.55), 0.008)
			var eixo := Svg.quad(V.call(0.04, -0.14), V.call(-0.14, -0.55), V.call(0.1, -1.0), 24)
			for i in range(3, 25):
				var p: Vector2 = eixo[i]
				var dir: Vector2 = (eixo[mini(i + 1, 24)] - eixo[i - 1]).normalized()
				var t := i / 24.0
				var w := 0.27 * sin(PI * clampf(t * 0.9 + 0.08, 0, 1)) + 0.03
				for l in [-1.0, 1.0]:
					var n: Vector2 = Vector2(-dir.y, dir.x) * l
					var q: Vector2 = p + (n * 0.82 + dir * 0.75).normalized() * w
					var meio: Vector2 = p.lerp(q, 0.55) + dir * 0.02
					s.forma(o.curva([p, meio + n.orthogonal() * 0.011, q, q, meio - n.orthogonal() * 0.011]), o.banho(-0.28, 0.32, l))
			s.traco(Svg.curva(eixo), o.c[1], 0.022)
			o.luz([eixo[2], eixo[8], eixo[14], eixo[20]], 0.008)
		"urso":
			var y := o.bloco(0.36, 0.13, Color("16181d"))
			s.em(Vector2(0, y), 1.0)
			for l in [-1.0, 1.0]:
				o.peca(o.curva([V.call(l * 0.02, -0.26), V.call(l * 0.03, -0.08), V.call(l * 0.02, 0), V.call(l * 0.15, 0), V.call(l * 0.14, -0.05), V.call(l * 0.17, -0.24)]), -0.18, 0.18)
			o.peca(o.curva([V.call(-0.16, -0.16), V.call(-0.18, -0.34), V.call(-0.13, -0.56), V.call(0, -0.62), V.call(0.13, -0.56), V.call(0.18, -0.34), V.call(0.16, -0.16), V.call(0, -0.1)]), -0.18, 0.18)
			o.peca(Svg.fita(PackedVector2Array([V.call(-0.12, -0.53), V.call(-0.25, -0.62), V.call(-0.27, -0.76)]), PackedFloat32Array([0.09, 0.08, 0.07])), -0.3, -0.1)
			o.peca(Svg.fita(PackedVector2Array([V.call(0.12, -0.52), V.call(0.23, -0.42), V.call(0.2, -0.3)]), PackedFloat32Array([0.09, 0.08, 0.07])), 0.1, 0.27)
			for l in [-0.085, 0.085]: o.peca(Svg.oval(V.call(l, -0.79), 0.036, 0.036), l - 0.036, l + 0.036)
			o.peca(Svg.oval(V.call(0, -0.7), 0.115, 0.11), -0.115, 0.115)
			o.peca(Svg.oval(V.call(0.01, -0.665), 0.055, 0.045), -0.045, 0.065)
			s.pinta(Svg.oval(V.call(0.01, -0.69), 0.02, 0.013), o.c[0])
			for l in [-0.045, 0.055]: s.pinta(Svg.oval(V.call(l, -0.73), 0.01, 0.012), o.c[0])
			s.fecha()
		"felino", "felino2":
			var y := o.bloco(0.62, 0.14, Color("1b1a1e"))
			_felino(o, y, tipo == "felino2")
		"esfera":
			var y := o.base(0.3, 0.1, Color("20242c"))
			_gente(Oficina.new(s, "prata"), y, 0.52, "alto", true)
			var c := Vector2(0, y - 0.72)
			s.forma(Svg.oval(c, 0.17, 0.17), s.radial(c + Vector2(-0.06, -0.07), 0.26, [[0.0, Color(1, 1, 1, 0.98)], [0.35, Color("cdeaf6", 0.92)], [0.8, Color("6fb0cf", 0.9)], [1.0, Color("2c6a8b")]]))
			for i in 9: s.traco(Svg.reta(PackedVector2Array([c + Vector2.from_angle(TAU * i / 9.0) * 0.165, c + Vector2.from_angle(TAU * i / 9.0 + 0.7) * 0.06]), false), Color(1, 1, 1, 0.45), 0.006)
			s.traco(Svg.oval(c, 0.06, 0.06), Color(1, 1, 1, 0.5), 0.006)
		"concha":
			var y := o.bloco(0.32, 0.18, Color("24303c"))
			var c := Vector2(0, y - 0.05)
			var borda := []
			for i in 25:
				var a := lerpf(-2.86, -0.28, i / 24.0)
				borda.append(c + Vector2(cos(a), sin(a)) * (0.4 + 0.022 * absf(sin(i / 24.0 * PI * 8.0))) * Vector2(0.88, 1.12))
			o.peca(o.curva([c + Vector2(-0.07, 0.02)] + borda + [c + Vector2(0.07, 0.02)]), -0.36, 0.36)
			for i in 8: o.risco([c, c + Vector2.from_angle(lerpf(-2.72, -0.42, i / 7.0)) * 0.2, c + Vector2.from_angle(lerpf(-2.72, -0.42, i / 7.0)) * Vector2(0.88, 1.1) * 0.39], 0.011, 0.65)
			for r in [0.18, 0.28]:
				var arco := []
				for i in 13: arco.append(c + Vector2.from_angle(lerpf(-2.75, -0.39, i / 12.0)) * Vector2(0.88, 1.1) * r)
				o.luz(arco, 0.008, 0.5)
		"estrela":
			var y := o.base(0.36, 0.14)
			o.peca(Svg.reta(PackedVector2Array([V.call(-0.06, y), V.call(-0.02, y - 0.35), V.call(0.02, y - 0.35), V.call(0.06, y)])), -0.06, 0.06)
			var c := Vector2(0, y - 0.55)
			for i in 10:
				var a := -PI / 2 + PI * i / 5.0
				var r1 := 0.29 if i % 2 == 0 else 0.12
				var r2 := 0.12 if i % 2 == 0 else 0.29
				s.pinta(Svg.reta(PackedVector2Array([c, c + Vector2.from_angle(a) * r1, c + Vector2.from_angle(a + PI / 5.0) * r2])), o.c[[2, 1, 3, 4][i % 4]] if i % 2 == 0 else o.c[[3, 0, 1, 4][i % 4]].lightened(0.08))
		"cavaleiro":
			var y := o.bloco(0.5, 0.13, Color("3a1518"))
			_cavalo(o, Vector2(-0.02, y), 0.8)
			s.em(Vector2(0.0, y - 0.38), 0.8)
			o.peca(o.curva([V.call(-0.06, 0.06), V.call(-0.08, -0.16), V.call(0, -0.22), V.call(0.08, -0.16), V.call(0.05, 0.06)]), -0.08, 0.08)
			o.peca(Svg.oval(V.call(0.01, -0.29), 0.055, 0.065), -0.045, 0.065)
			s.traco(Svg.reta(PackedVector2Array([V.call(-0.24, -0.42), V.call(0.4, 0.42)]), false), o.c[2], 0.018)
			o.peca(Svg.fita(PackedVector2Array([V.call(0.04, -0.15), V.call(0.12, -0.1), V.call(0.06, -0.02)]), PackedFloat32Array([0.05, 0.045, 0.035])), 0.0, 0.14)
			s.fecha()
		"cavalo":
			var y := o.bloco(0.46, 0.13, Color("4a2d16"))
			_cavalo(o, Vector2(0.0, y), 1.0)
		"robo":
			var y := o.base(0.36, 0.12)
			s.em(Vector2(0, y))
			for l in [-1.0, 1.0]:
				o.peca(Svg.ret(l * 0.075 - 0.035, -0.26, 0.07, 0.24, 0.02), l * 0.075 - 0.035, l * 0.075 + 0.035)
				o.peca(Svg.ret(l * 0.085 - 0.055, -0.04, 0.11, 0.045, 0.015), l * 0.085 - 0.055, l * 0.085 + 0.055)
				o.peca(Svg.fita(PackedVector2Array([V.call(l * 0.15, -0.52), V.call(l * 0.22, -0.4), V.call(l * 0.2, -0.27)]), PackedFloat32Array([0.05, 0.05, 0.045])), -0.24, 0.24)
				o.peca(Svg.oval(V.call(l * 0.15, -0.54), 0.05, 0.05), l * 0.15 - 0.05, l * 0.15 + 0.05)
			o.peca(o.curva([V.call(-0.11, -0.25), V.call(-0.14, -0.5), V.call(-0.08, -0.6), V.call(0.08, -0.6), V.call(0.14, -0.5), V.call(0.11, -0.25)]), -0.14, 0.14)
			o.risco([V.call(-0.08, -0.38), V.call(0, -0.36), V.call(0.08, -0.38)], 0.01)
			o.peca(Svg.oval(V.call(0, -0.49), 0.035, 0.035), -0.035, 0.035)
			o.peca(o.curva([V.call(-0.08, -0.62), V.call(-0.095, -0.74), V.call(0, -0.83), V.call(0.095, -0.74), V.call(0.08, -0.62)]), -0.095, 0.095)
			for l in [-0.04, 0.04]: s.pinta(Svg.oval(V.call(l, -0.72), 0.018, 0.015), Color("0c0f14"))
			o.risco([V.call(-0.03, -0.655), V.call(0, -0.65), V.call(0.03, -0.655)], 0.012)
			s.fecha()
		"sorriso":
			var y := o.bloco(0.3, 0.13, Color("3b2a1c"))
			s.em(Vector2(0, y))
			o.peca(o.curva([V.call(-0.1, 0), V.call(-0.13, -0.2), V.call(-0.1, -0.42), V.call(0.1, -0.42), V.call(0.13, -0.2), V.call(0.1, 0)]), -0.13, 0.13)
			for i in 4: o.risco([V.call(-0.12, -0.08 - i * 0.08), V.call(0, -0.06 - i * 0.08), V.call(0.12, -0.08 - i * 0.08)], 0.009, 0.45)
			var c := Vector2(0, -0.6)
			for i in 14: o.peca(Svg.reta(PackedVector2Array([c + Vector2.from_angle(TAU * i / 14.0 - 0.13) * 0.17, c + Vector2.from_angle(TAU * i / 14.0) * 0.27, c + Vector2.from_angle(TAU * i / 14.0 + 0.13) * 0.17])), -0.27, 0.27)
			o.peca(Svg.oval(c, 0.185, 0.185), -0.185, 0.185)
			for l in [-0.065, 0.065]: o.risco([c + Vector2(l - 0.03, -0.03), c + Vector2(l, -0.055), c + Vector2(l + 0.03, -0.03)], 0.016, 0.95)
			s.pinta(Svg.curva(PackedVector2Array([c + Vector2(-0.1, 0.03), c + Vector2(-0.1, 0.03), c + Vector2(0, 0.055), c + Vector2(0.1, 0.03), c + Vector2(0.1, 0.03), c + Vector2(0.045, 0.115), c + Vector2(-0.045, 0.115)]), true), o.c[0])
			s.fecha()
		"folha":
			var y := o.bloco(0.32, 0.14, Color("231a33"))
			s.em(Vector2(0, y - 0.08))
			s.traco(Svg.reta(PackedVector2Array([V.call(0, 0.07), V.call(0, -0.2)]), false), o.c[1], 0.03)
			var m := [V.call(0, -0.74), V.call(0.07, -0.58), V.call(0.16, -0.62), V.call(0.13, -0.42), V.call(0.23, -0.5), V.call(0.26, -0.43), V.call(0.36, -0.44), V.call(0.31, -0.32), V.call(0.34, -0.28), V.call(0.16, -0.14), V.call(0.18, -0.07), V.call(0, -0.1)]
			var p := PackedVector2Array(m)
			for i in range(m.size() - 2, 0, -1): p.append(Vector2(-m[i].x, m[i].y))
			o.peca(Svg.reta(p), -0.34, 0.34)
			for q in [V.call(0, -0.66), V.call(0.26, -0.4), V.call(-0.26, -0.4), V.call(0.14, -0.5), V.call(-0.14, -0.5)]: s.traco(Svg.reta(PackedVector2Array([V.call(0, -0.12), q]), false), Color(1, 1, 1, 0.4), 0.008)
			s.fecha()
		"bandeira":
			var y := o.bloco(0.36, 0.13, Color("6d1720"))
			s.traco(Svg.reta(PackedVector2Array([V.call(-0.2, y), V.call(-0.2, y - 0.86)]), false), o.c[1], 0.026)
			o.peca(Svg.oval(V.call(-0.2, y - 0.87), 0.025, 0.025), -0.225, -0.175)
			for i in 5:
				var a := y - 0.82 + i * 0.1
				var d := o.curva([V.call(-0.19, a), V.call(-0.05, a - 0.035), V.call(0.12, a + 0.03), V.call(0.3, a - 0.015), V.call(0.3, a - 0.015), V.call(0.3, a + 0.075), V.call(0.3, a + 0.075), V.call(0.12, a + 0.12), V.call(-0.05, a + 0.055), V.call(-0.19, a + 0.09)])
				if i % 2 == 0: o.peca(d, -0.2, 0.3)
				else: s.pinta(d, Color("23262d"))
		"ave":
			var y := o.base(0.34, 0.12, Color("3a1010"))
			s.em(Vector2(0, y))
			for i in 5: o.peca(o.curva([V.call(0, -0.25), V.call(-0.05 + i * 0.03, -0.1), V.call(-0.14 + i * 0.07, 0.0), V.call(0.0 + i * 0.03, -0.08)]), -0.15, 0.18)
			for l in [-1.0, 1.0]:
				for i in 6:
					var t := i / 5.0
					o.peca(o.curva([V.call(l * 0.03, -0.4 - t * 0.05), V.call(l * (0.14 + t * 0.03), -0.5 - t * 0.12), V.call(l * (0.34 - t * 0.1), -0.52 - t * 0.33), V.call(l * (0.34 - t * 0.1), -0.52 - t * 0.33), V.call(l * (0.2 - t * 0.02), -0.4 - t * 0.12)]), -0.36, 0.36)
			o.peca(o.curva([V.call(-0.05, -0.22), V.call(-0.08, -0.42), V.call(-0.03, -0.58), V.call(-0.02, -0.7), V.call(0.05, -0.72), V.call(0.06, -0.62), V.call(0.08, -0.42), V.call(0.05, -0.22)]), -0.08, 0.08)
			o.peca(Svg.reta(PackedVector2Array([V.call(0.045, -0.71), V.call(0.13, -0.67), V.call(0.05, -0.65)])), 0.04, 0.13)
			s.pinta(Svg.oval(V.call(0.022, -0.685), 0.01, 0.01), o.c[0])
			for i in 3: o.luz([V.call(0.0, -0.72), V.call(-0.05 - i * 0.02, -0.79 + i * 0.02), V.call(-0.05 - i * 0.03, -0.84 + i * 0.04)], 0.012)
			s.fecha()
		"galo":
			var y := o.base(0.36, 0.12, Color("5a1418"))
			s.em(Vector2(0, y), 0.98)
			s.traco(Svg.reta(PackedVector2Array([V.call(-0.02, -0.2), V.call(-0.03, 0)]), false) + Svg.reta(PackedVector2Array([V.call(0.07, -0.2), V.call(0.08, 0)]), false), o.c[1], 0.022)
			for i in 6: o.peca(o.curva([V.call(-0.12, -0.32), V.call(-0.22 - i * 0.02, -0.5 - i * 0.055), V.call(-0.36 + i * 0.03, -0.42 - i * 0.075), V.call(-0.26 + i * 0.02, -0.62 - i * 0.035), V.call(-0.08, -0.44)]), -0.36, -0.05)
			o.peca(o.curva([V.call(-0.16, -0.36), V.call(-0.08, -0.18), V.call(0.08, -0.16), V.call(0.18, -0.3), V.call(0.17, -0.5), V.call(0.13, -0.7), V.call(0.05, -0.7), V.call(0.0, -0.5), V.call(-0.1, -0.44)]), -0.16, 0.18)
			o.risco([V.call(-0.08, -0.34), V.call(0.0, -0.26), V.call(0.09, -0.3)], 0.012)
			o.risco([V.call(-0.05, -0.39), V.call(0.02, -0.32), V.call(0.1, -0.36)], 0.012)
			for i in 4: o.peca(Svg.oval(V.call(0.045 + i * 0.03, -0.755 - (0.018 if i in [1, 2] else 0.0)), 0.022, 0.03), 0.02, 0.16)
			o.peca(Svg.reta(PackedVector2Array([V.call(0.135, -0.69), V.call(0.215, -0.655), V.call(0.14, -0.63)])), 0.13, 0.22)
			o.peca(Svg.oval(V.call(0.125, -0.58), 0.02, 0.038), 0.1, 0.15)
			s.pinta(Svg.oval(V.call(0.1, -0.68), 0.011, 0.011), o.c[0])
			s.fecha()
		"dragao":
			var y := o.bloco(0.38, 0.13, Color("14305c"))
			var eixo := PackedVector2Array([V.call(0.16, y), V.call(0.2, y - 0.14), V.call(0.0, y - 0.24), V.call(-0.18, y - 0.36), V.call(-0.05, y - 0.5), V.call(0.14, y - 0.58), V.call(0.08, y - 0.72)])
			o.peca(Svg.fita(eixo, PackedFloat32Array([0.05, 0.09, 0.12, 0.13, 0.12, 0.1, 0.08])), -0.24, 0.24)
			for i in range(1, 6): for k in 3:
				var p := eixo[i].lerp(eixo[i + 1], k / 3.0)
				o.peca(Svg.reta(PackedVector2Array([p + Vector2(-0.03, -0.05), p + Vector2(0.0, -0.105), p + Vector2(0.03, -0.05)])), -0.24, 0.24)
			o.peca(o.curva([V.call(0.03, y - 0.68), V.call(0.04, y - 0.8), V.call(0.12, y - 0.84), V.call(0.2, y - 0.78), V.call(0.31, y - 0.75), V.call(0.3, y - 0.71), V.call(0.2, y - 0.7), V.call(0.29, y - 0.655), V.call(0.18, y - 0.64), V.call(0.08, y - 0.64)]), 0.03, 0.31)
			o.luz([V.call(0.09, y - 0.82), V.call(0.0, y - 0.9), V.call(-0.05, y - 0.9)], 0.018)
			o.luz([V.call(0.28, y - 0.74), V.call(0.36, y - 0.83), V.call(0.33, y - 0.9)], 0.008)
			s.pinta(Svg.oval(V.call(0.16, y - 0.765), 0.014, 0.012), Color("0b1526"))
		"montanha":
			var y := o.bloco(0.36, 0.1, Color("3a2a20"))
			for q in [[-0.13, 0.52, 0.16], [0.12, 0.62, 0.17], [-0.01, 0.8, 0.2]]:
				var a: Vector2 = V.call(q[0], y - q[1])
				s.forma(Svg.reta(PackedVector2Array([a, V.call(q[0] - q[2], y), V.call(q[0], y + 0.015)])), s.linear(a, V.call(q[0], y), [[0.0, Color(1, 1, 1, 0.95)], [1.0, Color(o.c[1], 0.85)]]))
				s.forma(Svg.reta(PackedVector2Array([a, V.call(q[0] + q[2], y), V.call(q[0], y + 0.015)])), s.linear(a, V.call(q[0], y), [[0.0, Color(o.c[3], 0.95)], [1.0, Color(o.c[0], 0.9)]]))
		"cubo":
			var y := o.base(0.34, 0.12, Color("1b1f2b"))
			for q in [[0.0, 0.19, 0.17, 8.0], [0.01, 0.46, 0.13, -14.0], [-0.01, 0.69, 0.095, 20.0]]:
				s.em(Vector2(q[0], y - q[1]), q[2], q[3])
				s.forma(Svg.reta(PackedVector2Array([V.call(0, -1), V.call(0.87, -0.5), V.call(0, 0), V.call(-0.87, -0.5)])), s.linear(V.call(-0.8, -1), V.call(0.8, 0), [[0.0, Color.WHITE], [1.0, o.c[3]]]))
				s.forma(Svg.reta(PackedVector2Array([V.call(-0.87, -0.5), V.call(0, 0), V.call(0, 1), V.call(-0.87, 0.5)])), s.linear(V.call(-0.8, -0.5), V.call(0, 1), [[0.0, o.c[1]], [1.0, o.c[4]]]))
				s.forma(Svg.reta(PackedVector2Array([V.call(0.87, -0.5), V.call(0, 0), V.call(0, 1), V.call(0.87, 0.5)])), s.linear(V.call(0.8, -0.5), V.call(0, 1), [[0.0, o.c[3]], [1.0, o.c[0]]]))
				s.fecha()
		"calice":
			var y := o.base(0.34, 0.1)
			o.peca(o.curva([V.call(-0.15, y), V.call(-0.04, y - 0.06), V.call(-0.03, y - 0.28), V.call(-0.06, y - 0.34), V.call(0.06, y - 0.34), V.call(0.03, y - 0.28), V.call(0.04, y - 0.06), V.call(0.15, y)]), -0.15, 0.15)
			o.peca(o.curva([V.call(-0.24, y - 0.8), V.call(-0.23, y - 0.55), V.call(-0.08, y - 0.34), V.call(0.08, y - 0.34), V.call(0.23, y - 0.55), V.call(0.24, y - 0.8), V.call(0.24, y - 0.8), V.call(-0.24, y - 0.8)]), -0.24, 0.24)
			for l in [-1.0, 1.0]: s.traco(Svg.curva(PackedVector2Array([V.call(l * 0.22, y - 0.72), V.call(l * 0.36, y - 0.74), V.call(l * 0.34, y - 0.55), V.call(l * 0.16, y - 0.46)])), o.c[1], 0.028)
			s.pinta(Svg.oval(V.call(0, y - 0.8), 0.24, 0.045), o.c[4])
			s.traco(Svg.oval(V.call(0, y - 0.8), 0.24, 0.045), o.c[2], 0.014)
			for k in 5: o.risco([V.call(-0.2 + k * 0.1, y - 0.62), V.call(-0.15 + k * 0.075, y - 0.5), V.call(-0.08 + k * 0.04, y - 0.38)], 0.008, 0.45)
		"onda":
			var y := o.base(0.38, 0.12, Color("12304a"))
			for i in 4:
				var k := i * 0.17
				s.em(Vector2(-0.02 + i * 0.02, y - k), 1.0 - i * 0.17)
				o.peca(o.curva([V.call(-0.3, 0.02), V.call(-0.2, -0.16), V.call(0.02, -0.34), V.call(0.25, -0.3), V.call(0.32, -0.15), V.call(0.24, -0.1), V.call(0.22, -0.2), V.call(0.1, -0.2), V.call(0.06, -0.06), V.call(0.14, 0.02)]), -0.3, 0.32)
				o.luz([V.call(-0.24, -0.06), V.call(-0.1, -0.24), V.call(0.1, -0.31), V.call(0.24, -0.27)], 0.012, 0.8)
				s.fecha()
		"torre":
			var y := o.bloco(0.34, 0.1, Color("1b1730"))
			for q in [[-0.14, 0.5, 0.1], [0.13, 0.62, 0.11], [-0.01, 0.86, 0.13]]:
				o.peca(Svg.ret(q[0] - q[2] * 0.5, y - q[1], q[2], q[1]), q[0] - q[2] * 0.5, q[0] + q[2] * 0.5)
				for i in int(q[1] / 0.06): o.risco([V.call(q[0] - q[2] * 0.42, y - q[1] + 0.05 + i * 0.06), V.call(q[0] + q[2] * 0.42, y - q[1] + 0.05 + i * 0.06)], 0.008, 0.4)
			s.traco(Svg.reta(PackedVector2Array([V.call(-0.01, y - 0.86), V.call(-0.01, y - 0.93)]), false), o.c[2], 0.014)
		"roda":
			var y := o.bloco(0.34, 0.14, Color("1b1a1e"))
			var c := Vector2(0, y - 0.38)
			o.peca(Svg.oval(c, 0.31, 0.31), -0.31, 0.31)
			for i in 5: s.pinta(Svg.oval(c + Vector2.from_angle(TAU * i / 5.0 - PI / 2) * 0.17, 0.068, 0.068), Color("14161c"))
			s.pinta(Svg.oval(c, 0.035, 0.035), Color("14161c"))
			s.traco(Svg.oval(c, 0.29, 0.29), Color(o.c[2], 0.6), 0.01)
		"fita":
			var y := o.base(0.34, 0.12)
			var eixo := PackedVector2Array()
			for i in 30:
				var t := i / 29.0
				eixo.append(V.call(sin(t * 9.0) * 0.17 * (1.0 - t * 0.35), y - t * 0.8))
			o.peca(Svg.fita(eixo, PackedFloat32Array([0.13, 0.12, 0.11, 0.09, 0.07])), -0.24, 0.24)
			for i in range(1, 29):
				var n := (eixo[mini(i + 1, 29)] - eixo[i - 1]).normalized().orthogonal()
				for l in [-1.0, 1.0]: s.pinta(Svg.oval(eixo[i] + n * l * lerpf(0.046, 0.024, i / 29.0), 0.008, 0.008), o.c[0])
			o.peca(Svg.oval(V.call(eixo[29].x, y - 0.86), 0.06, 0.06), eixo[29].x - 0.06, eixo[29].x + 0.06)
		_: desenha(s, "estrela", metal)


static func _cavalo(o: Oficina, pos: Vector2, k: float) -> void:
	var s := o.s
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	s.em(pos, k)
	o.peca(o.curva([V.call(-0.2, -0.36), V.call(-0.34, -0.36), V.call(-0.35, -0.18), V.call(-0.3, -0.08), V.call(-0.27, -0.22), V.call(-0.17, -0.28)]), -0.36, -0.16)
	for q in [[-0.17, 0.0], [-0.08, 0.05]]: o.peca(o.curva([V.call(q[0] - 0.02, -0.3), V.call(q[0] - 0.05, -0.16), V.call(q[0] - 0.02 + q[1], -0.08), V.call(q[0] - 0.03 + q[1], 0), V.call(q[0] + 0.05 + q[1], 0), V.call(q[0] + 0.03 + q[1], -0.08), V.call(q[0] + 0.05, -0.18), V.call(q[0] + 0.1, -0.28)]), -0.22, 0.05)
	o.peca(o.curva([V.call(-0.23, -0.32), V.call(-0.18, -0.44), V.call(-0.04, -0.46), V.call(0.08, -0.56), V.call(0.18, -0.52), V.call(0.18, -0.38), V.call(0.06, -0.26), V.call(-0.1, -0.22), V.call(-0.2, -0.22)]), -0.23, 0.2)
	for q in [[0.14, -0.42, 0.3, -0.42, 0.27, -0.27], [0.12, -0.36, 0.24, -0.31, 0.18, -0.18]]: o.peca(Svg.fita(PackedVector2Array([V.call(q[0], q[1]), V.call(q[2], q[3]), V.call(q[4], q[5])]), PackedFloat32Array([0.07, 0.045, 0.035])), 0.1, 0.32)
	o.peca(o.curva([V.call(0.05, -0.5), V.call(0.07, -0.66), V.call(0.13, -0.79), V.call(0.17, -0.8), V.call(0.24, -0.75), V.call(0.33, -0.66), V.call(0.3, -0.61), V.call(0.22, -0.64), V.call(0.18, -0.6), V.call(0.2, -0.46)]), 0.04, 0.33)
	for i in 5: o.peca(o.curva([V.call(0.13 - i * 0.022, -0.8 + i * 0.065), V.call(0.03 - i * 0.022, -0.78 + i * 0.065), V.call(0.0 - i * 0.02, -0.68 + i * 0.06), V.call(0.08 - i * 0.012, -0.7 + i * 0.062)]), -0.1, 0.15)
	s.pinta(Svg.oval(V.call(0.205, -0.715), 0.011, 0.012), o.c[0])
	s.fecha()
