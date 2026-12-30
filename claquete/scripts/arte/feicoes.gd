class_name Feicoes
extends RefCounted
## Olhos, sobrancelhas, nariz, boca e pelos em detalhe, para assentar na pele esculpida de Relevo. Tudo segue o mesmo Rosto.
## Fios vão juntos num caminho só por cor: centenas deles custam o mesmo que um traço.


static func _pelo(d: PackedStringArray, a: Vector2, dir: Vector2, comp: float, curva: float) -> void:
	var b := a + dir * comp * 0.55 + dir.orthogonal() * curva * comp
	d.append("M%sQ%s %s" % [Svg.pt(a), Svg.pt(b), Svg.pt(a + dir * comp)])


static func _traca(s: Svg, d: PackedStringArray, c: Color, larg: float) -> void:
	if d.size(): s.traco("".join(d), c, larg)


## Pelo que nasce grosso e termina em ponta, como cílio e fio de sobrancelha: duas curvas que se encontram.
static func _ponta(d: PackedStringArray, a: Vector2, dir: Vector2, comp: float, curva: float, larg: float) -> void:
	var n := dir.orthogonal()
	var meio := a + dir * comp * 0.55 + n * curva * comp
	var fim := a + dir * comp
	var g := n * larg * 0.5
	d.append("M%sQ%s %sQ%s %sZ" % [Svg.pt(a - g), Svg.pt(meio - g * 0.7), Svg.pt(fim), Svg.pt(meio + g * 0.7), Svg.pt(a + g)])


static func _enche(s: Svg, d: PackedStringArray, c: Color) -> void:
	if d.size(): s.pinta("".join(d), c)


## Ponto de uma linha, de 0 a 1 em todo o comprimento.
static func _em(p: PackedVector2Array, t: float) -> Vector2:
	var k := clampf(t, 0.0, 0.9999) * (p.size() - 1)
	return p[int(k)].lerp(p[int(k) + 1], k - int(k))


static func olho(r: Rosto, l: float) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var fem := r.fem
	var velho := r.velho
	var ido: float = p.get("idoso", 0.0)
	var sor := maxf(ex.get("sorriso", 0.0), 0.0)
	var tam: float = 1.0 + 0.125 * p.olho_tam + 0.05 * fem
	var cx := r.olho_x
	var w := 0.141 * tam
	var pisca: float = clampf(ex.get("pisca", 0.0) + 0.1 * sor, 0.0, 1.0)
	var dif := l * float(p.get("assimetria", 0.0))
	var abre: float = (1.0 + 0.07 * dif + 0.2 * p.olho_abre + 0.35 * ex.get("arregala", 0.0) - 0.15 * velho - 0.1 * ido) * (1.0 - pisca)
	var hs := (0.067 + 0.006 * fem) * tam * abre
	var hi := 0.036 * tam * (1.0 - 0.75 * pisca) * (1.0 - 0.3 * sor)
	var dobra: float = p.palpebra
	var capuz: float = clampf(float(p.get("olho_caido", 0.0)) + 0.55 * maxf(velho - 0.45, 0.0) + 0.5 * ido, 0.0, 1.0)     # pele que cai por cima da dobra, do meio para fora
	var giro: float = 0.1 * p.olho_giro + 0.045 * fem + 0.02 - 0.05 * velho + 0.05 * maxf(0.0, -dobra)
	var co := cos(giro)
	var se := sin(giro)
	var q := func(u: float, v: float) -> Vector2:
		var x := u * w
		return r.pos(l * (cx + x * co + v * se), v - x * se + 0.007 * dif, -0.012)
	var puxa := maxf(0.0, -dobra)                               # olho sem prega: canto de dentro mais fechado e pálpebra mais reta
	var cima := PackedVector2Array([q.call(-1.0, 0.017 + 0.006 * puxa), q.call(-0.87, -hs * (0.2 - 0.1 * puxa)), q.call(-0.62, -hs * (0.68 - 0.12 * puxa)), q.call(-0.22, -hs * 0.985), q.call(0.18, -hs * 0.97), q.call(0.56, -hs * (0.72 + 0.08 * puxa)), q.call(0.86, -hs * 0.33), q.call(1.03, 0.001)])
	var baixo := PackedVector2Array([q.call(1.03, 0.001), q.call(0.78, hi * 0.66), q.call(0.36, hi), q.call(-0.1, hi * 0.96), q.call(-0.55, hi * 0.72), q.call(-0.84, 0.024), q.call(-1.0, 0.017 + 0.006 * puxa)])
	var make: float = minf(p.sombra, 1.0)
	var escura := float(p.pele)
	var olho_ := Svg.curva(cima) + "L" + Svg.curva(baixo).substr(1) + "Z"
	# Dobra da pálpebra. Entre ela e os cílios a pele é mais clara e corada; na dobra a sombra entra.
	var tem := dobra > -0.45
	var alt: float = maxf(0.034 + 0.018 * dobra + 0.01 * p.olho_fundo + 0.01 * velho, 0.014) * (1.0 - 0.45 * capuz)
	var cai := 0.03 * velho + 0.05 * capuz
	var vinco := PackedVector2Array([q.call(-1.02, -0.008 - alt * 0.15), q.call(-0.8, -hs * 0.4 - alt * 0.75), q.call(-0.4, -hs * 0.93 - alt), q.call(0.1, -hs * 1.02 - alt), q.call(0.55, -hs * 0.8 - alt + cai * 0.45), q.call(0.95, -hs * 0.32 - alt * 0.85 + cai), q.call(1.24, 0.012 - alt * 0.35 + cai)])
	if tem:
		var mov := vinco.duplicate()
		var v2 := cima.duplicate(); v2.reverse()
		var d_mov := Svg.curva(mov) + "L" + Svg.curva(v2).substr(1) + "Z"
		s.forma(d_mov, s.linear(q.call(0.0, -hs - alt), q.call(0.0, -hs * 0.9), [[0.0, Color(r.sombra(0.55), 0.34)], [0.45, Color(r.claro(0.1), 0.2)], [1.0, Color(r.sombra(0.5), 0.3)]]))
	s.borrao(q.call(-0.93, -0.04), 0.075, 0.07, r.sombra(1.05, 0.26 + 0.1 * p.olho_fundo), 14 * l)
	if make > 0.05:
		var tinta := Color(p.get("sombra_cor", "5a3a3a"))
		s.borrao(q.call(0.2, -hs * 0.95 - alt * 0.7), 0.165, 0.055 + 0.03 * make, Color(tinta, make * 0.5), -8.0 * l)
		s.borrao(q.call(0.78, -hs * 0.35 - 0.015), 0.09, 0.045, Color(tinta.darkened(0.25), make * 0.45), -22.0 * l)
	if pisca < 0.93:
		s.recorta(olho_)
		var ce: Vector2 = q.call(0.0, (hi - hs) * 0.42)
		var olhar: Vector2 = ex.get("olhar", Vector2.ZERO)
		var branco := Color("eee9e4").lerp(Color("e3d9cc"), 0.35 * velho + 0.2 * escura)
		s.forma(Svg.oval(ce, 0.4, 0.3), s.radial(ce + Vector2(0.012 * r.luz, 0.012), w * 1.12, [[0.0, branco], [0.5, branco.lerp(Color("d3c4bb"), 0.35)], [0.8, Color("b9a39b")], [1.0, Color("8d6f68")]]))
		var ic: Vector2 = q.call(-0.02, -hs * 0.24) + Vector2(olhar.x * 0.055 + r.sy * 0.012, olhar.y * 0.028 + 0.002)
		var ra := 0.0545 * tam * float(p.get("iris", 1.0))
		var qual: String = p.olhos2 if l > 0.0 and p.get("olhos2", "") != "" else p.olhos
		var cor := Color(Fisico.OLHOS.get(qual, qual))
		var fundo_i := cor.darkened(0.5)
		s.borrao(ic, ra * 1.22, ra * 1.22, Color(0.16, 0.1, 0.1, 0.42))
		s.forma(Svg.oval(ic, ra, ra), s.radial(ic + Vector2(-ra * 0.3 * r.luz, ra * 0.5), ra * 1.5, [[0.0, cor.lightened(0.34)], [0.3, cor.lightened(0.12)], [0.62, cor.darkened(0.12)], [0.85, fundo_i], [1.0, cor.darkened(0.75)]]))
		# Fibras da íris: um anel claro em volta da pupila, raios que se abrem e a borda escura.
		var cla := PackedStringArray(); var esc := PackedStringArray(); var anel := PackedStringArray()
		var rn := RandomNumberGenerator.new()
		rn.seed = int(p.semente) + int(l)
		for i in 60:
			var d := Vector2.from_angle(i / 60.0 * TAU + rn.randf_range(-0.05, 0.05))
			var a := ra * rn.randf_range(0.4, 0.5)
			var b := ra * rn.randf_range(0.64, 0.94)
			(cla if i % 2 else esc).append("M%sL%s" % [Svg.pt(ic + d * a), Svg.pt(ic + d * b)])
			if i % 3 == 0: anel.append("M%sL%s" % [Svg.pt(ic + d * ra * 0.36), Svg.pt(ic + d * ra * rn.randf_range(0.5, 0.62))])
		_traca(s, esc, Color(cor.darkened(0.62), 0.5), 0.0042)
		_traca(s, cla, Color(cor.lightened(0.48), 0.4), 0.0034)
		_traca(s, anel, Color(cor.lerp(Color("c98a3a"), 0.5).lightened(0.2), 0.5), 0.0042)
		s.traco(Svg.oval(ic, ra * 0.955, ra * 0.955), Color(cor.darkened(0.85), 0.6), ra * 0.11)
		s.borrao(ic, ra * 0.56, ra * 0.56, Color(0.03, 0.02, 0.02, 0.85))
		s.pinta(Svg.oval(ic, ra * 0.37, ra * 0.37), Color("060404"))
		# Sombra que a pálpebra faz no olho, canto rosado e a linha úmida embaixo.
		var desc := PackedVector2Array()
		for v in cima: desc.append(v + Vector2(0, 0.007))
		s.suave(Svg.curva(desc), Color(0.09, 0.045, 0.045, 0.78), 0.034, 6)
		s.borrao(q.call(1.0, 0.0), 0.05, 0.05, Color(0.3, 0.14, 0.12, 0.42))
		s.suave(Svg.curva(baixo), Color(0.6, 0.3, 0.27, 0.45), 0.01, 3)
		s.borrao(q.call(-0.94, 0.012), 0.03, 0.021, Color(0.78, 0.42, 0.38, 0.9))
		s.borrao(q.call(-0.945, 0.007), 0.009, 0.007, Color(1, 0.92, 0.9, 0.6))
		# Reflexo da luz da cena, o rebatido do lado oposto e um ponto úmido.
		var rf := ic + Vector2(0.018 * r.luz, -0.019) * tam
		s.borrao(rf, ra * 0.34, ra * 0.36, Color(1, 1, 1, 0.35))
		s.forma(Svg.ret(rf.x - ra * 0.16, rf.y - ra * 0.2, ra * 0.32, ra * 0.38, ra * 0.12), Svg.hexa(Color.WHITE), 0.94, 'transform="rotate(%s %s)"' % [Svg.g(-14 * r.luz), Svg.pt(rf)])
		s.borrao(ic + Vector2(-0.02 * r.luz, 0.024), ra * 0.42, ra * 0.3, Color(cor.lightened(0.6), 0.5))
		s.borrao(q.call(-0.55, hi * 0.35), 0.026, 0.009, Color(1, 1, 1, 0.3))
		s.fecha()
		# Espessura da pálpebra de baixo: filete claro e úmido.
		s.traco(Svg.curva(baixo.slice(1, 6)), Color(Color(1, 0.86, 0.8).lerp(r.pele, 0.35 + 0.3 * escura), 0.5), 0.0075)
		s.suave(Svg.curva(PackedVector2Array([q.call(0.95, 0.012), q.call(0.4, hi + 0.014), q.call(-0.2, hi + 0.013), q.call(-0.75, hi * 0.8 + 0.012)])), r.sombra(0.95, 0.3), 0.012, 3)
	var cilio := Color("140b09").lerp(Fisico.cor_cabelo(p).darkened(0.5), 0.4 if fem < 0.5 else 0.12)
	# Raiz dos cílios: linha escura que engrossa para fora e assenta na pálpebra sem borda dura.
	var gr := 0.0085 + 0.0045 * fem + 0.011 * make
	var fio := cima.duplicate()
	if fem > 0.5 and make > 0.2: fio[7] = q.call(1.1 + 0.07 * make, -0.012 - 0.016 * make)
	s.suave(Svg.curva(cima.slice(1)), Color(cilio, 0.4), 0.012, 3)
	s.pinta(Svg.fita(fio, PackedFloat32Array([0.003, gr * 0.5, gr * 0.85, gr, gr * 1.1, gr * 1.2, gr, 0.003])), Color(cilio, 0.92))
	if pisca < 0.93 or fem > 0.5:
		var su := PackedStringArray(); var de := PackedStringArray()
		var rn := RandomNumberGenerator.new()
		rn.seed = int(p.semente) + 71 + int(l)
		var n := 34 if fem > 0.5 else 22
		for i in n:                                             # em tufos: vizinhos se inclinam para a mesma ponta
			var t := 0.1 + 0.89 * (i + rn.randf_range(0.2, 0.8)) / n
			var a := _em(cima, t) + Vector2(0, -gr * 0.25)
			var tufo := (float(i % 3) - 1.0) * 0.12
			var an := (lerpf(-0.55, 1.02, t) - tufo + rn.randf_range(-0.06, 0.06)) * l
			var comp := (0.019 + 0.019 * fem + 0.018 * make) * (0.55 + 0.75 * t) * rn.randf_range(0.75, 1.1)
			_ponta(su, a, Vector2(sin(an), -cos(an) * 0.7).normalized(), comp, -0.24 * l, 0.0042 + 0.0018 * fem + 0.002 * make)
		for i in int(n * 0.55):
			var t := 0.06 + 0.72 * (i + rn.randf_range(0.2, 0.8)) / (n * 0.55)
			var an := lerpf(0.85, -0.35, t) * l
			_ponta(de, _em(baixo, t) + Vector2(0, 0.002), Vector2(sin(an), 1.0).normalized(), (0.009 + 0.006 * fem + 0.004 * make) * rn.randf_range(0.7, 1.15), 0.2 * l, 0.003)
		_enche(s, su, Color(cilio, 0.62 + 0.26 * fem))
		_enche(s, de, Color(cilio, 0.3 + 0.2 * fem))
	if tem:
		var f := (0.3 + 0.24 * clampf(dobra + 0.45, 0.0, 1.0)) * (1.0 - 0.3 * capuz)
		s.suave(Svg.curva(vinco), r.sombra(1.15, f), 0.013, 4)
		s.traco(Svg.curva(vinco.slice(1, 6)), r.sombra(1.35, f * 0.75), 0.0048)
		if capuz > 0.12:                                        # a sobra de pele desce por fora
			var c := PackedVector2Array([q.call(0.1, -hs * 1.0 - alt * 0.5), q.call(0.6, -hs * 0.62 - 0.004), q.call(0.98, -hs * 0.1 + 0.004), q.call(1.24, 0.045)])
			s.suave(Svg.curva(c), r.sombra(1.1, 0.36 * capuz), 0.014, 4)
	else:
		s.suave(Svg.curva(PackedVector2Array([q.call(-1.14, 0.04), q.call(-1.04, 0.002), q.call(-0.84, -hs * 0.42), q.call(-0.5, -hs * 0.92 - 0.006)])), r.sombra(1.05, 0.34), 0.012, 3)
		s.suave(Svg.curva(PackedVector2Array([q.call(-0.5, -hs * 0.92 - 0.018), q.call(0.1, -hs * 1.02 - 0.018), q.call(0.7, -hs * 0.66 - 0.014), q.call(1.12, 0.0)])), r.sombra(0.9, 0.16), 0.014, 3)
	# Bolsa e sulco de baixo, com o fio de luz na borda de cima.
	var bo := clampf(velho * 0.6 + maxf(0.0, r.gord - 0.7) * 0.35 + 0.35 * float(p.get("bolsa", 0.0)) + 0.1, 0.0, 0.8)
	s.suave(Svg.curva(PackedVector2Array([q.call(-0.98, 0.048), q.call(-0.4, 0.088 + 0.026 * velho), q.call(0.3, 0.094 + 0.026 * velho), q.call(0.86, 0.06)])), r.sombra(0.95, bo * 0.36), 0.014, 3)


static func sobrancelha(r: Rosto, l: float) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var cor := Fisico.cor_cabelo(p).darkened(0.18).lerp(Color("2a1d17"), 0.35)
	var gris: float = p.get("gris", 0.0)
	if gris > 0.55: cor = Fisico.cor_cabelo(p).darkened(0.12)
	elif p.cor in ["platinado", "loiro_claro"]: cor = cor.lerp(Color("6b4a30"), 0.35 + 0.35 * r.fem)      # loira clara de estúdio tem a sobrancelha mais escura
	var y: float = -0.176 + 0.018 * l * float(p.get("assimetria", 0.0)) - 0.03 * p.sob_alt - 0.05 * ex.get("sobr", 0.0) + 0.016 * (1.0 - r.fem) + 0.012 * r.velho
	var arco: float = 0.022 + 0.025 * p.sob_arco + 0.016 * r.fem
	var giro: float = 0.02 * p.sob_giro
	var cenho: float = ex.get("cenho", 0.0) - 0.25 * clampf(-float(p.sob_giro), 0.0, 1.5)
	if ex.get("torto", 0.0) > 0.0 and l == r.luz: y -= 0.042
	var x0: float = 0.108 + 0.02 * p.olho_dist - 0.03 * float(p.get("sob_dist", 0.0)) - 0.022 * maxf(cenho, 0.0)
	var pts := r.linha([[l * x0, y + 0.022 + 0.055 * cenho], [l * (x0 + 0.07), y + 0.002 + 0.03 * cenho], [l * (x0 + 0.16), y - arco * 0.75 + 0.005 * cenho - giro * 0.4], [l * (x0 + 0.245), y - arco - 0.004 * cenho - giro], [l * (x0 + 0.33), y - arco * 0.45 - giro + 0.014], [l * (x0 + 0.4), y + 0.042 - giro]], 0.012)
	var g: float = (0.06 - 0.019 * r.fem) * (1.0 + 0.45 * p.sob_esp + 0.2 * r.velho * (1.0 - r.fem) - 0.18 * p.get("idoso", 0.0) * r.fem - 0.22 * p.get("crianca", 0.0))
	var larg := PackedFloat32Array([g * 0.62, g * 0.98, g, g * 0.82, g * 0.5, 0.004])
	# Sombra dos fios na pele: três fitas cada vez mais estreitas, sem borda. Quem desenha a sobrancelha são os pelos.
	for k in [[1.25, 0.1], [0.95, 0.16], [0.62, 0.2]]:
		var w := PackedFloat32Array()
		for v in larg: w.append(v * k[0])
		s.pinta(Svg.fita(pts, w), Color(cor, k[1]))
	var rn := RandomNumberGenerator.new()
	rn.seed = int(p.semente) + 31 + int(l)
	var lotes := [PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray()]
	for i in int(210 * (1.0 + 0.35 * clampf(p.sob_esp, -0.7, 1.2))):
		var t := pow(rn.randf(), 0.92) * 0.985
		var k := t * (pts.size() - 1)
		var j := mini(int(k), pts.size() - 2)
		var tg := (pts[j + 1] - pts[j]).normalized()
		var meia_ := lerpf(larg[j], larg[j + 1], k - j) * 0.5
		var h := clampf(rn.randfn(0.0, 0.52), -1.0, 1.0)
		var v := pts[j].lerp(pts[j + 1], k - j) + Vector2(0, h * meia_)
		# Na ponta de dentro o fio sobe; no meio deita para fora; os de cima descem e os de baixo sobem até se encontrar.
		var sobe := lerpf(1.25, 0.0, smoothstep(0.0, 0.5, t)) + 0.62 * h * smoothstep(0.1, 0.45, t)
		var dir := (tg * lerpf(0.32, 1.0, smoothstep(0.0, 0.35, t)) + Vector2(0, -sobe * 0.72)).normalized()
		_ponta(lotes[i % 4], v, dir, rn.randf_range(0.03, 0.05) * (1.0 - 0.3 * t) * (1.0 + 0.25 * r.velho * (1.0 - r.fem)), 0.13 * l, 0.005)
	_enche(s, lotes[0], Color(cor.darkened(0.42), 0.78))
	_enche(s, lotes[1], Color(cor.darkened(0.1), 0.8))
	_enche(s, lotes[2], Color(cor, 0.75))
	_enche(s, lotes[3], Color(cor.lightened(0.14).lerp(Color("d8d5d0"), gris * 0.7), 0.6))


static func nariz(r: Rosto) -> void:
	var s := r.s
	var p := r.p
	var y0 := r.nariz_y
	var w := r.nariz_w
	var ar: float = 0.02 * p.nariz_arreb
	var fundo := Fisico.sombra(r.pele, 1.3).lerp(Color("2a0f0a"), 0.5)
	if absf(r.sy) > 0.1:
		var d := signf(r.sy)
		s.suave(Svg.curva(r.linha([[d * 0.06, 0.0, 0.05], [d * 0.045, 0.18, 0.16], [d * 0.055, y0 - 0.09 - ar, 0.24], [d * 0.04, y0 - 0.03 - ar, 0.24]])), r.sombra(1.0, minf(absf(r.sy) * 0.8, 0.35)), 0.014, 3)
	for d in [-1.0, 1.0]:
		var longe := maxf(1.0 - 1.1 * maxf(0.0, d * r.sy), 0.4)
		s.suave(Svg.curva(r.linha([[d * w * 0.96, y0 - 0.1, 0.055], [d * w * 1.06, y0 - 0.055, 0.045], [d * w * 0.98, y0 - 0.005, 0.05], [d * w * 0.8, y0 + 0.014, 0.075]])), r.sombra(1.05, 0.2), 0.012, 4)
		# Narina: vírgula escura de borda macia, com a volta da asa por cima.
		var c := r.pos(d * w * 0.46, y0 - 0.001 - ar * 0.5, 0.14)
		var rx: float = w * 0.23 * longe
		var ry: float = 0.0145 + 0.006 * p.nariz_arreb + 0.004 * float(p.get("nariz_asa", 0.0))
		s.borrao(c, rx * 1.4, ry * 1.9, Color(fundo, 0.34), -15 * d)
		var v := PackedVector2Array()
		for q in [[-1.0, 0.35], [-0.55, -0.75], [0.2, -1.0], [0.9, -0.35], [1.0, 0.45], [0.35, 0.62], [-0.45, 0.8]]: v.append(c + Vector2(q[0] * rx * d, q[1] * ry).rotated(deg_to_rad(-13.0 * d)))
		s.pinta(Svg.curva(v, true), Color(fundo.darkened(0.42), 0.55))
		s.borrao(c + Vector2(0.0, -0.001), rx * 0.95, ry * 1.1, Color(fundo.darkened(0.6), 0.9), -15 * d)
	s.suave(Svg.curva(r.linha([[-w * 0.24, y0 + 0.012, 0.14], [0, y0 + 0.03 - ar, 0.18], [w * 0.24, y0 + 0.012, 0.14]])), r.sombra(1.05, 0.2), 0.012, 3)


static func boca(r: Rosto) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var y := r.boca_y
	var w := r.boca_w
	var sup := r.labio_s
	var inf := r.labio_i
	var ab := r.boca_ab
	var sor := maxf(ex.get("sorriso", 0.0), 0.0)
	var lado := r.luz * float(p.get("sorriso_lado", 0.0))
	var torto: float = 0.03 * ex.get("torto", 0.0)
	var bat: float = clampf(p.batom, 0.0, 1.0)
	var lab := r.labio
	var topo := PackedVector2Array(); var meio_s := PackedVector2Array(); var meio_i := PackedVector2Array(); var base := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var u := sin((float(i) / n - 0.5) * PI)
		var c := (r.boca_canto + (lado if u * r.luz > 0.0 else -lado) + (torto if u * r.luz > 0.0 else 0.0)) * u * u
		var m := y - c + (0.007 * exp(-pow(u / 0.14, 2.0)) - 0.005 * exp(-pow((absf(u) - 0.3) / 0.16, 2.0))) * (1.0 - 0.6 * sor)
		var z := 0.03 * (1.0 - u * u)
		topo.append(r.pos(u * w, y - c - sup * Rosto.forma_sup(u, r.labio_arco * (1.0 - 0.5 * sor)), z))
		meio_s.append(r.pos(u * w, m, z))
		meio_i.append(r.pos(u * w, (m if ab < 0.004 else y - c) + ab * pow(maxf(1.0 - u * u, 0.0), 0.62), z))
		base.append(r.pos(u * w, y - c + ab * pow(maxf(1.0 - u * u, 0.0), 0.62) + inf * Rosto.forma_inf(u), z))
	var e := meio_s[0]
	var d := meio_s[n]
	if ab > 0.004:
		var volta := meio_i.duplicate(); volta.reverse()
		s.recorta(Svg.curva(meio_s) + "L" + Svg.curva(volta).substr(1) + "Z")
		s.pinta(Svg.ret(-1, 0, 2, 2), Color("2a0c0d"))
		if ab > 0.09: s.borrao(r.pos(0, y + ab + 0.012), w * 0.62, 0.062, Color(0.7, 0.3, 0.3, 0.95))
		# Dentes: a arcada inteira acompanha o lábio de baixo; as divisões são fios finos e o canto da boca fica no escuro.
		var hd := clampf(ab * 0.98 + 0.012, 0.03, 0.078)
		var marfim := Color("efe7da").lerp(Color("dccba9"), 0.55 * r.velho)
		var vao: float = p.get("dentes", 0.0)
		var larg_d := [0.232, 0.178, 0.17, 0.15, 0.13]
		for l in [-1.0, 1.0]:
			var x := 0.005 * vao
			for i in 5:
				var a: float = x
				x += larg_d[i] * w * 1.04
				var k := i / 4.0
				var yc: float = y - r.boca_canto * pow((a + x) * 0.5 / w, 2.0) * 0.85 - 0.022
				var hh: float = (hd + 0.022) * ([1.0, 0.93, 0.98, 0.9, 0.82][i] - 0.1 * k)
				var v := r.linha([[l * a, yc], [l * x, yc - r.boca_canto * 0.1], [l * (x - 0.002), yc + hh * 0.82], [l * (x - 0.009), yc + hh], [l * (a + 0.007), yc + hh], [l * (a + 0.001), yc + hh * 0.84]], 0.026)
				s.pinta(Svg.curva(v, true, 0.09), marfim.lerp(Color("5f4038"), pow(k, 1.8) * 0.72))
				s.traco(Svg.reta([v[0], v[5]], false), Color(0.42, 0.29, 0.24, 0.34 if i > 0 or vao < 0.05 else 0.95), 0.0035 + (0.011 * vao if i == 0 else 0.0))
		s.borrao(r.pos(0.05 * r.luz, y + hd * 0.35, 0.03), w * 0.4, hd * 0.32, Color(1, 1, 1, 0.35))
		s.suave(Svg.curva(meio_s), Color(0.16, 0.04, 0.04, 0.62), 0.024, 5)
		s.borrao(e, 0.082, 0.055, Color(0.12, 0.03, 0.03, 0.9)); s.borrao(d, 0.082, 0.055, Color(0.12, 0.03, 0.03, 0.9))
		s.fecha()
	var vs := meio_s.duplicate(); vs.reverse()
	var vb := base.duplicate(); vb.reverse()
	var ds := Svg.curva(topo) + "L" + Svg.curva(vs).substr(1) + "Z"
	var di := Svg.curva(meio_i) + "L" + Svg.curva(vb).substr(1) + "Z"
	# A cor e o volume já estão na pele esculpida. O traço dá a borda de quem usa batom e escurece o lábio de cima, que olha para baixo.
	var firme := 0.16 + 0.62 * bat
	var centro_s := r.pos(0, y - sup, 0.03)
	var centro_m := r.pos(0, y + 0.004, 0.03)
	s.forma(ds, s.linear(centro_s, centro_m, [[0.0, Color(lab, firme * 0.75)], [0.45, Color(Fisico.sombra(lab, 0.16), firme)], [1.0, Color(Fisico.sombra(lab, 0.75), 0.4 + 0.4 * bat)]]))
	s.forma(di, s.linear(r.pos(0, y + ab, 0.03), r.pos(0, y + ab + inf, 0.03), [[0.0, Color(Fisico.sombra(lab, 0.5), 0.42 + 0.3 * bat)], [0.3, Color(lab.lightened(0.04), firme)], [0.65, Color(lab.lightened(0.07), firme)], [1.0, Color(Fisico.sombra(lab, 0.3), firme * 0.85)]]))
	# Vincos finos dos lábios, que abrem em leque.
	var rn := RandomNumberGenerator.new()
	rn.seed = int(p.semente) + 9
	var su := PackedStringArray()
	for i in 44:
		var u := rn.randf_range(-0.86, 0.86)
		var c := r.boca_canto * u * u
		var alto := sqrt(1.0 - u * u)
		_ponta(su, r.pos(u * w, y - c + ab * alto + 0.004, 0.03), Vector2(u * 0.4, 1.0).normalized(), inf * rn.randf_range(0.3, 0.72) * alto, 0.06 * signf(u), 0.0045)
		if i % 2: _ponta(su, r.pos(u * w, y - c - 0.003, 0.03), Vector2(u * 0.35, -1.0).normalized(), sup * rn.randf_range(0.3, 0.62) * alto, 0.0, 0.004)
	_enche(s, su, Color(Fisico.sombra(lab, 1.05), 0.17 + 0.08 * r.velho))
	# Brilho úmido quebrado no lábio de baixo.
	for b in [[0.045, 0.42, 0.26, 0.17], [-0.085, 0.4, 0.13, 0.12], [0.115, 0.5, 0.08, 0.09]]:
		s.borrao(r.pos(r.luz * b[0], y + ab + inf * b[1], 0.04), w * b[2], inf * b[3], Color(1, 0.95, 0.92, 0.2 + 0.34 * bat))
	if bat > 0.35: s.borrao(r.pos(r.luz * 0.045, y - sup * 0.62, 0.04), w * 0.22, sup * 0.16, Color(1, 0.93, 0.9, 0.24 * bat))
	# O fio entre os lábios engrossa no meio e nos cantos.
	s.suave(Svg.curva(meio_s), Color(Fisico.sombra(lab, 1.2).darkened(0.35), 0.4), 0.012, 3)
	s.pinta(Svg.fita(meio_s, PackedFloat32Array([0.007, 0.0065, 0.0055, 0.0085, 0.0095, 0.0085, 0.0055, 0.0065, 0.007])), Color(Fisico.sombra(lab, 1.3).darkened(0.55), 0.82))
	for q in [e, d]: s.borrao(q, 0.03, 0.024, r.sombra(1.2, 0.55))


## Barba e bigode em fios. t: linha de Pelos.TIPOS.
static func barba(r: Rosto, fora: PackedVector2Array, dentro: PackedVector2Array, t: Array) -> void:
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var rn := RandomNumberGenerator.new()
	rn.seed = int(r.p.semente) + 5
	var ralo: bool = t[0] < 0.5
	var n := fora.size()
	var comp: float = 0.0095 if ralo else 0.026 + 0.045 * clampf(t[1] * 6.0, 0.0, 1.0) + t[1] * 0.35
	if not ralo:
		var esc := cor.darkened(0.5)
		var a_: float = clampf(0.35 + t[1] * 4.0, 0.35, 0.94) * t[0]
		# A cor de fundo entra em camadas, cada uma começando mais longe da bochecha: a barba nasce sem linha.
		for c in 6:
			var ini := PackedVector2Array()
			for i in n: ini.append(dentro[i].lerp(fora[i], 0.02 + 0.11 * c))
			ini.reverse()
			s.forma(Svg.curva(fora) + "L" + Svg.curva(ini).substr(1) + "Z", s.linear(Vector2(0, 0.1), Vector2(0, 1.0 + t[1]), [[0.0, Color(cor, 0.0)], [0.4, Color(cor.lerp(esc, 0.3), a_ * 0.24)], [1.0, Color(esc, a_ * 0.4)]]))
	# Fio por fio, com a ponta fina. O tom vem da luz: o lado de lá do rosto fica no escuro.
	var lotes := []
	for i in 7: lotes.append(PackedStringArray())
	var meio := (fora[0].x + fora[n - 1].x) * 0.5
	var largo := maxf(absf(fora[n - 1].x - fora[0].x) * 0.5, 0.1)
	var pouco := r.malha < 50.0
	for i in (1500 if pouco else 3000) if ralo else (1500 if pouco else 2800):
		var u := rn.randf() * (n - 1)
		var j := mini(int(u), n - 2)
		var a := dentro[j].lerp(dentro[j + 1], u - j)
		var b := fora[j].lerp(fora[j + 1], u - j)
		var v := rn.randf()
		var beira := absf(u / (n - 1) * 2.0 - 1.0)
		if rn.randf() > lerpf(0.05 if ralo else 0.12, 1.0, smoothstep(0.0, 0.36, v)) * (1.0 if v < 0.94 or not ralo else 0.5): continue
		var q := a.lerp(b, v)
		var dir := ((b - a).normalized() * 0.8 + Vector2(0, 0.55) + Vector2(rn.randf_range(-0.3, 0.3), 0)).normalized()
		var claro_ := 0.5 + 0.42 * clampf((q.x - meio) / largo, -1.0, 1.0) * r.luz + rn.randf_range(-0.34, 0.34) - 0.12 * v
		var k := clampi(int(claro_ * 7.0), 0, 6)
		var c := comp * rn.randf_range(0.6, 1.25) * (1.0 - 0.45 * beira)
		if ralo: _pelo(lotes[k], q, dir, c, rn.randf_range(-0.16, 0.16))
		else: _ponta(lotes[k], q, dir, c * 1.15, rn.randf_range(-0.16, 0.16), 0.0095)
	for i in 7:
		var c := cor.darkened(0.62 - 0.2 * i) if i < 3 else cor.lightened(0.09 * (i - 3))
		if ralo: _traca(s, lotes[i], Color(c, 0.5), 0.0052)
		else: _enche(s, lotes[i], Color(c, 0.86))
	if not ralo: s.borrao(r.pos(0.3 * r.luz, 0.74), 0.2, 0.14, Color(cor.lightened(0.4), 0.12))


static func bigode(r: Rosto, p: PackedVector2Array, w: PackedFloat32Array, l: float, g: float) -> void:
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var rn := RandomNumberGenerator.new()
	rn.seed = int(r.p.semente) + 15 + int(l)
	var ralo := g < 0.5
	if not ralo: s.pinta(Svg.fita(p, w), Color(cor.darkened(0.3), 0.5 * minf(g, 1.0)))
	var lotes := [PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray()]
	for i in 240 if ralo else 360:
		var k := rn.randf() * (p.size() - 1)
		var j := mini(int(k), p.size() - 2)
		var tg := (p[j + 1] - p[j]).normalized()
		var kw := float(k) / (p.size() - 1) * (w.size() - 1)
		var larg := lerpf(w[int(kw)], w[mini(int(kw) + 1, w.size() - 1)], kw - int(kw))
		var c := p[j].lerp(p[j + 1], k - j) + Vector2(0, rn.randf_range(-0.55, 0.4) * larg)
		var dir := (tg * lerpf(0.3, 1.1, k / (p.size() - 1)) + Vector2(0, 0.75)).normalized()
		if ralo: _pelo(lotes[i % 4], c, dir, 0.011 * rn.randf_range(0.7, 1.2), -0.12 * l)
		else: _ponta(lotes[i % 4], c, dir, (0.034 + larg * 0.42) * rn.randf_range(0.7, 1.2), -0.12 * l, 0.0095)
	var cs := [cor.darkened(0.5), cor.darkened(0.2), cor, cor.lightened(0.24)]
	for i in 4:
		if ralo: _traca(s, lotes[i], Color(cs[i], 0.42), 0.0052)
		else: _enche(s, lotes[i], Color(cs[i], 0.85))
