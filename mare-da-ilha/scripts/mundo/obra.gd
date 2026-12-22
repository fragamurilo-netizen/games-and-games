class_name Obra
extends RefCounted
## Canteiro: junta peças numa malha só, uma superfície por material. UV em metros, u ao longo da peça.
## Parede com vão de verdade, janela, porta, telhado de telha moldada, guarda-corpo e escada.

var st := {}                          # material -> [vértices, normais, uv, cores, índices]
static var _m := {}


static func material(k: String) -> Material:
	if _m.has(k):
		return _m[k]
	var tipos := {"reboco": 0, "parede": 0, "madeira": 1, "telha": 2, "pedra": 3, "palha": 4}
	var m := ShaderMaterial.new()
	if k == "vidraca":
		m.shader = load("res://assets/shaders/vidraca.gdshader")
	elif tipos.has(k):
		m.shader = load("res://assets/shaders/obra.gdshader")
		m.set_shader_parameter("tipo", tipos[k])
		m.set_shader_parameter("pinta", 1.0 if k == "parede" else 0.0)
		m.set_shader_parameter("ruido", Texturas.mar("ruido"))
		var f := "dirty_concrete_%s_2k" if k == "pedra" else "plastered_wall_03_%s_1k"
		m.set_shader_parameter("foto", Texturas.de("res://assets/texturas/%s.jpg" % (f % "diff")))
		m.set_shader_parameter("foto_n", Texturas.de("res://assets/texturas/%s.jpg" % (f % "nor_gl"), true))
	else:
		return Cenario.material(k)
	_m[k] = m
	return m


static func anoitecer(q: float) -> void:
	(material("vidraca") as ShaderMaterial).set_shader_parameter("noite", q)


## Claridade do dia (0 a 1): a luz que o chão devolve para forro e beiral.
static func clarear(q: float) -> void:
	for k: String in ["reboco", "parede", "madeira", "telha", "pedra", "palha"]:
		(material(k) as ShaderMaterial).set_shader_parameter("dia", q)


func _s(m: String) -> Array:
	if not st.has(m):
		st[m] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	return st[m]


## Face de a, b, c, d (a normal sai de quem vê a-b-c no sentido horário).
func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cor: Color, uv := Vector2.ZERO) -> void:
	var s := _s(m)
	var n := (c - a).cross(b - a).normalized()
	if uv == Vector2.ZERO:
		uv = Vector2(a.distance_to(b), a.distance_to(d))
	var k: int = s[0].size()
	s[0].append_array([a, b, c, d]); s[1].append_array([n, n, n, n])
	s[2].append_array([Vector2.ZERO, Vector2(uv.x, 0), uv, Vector2(0, uv.y)] if uv.x >= uv.y else [Vector2.ZERO, Vector2(0, uv.x), Vector2(uv.y, uv.x), Vector2(uv.y, 0)])
	s[3].append_array([cor, cor, cor, cor]); s[4].append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## Quad com UV dado (u, v em ordem), sem trocar os eixos.
func quad_uv(m: String, p: Array, uv: Array, cor: Color, n := Vector3.ZERO) -> void:
	var s := _s(m)
	if n == Vector3.ZERO:
		n = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).normalized()
	var k: int = s[0].size()
	for i in 4:
		s[0].append(p[i]); s[1].append(n); s[2].append(uv[i]); s[3].append(cor)
	s[4].append_array([k, k + 1, k + 2, k, k + 2, k + 3])


func caixa(m: String, t: Transform3D, tam: Vector3, cor: Color) -> void:
	var h := tam * 0.5
	var p := []
	for i in 8:
		p.append(t * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for f: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
		quad(m, p[f[0]], p[f[1]], p[f[2]], p[f[3]], cor)


func bloco(m: String, c: Vector3, tam: Vector3, cor: Color, giro := 0.0) -> void:
	caixa(m, Transform3D(Basis(Vector3.UP, giro), c), tam, cor)


func barra(m: String, a: Vector3, b: Vector3, r: float, cor: Color) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized() if absf(y.y) < 0.9 else Vector3.RIGHT.slide(y).normalized()
	caixa(m, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), Vector3(r * 2, d.length(), r * 2), cor)


## Tubo redondo liso (coluna, poste, caixa-d'água).
func roda(m: String, a: Vector3, b: Vector3, ra: float, rb: float, cor: Color, lados := 12, tampa := true) -> void:
	var s := _s(m)
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized(); var z := x.cross(y)
	var k: int = s[0].size()
	for i in lados + 1:
		var g := TAU * i / lados
		var n := x * cos(g) + z * sin(g)
		for q: Array in [[a, ra, 0.0], [b, rb, a.distance_to(b)]]:
			s[0].append(q[0] + n * float(q[1])); s[1].append(n); s[2].append(Vector2(q[2], TAU * ra * i / lados)); s[3].append(cor)
		if i < lados:
			var j := k + i * 2
			s[4].append_array([j, j + 1, j + 2, j + 2, j + 1, j + 3])
	if tampa:
		for i in lados:
			var g0 := TAU * i / lados; var g1 := TAU * (i + 1) / lados
			var p0 := b + (x * cos(g0) + z * sin(g0)) * rb; var p1 := b + (x * cos(g1) + z * sin(g1)) * rb
			quad_uv(m, [b, p1, p0, p0], [Vector2.ZERO, Vector2(rb, 0), Vector2(0, rb), Vector2(0, rb)], cor, y)


func malha() -> ArrayMesh:
	var out := ArrayMesh.new()
	for k: String in st:
		var s: Array = st[k]
		var ar := []; ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = s[0]; ar[Mesh.ARRAY_NORMAL] = s[1]; ar[Mesh.ARRAY_TEX_UV] = s[2]; ar[Mesh.ARRAY_COLOR] = s[3]; ar[Mesh.ARRAY_INDEX] = s[4]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		out.surface_set_material(out.get_surface_count() - 1, material(k))
	return out


# ------------------------------------------------------------------ parede e vãos

## Parede de `o` (canto de baixo, face de fora) no rumo `u`, para fora = `n`. vaos: [x, y, largura, altura].
func parede(m: String, o: Vector3, u: Vector3, n: Vector3, comp: float, alt: float, esp: float, vaos: Array, cor: Color) -> void:
	var b := Basis(u, Vector3.UP, n)
	if b.determinant() < 0.0:
		b = Basis(-u, Vector3.UP, n)
	var peca := func(x0: float, x1: float, y0: float, y1: float) -> void:
		if x1 - x0 > 0.002 and y1 - y0 > 0.002:
			caixa(m, Transform3D(b, o + u * (x0 + x1) * 0.5 + Vector3.UP * (y0 + y1) * 0.5 - n * esp * 0.5), Vector3(x1 - x0, y1 - y0, esp), cor)
	var v := vaos.duplicate()
	v.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var x := 0.0
	for a: Array in v:
		peca.call(x, a[0], 0.0, alt)
		peca.call(a[0], a[0] + a[2], 0.0, a[1])
		peca.call(a[0], a[0] + a[2], float(a[1]) + float(a[3]), alt)
		x = float(a[0]) + float(a[2])
	peca.call(x, comp, 0.0, alt)


## Janela num vão: batente, peitoril, duas folhas com vidro, cortina e veneziana aberta.
func janela(o: Vector3, u: Vector3, n: Vector3, w: float, h: float, esp: float, cor: Color, folha: Color, veneziana: bool, r: RandomNumberGenerator, fino := true) -> void:
	var up := Vector3.UP
	var c := o + u * w * 0.5 + up * h * 0.5
	var b := Basis(u, up, n) if Basis(u, up, n).determinant() > 0.0 else Basis(-u, up, n)
	var luz := Color(r.randf(), r.randf(), 0)
	var dv := -n * esp * 0.45
	quad("vidraca", c + dv - u * w * 0.5 + up * h * 0.5, c + dv + u * w * 0.5 + up * h * 0.5, c + dv + u * w * 0.5 - up * h * 0.5, c + dv - u * w * 0.5 - up * h * 0.5, luz)
	if not fino:
		return
	var bat := 0.055
	for s: float in [-1.0, 1.0]:
		caixa("madeira", Transform3D(b, c + u * s * (w * 0.5 - bat * 0.5) - n * (esp * 0.5 - 0.02)), Vector3(bat, h, esp + 0.05), cor)
		caixa("madeira", Transform3D(b, c + up * s * (h * 0.5 - bat * 0.5) - n * (esp * 0.5 - 0.02)), Vector3(w, bat, esp + 0.05), cor)
	caixa("pedra", Transform3D(b, c - up * (h * 0.5 + 0.03) + n * 0.045), Vector3(w + 0.16, 0.055, 0.16), Color(0.72, 0.69, 0.64))
	for s: float in [-1.0, 0.0, 1.0]:
		caixa("madeira", Transform3D(b, c + dv + u * s * (w * 0.5 - 0.085)), Vector3(0.06 if s != 0.0 else 0.09, h - 0.1, 0.045), cor)
	for y: float in [-0.5, 0.5]:
		caixa("madeira", Transform3D(b, c + dv + up * y * (h - 0.17)), Vector3(w - 0.1, 0.065, 0.045), cor)
	caixa("madeira", Transform3D(b, c + dv + up * h * 0.14), Vector3(w - 0.1, 0.03, 0.03), cor)
	# cortina de dentro, em pregas
	var ct := Color.from_hsv(r.randf_range(0.05, 0.16), r.randf_range(0.04, 0.22), r.randf_range(0.72, 0.92))
	var ab := r.randf_range(0.18, 0.46)
	for s: float in [-1.0, 1.0]:
		for k in 6:
			var xa := s * w * (0.5 - ab * k / 6.0); var xb := s * w * (0.5 - ab * (k + 1) / 6.0)
			var za := 0.03 if k % 2 == 0 else -0.02; var zb := 0.03 if k % 2 == 1 else -0.02
			var f := c - n * (esp + 0.06)
			var p := [f + u * xa + n * za + up * h * 0.5, f + u * xb + n * zb + up * h * 0.5, f + u * xb + n * zb - up * h * 0.52, f + u * xa + n * za - up * h * 0.52]
			quad("tinta", p[0], p[1], p[2], p[3], ct); quad("tinta", p[1], p[0], p[3], p[2], ct)
	if veneziana:
		var fw := w * 0.5
		for s: float in [-1.0, 1.0]:
			var ab2 := s * r.randf_range(0.10, 0.32)
			var bu := b * Basis(Vector3.UP, (-ab2 if b.x.dot(u) > 0.0 else ab2))
			var e := c + u * s * (w * 0.5) + n * 0.035
			var vu := (bu.x if b.x.dot(u) > 0.0 else -bu.x) * s
			var cc := e + vu * fw * 0.5
			for q: float in [-1.0, 1.0]:
				caixa("madeira", Transform3D(bu, cc + bu.x * q * (fw * 0.5 - 0.035)), Vector3(0.07, h, 0.04), folha)
				caixa("madeira", Transform3D(bu, cc + up * q * (h * 0.5 - 0.04)), Vector3(fw - 0.14, 0.08, 0.04), folha)
			var nl := int((h - 0.16) / 0.075)
			for k in nl:
				caixa("madeira", Transform3D(bu * Basis(Vector3.RIGHT, 0.65), cc + up * (-h * 0.5 + 0.08 + (k + 0.5) * (h - 0.16) / nl)), Vector3(fw - 0.14, 0.07, 0.010), folha.darkened(0.06))


## Porta de almofadas no vão. abre = giro da folha (rad); 0 = fechada.
func porta(o: Vector3, u: Vector3, n: Vector3, w: float, h: float, esp: float, cor: Color, folha: Color, abre := 0.0) -> void:
	var up := Vector3.UP
	var b := Basis(u, up, n) if Basis(u, up, n).determinant() > 0.0 else Basis(-u, up, n)
	for s: float in [0.0, 1.0]:
		caixa("madeira", Transform3D(b, o + u * (s * w + (0.035 if s == 0.0 else -0.035)) + up * h * 0.5 - n * (esp * 0.5 - 0.02)), Vector3(0.07, h, esp + 0.06), cor)
	caixa("madeira", Transform3D(b, o + u * w * 0.5 + up * (h - 0.035) - n * (esp * 0.5 - 0.02)), Vector3(w, 0.07, esp + 0.06), cor)
	caixa("pedra", Transform3D(b, o + u * w * 0.5 + up * 0.012 - n * (esp * 0.5 - 0.03)), Vector3(w, 0.03, esp + 0.12), Color(0.66, 0.62, 0.56))
	var g := Basis(up, abre)
	var vu := g * u; var fn := g * n
	var fb := Basis(vu, up, fn) if Basis(vu, up, fn).determinant() > 0.0 else Basis(-vu, up, fn)
	var fw := w - 0.14
	var e := o + u * 0.07 - n * esp * 0.4
	caixa("madeira", Transform3D(fb, e + vu * fw * 0.5 + up * (h - 0.09) * 0.5), Vector3(fw, h - 0.11, 0.035), folha)
	for l: float in [-1.0, 1.0]:
		for q: Array in [[0.27, 0.26, 0.42], [0.73, 0.26, 0.42], [0.27, 0.70, 0.90], [0.73, 0.70, 0.90]]:
			var ph := (float(q[2]) if float(q[1]) < 0.5 else 0.92) * 0.8
			caixa("madeira", Transform3D(fb, e + vu * fw * float(q[0]) + up * h * float(q[1]) + fn * l * 0.020), Vector3(fw * 0.34, ph, 0.018), folha.lightened(0.05))
		roda("metal", e + vu * (fw - 0.07) + up * 1.02 + fn * l * 0.02, e + vu * (fw - 0.07) + up * 1.02 + fn * l * 0.075, 0.014, 0.026, Color(0.75, 0.68, 0.5), 8)


# ------------------------------------------------------------------ telhado

## Duas águas com a cumeeira no eixo X de `t` (origem no meio, na altura da parede).
## barro = telha capa e canal; senão, chapa ondulada. fino = false é a versão de longe, lisa.
func telhado(t: Transform3D, w: float, d: float, alt: float, beiral: float, cor: Color, barro := true, fino := true) -> void:
	var inc := alt / (d * 0.5)
	var hx := w * 0.5 + beiral
	var fund := d * 0.5 + beiral
	var comp := fund * sqrt(1.0 + inc * inc)
	var mad := Color(0.36, 0.25, 0.17)
	for s: float in [-1.0, 1.0]:
		var desce := (t.basis * Vector3(0, -inc, s)).normalized()
		var nn := (t.basis * Vector3(0, 1.0, s * inc)).normalized()
		var lx := t.basis.x * s                        # cresce para o lado que deixa a face virada para fora
		var topo := t * Vector3(0, alt, 0)
		_agua(topo + nn * 0.05, lx, desce, nn, hx, comp, cor, barro, fino)
		# forro de ripa, caibros e testeira
		var a := topo - lx * hx; var b := topo + lx * hx
		quad("madeira", b, a, a + desce * comp, b + desce * comp, Color(0.52, 0.38, 0.26))
		if fino:
			var nc := int(hx * 2.0 / 0.62)
			for i in nc + 1:
				var p := a + lx * (0.06 + (hx * 2.0 - 0.12) * i / nc) - nn * 0.05
				caixa("madeira", Transform3D(Basis(lx, nn, desce) if Basis(lx, nn, desce).determinant() > 0.0 else Basis(-lx, nn, desce), p + desce * comp * 0.5), Vector3(0.06, 0.09, comp - 0.02), mad)
		var e := topo + desce * comp - nn * 0.05
		caixa("madeira", Transform3D(Basis(lx, nn, desce) if Basis(lx, nn, desce).determinant() > 0.0 else Basis(-lx, nn, desce), e), Vector3(hx * 2.0 + 0.04, 0.17, 0.03), mad)
	# cumeeira
	var ca := t * Vector3(-hx, alt + 0.045, 0); var cb := t * Vector3(hx, alt + 0.045, 0)
	if barro and fino:
		var nk := int(hx * 2.0 / 0.40)
		for i in nk:
			roda("telha", ca.lerp(cb, float(i) / nk), ca.lerp(cb, (i + 1.08) / nk), 0.105, 0.125, cor, 9, false)
	else:
		roda("telha", ca, cb, 0.11, 0.11, cor, 6, false)


## Uma água do telhado: fiadas de telha moldadas na malha.
func _agua(topo: Vector3, lx: Vector3, desce: Vector3, nn: Vector3, hx: float, comp: float, cor: Color, barro: bool, fino: bool) -> void:
	var s := _s("telha")
	var k0: int = s[0].size()
	var passo := 0.215 if barro else 0.18
	var col := int(hx * 2.0 / passo); passo = hx * 2.0 / col
	if not fino:
		for q: Array in [[-hx, 0.0], [hx, 0.0], [hx, comp], [-hx, comp]]:
			s[0].append(topo + lx * float(q[0]) + desce * float(q[1])); s[1].append(nn); s[2].append(Vector2((float(q[0]) + hx) / passo, float(q[1]) / 0.40)); s[3].append(cor)
		s[4].append_array([k0, k0 + 1, k0 + 2, k0, k0 + 2, k0 + 3])
		return
	var fi := int(comp / 0.40) if barro else 1
	var pc := comp / fi
	var sub := 6 if barro else 4
	var amp := 0.042 if barro else 0.014
	var salto := 0.022 if barro else 0.0
	var n := col * sub + 1
	var us := PackedFloat32Array(); var hs := PackedFloat32Array(); var ns := PackedVector3Array()
	for i in n:
		var u := float(i) / sub
		us.append(u); hs.append(amp * sin(u * TAU))
		ns.append((nn - lx * amp * TAU / passo * cos(u * TAU)).normalized())
	for f in fi:
		var b: int = s[0].size()
		for l in 2:
			var o := topo + desce * (pc * (f + l) + 0.03 * l) + nn * salto * l - lx * hx
			for i in n:
				s[0].append(o + lx * us[i] * passo + nn * hs[i]); s[1].append(ns[i]); s[2].append(Vector2(minf(us[i], col - 0.001), f + 0.02 + 0.96 * l if barro else 0.5)); s[3].append(cor)
		for i in n - 1:
			s[4].append_array([b + i, b + i + 1, b + n + i, b + i + 1, b + n + i + 1, b + n + i])


# ------------------------------------------------------------------ varanda e escada

## Guarda-corpo com balaústres de a até b (na altura do piso).
func guarda(a: Vector3, b: Vector3, cor: Color, alt := 0.95) -> void:
	var up := Vector3.UP
	barra("madeira", a + up * alt, b + up * alt, 0.036, cor)
	barra("madeira", a + up * 0.12, b + up * 0.12, 0.024, cor)
	var n := maxi(int(a.distance_to(b) / 0.13), 1)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		barra("madeira", p + up * 0.12, p + up * alt, 0.013, cor)


## Escada que desce de `o` (beira do piso) no rumo `f` até o chão dado por `chao` (Callable de Vector3 -> y).
func escada(m: String, o: Vector3, f: Vector3, larg: float, chao: Callable, cor: Color, corrimao := true) -> float:
	var l := f.cross(Vector3.UP).normalized()
	var i := 0
	while i < 22:
		i += 1
		var p := o + f * (0.28 * (i - 0.5)) - Vector3.UP * 0.17 * i
		var y: float = chao.call(p)
		var macica := m != "madeira"
		var baixo := minf(y - 0.3, p.y - 0.1) if macica else p.y - 0.05
		caixa(m, Transform3D(Basis(l, Vector3.UP, l.cross(Vector3.UP)), Vector3(p.x, (p.y + baixo) * 0.5, p.z)), Vector3(larg, p.y - baixo, 0.29 if macica else 0.27), cor)
		if p.y - 0.17 <= y:
			break
	var fim := o + f * 0.28 * i - Vector3.UP * 0.17 * i
	if m == "madeira":
		for s: float in [-1.0, 1.0]:
			barra(m, o + l * s * larg * 0.5 - Vector3.UP * 0.14, fim + l * s * larg * 0.5 - Vector3.UP * 0.14, 0.045, cor.darkened(0.15))
	if corrimao and i > 3:
		for s: float in [-1.0, 1.0]:
			var a := o + l * s * (larg * 0.5 - 0.04); var b := fim + l * s * (larg * 0.5 - 0.04)
			barra("madeira", a + Vector3.UP * 0.92, b + Vector3.UP * 0.92, 0.032, Color(0.80, 0.76, 0.68))
			for q in range(0, i + 1, 2):
				var p := a.lerp(b, float(q) / i)
				barra("madeira", p - Vector3.UP * 0.05, p + Vector3.UP * 0.92, 0.022, Color(0.80, 0.76, 0.68))
	return 0.28 * i
