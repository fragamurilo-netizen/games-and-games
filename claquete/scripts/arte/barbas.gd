class_name Barbas
extends Madeixas
## Barba e bigode no mesmo motor do cabelo: cada tufo nasce na pele em 3D, desce pela bochecha, contorna o queixo e recebe a
## luz do rosto. Por baixo vão os fios curtos, que rareiam na bochecha; a barba crespa é feita de molinhas.

var zona := ""
var cheia := 0.0      ## comprimento da linha de Pelos.TIPOS
var _topos := []


static func _tinta(r: Rosto) -> Color: return Fisico.cor_cabelo(r.p).lerp(Color("2a1a13"), 0.14)


static func nova(r: Rosto) -> Barbas:
	var b := Barbas.new(r, {"t": 0.1, "l": 0.05, "c": 0.0, "r": 999.0, "d": 0.0}, int(r.p.get("textura", 0)), 0.0, false)
	b.cor = _tinta(r)
	b.claro = b.cor.lerp(Color(1.0, 0.86, 0.66), 0.3)
	b.fundo = b.cor * 0.45
	b.fundo.a = 1.0
	b._jeito = "barba"
	b._brilho = lerpf(0.3, 0.66, smoothstep(0.08, 0.3, b.cor.get_luminance()))
	b._no = Vector3.ZERO
	return b


## Ponto da pele no giro (0 no nariz, 90 na orelha) e na altura dados.
func pele(gi: float, y: float, dz := 0.0) -> Vector3:
	var a := deg_to_rad(gi)
	var yy := minf(y, 0.985)
	var c := cos(a)
	var p := Vector3(signf(a) * r.meia(yy) * pow(absf(sin(a)), 0.87), y, c * (Rosto.frente(yy) if c > 0.0 else 0.5))
	return p + _nor(p) * dz if dz != 0.0 else p


## Ponto da pele a partir do lugar no rosto visto de frente.
func na_face(x: float, y: float, dz := 0.0) -> Vector3:
	var m := maxf(r.meia(y), 0.05)
	var q := minf(absf(x) / m, 1.0)
	return Vector3(x, y, Rosto.frente(y) * sqrt(1.0 - pow(q, 2.3)) + dz)


func _nor(p: Vector3) -> Vector3:
	return Vector3(p.x * 2.1, maxf(p.y - 0.35, 0.0) * 1.1, maxf(p.z, -0.2) * 1.5 + 0.06).normalized()


func _topo_em(x: float) -> float:
	var q := absf(x)
	for i in _topos.size() - 1:
		if q <= _topos[i + 1][0]: return lerpf(_topos[i][1], _topos[i + 1][1], (q - _topos[i][0]) / (_topos[i + 1][0] - _topos[i][0]))
	return _topos[-1][1]


## O quanto há de barba num ponto: 0 fora, 1 no meio dela.
func _denso(p: Vector3) -> float:
	var x := absf(p.x)
	var y := p.y
	var k := pow(smoothstep(-0.03, 0.2, y - _topo_em(p.x)), 1.3)
	if zona == "queixo":
		k = smoothstep(-0.01, 0.03, y - _topo_em(p.x)) * (1.0 - smoothstep(0.24, 0.32, x + 0.06 * smoothstep(0.75, 1.0, y)))
	elif zona == "lados": k *= smoothstep(0.42, 0.52, x) * (1.0 - smoothstep(0.3, 0.62, y))
	if p.z < 0.0: k *= 1.0 - smoothstep(0.03, 0.16, -p.z) * (1.0 - smoothstep(0.55, 0.8, y) * 0.6)
	# Os lábios ficam livres, com uma folga de pele nos cantos de baixo.
	if x < r.boca_w * 1.12:
		k *= 1.0 - r.na_boca(x, y)
		var meio := r.boca_y - r.boca_canto * pow(x / r.boca_w, 2.0)
		if y > meio: k *= 1.0 - 0.75 * exp(-pow((y - meio - r.labio_i - r.boca_ab - 0.035) / 0.03, 2.0)) * smoothstep(0.05, 0.1, x)
	return k


func planta(t: Array) -> void:
	zona = t[2]
	cheia = t[1]
	var ralo: bool = t[0] < 0.5
	var bu := r.boca_y - 0.115
	_topos = [[0.0, bu], [0.1, bu - 0.02], [0.2, bu], [0.32, bu - 0.02], [0.44, bu - 0.09], [0.53, 0.3], [0.58, 0.14], [0.61, 0.0]]
	if zona == "queixo": _topos = [[0.0, bu], [0.16, bu], [0.24, bu + 0.02], [0.3, bu + 0.06]]
	elif zona == "lados": _topos = [[0.0, 0.0], [0.7, -0.06]]
	var pouco := r.malha < 50.0
	_fino = 0.62 if ralo else 0.8
	if pouco: _fino *= 1.25
	var crespa := tex >= 3 and not ralo
	# Fios curtos: é deles a beirada, que some aos poucos na bochecha.
	for i in (4200 if ralo else (7600 if t[1] < 0.06 else 4600)) / (2 if pouco else 1):
		var gi := rng.randf_range(-112.0, 112.0)
		var y := rng.randf_range(-0.06, 0.995)
		if rng.randf() > r.meia(minf(y, 0.985)) / 0.66 + 0.12: continue
		var a := pele(gi, y)
		var de := _denso(a)
		if rng.randf() > de * (0.92 if ralo else 1.0) + (0.0 if de < 0.02 else 0.05): continue
		var nn := _nor(a)
		var v := _desce(a, nn) + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.2, 0.2))
		v = (v - nn * nn.dot(v)).normalized()
		var comp := (rng.randf_range(0.013, 0.024) if ralo else rng.randf_range(0.03, 0.055) * (0.6 + 0.4 * de)) * (0.8 if pouco else 1.0)
		var ergue := 0.15 if ralo else 0.35
		_pelos.append([a, a + v * comp * 0.55 + nn * comp * ergue * 0.7, a + v * comp + nn * comp * ergue, nn, clampf(de * (0.5 if ralo else 1.0), 0.0, 1.0)])
	if ralo: return
	# O escuro por baixo dos tufos.
	var grossa := clampf(0.4 + cheia * 5.0, 0.4, 1.0)
	for i in 1500 if not pouco else 800:
		var gi := rng.randf_range(-108.0, 108.0)
		var y := rng.randf_range(0.0, 0.98)
		var a := pele(gi, y)
		var de := _denso(a)
		if de < 0.72 + 0.2 * rng.randf() or rng.randf() > r.meia(y) / 0.62: continue
		if absf(a.x) < r.boca_w * 1.35 and absf(y - r.boca_y) < 0.15: continue
		_chao.append([a, _nor(a), 0.016 if not pouco else 0.024, de * grossa])
	if crespa:
		for i in (900 if pouco else 1500):
			var gi := rng.randf_range(-108.0, 108.0)
			var y := rng.randf_range(0.0, 0.99)
			var a := pele(gi, y)
			var de := _denso(a)
			if rng.randf() > de * r.meia(minf(y, 0.985)) / 0.62: continue
			var nn := _nor(a)
			var cam := rng.randf()
			var sai := (0.012 + cheia * 0.55 * smoothstep(0.35, 0.95, y)) * cam * de
			_molas.append([a + nn * sai + Vector3(0, sai * 0.8, 0), nn, cam, rng.randf_range(0.011, 0.018) * (1.0 + cheia)])
		return
	var n := int((160 + 620 * smoothstep(0.03, 0.11, cheia)) * (0.45 if zona == "queixo" else (0.3 if zona == "lados" else 1.0)) * (0.6 if pouco else 1.0))
	var feitos := 0
	for tenta in n * 9:
		if feitos >= n: break
		var gi := rng.randf_range(-106.0, 106.0) if zona != "queixo" else rng.randf_range(-40.0, 40.0)
		var y := rng.randf_range(0.0, 0.985)
		if rng.randf() > r.meia(y) / 0.62 + 0.1: continue
		var a := pele(gi, y)
		var de := _denso(a)
		if rng.randf() > pow(de, 1.5): continue
		feitos += 1
		_tufo(a, de)


## Para onde o fio penteado vai: desce, e nas laterais vem um pouco para a frente e para o meio.
func _desce(a: Vector3, _n: Vector3) -> Vector3:
	return Vector3(-a.x * 0.35 * smoothstep(0.35, 0.8, a.y), 1.0, 0.28 * smoothstep(0.25, 0.6, absf(a.x)) * (1.0 - smoothstep(0.6, 0.95, a.y)))


func _tufo(a: Vector3, de: float) -> void:
	var baixo := smoothstep(0.45, 0.95, a.y) * (1.0 - 0.45 * smoothstep(0.2, 0.55, absf(a.x)))
	var comp := (0.05 + 0.075 * clampf(cheia * 7.0, 0.0, 1.0) * (0.45 + 0.55 * baixo) + cheia * 0.95 * baixo) * rng.randf_range(0.66, 1.05) * (0.4 + 0.6 * de)
	var nn := _nor(a)
	var v := (_desce(a, nn) + Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.1, 0.1))).normalized()
	var m := 5 if comp < 0.16 else 8
	var gordo := (0.014 + 0.09 * clampf(cheia, 0.0, 0.6)) * (0.35 + 0.65 * baixo) * rng.randf_range(0.6, 1.0)
	var fase := rng.randf() * TAU
	var amp: float = [0.004, 0.011, 0.016, 0.016][mini(tex, 3)] * clampf(comp * 7.0, 0.4, 1.6)
	var volta: float = [0.34, 0.26, 0.17, 0.1][mini(tex, 3)]
	var p := PackedVector3Array()
	var ns := PackedVector3Array()
	var lado := v.cross(nn).normalized()
	var torce := rng.randf_range(-0.12, 0.12)
	for k in m:
		var t := float(k) / (m - 1)
		var q := a + v * comp * t + lado * torce * comp * t * t
		if q.y < 0.93:      # segue a curva do rosto enquanto há rosto embaixo
			var mm := maxf(r.meia(q.y), 0.05)
			q.x = clampf(q.x, -mm, mm)
			if a.z > 0.02: q.z = maxf(q.z, na_face(q.x, q.y).z)
		else:
			q.x *= 1.0 - 0.3 * t * clampf(cheia * 2.0, 0.0, 1.0)
			q.z = maxf(q.z, lerpf(a.z, 0.42, 0.6))
		q += nn * gordo * sin(minf(t * 1.9, 1.7)) + lado * sin(t * comp / volta * TAU + fase) * amp * smoothstep(0.1, 0.5, t)
		p.append(q)
		ns.append((nn + Vector3(0, lerpf(-0.32, 0.4, t), 0)).normalized())
	var ord := clampf(1.02 - 0.42 * a.y - 0.2 * smoothstep(0.3, 0.62, absf(a.x)) + rng.randf_range(-0.12, 0.05), 0.05, 1.0)
	_guarda(p, ns, (rng.randf_range(0.014, 0.024) + 0.012 * smoothstep(0.04, 0.12, cheia) + 0.02 * clampf(cheia, 0.0, 0.5)) * (1.25 if r.malha < 50.0 else 1.0), ord, {"raiz": 1.0, "ponta": 0.9, "fios": 4, "tom": rng.randfn(1.0, 0.13)})


## caminho: pontos [x, y] do meio para fora, do lado direito; larg: grossura em cada um.
func bigode(caminho: Array, w: PackedFloat32Array, l: float, g: float, tipo: String) -> void:
	var pouco := r.malha < 50.0
	var em := func(t: float) -> Vector2:
		var k := clampf(t, 0.0, 0.999) * (caminho.size() - 1)
		var i := int(k)
		return Vector2(caminho[i][0], caminho[i][1]).lerp(Vector2(caminho[i + 1][0], caminho[i + 1][1]), k - i)
	var grossura := func(t: float) -> float:
		var k := clampf(t, 0.0, 0.999) * (w.size() - 1)
		return lerpf(w[int(k)], w[int(k) + 1], k - int(k))
	var ralo := g < 0.5 or tipo == "bigodinho"
	for i in (420 if ralo else 260) / (2 if pouco else 1):
		var t := rng.randf()
		var c: Vector2 = em.call(t)
		var e2: Vector2 = em.call(minf(t + 0.1, 0.999))
		var tg := (e2 - c).normalized() if e2 != c else Vector2(l, 0)
		c.y += rng.randf_range(-0.62, 0.4) * float(grossura.call(t))
		var a := na_face(c.x, c.y, 0.03)
		var nn := _nor(a)
		var d := (tg * lerpf(0.3, 1.0, t) + Vector2(rng.randf_range(-0.2, 0.2), 0.75)).normalized()
		var comp := rng.randf_range(0.012, 0.02) if g < 0.5 else rng.randf_range(0.024, 0.04)
		_pelos.append([a, a + Vector3(d.x, d.y, 0.12) * comp * 0.55, a + Vector3(d.x, d.y, 0.1) * comp, nn, 0.4 if g < 0.5 else 1.0])
	if ralo: return
	for i in 12:
		var t := i / 11.0 * 0.86
		var c: Vector2 = em.call(t)
		_chao.append([na_face(c.x, c.y - 0.01, 0.03), _nor(na_face(c.x, c.y)), float(grossura.call(t)) * 0.42, 0.9])
	var guia := tipo == "guidao"
	var n := 60 if not guia else 40
	for i in n:
		var t0 := pow(rng.randf(), 0.85) * (0.8 if not guia else 0.5)
		var c: Vector2 = em.call(t0)
		var gr: float = grossura.call(t0)
		var h := rng.randf_range(-0.6, 0.15)
		var p := PackedVector3Array()
		var ns := PackedVector3Array()
		var m := 5 if not guia else 9
		var comp := (0.05 + gr * 0.62) * rng.randf_range(0.8, 1.15)
		var e2: Vector2 = em.call(minf(t0 + 0.12, 0.999))
		var tg := (e2 - c).normalized()
		var d := (tg * lerpf(0.35, 1.0, t0) + Vector2(rng.randf_range(-0.1, 0.1), lerpf(0.85, 0.45, t0))).normalized()
		for k in m:
			var t := float(k) / (m - 1)
			var q: Vector2
			if guia:
				var u := lerpf(t0, 0.998, t)
				q = em.call(u)
				q.y += h * float(grossura.call(u)) * (1.0 - 0.6 * t)
			else: q = c + Vector2(0, h * gr) + d * comp * t + Vector2(l * 0.35, -0.1) * comp * t * t
			var a := na_face(clampf(q.x, -0.44, 0.44), q.y, 0.025 + 0.03 * sin(t * PI * 0.8) * (0.5 + g * 0.5))
			a.x = q.x
			p.append(a)
			ns.append((_nor(a) + Vector3(0, lerpf(-0.55, 0.35, t), 0)).normalized())
		_guarda(p, ns, rng.randf_range(0.018, 0.03) * (0.7 + 0.3 * g), clampf(0.95 - 0.35 * h * -1.0 + rng.randf_range(-0.2, 0.05), 0.1, 1.0), {"raiz": 1.0, "ponta": 1.0, "fios": 6, "tom": rng.randfn(1.0, 0.12)})
