class_name Iso
extends RefCounted
## Peças do mundo isométrico em metros. x cresce para baixo e à direita da tela, y para baixo e à esquerda, z para cima.
## A luz vem da esquerda: a face y (esquerda) é clara, a face x (direita) é escura.

const KX := 0.8165
const KY := 0.4082

var s: Svg
var e := 20.0          ## pixels por metro
var noite := false     ## na camada da noite só as luzes são desenhadas
var rng := RandomNumberGenerator.new()

# Com a geometria ligada (grava), a cor sai lisa, sem luz pintada, e cada face é anotada para o Solar iluminar na tela.
var geo: Svg = null                    ## a mesma cena com um código de cor por face
var planos := PackedFloat32Array()     ## oito números por face: a equação, o tipo, o material e a semente
var tampas := []                       ## o que se vê de cima: [altura, contorno em metros]
var mat := ""                          ## material das próximas peças; vazio deixa cada peça escolher
var calcula := false                    ## na camada da noite: o clarão no chão fica por conta do Solar
var movel := false                     ## peça que anda: a sombra dela vai pintada junto
var _ids := {}
var _vaza := 0.0                       ## onde começa a próxima tampa; negativo não anota
var _na: Array = []                    ## a parede ou o chão aberto agora: [normal, distância, matriz]


func grava(anda := false) -> Iso:
	geo = Svg.new()
	movel = anda
	return self


func _init(folha: Svg, escala := 20.0, so_luz := false) -> void:
	s = folha
	e = escala
	noite = so_luz
	rng.seed = 3


static func proj(x: float, y: float, z: float, esc: float) -> Vector2:
	return Vector2((x - y) * KX, (x + y) * KY - z) * esc


func p(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2((x - y) * KX, (x + y) * KY - z) * e


func _m(a: float, b: float, c: float, d: float, o: Vector2) -> void:
	s.abre('transform="matrix(%s %s %s %s %s)"' % [Svg.g(a), Svg.g(b), Svg.g(c), Svg.g(d), Svg.pt(o)])


## Abre um plano para desenhar em 2D, em metros*e: na parede y, u anda com x e v desce.
func na_y(x0: float, y: float, z1: float) -> void:
	_na = [[0.0, 1.0, 0.0, y], 0, Transform2D(Vector2(KX, KY), Vector2(0, 1), p(x0, y, z1))]
	_m(KX, KY, 0, 1, p(x0, y, z1))


## Na parede x, u anda do canto da frente (y1) para o fundo.
func na_x(x: float, y1: float, z1: float) -> void:
	_na = [[1.0, 0.0, 0.0, x], 0, Transform2D(Vector2(KX, -KY), Vector2(0, 1), p(x, y1, z1))]
	_m(KX, -KY, 0, 1, p(x, y1, z1))


func no_chao(x: float, y: float, z := 0.0) -> void:
	_na = [[0.0, 0.0, 1.0, z], 0, Transform2D(Vector2(KX, KY), Vector2(-KX, KY), p(x, y, z))]
	_m(KX, KY, -KX, KY, p(x, y, z))


## Código de cor de uma face, repetido quando a face é a mesma.
func _codigo(a: Array, tipo: float, m: String, extra := 0.0) -> Color:
	var k := "%.3f|%.3f|%.3f|%.3f|%d|%s" % [a[0], a[1], a[2], a[3], tipo, m]
	if not _ids.has(k):
		_ids[k] = planos.size() / 8 + 1
		planos.append_array(PackedFloat32Array([a[0], a[1], a[2], a[3], tipo, Solar.MAT.get(m, 0), fposmod(float(_ids[k]) * 0.618, 1.0), extra]))
	var n: int = _ids[k]
	return Color8(n & 255, n >> 8, ((n & 255) * 7 + (n >> 8) * 31 + 97) & 255)


func _mat(padrao: String) -> String:
	return mat if mat != "" else padrao


func _face(d: String, a: Array, m: String) -> void:
	if geo: geo.pinta(d, _codigo(a, 0.0, m))


## Vista de cima: {z: altura maior, baixo: onde a peça começa (por baixo passa luz), v: contorno, a e b: altura inclinada}.
func _tampa(pts: Array, baixo := 0.0) -> void:
	var v := PackedVector2Array()
	var z := -1e9
	var menor := 1e9
	for q in pts:
		v.append(Vector2(q[0], q[1]))
		var h: float = q[2] if q.size() > 2 else 0.0
		z = maxf(z, h)
		menor = minf(menor, h)
	if z < 0.12: return
	var r := {"z": z, "baixo": baixo, "v": v}
	if z - menor > 0.05:
		var a := Vector3(pts[0][0], pts[0][1], pts[0][2]); var b := Vector3(pts[1][0], pts[1][1], pts[1][2]); var c := Vector3(pts[2][0], pts[2][1], pts[2][2])
		var n := (b - a).cross(c - a)
		var g := Vector2(-n.x, -n.y) / n.z          # quanto sobe por metro
		var o := Vector2(a.x, a.y)
		r.a = o + g / g.length_squared() * (menor - a.z)
		r.b = o + g / g.length_squared() * (z - a.z)
		r.menor = menor
	tampas.append(r)


func _tampa_redonda(x: float, y: float, r: float, z: float, baixo: float) -> void:
	var v := PackedVector2Array()
	for k in 10: v.append(Vector2(x, y) + Vector2.from_angle(TAU * k / 10.0) * r)
	tampas.append({"z": z, "baixo": baixo, "v": v})


## Marca um desenho chapado (porta, placa, vidro) como outro material na mesma parede. d em pontos do plano aberto.
func _remenda(pts: PackedVector2Array, m: String) -> void:
	if geo == null or _na.is_empty(): return
	var v := PackedVector2Array()
	for q in pts: v.append(_na[2] * q)
	geo.pinta(Svg.reta(v), _codigo(_na[0], 0.0, m))


func poli(pts: Array, c, alfa := 1.0) -> void:
	if noite:
		return
	var v := PackedVector2Array()
	for q in pts:
		v.append(p(q[0], q[1], q[2] if q.size() > 2 else 0.0))
	if geo and alfa > 0.9 and (not c is Color or c.a > 0.9):
		var a := Vector3(pts[0][0], pts[0][1], pts[0][2] if pts[0].size() > 2 else 0.0)
		var b := Vector3(pts[1][0], pts[1][1], pts[1][2] if pts[1].size() > 2 else 0.0)
		var g := Vector3(pts[2][0], pts[2][1], pts[2][2] if pts[2].size() > 2 else 0.0)
		var n := (b - a).cross(g - a).normalized()
		if n.length() < 0.5: n = Vector3(0, 0, 1)
		if n.x + n.y + n.z * KY * 2.0 < 0.0: n = -n
		_face(Svg.reta(v), [n.x, n.y, n.z, n.dot(a)], _mat("reboco" if absf(n.z) < 0.3 else ("laje" if n.z > 0.95 else "telha")))
		if absf(n.z) > 0.2 and _vaza >= 0.0: _tampa(pts, _vaza)
		if c is Color:
			s.pinta(Svg.reta(v), c)
			s.traco(Svg.reta(v), c, 0.6)
			return
	if c is Color:
		s.pinta(Svg.reta(v), Color(c, c.a * alfa))
		s.traco(Svg.reta(v), Color(c.darkened(0.2), 0.5 * alfa * c.a), 0.6)
	else:
		s.forma(Svg.reta(v), c, alfa)


func face_y(x0: float, x1: float, y: float, z0: float, z1: float, c: Color) -> void:
	if noite:
		return
	var v := [p(x0, y, z0), p(x1, y, z0), p(x1, y, z1), p(x0, y, z1)]
	if geo:
		_face(Svg.reta(PackedVector2Array(v)), [0.0, 1.0, 0.0, y], _mat("reboco"))
		s.pinta(Svg.reta(PackedVector2Array(v)), c)
		s.traco(Svg.reta(PackedVector2Array(v)), c, 0.6)
		return
	s.forma(Svg.reta(PackedVector2Array(v)), s.linear(p(x0, y, z1), p(x0, y, z0), [[0.0, c.lightened(0.05)], [1.0, c.darkened(0.1)]]))


func face_x(x: float, y0: float, y1: float, z0: float, z1: float, c: Color) -> void:
	if noite:
		return
	var v := [p(x, y1, z0), p(x, y0, z0), p(x, y0, z1), p(x, y1, z1)]
	if geo:
		_face(Svg.reta(PackedVector2Array(v)), [1.0, 0.0, 0.0, x], _mat("reboco"))
		s.pinta(Svg.reta(PackedVector2Array(v)), c)
		s.traco(Svg.reta(PackedVector2Array(v)), c, 0.6)
		return
	var k := Color(c.r * 0.68, c.g * 0.69, c.b * 0.76)
	s.forma(Svg.reta(PackedVector2Array(v)), s.linear(p(x, y0, z1), p(x, y0, z0), [[0.0, k.lightened(0.04)], [1.0, k.darkened(0.12)]]))


func topo(x0: float, y0: float, x1: float, y1: float, z: float, c: Color) -> void:
	poli([[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], c)


func caixa(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, ct = null) -> void:
	face_y(x, x + w, y + d, z, z + h, c)
	face_x(x + w, y, y + d, z, z + h, c)
	var guarda := mat
	if geo and mat in ["tijolo", "telha", "pedra"]: mat = "laje"
	_vaza = z if z > 0.3 else 0.0
	topo(x, y, x + w, y + d, z + h, ct if ct != null else (c.lightened(0.16) if geo == null else c.lightened(0.05)))
	mat = guarda
	_vaza = 0.0


## Sombra no chão, para a direita.
func sombra(x: float, y: float, w: float, d: float, h: float, forca := 0.26) -> void:
	if noite or (geo != null and not movel):
		return
	var k := minf(h * 0.42, 9.0)
	s.pinta(Svg.reta([p(x, y + d), p(x + w, y + d), p(x + w + k, y + d - k * 0.35), p(x + w + k, y - k * 0.35), p(x + w, y), p(x, y)]), Color(0.06, 0.09, 0.16, forca))


func cilindro(x: float, y: float, z: float, r: float, h: float, c: Color, topo_c = null) -> void:
	if noite:
		return
	var b := p(x, y, z); var t := p(x, y, z + h)
	var rx := r * 1.1547 * e; var ry := r * 0.5774 * e
	if geo:
		var corpo := "M%sL%sA%s %s 0 0 0 %sL%sZ" % [Svg.pt(t + Vector2(-rx, 0)), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0)), Svg.pt(t + Vector2(rx, 0))]
		var tampa: Color = topo_c if topo_c != null else c.lightened(0.06)
		s.pinta(corpo, c)
		s.pinta(Svg.oval(t, rx, ry), tampa)
		geo.pinta(corpo, _codigo([x, y, r, 0.0], 1.0, _mat("liso")))
		geo.pinta(Svg.oval(t, rx, ry), _codigo([0.0, 0.0, 1.0, z + h], 0.0, "agua" if topo_c is Color and topo_c.b > topo_c.r * 1.5 else _mat("liso")))
		if r > 0.045 and z + h > 0.12: _tampa_redonda(x, y, maxf(r, 0.15), z + h, z)
		return
	s.forma("M%sL%sA%s %s 0 0 0 %sL%sA%s %s 0 0 1 %sZ" % [Svg.pt(t + Vector2(-rx, 0)), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0)), Svg.pt(t + Vector2(rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(t + Vector2(-rx, 0))],
		s.linear(b - Vector2(rx, 0), b + Vector2(rx, 0), [[0.0, c.darkened(0.08)], [0.3, c.lightened(0.16)], [1.0, c.darkened(0.42)]]))
	s.pinta(Svg.oval(t, rx, ry), topo_c if topo_c != null else c.lightened(0.18))


func cone(x: float, y: float, z: float, r: float, h: float, c: Color) -> void:
	if noite:
		return
	var b := p(x, y, z); var t := p(x, y, z + h)
	var rx := r * 1.1547 * e; var ry := r * 0.5774 * e
	if geo:
		var corpo := "M%sL%sA%s %s 0 0 0 %sZ" % [Svg.pt(t), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0))]
		s.pinta(corpo, c)
		geo.pinta(corpo, _codigo([x, y, r, 0.0], 3.0, _mat("telha" if r > 1.0 else "liso"), r / maxf(h, 0.1)))
		for k in 4: _tampa_redonda(x, y, r * (0.95 - k * 0.25), z + h * (0.1 + k * 0.26), z)
		return
	s.forma("M%sL%sA%s %s 0 0 0 %sZ" % [Svg.pt(t), Svg.pt(b + Vector2(-rx, 0)), Svg.f(rx), Svg.f(ry), Svg.pt(b + Vector2(rx, 0))], s.linear(b - Vector2(rx, 0), b + Vector2(rx, 0), [[0.0, c.lightened(0.12)], [1.0, c.darkened(0.4)]]))


func bola(x: float, y: float, z: float, r: float, c: Color) -> void:
	if noite:
		return
	var o := p(x, y, z)
	if geo:
		s.pinta(Svg.oval(o, r * e, r * e), c)
		geo.pinta(Svg.oval(o, r * e, r * e), _codigo([x, y, z, r], 2.0, _mat("liso")))
		if r > 0.12:
			_tampa_redonda(x, y, r * 0.95, z + r * 0.3, z - r * 0.4)
			_tampa_redonda(x, y, r * 0.65, z + r * 0.74, z - r * 0.8)
		return
	s.forma(Svg.oval(o, r * e, r * e), s.radial(o + Vector2(-0.35, -0.4) * r * e, r * 1.5 * e, [[0.0, c.lightened(0.24)], [0.5, c], [1.0, c.darkened(0.42)]]))


## Telhado de duas águas com a cumeeira ao longo de x.
func telhado(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, beiral := 0.5) -> void:
	var b := beiral
	var m := y + d * 0.5
	poli([[x + w, y, z], [x + w, y + d, z], [x + w, m, z + h]], Color(0.82, 0.8, 0.76).darkened(0.25 if geo == null else 0.05))
	var guarda := mat
	if geo and mat == "tijolo": mat = "telha"
	if geo:      # o beiral deixa ver a parede embaixo; o miolo é maciço
		_vaza = -1.0
		for q in [[y - b, z - b * 0.3], [y + d + b, z - b * 0.3]]: _tampa([[x - b, q[0], q[1]], [x + w + b, q[0], q[1]], [x + w + b, m, z + h], [x - b, m, z + h]], z - 0.15)
		for q in [y, y + d]: _tampa([[x, q, z + 0.05], [x + w, q, z + 0.05], [x + w, m, z + h + 0.05], [x, m, z + h + 0.05]], 0.0)
	poli([[x - b, y - b, z - b * 0.3], [x + w + b, y - b, z - b * 0.3], [x + w + b, m, z + h], [x - b, m, z + h]], c.darkened(0.3) if geo == null else c)
	poli([[x - b, y + d + b, z - b * 0.3], [x + w + b, y + d + b, z - b * 0.3], [x + w + b, m, z + h], [x - b, m, z + h]], c)
	mat = guarda
	_vaza = 0.0
	if noite or geo != null:
		return
	for i in 5:
		var t := (i + 1) / 6.0
		s.traco(Svg.reta([p(x - b, lerpf(y + d + b, m, t), lerpf(z, z + h, t)), p(x + w + b, lerpf(y + d + b, m, t), lerpf(z, z + h, t))], false), Color(0, 0, 0, 0.12), 1.0)


## Telhado em arco dos estúdios de som, cumeeira ao longo de x.
func arco(x: float, y: float, z: float, w: float, d: float, h: float, c: Color, parede: Color) -> void:
	var n := 12
	var frente := []
	for i in n + 1:
		var a := PI * i / n
		frente.append([x + w, y + d * 0.5 + cos(a) * d * 0.5, z + sin(a) * h])
	poli(frente, Color(parede.r * 0.68, parede.g * 0.69, parede.b * 0.76) if geo == null else parede)
	var guarda := mat
	if geo: mat = "zinco"
	for i in range(n, 0, -1):
		var a := PI * i / n; var b := PI * (i - 1) / n
		var ya := y + d * 0.5 + cos(a) * d * 0.5; var yb := y + d * 0.5 + cos(b) * d * 0.5
		var lum := cos((a + b) * 0.5) * 0.5 + 0.5
		var k := c.darkened(0.34 * (1.0 - lum)).lightened(0.16 * lum * sin((a + b) * 0.5)) if geo == null else c
		poli([[x, ya, z + sin(a) * h], [x + w, ya, z + sin(a) * h], [x + w, yb, z + sin(b) * h], [x, yb, z + sin(b) * h]], k)
	mat = guarda
	if not noite:
		for i in range(1, int(w / 2.4)):
			var pts := PackedVector2Array()
			for j in range(0, n + 1):
				var a := PI * j / n
				pts.append(p(x + i * 2.4, y + d * 0.5 + cos(a) * d * 0.5, z + sin(a) * h))
			s.traco(Svg.curva(pts), Color(0, 0, 0, 0.13), 1.2)


# ---------------------------------------------------------------- miudezas que dão vida às coberturas e às fachadas

## Cobertura com mureta: as muretas do fundo, o que há em cima e as da frente, nesta ordem.
func terraco(x: float, y: float, z: float, w: float, d: float, c: Color, recheio := Callable(), h := 0.55) -> void:
	var piso_ := Color("8f8b84")
	var guarda := mat
	mat = "laje"
	topo(x + 0.2, y + 0.2, x + w - 0.2, y + d - 0.2, z + 0.02, piso_)
	mat = guarda
	caixa(x, y, z, w, 0.22, h, c)
	caixa(x, y, z, 0.22, d, h, c)
	if recheio.is_valid(): recheio.call()
	caixa(x + w - 0.22, y, z, 0.22, d, h, c)
	caixa(x, y + d - 0.22, z, w, 0.22, h, c)


## Aparelho de ar com grade e ventilador.
func ar(x: float, y: float, z: float, t := 1.0) -> void:
	var guarda := mat
	mat = "metal"
	caixa(x, y, z, 1.5 * t, 1.1 * t, 0.85 * t, Color("b9c0c4"))
	cilindro(x + 0.75 * t, y + 0.55 * t, z + 0.85 * t, 0.36 * t, 0.12 * t, Color("8c959a"), Color("33393d"))
	na_y(x, y + 1.1 * t, z + 0.85 * t)
	for k in 4: r2(0.14 * t, (0.16 + k * 0.15) * t, 1.22 * t, 0.06 * t, Color("59636a"))
	s.fecha()
	mat = guarda


func respiro(x: float, y: float, z: float, h := 0.8) -> void:
	var guarda := mat
	mat = "metal"
	cilindro(x, y, z, 0.16, h, Color("9aa3a8"))
	cone(x, y, z + h, 0.3, 0.25, Color("7d878d"))
	mat = guarda


func duto(x: float, y: float, z: float, w: float, d: float) -> void:
	var guarda := mat
	mat = "zinco"
	caixa(x, y, z + 0.25, w, d, 0.5, Color("aab2b6"))
	mat = guarda


func claraboia(x: float, y: float, z: float, w := 1.8, d := 1.2) -> void:
	caixa(x, y, z, w, d, 0.3, Color("d6d3cb"))
	var guarda := mat
	mat = "vidro"
	topo(x + 0.12, y + 0.12, x + w - 0.12, y + d - 0.12, z + 0.31, Color("55778a"))
	mat = guarda


func placa_solar(x: float, y: float, z: float, n := 3) -> void:
	var guarda := mat
	mat = "vidro"
	for k in n: poli([[x + k * 1.15, y + 1.5, z + 0.15], [x + k * 1.15 + 1.05, y + 1.5, z + 0.15], [x + k * 1.15 + 1.05, y, z + 0.85], [x + k * 1.15, y, z + 0.85]], Color("22365c"))
	mat = guarda


func arbusto(x: float, y: float, t := 1.0, c := Color("4f7d42")) -> void:
	if noite: return
	var guarda := mat
	mat = "folha"
	for q in [[-0.24, -0.18, 0.3, 0.36], [0.2, -0.2, 0.34, 0.34], [-0.05, 0.02, 0.52, 0.4], [-0.2, 0.22, 0.28, 0.32], [0.26, 0.16, 0.3, 0.35]]: bola(x + q[0] * t, y + q[1] * t, q[2] * t, q[3] * t, c)
	mat = guarda


## Cerca viva em bloco com a copa irregular.
func sebe(x: float, y: float, w: float, d: float, h := 1.1, c := Color("47723d")) -> void:
	if noite: return
	var guarda := mat
	mat = "folha"
	caixa(x, y, 0, w, d, h, c)
	var ao := w > d
	for k in int(maxf(w, d) / 0.62):
		bola(x + (k * 0.62 + 0.3 if ao else d * 0.0 + w * 0.5), y + (d * 0.5 if ao else k * 0.62 + 0.3), h - 0.12, minf(w, d) * 0.62 * rng.randf_range(0.85, 1.12), c.lightened(rng.randf_range(0.0, 0.07)))
	mat = guarda


func vaso(x: float, y: float, t := 1.0) -> void:
	cilindro(x, y, 0, 0.34 * t, 0.5 * t, Color("a8613f"), Color("4a3526"))
	if noite or geo == null: return
	var guarda := mat
	mat = "folha"
	for q in [[-0.14, -0.1, 0.75, 0.26], [0.14, -0.08, 0.8, 0.26], [0.0, 0.1, 0.95, 0.3]]: bola(x + q[0] * t, y + q[1] * t, q[2] * t, q[3] * t, Color("5a8a47"))
	mat = guarda


## Cornija e pingadeira de uma parede já aberta (na_x ou na_y), com cano de descida.
func friso(w: float, h: float, c: Color, cano := true) -> void:
	r2(0, 0, w, 0.28, c.lightened(0.12))
	s.pinta(Svg.ret(0, 0.28 * e, w * e, 0.1 * e), Color(0, 0, 0, 0.28 if not noite else 0.0))
	r2(0, h - 0.5, w, 0.5, c.darkened(0.28))
	if cano and not noite:
		s.pinta(Svg.ret((w - 0.42) * e, 0.2 * e, 0.1 * e, h * e), Color(0, 0, 0, 0.25))
		s.pinta(Svg.ret((w - 0.5) * e, 0.2 * e, 0.12 * e, (h - 0.25) * e), c.darkened(0.12))


## Desenhos chapados (para usar dentro de na_x, na_y e no_chao). Medidas em metros.
func r2(x: float, y: float, w: float, h: float, c: Color, r := 0.0) -> void:
	if not noite:
		s.pinta(Svg.ret(x * e, y * e, w * e, h * e, r * e), c)
		if geo and c.a > 0.8 and w * h > 0.05: _remenda(_quina(x, y, w, h), "liso")


func _quina(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y) * e, Vector2(x + w, y) * e, Vector2(x + w, y + h) * e, Vector2(x, y + h) * e])


func luz2(x: float, y: float, w: float, h: float, c: Color, r := 0.0) -> void:
	if noite:
		s.pinta(Svg.ret(x * e, y * e, w * e, h * e, r * e), c)


func janela(x: float, y: float, w: float, h: float, acesa := true, mold := Color("e9e4d8"), vidro := Color("6f93a8")) -> void:
	if noite:
		if acesa:
			s.pinta(Svg.ret(x * e, y * e, w * e, h * e), Color(1.0, rng.randf_range(0.74, 0.88), rng.randf_range(0.42, 0.62), 0.95) if not calcula else Color(0.92, rng.randf_range(0.6, 0.74), rng.randf_range(0.26, 0.42), 0.9))
			s.traco(Svg.reta([Vector2(x + w * 0.5, y) * e, Vector2(x + w * 0.5, y + h) * e], false), Color(0.35, 0.2, 0.08, 0.8), 0.07 * e)
		return
	r2(x - 0.1, y - 0.1, w + 0.2, h + 0.2, mold)
	if geo:      # peitoril, vão fundo, cortina e o vidro que reflete
		r2(x - 0.16, y + h + 0.08, w + 0.32, 0.1, mold.lightened(0.15))
		s.pinta(Svg.ret(x * e, y * e, w * e, h * e), vidro.darkened(0.5))
		var pano := Color.from_hsv(rng.randf(), 0.14, 0.72)
		if rng.randf() < 0.6: s.pinta(Svg.ret(x * e, y * e, w * e, h * rng.randf_range(0.2, 0.5) * e), pano)
		else: for l in [0.0, 0.78]: s.pinta(Svg.ret((x + w * l) * e, y * e, w * 0.22 * e, h * e), pano)
		_remenda(_quina(x, y, w, h), "vidro")
		s.pinta(Svg.ret(x * e, y * e, w * e, 0.12 * e), Color(0, 0, 0, 0.45))
		s.traco(Svg.reta([Vector2(x + w * 0.5, y) * e, Vector2(x + w * 0.5, y + h) * e], false), mold, 0.07 * e)
		s.traco(Svg.reta([Vector2(x, y + h * 0.45) * e, Vector2(x + w, y + h * 0.45) * e], false), mold, 0.05 * e)
		return
	s.forma(Svg.ret(x * e, y * e, w * e, h * e), s.linear(Vector2(x, y) * e, Vector2(x + w, y + h) * e, [[0.0, vidro.lightened(0.35)], [0.5, vidro], [1.0, vidro.darkened(0.35)]]))
	s.traco(Svg.reta([Vector2(x + w * 0.5, y) * e, Vector2(x + w * 0.5, y + h) * e], false), mold, 0.07 * e)


## Letreiros em outra língua, só para peças de divulgação: {"PALÁCIO": "PALACE"}.
static var troca_letreiro := {}


func texto(t: String, fonte: String, tam: float, x: float, y: float, c: Color, ancora := 0.5, brilha := false, espaco := 0.0) -> void:
	if noite and not brilha:
		return
	t = troca_letreiro.get(t, t)
	var d := Letras.caminho(t, fonte, tam * e, Vector2(x, y) * e, ancora, espaco)
	if noite:
		s.abre(s.filtro(0.12 * e)); s.pinta(d, Color(c, 0.9)); s.fecha()
	s.pinta(d, c)


func placa(t: String, fonte: String, tam: float, x: float, y: float, fundo: Color, c: Color, brilha := true) -> void:
	t = troca_letreiro.get(t, t)
	var w := Letras.largura(t, fonte, tam)
	r2(x - w * 0.5 - tam * 0.45, y - tam * 1.08, w + tam * 0.9, tam * 1.42, fundo, 0.1)
	texto(t, fonte, tam, x, y, c, 0.5, brilha)


# ---------------------------------------------------------------- objetos

func arvore(x: float, y: float, t := 1.0, c := Color("4f7d4a")) -> void:
	sombra(x - 0.5, y - 0.5, 1.4 * t, 1.4 * t, 5.0 * t, 0.2)
	if geo:
		var guarda := mat
		mat = "madeira"
		cilindro(x, y, 0, 0.17 * t, 2.6 * t, Color("5d4230"))
		mat = "folha"
		var copa := []
		for k in 34:
			var a := k * 2.39996 + rng.randf() * 0.5
			var h := (k + 0.5) / 34.0
			var r := sqrt(maxf(0.0, 1.0 - pow(h * 2.0 - 0.92, 2.0))) * 1.42 * rng.randf_range(0.72, 1.08)
			copa.append([cos(a) * r, sin(a) * r, 2.3 + h * 3.1, rng.randf_range(0.5, 0.86) * (1.0 - 0.25 * h)])
		copa.sort_custom(func(a, b): return a[0] + a[1] + a[2] * 0.6 < b[0] + b[1] + b[2] * 0.6)
		var tom := c.lightened(rng.randf_range(-0.05, 0.05))
		for q in copa: bola(x + q[0] * t, y + q[1] * t, q[2] * t, q[3] * t, tom.lightened(rng.randf_range(0.0, 0.1)))
		mat = guarda
		return
	cilindro(x, y, 0, 0.16 * t, 2.0 * t, Color("6d4c34"))
	for q in [[0.0, 0.0, 3.5, 1.5], [-0.7, 0.5, 3.0, 1.1], [0.8, -0.4, 3.1, 1.15], [0.1, 0.2, 4.6, 1.05]]:
		bola(x + q[0] * t, y + q[1] * t, q[2] * t, q[3] * t, c.lightened(rng.randf_range(-0.04, 0.07) + 0.03))


func palmeira(x: float, y: float, t := 1.0) -> void:
	if noite:
		return
	sombra(x - 0.3, y - 0.3, 0.8, 0.8, 8.0 * t, 0.16)
	var h := 7.0 * t
	if geo:
		var guarda := mat
		mat = "madeira"
		for k in 12: cilindro(x + 0.012 * k * t, y - 0.008 * k * t, h * k / 12.0, (0.24 - k * 0.007) * t, h / 12.0 + 0.02, Color("8d7255").darkened(0.09 * (k % 2)))
		mat = "folha"
		var folhas := []
		for k in 17:
			var a := k * 2.39996
			folhas.append([a, 2.1 + 0.9 * rng.randf(), 0.35 + 1.0 * float(k) / 17.0])
		folhas.sort_custom(func(a, b): return cos(a[0]) + sin(a[0]) + a[2] < cos(b[0]) + sin(b[0]) + b[2])
		_vaza = -1.0
		for f in folhas:
			var dir := Vector2(cos(f[0]), sin(f[0])); var lado := Vector2(-dir.y, dir.x)
			var r: float = f[1] * t
			for q in [[0.0, 0.55, 0.3, 0.1], [0.5, 1.0, 0.42, -0.5]]:
				var a0: Vector2 = Vector2(x, y) + dir * r * q[0]; var b0: Vector2 = Vector2(x, y) + dir * r * q[1]
				var zz: float = h + q[3] * t
				_tampa([[a0.x - lado.x * q[2] * t, a0.y - lado.y * q[2] * t, zz], [a0.x + lado.x * q[2] * t, a0.y + lado.y * q[2] * t, zz], [b0.x + lado.x * 0.3 * t, b0.y + lado.y * 0.3 * t, zz], [b0.x - lado.x * 0.3 * t, b0.y - lado.y * 0.3 * t, zz]], zz - 1.3 * t)
			var ant := []
			for k in 6:
				var u := k / 5.0
				var o := Vector2(x + 0.14 * t, y - 0.1 * t) + dir * r * u
				var z: float = h + (f[2] * sin(u * 2.2) * 1.0 - 1.5 * u * u) * t
				var l := 0.42 * t * sin(PI * minf(0.12 + u * 0.92, 1.0))
				var par := [[o.x - lado.x * l, o.y - lado.y * l, z - l * 0.5], [o.x, o.y, z], [o.x + lado.x * l, o.y + lado.y * l, z - l * 0.5]]
				if ant:
					var cor := Color("4c8a4c") if f[2] > 0.7 else Color("3c7343")
					poli([ant[0], ant[1], par[1], par[0]], cor)
					poli([ant[1], ant[2], par[2], par[1]], cor.darkened(0.06))
				ant = par
		_vaza = 0.0
		mat = guarda
		return
	var b := p(x, y); var m := p(x + 0.15, y - 0.1, h * 0.5); var c := p(x + 0.05, y, h)
	s.pinta(Svg.fita(Svg.quad(b, m, c), PackedFloat32Array([0.42 * e * t, 0.28 * e * t, 0.24 * e * t])), Color("8d7255"))
	for i in 9:
		s.traco(Svg.reta([b.lerp(c, i / 9.0) + Vector2(-0.14, 0) * e * t, b.lerp(c, i / 9.0) + Vector2(0.14, 0.05) * e * t], false), Color(0.3, 0.2, 0.12, 0.35), 1.3)
	for i in 11:
		var a := TAU * i / 11.0 + 0.2
		var d := Vector2(cos(a) * 2.5, sin(a) * 1.15) * e * t
		var pts := Svg.quad(c, c + d * 0.55 + Vector2(0, -1.0) * e * t, c + d + Vector2(0, 0.75) * e * t)
		s.pinta(Svg.fita(pts, PackedFloat32Array([0.12 * e * t, 0.62 * e * t, 0.5 * e * t, 1.0])), Color("3f7a47").lightened(0.16 if sin(a) < 0 else 0.0).darkened(0.1 * (i % 2)))


func poste(x: float, y: float, h := 4.6) -> void:
	if noite:
		var o := p(x, y, h)
		s.forma(Svg.oval(o, 2.6 * e, 2.6 * e), s.radial(o, 2.6 * e, [[0.0, Color(1, 0.86, 0.55, 0.75)], [0.25, Color(1, 0.8, 0.45, 0.28)], [1.0, Color(1, 0.75, 0.4, 0.0)]]))
		if not calcula: s.forma(Svg.oval(p(x, y), 3.6 * e, 1.8 * e), s.radial(p(x, y), 3.6 * e, [[0.0, Color(1, 0.85, 0.55, 0.38)], [1.0, Color(1, 0.8, 0.5, 0.0)]]))
		s.pinta(Svg.oval(o, 0.2 * e, 0.2 * e), Color(1, 0.97, 0.85))
		return
	s.traco(Svg.reta([p(x, y), p(x, y, h)], false), Color("2f3439"), 0.13 * e)
	cilindro(x, y, 0, 0.16, 0.4, Color("2f3439"))
	s.pinta(Svg.oval(p(x, y, h), 0.24 * e, 0.27 * e), Color("f4ecd2"))


func carro(x: float, y: float, c: Color, ao_longo_x := true, tipo := "sedan") -> void:
	var w := 4.3; var d := 1.8
	if tipo == "van":
		w = 5.4; d = 2.1
	elif tipo == "caminhao":
		w = 8.4; d = 2.5
	elif tipo == "limusine":
		w = 7.4; d = 1.9
	elif tipo == "carrinho":
		w = 2.4; d = 1.3
	var a := w if ao_longo_x else d
	var b := d if ao_longo_x else w
	if geo:
		_carroceria(x, y, w, d, c, ao_longo_x, tipo)
		return
	sombra(x, y, a, b, 1.5, 0.28)
	for k in [0.18, 0.8]:
		var px: float = x + (w * k if ao_longo_x else d)
		var py: float = y + (d if ao_longo_x else w * k)
		if not noite:
			var o := p(px, py, 0.33)
			s.pinta(Svg.oval(o, 0.3 * e, 0.36 * e), Color("15171a")); s.pinta(Svg.oval(o, 0.14 * e, 0.17 * e), Color("8c949b"))
	match tipo:
		"caminhao":
			if ao_longo_x:
				caixa(x, y, 0.5, w * 0.72, d, 2.7, Color("eceae4")); caixa(x + w * 0.74, y + 0.1, 0.45, w * 0.26, d - 0.2, 1.9, c)
			else:
				caixa(x, y, 0.5, d, w * 0.72, 2.7, Color("eceae4")); caixa(x + 0.1, y + w * 0.74, 0.45, d - 0.2, w * 0.26, 1.9, c)
		"van":
			caixa(x, y, 0.4, a, b, 1.75, c)
		"carrinho":
			caixa(x, y, 0.3, a, b, 0.55, c); caixa(x + 0.1, y + 0.1, 1.75, a - 0.2, b - 0.2, 0.1, Color("f2f0ea"))
			if not noite:
				for q in [[0.15, 0.15], [a - 0.15, 0.15], [0.15, b - 0.15], [a - 0.15, b - 0.15]]:
					s.traco(Svg.reta([p(x + q[0], y + q[1], 0.8), p(x + q[0], y + q[1], 1.75)], false), Color("d5d8da"), 1.6)
		_:
			caixa(x, y, 0.35, a, b, 0.62, c)
			var i := 0.22 * w
			var cab := Color("7fa2b5")
			if ao_longo_x:
				caixa(x + i, y + 0.14, 0.97, w * 0.52, d - 0.28, 0.52, cab, c.lightened(0.1))
			else:
				caixa(x + 0.14, y + i, 0.97, d - 0.28, w * 0.52, 0.52, cab, c.lightened(0.1))
	if noite:
		var o := p(x + a, y + b * 0.5, 0.6) if ao_longo_x else p(x + a * 0.5, y + b, 0.6)
		s.forma(Svg.oval(o, 0.9 * e, 0.5 * e), s.radial(o, 0.9 * e, [[0.0, Color(1, 0.95, 0.8, 0.7)], [1.0, Color(1, 0.9, 0.7, 0.0)]]))


## Carroceria com perfil de verdade: capô, para-brisa, teto e mala, cada chapa com a sua inclinação e o seu reflexo.
func _carroceria(x: float, y: float, w: float, d: float, c: Color, ao_x: bool, tipo: String) -> void:
	var em := func(u: float, v: float, z: float) -> Array: return [x + u, y + v, z] if ao_x else [x + v, y + u, z]
	var guarda := mat
	_vaza = 0.25
	var chapa := func(pts: Array, cor: Color, m: String):
		mat = m
		poli(pts, cor)
	var roda := func(u: float, r: float):
		for q in [[r, "15171a", 0.02], [r * 0.52, "a9b0b5", 0.03]]:
			var v := []
			for k in 14: v.append(em.call(u + cos(TAU * k / 14.0) * q[0], d + q[2], r + sin(TAU * k / 14.0) * q[0]))
			chapa.call(v, Color(q[1]), "liso" if q[0] == r else "metal")
	var corpo := func(perfil: Array, cor: Color, vidros: Array):
		for k in perfil.size() - 1:
			var p1: Array = perfil[k]; var p2: Array = perfil[k + 1]
			if p2[0] <= p1[0] and p2[1] > p1[1]: continue      # chapa de trás, que não se vê
			chapa.call([em.call(p1[0] * w, 0.0, p1[1]), em.call(p1[0] * w, d, p1[1]), em.call(p2[0] * w, d, p2[1]), em.call(p2[0] * w, 0.0, p2[1])], Color("2c3f4c") if k in vidros else cor, "vidro" if k in vidros else "metal")
			if k in vidros:      # colunas do para-brisa
				for v in [0.0, d - 0.09]: chapa.call([em.call(p1[0] * w, v, p1[1]), em.call(p1[0] * w, v + 0.09, p1[1]), em.call(p2[0] * w, v + 0.09, p2[1]), em.call(p2[0] * w, v, p2[1])], cor, "metal")
		var lado := []
		for q in perfil: lado.append(em.call(q[0] * w, d, q[1]))
		chapa.call(lado, cor, "metal")
	if movel: sombra(x, y, w if ao_x else d, d if ao_x else w, 1.0, 0.3)
	var jan := func(u0: float, z0: float, u1: float, z1: float, u2: float, z2: float, u3: float, z3: float): chapa.call([em.call(u0 * w, d + 0.01, z0), em.call(u1 * w, d + 0.01, z1), em.call(u2 * w, d + 0.01, z2), em.call(u3 * w, d + 0.01, z3)], Color("2c3f4c"), "vidro")
	match tipo:
		"caminhao":
			corpo.call([[0.0, 0.6], [0.0, 3.2], [0.71, 3.2], [0.71, 0.6]], Color("e6e3da"), [])
			for k in 5: chapa.call([em.call(w * (0.1 + k * 0.13), d + 0.01, 0.75), em.call(w * (0.1 + k * 0.13) + 0.05, d + 0.01, 0.75), em.call(w * (0.1 + k * 0.13) + 0.05, d + 0.01, 3.1), em.call(w * (0.1 + k * 0.13), d + 0.01, 3.1)], Color("c5c2b8"), "metal")
			corpo.call([[0.74, 0.5], [0.74, 2.45], [0.9, 2.45], [0.95, 1.5], [1.0, 1.35], [1.0, 0.5]], c, [2])
			jan.call(0.79, 1.5, 0.925, 1.5, 0.885, 2.25, 0.79, 2.25)
			for u in [0.13, 0.24, 0.85]: roda.call(w * u, 0.5)
		"van":
			corpo.call([[0.0, 0.4], [0.0, 2.05], [0.76, 2.1], [0.88, 1.25], [1.0, 1.05], [1.0, 0.4]], c, [2])
			for k in 3: jan.call(0.05 + k * 0.23, 1.3, 0.24 + k * 0.23, 1.3, (0.24 if k < 2 else 0.2) + k * 0.23, 1.88, 0.05 + k * 0.23, 1.88)
			for u in [0.18, 0.82]: roda.call(w * u, 0.4)
		"carrinho":
			corpo.call([[0.0, 0.3], [0.0, 0.62], [0.6, 0.62], [0.72, 0.95], [1.0, 0.72], [1.0, 0.3]], c, [])
			chapa.call([em.call(w * 0.2, 0.1, 0.9), em.call(w * 0.2, d - 0.1, 0.9), em.call(w * 0.5, d - 0.1, 0.9), em.call(w * 0.5, 0.1, 0.9)], Color("3a3f44"), "tecido")
			for u in [0.18, 0.82]: roda.call(w * u, 0.28)
			for q in [[0.1, 0.08], [0.9, 0.08], [0.1, d - 0.08], [0.9, d - 0.08]]:
				var a: Array = em.call(w * q[0], q[1], 0.6); var b: Array = em.call(w * q[0], q[1], 1.8)
				s.traco(Svg.reta([p(a[0], a[1], a[2]), p(b[0], b[1], b[2])], false), Color("aeb4b8"), 0.07 * e)
			corpo.call([[0.02, 1.78], [0.04, 1.9], [0.96, 1.9], [1.0, 1.78]], Color("f2f0ea"), [])
		_:
			var lg := tipo == "limusine"
			corpo.call([[0.0, 0.32], [0.0, 0.8], [0.14 if not lg else 0.09, 0.92], [0.24 if not lg else 0.15, 1.42], [0.62 if not lg else 0.74, 1.44], [0.76 if not lg else 0.82, 0.96], [0.98, 0.8], [1.0, 0.62], [1.0, 0.32]], c, [2, 4])
			if lg: for k in 4: jan.call(0.125 + k * 0.165, 0.96, 0.275 + k * 0.165, 0.96, (0.275 if k < 3 else 0.245) + k * 0.165, 1.34, (0.125 if k else 0.155) + k * 0.165, 1.34)
			else:
				jan.call(0.18, 0.95, 0.43, 0.95, 0.43, 1.34, 0.255, 1.34); jan.call(0.45, 0.95, 0.72, 0.95, 0.615, 1.35, 0.45, 1.34)
			for u in [0.19 if not lg else 0.13, 0.81 if not lg else 0.88]: roda.call(w * u, 0.34)
	if tipo != "carrinho":
		var fz := 0.95 if tipo in ["van", "caminhao"] else 0.68
		for v in [0.12, d - 0.47]: chapa.call([em.call(w + 0.01, v, fz - 0.16), em.call(w + 0.01, v + 0.35, fz - 0.16), em.call(w + 0.01, v + 0.35, fz), em.call(w + 0.01, v, fz)], Color("fff3d0"), "liso")
		chapa.call([em.call(w + 0.02, 0.0, 0.34), em.call(w + 0.02, d, 0.34), em.call(w + 0.02, d, 0.46), em.call(w + 0.02, 0.0, 0.46)], Color("3a3f44"), "liso")
	mat = guarda
	_vaza = 0.0


func trailer(x: float, y: float, c := Color("e7ebee")) -> void:
	sombra(x, y, 6.2, 2.3, 2.6)
	var guarda := mat
	if geo: mat = "metal"
	caixa(x, y, 0.45, 6.2, 2.3, 2.3, c)
	if geo:
		caixa(x + 1.0, y + 0.6, 2.75, 1.2, 0.9, 0.35, Color("c9ced1")); claraboia(x + 3.8, y + 0.7, 2.75, 1.0, 0.8)
		caixa(x + 2.55, y + 2.3, 0, 0.95, 0.5, 0.25, Color("7a8186")); caixa(x + 2.55, y + 2.3, 0.25, 0.95, 0.25, 0.2, Color("7a8186"))
	mat = guarda
	na_y(x, y + 2.3, 2.75)
	r2(0, 1.25, 6.2, 0.22, Color("b0203a"))
	janela(0.6, 0.45, 1.1, 0.65); janela(4.4, 0.45, 1.1, 0.65)
	r2(2.6, 0.35, 0.85, 1.85, Color("51606b"))
	var est := PackedVector2Array()
	for i in 10:
		est.append(Vector2(3.02, 0.95) * e + Vector2.from_angle(-PI / 2 + i * PI / 5) * (0.28 if i % 2 == 0 else 0.12) * e)
	if not noite:
		s.pinta(Svg.reta(est), Color("f5c542"))
	s.fecha()


func refletor(x: float, y: float, h := 3.2, graus := 0.0) -> void:
	if not noite:
		for a in [0.0, 2.1, 4.2]:
			s.traco(Svg.reta([p(x, y, h * 0.35), p(x + cos(a) * 0.6, y + sin(a) * 0.6)], false), Color("24282c"), 1.8)
		s.traco(Svg.reta([p(x, y, h * 0.2), p(x, y, h)], false), Color("2f3439"), 2.4)
		var o := p(x, y, h)
		s.em(o, 1.0, graus)
		s.pinta(Svg.ret(-0.42 * e, -0.3 * e, 0.7 * e, 0.6 * e, 0.08 * e), Color("24282c"))
		s.pinta(Svg.ret(0.24 * e, -0.36 * e, 0.12 * e, 0.72 * e), Color("fff3c9"))
		s.fecha()


func cone_transito(x: float, y: float) -> void:
	cone(x, y, 0, 0.22, 0.6, Color("e4652a"))


func caixote(x: float, y: float, t := 0.9, c := Color("a57b48")) -> void:
	var guarda := mat
	mat = "madeira"
	caixa(x, y, 0, t, t, t, c)
	mat = guarda
	na_y(x, y + t, t); r2(0.08, t * 0.42, t - 0.16, 0.1, c.darkened(0.3)); s.fecha()


func banco(x: float, y: float) -> void:
	var guarda := mat
	mat = "madeira"
	for l in [0.12, 1.45]: caixa(x + l, y + 0.05, 0, 0.12, 0.34, 0.35, Color("3a3f44"))
	caixa(x, y, 0.35, 1.7, 0.45, 0.1, Color("8a5f38")); caixa(x, y - 0.05, 0.45, 1.7, 0.08, 0.5, Color("8a5f38"))
	mat = guarda


func canteiro(x: float, y: float, w: float, d: float) -> void:
	caixa(x, y, 0, w, d, 0.3, Color("c9c2b4"), Color("5d8a4e"))
	for i in int(w * d * 1.3):
		var q := p(x + rng.randf_range(0.2, w - 0.2), y + rng.randf_range(0.2, d - 0.2), 0.45)
		if not noite:
			s.pinta(Svg.oval(q, 0.13 * e, 0.13 * e), Color(["d9455a", "f2c230", "f4efe4", "c46ab0"][i % 4]))
