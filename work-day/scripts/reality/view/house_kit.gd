extends Furniture
## Peças que os móveis da casa dividem: casca lisa a partir de anéis, almofadão com vivo e costura, torno para
## louça e vidro, frente de armário com folga, puxador, e as cores dos panos (material único reality_pano).

const LINHO := 0
const VELUDO := 1
const LA := 2
const ALGODAO := 3
const MATELASSE := 8
const LISTRA := 9
const TRICO := 10
const FAVO := 11
const LOUCA := {"p": "liso", "a": "#ffffff", "r": 0.10, "bump": 0, "v": 0.15}


# ------------------------------------------------------------------ materiais

## Um material para todos os panos; a cor e o tecido vão no vértice (ver _pc).
static func _pano(c: Dictionary) -> Material:
	return pano_mat(c.casa)


static func pano_mat(casa: Node) -> Material:
	var m := ShaderMaterial.new()
	if casa._shared.has("pano"):
		return casa._shared["pano"]
	m.shader = preload("res://assets/shaders/reality_pano.gdshader")
	for k: Array in [["linho", "rough_linen_diff"], ["linho_n", "rough_linen_nor_gl"], ["la", "poly_wool_herringbone_diff"], ["la_n", "poly_wool_herringbone_nor_gl"]]:
		m.set_shader_parameter(k[0], Mats._map("res://assets/pbr/%s_1k.jpg" % k[1]))
	return casa.shared("pano", m)


## Cor de pano para o vértice: sRGB já multiplicada pela sombra da fresta, com o tecido no alfa.
static func _pc(cor: Color, tecido: int, ao := 1.0) -> Color:
	var g := pow(ao, 0.4545)
	return Color(cor.r * g, cor.g * g, cor.b * g, float(tecido) / 16.0)


## Vivo, costura e franja: meio passo no alfa avisa o shader para recolher o fio quando ele fica mais fino que um pixel.
static func _pf(cor: Color, tecido: int, ao := 1.0) -> Color:
	var p := _pc(cor, tecido, ao)
	p.a += 0.5 / 16.0
	return p


## Cor principal do material `role` do móvel, em sRGB.
static func _hexcor(c: Dictionary, role: String, senao := "#cccccc") -> Color:
	var m: Dictionary = c.f.mat
	if not m.has(role):
		return Color(senao)
	return Color(str(Mats._resolve(m[role]).get("a", senao)))


static func _vidro(c: Dictionary) -> Material:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_vidro.gdshader")
	return c.casa.shared("vidro_copo", m)


# ------------------------------------------------------------------ cascas

## Grade lisa de `nr` anéis com `np` pontos. `vira` = 1 quando anel x subida aponta para fora.
static func _grade(mb: MeshBatch, p: PackedVector3Array, nr: int, np: int, closed: bool, mat: Material, cols: PackedColorArray, uvs: PackedVector2Array, vira := 1.0) -> void:
	var s: Dictionary = mb._s(mat)
	var base: int = s["v"].size()
	var n := PackedVector3Array()
	n.resize(p.size())
	for k in nr:
		var up := mini(k + 1, nr - 1) * np
		var dn := maxi(k - 1, 0) * np
		var row := k * np
		for i in np:
			var i1 := i + 1
			var i0 := i - 1
			if closed:
				i1 = i1 % np
				i0 = (i0 + np) % np
			else:
				i1 = mini(i1, np - 1)
				i0 = maxi(i0, 0)
			var q := (p[row + i1] - p[row + i0]).cross(p[up + i] - p[dn + i]) * vira
			if q.length_squared() < 1e-14:      # ponta fechada: repete o vizinho
				q = n[dn + i] if k > 0 else Vector3.UP
			n[row + i] = q.normalized()
	s["v"].append_array(p)
	s["n"].append_array(n)
	s["c"].append_array(cols)
	if uvs.size() != p.size():
		uvs = PackedVector2Array()
		uvs.resize(p.size())
	s["uv"].append_array(uvs)
	var idx := PackedInt32Array()
	var segs := np if closed else np - 1
	for k in nr - 1:
		for i in segs:
			var a := base + k * np + i
			var b := base + k * np + (i + 1) % np
			var d := a + np
			var e := b + np
			if vira > 0.0:
				idx.append_array([a, e, b, a, d, e])
			else:
				idx.append_array([a, b, e, a, e, d])
	s["i"].append_array(idx)


## Peça de torno (copo, prato, vaso, luminária). Perfil (raio, altura) do centro de baixo, por fora, até em cima
## e depois por dentro. Ponto repetido faz quina viva.
static func _torno(c: Dictionary, xf: Transform3D, prof: Array, mat: Material, col := Color.WHITE, segs := 20, mb: MeshBatch = null) -> void:
	var t: MeshBatch = mb if mb != null else c.mb
	var ini := 0
	for k in range(1, prof.size() + 1):
		if k == prof.size() or (prof[k] as Vector2).is_equal_approx(prof[k - 1]):
			if k - ini > 1:
				_torno_trecho(t, xf, prof.slice(ini, k), mat, col, segs)
			ini = k


static func _torno_trecho(mb: MeshBatch, xf: Transform3D, prof: Array, mat: Material, col: Color, segs: int) -> void:
	var s: Dictionary = mb._s(mat)
	var base: int = s["v"].size()
	var np := segs + 1
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	for k in prof.size():
		var q: Vector2 = prof[k]
		var d: Vector2 = (prof[mini(k + 1, prof.size() - 1)] as Vector2) - (prof[maxi(k - 1, 0)] as Vector2)
		var nn := Vector2(d.y, -d.x).normalized()
		for i in np:
			var a := TAU * i / segs
			v.append(xf * Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
			n.append((xf.basis * Vector3(cos(a) * nn.x, nn.y, sin(a) * nn.x)).normalized())
			cc.append(col)
			uv.append(Vector2(float(i) / segs, q.y))
	s["v"].append_array(v)
	s["n"].append_array(n)
	s["c"].append_array(cc)
	s["uv"].append_array(uv)
	var idx := PackedInt32Array()
	for k in prof.size() - 1:
		for i in segs:
			var a := base + k * np + i
			idx.append_array([a, a + 1, a + np + 1, a, a + np + 1, a + np])
	s["i"].append_array(idx)


## Contorno de retângulo arredondado no plano xz, começando em +x e indo para +z.
static func _contorno(hx: float, hz: float, r: float, mx: int, mz: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	r = minf(r, minf(hx, hz))
	var cx := hx - r
	var cz := hz - r
	for k in mz:
		o.append(Vector2(hx, lerpf(-cz, cz, float(k) / mz)))
	for k in 3:
		var a := PI * 0.5 * k / 3.0
		o.append(Vector2(cx + cos(a) * r, cz + sin(a) * r))
	for k in mx:
		o.append(Vector2(lerpf(cx, -cx, float(k) / mx), hz))
	for k in 3:
		var a := PI * 0.5 * (1.0 + k / 3.0)
		o.append(Vector2(-cx + cos(a) * r, cz + sin(a) * r))
	for k in mz:
		o.append(Vector2(-hx, lerpf(cz, -cz, float(k) / mz)))
	for k in 3:
		var a := PI * (1.0 + 0.5 * k / 3.0)
		o.append(Vector2(-cx + cos(a) * r, -cz + sin(a) * r))
	for k in mx:
		o.append(Vector2(lerpf(-cx, cx, float(k) / mx), -hz))
	for k in 3:
		var a := PI * (1.5 + 0.5 * k / 3.0)
		o.append(Vector2(cx + cos(a) * r, -cz + sin(a) * r))
	return o


## Almofadão de estofado: faixa lateral, vivo nas duas costuras, topo estufado que afunda onde se senta e pano
## que franze perto do vivo. `size.y` é a espessura; o lado de cima é +y de `xf`.
## o: vivo (raio), estufo (0..1), funda (m), rosca (raio da quina em planta), botoes (Array de Vector2), baixo (bool, desenha o fundo)
static func _coxim(c: Dictionary, xf: Transform3D, size: Vector3, cor: Color, tecido: int, o := {}) -> void:
	var mat := _pano(c)
	var mb: MeshBatch = c.mb
	var rng: RandomNumberGenerator = c.rng
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 1.0
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var hm := minf(hx, hz)
	var t := size.y
	var estufo := float(o.get("estufo", 0.22)) * t
	var funda := float(o.get("funda", 0.012))
	var vivo := float(o.get("vivo", 0.0055))
	var canto := float(o.get("rosca", 0.055))
	var ys := t * 0.5 - estufo          # altura da costura
	var mx := clampi(roundi(size.x / 0.13), 2, 8)
	var mz := clampi(roundi(size.z / 0.13), 2, 8)
	var np := (mx + mz) * 2 + 12
	# [recuo 0..1 do meio lado menor, altura, sombra, franzido]
	var rings: Array = []
	if o.get("baixo", true):
		rings.append_array([[0.96, -t * 0.5, 0.5, 0.0], [0.35, -t * 0.5, 0.5, 0.0], [0.10, -t * 0.5 + estufo * 0.45, 0.45, 0.2]])
	rings.append_array([[0.0, -ys, 0.42, 0.0], [-0.035, -ys * 0.55, 0.70, 0.0], [-0.045, 0.0, 0.80, 0.0], [-0.035, ys * 0.55, 0.84, 0.0], [0.0, ys, 0.62, 0.0]])
	for q: Array in [[0.035, 0.36, 0.86, 1.0], [0.10, 0.62, 0.98, 0.9], [0.22, 0.84, 1.0, 0.5], [0.42, 0.96, 1.0, 0.25], [0.70, 1.0, 1.0, 0.1], [0.98, 1.0, 1.0, 0.0]]:
		rings.append([q[0], ys + estufo * float(q[1]), q[2], q[3]])
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var botoes: Array = o.get("botoes", [])
	var fase := rng.randf() * 50.0
	for r: Array in rings:
		var rec: float = float(r[0]) * hm
		var pl := _contorno(hx - rec, hz - rec, maxf(canto - rec, 0.004), mx, mz)
		for i in np:
			var q := pl[i]
			var y: float = r[1]
			var sombra: float = r[2]
			if y > ys * 0.9 and float(r[0]) > 0.0:
				var u := Vector2(q.x / hx, q.y / hz)
				y -= funda * exp(-u.length_squared() * 2.4)
				var onda := nz.get_noise_2d(q.x * 4.0 + fase, q.y * 4.0)
				y += onda * 0.012 * smoothstep(0.0, 0.25, float(r[0]))
				# franzido do vivo para dentro
				y -= float(r[3]) * 0.006 * (0.5 + 0.5 * sin(i * 2.4 + fase)) * absf(nz.get_noise_1d(i * 0.9 + fase)) * 3.0
				for b: Vector2 in botoes:
					var d := q.distance_to(b)
					y -= 0.030 * exp(-d * d / 0.0035)
					sombra *= 1.0 - 0.45 * exp(-d * d / 0.0012)
			p.append(xf * Vector3(q.x, y, q.y))
			cols.append(_pc(cor, tecido, sombra))
			uvs.append(q)
	_grade(mb, p, rings.size(), np, true, mat, cols, uvs, -1.0)
	if vivo > 0.0:
		var viv := _pf(o.get("cor_vivo", cor.darkened(0.12)), tecido, 0.95)
		for y: float in ([-ys, ys] if o.get("baixo", true) else [ys]):
			var pl := _contorno(hx + 0.002, hz + 0.002, canto, mx, mz)
			var pts := PackedVector3Array()
			var rr := PackedFloat32Array()
			for i in np + 1:
				pts.append(xf * Vector3(pl[i % np].x, y, pl[i % np].y))
				rr.append(vivo)
			mb.tube(pts, rr, mat, viv, 5)
	for b: Vector2 in botoes:
		mb.sphere(xf * Transform3D(Basis.IDENTITY, Vector3(b.x, ys + estufo - 0.030, b.y)), Vector3(0.013, 0.008, 0.013), mat, _pc(cor.darkened(0.1), tecido, 0.8), 3, 8)


## Almofadão pela caixa que ele ocupa; a espessura é o lado menor (assento ou encosto).
static func _plush(c: Dictionary, x: float, y: float, z: float, size: Vector3, cor: Color, tecido: int, yaw := 0.0, pitch := 0.0, o := {}) -> void:
	var xf := _t(c, x, y, z, yaw, pitch)
	if size.y <= size.x and size.y <= size.z:
		_coxim(c, xf, size, cor, tecido, o)
	elif size.z <= size.x:            # encosto: a espessura olha para +z
		_coxim(c, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Vector3(size.x, size.z, size.y), cor, tecido, o)
	else:                             # encosto lateral: a espessura olha para +x, ou -x com `vira`
		var g := -PI * 0.5 if o.get("vira", false) else PI * 0.5
		_coxim(c, xf * Transform3D(Basis(Vector3.UP, g) * Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Vector3(size.z, size.x, size.y), cor, tecido, o)


## Corpo de estofado (base, braço): caixa de quina macia com vivo no alto e costura no meio da frente.
static func _corpo(c: Dictionary, x: float, y: float, z: float, size: Vector3, r: float, cor: Color, tecido: int, ao := 0.9) -> void:
	(c.mb as MeshBatch).rbox(_t(c, x, y, z), size, r, _pano(c), _pc(cor, tecido, ao), 3)


static func _fio(c: Dictionary, pts: Array, r: float, cor: Color, tecido: int, ao := 0.8) -> void:
	var pv := PackedVector3Array()
	var rr := PackedFloat32Array()
	for p: Vector3 in pts:
		pv.append((c.xf as Transform3D) * p)
		rr.append(r)
	(c.mb as MeshBatch).tube(pv, rr, _pano(c), _pf(cor, tecido, ao) if r < 0.008 else _pc(cor, tecido, ao), 5)


# ------------------------------------------------------------------ marcenaria e ferragem

## Puxador de barra com dois apoios, afastado da frente.
static func _puxador(c: Dictionary, x: float, y: float, z: float, comp: float, mat: Material, vertical := false, r := 0.0055, mb: MeshBatch = null) -> void:
	var t: MeshBatch = mb if mb != null else c.mb
	var e := Vector3.UP if vertical else Vector3.RIGHT
	var o := Vector3(x, y, z)
	var xf: Transform3D = c.xf
	var f := Vector3(0, 0, 0.030)
	var rr := PackedFloat32Array([r, r])
	t.tube(PackedVector3Array([xf * (o + f - e * comp * 0.5), xf * (o + f + e * comp * 0.5)]), rr, mat, Color.WHITE, 8)
	for s: float in [-1, 1]:
		t.sphere(xf * Transform3D(Basis.IDENTITY, o + f + e * comp * 0.5 * s), Vector3.ONE * r, mat, Color.WHITE, 3, 8)
		var q := o + e * (comp * 0.5 - 0.025) * s
		t.tube(PackedVector3Array([xf * q, xf * (q + f)]), PackedFloat32Array([r * 0.9, r * 0.8]), mat, Color.WHITE, 6)


## Frente de porta ou gaveta: chapa com quina boleada, folga escura em volta e moldura rebaixada se `almofada`.
static func _frente(c: Dictionary, x: float, y: float, z: float, w: float, h: float, mat: Material, almofada := false, col := Color.WHITE, mb: MeshBatch = null) -> void:
	var t: MeshBatch = mb if mb != null else c.mb
	const E := 0.019
	if not almofada:
		t.rbox(_t(c, x, y, z), Vector3(w - 0.005, h - 0.005, E), 0.0035, mat, col, 2)
		return
	var b := 0.062
	for s: float in [-1, 1]:
		t.rbox(_t(c, x + s * (w * 0.5 - 0.0025 - b * 0.5), y, z), Vector3(b, h - 0.005, E), 0.003, mat, col, 1)
		t.rbox(_t(c, x, y + s * (h * 0.5 - 0.0025 - b * 0.5), z), Vector3(w - 0.005 - b * 2.0, b, E), 0.003, mat, col, 1)
	t.box(_t(c, x, y, z - 0.004), Vector3(w - b * 2.0, h - b * 2.0, E * 0.5), mat, col * Color(0.94, 0.94, 0.94))


# ------------------------------------------------------------------ louça e vidro

## Mesmo desenho na malha das miudezas do cômodo, que some de longe.
static func _mi(c: Dictionary) -> Dictionary:
	if not c.has("fino") or c.mb == c.fino or c.mb == c.get("wall"):
		return c
	var d := c.duplicate()
	d.mb = c.fino
	return d


static func _prato(c: Dictionary, xf: Transform3D, r := 0.13, cor := Color("#f6f3ec"), fundo := 0.017) -> void:
	c = _mi(c)
	_torno(c, xf, [Vector2(0.001, 0.002), Vector2(r * 0.55, 0.002), Vector2(r * 0.66, 0.006), Vector2(r * 0.97, fundo), Vector2(r, fundo + 0.0025), Vector2(r * 0.97, fundo + 0.004), Vector2(r * 0.68, 0.010), Vector2(r * 0.6, 0.007), Vector2(0.001, 0.007)],
		_s(LOUCA), cor.srgb_to_linear(), 24)


static func _tigela(c: Dictionary, xf: Transform3D, r := 0.08, h := 0.065, cor := Color("#f6f3ec")) -> void:
	c = _mi(c)
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(r * 0.42, 0.0), Vector2(r * 0.45, 0.006), Vector2(r * 0.80, h * 0.42), Vector2(r * 0.98, h), Vector2(r * 0.96, h + 0.003), Vector2(r * 0.92, h), Vector2(r * 0.74, h * 0.45), Vector2(r * 0.4, h * 0.14), Vector2(0.001, h * 0.11)],
		_s(LOUCA), cor.srgb_to_linear(), 24)


static func _caneca(c: Dictionary, xf: Transform3D, cor: Color, bebida := "#3a1d10") -> void:
	c = _mi(c)
	const R := 0.040
	const H := 0.092
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(R * 0.86, 0.0), Vector2(R, 0.006), Vector2(R, H - 0.002), Vector2(R - 0.0015, H), Vector2(R - 0.004, H - 0.002), Vector2(R - 0.004, 0.012), Vector2(0.001, 0.012)], _s(LOUCA), cor.srgb_to_linear(), 18)
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in 7:
		var a := lerpf(-1.25, 1.25, k / 6.0)
		pts.append(xf * Vector3(R - 0.006 + cos(a) * 0.027, H * 0.5 + sin(a) * 0.029, 0))
		rr.append(0.0052)
	(c.mb as MeshBatch).tube(pts, rr, _s(LOUCA), cor.srgb_to_linear(), 6)
	if bebida != "":
		_torno(c, xf, [Vector2(R - 0.004, H * 0.78), Vector2(0.001, H * 0.78)], _s(LOUCA), Color(bebida).srgb_to_linear(), 14)


## Copo de vidro com parede e fundo grosso; `bebida` é a cor do que sobrou dentro ("" = vazio).
static func _copo(c: Dictionary, xf: Transform3D, h := 0.12, r := 0.033, bebida := "", nivel := 0.5, tinta := Color(0.90, 0.97, 0.98, 0.14)) -> void:
	c = _mi(c)
	var v := _vidro(c)
	if bebida != "":
		_torno(c, xf, [Vector2(0.001, 0.010), Vector2(r * 0.80, 0.010), Vector2(lerpf(r * 0.80, r * 0.92, nivel), h * nivel), Vector2(0.001, h * nivel)], _s({"p": "liso", "a": "#ffffff", "r": 0.05, "bump": 0, "v": 0}), Color(bebida).srgb_to_linear(), 14)
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(r * 0.84, 0.0), Vector2(r * 0.86, 0.004), Vector2(r, h), Vector2(r - 0.0012, h + 0.001), Vector2(r - 0.0024, h), Vector2(r * 0.80, 0.009), Vector2(0.001, 0.009)], v, tinta, 18)


static func _taca(c: Dictionary, xf: Transform3D, bebida := "", tinta := Color(0.92, 0.97, 0.98, 0.14)) -> void:
	c = _mi(c)
	if bebida != "":
		_torno(c, xf, [Vector2(0.001, 0.090), Vector2(0.024, 0.098), Vector2(0.036, 0.120), Vector2(0.001, 0.120)], _s({"p": "liso", "a": "#ffffff", "r": 0.05, "bump": 0, "v": 0}), Color(bebida).srgb_to_linear(), 14)
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(0.034, 0.001), Vector2(0.033, 0.003), Vector2(0.006, 0.007), Vector2(0.0035, 0.02), Vector2(0.0035, 0.075), Vector2(0.008, 0.084), Vector2(0.028, 0.100), Vector2(0.039, 0.128), Vector2(0.034, 0.185), Vector2(0.0335, 0.186), Vector2(0.033, 0.185), Vector2(0.038, 0.128), Vector2(0.026, 0.102), Vector2(0.001, 0.088)], _vidro(c), tinta, 18)


## Garrafa: 0 vinho, 1 destilado de ombro reto, 2 long neck, 3 pet, 4 azeite quadrado.
static func _garrafa(c: Dictionary, xf: Transform3D, cor: Color, h := 0.3, tipo := 0, rotulo := -1) -> void:
	c = _mi(c)
	var R := 0.037
	var pr: Array
	match tipo:
		0: pr = [Vector2(0.001, 0.004), Vector2(R * 0.8, 0.0), Vector2(R, 0.005), Vector2(R, h * 0.60), Vector2(R * 0.92, h * 0.66), Vector2(R * 0.50, h * 0.735), Vector2(R * 0.38, h * 0.78), Vector2(R * 0.36, h * 0.93)]
		1: pr = [Vector2(0.001, 0.004), Vector2(R * 0.9, 0.0), Vector2(R * 1.08, 0.006), Vector2(R * 1.08, h * 0.60), Vector2(R * 0.95, h * 0.665), Vector2(R * 0.45, h * 0.70), Vector2(R * 0.40, h * 0.74), Vector2(R * 0.40, h * 0.90)]
		2: pr = [Vector2(0.001, 0.003), Vector2(R * 0.72, 0.0), Vector2(R * 0.82, 0.005), Vector2(R * 0.82, h * 0.52), Vector2(R * 0.66, h * 0.64), Vector2(R * 0.40, h * 0.78), Vector2(R * 0.34, h * 0.95)]
		_: pr = [Vector2(0.001, 0.006), Vector2(R * 0.7, 0.0), Vector2(R * 0.98, 0.012), Vector2(R, h * 0.18), Vector2(R * 0.93, h * 0.34), Vector2(R, h * 0.48), Vector2(R * 0.96, h * 0.66), Vector2(R * 0.55, h * 0.84), Vector2(R * 0.36, h * 0.88), Vector2(R * 0.36, h * 0.93)]
	_torno(c, xf, pr, _vidro(c), Color(cor, 0.30 if tipo == 3 else 0.80), 18)
	var bico: Vector2 = pr[pr.size() - 1]
	var tampa: Color = cor.darkened(0.55) if tipo == 0 else [Color("#2b2320"), Color("#c9a24a"), Color("#e8e4da"), Color("#c23a2a")][tipo % 4]
	_torno(c, xf, [Vector2(bico.x * 1.18, bico.y - h * (0.13 if tipo == 0 else 0.015)), Vector2(bico.x * 1.18, h - 0.002), Vector2(bico.x * 1.05, h), Vector2(0.001, h)], _s({"p": "liso", "a": "#ffffff", "r": 0.35, "bump": 0, "v": 0}), tampa.srgb_to_linear(), 14)
	if rotulo >= 0:
		var r2 := {0: R, 1: R * 1.08, 2: R * 0.82}.get(tipo, R) as float
		var d := c.duplicate()
		d.xf = xf
		_label_round(d, 0, h * 0.13, 0, r2 + 0.0006, h * 0.36, rotulo)


## Fruta: 0 maçã, 1 laranja, 2 limão, 3 banana, 4 tomate.
static func _fruta(c: Dictionary, xf: Transform3D, tipo: int) -> void:
	c = _mi(c)
	var m := _s({"p": "couro", "a": "#ffffff", "r": 0.34, "v": 0.3, "bump": 0.5})
	var rng: RandomNumberGenerator = c.rng
	if tipo == 3:
		for k in 4:
			var pts := PackedVector3Array()
			var rr := PackedFloat32Array()
			for i in 8:
				var a := lerpf(-0.75, 0.80, i / 7.0)
				pts.append(xf * (Basis(Vector3.UP, k * 0.26 - 0.4) * Vector3(sin(a) * 0.105, 0.118 - cos(a) * 0.10, (k - 1.5) * 0.026)))
				rr.append([0.004, 0.012, 0.017, 0.0185, 0.0185, 0.016, 0.010, 0.0045][i])
			(c.mb as MeshBatch).tube(pts, rr, m, _lin(["#f0c22e", "#e8b426", "#f4cc3c", "#d9a522"][k]), 7)
		return
	var cor: String = [["#b5281f", "#c8402a", "#a9b53a"], ["#ee8a1c", "#f09a2a", "#e67d14"], ["#8fb52e", "#a6c23a", "#7da226"], [], ["#cf2f1c", "#d8402a", "#c02a18"]][tipo][rng.randi() % 3]
	var r: float = [0.038, 0.040, 0.029, 0.0, 0.036][tipo]
	var pr: Array = []
	for k in 9:
		var a := lerpf(-PI * 0.5, PI * 0.5, k / 8.0)
		var q := Vector2(maxf(cos(a) * r, 0.001), sin(a) * r * (0.92 if tipo != 2 else 0.95) + r)
		if tipo in [0, 4]:      # covinha em cima e embaixo
			q.y -= 0.010 * exp(-pow(q.x / (r * 0.35), 2.0)) * signf(sin(a))
			q.x *= 1.0 + 0.07 * sin(a)
		elif tipo == 2:
			q.y += 0.008 * exp(-pow(q.x / (r * 0.25), 2.0)) * signf(sin(a))
		pr.append(q)
	_torno(c, xf, pr, m, _lin(cor), 14)
	if tipo != 2:
		(c.mb as MeshBatch).tube(PackedVector3Array([xf * Vector3(0, r * 1.74, 0), xf * Vector3(0.004, r * 2.12, 0.002)]), PackedFloat32Array([0.002, 0.0014]), m, _lin("#4a3a1e"), 4)


static func _lin(h: Variant) -> Color:
	return Color(str(h)).srgb_to_linear()


## Talheres ao lado do prato: garfo e faca de inox.
static func _talheres(c: Dictionary, xf: Transform3D, abre := 0.165) -> void:
	c = _mi(c)
	var mb: MeshBatch = c.mb
	var m := _s("inox")
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(abre, 0.002, 0.03)), Vector3(0.013, 0.003, 0.10), 0.0014, m, Color.WHITE, 1)
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(abre, 0.002, -0.06)), Vector3(0.018, 0.0018, 0.10), 0.0008, m, Color.WHITE, 1)
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(-abre, 0.002, 0.03)), Vector3(0.010, 0.003, 0.11), 0.0014, m, Color.WHITE, 1)
	mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(-abre, 0.003, -0.036)), Vector3(0.022, 0.002, 0.026), m)
	for k in 4:
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(-abre - 0.0085 + k * 0.0057, 0.0032, -0.066)), Vector3(0.0028, 0.0016, 0.038), m)


## Panela de inox com tampa de vidro ou frigideira.
static func _panela(c: Dictionary, xf: Transform3D, r := 0.11, h := 0.13, tampa := true, cor := Color.WHITE, mat: Material = null) -> void:
	c = _mi(c)
	var m: Material = mat if mat != null else _s("inox")
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(r * 0.93, 0.0), Vector2(r, 0.010), Vector2(r, h - 0.004), Vector2(r + 0.004, h), Vector2(r, h + 0.002), Vector2(r - 0.004, h - 0.002), Vector2(r - 0.004, 0.012), Vector2(0.001, 0.012)], m, cor, 28)
	var preto := _s("metal_preto")
	for s: float in [-1, 1]:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 7:
			var a := PI * k / 6.0
			pts.append(xf * Vector3(s * (r + sin(a) * 0.035), h * 0.80, cos(a) * 0.036))
			rr.append(0.0052)
		(c.mb as MeshBatch).tube(pts, rr, preto, Color.WHITE, 6)
	if tampa:
		_torno(c, xf, [Vector2(r + 0.003, h + 0.002), Vector2(r + 0.004, h + 0.007), Vector2(r * 0.7, h + 0.020), Vector2(0.001, h + 0.030)], m, cor, 28)
		_torno(c, xf, [Vector2(0.007, h + 0.028), Vector2(0.007, h + 0.040), Vector2(0.018, h + 0.046), Vector2(0.018, h + 0.054), Vector2(0.001, h + 0.056)], preto, Color.WHITE, 14)


# ------------------------------------------------------------------ rótulos (folha de 8 x 5 de tools/reality/rotulos.py; `cell` = linha * 8 + coluna)

static func _label_mat(c: Dictionary) -> Material:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_rotulo.gdshader")
	m.set_shader_parameter("folha", load("res://assets/reality/objetos/rotulos.webp"))
	return c.casa.shared("rotulo", m)


static func _label_uv(cell: int, u: float, v: float) -> Vector2:
	return Vector2((float(cell % 8) + lerpf(0.015, 0.985, u)) / 8.0, (float(cell / 8) + lerpf(0.015, 0.985, v)) / 5.0)


static func _label_round(c: Dictionary, x: float, y: float, z: float, r: float, h: float, cell: int) -> void:
	## Papel em volta da frente do pote (220 graus). A frente é +z.
	var xf: Transform3D = c.xf
	var m := _label_mat(c)
	const N := 9
	for k in N:
		var a := deg_to_rad(lerpf(-110.0, 110.0, float(k) / N))
		var b := deg_to_rad(lerpf(-110.0, 110.0, float(k + 1) / N))
		var pa := Vector3(x + sin(a) * r, y, z + cos(a) * r)
		var pb := Vector3(x + sin(b) * r, y, z + cos(b) * r)
		var up := Vector3(0, h, 0)
		var u0 := float(k) / N
		var u1 := float(k + 1) / N
		(c.mb as MeshBatch).quad(xf * pa, xf * pb, xf * (pb + up), xf * (pa + up), (xf.basis * Vector3(sin((a + b) * 0.5), 0, cos((a + b) * 0.5))).normalized(), m, Color.WHITE,
			PackedVector2Array([_label_uv(cell, u0, 1.0), _label_uv(cell, u1, 1.0), _label_uv(cell, u1, 0.0), _label_uv(cell, u0, 0.0)]))
