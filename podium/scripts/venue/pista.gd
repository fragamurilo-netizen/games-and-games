class_name Pista
extends RefCounted
## Pista de skate e BMX feita de peças exatas: caixa, rampa, escada, quarter, pirâmide e transição em volta de um contorno.
## A mesma peça responde a altura (`altura`, `normal`) e desenha a malha dela, então a roda encosta no que se vê e as quinas
## saem retas. As peças se sobrepõem à vontade: vale sempre a mais alta.
## Materiais do pista.gdshader: 0 concreto alisado, 1 pintura, 2 granito, 3 lateral de forma, 4 degrau, 5 calçada.

const CELA := 1.0
const FUNDO := -9.0

class Peca:
	var tipo := 0                   # 0 perfil, 1 quarter, 2 pirâmide, 3 contorno
	var area := Rect2()
	var eixo := 0                   # 0: o perfil corre em x; 1: em z
	var pts := PackedVector2Array() # (posição no eixo, altura)
	var base := 0.0
	var R := 0.0
	var h := 0.0
	var lip := 0.0
	var lado := 1.0                 # quarter: sobe para + ou para -
	var topo := Rect2()             # pirâmide
	var c := Vector2.ZERO           # contorno
	var half := Vector2.ZERO
	var r := 0.0
	var dentro := false
	var o := {}


var pecas: Array[Peca] = []
var lim := Rect2()
var _cel: Array[PackedInt32Array] = []
var _nx := 0
var _P := PackedVector3Array()
var _N := PackedVector3Array()
var _C := PackedColorArray()
var _U := PackedVector2Array()
var _V := PackedVector2Array()
# pincel
var _m := 0.0
var _cor := Color.WHITE


func _init(limite: Rect2) -> void:
	lim = limite


# ------------------------------------------------------------------ peças

## Perfil estendido na largura: `pts` são (posição, altura) em ordem crescente; posição repetida faz parede.
func perfil(eixo: int, a: float, b: float, pts: Array, o := {}) -> Peca:
	var q := Peca.new()
	q.eixo = eixo
	q.pts = PackedVector2Array(pts)
	q.base = float(o.get("base", 0.0))
	var t0 := q.pts[0].x
	var t1 := q.pts[q.pts.size() - 1].x
	q.area = Rect2(t0, a, t1 - t0, b - a) if eixo == 0 else Rect2(a, t0, b - a, t1 - t0)
	q.o = o
	pecas.append(q)
	return q


func caixa(x0: float, x1: float, z0: float, z1: float, y: float, o := {}) -> Peca:
	return perfil(1, x0, x1, [Vector2(z0, y), Vector2(z1, y)], o)


## Degraus de z0 (alto) a z1 (baixo).
func escada(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, n: int, o := {}) -> Peca:
	var pts: Array = []
	for i in n:
		var y := lerpf(y0, y1, float(i + 1) / n)
		if i < n - 1:
			pts.append(Vector2(lerpf(z0, z1, float(i) / (n - 1)), y))
			pts.append(Vector2(lerpf(z0, z1, float(i + 1) / (n - 1)), y))
	o["degrau"] = true
	return perfil(1, x0, x1, pts, o)


## Quarter reto: `lip` é a borda, `lado` o sentido em que sobe.
func quarter(eixo: int, a: float, b: float, lip: float, lado: float, R: float, h: float, o := {}) -> Peca:
	var pts: Array = []
	var fim := acos((R - h) / R)
	var pe := R * sin(fim)
	var n := 22 if Stage.quality > 0 else 12
	for i in n + 1:
		var t := fim * i / n
		pts.append(Vector2(lip - lado * (pe - R * sin(t)), float(o.get("base", 0.0)) + R * (1.0 - cos(t))))
	if lado < 0.0:
		pts.reverse()
	var q := perfil(eixo, a, b, pts, o)
	q.tipo = 1
	q.R = R
	q.h = h
	q.lip = lip
	q.lado = lado
	return q


func piramide(fora: Rect2, topo: Rect2, h: float, o := {}) -> Peca:
	var q := Peca.new()
	q.tipo = 2
	q.area = fora
	q.topo = topo
	q.h = h
	q.o = o
	pecas.append(q)
	return q


## Transição em volta de um retângulo de cantos redondos: por dentro é piscina, por fora é vulcão ou espinha.
func contorno(c: Vector2, half: Vector2, r: float, R: float, h: float, dentro: bool, o := {}) -> Peca:
	var q := Peca.new()
	q.tipo = 3
	q.c = c
	q.half = half
	q.r = r
	q.R = R
	q.h = h
	q.dentro = dentro
	q.area = lim if dentro else Rect2(c - half, half * 2.0).grow(R)
	q.o = o
	pecas.append(q)
	return q


# ------------------------------------------------------------------ contato

func fecha() -> void:
	_nx = int(ceilf(lim.size.x / CELA))
	var nz := int(ceilf(lim.size.y / CELA))
	_cel.resize(_nx * nz)
	for j in nz:
		for i in _nx:
			var cel := Rect2(lim.position + Vector2(i, j) * CELA, Vector2(CELA, CELA)).grow(0.01)
			var l := PackedInt32Array()
			for k in pecas.size():
				if pecas[k].area.intersects(cel):
					l.append(k)
			_cel[j * _nx + i] = l


func _lista(x: float, z: float) -> PackedInt32Array:
	var i := clampi(int((x - lim.position.x) / CELA), 0, _nx - 1)
	var j := clampi(int((z - lim.position.y) / CELA), 0, _cel.size() / _nx - 1)
	return _cel[j * _nx + i]


func _uma(q: Peca, x: float, z: float) -> float:
	match q.tipo:
		0:
			var a := q.area
			if x < a.position.x or z < a.position.y or x > a.end.x or z > a.end.y:
				return FUNDO
			var t := x if q.eixo == 0 else z
			for i in range(1, q.pts.size()):
				var p1 := q.pts[i]
				if t <= p1.x:
					var p0 := q.pts[i - 1]
					return p1.y if p1.x - p0.x < 0.0001 else lerpf(p0.y, p1.y, (t - p0.x) / (p1.x - p0.x))
			return q.pts[q.pts.size() - 1].y
		1:
			var a := q.area
			if x < a.position.x or z < a.position.y or x > a.end.x or z > a.end.y:
				return FUNDO
			return q.base + Terrain.quarter((q.lip - (x if q.eixo == 0 else z)) * q.lado, q.R, q.h)
		2:
			var f := q.area
			var fx := minf((x - f.position.x) / (q.topo.position.x - f.position.x), (f.end.x - x) / (f.end.x - q.topo.end.x))
			var fz := minf((z - f.position.y) / (q.topo.position.y - f.position.y), (f.end.y - z) / (f.end.y - q.topo.end.y))
			return q.h * minf(1.0, minf(fx, fz))
		_:
			var s := Terrain.rbox(Vector2(x, z) - q.c, q.half, q.r)
			return Terrain.quarter(-s if q.dentro else s, q.R, q.h)


func altura(x: float, z: float) -> float:
	x = clampf(x, lim.position.x, lim.end.x)
	z = clampf(z, lim.position.y, lim.end.y)
	var y := 0.0
	for k in _lista(x, z):
		y = maxf(y, _uma(pecas[k], x, z))
	return y


## Inclinação da peça que está por cima, sem misturar com a parede ou o degrau do lado.
func normal(x: float, z: float) -> Vector3:
	x = clampf(x, lim.position.x, lim.end.x)
	z = clampf(z, lim.position.y, lim.end.y)
	var y := 0.0005
	var q: Peca = null
	for k in _lista(x, z):
		var h := _uma(pecas[k], x, z)
		if h > y:
			y = h
			q = pecas[k]
	if q == null or q.o.has("degrau"):
		return Vector3.UP
	var e := 0.02
	var x0 := maxf(x - e, q.area.position.x)
	var x1 := minf(x + e, q.area.end.x)
	var z0 := maxf(z - e, q.area.position.y)
	var z1 := minf(z + e, q.area.end.y)
	var dx := (_uma(q, x1, z) - _uma(q, x0, z)) / maxf(x1 - x0, 0.001)
	var dz := (_uma(q, x, z1) - _uma(q, x, z0)) / maxf(z1 - z0, 0.001)
	return Vector3(-dx, 1.0, -dz).normalized()


# ------------------------------------------------------------------ malha

func pinta(m: int, c: Variant) -> void:
	_m = m
	_cor = (c if c is Color else Color.html(str(c)) as Color).srgb_to_linear()


## Quatro cantos em volta; a face vira sozinha para o lado da normal. `w` é o gasto em cada canto.
func _quad(p: Array, n: Array, uv: Array, w := [0.0, 0.0, 0.0, 0.0]) -> void:
	var a: Vector3 = p[0]
	var g := ((p[2] as Vector3) - a).cross((p[1] as Vector3) - a) + ((p[3] as Vector3) - a).cross((p[2] as Vector3) - a)
	var ordem := [0, 1, 2, 0, 2, 3] if g.dot(n[0]) + g.dot(n[2]) >= 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in ordem:
		_P.append(p[i])
		_N.append(n[i])
		_C.append(_cor)
		_U.append(Vector2(_m, w[i]))
		_V.append(uv[i])


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w := [0.0, 0.0, 0.0, 0.0]) -> void:
	var uv: Array = []
	for q: Vector3 in [a, b, c, d]:
		uv.append(Vector2(q.x, q.z) if absf(n.y) > 0.6 else (Vector2(q.z, q.y) if absf(n.x) > absf(n.z) else Vector2(q.x, q.y)))
	_quad([a, b, c, d], [n, n, n, n], uv, w)


func _ponto(eixo: int, t: float, y: float, w: float) -> Vector3:
	return Vector3(t, y, w) if eixo == 0 else Vector3(w, y, t)


## Opções de cor de cada peça: `mat`, `cor` (superfície), `lmat`, `lcor` (laterais e paredes), `faixa` (cor pintada em degraus).
func monta(parent: Node3D, chao: Color, extra := 0.0) -> MeshInstance3D:
	var L := lim.grow(extra)
	pinta(0, chao)
	_face(Vector3(L.position.x, 0, L.position.y), Vector3(L.end.x, 0, L.position.y), Vector3(L.end.x, 0, L.end.y), Vector3(L.position.x, 0, L.end.y), Vector3.UP)
	for q in pecas:
		if q.o.has("oculta"):
			continue
		match q.tipo:
			0, 1: _d_perfil(q, chao)
			2: _d_piramide(q, chao)
			3: _d_contorno(q, chao)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _P
	arr[Mesh.ARRAY_NORMAL] = _N
	arr[Mesh.ARRAY_COLOR] = _C
	arr[Mesh.ARRAY_TEX_UV] = _U
	arr[Mesh.ARRAY_TEX_UV2] = _V
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# quem faz sombra é uma cópia um pouco para dentro nas curvas: sem isso a divisa entre luz e sombra sai serrilhada
	var S := _P.duplicate()
	for i in S.size():
		var nv := _N[i]
		if nv.y > 0.02 and nv.y < 0.9999:
			S[i] -= nv * 0.06
	var so: Array = []
	so.resize(Mesh.ARRAY_MAX)
	so[Mesh.ARRAY_VERTEX] = S
	var ms := ArrayMesh.new()
	ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, so)
	var sombra := MeshInstance3D.new()
	sombra.mesh = ms
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(sombra)
	return mi


static func material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/pista.gdshader")
	sm.set_shader_parameter("relevo", Build.relief("foto_concreto" if Gfx.at(Gfx.ALTA) else "mat_concreto"))
	sm.set_shader_parameter("photo", Gfx.at(Gfx.ALTA))
	return sm


func _d_perfil(q: Peca, chao: Color) -> void:
	var o := q.o
	var mat := int(o.get("mat", 0))
	var cor: Color = o.get("cor", chao)
	var lmat := int(o.get("lmat", 3 if mat != 2 else 2))
	var lcor: Color = o.get("lcor", cor.darkened(0.06) if mat != 1 else chao.darkened(0.06))
	var a := q.area.position.y if q.eixo == 0 else q.area.position.x
	var b := q.area.end.y if q.eixo == 0 else q.area.end.x
	var chf := float(o.get("chanfro", 0.0))
	var n := q.pts.size()
	# normal de cada trecho e, onde a dobra é suave, a média com o vizinho
	var ns: Array[Vector3] = []
	for i in n - 1:
		var d := q.pts[i + 1] - q.pts[i]
		var v := Vector2(-d.y, d.x).normalized()
		ns.append(_ponto(q.eixo, v.x, v.y, 0.0))
	var s := 0.0
	var total := 0.0
	for i in n - 1:
		total += q.pts[i].distance_to(q.pts[i + 1])
	var side0 := _ponto(q.eixo, 0, 0, -1)
	for i in n - 1:
		var p0 := q.pts[i]
		var p1 := q.pts[i + 1]
		var ds := p0.distance_to(p1)
		var n0 := ns[i]
		var n1 := ns[i]
		if i > 0 and ns[i - 1].dot(ns[i]) > 0.9:
			n0 = (ns[i - 1] + ns[i]).normalized()
		if i < n - 2 and ns[i + 1].dot(ns[i]) > 0.9:
			n1 = (ns[i + 1] + ns[i]).normalized()
		var parede := absf(p1.x - p0.x) < 0.0001
		pinta((4 if o.has("degrau") else lmat) if parede else mat, (o.get("faixa", lcor) as Color) if parede else cor)
		if parede and o.has("faixa"):
			_m = 1
		var w0 := 0.0
		var w1 := 0.0
		if q.tipo == 1:
			var u0 := s / total if q.lado > 0.0 else 1.0 - s / total
			var u1 := (s + ds) / total if q.lado > 0.0 else 1.0 - (s + ds) / total
			w0 = smoothstep(0.72, 1.0, u0)
			w1 = smoothstep(0.72, 1.0, u1)
		var v0 := p0.x if q.tipo != 1 else s
		var v1 := p1.x if q.tipo != 1 else s + ds
		if parede:
			v0 = p0.y
			v1 = p1.y
		var A := a + (chf if not parede else 0.0)
		var B := b - (chf if not parede else 0.0)
		_quad([_ponto(q.eixo, p0.x, p0.y, A), _ponto(q.eixo, p0.x, p0.y, B), _ponto(q.eixo, p1.x, p1.y, B), _ponto(q.eixo, p1.x, p1.y, A)],
			[n0, n0, n1, n1], [Vector2(a, v0), Vector2(b, v0), Vector2(b, v1), Vector2(a, v1)], [w0, w0, w1, w1])
		s += ds
		if parede:
			continue
		# laterais, com a quina quebrada
		for k in 2:
			var w := a if k == 0 else b
			var out := side0 if k == 0 else -side0
			var y0 := p0.y - chf
			var y1 := p1.y - chf
			if chf > 0.0:
				pinta(mat, cor)
				var ww := A if k == 0 else B
				var nn := (n0 + out).normalized()
				_quad([_ponto(q.eixo, p0.x, p0.y, ww), _ponto(q.eixo, p0.x, y0, w), _ponto(q.eixo, p1.x, y1, w), _ponto(q.eixo, p1.x, p1.y, ww)],
					[n0, out, out, n0] if nn != Vector3.ZERO else [], [Vector2(w, v0), Vector2(w, v0), Vector2(w, v1), Vector2(w, v1)], [1.0, 1.0, 1.0, 1.0])
			if maxf(y0, y1) > q.base + 0.001:
				pinta(lmat, lcor)
				_face(_ponto(q.eixo, p0.x, y0, w), _ponto(q.eixo, p1.x, y1, w), _ponto(q.eixo, p1.x, q.base, w), _ponto(q.eixo, p0.x, q.base, w), out)
	# pontas
	for k in 2:
		var e := q.pts[0] if k == 0 else q.pts[n - 1]
		if e.y > q.base + 0.005:
			pinta(lmat, lcor)
			var out := _ponto(q.eixo, -1.0 if k == 0 else 1.0, 0, 0)
			_face(_ponto(q.eixo, e.x, e.y, a), _ponto(q.eixo, e.x, e.y, b), _ponto(q.eixo, e.x, q.base, b), _ponto(q.eixo, e.x, q.base, a), out)


func _d_piramide(q: Peca, chao: Color) -> void:
	var f := q.area
	var t := q.topo
	var fo := [Vector3(f.position.x, 0, f.position.y), Vector3(f.end.x, 0, f.position.y), Vector3(f.end.x, 0, f.end.y), Vector3(f.position.x, 0, f.end.y)]
	var to := [Vector3(t.position.x, q.h, t.position.y), Vector3(t.end.x, q.h, t.position.y), Vector3(t.end.x, q.h, t.end.y), Vector3(t.position.x, q.h, t.end.y)]
	pinta(int(q.o.get("mat", 0)), q.o.get("cor", chao))
	_face(to[0], to[1], to[2], to[3], Vector3.UP)
	for i in 4:
		var j := (i + 1) % 4
		var a: Vector3 = fo[i]
		var b: Vector3 = fo[j]
		var c: Vector3 = to[j]
		var d: Vector3 = to[i]
		var n := (b - a).cross(d - a).normalized()
		if n.y < 0.0:
			n = -n
		pinta(int(q.o.get("fmat", 0)), (q.o.get("fcor", chao) as Color).darkened(0.05 if i % 2 else 0.0))
		var u := (b - a).normalized()
		var v := n.cross(u)
		var uv: Array = []
		for p: Vector3 in [a, b, c, d]:
			uv.append(Vector2(u.dot(p), v.dot(p - a)))
		_quad([a, b, c, d], [n, n, n, n], uv)


## Pontos do contorno em ordem, com a normal para fora e a distância percorrida.
static func volta(c: Vector2, half: Vector2, r: float, n := 14) -> Array:
	var out: Array = []
	var s := 0.0
	for q in 4:
		var ce := c + Vector2((half.x - r) * (1.0 if q in [0, 3] else -1.0), (half.y - r) * (1.0 if q < 2 else -1.0))
		for i in n + 1:
			var a := PI * 0.5 * (q + float(i) / n)
			var d := Vector2(cos(a), sin(a))
			var p := ce + d * r
			if not out.is_empty():
				s += p.distance_to(out[-1][0])
			out.append([p, d, s, ce])
	out.append([out[0][0], out[0][1], s + (out[-1][0] as Vector2).distance_to(out[0][0]), out[0][3]])
	return out


func _d_contorno(q: Peca, chao: Color) -> void:
	var pts := volta(q.c, q.half, q.r, 20 if q.r > 2.0 else 12)
	var fim := acos((q.R - q.h) / q.R)
	var pe := q.R * sin(fim)
	var n := 20 if Stage.quality > 0 else 11
	var sg := -1.0 if q.dentro else 1.0
	var cor: Color = q.o.get("cor", chao)
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		for k in n:
			var t0 := fim * k / n
			var t1 := fim * (k + 1) / n
			var d0 := pe - q.R * sin(t0)
			var d1 := pe - q.R * sin(t1)
			var y0 := q.R * (1.0 - cos(t0))
			var y1 := q.R * (1.0 - cos(t1))
			var P := func(e: Array, d: float, y: float) -> Vector3:
				var g: Vector2 = (e[0] as Vector2) + (e[1] as Vector2) * d * sg
				return Vector3(g.x, y, g.y)
			var M := func(e: Array, t: float) -> Vector3:
				var g: Vector2 = (e[1] as Vector2) * sg * sin(t)
				return Vector3(g.x, cos(t), g.y)
			var w0 := smoothstep(0.70, 1.0, float(k) / n)
			var w1 := smoothstep(0.70, 1.0, float(k + 1) / n)
			# azulejo logo abaixo da borda da piscina
			pinta(int(q.o.get("mat", 0)), cor)
			if q.o.has("azulejo") and y0 > q.h - 0.34:
				pinta(6, q.o["azulejo"])
			_quad([P.call(a, d0, y0), P.call(b, d0, y0), P.call(b, d1, y1), P.call(a, d1, y1)],
				[M.call(a, t0), M.call(b, t0), M.call(b, t1), M.call(a, t1)],
				[Vector2(a[2], q.R * t0), Vector2(b[2], q.R * t0), Vector2(b[2], q.R * t1), Vector2(a[2], q.R * t1)], [w0, w0, w1, w1])
		# tampa: por dentro da crista ou, na piscina, até o limite da pista
		pinta(int(q.o.get("tmat", 0)), q.o.get("tcor", chao))
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		var qa := q.c
		var qb := q.c
		if q.dentro:
			qa = _limite(a)
			qb = _limite(b)
		else:
			qa = Vector2(clampf(pa.x, q.c.x - q.half.x + q.r, q.c.x + q.half.x - q.r), q.c.y)
			qb = Vector2(clampf(pb.x, q.c.x - q.half.x + q.r, q.c.x + q.half.x - q.r), q.c.y)
		_face(Vector3(pa.x, q.h, pa.y), Vector3(pb.x, q.h, pb.y), Vector3(qb.x, q.h, qb.y), Vector3(qa.x, q.h, qa.y), Vector3.UP)


## Da borda para fora até a beirada retangular do deck.
func _limite(e: Array) -> Vector2:
	var ce: Vector2 = e[3]
	var d: Vector2 = e[1]
	var tx := INF
	var tz := INF
	if absf(d.x) > 0.001:
		tx = ((lim.end.x if d.x > 0.0 else lim.position.x) - ce.x) / d.x
	if absf(d.y) > 0.001:
		tz = ((lim.end.y if d.y > 0.0 else lim.position.y) - ce.y) / d.y
	return ce + d * minf(tx, tz)


## Letreiro pintado sobre uma peça plana.
static func letra(parent: Node3D, txt: String, t: Transform3D, alt: float, col: Color) -> void:
	var tm := TextMesh.new()
	tm.text = txt
	tm.font = load("res://assets/fonts/destaque.ttf")
	tm.font_size = 64
	tm.pixel_size = alt / 46.0
	tm.depth = 0.0
	tm.curve_step = 1.5
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/letra_piso.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("plano", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = t
	parent.add_child(mi)
