class_name Pelos
extends RefCounted
## Barba e bigode, por cima do rosto. Densidade, comprimento e formato vêm do tipo escolhido.

const TIPOS := {"rala": [0.36, 0.012, "cheia", 0.35], "curta": [0.78, 0.035, "cheia", 0.7], "cheia": [0.95, 0.12, "cheia", 0.95], "longa": [1.0, 0.55, "cheia", 1.0],
	"cavanhaque": [0.9, 0.05, "queixo", 0.85], "ancora": [0.85, 0.04, "queixo", 0.6], "bigode": [0.0, 0.0, "", 0.95], "bigodinho": [0.0, 0.0, "", 0.8], "guidao": [0.0, 0.0, "", 1.0],
	"morsa": [0.0, 0.0, "", 1.15], "costeleta": [0.9, 0.03, "lados", 0.0]}


static func barba(r: Rosto) -> void:
	var t: Array = TIPOS.get(r.p.barba, [])
	if t.is_empty() or t[0] <= 0.0:
		return
	if r.fino:
		var fios := Barbas.nova(r)
		fios.planta(t)
		if t[0] < 0.5: r.s.recorta(Svg.curva(r.contorno(), true))      # por fazer: o fio é tão curto que não passa do queixo
		fios.desenha(1)
		if t[0] < 0.5: r.s.fecha()
		return
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var esc := cor.darkened(0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.p.semente) + 5
	var fora := PackedVector2Array(); var dentro := PackedVector2Array()
	var n := 17
	for i in n:
		var u := lerpf(-1.0, 1.0, i / float(n - 1))
		var q := absf(u)
		var y := lerpf(1.0, 0.02, pow(q, 1.35))
		if t[2] == "queixo":
			y = lerpf(1.0, 0.56, pow(q, 2.0))
		var b: Vector2 = r.borda(y, signf(u) if u != 0.0 else 1.0) if t[2] != "queixo" or q < 0.05 else r.pos(u * 0.3, y, 0.0)
		if q < 0.12:
			b = r.proj(u * 0.8, 1.0, 0.5)
		var cresce: float = t[1] * (0.25 + 0.75 * smoothstep(1.0, 0.25, q))
		fora.append(b + Vector2(u * 0.3, 1.0 - 0.5 * q).normalized() * cresce)
		var bu := r.boca_y - 0.115                              # linha do buço, acompanha a boca de cada um
		var topo := [[0.0, bu], [0.1, bu - 0.02], [0.2, bu], [0.32, bu - 0.02], [0.44, bu - 0.09], [0.53, 0.3], [0.58, 0.14], [0.61, 0.0]]
		if t[2] == "queixo":
			topo = [[0.0, bu - 0.02], [0.08, bu - 0.02], [0.16, bu - 0.02], [0.22, bu - 0.01], [0.255, bu + 0.01], [0.275, bu + 0.03], [0.285, bu + 0.04], [0.295, bu + 0.04]]
		var k := q * 7.0
		var a: Array = topo[int(k)]
		var c: Array = topo[mini(int(k) + 1, 7)]
		dentro.append(r.pos(signf(u) * lerpf(a[0], c[0], k - int(k)), lerpf(a[1], c[1], k - int(k)), 0.01))
	var volta := dentro.duplicate()
	volta.reverse()
	var d := Svg.curva(fora) + "L" + Svg.curva(volta).substr(1) + "Z"
	if t[0] < 0.5:
		s.recorta(Svg.curva(r.contorno(), true))
		s.forma(d, s.linear(Vector2(0, 0.25), Vector2(0, 0.8), [[0.0, Color(cor, t[0] * 0.25)], [1.0, Color(cor, t[0])]]))
		s.suave(Svg.curva(dentro), Color(cor, 0.16), 0.06, 3)
		s.fecha()
	else:
		s.forma(d, s.linear(Vector2(0, 0.2), Vector2(0, 1.0 + t[1]), [[0.0, Color(cor, t[0] * 0.35)], [0.3, Color(cor, t[0] * 0.9)], [1.0, Color(cor.lerp(esc, 0.6), 1.0)]]))
		s.recorta(Svg.curva(r.contorno(), true))
		s.suave(Svg.curva(dentro), Color(cor, 0.3), 0.05, 3)
		s.fecha()
	s.recorta(d)
	var ralo: bool = t[0] < 0.5
	var total := 240 if ralo else 150
	for i in total:
		var u := rng.randf() * (n - 1)
		var j := mini(int(u), n - 2)
		var a := dentro[j].lerp(dentro[j + 1], u - j)
		var b := fora[j].lerp(fora[j + 1], u - j)
		var v := rng.randf()
		var q := a.lerp(b, v)
		if ralo and rng.randf() > 0.25 + 0.95 * v: continue          # por fazer: mais denso perto do queixo, some na bochecha
		var dir := (b - a).normalized() * (rng.randf_range(0.012, 0.03) if ralo else rng.randf_range(0.04, 0.09 + t[1] * 0.4))
		s.traco(Svg.reta([q, q + dir + Vector2(rng.randf_range(-0.015, 0.015), 0)], false), Color(esc if i % 3 else cor.lightened(0.22), 0.3 if ralo else 0.55), 0.009 if ralo else rng.randf_range(0.007, 0.014))
	s.borrao(r.pos(0.34 * r.luz, 0.72), 0.2, 0.16, Color(cor.lightened(0.4), 0.2))
	s.fecha()


static func bigode(r: Rosto) -> void:
	var t: Array = TIPOS.get(r.p.barba, [])
	if t.is_empty() or t[3] <= 0.0:
		return
	var s := r.s
	var cor := Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.18)
	var g: float = t[3]
	var tipo: String = r.p.barba
	var y := r.boca_y - 0.105
	var fios := Barbas.nova(r) if r.fino else null
	for l in [-1.0, 1.0]:
		var c0 := [[l * 0.012, y + 0.005], [l * 0.09, y - 0.004], [l * 0.17, y + 0.03], [l * 0.235, y + 0.085]]
		var w := PackedFloat32Array([0.045, 0.075, 0.06, 0.01])
		if tipo == "bigodinho":
			w = PackedFloat32Array([0.014, 0.022, 0.018, 0.006])
			c0 = [[l * 0.02, y + 0.03], [l * 0.09, y + 0.022], [l * 0.16, y + 0.05], [l * 0.2, y + 0.075]]
		elif tipo == "guidao":
			c0 = [[l * 0.012, y], [l * 0.12, y + 0.005], [l * 0.23, y + 0.06], [l * 0.33, y + 0.045], [l * 0.38, y - 0.05]]
			w = PackedFloat32Array([0.05, 0.085, 0.06, 0.035, 0.008])
		elif tipo == "morsa":
			w = PackedFloat32Array([0.075, 0.12, 0.12, 0.05])
		if r.fino:
			fios.bigode(c0, w, l, g, tipo)
			continue
		var p := r.linha(c0, 0.05)
		if g < 0.5:
			s.pinta(Svg.fita(p, w), Color(cor, 0.4))
			continue
		var d := Svg.fita(p, w)
		s.forma(d, s.linear(p[0] + Vector2(0, -0.05), p[0] + Vector2(0, 0.09), [[0.0, cor.lightened(0.1)], [1.0, cor.darkened(0.35)]]), minf(g, 1.0))
		for i in 12:
			var k := i / 12.0 * (p.size() - 1)
			var j := mini(int(k), p.size() - 2)
			var c := p[j].lerp(p[j + 1], k - j)
			s.traco(Svg.reta([c + Vector2(-l * 0.01, -0.03 * g), c + Vector2(l * 0.02, 0.035 * g)], false), Color(cor.darkened(0.45) if i % 2 else cor.lightened(0.25), 0.5), 0.008)
	if fios: fios.desenha(1)
