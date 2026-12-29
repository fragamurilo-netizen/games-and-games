extends RefCounted
## Palácio de bairro visto do palco. As fileiras nascem em perspectiva com corredor central.
## Tudo no sistema de coordenadas de Quadro. As miniaturas usam o mesmo negativo.
const BREU := Color("100e17")
const OURO := Color("e1a25c")
const LUZ := Color("ffe1a2")


static func luz(s: Svg, p: Vector2, raio: float) -> void:
	s.borrao(p, raio * 6, raio * 7, Color(1.0, 0.43, 0.12, 0.48))
	s.borrao(p, raio * 2.3, raio * 2.8, Color(1.0, 0.68, 0.3, 0.76))
	s.pinta(Svg.oval(p, raio, raio * 1.3), LUZ)


static func sala(s: Svg) -> void:
	s.forma(Svg.ret(-0.1, 0.8, 2.2, 1.4), s.radial(Vector2(1, 1.3), 1.08, [[0, Color("4e4b4d")], [0.54, Color("302333")], [1, BREU]]))
	for lado in [1, -1]:
		s.em(Vector2(0.0 if lado == 1 else 2.0, 0), 1, 0, lado == -1)
		for i in 8:
			var k := 1.0 - pow(0.81, i)
			var x := k * 0.86 - 0.03
			var y := 1.005 + 0.27 * k
			var h := 0.86 - 0.51 * k
			var w := 0.165 * (1 - k)
			s.forma(Svg.ret(x, y, w, h, w * 0.3), s.linear(Vector2(x, y), Vector2(x + w, y), [[0, Color("180e13")], [0.27, Color("8d3830")], [0.74, Color("542224")], [1, BREU]]))
			s.pinta(Svg.ret(x + w * 0.16, y + w * 0.19, w * 0.64, h, w * 0.18), Color("311d28"))
			s.pinta(Svg.ret(x + w * 0.46, y + h * 0.26, w * 0.12, h * 0.25), OURO.darkened(0.5))
			luz(s, Vector2(x + w * 0.5, y + h * 0.27), w * 0.081)
		s.fecha()
	# Balcão, molduras de latão e cabine ao fundo
	for i in 6:
		var y := 1.12 + 0.016 * i
		var arco := Svg.curva(PackedVector2Array([Vector2(-0.1, y - 0.27), Vector2(0.48, y - 0.025), Vector2(1, y), Vector2(1.52, y - 0.025), Vector2(2.1, y - 0.27)]))
		s.traco(arco, OURO.darkened(0.35) if i in [1, 4] else Color("241521"), 0.009 if i in [1, 4] else 0.025)
	for i in 33:
		var x := (i - 16) * 0.052
		luz(s, Vector2(1.0 + x, 1.225 - 0.18 * x * x), 0.0044)
	s.pinta(Svg.ret(0.7, 1.31, 0.6, 0.19, 0.025), BREU)
	for i in 5:
		s.pinta(Svg.ret(0.749 + i * 0.106, 1.344, 0.078, 0.061, 0.006), Color("7e5238"))
	var o := Vector2(1, 1.373)
	s.borrao(o, 0.42, 0.28, Color(0.42, 0.75, 1.0, 0.52))
	s.borrao(o, 0.19, 0.15, Color(0.92, 1, 1, 0.8))
	s.pinta(Svg.oval(o, 0.029, 0.022), Color("fffced"))
	s.forma(Svg.reta(PackedVector2Array([o, Vector2(0.02, 1.72), Vector2(0.02, 0.9)])), s.linear(o, Vector2(0.01, 1.28), [[0, Color(0.87, 0.94, 1, 0.25)], [1, Color(0.69, 0.76, 1, 0.01)]]))
	for j in 9:
		var k := pow(j / 8.0, 1.7)
		var w := 0.055 + 0.103 * k
		var y := 1.477 + 0.29 * k
		for i in range(-19, 20):
			if i == 0: continue
			var x := 1 + (float(i) + signf(i) * 0.24) * w
			if x < -0.15 or x > 2.15: continue
			var f := y - 0.042 * (x - 1) * (x - 1)
			var red := Color("812831").darkened(0.42 * (1 - k) + 0.14 * absf(x - 1))
			s.pinta(Svg.ret(x - w * 0.46, f, w * 0.92, w * 0.86, w * 0.24), red)
			s.pinta(Svg.ret(x - w * 0.46, f + w * 0.12, w * 0.92, w, w * 0.19), red.darkened(0.56))
			s.pinta(Svg.ret(x - w * 0.43, f + 0.04 * w, w * 0.72, w * 0.03), Color(1, 0.48, 0.29, 0.38))
	s.pinta(Svg.ret(0, 1.867, 2.0, 0.2), BREU)
	for j in 54:
		var x := (j - 27.0) * 0.057
		s.traco(Svg.reta(PackedVector2Array([Vector2(1 + x, 1.868), Vector2(1 + x * 1.5, 2.08)]), false), Color("2c2121"), 0.003)
	s.borrao(Vector2(1, 1.931), 0.56, 0.061, Color(1, 0.68, 0.42, 0.32))


## A lembrança na história é outra cena vetorial da própria película, com intérprete inventada.
static func lembranca(s: Svg, pessoa: Dictionary) -> void:
	s.em(Vector2(1.0, 1.46), 1.0, -3.0)
	s.pinta(Svg.ret(-1.21, -0.43, 2.42, 0.86), Color("211917"))
	for l in [-1, 1]:
		for i in range(-16, 17):
			s.pinta(Svg.ret(i * 0.079 - 0.024, 0.37 * l - 0.021, 0.048, 0.042, 0.005), Color("dfbf91"))
	var reg := Svg.ret(-0.65, -0.31, 1.30, 0.62)
	s.recorta(reg)
	s.forma(reg, s.radial(Vector2(-0.36, -0.21), 0.99, [[0, Color("ffefbc")], [0.84, Color("b4946a")], [1, Color("5f4a38")]]))
	for i in 14:
		s.pinta(Svg.oval(Vector2(-0.61 + i * 0.101, 0.125 + 0.045 * sin(i * 1.9)), 0.15, 0.09), Color("715943"))
	s.pinta(Svg.ret(-0.66, 0.14, 1.34, 0.33), Color("eac899"))
	var r := RandomNumberGenerator.new()
	r.seed = hash([pessoa.get("semente", 11), "operadora"])
	var f := Fisico.sortear(r, {"fem": 1.0, "pele": pessoa.get("pele", 0.42), "cabelo": "longo_ondas", "cor": "castanho_escuro"})
	if pessoa:
		for k in ["olho_giro", "labio_sup", "mandibula", "nariz_larg", "olhos"]: f[k] = pessoa[k]
	s.em(Vector2(0.147, -0.039), 0.181)
	var corpo := Corpo.new(s, f, {"idade": 32, "roupa": "blazer", "cores": {"c1": "694538"}, "vira": -12, "expr": "sorriso"})
	corpo.busto()
	s.fecha()
	s.em(Vector2(-0.243, 0.014), 0.49)
	Motivos.desenha(s, "camera", BREU, Color("48342b"), Color("a27c57"))
	s.fecha()
	s.pinta(reg, Color(0.82, 0.52, 0.25, 0.16))
	s.fecha(2)


static func pista(s: Svg) -> void:
	# Duas tiras de 35 mm e um remendo diagonal sobre a mesa de luz.
	s.em(Vector2(1, 1.45), 1.0, -14)
	s.pinta(Svg.ret(-1.3, -0.22, 2.6, 0.44), Color("352218"))
	for i in range(-17, 18):
		for l in [-1, 1]:
			s.pinta(Svg.ret(i * 0.065, 0.176 * l - 0.019, 0.046, 0.038, 0.006), Color("eddaab"))
	for i in range(-4, 4):
		var x := i * 0.387 + 0.04
		s.pinta(Svg.ret(x, -0.14, 0.364, 0.28), Color("ac683b"))
		s.pinta(Svg.oval(Vector2(x + 0.15, -0.028), 0.062, 0.072), Color("4a281e"))
		s.pinta(Svg.oval(Vector2(x + 0.15, 0.108), 0.122, 0.066), Color("4a281e"))
	s.traco(Svg.reta(PackedVector2Array([Vector2(-0.095, -0.24), Vector2(0.1, 0.24)]), false), Color(1, 0.9, 0.6, 0.63), 0.048)
	s.traco(Svg.reta(PackedVector2Array([Vector2(-0.095, -0.24), Vector2(0.1, 0.24)]), false), Color("311813"), 0.008)
	s.fecha()
