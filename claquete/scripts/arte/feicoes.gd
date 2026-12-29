class_name Feicoes
extends RefCounted
## Olhos, sobrancelhas, nariz, boca e pelos em detalhe, para assentar na pele esculpida de Relevo. Tudo segue o mesmo Rosto.
## Fios vão juntos num caminho só por cor: centenas deles custam o mesmo que um traço.


static func _pelo(d: PackedStringArray, a: Vector2, dir: Vector2, comp: float, curva: float) -> void:
	var b := a + dir * comp * 0.55 + dir.orthogonal() * curva * comp
	d.append("M%sQ%s %s" % [Svg.pt(a), Svg.pt(b), Svg.pt(a + dir * comp)])


static func _traca(s: Svg, d: PackedStringArray, c: Color, larg: float) -> void:
	if d.size(): s.traco("".join(d), c, larg)


static func olho(r: Rosto, l: float) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var fem := r.fem
	var velho := r.velho
	var tam: float = 1.0 + 0.13 * p.olho_tam + 0.05 * fem
	var cx := r.olho_x
	var w := 0.145 * tam
	var pisca: float = clampf(ex.get("pisca", 0.0) + 0.1 * maxf(ex.get("sorriso", 0.0), 0.0), 0.0, 1.0)
	var dif := l * float(p.get("assimetria", 0.0))
	var abre: float = (1.0 + 0.085 * dif + 0.22 * p.olho_abre + 0.35 * ex.get("arregala", 0.0) - 0.16 * velho - 0.1 * p.get("idoso", 0.0)) * (1.0 - pisca)
	var hs := (0.071 + 0.006 * fem) * tam * abre
	var hi := 0.037 * tam * (1.0 - 0.75 * pisca) * (1.0 - 0.25 * maxf(ex.get("sorriso", 0.0), 0.0))
	var dobra: float = p.palpebra
	var giro: float = 0.1 * p.olho_giro + 0.04 * fem - 0.05 * velho + 0.05 * maxf(0.0, -dobra)
	var q := func(u: float, v: float) -> Vector2:
		var x := u * w
		return r.pos(l * (cx + x * cos(giro) + v * sin(giro)), v - x * sin(giro) + 0.008 * dif, -0.02)
	var cima := PackedVector2Array([q.call(-1.0, 0.018), q.call(-0.7, -hs * 0.6), q.call(-0.2, -hs), q.call(0.4, -hs * 0.9), q.call(0.82, -hs * 0.42), q.call(1.04, 0.002)])
	var baixo := PackedVector2Array([q.call(1.04, 0.002), q.call(0.62, hi * 0.82), q.call(0.05, hi), q.call(-0.55, hi * 0.72), q.call(-1.0, 0.018)])
	# Volume da pálpebra: sombra no canto de dentro, pele iluminada no meio.
	s.borrao(q.call(-0.95, -0.05), 0.09, 0.085, r.sombra(1.0, 0.34 + 0.1 * p.olho_fundo), 14 * l)
	s.borrao(q.call(0.15, -hs - 0.026), 0.17, 0.045, r.sombra(0.85, 0.26 + 0.08 * p.olho_fundo))
	var make: float = p.sombra
	if make > 0.05:
		s.borrao(q.call(0.2, -hs * 1.05 - 0.02), 0.18, 0.07, Color(Color(p.get("sombra_cor", "5a3a3a")), minf(make, 1.0) * 0.5))
	var olho_ := Svg.curva(cima) + "L" + Svg.curva(baixo).substr(1) + "Z"
	if pisca < 0.93:
		s.recorta(olho_)
		var ce: Vector2 = q.call(0, 0)
		s.forma(Svg.oval(ce, 0.4, 0.3), s.radial(ce + Vector2(0.03 * r.luz, 0.01), w * 1.15, [[0.0, Color("f1ece7")], [0.5, Color("e6ded8")], [0.85, Color("c4b1a9")], [1.0, Color("9a8077")]]))
		var olhar: Vector2 = ex.get("olhar", Vector2.ZERO)
		var ic: Vector2 = ce + Vector2(olhar.x * 0.06 + r.sy * 0.014, olhar.y * 0.03 - 0.013)
		var ra := 0.0625 * tam * float(p.get("iris", 1.0))
		var qual: String = p.olhos2 if l > 0.0 and p.get("olhos2", "") != "" else p.olhos
		var cor := Color(Fisico.OLHOS.get(qual, qual))
		s.borrao(ic, ra * 1.28, ra * 1.28, Color(0.12, 0.08, 0.08, 0.5))
		s.forma(Svg.oval(ic, ra, ra), s.radial(ic + Vector2(-ra * 0.2 * r.luz, ra * 0.42), ra * 1.35, [[0.0, cor.lightened(0.3)], [0.42, cor.lerp(cor.lightened(0.12), 0.5)], [0.75, cor.darkened(0.36)], [1.0, cor.darkened(0.78)]]))
		# Fibras da íris: claras perto da pupila, escuras na borda.
		var cla := PackedStringArray(); var esc := PackedStringArray()
		var rn := RandomNumberGenerator.new()
		rn.seed = int(p.semente) + int(l)
		for i in 44:
			var d := Vector2.from_angle(i / 44.0 * TAU + rn.randf_range(-0.05, 0.05))
			var a := ra * rn.randf_range(0.4, 0.52)
			var b := ra * rn.randf_range(0.62, 0.92)
			(cla if i % 2 else esc).append("M%sL%s" % [Svg.pt(ic + d * a), Svg.pt(ic + d * b)])
		_traca(s, esc, Color(cor.darkened(0.6), 0.5), 0.0055)
		_traca(s, cla, Color(cor.lightened(0.5), 0.42), 0.0045)
		s.traco(Svg.oval(ic, ra * 0.95, ra * 0.95), Color(cor.darkened(0.82), 0.55), ra * 0.13)
		s.borrao(ic, ra * 0.58, ra * 0.58, Color(0.03, 0.02, 0.02, 0.9))
		s.pinta(Svg.oval(ic, ra * 0.38, ra * 0.38), Color("070505"))
		# Sombra que a pálpebra faz no olho e a linha úmida embaixo.
		var desc := PackedVector2Array()
		for v in cima: desc.append(v + Vector2(0, 0.008))
		s.suave(Svg.curva(desc), Color(0.1, 0.045, 0.04, 0.72), 0.036, 5)
		s.suave(Svg.curva(baixo), Color(0.55, 0.3, 0.27, 0.4), 0.012, 3)
		s.borrao(q.call(-0.98, 0.016), 0.034, 0.024, Color(0.72, 0.36, 0.32, 0.8))
		# Reflexo da janela de luz e o rebatido do lado oposto.
		var rf := ic + Vector2(0.021 * r.luz, -0.021)
		s.forma(Svg.ret(rf.x - ra * 0.2, rf.y - ra * 0.24, ra * 0.4, ra * 0.44, ra * 0.13), Svg.hexa(Color.WHITE), 0.92, 'transform="rotate(%s %s)"' % [Svg.g(-12 * r.luz), Svg.pt(rf)])
		s.borrao(ic + Vector2(-0.022 * r.luz, 0.026), ra * 0.36, ra * 0.26, Color(cor.lightened(0.65), 0.55))
		s.fecha()
		s.traco(Svg.curva(PackedVector2Array([baixo[1] + Vector2(0, -0.0015), baixo[2] + Vector2(0, -0.0015), baixo[3] + Vector2(0, -0.0015)])), Color(1, 0.93, 0.9, 0.38), 0.006)
	var cilio := Color("160d0a").lerp(Fisico.cor_cabelo(p).darkened(0.5), 0.35 if fem < 0.5 else 0.15)
	var pint := minf(make, 1.0)
	# Raiz dos cílios: linha escura fina que engrossa para fora.
	var gr := 0.012 + 0.006 * fem + 0.012 * pint
	var fio := cima.duplicate()
	if fem > 0.5 and pint > 0.2: fio[5] = q.call(1.1 + 0.08 * pint, -0.012 - 0.018 * pint)
	s.suave(Svg.curva(cima), Color(cilio, 0.35), 0.014, 3)
	s.pinta(Svg.fita(fio, PackedFloat32Array([0.004, gr * 0.7, gr, gr * 1.15, gr, 0.004])), Color(cilio, 0.9))
	if pisca < 0.9:
		var su := PackedStringArray(); var de := PackedStringArray()
		var n := 17 if fem > 0.5 else 12
		for i in n:
			var t := (i + 0.5) / n
			var k := t * 5.0
			var a := cima[int(k)].lerp(cima[mini(int(k) + 1, 5)], k - int(k)) + Vector2(0, -gr * 0.3)
			var an := lerpf(-0.45, 0.95, t) * l
			var comp := (0.024 + 0.022 * fem + 0.016 * pint) * (0.65 + 0.7 * t) * (1.0 if i % 2 else 0.8)
			_pelo(su, a, Vector2(sin(an), -cos(an) * 0.62).normalized(), comp, -0.22 * l)
			if i % 2 == 0:
				var b := baixo[4 - int(t * 3.99)].lerp(baixo[3 - int(t * 3.99)], t * 3.99 - int(t * 3.99))
				_pelo(de, b, Vector2(sin(an) * 0.8, 1.0).normalized(), 0.011 + 0.004 * fem, 0.2 * l)
		_traca(s, su, Color(cilio, 0.5 + 0.3 * fem), 0.005)
		_traca(s, de, Color(cilio, 0.22 + 0.1 * fem), 0.0035)
	# Dobra da pálpebra: some nos olhos sem prega, cai com a idade.
	if dobra > -0.45:
		var alt: float = 0.026 + 0.018 * dobra + 0.012 * p.olho_fundo
		var cai := 0.035 * velho
		var d := Svg.curva(PackedVector2Array([q.call(-0.84, -0.018 - alt * 0.4), q.call(-0.5, -hs * 0.76 - alt), q.call(0.0, -hs - alt), q.call(0.52, -hs * 0.86 - alt + cai * 0.6), q.call(1.06, -0.024 - alt * 0.3 + cai)]))
		var f := 0.22 + 0.3 * clampf(dobra + 0.45, 0.0, 1.0)
		s.suave(d, r.sombra(1.1, f), 0.012, 3)
		s.traco(d, r.sombra(1.25, f * 0.8), 0.006)
	else:
		s.suave(Svg.curva(PackedVector2Array([q.call(-1.12, 0.04), q.call(-1.02, 0.0), q.call(-0.8, -hs * 0.45)])), r.sombra(1.0, 0.35), 0.012, 3)
	var bo := clampf(velho * 0.75 + maxf(0.0, r.gord - 0.7) * 0.4 + 0.12, 0.0, 0.8)
	s.suave(Svg.curva(PackedVector2Array([q.call(-0.98, 0.05), q.call(-0.35, 0.09 + 0.03 * velho), q.call(0.35, 0.092 + 0.03 * velho), q.call(0.9, 0.055)])), r.sombra(0.95, bo * 0.42), 0.014, 3)


static func sobrancelha(r: Rosto, l: float) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var cor := Fisico.cor_cabelo(p).darkened(0.18).lerp(Color("2a1d17"), 0.35)
	if p.get("gris", 0.0) > 0.55: cor = Fisico.cor_cabelo(p).darkened(0.12)
	var y: float = -0.178 + 0.021 * l * float(p.get("assimetria", 0.0)) - 0.03 * p.sob_alt - 0.05 * ex.get("sobr", 0.0) + 0.016 * (1.0 - r.fem) + 0.012 * r.velho
	var arco: float = 0.024 + 0.025 * p.sob_arco + 0.018 * r.fem
	var giro: float = 0.02 * p.sob_giro
	var cenho: float = ex.get("cenho", 0.0) - 0.25 * clampf(-float(p.sob_giro), 0.0, 1.5)
	if ex.get("torto", 0.0) > 0.0 and l == r.luz: y -= 0.045
	var x0: float = 0.112 + 0.02 * p.olho_dist - 0.03 * float(p.get("sob_dist", 0.0)) - 0.022 * maxf(cenho, 0.0)
	var pts := r.linha([[l * x0, y + 0.02 + 0.055 * cenho], [l * (x0 + 0.1), y - arco * 0.6 + 0.02 * cenho], [l * (x0 + 0.22), y - arco - 0.005 * cenho - giro], [l * (x0 + 0.33), y - arco * 0.35 - giro + 0.02], [l * (x0 + 0.4), y + 0.045 - giro]], 0.015)
	var g: float = (0.054 - 0.018 * r.fem) * (1.0 + 0.45 * p.sob_esp + 0.25 * r.velho * (1.0 - r.fem) - 0.18 * p.get("idoso", 0.0) * r.fem - 0.22 * p.get("crianca", 0.0))
	# Cor de base esfumada; quem desenha a sobrancelha são os fios.
	s.pinta(Svg.fita(pts, PackedFloat32Array([g * 0.5, g * 1.0, g, g * 0.66, 0.004])), Color(cor, 0.26))
	s.pinta(Svg.fita(pts, PackedFloat32Array([g * 0.2, g * 0.6, g * 0.66, g * 0.4, 0.004])), Color(cor, 0.34))
	var rn := RandomNumberGenerator.new()
	rn.seed = int(p.semente) + 31 + int(l)
	var a_ := PackedStringArray(); var b_ := PackedStringArray(); var c_ := PackedStringArray()
	for i in int(74 * (1.0 + 0.35 * maxf(p.sob_esp, -0.6))):
		var t := pow(rn.randf(), 0.9)
		var k := t * (pts.size() - 1)
		var j := mini(int(k), pts.size() - 2)
		var v := pts[j].lerp(pts[j + 1], k - j)
		var tg := (pts[j + 1] - pts[j]).normalized()
		var larg: float = g * [0.75, 1.0, 1.0, 0.66, 0.1][j] * 0.5
		var h := rn.randf_range(-1.0, 1.0)
		v += Vector2(0, h * larg)
		# De dentro para fora o fio deita; os de cima descem e os de baixo sobem.
		var dir := (tg * lerpf(0.35, 1.0, minf(t * 2.2, 1.0)) + Vector2(0, -1) * lerpf(1.0, 0.12 - 0.25 * h * -1.0, minf(t * 1.8, 1.0))).normalized()
		_pelo([a_, b_, c_][i % 3], v, dir, rn.randf_range(0.03, 0.052) * (1.0 - 0.25 * t), 0.12 * l)
	_traca(s, a_, Color(cor, 0.75), 0.0075)
	_traca(s, b_, Color(cor.darkened(0.4), 0.7), 0.006)
	_traca(s, c_, Color(cor.lightened(0.16), 0.55), 0.005)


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
		s.suave(Svg.curva(r.linha([[d * w * 0.86, y0 - 0.115, 0.07], [d * w * 1.02, y0 - 0.07, 0.05], [d * w * 1.02, y0 - 0.02, 0.05], [d * w * 0.8, y0 + 0.01, 0.08]])), r.sombra(1.15, 0.42), 0.013, 4)
		# Narina: vírgula escura de borda macia.
		var c := r.pos(d * w * 0.46, y0 - 0.002 - ar * 0.5, 0.14)
		var rx: float = w * 0.25 * longe
		var ry: float = 0.0165 + 0.006 * p.nariz_arreb
		s.borrao(c, rx * 1.5, ry * 2.1, Color(fundo, 0.62), -14 * d)
		s.borrao(c + Vector2(0, -0.002), rx * 1.05, ry * 1.35, Color(fundo.darkened(0.45), 0.95), -14 * d)
	s.suave(Svg.curva(r.linha([[-w * 0.24, y0 + 0.012, 0.14], [0, y0 + 0.03 - ar, 0.18], [w * 0.24, y0 + 0.012, 0.14]])), r.sombra(1.1, 0.4), 0.012, 3)


static func boca(r: Rosto) -> void:
	var s := r.s
	var p := r.p
	var ex := r.ex
	var fem := r.fem
	var velho := r.velho
	var y := r.boca_y
	var sor: float = ex.get("sorriso", 0.0)
	var abre: float = ex.get("abre", 0.0)
	var w: float = 0.218 * (1.0 + 0.13 * p.boca_larg) * (1.0 + 0.2 * maxf(sor, 0.0) - 0.12 * abre * float(sor < 0.3))
	var sup: float = 0.05 * (1.0 + 0.45 * p.labio_sup + 0.16 * fem - 0.42 * velho) * (1.0 - 0.3 * maxf(sor, 0.0))
	var inf: float = 0.071 * (1.0 + 0.42 * p.labio_inf + 0.14 * fem - 0.32 * velho) * (1.0 - 0.22 * maxf(sor, 0.0))
	var ab := 0.2 * abre + (0.05 * smoothstep(0.5, 0.9, sor) if abre == 0.0 else 0.0)
	var meio := -0.05 * sor + 0.008
	var lado := r.luz * float(p.get("sorriso_lado", 0.0))
	var canto := meio - lado
	var ce: float = meio + lado - (0.03 * ex.get("torto", 0.0))
	var arco: float = 0.018 * (1.0 + 0.6 * p.labio_arco)
	var bat: float = clampf(p.batom, 0.0, 1.0)
	var lab := r.pele.lerp(Color(0.62, 0.2, 0.2), 0.3 + 0.1 * fem).darkened(0.07 + 0.12 * p.pele)
	lab = lab.lerp(Color(p.get("batom_cor", "a8323c")), bat * 0.8)
	var e := r.pos(-w, y + (ce if r.luz < 0 else canto), 0.0)
	var d := r.pos(w, y + (canto if r.luz < 0 else ce), 0.0)
	var topo := r.linha([[-w * 0.62, y - sup * 0.55 + canto * 0.45], [-w * 0.24, y - sup - arco * 0.5], [0, y - sup + arco * 0.5], [w * 0.24, y - sup - arco * 0.5], [w * 0.62, y - sup * 0.55 + canto * 0.45]], 0.03)
	var meio_s := r.linha([[-w * 0.55, y + canto * 0.38 - 0.002], [-w * 0.2, y - 0.006], [0, y + 0.007], [w * 0.2, y - 0.006], [w * 0.55, y + canto * 0.38 - 0.002]], 0.03)
	var meio_i := r.linha([[-w * 0.6, y + ab * 0.72 + canto * 0.38], [-w * 0.25, y + ab], [0, y + ab + 0.004], [w * 0.25, y + ab], [w * 0.6, y + ab * 0.72 + canto * 0.38]], 0.03)
	var base := r.linha([[-w * 0.6, y + ab + inf * 0.62 + canto * 0.2], [-w * 0.27, y + ab + inf * 0.98], [0, y + ab + inf * 1.04], [w * 0.27, y + ab + inf * 0.98], [w * 0.6, y + ab + inf * 0.62 + canto * 0.2]], 0.03)
	s.borrao(r.pos(0, y + ab + inf + 0.05), 0.16, 0.045, r.sombra(0.95, 0.4))
	if ab > 0.004:
		var dentro := PackedVector2Array([e])
		dentro.append_array(meio_s); dentro.append(d)
		var volta := meio_i.duplicate(); volta.reverse()
		var c := Svg.curva(dentro) + "L" + Svg.curva(PackedVector2Array([d]) + volta + PackedVector2Array([e])).substr(1) + "Z"
		s.recorta(c)
		s.pinta(Svg.ret(-1, 0, 2, 2), Color("2a0c0d"))
		if ab > 0.09: s.borrao(r.pos(0, y + ab + 0.005), w * 0.62, 0.065, Color(0.66, 0.27, 0.27, 0.95))
		# Dentes um a um, menores e mais escuros para o canto.
		var dy := 0.045 + 0.022 * maxf(sor, 0.0)
		var vao: float = p.get("dentes", 0.0)
		var larg_d := [0.24, 0.185, 0.19, 0.17, 0.16]
		for l in [-1.0, 1.0]:
			var x := 0.006 * vao
			for i in 5:
				var a: float = x
				x += larg_d[i] * w * 0.98
				var k := i / 4.0
				var cd := Color("e9dfd0").lerp(Color("6d4a40"), pow(k, 1.6) * 0.75)
				var yc := y + canto * pow(a / w, 2.0) * 0.8 - 0.03
				var hd: float = (dy + 0.03) * [1.0, 0.92, 0.98, 0.86, 0.78][i]
				var v := r.linha([[l * a, yc], [l * x, yc + canto * 0.1], [l * (x - 0.003), yc + hd * 0.8], [l * (x - 0.012), yc + hd], [l * (a + 0.009), yc + hd], [l * (a + 0.002), yc + hd * 0.8]], 0.02)
				s.pinta(Svg.curva(v, true, 0.08), cd)
				s.traco(Svg.reta([v[0], v[5]], false), Color(0.34, 0.2, 0.17, 0.4 if i > 0 or vao < 0.05 else 0.95), 0.0045 + (0.012 * vao if i == 0 else 0.0))
		var som := PackedVector2Array([e]); som.append_array(meio_s); som.append(d)
		s.suave(Svg.curva(som), Color(0.13, 0.03, 0.03, 0.7), 0.03, 4)
		s.borrao(e, 0.075, 0.06, Color(0.12, 0.03, 0.03, 0.85)); s.borrao(d, 0.075, 0.06, Color(0.12, 0.03, 0.03, 0.85))
		s.fecha()
	var cs := PackedVector2Array([e]); cs.append_array(topo); cs.append(d)
	var vs := meio_s.duplicate(); vs.reverse()
	var ds := Svg.curva(cs) + "L" + Svg.curva(PackedVector2Array([d]) + vs + PackedVector2Array([e])).substr(1) + "Z"
	var ci := PackedVector2Array([e]); ci.append_array(meio_i); ci.append(d)
	var vi := base.duplicate(); vi.reverse()
	var di := Svg.curva(ci) + "L" + Svg.curva(PackedVector2Array([d]) + vi + PackedVector2Array([e])).substr(1) + "Z"
	var firme := 0.7 + 0.25 * bat                              # sem batom a pele aparece por baixo e a borda some
	if bat < 0.5:
		s.suave(Svg.curva(cs), Color(lab, 0.3), 0.014, 3)
		s.suave(Svg.curva(base), Color(lab, 0.25), 0.014, 3)
	s.forma(ds, s.linear(r.pos(0, y - sup - 0.005), r.pos(0, y + 0.004), [[0.0, Color(lab, firme * 0.8)], [0.45, Color(Fisico.sombra(lab, 0.16), firme)], [1.0, Color(Fisico.sombra(lab, 0.6), 0.96)]]))
	s.forma(di, s.linear(r.pos(0, y + ab), r.pos(0, y + ab + inf), [[0.0, Color(Fisico.sombra(lab, 0.38), 0.95)], [0.3, Color(lab.lightened(0.05), firme)], [0.62, Color(lab.lightened(0.08), firme)], [1.0, Color(Fisico.sombra(lab, 0.3), firme * 0.85)]]))
	# Sulcos verticais dos lábios.
	var rn := RandomNumberGenerator.new()
	rn.seed = int(p.semente) + 9
	var su := PackedStringArray()
	for i in 30:
		var u := rn.randf_range(-0.85, 0.85)
		var a := r.pos(u * w, y + ab * (1.0 - 0.3 * u * u) + canto * u * u * 0.6 + 0.006, 0.03)
		_pelo(su, a, Vector2(u * 0.35, 1.0).normalized(), inf * rn.randf_range(0.35, 0.75) * (1.0 - 0.5 * u * u), 0.06 * signf(u))
		if i % 2: _pelo(su, r.pos(u * w, y - 0.004 + canto * u * u * 0.5, 0.03), Vector2(u * 0.3, -1.0).normalized(), sup * rn.randf_range(0.3, 0.6) * (1.0 - 0.5 * u * u), 0.0)
	_traca(s, su, Color(Fisico.sombra(lab, 1.0), 0.24), 0.0055)
	# Brilho úmido quebrado no lábio de baixo.
	for b in [[0.05, 0.42, 0.3, 0.2], [-0.09, 0.4, 0.16, 0.14], [0.12, 0.5, 0.1, 0.1]]:
		s.borrao(r.pos(r.luz * b[0], y + ab + inf * b[1], 0.04), w * b[2], inf * b[3], Color(1, 0.94, 0.9, 0.34 + 0.3 * bat))
	s.borrao(r.pos(r.luz * 0.03, y - sup - 0.012, 0.04), w * 0.4, 0.012, r.claro(0.6, 0.3))
	var fio := PackedVector2Array([e]); fio.append_array(meio_s); fio.append(d)
	s.pinta(Svg.fita(fio, PackedFloat32Array([0.004, 0.009, 0.013, 0.009, 0.004])), Color(Fisico.sombra(lab, 1.3).darkened(0.5), 0.8))
	for q in [e, d]: s.borrao(q, 0.034, 0.028, r.sombra(1.15, 0.6))


## Barba e bigode em fios. t: linha de Pelos.TIPOS.
static func barba(r: Rosto, fora: PackedVector2Array, dentro: PackedVector2Array, t: Array) -> void:
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var rn := RandomNumberGenerator.new()
	rn.seed = int(r.p.semente) + 5
	var ralo: bool = t[0] < 0.5
	var n := fora.size()
	var comp: float = 0.012 if ralo else 0.03 + 0.045 * clampf(t[1] * 6.0, 0.0, 1.0) + t[1] * 0.35
	if not ralo:
		var esc := cor.darkened(0.5)
		var a_: float = clampf(0.35 + t[1] * 4.0, 0.35, 0.94) * t[0]
		# A cor de fundo entra em camadas, cada uma começando mais longe da bochecha: a barba nasce sem linha.
		for c in 6:
			var ini := PackedVector2Array()
			for i in n: ini.append(dentro[i].lerp(fora[i], 0.02 + 0.11 * c))
			ini.reverse()
			s.forma(Svg.curva(fora) + "L" + Svg.curva(ini).substr(1) + "Z", s.linear(Vector2(0, 0.1), Vector2(0, 1.0 + t[1]), [[0.0, Color(cor, 0.0)], [0.4, Color(cor.lerp(esc, 0.3), a_ * 0.24)], [1.0, Color(esc, a_ * 0.4)]]))
	var lotes := [PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray()]
	for i in 1500 if ralo else 1700:
		var u := rn.randf() * (n - 1)
		var j := mini(int(u), n - 2)
		var a := dentro[j].lerp(dentro[j + 1], u - j)
		var b := fora[j].lerp(fora[j + 1], u - j)
		var v := rn.randf()
		var beira := absf(u / (n - 1) * 2.0 - 1.0)
		if rn.randf() > lerpf(0.12 if ralo else 0.35, 1.0, smoothstep(0.0, 0.3, v)) * (1.0 if v < 0.94 or not ralo else 0.5): continue
		var q := a.lerp(b, v)
		var dir := ((b - a).normalized() * 0.8 + Vector2(0, 0.55) + Vector2(rn.randf_range(-0.3, 0.3), 0)).normalized()
		_pelo(lotes[i % 4], q, dir, comp * rn.randf_range(0.6, 1.25) * (1.0 - 0.45 * beira), rn.randf_range(-0.16, 0.16))
	var cs := [cor.darkened(0.5), cor.darkened(0.2), cor, cor.lightened(0.24)]
	for i in 4: _traca(s, lotes[i], Color(cs[i], (0.42 if ralo else 0.72) - (0.1 if i == 3 else 0.0)), 0.0065 if ralo else [0.011, 0.009, 0.008, 0.006][i])
	if not ralo: s.borrao(r.pos(0.3 * r.luz, 0.74), 0.2, 0.14, Color(cor.lightened(0.4), 0.14))


static func bigode(r: Rosto, p: PackedVector2Array, w: PackedFloat32Array, l: float, g: float) -> void:
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var rn := RandomNumberGenerator.new()
	rn.seed = int(r.p.semente) + 15 + int(l)
	var ralo := g < 0.5
	if not ralo: s.pinta(Svg.fita(p, w), Color(cor.darkened(0.3), 0.5 * minf(g, 1.0)))
	var lotes := [PackedStringArray(), PackedStringArray(), PackedStringArray(), PackedStringArray()]
	for i in 130 if ralo else 170:
		var k := rn.randf() * (p.size() - 1)
		var j := mini(int(k), p.size() - 2)
		var tg := (p[j + 1] - p[j]).normalized()
		var kw := float(k) / (p.size() - 1) * (w.size() - 1)
		var larg := lerpf(w[int(kw)], w[mini(int(kw) + 1, w.size() - 1)], kw - int(kw))
		var c := p[j].lerp(p[j + 1], k - j) + Vector2(0, rn.randf_range(-0.55, 0.4) * larg)
		var dir := (tg * lerpf(0.3, 1.1, k / (p.size() - 1)) + Vector2(0, 0.75)).normalized()
		_pelo(lotes[i % 4], c, dir, (0.014 if ralo else 0.03 + larg * 0.35) * rn.randf_range(0.7, 1.2), -0.12 * l)
	var cs := [cor.darkened(0.5), cor.darkened(0.2), cor, cor.lightened(0.24)]
	for i in 4: _traca(s, lotes[i], Color(cs[i], 0.42 if ralo else 0.75), 0.0065 if ralo else [0.011, 0.009, 0.007, 0.006][i])
