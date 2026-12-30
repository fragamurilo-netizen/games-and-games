class_name Marcas
extends RefCounted
## O que a pessoa escolhe para si: cicatriz, vitiligo, pintas, tatuagem, maquiagem, piercing, colar, lenço, fone.
## Cada campo mora na ficha física. Ficha sem o campo sai igual a antes.

const CICATRIZES := {"": "Sem", "sobrancelha": "Na sobrancelha", "olho": "Cruzando o olho", "bochecha": "Na bochecha", "nariz": "No nariz", "labio": "No lábio", "queixo": "No queixo", "testa": "Na testa"}
const TATU_ROSTO := {"": "Sem", "gota": "Gota", "estrela": "Estrelas", "raio": "Raio", "coracao": "Coração", "pontos": "Três pontos", "folha": "Ramo na têmpora", "lua": "Lua"}
const TATU_PESCOCO := {"": "Sem", "rosa": "Rosa", "flor": "Flores", "folha": "Ramos", "estrela": "Constelação", "geometrica": "Geométrica", "onda": "Ondas", "passaro": "Pássaros", "claquete": "Rolo de filme"}
const PIERCINGS := {"": "Sem", "narina": "Ponto no nariz", "argola": "Argola no nariz", "septo": "Septo", "sobrancelha": "Sobrancelha", "labio": "Lábio", "orelha": "Várias na orelha"}
const COLARES := {"": "Sem", "corrente": "Corrente fina", "grossa": "Corrente grossa", "perolas": "Pérolas", "pingente": "Pingente", "gargantilha": "Gargantilha", "medalha": "Medalha", "contas": "Contas coloridas"}
const ADERECOS := {"": "Sem", "fone": "Fone de estúdio", "visor": "Visor de direção no pescoço", "lenco": "Lenço no pescoço", "cachecol": "Cachecol", "cronometro": "Cronômetro no pescoço", "cracha": "Crachá do set", "lapis": "Lápis na orelha"}
const OCULOS := {"": "Sem", "redondo": "Redondo", "quadrado": "Quadrado", "fino": "Fino", "tartaruga": "Tartaruga", "gatinho": "Gatinho", "sobrancelha": "Armação só em cima", "hexagonal": "Hexagonal",
	"grande": "Grande", "meia_lua": "Meia-lua, de leitura", "escuro": "Escuro", "aviador": "Aviador", "esportivo": "Esportivo"}
const CHAPEUS := {"": "Sem", "fedora": "Fedora", "palha": "Palheta", "coco": "Coco", "cartola": "Cartola", "cowboy": "Vaqueiro", "bone": "Boné", "gorro": "Gorro", "quepe": "Quepe", "capitao": "Quepe de comandante",
	"turbante": "Turbante", "hijab": "Hijab", "capuz": "Capuz", "tiara": "Tiara", "coroa": "Coroa de cena", "elmo": "Elmo de cena", "capacete_mil": "Capacete de cena", "capacete_esp": "Capacete espacial de cena"}
const BARBAS := {"": "Sem", "rala": "Por fazer", "curta": "Curta", "cheia": "Cheia", "longa": "Longa", "cavanhaque": "Cavanhaque", "ancora": "Âncora", "costeleta": "Costeletas", "bigode": "Bigode",
	"bigodinho": "Bigodinho", "guidao": "Bigode guidão", "morsa": "Bigode morsa"}
const METAIS := {"ouro": "e3bd55", "prata": "d5dde4", "rose": "dea38c", "preto": "2b2c31"}


# ---------------------------------------------------------------- por baixo do cabelo

static func rosto(r: Rosto) -> void:
	var p := r.p
	if float(p.get("vitiligo", 0.0)) > 0.02: _vitiligo(r, float(p.vitiligo))
	if float(p.get("blush", 0.0)) > 0.02:
		for l in [-1.0, 1.0]: r.s.borrao(r.pos(0.4 * l, 0.24), 0.2, 0.11, Color(Color(p.get("blush_cor", "d4596a")), 0.42 * float(p.blush)), -24.0 * l)
	if float(p.get("iluminador", 0.0)) > 0.02:
		for l in [-1.0, 1.0]: r.s.borrao(r.pos(0.42 * l, 0.13), 0.13, 0.045, Color(1.0, 0.94, 0.82, 0.6 * float(p.iluminador)), -28.0 * l)
	if float(p.get("covinha", 0.0)) > 0.02:
		var k := float(p.covinha) * clampf(0.35 + float(r.ex.get("sorriso", 0.0)), 0.2, 1.2)
		for l in [-1.0, 1.0]:
			var q := r.pos(0.36 * l, r.boca_y - 0.06)
			r.s.borrao(q, 0.034, 0.062, r.sombra(1.0, 0.62 * k), 14.0 * l)
			r.s.borrao(q + Vector2(0.03 * l, 0.0), 0.024, 0.055, Color(1, 0.93, 0.85, 0.22 * k), 14.0 * l)
	for i in int(p.get("pintas", 0)): _pinta(r, i)
	if float(p.get("delineado", 0.0)) > 0.02: _delineado(r, float(p.delineado))
	_cicatriz(r, str(p.get("cicatriz", "")))
	_tatuagem(r, str(p.get("tatu_rosto", "")))
	_piercing(r, str(p.get("piercing", "")))


static func _metal(p: Dictionary) -> Color:
	return Color(METAIS.get(p.get("metal", "ouro"), "e3bd55"))


## Manchas claras em volta dos olhos, da boca e nas têmporas, com bordas irregulares e simetria quase igual.
static func _vitiligo(r: Rosto, k: float) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = int(r.p.semente) + 31
	var claro := Color("f6dccb").lerp(r.pele, 0.12)
	r.s.recorta(Svg.curva(r.contorno(), true))
	for c in [[r.olho_x + 0.02, 0.03, 0.26, 0.2], [0.17, r.boca_y + 0.05, 0.2, 0.17], [0.52, -0.42, 0.16, 0.22], [0.12, 0.9, 0.16, 0.1], [0.48, 0.42, 0.12, 0.16], [0.02, -0.5, 0.14, 0.12]]:
		for l in [-1.0, 1.0]:
			if g.randf() > 0.4 + k * 0.7: continue
			var pts := PackedVector2Array()
			for i in 13:
				var a := TAU * i / 13.0
				var raio := (0.5 + 0.55 * k) * g.randf_range(0.72, 1.16)
				pts.append(r.pos(l * float(c[0]) + cos(a) * float(c[2]) * raio, float(c[1]) + sin(a) * float(c[3]) * raio))
			var d := Svg.curva(pts, true)
			r.s.pinta(d, Color(claro, 0.8))
			r.s.suave(d, Color(claro, 0.35), 0.03, 3)
	# o volume do rosto volta por cima das manchas
	r.s.borrao(r.pos(-0.5 * r.luz, 0.3), 0.24, 0.6, r.sombra(0.8, 0.28))
	r.s.borrao(r.pos(0.0, r.nariz_y + 0.05), 0.12, 0.04, r.sombra(0.9, 0.35))
	r.s.fecha()


static func _pinta(r: Rosto, i: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = int(r.p.semente) % 9973 * 100 + i
	var x := g.randf_range(-0.5, 0.5)
	var y := g.randf_range(0.12, 0.84) if i % 4 else g.randf_range(-0.5, -0.3)
	if absf(x) < 0.24 and absf(y - r.boca_y) < 0.1: y += 0.2
	var t := g.randf_range(0.009, 0.0165)
	var q := r.pos(x, y)
	r.s.borrao(q, t * 1.8, t * 1.7, r.sombra(1.0, 0.35))
	r.s.pinta(Svg.oval(q, t, t * 0.92), Color(0.2, 0.1, 0.07, 0.82))


static func _delineado(r: Rosto, k: float) -> void:
	var c := Color(r.p.get("delineado_cor", "15100f"))
	for l in [-1.0, 1.0]:
		var x := r.olho_x
		var pts := r.linha([[l * (x - 0.1), -0.042], [l * x, -0.072], [l * (x + 0.09), -0.05], [l * (x + 0.155), 0.0], [l * (x + 0.17 + 0.08 * k), -0.035 - 0.05 * k]])
		r.s.pinta(Svg.fita(pts, PackedFloat32Array([0.003, 0.012 + 0.016 * k, 0.016 + 0.02 * k, 0.02 + 0.018 * k, 0.002])), Color(c, 0.92))


static func _cicatriz(r: Rosto, qual: String) -> void:
	var v: Array = {"sobrancelha": [[0.36, -0.3], [0.375, -0.2], [0.365, -0.1]], "olho": [[0.3, -0.36], [0.33, -0.18], [0.31, 0.14], [0.36, 0.36]], "bochecha": [[0.24, 0.3], [0.36, 0.36], [0.5, 0.34]],
		"nariz": [[-0.09, 0.1], [0.0, 0.14], [0.11, 0.12]], "labio": [[0.1, r.boca_y - 0.12], [0.085, r.boca_y - 0.05], [0.1, r.boca_y + 0.03]], "queixo": [[-0.06, 0.8], [0.04, 0.86], [0.13, 0.85]], "testa": [[-0.32, -0.46], [-0.18, -0.4], [-0.04, -0.44]]}.get(qual, [])
	if v.is_empty(): return
	var pts := r.linha(v, 0.03 if qual == "nariz" else 0.0)
	var d := Svg.curva(pts)
	r.s.suave(d, r.sombra(0.8, 0.35), 0.035, 3)
	r.s.traco(d, Color(r.pele.lerp(Color("e9a7a0"), 0.4).lightened(0.18), 0.95), 0.02)
	r.s.traco(d, Color(1, 0.96, 0.93, 0.5), 0.007)
	if qual in ["bochecha", "testa", "olho"]:   # marcas de ponto
		for i in 4:
			var a := pts[0].lerp(pts[-1], (i + 0.7) / 4.4)
			var n := (pts[-1] - pts[0]).normalized().orthogonal() * 0.026
			r.s.traco(Svg.reta(PackedVector2Array([a - n, a + n]), false), r.sombra(0.7, 0.35), 0.008)


static func _tinta(r: Rosto) -> Color:
	return Color(Color(r.p.get("tatu_cor", "20303c")).lerp(r.pele, 0.16), 0.84)


static func _simbolo(s: Svg, nome: String, em: Vector2, tam: float, c: Color, giro := 0.0) -> void:
	s.em(em, tam, giro)
	Motivos.desenha(s, nome, c, Color(c, 0.55), Color(c, 0.3))
	s.fecha()


static func _tatuagem(r: Rosto, qual: String) -> void:
	if qual == "": return
	var c := _tinta(r)
	var x := r.olho_x + 0.13
	match qual:
		"gota": r.s.pinta(Svg.curva(PackedVector2Array([r.pos(x, 0.13), r.pos(x + 0.026, 0.19), r.pos(x, 0.215), r.pos(x - 0.026, 0.19)]), true), c)
		"pontos": for i in 3: r.s.pinta(Svg.oval(r.pos(x + [-0.03, 0.03, 0.0][i], 0.15 + [0.03, 0.03, 0.0][i] * 1.4), 0.011, 0.011), c)
		"estrela": for i in 3: _simbolo(r.s, "estrela", r.pos(0.49 + [0.0, 0.03, -0.02][i], -0.12 + 0.12 * i), [0.1, 0.075, 0.055][i], c, 14.0 * i)
		"folha":
			var h := r.linha([[0.46, -0.34], [0.53, -0.2], [0.52, -0.04], [0.55, 0.12]])
			r.s.traco(Svg.curva(h), c, 0.011)
			for i in 7:
				var a := h[0].lerp(h[-1], (i + 0.5) / 7.0) + Vector2(0.018 * sin(i), 0)
				var l := -1.0 if i % 2 else 1.0
				r.s.pinta(Svg.curva(PackedVector2Array([a, a + Vector2(0.035 * l, -0.03), a + Vector2(0.06 * l, -0.015), a + Vector2(0.03 * l, 0.008)]), true), c)
		_: _simbolo(r.s, {"raio": "raio", "coracao": "coracao", "lua": "lua"}.get(qual, "estrela"), r.pos(x + 0.05, 0.17), 0.13, c)


static func _piercing(r: Rosto, qual: String) -> void:
	if qual == "": return
	var c := _metal(r.p)
	var bola := func(q: Vector2, t: float) -> void:
		r.s.borrao(q + Vector2(0.004, 0.008), t * 1.5, t * 1.4, r.sombra(1.1, 0.5))
		r.s.pinta(Svg.oval(q, t, t), c.darkened(0.12))
		r.s.pinta(Svg.oval(q - Vector2(t, t) * 0.3, t * 0.42, t * 0.42), Color(1, 1, 1, 0.9))
	var y := r.nariz_y
	var w := r.nariz_w
	match qual:
		"narina": bola.call(r.pos(w * 0.86, y - 0.05, 0.08), 0.015)
		"argola": r.s.traco(Svg.oval(r.pos(w * 0.82, y - 0.012, 0.09), 0.03, 0.036), c, 0.011)
		"septo": r.s.traco(Svg.curva(PackedVector2Array([r.pos(-0.032, y + 0.012, 0.14), r.pos(-0.045, y + 0.055, 0.13), r.pos(0, y + 0.082, 0.13), r.pos(0.045, y + 0.055, 0.13), r.pos(0.032, y + 0.012, 0.14)])), c, 0.014)
		"sobrancelha":
			bola.call(r.pos(0.44, -0.24), 0.014)
			bola.call(r.pos(0.45, -0.155), 0.014)
		"labio": bola.call(r.pos(0.085, r.boca_y + 0.11, 0.03), 0.015)


# ---------------------------------------------------------------- pescoço e colo

static func pescoco(c: Corpo) -> void:
	var qual: String = c.p.get("tatu_pescoco", "")
	if qual == "": return
	var s := c.s
	var t := _tinta(c.r)
	var x := c.pc
	var sx := c.r.sy * 0.18
	match qual:
		"rosa": _simbolo(s, "rosa", Vector2(x * 0.46 + sx, 1.4), 0.4, t, 12)
		"flor":
			for i in 4: _simbolo(s, "flor", Vector2(x * 0.62 + sx - i * 0.1, 1.02 + i * 0.17), 0.24 - i * 0.02, t, i * 31.0)
		"folha":
			for l in [-1.0, 1.0]:
				var h := PackedVector2Array([Vector2(l * x * 0.8 + sx, 0.92), Vector2(l * x * 0.62 + sx, 1.16), Vector2(l * x * 0.8, 1.4), Vector2(l * (x + 0.28), 1.68)])
				s.traco(Svg.curva(h), t, 0.018)
				for i in 8:
					var a := h[0].lerp(h[1], i / 3.0) if i < 3 else h[1].lerp(h[3], (i - 3) / 5.0)
					s.pinta(Svg.curva(PackedVector2Array([a, a + Vector2(-0.06 * l, -0.06), a + Vector2(-0.12 * l, -0.03), a + Vector2(-0.05 * l, 0.015)]), true), t)
		"estrela":
			var g := RandomNumberGenerator.new()
			g.seed = 9
			var ant := Vector2.ZERO
			for i in 7:
				var q := Vector2(sx + lerpf(-x * 0.7, x * 0.75, i / 6.0), 1.12 + g.randf_range(-0.14, 0.2))
				if i: s.traco(Svg.reta(PackedVector2Array([ant, q]), false), Color(t, 0.45), 0.008)
				_simbolo(s, "estrela", q, g.randf_range(0.06, 0.12), t)
				ant = q
		"geometrica":
			for i in 3: s.traco(Svg.reta(PackedVector2Array([Vector2(-x + sx, 1.04 + i * 0.09), Vector2(sx, 1.15 + i * 0.09), Vector2(x + sx, 1.04 + i * 0.09)]), false), t, 0.026 - i * 0.006)
			for i in 5: s.pinta(Svg.oval(Vector2(sx + (i - 2) * 0.1, 1.44 - absf(i - 2) * 0.03), 0.017, 0.017), t)
		"onda":
			for i in 3:
				var h := PackedVector2Array()
				for k in 9: h.append(Vector2(lerpf(-x, x, k / 8.0) + sx, 1.06 + i * 0.12 + 0.04 * (1 if k % 2 else -1)))
				s.traco(Svg.curva(h), t, 0.02)
		"passaro":
			for i in 5:
				var q := Vector2(lerpf(x * 0.75, -x * 0.3, i / 4.0) + sx, 1.0 + i * 0.1)
				var k := 0.1 - i * 0.008
				s.traco(Svg.curva(PackedVector2Array([q + Vector2(-k, -k * 0.5), q + Vector2(-k * 0.4, -k * 0.55), q, q + Vector2(k * 0.4, -k * 0.55), q + Vector2(k, -k * 0.5)])), t, 0.019)
		"claquete": _simbolo(s, "rolo", Vector2(x * 0.38 + sx, 1.2), 0.42, t)


## Por cima da roupa: colares e o que fica pendurado no pescoço.
static func colo(c: Corpo) -> void:
	var p := c.p
	var s := c.s
	var cor := _metal(p)
	var x := c.pc * 1.06
	var arco := func(larg: float, fundo: float) -> PackedVector2Array: return PackedVector2Array([Vector2(-larg, 1.4), Vector2(-larg * 0.86, lerpf(1.4, fundo, 0.55)), Vector2(-larg * 0.42, lerpf(1.4, fundo, 0.92)), Vector2(0, fundo), Vector2(larg * 0.42, lerpf(1.4, fundo, 0.92)), Vector2(larg * 0.86, lerpf(1.4, fundo, 0.55)), Vector2(larg, 1.4)])
	var fio := func(h: PackedVector2Array, k: Color, g: float) -> void:
		s.traco(Svg.curva(h), Color(0, 0, 0, 0.28), g * 1.5)
		s.traco(Svg.curva(h), k, g)
		s.traco(Svg.curva(h), Color(1, 1, 1, 0.35), g * 0.3)
	var contas := func(h: PackedVector2Array, n: int, t: float, cores: Array) -> void:
		for i in n:
			var u := i / float(n - 1) * (h.size() - 1)
			var q := h[int(u)].lerp(h[mini(int(u) + 1, h.size() - 1)], u - int(u))
			var k: Color = cores[i % cores.size()]
			s.forma(Svg.oval(q, t, t), s.radial(q - Vector2(t, t) * 0.35, t * 1.5, [[0.0, k.lightened(0.55)], [0.5, k], [1.0, k.darkened(0.45)]]))
	match str(p.get("colar", "")):
		"corrente": fio.call(arco.call(x + 0.16, 2.12), cor, 0.022)
		"grossa": contas.call(arco.call(x + 0.24, 2.2), 44, 0.034, [cor, cor.darkened(0.34)])
		"perolas": contas.call(arco.call(x + 0.1, 1.86), 23, 0.052, [Color("efe6da")])
		"contas": contas.call(arco.call(x + 0.2, 2.24), 27, 0.05, [Color("c84a3a"), Color("e0a83c"), Color("2f8a7c"), Color("f0e6d0"), Color("35588f")])
		"gargantilha":
			var h := PackedVector2Array([Vector2(-c.pc, 1.24), Vector2(-c.pc * 0.5, 1.33), Vector2(0, 1.36), Vector2(c.pc * 0.5, 1.33), Vector2(c.pc, 1.24)])
			s.traco(Svg.curva(h), Color("17171b"), 0.085)
			s.pinta(Svg.oval(Vector2(0, 1.38), 0.035, 0.035), cor)
		"pingente", "medalha":
			fio.call(arco.call(x + 0.17, 2.14), cor, 0.02)
			var q := Vector2(0, 2.24)
			if p.colar == "medalha":
				s.forma(Svg.oval(q, 0.12, 0.12), s.radial(q - Vector2(0.04, 0.05), 0.17, [[0.0, cor.lightened(0.5)], [0.6, cor], [1.0, cor.darkened(0.4)]]))
				s.traco(Svg.oval(q, 0.085, 0.085), cor.darkened(0.35), 0.012)
			else:
				var k := Color(p.get("pedra", "2f7fa6"))
				s.forma(Svg.curva(PackedVector2Array([q + Vector2(0, -0.11), q + Vector2(0.075, 0.03), q + Vector2(0, 0.13), q + Vector2(-0.075, 0.03)]), true), s.linear(q - Vector2(0.07, 0.1), q + Vector2(0.07, 0.12), [[0.0, k.lightened(0.5)], [0.5, k], [1.0, k.darkened(0.5)]]))
				s.pinta(Svg.oval(q + Vector2(-0.02, -0.01), 0.016, 0.028), Color(1, 1, 1, 0.8))
	var pano := Color(p.get("adereco_cor", "a83240"))
	match str(p.get("adereco", "")):
		"lenco", "cachecol":
			var gr: bool = p.adereco == "cachecol"
			var alto := 1.12 if gr else 1.26
			var d := Svg.curva(PackedVector2Array([Vector2(-x - 0.12, alto + 0.12), Vector2(-x * 0.6, alto + 0.05), Vector2(0, alto + 0.17), Vector2(x * 0.6, alto + 0.05), Vector2(x + 0.12, alto + 0.12), Vector2(x + (0.4 if gr else 0.2), alto + 0.42), Vector2(x * 0.5, alto + 0.64), Vector2(0, alto + (0.76 if gr else 0.68)), Vector2(-x * 0.5, alto + 0.64), Vector2(-x - (0.4 if gr else 0.2), alto + 0.42)]), true)
			if gr:
				var cai := PackedVector2Array([Vector2(0.14, 1.7), Vector2(0.52, 1.66), Vector2(0.6, 2.9), Vector2(0.16, 2.95)])
				s.forma(Svg.curva(cai, true), s.linear(Vector2(0.1, 0), Vector2(0.6, 0), [[0.0, pano.darkened(0.3)], [0.4, pano], [1.0, pano.darkened(0.2)]]))
				for i in 3: s.pinta(Svg.ret(0.14, 2.3 + i * 0.16, 0.45, 0.05), Color(pano.lightened(0.45), 0.7))
			s.forma(d, s.linear(Vector2(-x, alto), Vector2(x, alto + 0.6), [[0.0, pano.lightened(0.16)], [0.5, pano], [1.0, pano.darkened(0.38)]]))
			s.recorta(d)
			for i in 6:
				var y := alto + 0.16 + i * 0.1
				s.suave(Svg.curva(PackedVector2Array([Vector2(-x - 0.3, y - 0.04), Vector2(-0.1, y + 0.14), Vector2(x + 0.3, y - 0.1 + 0.04 * (i % 3))])), Color(pano.darkened(0.55), 0.4), 0.04, 3)
			if not gr: for i in 26: s.pinta(Svg.oval(Vector2(fposmod(i * 0.377, 1.5) - 0.75, alto + 0.12 + fposmod(i * 0.213, 0.6)), 0.018, 0.018), Color(1, 0.96, 0.86, 0.75))
			s.fecha()
			if not gr:
				for l in [-1.0, 1.0]: s.pinta(Svg.curva(PackedVector2Array([Vector2(0.06 * l, 1.88), Vector2(0.26 * l, 2.0), Vector2(0.34 * l, 2.28), Vector2(0.1 * l, 2.1)]), true), pano.darkened(0.08 if l < 0 else 0.24))
				s.pinta(Svg.oval(Vector2(0, 1.92), 0.095, 0.08), pano.darkened(0.2))
		"visor", "cronometro", "cracha":
			var h: PackedVector2Array = arco.call(x + 0.26, 2.55)
			s.traco(Svg.curva(h), Color(0, 0, 0, 0.3), 0.06)
			s.traco(Svg.curva(h), pano if p.adereco == "cracha" else Color("1d1d21"), 0.042)
			match str(p.adereco):
				"visor":
					s.forma(Svg.ret(-0.2, 2.5, 0.4, 0.3, 0.06), s.linear(Vector2(-0.2, 0), Vector2(0.2, 0), [[0.0, Color("5a5d63")], [0.35, Color("2a2b2f")], [1.0, Color("101114")]]))
					s.forma(Svg.oval(Vector2(0, 2.66), 0.13, 0.13), s.radial(Vector2(-0.04, 2.61), 0.17, [[0.0, Color("8fb9d8")], [0.45, Color("26445e")], [1.0, Color("0a0d12")]]))
					s.traco(Svg.oval(Vector2(0, 2.66), 0.135, 0.135), Color("c9a44c"), 0.018)
				"cronometro":
					s.pinta(Svg.ret(-0.035, 2.5, 0.07, 0.09, 0.02), cor)
					s.forma(Svg.oval(Vector2(0, 2.72), 0.16, 0.16), s.radial(Vector2(-0.05, 2.66), 0.24, [[0.0, cor.lightened(0.4)], [1.0, cor.darkened(0.35)]]))
					s.pinta(Svg.oval(Vector2(0, 2.72), 0.12, 0.12), Color("f7f3ea"))
					s.traco(Svg.reta(PackedVector2Array([Vector2(0.05, 2.65), Vector2(0, 2.72), Vector2(0, 2.63)]), false), Color("22232a"), 0.014)
				_:
					s.pinta(Svg.ret(-0.19, 2.52, 0.38, 0.5, 0.04), Color("f2efe8"))
					s.pinta(Svg.ret(-0.19, 2.52, 0.38, 0.12, 0.04), pano)
					s.pinta(Svg.oval(Vector2(0, 2.77), 0.075, 0.085), Color("8d99a6"))
					for i in 2: s.pinta(Svg.ret(-0.12, 2.9 + i * 0.045, 0.24 - i * 0.08, 0.02), Color("5b636d"))


# ---------------------------------------------------------------- por cima do cabelo

static func cabeca(r: Rosto) -> void:
	var s := r.s
	var p := r.p
	if p.get("piercing", "") == "orelha":
		for l in [-1.0, 1.0]:
			if l * r.sy < -0.35: continue
			for i in 3: s.traco(Svg.oval(r.proj(l * (r.meia(0.0) + 0.1), 0.0 + i * 0.1, -0.04), 0.022, 0.026), _metal(p), 0.012)
	match str(p.get("adereco", "")):
		"lapis":
			var a := r.proj(0.5 if r.sy <= 0.0 else -0.5, -0.1, 0.12)
			var l := 1.0 if r.sy <= 0.0 else -1.0
			var b := a + Vector2(l * 0.34, -0.12)
			s.traco(Svg.reta(PackedVector2Array([a - Vector2(l * 0.12, -0.05), b]), false), Color("e2a82f"), 0.045)
			s.traco(Svg.reta(PackedVector2Array([a - Vector2(l * 0.12, -0.05), a - Vector2(l * 0.17, -0.068)]), false), Color("3a2a1c"), 0.026)
			s.traco(Svg.reta(PackedVector2Array([b, b + Vector2(l * 0.05, -0.018)]), false), Color("d98a86"), 0.045)
		"fone":
			var cor := Color(p.get("adereco_cor", "2a2c32"))
			var cx := -0.065 * r.sy
			var arco := PackedVector2Array()
			var w := r.meia(0.0) + 0.16
			for i in 11:
				var ang := PI * i / 10.0
				arco.append(Vector2(cx - cos(ang) * w, 0.05 - sin(ang) * 1.3))
			s.traco(Svg.curva(arco), Color(0, 0, 0, 0.3), 0.12)
			s.traco(Svg.curva(arco), cor, 0.09)
			s.traco(Svg.curva(arco), Color(1, 1, 1, 0.22), 0.02)
			for l in [-1.0, 1.0]:
				var q := Vector2(cx + l * w, 0.12)
				var perto := 0.1 + 0.1 * maxf(0.0, -r.sy * l) * 2.0
				s.forma(Svg.ret(q.x - perto, q.y - 0.2, perto * 2.0, 0.42, 0.09), s.linear(q - Vector2(perto, 0), q + Vector2(perto, 0), [[0.0, cor.lightened(0.25)], [0.5, cor], [1.0, cor.darkened(0.4)]]))
				s.traco(Svg.ret(q.x - perto, q.y - 0.2, perto * 2.0, 0.42, 0.09), Color(0, 0, 0, 0.35), 0.014)
