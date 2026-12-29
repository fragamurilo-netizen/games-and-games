class_name NadoPose
extends RefCounted
## Poses dos quatro nados e do corpo em flecha. As mãos seguem um caminho desenhado em volta do ombro (entrada, pegada,
## puxada, saída e recuperação) e o cotovelo sai da cinemática inversa: alto na puxada do crawl e na recuperação, baixo no costas.
##
## Espaço do atleta: +Z é para onde ele olha na largada, +X a esquerda dele, y = 0 a linha do quadril, água uns 5 cm acima.
## De bruços a cabeça fica em +Z; de costas, em -Z (a base não vira na raia).

# [fase, palma, polo do cotovelo, dedos, face da palma], braço esquerdo
const CRAWL := [
	[0.00, Vector3(0.17, 0.02, 1.13), Vector3(0.7, 0.7, 0.0), Vector3(0.0, -0.30, 1.0), Vector3(0.1, -1.0, -0.3)],
	[0.12, Vector3(0.17, -0.10, 1.32), Vector3(0.9, 0.4, 0.0), Vector3(0.0, -0.15, 1.0), Vector3(0.0, -1.0, -0.15)],
	[0.24, Vector3(0.24, -0.36, 0.99), Vector3(1.0, 0.7, 0.2), Vector3(-0.1, -1.0, 0.45), Vector3(0.0, -0.4, -1.0)],
	[0.37, Vector3(0.16, -0.50, 0.60), Vector3(1.0, 0.3, 0.2), Vector3(-0.3, -1.0, 0.05), Vector3(0.0, 0.0, -1.0)],
	[0.50, Vector3(0.15, -0.42, 0.22), Vector3(1.0, 0.3, -0.1), Vector3(-0.1, -1.0, -0.25), Vector3(0.0, 0.25, -1.0)],
	[0.61, Vector3(0.29, -0.10, 0.00), Vector3(0.6, 0.9, -0.3), Vector3(0.05, -0.5, -1.0), Vector3(-0.7, 0.5, -0.4)],
	[0.70, Vector3(0.37, 0.09, 0.14), Vector3(0.4, 1.0, -0.3), Vector3(0.1, -0.7, -0.7), Vector3(-0.6, 0.4, -0.6)],
	[0.80, Vector3(0.43, 0.13, 0.48), Vector3(0.3, 1.0, -0.1), Vector3(0.1, -0.9, 0.35), Vector3(-0.3, -0.2, -1.0)],
	[0.90, Vector3(0.33, 0.15, 0.84), Vector3(0.5, 1.0, 0.0), Vector3(-0.05, -0.55, 1.0), Vector3(0.1, -1.0, -0.5)],
]
const COSTAS := [
	[0.00, Vector3(0.18, -0.05, -1.36), Vector3(0.6, -1.0, 0.2), Vector3(0.0, -0.25, -1.0), Vector3(1.0, -0.2, 0.0)],
	[0.10, Vector3(0.34, -0.24, -1.06), Vector3(0.5, -1.0, 0.3), Vector3(0.45, -0.3, -1.0), Vector3(0.4, -0.5, 1.0)],
	[0.25, Vector3(0.62, -0.26, -0.68), Vector3(0.3, -1.0, 0.5), Vector3(1.0, 0.15, -0.15), Vector3(0.0, -0.1, 1.0)],
	[0.38, Vector3(0.50, -0.27, -0.22), Vector3(0.4, -1.0, 0.2), Vector3(0.8, -0.1, 0.7), Vector3(-0.4, -0.5, 1.0)],
	[0.50, Vector3(0.27, -0.18, 0.10), Vector3(0.6, -1.0, 0.0), Vector3(0.0, -0.1, 1.0), Vector3(-0.5, -1.0, 0.0)],
]
const PEITO := [
	[0.00, Vector3(0.045, -0.03, 1.36), Vector3(0.9, 0.3, 0.0), Vector3(-0.03, 0.0, 1.0), Vector3(0.1, -1.0, 0.0)],
	[0.12, Vector3(0.34, -0.06, 1.16), Vector3(0.8, 0.6, 0.0), Vector3(0.35, -0.2, 1.0), Vector3(0.6, -0.7, -0.4)],
	[0.24, Vector3(0.52, -0.14, 0.82), Vector3(0.6, 0.9, 0.2), Vector3(0.35, -0.8, 0.6), Vector3(0.0, -0.3, -1.0)],
	[0.35, Vector3(0.34, -0.24, 0.68), Vector3(1.0, 0.4, 0.0), Vector3(-0.35, -0.8, 0.5), Vector3(-0.7, 0.1, -0.7)],
	[0.45, Vector3(0.08, -0.06, 0.74), Vector3(0.9, -0.5, -0.3), Vector3(-0.1, 0.0, 1.0), Vector3(-0.8, -0.5, 0.0)],
	[0.55, Vector3(0.05, -0.02, 1.04), Vector3(0.9, -0.4, -0.1), Vector3(-0.05, -0.05, 1.0), Vector3(-0.3, -1.0, 0.0)],
	[0.66, Vector3(0.045, -0.03, 1.34), Vector3(0.9, 0.2, 0.0), Vector3(-0.03, 0.0, 1.0), Vector3(0.1, -1.0, 0.0)],
	[0.85, Vector3(0.045, -0.03, 1.36), Vector3(0.9, 0.3, 0.0), Vector3(-0.03, 0.0, 1.0), Vector3(0.1, -1.0, 0.0)],
]
const BORBOLETA := [
	[0.00, Vector3(0.20, -0.02, 1.32), Vector3(0.8, 0.6, 0.0), Vector3(0.05, -0.2, 1.0), Vector3(0.2, -1.0, -0.2)],
	[0.12, Vector3(0.38, -0.18, 1.10), Vector3(0.9, 0.7, 0.1), Vector3(0.25, -0.7, 0.8), Vector3(0.3, -0.5, -1.0)],
	[0.24, Vector3(0.32, -0.42, 0.74), Vector3(1.0, 0.5, 0.1), Vector3(-0.3, -1.0, 0.2), Vector3(0.0, 0.0, -1.0)],
	[0.36, Vector3(0.13, -0.40, 0.36), Vector3(1.0, 0.4, 0.0), Vector3(-0.3, -1.0, 0.0), Vector3(0.0, 0.1, -1.0)],
	[0.47, Vector3(0.28, -0.12, 0.04), Vector3(0.8, 0.8, -0.2), Vector3(0.4, -0.5, -0.9), Vector3(-0.6, 0.4, -0.7)],
	[0.58, Vector3(0.62, 0.12, 0.18), Vector3(0.3, 1.0, -0.4), Vector3(0.9, -0.25, -0.4), Vector3(0.0, -0.3, -1.0)],
	[0.72, Vector3(0.80, 0.20, 0.62), Vector3(0.0, 1.0, -0.4), Vector3(1.0, -0.15, 0.1), Vector3(0.1, -0.7, -0.7)],
	[0.86, Vector3(0.56, 0.12, 1.02), Vector3(0.4, 1.0, -0.3), Vector3(0.5, -0.2, 1.0), Vector3(0.2, -1.0, 0.0)],
]


## Curva fechada que passa por todos os pontos, com a fase de cada um.
static func caminho(tab: Array, u: float, col: int) -> Vector3:
	u = fposmod(u, 1.0)
	var n := tab.size()
	var i := n - 1
	while i > 0 and float(tab[i][0]) > u:
		i -= 1
	var t := func(j: int) -> float: return float(tab[posmod(j, n)][0]) + floorf(float(j) / n)
	var v := func(j: int) -> Vector3: return tab[posmod(j, n)][col]
	var t0: float = t.call(i - 1)
	var t1: float = t.call(i)
	var t2: float = t.call(i + 1)
	var t3: float = t.call(i + 2)
	var p1: Vector3 = v.call(i)
	var p2: Vector3 = v.call(i + 1)
	var h := t2 - t1
	var m1: Vector3 = (p2 - (v.call(i - 1) as Vector3)) / (t2 - t0) * h
	var m2: Vector3 = ((v.call(i + 2) as Vector3) - p1) / (t3 - t1) * h
	var k := (u - t1) / h
	var k2 := k * k
	var k3 := k2 * k
	return p1 * (2 * k3 - 3 * k2 + 1) + m1 * (k3 - 2 * k2 + k) + p2 * (3 * k2 - 2 * k3) + m2 * (k3 - k2)


## Põe a mão de um lado num ponto do caminho. s = 1 esquerda, -1 direita; alto = ângulo do braço a partir do quadril.
static func _mao(r: Dictionary, s: int, pos: Vector3, polo: Vector3, dedos: Vector3, palma: Vector3, cab: float) -> void:
	var k := "hl" if s > 0 else "hr"
	var m := Vector3(s, 1, 1)
	r[k] = pos * m
	r[k + "p"] = polo * m
	r[k + "f"] = (dedos * m).normalized()
	r[k + "n"] = (palma * m).normalized()
	# o ombro sobe com o braço: sem isso o alcance fica curto e o cotovelo dobra
	var d := pos - Vector3(0.19, 0.02, 0.55 * cab)
	var sh: Vector2 = r.get("sh", Vector2.ZERO)
	var g := _eleva(d.angle_to(Vector3(0, 0, -cab)))
	if s > 0:
		sh.x = -g
	else:
		sh.y = -g
	r["sh"] = sh


static func _eleva(ang: float) -> float:
	return rad_to_deg(minf(0.56, 0.026 + 0.25 * maxf(0.0, ang - 0.78)))


## Braço por ângulos: sobe o ombro junto, sem mudar a direção do braço, para ele ficar reto quando se pede reto.
static func ombro(r: Dictionary) -> Dictionary:
	var sh := Vector2.ZERO
	for s in 2:
		var k := "al" if s == 0 else "ar"
		if not r.has(k):
			continue
		var a: Vector3 = r[k]
		var g := _eleva(acos(clampf(cos(deg_to_rad(a.x)) * cos(deg_to_rad(a.y)), -1.0, 1.0)))
		sh[s] = -g      # negativo levanta o ombro
		r[k] = Vector3(a.x, a.y - g, a.z)
	r["sh"] = sh
	return r


## Corpo em flecha: braços colados às orelhas e uma mão sobre a outra.
static func flecha(r: Dictionary, sobe := 0.0) -> Dictionary:
	r["al"] = Vector3(176 + sobe, 17, 0)
	r["ar"] = Vector3(179 + sobe, 17, 0)
	r["el"] = 1.0
	r["er"] = 1.0
	return ombro(r)


## Pernada de crawl e de costas: a coxa puxa, o joelho cede e o pé estala no fim.
static func _pernas(r: Dictionary, ph: float, kick: float, base: float) -> void:
	for s: Array in [["tl", "kl", "alk", 0.0], ["tr", "kr", "ark", 0.5]]:
		var w := ph * 3.0 + float(s[3])
		r[s[0]] = Vector3(base + 11.0 * kick * sin(TAU * w), 2, -6)
		r[s[1]] = 5.0 + 17.0 * maxf(0.0, cos(TAU * w)) * kick
		r[s[2]] = 47.0 + 9.0 * minf(kick, 1.0) * sin(TAU * w - 0.75)


## Crawl. u = fase do braço esquerdo (0 entrada, 0,37 puxada, 0,8 recuperação); ar = -1 a 1, respira para a direita (+).
static func crawl(u: float, kick := 1.0, ar := 0.0) -> Dictionary:
	var roll := 37.0 * cos(TAU * (u - 0.80)) - 9.0 * ar
	var r := {"hip": Vector3(0, -0.06, 0), "rot": Vector3(87, 0, 0), "roll": roll, "spine": Vector3(-5, 0, 0)}
	var br := absf(ar)
	# a cabeça fica parada olhando o fundo enquanto o corpo rola; ao respirar, meia boca fora d'água
	r["head"] = Vector3(-11 - 3 * br, -roll * 0.86 * (1.0 - br) - 50.0 * ar, 0)
	for s: int in [1, -1]:
		var f := u if s > 0 else u + 0.5
		_mao(r, s, caminho(CRAWL, f, 1), caminho(CRAWL, f, 2), caminho(CRAWL, f, 3), caminho(CRAWL, f, 4), 1.0)
	_pernas(r, u, kick, 5.5)
	return r


## Costas, cabeça em -Z. u = fase do braço esquerdo (0 entrada, 0,25 puxada, 0,75 braço no alto).
static func costas(u: float, kick := 1.0) -> Dictionary:
	var roll := -30.0 * cos(TAU * (u - 0.76))
	var r := {"hip": Vector3(0, -0.07, 0), "rot": Vector3(-88, 0, 0), "roll": roll, "spine": Vector3(1, 0, 0), "head": Vector3(2, -roll * 0.85, 0)}
	for s: int in [1, -1]:
		var f := fposmod(u if s > 0 else u + 0.5, 1.0)
		if f <= 0.5:
			_mao(r, s, _arco(COSTAS, f, 1), _arco(COSTAS, f, 2), _arco(COSTAS, f, 3), _arco(COSTAS, f, 4), -1.0)
		else:
			# recuperação reta: sai pelo polegar, passa sobre o ombro e entra pelo mínimo
			var k := (f - 0.5) * 2.0
			var g := lerpf(-0.24, PI + 0.07, k)
			var braco := Vector3(0, sin(g), cos(g))
			var p := Vector3(lerpf(0.26, 0.18, k), 0.04, -0.57) + braco * 0.74
			_mao(r, s, p, Vector3(0.7, -0.6, 0.0).slerp(Vector3(0.7, -1, 0.2).normalized(), k), braco + Vector3(0, 0, 0.001),
				Vector3(lerpf(-1.0, 1.0, smoothstep(0.25, 0.75, k)), 0.0, 0.25), -1.0)
	_pernas(r, u, kick, 0.0)
	return r


## Caminho aberto (sem dar a volta), para a parte submersa do costas.
static func _arco(tab: Array, u: float, col: int) -> Vector3:
	var n := tab.size()
	for i in n - 1:
		if u <= float(tab[i + 1][0]):
			var p0: Vector3 = tab[maxi(i - 1, 0)][col]
			var p1: Vector3 = tab[i][col]
			var p2: Vector3 = tab[i + 1][col]
			var p3: Vector3 = tab[mini(i + 2, n - 1)][col]
			var k := (u - float(tab[i][0])) / (float(tab[i + 1][0]) - float(tab[i][0]))
			return p1.cubic_interpolate(p2, p0, p3, k)
	return tab[n - 1][col]


## Peito. ph: 0 a 0,35 abre e puxa, 0,45 junta e respira, 0,55 lança com a pernada, 0,66 em diante desliza.
static func peito(ph: float) -> Dictionary:
	var up := pow(sin(PI * clampf((ph - 0.14) / 0.46, 0, 1)), 1.4)
	var recolhe := smoothstep(0.28, 0.47, ph) * (1.0 - smoothstep(0.50, 0.63, ph))
	var abre := smoothstep(0.42, 0.50, ph) * (1.0 - smoothstep(0.56, 0.66, ph))
	# o tronco sobe arqueando as costas; o quadril fica raso e a coxa quase deitada
	var r := {"hip": Vector3(0, -0.10 - 0.03 * up, 0), "rot": Vector3(90 - 19 * up, 0, 0), "spine": Vector3(-27 * up, 0, 0), "head": Vector3(-9 - 8 * up, 0, 0)}
	for s: int in [1, -1]:
		var p := caminho(PEITO, ph, 1)
		p.y += 0.16 * up * smoothstep(0.30, 0.46, ph)
		_mao(r, s, p, caminho(PEITO, ph, 2), caminho(PEITO, ph, 3), caminho(PEITO, ph, 4), 1.0)
	# calcanhar vem às nádegas, os pés viram para fora e a perna fecha num chicote
	var th := Vector3(1 - 12 * up * (1.0 - recolhe) + 36 * recolhe, 3 + 24 * recolhe + 14 * abre, 26 * recolhe)
	r["tl"] = th
	r["tr"] = th
	r["kl"] = 4.0 + 122.0 * recolhe
	r["kr"] = r["kl"]
	r["alk"] = 50.0 - 72.0 * recolhe
	r["ark"] = r["alk"]
	return r


## Borboleta. ph: 0 entrada com a primeira pernada, 0,3 puxada, 0,47 saída com a segunda, 0,72 braços ao lado.
static func borboleta(ph: float, respira := 1.0) -> Dictionary:
	var up := sin(PI * clampf((ph - 0.26) / 0.52, 0, 1))
	var desce := maxf(0.0, sin(TAU * ph))
	var x := ph * 2.0 + 0.04
	var ond := sin(TAU * x)
	var r := {"hip": Vector3(0, -0.08 + 0.05 * sin(TAU * (ph + 0.30)), 0), "rot": Vector3(90 - (9 + 4 * respira) * up + 7 * desce, 0, 0),
		"spine": Vector3(-(17 + 6 * respira) * up + 6 * ond, 0, 0), "head": Vector3(-(6 + 16 * respira) * up + 6 * (1.0 - up), 0, 0)}
	for s: int in [1, -1]:
		_mao(r, s, caminho(BORBOLETA, ph, 1), caminho(BORBOLETA, ph, 2), caminho(BORBOLETA, ph, 3), caminho(BORBOLETA, ph, 4), 1.0)
	# o joelho dobra quando a coxa já desce, para o pé chegar à superfície sem saltar dela
	var th := Vector3(9 + 16 * ond - 5 * up, 2, 0)
	r["tl"] = th
	r["tr"] = th
	r["kl"] = 5.0 + 27.0 * maxf(0.0, cos(TAU * (x - 0.12)))
	r["kr"] = r["kl"]
	r["alk"] = 48.0 + 10.0 * ond
	r["ark"] = r["alk"]
	return r


## Submerso em flecha, a onda nasce no peito e chega ao pé. forca 0 a 1 = amplitude.
static func golfinho(ph: float, dorsal := false, forca := 1.0) -> Dictionary:
	var w := sin(TAU * ph) * forca
	var e := sin(TAU * (ph + 0.13)) * forca
	var x := ph - 0.20
	var r := flecha({"hip": Vector3(0, 0.025 * sin(TAU * (ph - 0.1)) * forca, 0), "rot": Vector3((-90.0 if dorsal else 90.0) + 5.0 * w, 0, 0), "spine": Vector3(9.0 * e, 0, 0), "head": Vector3(-7, 0, 0)}, 0.7 * (5.0 * w + 9.0 * e))
	r["tl"] = Vector3(3 + 20 * sin(TAU * x) * forca, 1, 0)
	r["tr"] = r["tl"]
	r["kl"] = 4.0 + 44.0 * maxf(0.0, cos(TAU * (x - 0.09))) * forca
	r["kr"] = r["kl"]
	r["alk"] = 50.0 + 9.0 * sin(TAU * x) * forca
	r["ark"] = r["alk"]
	return r


## Mão que vai buscar a placa. s = 1, -1 ou 0 (as duas); cab = 1 de bruços, -1 de costas; w = 0 a 1.
static func toca(r: Dictionary, s: int, w: float, cab: float) -> void:
	if w <= 0.0:
		return
	for l: int in ([1, -1] if s == 0 else [s]):
		var k := "hl" if l > 0 else "hr"
		var alvo := Vector3(0.12 * l, 0.02, 1.36 * cab)
		r[k] = (r[k] as Vector3).lerp(alvo, w)
		r[k + "f"] = (r[k + "f"] as Vector3).lerp(Vector3(0, 0.1, cab), w).normalized()
		r[k + "n"] = (r[k + "n"] as Vector3).lerp(Vector3(0, -cab, 0.05), w).normalized()
		r[k + "p"] = (r[k + "p"] as Vector3).lerp(Vector3(0.9 * l, 0.2 * cab, 0), w)
		var sh: Vector2 = r["sh"]
		var i := 0 if l > 0 else 1
		sh[i] = lerpf(sh[i], -_eleva(PI), w)
		r["sh"] = sh


## O desenho está em metros de um corpo de 1,90 m; e = tamanho do atleta em relação a ele.
static func medida(r: Dictionary, e: float) -> Dictionary:
	for k: String in ["hip", "hl", "hr"]:
		if r.has(k):
			r[k] = (r[k] as Vector3) * e
	return r
