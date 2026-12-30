class_name Membros
extends RefCounted
## Braços, mãos, pernas, calçados e as pregas do pano, no desenho fino do corpo. As cores saem lisas daqui; volume e luz são do Molde.
## Medidas na unidade do rosto (meia cabeça), no esqueleto de Corpo.


## A cor do pano sem luz nenhuma: branco puro não deixaria lugar para o claro.
static func tinta(cor: Color) -> Color:
	var k := lerpf(1.0, 0.89, smoothstep(0.55, 0.95, cor.get_luminance()))
	return Color(cor.r * k, cor.g * k, cor.b * lerpf(1.0, k, 0.8))


# ---------------------------------------------------------------- contornos

## Contorno de um membro: [ponto, largura para fora, largura para dentro] do começo ao fim. Devolve [lado de fora, lado de dentro].
static func _lados(pts: Array, l: float) -> Array:
	var fora := PackedVector2Array()
	var dentro := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var d: Vector2 = (pts[mini(i + 1, m - 1)][0] - pts[maxi(i - 1, 0)][0]).normalized()
		var n := Vector2(d.y, -d.x) * l
		fora.append(pts[i][0] + n * float(pts[i][1]))
		dentro.append(pts[i][0] - n * float(pts[i][2]))
	return [fora, dentro]


static func _fecha(fora: PackedVector2Array, ponta: Array, dentro: PackedVector2Array, raiz: Array, t := 0.15) -> String:
	var v := fora.duplicate()
	for q in ponta: v.append(q)
	var d := dentro.duplicate()
	d.reverse()
	v.append_array(d)
	for q in raiz: v.append(q)
	return Svg.curva(v, true, t)


# ---------------------------------------------------------------- braços

## Ombro, cotovelo e punho de um lado.
static func juntas(c: Corpo, l: float) -> Array:
	var ang: Array = c.pose.get("be" if l < 0 else "bd", [9, 8])
	var larga := 0.05 if c.ro.t in ["terno", "smoking", "blazer", "sobretudo", "farda"] else 0.0      # a ombreira empurra a manga
	var o := Vector2(l * (c.so - c.braco * 1.0 + larga), 2.16)
	o.y += c.ombro_cai * o.x
	var a1 := c.tot * 0.163
	var a2 := c.tot * 0.147
	var alvo = null      # a mão que toca o corpo vai ao lugar certo em qualquer medida; o cotovelo se ajeita
	match _jeito(c, l):
		"bolso": alvo = Vector2(l * (c.qu * 0.9) + c.quadril_x, c.y(0.378))
		"cintura": alvo = Vector2(l * (c.ci + 0.42) + c.quadril_x * 0.8, c.y(0.318))
	if c.pose.get("queixo", 0) == l: alvo = Vector2(l * 0.42, 2.2)
	if alvo is Vector2:
		var d: Vector2 = alvo - o
		var dist := clampf(d.length(), absf(a1 - a2) + 0.1, a1 + a2 - 0.03)
		var abre := acos(clampf((a1 * a1 + dist * dist - a2 * a2) / (2.0 * a1 * dist), -1.0, 1.0))
		var cot := o + d.normalized().rotated(-l * abre) * a1
		var pu: Vector2 = o + d.normalized() * dist
		return [o, cot, pu, rad_to_deg(absf((cot - o).angle_to(pu - cot)))]
	var b := o + c._dir(l, ang[0]) * a1
	var p := b + c._dir(l, ang[0] - ang[1]) * a2
	return [o, b, p, float(ang[1])]


## Os pontos do braço, do ombro ao punho, com o cotovelo arredondado. larg(t) -> [fora, dentro], t de 0 (ombro) a 2 (punho).
static func _linha_braco(j: Array, larg: Callable, ate := 2.0) -> Array:
	var o: Vector2 = j[0]
	var b: Vector2 = j[1]
	var p: Vector2 = j[2]
	var dobra := clampf((absf(j[3]) - 50.0) / 80.0, 0.0, 1.0)
	var r := []
	for t in [0.12, 0.3, 0.52, 0.74, 0.9, 1.0, 1.1, 1.26, 1.5, 1.76, 2.0]:
		if t > ate + 0.001: break
		var q: Vector2
		if t < 0.88: q = o.lerp(b, t)
		elif t > 1.12: q = b.lerp(p, t - 1.0)
		else:
			var u: float = (t - 0.88) / 0.24
			q = o.lerp(b, 0.88).lerp(b, u).lerp(b.lerp(p, 0.12), u)
		var w: Array = larg.call(t)
		var aperta := 1.0 - 0.55 * dobra * exp(-pow((t - 1.0) / 0.16, 2.0))
		var cot := 0.07 * dobra * exp(-pow((t - 1.0) / 0.1, 2.0))
		if j[3] >= 0.0: r.append([q, w[0] + cot, w[1] * aperta])
		else: r.append([q, w[0] * aperta, w[1] + cot])
	return r


static func _interp(t: float, tab: Array) -> Array:
	for i in tab.size() - 1:
		if t <= tab[i + 1][0]:
			var u := smoothstep(0.0, 1.0, (t - tab[i][0]) / (tab[i + 1][0] - tab[i][0]))
			return [lerpf(tab[i][1], tab[i + 1][1], u), lerpf(tab[i][2], tab[i + 1][2], u)]
	return [tab[-1][1], tab[-1][2]]


## Profundidade do punho: na frente da barriga a mão fica à frente do corpo; ao lado, na altura dele.
static func _frente(c: Corpo, p: Vector2) -> float:
	var dentro := 1.0 - smoothstep(c.ch * 0.75, c.ch * 1.35, absf(p.x))
	return lerpf(0.0, 0.95, dentro) if p.y > 1.4 and p.y < c.y(0.44) else 0.0


static func bracos(c: Corpo) -> void:
	var s := c.s
	var ro := c.ro
	var nua: bool = ro.t in ["gala", "vestido", "regata"]
	var curta: bool = ro.t in ["camiseta", "polo", "esporte", "sari"]
	var larga: bool = ro.t in ["quimono", "manto"]
	var seco: float = (1.0 - 0.14 * c.p.idoso) * (1.0 - 0.14 * c.p.get("crianca", 0.0))
	var br := c.braco
	var an := lerpf(0.31, 0.235, c.fem) * seco * (1.0 + 0.2 * c.gord + 0.2 * c.mus)
	var pu := lerpf(0.2, 0.158, c.fem) * (1.0 + 0.1 * c.gord)
	var manga := c.c1
	if ro.t == "colete": manga = c.c3
	elif ro.t == "armadura": manga = c.c2
	var folga: float = {"terno": 0.09, "smoking": 0.09, "blazer": 0.08, "sobretudo": 0.15, "couro": 0.12, "jaleco": 0.13, "moletom": 0.15, "espacial": 0.26, "quimono": 0.2, "farda": 0.08, "tatico": 0.07, "heroi": 0.005, "epoca": 0.12, "tunica": 0.15, "toga": 0.09, "camisa": 0.085, "camiseta": 0.09}.get(ro.t, 0.07)
	if ro.has("moda"):
		if ro.moda == "varsity": manga = c.c3
		if ro.moda in ["capuz", "varsity", "bomber", "track"]: folga = 0.165
		if ro.moda == "canelado": folga = 0.03
	var mu := c.mus * 0.5 + 0.1 * (1.0 - c.fem)
	var nu := func(t: float) -> Array: return _interp(t, [[0.0, br * (0.93 if not nua else 0.8), br * 0.9], [0.32, br * (0.99 + 0.12 * mu), br * 0.95], [0.55, br * 0.93, br * (0.98 + 0.12 * mu)], [0.98, an * 0.94, an * 0.9], [1.26, an * (1.06 + 0.1 * mu), an * 0.98], [1.6, an * 0.84, an * 0.8], [2.0, pu * 0.96, pu * 0.96]])
	var ordem := [-1.0, 1.0]
	if c.pose.get("cruza", false): ordem = [1.0, -1.0]
	for l in ordem:
		var j := juntas(c, l)
		var o: Vector2 = j[0]
		var b: Vector2 = j[1]
		var p: Vector2 = j[2]
		var dir := (p - b).normalized()
		var zp := _frente(c, p)
		var zo := 0.12
		var raiz := [Vector2(l * (c.ch - 0.16), 2.78), Vector2(l * (c.so - 0.8), 2.3), Vector2(l * (c.so - 0.55), 1.77 + c.ombro_cai * l * c.so)]
		if nua: raiz = [Vector2(l * (c.ch + 0.02), 2.74), Vector2(l * (c.so - 0.48), 2.34), Vector2(l * (c.so - 0.36), 1.84 + c.ombro_cai * l * c.so)]
		if float((c.pose.get("be" if l < 0 else "bd", [9, 8]) as Array)[0]) > 75.0: raiz[0] = Vector2(l * (c.ch - 0.05), 2.62)
		var abre := absf(rad_to_deg((b - o).angle()) - 90.0)
		if abre < 50.0 and (b.y - o.y) > 0.0:      # braço baixo: a manga acompanha a linha do ombro
			var cai: float = c.ombro_cai * l * c.so
			raiz.append(Vector2(l * (c.so - 0.24), 1.87 + cai))
			raiz.append(Vector2(l * (c.so + (0.0 if not nua else -0.02)), 2.14 + cai))
		s.molde.material = Molde.PELE
		c.dono("braco_e" if l < 0.0 else "braco_d")
		var jeito := _jeito(c, l)
		if c.segura(p, dir, l): jeito = "punho"
		if jeito == "bolso": _no_bolso(c, p, dir, l)
		else: mao(c, p - dir * 0.05, dir, l, jeito, zp)
		if nua or curta:
			var lados := _lados(_linha_braco(j, nu), l)
			if nua and raiz[0].y > lados[1][0].y and raiz[0].x * l > lados[1][0].x * l: raiz.remove_at(0)      # braço colado ao corpo: a axila já está coberta
			if nua: raiz = _ombro_liso(raiz, lados[0])
			var d := _fecha(lados[0], [p + dir * 0.06], lados[1], raiz if nua else [])
			s.molde.parte(d, 0.95, zo, o, zp, p)
			s.forma(d, c._pele_braco(l, o, b) if nua and c._colo else Svg.hexa(c.pele))
			if nua:      # no ombro a pele já vem iluminada do colo: a passagem é gradual
				m_colo(s.molde, Vector2(l * (c.so - 0.55), 2.1))
			_musculos(c, j, l, br, an)
			if ro.has("moda") and l < 0: _relogio(c, p, dir, pu)
			if nua: continue
		_manga(c, j, l, raiz, manga, folga, nu, curta, larga, zo, zp, pu)
	s.molde.material = Molde.PANO


## Com o braço aberto, a linha do ombro sobe direto para o deltoide, sem o dente entre a manga e o tronco.
static func _ombro_liso(raiz: Array, fora: PackedVector2Array) -> Array:
	var r := raiz.duplicate()
	while r.size() > 3 and fora[0].y < (r[-1] as Vector2).y + 0.04: r.pop_back()
	return r


## Mão no bolso: aparece o punho e o começo da mão; o resto some por trás da boca do bolso.
static func _no_bolso(c: Corpo, p: Vector2, dir: Vector2, l: float) -> void:
	var s := c.s
	var n := Vector2(dir.y, -dir.x) * l
	var a := p + dir * 0.3 + n * 0.3
	var b := p + dir * 0.5 - n * 0.3
	s.recorta(Svg.reta([a, b, b - dir * 1.2, a - dir * 1.2]))
	mao(c, p - dir * 0.05, dir, l, "reta", 0.25)
	s.fecha()
	s.molde.material = c.material_da_calca()
	var pano := c.c1 if c.ro.t in ["terno", "smoking", "blazer", "moletom", "couro"] and c.ro.get("moda", "") not in ["jeans", "biker", "tweed"] else c.c2
	s.traco(Svg.curva(PackedVector2Array([a + n * 0.05, a.lerp(b, 0.5) + dir * 0.03, b - n * 0.05])), c.esc(pano, 0.15), 0.07)
	s.molde.mudo += 1
	s.traco(Svg.curva(PackedVector2Array([a + n * 0.05, a.lerp(b, 0.5) + dir * 0.03, b - n * 0.05]) ), c.cla(pano, 0.25, 0.7), 0.02)
	s.molde.mudo -= 1
	s.molde.material = Molde.PELE


static func m_colo(m: Molde, p: Vector2) -> void:
	for k in 3: m.c().mat.borrao(p, 0.8, 0.9, Molde.PRONTO)


static func _musculos(c: Corpo, j: Array, l: float, br: float, an: float) -> void:
	var o: Vector2 = j[0]
	var b: Vector2 = j[1]
	var p: Vector2 = j[2]
	var m := c.s.molde
	var f := (0.5 + c.mus * 0.9) * (1.0 - 0.45 * c.fem) * (1.0 - 0.6 * c.gord)
	var d1 := (b - o).normalized()
	var n1 := Vector2(d1.y, -d1.x) * l
	var g := rad_to_deg(d1.angle()) - 90.0
	m.bolha(o + d1 * 0.32 + n1 * br * 0.35, br * 0.85, 0.62, 0.16 * f, g)
	m.sulco(PackedVector2Array([o + d1 * 0.9 + n1 * br * 0.7, o + d1 * 1.12 + n1 * br * 0.1, o + d1 * 1.3 - n1 * br * 0.1]), 0.05, 0.1 * f)
	m.bolha(o + d1 * 1.45 - n1 * br * 0.3, br * 0.6, 0.72, 0.15 * f, g)
	var d2 := (p - b).normalized()
	var n2 := Vector2(d2.y, -d2.x) * l
	var g2 := rad_to_deg(d2.angle()) - 90.0
	m.bolha(b + d2 * 0.62 + n2 * an * 0.35, an * 0.6, 0.75, 0.12 * f, g2)
	m.sulco(PackedVector2Array([b - n2 * an * 0.55 + d2 * 0.02, b + d2 * 0.06, b + n2 * an * 0.25 - d2 * 0.02]), 0.03, 0.1)


static func _relogio(c: Corpo, p: Vector2, dir: Vector2, pu: float) -> void:
	var s := c.s
	var v := dir.orthogonal() * (pu + 0.025)
	var q := p - dir * 0.2
	s.molde.material = Molde.COURO
	s.forma(Svg.fita(PackedVector2Array([q - v, q + dir * 0.02, q + v]), PackedFloat32Array([0.15, 0.17, 0.15])), Svg.hexa(Color("2c2125")))
	s.molde.material = Molde.METAL
	s.pinta(Svg.oval(q, 0.145, 0.145), Color("cfae70"))
	s.pinta(Svg.oval(q, 0.11, 0.11), Color("f4efe2"))
	s.molde.mudo += 1
	for i in 12: s.traco(Svg.reta([q + Vector2.from_angle(i * TAU / 12) * 0.085, q + Vector2.from_angle(i * TAU / 12) * 0.1], false), Color("3a3028"), 0.01)
	s.traco(Svg.reta([q + Vector2(-0.05, -0.02), q, q + Vector2(0.02, -0.075)], false), Color("1d2230"), 0.016)
	s.molde.mudo -= 1
	s.molde.material = Molde.PELE


static func _manga(c: Corpo, j: Array, l: float, raiz: Array, cor: Color, folga: float, nu: Callable, curta: bool, larga: bool, zo: float, zp: float, pu: float) -> void:
	var s := c.s
	var ro := c.ro
	var m := s.molde
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(c.p.semente), l, "manga"])
	var firme: bool = ro.t in ["terno", "smoking", "blazer", "couro", "sobretudo", "farda", "tatico", "jaleco"] or ro.get("moda", "") in ["alfaiate", "terno", "duplo", "smoking", "tweed", "biker"]
	var justa: bool = ro.t == "heroi" or ro.get("moda", "") == "canelado"
	var onda := 0.0 if justa else (0.012 if firme else 0.026)
	var o: Vector2 = j[0]
	var b: Vector2 = j[1]
	var p: Vector2 = j[2]
	var ate := 2.0
	var larg := func(t: float) -> Array:
		var w: Array = nu.call(t)
		var f := folga * (0.92 + 0.08 * smoothstep(0.05, 0.4, t)) * (1.0 + 0.25 * smoothstep(0.7, 1.7, t))
		var ex := onda * sin(t * 17.0 + rng.seed % 7)
		if larga: f += 0.55 * smoothstep(0.5, 2.0, t)
		if curta: f += 0.10 * smoothstep(0.1, 0.8, t)
		var punho := 0.0 if larga or curta else smoothstep(1.7, 2.0, t) * folga * 0.45
		return [w[0] + f + ex - punho, w[1] + f - ex - punho + (0.35 * smoothstep(0.9, 2.0, t) if larga else 0.0)]
	var linha := _linha_braco(j, larg, 0.74 if curta else ate)
	var fim: Vector2 = linha[-1][0]
	var antes: Vector2 = linha[-2][0]
	var eixo := (fim - antes).normalized()
	var lados := _lados(linha, l)
	var bico := [fim + eixo * 0.09] if not larga else [fim + eixo * 0.2 - Vector2(eixo.y, -eixo.x) * l * 0.4]
	var d := _fecha(lados[0], [lados[0][-1]] + bico + [lados[1][-1]], lados[1], _ombro_liso(raiz, lados[0]))
	m.material = c.material_do_pano()
	m.parte(d, 0.95, zo + 0.02, o, zp + 0.04, p)
	# Boca da manga: o escuro de dentro.
	s.forma(d, Svg.hexa(tinta(cor)))
	s.recorta(d)
	m.mudo += 1
	c._estampa(Rect2(minf(o.x, minf(b.x, p.x)) - 0.8, minf(o.y, minf(b.y, p.y)) - 0.8, absf(o.x - b.x) + absf(b.x - p.x) + 1.7, c.tot * 0.34))
	m.mudo -= 1
	var n := Vector2(eixo.y, -eixo.x) * l
	var we: float = linha[-1][1]
	var wi: float = linha[-1][2]
	if not justa: _pregas_manga(c, linha, l, j, firme, curta, rng)
	if ro.has("moda"): Moda.manga(c, o, b, p, l, cor, curta, fim, we + wi)
	elif curta:
		m.sulco(PackedVector2Array([fim + n * we - eixo * 0.12, fim - eixo * 0.05, fim - n * wi - eixo * 0.12]), 0.018, 0.3)
		s.traco(Svg.curva(PackedVector2Array([fim + n * we - eixo * 0.12, fim - eixo * 0.04, fim - n * wi - eixo * 0.12])), c.esc(cor, 0.35, 0.45), 0.016)
	s.fecha()
	if curta or larga: 
		_boca(c, fim, eixo, n, we, wi, cor)
		return
	if ro.t in ["terno", "smoking"] or ro.get("moda", "") in ["terno", "duplo", "smoking"]:
		_punho(c, p, dir_de(b, p), l, pu + 0.05, 0.13, Color("f5f2ea"), true)
	elif not ro.has("moda") and ro.t in ["camisa", "colete"]:
		_punho(c, p - dir_de(b, p) * 0.2, dir_de(b, p), l, pu + 0.075, 0.24, c.cla(cor, 0.06), false)
	elif not ro.has("moda") and ro.t == "moletom":
		_punho(c, p - dir_de(b, p) * 0.22, dir_de(b, p), l, pu + 0.06, 0.28, c.esc(cor, 0.1), false, true)
	elif ro.t == "armadura":
		m.material = Molde.METAL
		var g := Svg.curva(PackedVector2Array([Vector2(l * (c.so - 0.78), 1.66), Vector2(l * (c.so + 0.02), 1.58), Vector2(l * (c.so + 0.32), 2.1), Vector2(l * (c.so + 0.2), 2.66), Vector2(l * (c.so - 0.42), 2.5)]), true)
		m.parte(g, 0.8, 0.35)
		s.forma(g, Svg.hexa(c.c1))
		for i in 3: s.traco(Svg.curva(PackedVector2Array([Vector2(l * (c.so - 0.6), 1.95 + i * 0.2), Vector2(l * (c.so - 0.1), 1.86 + i * 0.24), Vector2(l * (c.so + 0.3), 2.12 + i * 0.2)])), c.esc(c.c1, 0.5, 0.7), 0.035)
	elif ro.t == "espacial":
		_punho(c, p - dir_de(b, p) * 0.2, dir_de(b, p), l, pu + 0.2, 0.26, c.c3, false)
	if ro.t == "farda" and ro.has("c3") and not ro.has("longo"):
		for i in 2:
			var q := p - dir_de(b, p) * (0.35 + 0.16 * i)
			var v := dir_de(b, p).orthogonal() * (pu + 0.1)
			s.traco(Svg.reta([q - v, q + v], false), c.c3, 0.06)


static func dir_de(a: Vector2, b: Vector2) -> Vector2: return (b - a).normalized()


## O vão da manga curta: a borda de trás escura dá a volta no braço.
static func _boca(c: Corpo, fim: Vector2, eixo: Vector2, n: Vector2, we: float, wi: float, cor: Color) -> void:
	var s := c.s
	s.molde.mudo += 1
	s.traco(Svg.curva(PackedVector2Array([fim + n * we, fim + eixo * 0.09, fim - n * wi])), c.cla(cor, 0.3, 0.45), 0.014)
	s.molde.mudo -= 1


static func _punho(c: Corpo, p: Vector2, dir: Vector2, l: float, w: float, alt_: float, cor: Color, dentro: bool, canelado := false) -> void:
	var s := c.s
	var n := Vector2(dir.y, -dir.x) * l
	var a := p + (dir * -0.02 if dentro else Vector2.ZERO)
	var d := Svg.curva(PackedVector2Array([a + n * w, a + n * w, a + n * (w - 0.012) + dir * alt_, a + n * (w - 0.012) + dir * alt_, a + dir * (alt_ + 0.045), a - n * (w - 0.012) + dir * alt_, a - n * (w - 0.012) + dir * alt_, a - n * w, a - n * w, a + dir * 0.05]), true)
	s.forma(d, Svg.hexa(cor))
	if canelado:
		s.recorta(d)
		for i in 11: s.traco(Svg.reta([a + n * lerpf(-w, w, i / 10.0), a + n * lerpf(-w, w, i / 10.0) + dir * (alt_ + 0.05)], false), c.esc(cor, 0.45, 0.45), 0.018)
		s.fecha()
	elif not dentro:
		s.pinta(Svg.oval(a + dir * alt_ * 0.5 + n * w * 0.45, 0.035, 0.035), c.cla(cor, 0.55))
		s.molde.mudo += 1
		c._costura(PackedVector2Array([a + n * w + dir * 0.03, a + dir * 0.075, a - n * w + dir * 0.03]), cor, 0.007)
		s.molde.mudo -= 1


## Pregas da manga: puxam do sovaco, se juntam na dobra do cotovelo e se empilham no punho.
static func _pregas_manga(c: Corpo, linha: Array, l: float, j: Array, firme: bool, curta: bool, rng: RandomNumberGenerator) -> void:
	var m := c.s.molde
	var f := 0.6 if firme else 1.0
	var em_ := func(t: float, u: float) -> Vector2:      # t ao longo dos pontos da linha, u de -1 (dentro) a 1 (fora)
		var x := clampf(t, 0.0, 1.0) * (linha.size() - 1)
		var i := mini(int(x), linha.size() - 2)
		var a: Vector2 = (linha[i][0] as Vector2).lerp(linha[i + 1][0], x - i)
		var d: Vector2 = (linha[i + 1][0] - linha[i][0]).normalized()
		var w: float = lerpf(linha[i][1 if u > 0 else 2], linha[i + 1][1 if u > 0 else 2], x - i)
		return a + Vector2(d.y, -d.x) * l * w * u
	var prega := func(t0: float, u0: float, t1: float, u1: float, larg: float, forca: float) -> void:
		var a: Vector2 = em_.call(t0, u0)
		var b: Vector2 = em_.call(t1, u1)
		var x: Vector2 = em_.call((t0 + t1) * 0.5 + rng.randf_range(-0.02, 0.02), (u0 + u1) * 0.5 + 0.12)
		m.prega(PackedVector2Array([a, x, b]), larg, forca * f, l)
	if curta:
		prega.call(0.0, -0.9, 0.62, 0.3, 0.17, 0.2)
		prega.call(0.12, -0.95, 0.95, -0.25, 0.15, 0.2)
		prega.call(0.35, 0.95, 0.9, 0.55, 0.13, 0.13)
		return
	var dobra := clampf(absf(j[3]) / 90.0, 0.0, 1.0)
	var q := signf(j[3]) if j[3] != 0.0 else 1.0
	prega.call(0.0, -0.9, 0.3, 0.2, 0.17, 0.17)
	prega.call(0.08, -0.95, 0.4, -0.1, 0.14, 0.16)
	for i in 4:      # do lado de dentro do cotovelo, em leque
		var k := (i - 1.5) / 1.5
		prega.call(0.5 + 0.045 * k, -q * 0.95, 0.5 + 0.13 * k, q * rng.randf_range(0.25, 0.7), 0.105, (0.15 + 0.17 * dobra) * (1.0 - 0.18 * absf(k)))
	for i in 3 if not firme else 1:
		var t := 0.68 + 0.09 * i + rng.randf_range(-0.015, 0.015)
		var u := 1.0 if i % 2 else -1.0
		prega.call(t, u * 0.95, t + 0.055, -u * rng.randf_range(0.1, 0.5), 0.1, 0.17)
	for i in 2:
		prega.call(0.915 + 0.035 * i, -0.8 + 0.3 * i, 0.905 + 0.035 * i, 0.6 + 0.2 * i, 0.075, 0.16)
	if firme: prega.call(0.05, 0.5, 0.42, 0.62, 0.22, 0.08)


# ---------------------------------------------------------------- mãos

## O que esta mão faz, pela pose.
static func _jeito(c: Corpo, l: float) -> String:
	if c.pose.get("palma", 0) == l: return "palma"
	var m: String = c.pose.get("me" if l < 0 else "md", "")
	if m == "bolso" and not (c.ro.perna == "calca" and c.ro.t not in ["espacial", "armadura", "tunica", "toga", "quimono", "sobretudo", "jaleco"] and not c.ro.has("longo")): return "solta"
	if m != "": return m
	return "punho" if c.pose.get("punho", false) else "solta"

## Dedos por jeito: [pontos..., largura]. x é o lado do polegar, y desce do punho à ponta. A mão mede 1.
const MAOS := {
	"solta": {"palma": [[-0.13, -0.02], [-0.185, 0.16], [-0.205, 0.36], [-0.17, 0.5], [0.0, 0.55], [0.14, 0.5], [0.165, 0.3], [0.13, 0.12], [0.12, -0.02]],
		"dedos": [[[-0.15, 0.42], [-0.175, 0.57], [-0.165, 0.68], [-0.13, 0.775], 0.088], [[-0.075, 0.46], [-0.095, 0.64], [-0.075, 0.78], [-0.03, 0.885], 0.098], [[0.015, 0.47], [0.01, 0.67], [0.03, 0.82], [0.075, 0.935], 0.102], [[0.1, 0.44], [0.115, 0.62], [0.13, 0.755], [0.155, 0.86], 0.1]],
		"polegar": [[0.09, 0.1], [0.185, 0.24], [0.225, 0.38], [0.215, 0.52], 0.128]},
	"reta": {"palma": [[-0.13, -0.02], [-0.185, 0.16], [-0.2, 0.36], [-0.17, 0.5], [0.0, 0.54], [0.14, 0.5], [0.16, 0.3], [0.13, 0.12], [0.12, -0.02]],
		"dedos": [[[-0.145, 0.42], [-0.175, 0.58], [-0.185, 0.7], [-0.185, 0.8], 0.086], [[-0.07, 0.46], [-0.085, 0.66], [-0.09, 0.82], [-0.085, 0.935], 0.096], [[0.015, 0.47], [0.015, 0.7], [0.015, 0.87], [0.02, 1.0], 0.1], [[0.1, 0.44], [0.115, 0.65], [0.12, 0.8], [0.12, 0.925], 0.098]],
		"polegar": [[0.09, 0.1], [0.205, 0.24], [0.265, 0.38], [0.285, 0.52], 0.126]},
	"palma": {"palma": [[-0.13, -0.02], [-0.195, 0.16], [-0.22, 0.36], [-0.17, 0.5], [0.0, 0.53], [0.15, 0.48], [0.18, 0.3], [0.14, 0.12], [0.12, -0.02]],
		"dedos": [[[-0.165, 0.42], [-0.23, 0.56], [-0.27, 0.68], [-0.295, 0.78], 0.088], [[-0.08, 0.46], [-0.12, 0.66], [-0.145, 0.82], [-0.155, 0.94], 0.098], [[0.015, 0.47], [0.01, 0.7], [0.015, 0.88], [0.015, 1.01], 0.102], [[0.11, 0.44], [0.15, 0.64], [0.175, 0.8], [0.195, 0.92], 0.1]],
		"polegar": [[0.08, 0.12], [0.24, 0.27], [0.34, 0.37], [0.42, 0.47], 0.132]},
	"punho": {"palma": [[-0.13, -0.02], [-0.2, 0.14], [-0.225, 0.3], [-0.2, 0.42], [0.0, 0.46], [0.18, 0.42], [0.2, 0.26], [0.15, 0.1], [0.12, -0.02]],
		"dedos": [[[-0.165, 0.3], [-0.175, 0.4], [-0.165, 0.49], [-0.135, 0.53], 0.112], [[-0.06, 0.31], [-0.065, 0.43], [-0.055, 0.525], [-0.03, 0.565], 0.12], [[0.05, 0.3], [0.05, 0.42], [0.055, 0.525], [0.075, 0.565], 0.122], [[0.15, 0.27], [0.155, 0.39], [0.155, 0.48], [0.165, 0.525], 0.116]],
		"polegar": [[0.13, 0.1], [0.23, 0.24], [0.2, 0.37], [0.09, 0.43], 0.13]},
	"aponta": {"palma": [[-0.13, -0.02], [-0.2, 0.14], [-0.22, 0.3], [-0.19, 0.42], [0.0, 0.46], [0.17, 0.44], [0.18, 0.26], [0.15, 0.1], [0.12, -0.02]],
		"dedos": [[[0.12, 0.38], [0.135, 0.62], [0.14, 0.8], [0.14, 0.94], 0.104], [[-0.165, 0.3], [-0.175, 0.4], [-0.165, 0.48], [-0.14, 0.52], 0.108], [[-0.07, 0.31], [-0.075, 0.43], [-0.065, 0.52], [-0.04, 0.555], 0.116], [[0.03, 0.3], [0.03, 0.42], [0.035, 0.52], [0.055, 0.56], 0.118]],
		"polegar": [[0.12, 0.1], [0.2, 0.24], [0.16, 0.36], [0.05, 0.43], 0.126]},
	"cintura": {"palma": [[-0.13, -0.02], [-0.19, 0.15], [-0.2, 0.33], [-0.16, 0.46], [0.0, 0.5], [0.14, 0.46], [0.16, 0.28], [0.13, 0.1], [0.12, -0.02]],
		"dedos": [[[-0.14, 0.38], [-0.16, 0.53], [-0.145, 0.64], [-0.115, 0.72], 0.09], [[-0.065, 0.42], [-0.075, 0.6], [-0.06, 0.73], [-0.03, 0.83], 0.1], [[0.02, 0.43], [0.02, 0.62], [0.03, 0.76], [0.055, 0.87], 0.104], [[0.105, 0.4], [0.115, 0.57], [0.125, 0.69], [0.145, 0.79], 0.1]],
		"polegar": [[0.08, 0.06], [0.2, 0.1], [0.3, 0.13], [0.38, 0.19], 0.12]},
}


static func mao(c: Corpo, p0: Vector2, dir: Vector2, l: float, jeito: String, z := 0.0) -> void:
	var s := c.s
	var m := s.molde
	var g: Dictionary = MAOS.get(jeito, MAOS.solta)
	var h: float = lerpf(1.5, 1.34, c.fem) * (1.0 - 0.2 * c.p.get("crianca", 0.0)) * c.tot / 15.2
	var w := h * (lerpf(1.04, 0.9, c.fem) if jeito == "palma" else lerpf(0.94, 0.8, c.fem)) * (1.0 + 0.1 * c.gord)
	var n := Vector2(-dir.y, dir.x) * -l            # para o lado do polegar
	if jeito == "palma" or c.pose.get("vira_mao", 0) == l: n = -n
	n = -n if n.x * l > 0.0 and jeito in ["solta", "reta"] and absf(dir.y) > 0.6 else n       # caída, o polegar olha para o corpo
	var q := func(v: Array) -> Vector2: return p0 + n * float(v[0]) * w + dir * float(v[1]) * h
	var pele: Color = c.pele
	var ve: float = c.p.velho
	var cheia := PackedVector2Array()
	for v in g.palma: cheia.append(q.call(v))
	var palma := Svg.curva(cheia, true)
	m.material = Molde.PELE
	# O volume da mão inteira primeiro; cada dedo sobe como uma camada fina e os vãos ficam fundos.
	var dedos := []
	for d in g.dedos:
		var pts := PackedVector2Array()
		for i in 4: pts.append(q.call(d[i]))
		pts.append(pts[3] + (pts[3] - pts[2]).normalized() * d[4] * w * 0.3)
		var e: float = d[4] * w
		dedos.append([pts, e, Svg.fita(pts, PackedFloat32Array([e * 1.02, e * 0.98, e * 0.95, e * 0.84, e * 0.42]))])
	var ponta: Vector2 = dedos[2][0][3]
	m.parte(palma, 0.75, z + 0.03, p0, z + 0.05, ponta)
	for d in dedos: m.parte(d[2], 0.9, z + 0.02)
	for d in dedos: _dedo(c, d, pele)
	s.forma(palma, Svg.hexa(pele))
	s.recorta(palma)
	for d in dedos:
		var a: Vector2 = d[0][0]
		var b: Vector2 = d[0][1]
		if jeito == "palma":
			s.suave(Svg.reta([a.lerp(b, 0.1), a.lerp(b, 0.45)], false), c.r.sombra(0.7, 0.18), 0.03, 3)
		else:
			m.bolha(a, d[1] * 0.62, d[1] * 0.6, 0.2 + 0.1 * ve)                                 # nó do dedo
			s.borrao(a, d[1] * 0.5, d[1] * 0.42, Color(0.82, 0.32, 0.26, 0.13))
			m.sulco(PackedVector2Array([a.lerp(p0, 0.12), a.lerp(p0, 0.55)]), 0.022, 0.05 + 0.1 * ve)
	if jeito == "palma":
		for t in [[[0.17, 0.24], [0.05, 0.32], [-0.04, 0.45]], [[-0.2, 0.36], [-0.04, 0.33], [0.13, 0.38]], [[0.15, 0.22], [0.02, 0.2], [-0.03, 0.05]]]:
			var v := PackedVector2Array()
			for k in t: v.append(q.call(k))
			s.traco(Svg.curva(v), c.r.sombra(0.8, 0.4), 0.018)
	s.fecha()
	if ve > 0.4 and jeito != "palma":
		for i in 3:
			s.traco(Svg.curva(PackedVector2Array([q.call([-0.1 + i * 0.09, 0.1]), q.call([-0.12 + i * 0.1, 0.25]), q.call([-0.08 + i * 0.08, 0.38])])), Color(c.r.sombra(0.6).lerp(Color("5a6a86"), 0.3), 0.22 * ve), 0.022)
	var pol: Array = g.polegar
	var pp := PackedVector2Array()
	for i in 4: pp.append(q.call(pol[i]))
	pp.append(pp[3] + (pp[3] - pp[2]).normalized() * pol[4] * w * 0.3)
	var e: float = pol[4] * w
	var dp := [pp, e, Svg.fita(pp, PackedFloat32Array([e * 1.3, e * 1.08, e * 0.96, e * 0.88, e * 0.46]))]
	m.parte(dp[2], 0.9, z + 0.1)
	_dedo(c, dp, pele, jeito != "palma")


static func _dedo(c: Corpo, d: Array, pele: Color, unha := true) -> void:
	var s := c.s
	var p: PackedVector2Array = d[0]
	var e: float = d[1]
	s.forma(d[2], Svg.hexa(pele))
	s.recorta(d[2])
	var eixo := (p[3] - p[2]).normalized()
	var nr := eixo.orthogonal()
	if c.luz * nr.x > 0.0: nr = -nr                                                                 # lado da sombra
	s.borrao(p[3], e * 0.7, e * 0.7, Color(0.85, 0.34, 0.3, 0.16))
	for k in [1, 2]:                                                                                # as dobras das juntas
		var t := (p[k + 1] - p[k - 1]).normalized().orthogonal() * e * 0.32
		s.traco(Svg.curva(PackedVector2Array([p[k] - t, p[k] + (p[k + 1] - p[k]).normalized() * e * 0.08, p[k] + t])), c.r.sombra(0.85, 0.22 + 0.2 * c.p.velho), 0.012)
	if unha:
		var u := p[3] + eixo * e * 0.1
		var forma := Svg.curva(PackedVector2Array([u - nr * e * 0.24 - eixo * e * 0.22, u - eixo * e * 0.3, u + nr * e * 0.24 - eixo * e * 0.22, u + nr * e * 0.23 + eixo * e * 0.25, u + eixo * e * 0.36, u - nr * e * 0.23 + eixo * e * 0.25]), true)
		s.molde.mudo += 1
		s.pinta(forma, c.pele.lerp(Color(1.0, 0.78, 0.74), 0.38))
		s.traco(forma, c.r.sombra(0.7, 0.3), 0.007)
		s.molde.mudo -= 1
	s.fecha()
	var lado := PackedVector2Array()
	for i in 5: lado.append(p[i] + nr * e * lerpf(0.5, 0.36, i / 4.0) * (1.0 if i < 4 else 0.3))
	s.molde.mudo += 1
	s.traco(Svg.curva(lado), c.r.sombra(1.0, 0.5), 0.016)
	s.molde.mudo -= 1


# ---------------------------------------------------------------- pernas

## Quadril, joelho e tornozelo de um lado. Com os dois pés no chão, uma perna segura o peso e a outra descansa.
static func perna(c: Corpo, l: float, salto: bool) -> Array:
	var a: Array = c.pose.get("pe" if l < 0 else "pd", [3, 0])
	var chao := c.tot - 1.0 - (0.62 if salto else 0.34)
	var quad := Vector2(l * c.qu * 0.52 + c.quadril_x, c.y(0.4) - c.quadril_x * l * 0.35)
	var fora := absf(float(a[0])) > 9.0 or absf(float(a[1])) > 9.0
	if fora:
		var j := quad + c._dir(l, float(a[0]) - 2.0) * c.alt * 0.29
		var t := j + c._dir(l, float(a[0]) - 2.0 - float(a[1])) * c.alt * 0.26
		if absf(float(a[1])) < 20.0: t.y = chao
		return [quad, j, t]
	var apoio := signf(c.quadril_x) == l or c.quadril_x == 0.0
	var pe := Vector2(l * (0.5 + 0.13 * c.gord + 0.02 * float(a[0])) + c.quadril_x * (0.9 if apoio else 0.3) + (0.0 if apoio else l * (0.34 + 0.022 * float(a[0]))), chao)
	var j := quad.lerp(pe, 0.505) + Vector2(l * (0.015 if apoio else 0.06), 0.0)
	return [quad, j, pe]


static func pernas(c: Corpo) -> void:
	var s := c.s
	var m := s.molde
	var ro := c.ro
	var tipo: String = ro.perna
	var corte: String = ro.get("corte", {"calca": "reta", "justa": "justa", "short": "bermuda_larga"}.get(tipo, ""))
	var salto: bool = ro.get("pe", "") == "salto" or (not ro.has("moda") and c.fem > 0.5 and tipo in ["longa", "media", "franja", "lapis", "armada"])
	var pe: String = ro.get("pe", "salto" if salto else ("tenis" if ro.t in ["camiseta", "moletom", "esporte"] else ("bota" if ro.t in ["farda", "tatico", "heroi", "armadura", "espacial"] or ro.has("bandana") else "mocassim")))
	var saia: bool = tipo in ["longa", "media", "franja", "lapis", "armada"]
	var g: float = (1.0 + 0.24 * c.gord + 0.14 * c.mus + 0.12 * float(c.p.get("pernas", 0))) * (1.0 - 0.1 * c.p.idoso) * (1.0 - 0.2 * c.p.get("crianca", 0.0))
	var ordem := [1.0, -1.0] if c.quadril_x < 0.0 else [-1.0, 1.0]       # a perna de apoio fica na frente
	var js := {}
	for l in ordem: js[l] = perna(c, l, salto)
	for l in ordem:
		var j: Array = js[l]
		var nua: bool = saia or tipo == "short" or salto
		if not saia: c.dono("perna_e" if l < 0.0 else "perna_d")
		if nua: _perna_nua(c, j, l, g)
		calcado(c, pe, j[2], l, nua or corte in ["justa", "jogger"])
	if saia:
		saia_(c, tipo, js, g)
		return
	m.material = c.material_da_calca()
	for l in ordem:
		c.dono("perna_e" if l < 0.0 else "perna_d")
		_calca(c, js[l], l, g, corte, pe)
	c.dono("corpo")
	_cos(c, js, corte)


## Coxa, joelho, panturrilha e tornozelo, no contorno de uma perna de verdade: a panturrilha cai mais para fora em cima e mais para dentro embaixo.
static func _tab_perna(g: float, fem: float) -> Array:
	var k := lerpf(1.0, 0.94, fem)
	return [[0.0, 0.74 * g, 0.6 * g], [0.35, 0.68 * g * k, 0.62 * g], [0.75, 0.52 * g * k, 0.47 * g * k], [0.97, 0.42 * k * lerpf(1.0, g, 0.5), 0.42 * k * lerpf(1.0, g, 0.5)], [1.1, 0.39 * k * lerpf(1.0, g, 0.5), 0.38 * k * lerpf(1.0, g, 0.5)],
		[1.34, 0.45 * k * lerpf(1.0, g, 0.7), 0.42 * k * lerpf(1.0, g, 0.7)], [1.66, 0.32 * k, 0.31 * k], [1.9, 0.21 * k, 0.215 * k], [2.0, 0.23 * k, 0.23 * k]]


static func _linha_perna(j: Array, larg: Callable, de := 0.0, ate := 2.0) -> Array:
	var r := []
	for t in [0.0, 0.18, 0.36, 0.56, 0.76, 0.92, 1.0, 1.08, 1.2, 1.36, 1.52, 1.68, 1.84, 2.0]:
		if t < de - 0.001 or t > ate + 0.001: continue
		var q: Vector2
		if t < 0.9: q = (j[0] as Vector2).lerp(j[1], t)
		elif t > 1.1: q = (j[1] as Vector2).lerp(j[2], t - 1.0)
		else:
			var u: float = (t - 0.9) / 0.2
			q = (j[0] as Vector2).lerp(j[1], 0.9).lerp(j[1], u).lerp((j[1] as Vector2).lerp(j[2], 0.1), u)
		var w: Array = larg.call(t)
		r.append([q, w[0], w[1]])
	return r


static func _perna_nua(c: Corpo, j: Array, l: float, g: float) -> void:
	var s := c.s
	var m := s.molde
	var tab := _tab_perna(g, c.fem)
	if c.ro.perna in ["longa", "media", "franja", "lapis", "armada"]:      # a coxa cabe dentro da saia
		tab[0][1] *= 0.72
		tab[1][1] *= 0.84
	var lados := _lados(_linha_perna(j, func(t: float) -> Array: return _interp(t, tab)), l)
	var pe := [(j[2] as Vector2) + Vector2(l * 0.2, 0.42), (j[2] as Vector2) + Vector2(-l * 0.2, 0.42)]
	var d := _fecha(lados[0], pe, lados[1], [])
	m.material = Molde.PELE
	m.parte(d, 0.95, 0.0, j[0], 0.05, j[2])
	s.forma(d, Svg.hexa(c.pele))
	s.recorta(d)
	var J: Vector2 = j[1]
	var f := (0.6 + 0.7 * c.mus) * (1.0 - 0.5 * c.gord)
	var d1 := dir_de(j[0], j[1])
	var d2 := dir_de(j[1], j[2])
	m.bolha(J + Vector2(0, 0.02), 0.25 * g, 0.29, 0.17)                                          # patela
	m.bolha(J - d1 * 0.42 + Vector2(-l * 0.2, 0), 0.22 * g, 0.42, 0.1 * f)                       # vasto interno
	m.bolha(J - d1 * 1.6 + Vector2(l * 0.12, 0), 0.3 * g, 1.3, 0.09 * f)
	m.sulco(PackedVector2Array([J + Vector2(-0.26, 0.2), J + Vector2(0, 0.31), J + Vector2(0.26, 0.2)]), 0.04, 0.13)
	m.bolha(J + d2 * 0.4, 0.11, 0.14, 0.08)
	m.prega(PackedVector2Array([J + d2 * 0.6, J + d2 * 1.8, J + d2 * 3.0]), 0.11, 0.07 * (1.0 - 0.5 * c.gord), l)        # canela
	s.borrao(J, 0.3 * g, 0.34, Color(0.85, 0.36, 0.28, 0.13))
	s.borrao(J + d2 * 1.2 + Vector2(c.luz * 0.12, 0), 0.12, 1.1, c.r.claro(0.3, 0.16))
	s.fecha()


## Uma perna da calça ou do short.
static func _calca(c: Corpo, j: Array, l: float, g: float, corte: String, pe: String) -> void:
	var s := c.s
	var m := s.molde
	var a := c.c2
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(c.p.semente), l, "calca"])
	var tab := _tab_perna(g, c.fem)
	# folga no joelho, na panturrilha e na barra
	var fo: Array = {"cargo": [0.2, 0.2, 0.27], "reta": [0.13, 0.13, 0.27], "larga": [0.24, 0.34, 0.56], "slim": [0.06, 0.05, 0.13], "jogger": [0.18, 0.2, 0.1], "justa": [0.01, 0.01, 0.02], "short": [0.12, 0.12, 0.12], "bermuda": [0.17, 0.2, 0.2], "bermuda_larga": [0.24, 0.3, 0.3]}.get(corte, [0.13, 0.13, 0.27])
	var ate: float = {"short": 0.56, "bermuda": 0.92, "bermuda_larga": 0.76}.get(corte, 2.0)
	var curta := ate < 1.5
	var social: bool = c.ro.t in ["terno", "smoking", "blazer"] or c.ro.get("moda", "") in ["terno", "duplo", "smoking", "alfaiate", "colete", "canelado"]
	var vivo := 0.0 if corte in ["justa", "slim"] else (0.012 if social else 0.022)
	var larg := func(t: float) -> Array:
		var w: Array = _interp(t, tab)
		var f: float = lerpf(0.06, fo[0], smoothstep(0.1, 1.0, t)) if t < 1.0 else (lerpf(fo[0], fo[1], (t - 1.0) / 0.4) if t < 1.4 else lerpf(fo[1], fo[2], smoothstep(1.4, 2.0, t)))
		var on := vivo * sin(t * 15.0 + l + rng.seed % 5) * smoothstep(0.5, 1.0, t)
		return [w[0] + f + on, w[1] + f * 0.86 - on]
	var linha := _linha_perna(j, larg, 0.18, ate)
	var lados := _lados(linha, l)
	var fim: Vector2 = linha[-1][0]
	var desce := 0.2 if not curta and corte not in ["jogger", "justa", "slim"] else 0.06
	if not curta:
		for k in [-1, -2]: for e in [0, 1]: lados[e][k] = lados[e][k] + Vector2(0, desce * (1.0 if k == -1 else 0.4))
	var hip := Vector2(l * (c.qu + 0.07) + c.quadril_x, c.y(0.385))
	var topo := Vector2(l * (c.ci + 0.08) + c.quadril_x * 0.8, c.y(0.3))
	var meio := Vector2(c.quadril_x + l * -0.04, c.y(0.3))
	var virilha := Vector2(c.quadril_x - l * 0.03, c.y(0.47) + 0.1)
	var fora := PackedVector2Array([topo, topo, hip])
	fora.append_array(lados[0])
	var dentro := PackedVector2Array()
	for v in lados[1]: if v.y > virilha.y + 0.35: dentro.append(v)
	var barra := [fora[-1], fim + Vector2(0, desce + (0.1 if not curta else 0.07)), dentro[-1]]
	var d := _fecha(fora, barra, dentro, [virilha, virilha + Vector2(0, -0.3), meio, meio], 0.13)
	m.parte(d, 0.72, 0.1, j[0], 0.12, fim)
	s.forma(d, Svg.hexa(tinta(a)))
	s.recorta(d)
	m.mudo += 1
	c._estampa(Rect2(-3, c.y(0.28), 6, c.alt * 0.7))
	m.mudo -= 1
	m.bolha(hip.lerp(meio, 0.35) + Vector2(0, 0.9), 0.55, 1.7, 0.09)
	var J: Vector2 = j[1]
	var T: Vector2 = fim
	var f := 0.65 if social or corte in ["justa"] else 1.0
	var wj: float = _interp(1.0, tab)[0] + fo[0]
	if corte != "justa":
		for i in 3:                                              # da virilha para fora, em leque
			var an := lerpf(-0.3, 0.8, i / 2.0) + rng.randf_range(-0.1, 0.1)
			var dd := Vector2(l * cos(an), sin(an) * 0.8)
			m.prega(PackedVector2Array([virilha + dd * 0.12, virilha + dd * 0.62 + Vector2(0, -0.06), virilha + dd * rng.randf_range(0.9, 1.25)]), 0.15, 0.14 * f * rng.randf_range(0.5, 1.0), l)
	if curta:
		for i in 2: m.prega(PackedVector2Array([Vector2(lerpf(hip.x, fim.x, 0.7) + l * (0.1 - 0.4 * i), virilha.y - 0.2), Vector2(fim.x + l * (0.18 - 0.34 * i), lerpf(virilha.y, fim.y, 0.6)), fim + Vector2(l * (0.2 - 0.4 * i), 0)]), 0.2, 0.15, l)
		var bainha := PackedVector2Array([lados[0][-1] + Vector2(l * 0.1, -0.16), fim + Vector2(0, -0.1), dentro[-1] + Vector2(-l * 0.1, -0.16)])
		m.sulco(bainha, 0.02, 0.4)
		s.traco(Svg.curva(bainha), c.esc(a, 0.4, 0.5), 0.02)
	else:
		for i in 3:                                              # joelho
			var yj := J.y - 0.25 + i * 0.24
			var u := 1.0 if (i + int(l > 0)) % 2 else -1.0
			m.prega(PackedVector2Array([Vector2(J.x - l * u * wj * 0.95, yj - 0.1), Vector2(J.x - l * u * wj * 0.3, yj + 0.05), Vector2(J.x + l * u * wj * 0.45, yj + 0.02 + 0.08 * i)]), 0.11, 0.17 * f, l * u)
		m.prega(PackedVector2Array([J + Vector2(-l * wj * 0.3, 0.5), J.lerp(T, 0.42) + Vector2(l * 0.02, 0), J.lerp(T, 0.72) + Vector2(l * 0.22, 0)]), 0.2, 0.12 * f, l)
		m.prega(PackedVector2Array([J + Vector2(l * wj * 0.5, 0.75), J.lerp(T, 0.5) + Vector2(l * 0.3, 0), J.lerp(T, 0.8) + Vector2(-l * 0.02, 0)]), 0.17, 0.11 * f, -l)
		var nb := 2 if corte in ["slim", "larga"] else 3
		if corte != "justa":
			for i in nb:                                         # a calça senta no sapato
				var yb := T.y + desce - 0.24 - i * 0.24
				var wb: float = linha[-1][1]
				var u := 1.0 if i % 2 else -1.0
				m.prega(PackedVector2Array([Vector2(T.x - u * wb * 0.95, yb - 0.09), Vector2(T.x, yb + 0.07), Vector2(T.x + u * wb * 0.7, yb - 0.04)]), 0.12 + 0.01 * i, (0.24 - 0.04 * i) * f, 1.0)
	if social and not curta:                                    # vinco passado a ferro
		m.c().dob.suave(Svg.curva(PackedVector2Array([Vector2(hip.x * 0.62 + c.quadril_x * 0.3, c.y(0.36)), (j[0] as Vector2).lerp(J, 0.5), J, J.lerp(T, 0.5), T + Vector2(l * 0.03, desce)])), Color(1, 1, 1, 0.17), 0.045, 4)
	_detalhe_calca(c, j, l, lados, fim, corte, desce, social)
	s.fecha()


static func _detalhe_calca(c: Corpo, j: Array, l: float, lados: Array, fim: Vector2, corte: String, desce: float, social: bool) -> void:
	var s := c.s
	var a := c.c2
	var fio := Color("c99a5c") if _jeans(c) else c.cla(a, 0.3)
	var ext: PackedVector2Array = lados[0]
	if not social and corte != "justa":
		var cost := PackedVector2Array()
		for v in ext: cost.append(v + Vector2(-l * 0.085, 0))
		s.molde.mudo += 1
		s.traco(Svg.curva(cost), c.esc(a, 0.5, 0.5), 0.018)
		s.traco(Svg.curva(cost), Color(fio, 0.65), 0.011, 'stroke-dasharray="4 3"')
		if corte not in ["short", "bermuda", "bermuda_larga", "jogger"]:
			var y0 := fim.y + desce - 0.12
			s.traco(Svg.curva(PackedVector2Array([Vector2(ext[-1].x + l * 0.1, y0 - 0.02), Vector2(fim.x, y0 + 0.1), Vector2(fim.x * 2 - ext[-1].x - l * 0.1, y0 - 0.02)])), Color(fio, 0.7), 0.012, 'stroke-dasharray="4 3"')
		s.molde.mudo -= 1
	if _jeans(c):      # o jeans gasta na coxa e no joelho
		s.borrao((j[0] as Vector2).lerp(j[1], 0.5), 0.3, 1.3, c.cla(a, 0.55, 0.26))
		s.borrao(j[1], 0.3, 0.45, c.cla(a, 0.55, 0.2))
	if corte == "cargo":
		var p0: Vector2 = (j[0] as Vector2).lerp(j[1], 0.52) + Vector2(l * 0.42, 0)
		s.pinta(Svg.ret(p0.x - 0.34, p0.y, 0.7, 0.95, 0.06), c.esc(a, 0.07))
		s.traco(Svg.reta([Vector2(p0.x, p0.y + 0.25), Vector2(p0.x, p0.y + 0.93)], false), c.esc(a, 0.5, 0.5), 0.03)
		s.pinta(Svg.ret(p0.x - 0.37, p0.y - 0.03, 0.76, 0.27, 0.03), c.cla(a, 0.05))
		Moda._ponto(s, p0 + Vector2(0, 0.13), 0.04)
	if corte == "jogger":
		var d := Svg.reta([Vector2(fim.x - 0.5, fim.y - 0.2), Vector2(fim.x + 0.5, fim.y - 0.2), Vector2(fim.x + 0.5, fim.y + 0.3), Vector2(fim.x - 0.5, fim.y + 0.3)])
		s.pinta(d, c.esc(a, 0.14))
		for i in 12: s.traco(Svg.reta([Vector2(fim.x - 0.4 + i * 0.072, fim.y - 0.19), Vector2(fim.x - 0.38 + i * 0.07, fim.y + 0.3)], false), c.esc(a, 0.5, 0.45), 0.018)
	if c.ro.t == "smoking" or c.ro.get("moda", "") == "smoking" or corte == "jogger" and c.ro.get("moda", "") == "track":
		var g := PackedVector2Array()
		for v in ext: g.append(v + Vector2(-l * 0.06, 0))
		s.molde.mudo += 1
		s.traco(Svg.curva(g), c.c3 if c.ro.get("moda", "") == "track" else c.cla(a, 0.12), 0.09)
		s.molde.mudo -= 1


static func _jeans(c: Corpo) -> bool:
	if c.ro.get("moda", "") in ["jeans", "varsity", "listra", "biker", "capuz"] and c.ro.get("corte", "") != "plissada": return c.c2.b > c.c2.r * 1.08
	return c.ro.get("corte", "") == "short" and c.ro.get("moda", "") == "box" or (not c.ro.has("moda") and c.ro.t in ["camiseta", "camisa", "couro", "moletom"] and c.c2.b > c.c2.r * 1.15)


## Cós, cinto, braguilha e bolsos.
static func _cos(c: Corpo, _js: Dictionary, corte: String) -> void:
	var s := c.s
	var a := c.c2
	var x := c.quadril_x
	var y0 := c.y(0.296)
	var w := c.ci + 0.09
	s.molde.mudo += 1
	s.traco(Svg.curva(PackedVector2Array([Vector2(x, y0 + 0.3), Vector2(x + 0.02, c.y(0.41)), Vector2(x - 0.01, c.y(0.47) + 0.05)])), c.esc(a, 0.55, 0.7), 0.026)
	if _jeans(c): s.traco(Svg.curva(PackedVector2Array([Vector2(x + 0.17, y0 + 0.32), Vector2(x + 0.17, c.y(0.39)), Vector2(x + 0.02, c.y(0.42))])), Color("c99a5c"), 0.013, 'stroke-dasharray="4 3"')
	s.molde.mudo -= 1
	if corte == "justa": return
	for l in [-1.0, 1.0]:
		var bo := PackedVector2Array([Vector2(x + l * w * 0.55, y0 + 0.3), Vector2(x + l * w * 0.68, y0 + 0.62), Vector2(x + l * (c.qu + 0.02), y0 + 0.86)])
		s.molde.sulco(bo, 0.03, 0.35)
		s.traco(Svg.curva(bo), c.esc(a, 0.5, 0.7), 0.022)
	var volta := func(dy: float, alt_: float, ex: float) -> String:
		return Svg.curva(PackedVector2Array([Vector2(x - w - ex, y0 + dy), Vector2(x - w - ex, y0 + dy), Vector2(x, y0 + dy + 0.09), Vector2(x + w + ex, y0 + dy), Vector2(x + w + ex, y0 + dy), Vector2(x + w + ex + 0.02, y0 + dy + alt_), Vector2(x + w + ex + 0.02, y0 + dy + alt_), Vector2(x, y0 + dy + alt_ + 0.1), Vector2(x - w - ex - 0.02, y0 + dy + alt_), Vector2(x - w - ex - 0.02, y0 + dy + alt_)]), true)
	s.pinta(volta.call(-0.02, 0.3, 0.0), c.cla(a, 0.03))
	s.molde.material = Molde.COURO
	s.pinta(volta.call(0.04, 0.18, 0.01), Color("33241d"))
	s.molde.material = Molde.METAL
	s.traco(Svg.ret(x - 0.15, y0 + 0.115, 0.3, 0.215, 0.03), Color("cfa861"), 0.055)
	s.traco(Svg.reta([Vector2(x - 0.02, y0 + 0.225), Vector2(x + 0.15, y0 + 0.225)], false), Color("cfa861"), 0.05)
	s.molde.material = c.material_da_calca()
	for u in [-0.72, -0.38, 0.38, 0.72]: s.pinta(Svg.ret(x + w * u - 0.045, y0 + 0.02 + 0.06 * (1.0 - absf(u)), 0.09, 0.27, 0.02), c.cla(a, 0.05))


# ---------------------------------------------------------------- saias

static func saia_(c: Corpo, tipo: String, js: Dictionary, g: float) -> void:
	var s := c.s
	var m := s.molde
	var ro := c.ro
	var corte: String = ro.get("corte", "")
	var cor: Color = c.c1
	if ro.has("saia"): cor = Color(ro.saia)
	elif corte in ["plissada", "curta", "lapis"] or ro.t == "blazer": cor = c.c2
	var fim: float = {"curta": 0.566, "vest_curto": 0.59, "lapis": 0.70, "vest_midi": 0.785, "plissada": 0.785, "saia": 0.94}.get(corte, {"longa": 0.952, "media": 0.7, "franja": 0.62, "lapis": 0.70, "armada": 0.965}.get(tipo, 0.9))
	var w: float = {"curta": 2.1, "vest_curto": 1.95, "lapis": 1.3, "vest_midi": 2.0, "plissada": 2.15, "saia": 2.05}.get(corte, {"longa": 2.0, "media": 2.05, "franja": 1.75, "lapis": 1.3, "armada": 4.0}.get(tipo, 2.0)) * (1.0 + 0.14 * c.gord)
	var ini := c.y(0.285)
	var x := c.quadril_x
	var ex := 0.0 if tipo != "armada" else 1.15
	var yb := c.y(fim)
	var longa := fim > 0.85
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(c.p.semente), "saia"])
	# A barra ondula: cada gomo do pano faz a sua volta.
	var gomos := {"curta": 9, "plissada": 13, "lapis": 2, "armada": 11}.get(corte if corte != "" else tipo, 7) as int
	var am := 0.0 if gomos <= 2 else (0.035 if gomos >= 9 else 0.055)
	var lado := func(l: float) -> Array:
		return [Vector2(x * 0.8 + l * (c.ci + 0.03), ini), Vector2(x + l * (lerpf(c.ci, c.qu, 0.75) + 0.05 + ex * 0.6), c.y(0.345)), Vector2(x + l * (c.qu + 0.1 + ex), c.y(0.405)), Vector2(x + l * lerpf(c.qu + 0.1 + ex, w, 0.5 if tipo != "armada" else 0.7), c.y(lerpf(0.405, fim, 0.5))), Vector2(x * 0.7 + l * w * 0.995, yb - 0.12)]
	var pts := PackedVector2Array([Vector2(x * 0.8, ini - 0.05)])
	for v in lado.call(1.0): pts.append(v)
	var n := gomos * 4
	for i in range(1, n):
		var u := lerpf(1.0, -1.0, float(i) / n)
		pts.append(Vector2(x * 0.7 + u * w * 0.985, yb + 0.2 * sqrt(1.0 - u * u * 0.96) - am * cos(TAU * float(i) / 4.0) * (1.0 - u * u * u * u)))
	var esq: Array = lado.call(-1.0)
	esq.reverse()
	for v in esq: pts.append(v)
	var d := Svg.curva(pts, true, 0.15)
	# o avesso da barra, atrás das pernas, já ficou escondido: só a frente aparece
	m.material = c.material_do_pano()
	m.parte(d, 0.5, 0.22, Vector2(0, ini), 0.3, Vector2(0, yb))
	s.forma(d, Svg.hexa(tinta(cor)))
	s.recorta(d)
	m.mudo += 1
	c._estampa(Rect2(-w - 0.4, ini, w * 2 + 0.8, yb - ini + 0.6))
	m.mudo -= 1
	m.bolha(Vector2(x, c.y(0.36)), c.qu * 0.7, 1.0, 0.07)
	for i in gomos:
		var u := lerpf(-1.0, 1.0, (i + 0.5) / gomos) + rng.randf_range(-0.03, 0.03) * (0.0 if gomos >= 9 else 1.6)
		var nasce := 0.31 if gomos >= 9 else rng.randf_range(0.31, 0.44)
		var a := Vector2(x + u * lerpf(c.ci, c.qu + ex, clampf((nasce - 0.29) / 0.11, 0.0, 1.0)), c.y(nasce))
		var e := Vector2(x * 0.7 + u * w * 1.0, yb + 0.35)
		var b := a.lerp(e, 0.5) + Vector2(u * -0.05 + rng.randf_range(-0.05, 0.05), 0)
		var lg := w * 2.0 / gomos * (0.36 if gomos >= 9 else 0.3)
		var fo := 0.3 if gomos >= 9 else (0.27 if gomos > 2 else 0.1)
		_gomo(m, PackedVector2Array([a, b, e]), lg, fo)
		if gomos == 13:
			m.mudo += 1
			s.traco(Svg.curva(PackedVector2Array([a + Vector2(lg * 0.5, 0), b + Vector2(lg * 0.75, 0), e + Vector2(lg, 0)])), c.esc(cor, 0.45, 0.35), 0.02)
			m.mudo -= 1
	if gomos <= 2:      # saia justa: o pano puxa no quadril e marca as coxas
		for l in [-1.0, 1.0]:
			m.bolha(Vector2(x + l * c.qu * 0.45, c.y(0.5)), 0.5, 1.6, 0.12)
			m.prega(PackedVector2Array([Vector2(x + l * c.qu, c.y(0.4)), Vector2(x + l * c.qu * 0.5, c.y(0.41)), Vector2(x + l * 0.05, c.y(0.415))]), 0.1, 0.12, l)
	var barra := PackedVector2Array()
	for i in 13:
		var u := lerpf(1.0, -1.0, i / 12.0)
		barra.append(Vector2(x * 0.7 + u * w, yb + 0.2 * sqrt(1.0 - u * u * 0.96) - 0.12))
	m.mudo += 1
	s.traco(Svg.curva(barra), c.esc(cor, 0.4, 0.35), 0.014)
	m.mudo -= 1
	s.fecha()
	m.mudo += 1
	c._brilho(d, Rect2(-w, ini, w * 2, yb - ini), ro.get("brilho", 0.0) * 0.7)
	if tipo == "franja":
		for i in 46:
			var u := lerpf(-1.0, 1.0, i / 45.0)
			var y1 := yb + 0.2 * sqrt(1.0 - u * u * 0.96)
			var t := cor.lerp(Color("d9b86a"), 0.35)
			s.traco(Svg.curva(PackedVector2Array([Vector2(u * w * 0.98, y1 - 0.12), Vector2(u * w * 1.01 + 0.02 * sin(i * 2.0), y1 + 0.25), Vector2(u * w * 1.03 + 0.05 * sin(i * 1.7), y1 + 0.62)])), c.cla(t, 0.15) if i % 2 else c.esc(t, 0.3), 0.035)
	m.mudo -= 1


## Gomo de saia: nasce fino na cintura e abre até a barra.
static func _gomo(m: Molde, p: PackedVector2Array, larg: float, forca: float) -> void:
	var q := PackedVector2Array()
	for i in 3: q.append(p[i] + Vector2(larg * [0.1, 0.55, 1.05][i], 0))
	var dob := m.c().dob
	for k in 3:
		var e := 1.0 - 0.27 * k
		dob.pinta(Svg.fita(Molde._densa(p), PackedFloat32Array([0.02 * e, larg * 0.5 * e, larg * 1.1 * e])), Color(1, 1, 1, forca * 0.42))
		dob.pinta(Svg.fita(Molde._densa(q), PackedFloat32Array([0.02 * e, larg * 0.4 * e, larg * 0.95 * e])), Color(0, 0, 0, forca * 0.42))


# ---------------------------------------------------------------- calçados

## Calçado visto de frente, com o bico para quem olha e um pouco para fora. Origem no chão, embaixo do tornozelo.
static func calcado(c: Corpo, pe: String, tor: Vector2, l: float, cano_a_vista: bool) -> void:
	var s := c.s
	var m := s.molde
	var salto := pe == "salto"
	var chao := tor.y + (0.62 if salto else 0.34)
	var k: float = lerpf(1.0, 0.86, c.fem) * (1.0 - 0.16 * c.p.get("crianca", 0.0))
	var casual := pe in ["tenis", "corrida"]
	var a := Color("f3ede1") if casual else Color("33272a")
	if not c.ro.has("moda"):
		a = Color(c.ro.get("sapato", "f0ebdf" if casual else "231d1c"))
		if salto: a = Color(c.ro.get("sapato", c.c1.darkened(0.25).to_html(false)))
	elif salto: a = c.c1.darkened(0.3)
	elif pe == "mocassim" and c.c2.get_luminance() > 0.35: a = Color("6b4327")
	elif pe == "bota": a = Color("4a3226") if c.ro.moda in ["sarja", "tweed", "canelado"] else Color("2a2324")
	if c.ro.has("cor_pe"): a = Color(c.ro.cor_pe)
	s.em(Vector2(tor.x, chao), k, 9.0 * -l, l < 0)
	if salto:
		var peito := Svg.curva(PackedVector2Array([Vector2(-0.07, -1.0), Vector2(-0.15, -0.62), Vector2(-0.25, -0.3), Vector2(-0.25, -0.05), Vector2(-0.1, 0.16), Vector2(0.12, 0.17), Vector2(0.27, -0.03), Vector2(0.29, -0.32), Vector2(0.31, -0.62), Vector2(0.36, -1.0)]), true)
		s.pinta(Svg.reta([Vector2(-0.07, -0.3), Vector2(0.06, -0.3), Vector2(0.03, 0.1), Vector2(-0.03, 0.1)]), c.esc(a, 0.5))
		m.material = Molde.PELE
		m.parte(peito, 0.8, 0.02)
		s.forma(peito, Svg.hexa(c.pele))
		var d := Svg.curva(PackedVector2Array([Vector2(-0.31, -0.34), Vector2(-0.31, -0.05), Vector2(-0.16, 0.24), Vector2(0.03, 0.36), Vector2(0.2, 0.24), Vector2(0.33, -0.05), Vector2(0.32, -0.34), Vector2(0.24, -0.12), Vector2(0.02, 0.035), Vector2(-0.22, -0.12)]), true)
		m.material = Molde.COURO
		m.parte(peito + d, 0.7, 0.05)
		s.forma(d, Svg.hexa(a))
		s.traco(Svg.curva(PackedVector2Array([Vector2(-0.3, -0.3), Vector2(-0.22, -0.12), Vector2(0.02, 0.035), Vector2(0.24, -0.12), Vector2(0.31, -0.3)])), c.cla(a, 0.4, 0.6), 0.016)
		s.fecha()
		return
	var cano := pe == "bota" and cano_a_vista
	var corpo := PackedVector2Array([Vector2(-0.27, -0.56), Vector2(-0.33, -0.3), Vector2(-0.37, -0.02), Vector2(-0.3, 0.2), Vector2(-0.02, 0.32), Vector2(0.28, 0.24), Vector2(0.43, 0.02), Vector2(0.4, -0.24), Vector2(0.29, -0.56)])
	if cano:
		corpo[0] = Vector2(-0.33, -1.35); corpo[8] = Vector2(0.34, -1.35)
		corpo[1] = Vector2(-0.32, -0.42); corpo[7] = Vector2(0.36, -0.42)
	var d := Svg.curva(corpo, true)
	m.material = Molde.COURO if not casual else Molde.PANO
	# Sola por baixo, um dedo mais larga.
	var sola := Svg.curva(PackedVector2Array([Vector2(-0.3, -0.12), Vector2(-0.385, 0.03), Vector2(-0.325, 0.24), Vector2(-0.02, 0.385), Vector2(0.3, 0.295), Vector2(0.45, 0.05), Vector2(0.38, -0.12)]), true)
	m.parte(d, 0.75, 0.05)
	a = tinta(a)
	s.forma(sola, Svg.hexa(Color("efe8d8") if casual else (c.esc(a, 0.6) if a.get_luminance() < 0.3 else Color("3a2a20"))))
	s.forma(d, Svg.hexa(a))
	s.recorta(d)
	m.bolha(Vector2(0.02, 0.06), 0.3, 0.26, 0.24)
	if casual:
		var t := c.c1 if c.c1.get_luminance() < 0.6 else c.c2
		var ling := Svg.curva(PackedVector2Array([Vector2(-0.13, -0.66), Vector2(0.16, -0.66), Vector2(0.14, -0.1), Vector2(0.02, -0.04), Vector2(-0.1, -0.1)]), true)
		if pe == "corrida":
			s.pinta(d, t.lerp(Color("e8e2d6"), 0.12))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.45, 0.1), Vector2(-0.2, 0.0), Vector2(0.25, 0.0), Vector2(0.5, 0.1), Vector2(0.3, 0.4), Vector2(-0.3, 0.4)]), true), t.darkened(0.25))
			s.traco(Svg.curva(PackedVector2Array([Vector2(0.42, -0.3), Vector2(0.24, -0.05), Vector2(0.36, 0.12)])), Color("f06a35"), 0.08)
			s.traco(Svg.curva(PackedVector2Array([Vector2(-0.38, -0.3), Vector2(-0.2, -0.05), Vector2(-0.32, 0.12)])), Color("f06a35"), 0.08)
		else:
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.3, 0.02), Vector2(0.02, -0.06), Vector2(0.36, 0.04), Vector2(0.3, 0.26), Vector2(-0.02, 0.33), Vector2(-0.3, 0.22)]), true), a.lightened(0.25))
			for l2 in [-1.0, 1.0]: s.traco(Svg.reta([Vector2(0.03 + l2 * 0.4, -0.22), Vector2(0.03 + l2 * 0.2, -0.02)], false), t, 0.075)
		s.pinta(ling, a.darkened(0.12) if pe == "tenis" else t.darkened(0.4))
		for i in 5:
			var y := -0.52 + 0.105 * i
			var wl := lerpf(0.14, 0.17, i / 4.0)
			s.traco(Svg.reta([Vector2(0.02 - wl, y), Vector2(0.02 + wl, y + 0.06)], false), Color("fffdf6"), 0.045)
			s.traco(Svg.reta([Vector2(0.02 + wl, y), Vector2(0.02 - wl, y + 0.06)], false), Color("fffdf6"), 0.045)
	elif cano:
		s.traco(Svg.curva(PackedVector2Array([Vector2(-0.34, 0.06), Vector2(0.02, -0.06), Vector2(0.4, 0.06)])), c.esc(a, 0.6, 0.7), 0.026)
		m.prega(PackedVector2Array([Vector2(-0.32, -0.42), Vector2(0.0, -0.3), Vector2(0.34, -0.42)]), 0.09, 0.25)
		m.prega(PackedVector2Array([Vector2(-0.32, -0.6), Vector2(0.05, -0.5), Vector2(0.34, -0.64)]), 0.08, 0.2)
		for i in 7:
			var y := -1.2 + 0.145 * i
			s.traco(Svg.reta([Vector2(-0.1, y), Vector2(0.12, y + 0.08)], false), Color("1a1514") if a.get_luminance() > 0.12 else Color("5c4a3c"), 0.032)
			s.traco(Svg.reta([Vector2(0.12, y), Vector2(-0.1, y + 0.08)], false), Color("1a1514") if a.get_luminance() > 0.12 else Color("5c4a3c"), 0.032)
	else:
		var faixa := Svg.curva(PackedVector2Array([Vector2(-0.34, -0.22), Vector2(0.02, -0.32), Vector2(0.4, -0.2), Vector2(0.38, -0.05), Vector2(0.02, -0.16), Vector2(-0.35, -0.07)]), true)
		s.traco(Svg.curva(PackedVector2Array([Vector2(-0.24, -0.1), Vector2(-0.25, 0.12), Vector2(0.02, 0.22), Vector2(0.3, 0.12), Vector2(0.29, -0.1)])), c.esc(a, 0.6, 0.7), 0.024)
		s.pinta(faixa, c.cla(a, 0.04))
		s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.16, -0.62), Vector2(0.2, -0.62), Vector2(0.15, -0.36), Vector2(0.02, -0.31), Vector2(-0.11, -0.36)]), true), c.esc(a, 0.72))
	s.fecha()
	s.traco(Svg.curva(PackedVector2Array([Vector2(-0.38, 0.05), Vector2(-0.3, 0.215), Vector2(-0.02, 0.335), Vector2(0.29, 0.255), Vector2(0.44, 0.05)])), c.esc(a, 0.5, 0.6), 0.018)
	s.fecha()


# ---------------------------------------------------------------- pregas do tronco

## tipo: firme (paletó, couro), mole (camisa, malha), justa (canelado, uniforme de herói) ou seda.
static func pregas_tronco(c: Corpo, tipo: String, barra: float, folga: float, forca := 1.0) -> void:
	var m := c.s.molde
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(c.p.semente), tipo, "tronco"])
	var ch := c.ch
	var ci := c.ci + folga
	var f := forca * {"firme": 0.62, "mole": 1.0, "justa": 0.45, "seda": 1.0}[tipo] as float
	volume_tronco(c, 0.65 if tipo == "firme" else 1.0)
	var yb := c.y(barra)
	for l in [-1.0, 1.0]:
		var sov := Vector2(l * (ch + folga * 0.6), 2.66)
		if tipo != "seda":
			for i in 3:
				var forte := rng.randf_range(0.45, 1.0)
				var al := Vector2(l * ch * (rng.randf_range(0.42, 0.66) - 0.13 * i), c.y(0.165 + 0.04 * i))
				m.prega(PackedVector2Array([sov + Vector2(0, 0.14 * i), sov.lerp(al, 0.5) + Vector2(0, 0.14 - 0.04 * i), al]), 0.19 - 0.02 * i, 0.18 * f * forte, l)
			m.prega(PackedVector2Array([Vector2(l * (c.so - 0.42), 1.98), Vector2(l * ch * 0.86, 2.4), Vector2(l * ch * 0.74, 2.95)]), 0.14, 0.12 * f, -l)
		if tipo in ["mole", "justa"]:
			for i in 3:
				var y0 := c.y(0.255 + 0.032 * i) + rng.randf_range(-0.05, 0.05)
				m.prega(PackedVector2Array([Vector2(l * (ci + 0.02), y0), Vector2(l * ci * 0.6, y0 + 0.17), Vector2(l * ci * rng.randf_range(0.1, 0.5), y0 + 0.13)]), 0.15, 0.16 * f * rng.randf_range(0.4, 1.0), l)
		if tipo == "firme" and barra > 0.32:
			for i in 2:
				var by := c.y(0.288)
				m.prega(PackedVector2Array([Vector2(l * 0.1, by), Vector2(l * ci * 0.55, by + (0.1 if i else -0.16)), Vector2(l * (ci + 0.02), by + (0.4 if i else -0.42))]), 0.15, 0.13 * f, l * (1.0 if i else -1.0))
			m.prega(PackedVector2Array([Vector2(l * ci * 0.8, c.y(0.31)), Vector2(l * c.qu * 0.8, lerpf(c.y(0.31), yb, 0.6)), Vector2(l * c.qu * 0.86, yb)]), 0.24, 0.13 * f, l)
	if tipo == "mole" and barra > 0.36:
		for i in 5:
			var x := lerpf(-0.82, 0.82, i / 4.0) * c.qu + rng.randf_range(-0.09, 0.09)
			m.prega(PackedVector2Array([Vector2(x * 0.84, c.y(0.315) + rng.randf_range(-0.2, 0.2)), Vector2(x * 0.95, lerpf(c.y(0.32), yb, 0.55)), Vector2(x * 1.04, yb + 0.12)]), 0.22, 0.13 * f * rng.randf_range(0.4, 1.0), signf(x) if x != 0.0 else 1.0)
	if tipo == "seda":
		for i in 4:
			var y0 := c.y(0.135 + 0.03 * i)
			var x := ch * (0.95 - 0.05 * i)
			m.prega(PackedVector2Array([Vector2(-x, y0 - 0.12), Vector2(-x * 0.35, y0 + 0.24 + 0.03 * i), Vector2(x * 0.45, y0 + 0.2 + 0.03 * i), Vector2(x, y0 - 0.16)]), 0.15, 0.14 * f, 1.0)
		for i in 6:
			var u := lerpf(-0.8, 0.8, i / 5.0) + rng.randf_range(-0.05, 0.05)
			m.prega(PackedVector2Array([Vector2(u * ci, c.y(0.31)), Vector2(u * ci * 0.98, c.y(0.265)), Vector2(u * ch * 0.8, c.y(0.235))]), 0.13, 0.1 * f, signf(u))


## Peito, busto, barriga e cintura por baixo da roupa.
static func volume_tronco(c: Corpo, k := 1.0) -> void:
	var m := c.s.molde
	if m.volume_feito: return
	m.volume_feito = true
	var adulto := not c.p.has("crianca") and float(c.p.idade) >= 18.0
	var masc := 1.0 - c.fem
	m.bolha(Vector2(0, c.y(0.285)), c.ci * 0.8, 1.35, (0.06 + 0.3 * c.gord) * k)
	if not adulto: return
	for l in [-1.0, 1.0]:
		if masc > 0.5:
			m.bolha(Vector2(l * c.ch * 0.46, 2.9), 0.62, 0.55, (0.1 + 0.16 * c.mus + 0.08 * c.gord) * k)
		else:
			var b := clampf(1.0 + 0.55 * float(c.p.get("busto", 0.0)) + 0.2 * c.gord, 0.5, 1.6)
			var q := Vector2(l * c.ch * 0.46, 3.1 + 0.12 * c.p.idoso)
			m.bolha(q, c.ch * 0.5 * sqrt(b), 0.56 * sqrt(b), 0.3 * b * k)
			m.bolha(q + Vector2(0, 0.66 * sqrt(b)), c.ch * 0.42, 0.2, -0.13 * b * k)
	if masc < 0.5: m.bolha(Vector2(0, 3.05), 0.13, 0.5, -0.1 * k)
