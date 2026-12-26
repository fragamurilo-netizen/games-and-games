class_name PropsEscalada
extends RefCounted
## Peças das provas de escalada: estrutura metálica atrás da parede, cobertura com refletores, autoasseguradores,
## placas de chegada e de largada, coluna de luzes, colchões com emendas, costuras (fitas expressas), escovas em
## haste, baldes de magnésio, zona de isolamento, mesa dos montadores de via e mobília de rua.
## Tudo em Build, como em Props. Giros em graus; a frente das peças olha para +Z (o lado do público).

const STEEL := Color("#7d8596")
const DARK := Color("#1b1f2a")
const MATC := Color("#2457b8")


## Estrutura atrás da parede: colunas de treliça, travessas, escoras até o chão, passarela de serviço no topo e
## escada marinheiro. x0..x1 = largura da parede; depth = quanto a estrutura recua.
static func frame(parent: Node3D, w: ClimbWall, x0: float, x1: float, depth := 4.2, thick := 1.4) -> void:
	var b := Build.new()
	var H: float = w.pts[-1].x
	var fwd := maxf(0.0, w.pts[-1].y)
	var zb := w.base.z - depth
	var n := maxi(2, int((x1 - x0) / 2.8) + 1)
	var xs: Array = []
	for i in n:
		xs.append(w.base.x + lerpf(x0 + 0.25, x1 - 0.25, i / float(n - 1)))
	b.color(STEEL, 0.45).mat("galvanizado")
	for x: float in xs:
		for z: float in [zb, w.base.z - thick - 0.15]:
			b.box(Vector3(x, (H + 0.5) * 0.5, z), Vector3(0.20, H + 0.5, 0.20))
			b.box(Vector3(x, 0.04, z), Vector3(0.5, 0.08, 0.5))
		var y := 0.0
		var k := 0
		while y < H - 0.5:
			var y2 := minf(y + 2.4, H + 0.3)
			var za := zb if k % 2 == 0 else w.base.z - thick - 0.15
			var zc := w.base.z - thick - 0.15 if k % 2 == 0 else zb
			b.cyl(Vector3(x, y, za), Vector3(x, y2, zc), 0.045, 5)
			b.cyl(Vector3(x, y2, zb), Vector3(x, y2, w.base.z - thick - 0.15), 0.05, 5)
			y = y2
			k += 1
		# escora inclinada até o chão, para trás
		b.cyl(Vector3(x, H * 0.62, zb), Vector3(x, 0.05, zb - H * 0.28), 0.07, 6)
		b.box(Vector3(x, 0.05, zb - H * 0.28), Vector3(0.6, 0.1, 0.6))
	# travessas e contraventos entre as colunas
	for i in n - 1:
		var xa: float = xs[i]
		var xb: float = xs[i + 1]
		var y := 2.4
		var k := 0
		while y < H + 0.4:
			b.cyl(Vector3(xa, y, zb), Vector3(xb, y, zb), 0.05, 5)
			if k % 2 == 0:
				b.cyl(Vector3(xa, y - 2.4, zb), Vector3(xb, y, zb), 0.03, 4)
				b.cyl(Vector3(xb, y - 2.4, zb), Vector3(xa, y, zb), 0.03, 4)
			y += 2.4
			k += 1
	# passarela de serviço no topo, com guarda-corpo
	var xa0: float = w.base.x + x0
	var xb0: float = w.base.x + x1
	b.color(Color("#3a4050"), 0.7)
	b.box(Vector3((xa0 + xb0) * 0.5, H + 0.55, (zb + w.base.z + fwd) * 0.5), Vector3(xb0 - xa0, 0.07, w.base.z + fwd - zb))
	b.color(STEEL, 0.4).mat("galvanizado")
	for z: float in [zb + 0.05, w.base.z + fwd - 0.05]:
		b.cyl(Vector3(xa0, H + 1.6, z), Vector3(xb0, H + 1.6, z), 0.03, 5)
		b.cyl(Vector3(xa0, H + 1.1, z), Vector3(xb0, H + 1.1, z), 0.022, 5)
		var m := maxi(3, int((xb0 - xa0) / 1.5))
		for i in m + 1:
			var x := lerpf(xa0, xb0, i / float(m))
			b.cyl(Vector3(x, H + 0.55, z), Vector3(x, H + 1.6, z), 0.025, 5)
	# escada marinheiro com gaiola, num dos lados
	var lx := xb0 + 0.45
	var lz := zb + 0.6
	for sx: float in [-0.22, 0.22]:
		b.cyl(Vector3(lx + sx, 0, lz), Vector3(lx + sx, H + 1.6, lz), 0.025, 5)
	var yy := 0.3
	while yy < H + 0.5:
		b.cyl(Vector3(lx - 0.22, yy, lz), Vector3(lx + 0.22, yy, lz), 0.016, 4)
		yy += 0.3
	yy = 2.4
	while yy < H + 0.3:
		b.ring(Vector3(lx, yy, lz - 0.36), 0.38, 0.014, Vector3.UP, 12, 4)
		yy += 1.2
	parent.add_child(b.node())


## Cobertura sobre a parede: duas treliças em balanço e uma barra de refletores virados para a parede.
## c = meio do topo da parede; out = quanto avança para o público. Devolve os pontos dos refletores.
static func canopy(parent: Node3D, c: Vector3, half: float, out := 5.0, lit := true) -> void:
	var b := Build.new()
	b.color(STEEL, 0.4).mat("galvanizado")
	for x: float in [-half, -half * 0.33, half * 0.33, half]:
		Stage.truss(b, c + Vector3(x, 1.9, -1.2), c + Vector3(x, 2.5, out), 0.7, 0.045)
	Stage.truss(b, c + Vector3(-half, 2.5, out), c + Vector3(half, 2.5, out), 0.7, 0.045)
	Stage.truss(b, c + Vector3(-half, 2.2, out * 0.5), c + Vector3(half, 2.2, out * 0.5), 0.6, 0.04)
	# lona esticada por cima
	b.color(Color("#e9ecf2"), 0.85).mat("lona")
	var a0 := c + Vector3(-half - 0.2, 2.02, -1.3)
	var a1 := c + Vector3(half + 0.2, 2.02, -1.3)
	var b0 := c + Vector3(-half - 0.2, 2.62, out + 0.2)
	var b1 := c + Vector3(half + 0.2, 2.62, out + 0.2)
	b.quad(a0, a1, b1, b0)
	b.quad(a0, b0, b1, a1)
	# refletores
	var n := maxi(4, int(half * 1.6))
	for i in n:
		var p := c + Vector3(lerpf(-half + 0.4, half - 0.4, i / float(n - 1)), 1.7, out - 0.1)
		b.color(DARK, 0.5).mat("metal_pintado")
		b.box(p, Vector3(0.34, 0.26, 0.22), Basis(Vector3.RIGHT, -0.7))
		b.cyl(p + Vector3(0, 0.12, 0), p + Vector3(0, 0.36, 0), 0.02, 5)
		if lit:
			b.color(Color("#fff4d8"), 0.3)
			b.glow = 3.0
			b.box(p + Vector3(0, -0.06, -0.09), Vector3(0.28, 0.2, 0.03), Basis(Vector3.RIGHT, -0.7))
			b.glow = 0.0
	parent.add_child(b.node(null, false))


## Torre de luz de evento (treliça em pé com barra de refletores).
static func light_tower(b: Build, p: Vector3, h := 12.0, look := Vector3.ZERO) -> void:
	b.color(STEEL, 0.45).mat("galvanizado")
	for q: Vector3 in [Vector3(-0.25, 0, -0.25), Vector3(0.25, 0, -0.25), Vector3(0.25, 0, 0.25), Vector3(-0.25, 0, 0.25)]:
		b.cyl(p + q, p + q + Vector3.UP * h, 0.035, 5)
	var y := 0.0
	var k := 0
	while y < h - 0.4:
		for s in 4:
			var q0: Vector3 = [Vector3(-0.25, 0, -0.25), Vector3(0.25, 0, -0.25), Vector3(0.25, 0, 0.25), Vector3(-0.25, 0, 0.25)][s]
			var q1: Vector3 = [Vector3(-0.25, 0, -0.25), Vector3(0.25, 0, -0.25), Vector3(0.25, 0, 0.25), Vector3(-0.25, 0, 0.25)][(s + 1) % 4]
			b.cyl(p + q0 + Vector3.UP * y, p + q1 + Vector3.UP * (y + 0.8), 0.018, 4)
		y += 0.8
		k += 1
	b.color(DARK, 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, 0.1, 0), Vector3(1.6, 0.2, 1.6))
	var d := (look - p)
	d.y = 0.0
	var t := Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p + Vector3.UP * h)
	b.at(t)
	b.color(STEEL, 0.4).mat("galvanizado")
	b.box(Vector3(0, 0.1, 0), Vector3(2.6, 0.08, 0.08))
	b.box(Vector3(0, 0.75, 0), Vector3(2.6, 0.08, 0.08))
	for i in 8:
		var q := Vector3(-1.05 + 0.7 * (i % 4), 0.25 + 0.65 * (i / 4), 0.1)
		b.color(DARK, 0.5).mat("metal_pintado")
		b.box(q, Vector3(0.5, 0.42, 0.22), Basis(Vector3.RIGHT, 0.35))
		b.color(Color("#fff6de"), 0.3)
		b.glow = 3.2
		b.box(q + Vector3(0, -0.04, 0.115), Vector3(0.42, 0.34, 0.02), Basis(Vector3.RIGHT, 0.35))
		b.glow = 0.0
	b.at(Transform3D.IDENTITY)


## Autoassegurador no topo da raia: caixa, alça, fita retrátil e mosquetão. p = ponto de fixação.
static func autobelay(b: Build, p: Vector3) -> void:
	b.color(STEEL, 0.4).mat("galvanizado")
	b.box(p + Vector3(0, 0.34, -0.1), Vector3(0.5, 0.08, 0.5))
	b.cyl(p + Vector3(0, 0.30, 0), p + Vector3(0, 0.16, 0), 0.02, 6)
	b.color(Color("#f08a1c"), 0.5)
	b.box(p + Vector3(0, 0, 0), Vector3(0.30, 0.34, 0.2))
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(p + Vector3(0, 0.0, 0.102), Vector3(0.2, 0.2, 0.01))
	b.cyl(p + Vector3(0, -0.17, 0), p + Vector3(0, -0.24, 0), 0.035, 8)
	b.color(Color("#f4f4f0"), 0.5)
	b.box(p + Vector3(0, 0.05, 0.108), Vector3(0.14, 0.04, 0.005))


## Placa de chegada da velocidade: moldura, almofada de toque iluminada e caixa do cronômetro em cima.
## t = ponto da parede (z sai dela). Devolve onde escrever o tempo (Transform3D da face do cronômetro).
static func finish_pad(b: Build, t: Transform3D) -> Transform3D:
	b.at(t)
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0, 0.03), Vector3(0.46, 0.36, 0.06))
	b.color(Color("#ffd23a"), 0.4)
	b.glow = 0.6
	b.box(Vector3(0, 0, 0.07), Vector3(0.36, 0.26, 0.03))
	b.glow = 0.0
	b.color(Color("#d6242c"), 0.4)
	b.cyl(Vector3(0, 0, 0.085), Vector3(0, 0, 0.1), 0.09, 16)
	# cronômetro da raia
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0.62, 0.06), Vector3(1.5, 0.52, 0.12))
	b.color(Color(0.03, 0.04, 0.08), 0.25)
	b.glow = 0.3
	b.box(Vector3(0, 0.62, 0.122), Vector3(1.4, 0.42, 0.006))
	b.glow = 0.0
	b.at(Transform3D.IDENTITY)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0.13))


## Placa de largada no chão, com o sensor de pé e o cabo até a mesa.
static func start_pad(b: Build, p: Vector3, to := Vector3.ZERO) -> void:
	b.color(DARK, 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, 0.025, 0), Vector3(0.9, 0.05, 0.6))
	b.color(Color("#ffd23a"), 0.5)
	b.box(p + Vector3(0, 0.055, 0.05), Vector3(0.42, 0.012, 0.3))
	b.color(Color("#d6242c"), 0.5)
	b.box(p + Vector3(0, 0.053, -0.24), Vector3(0.8, 0.008, 0.06))
	if to != Vector3.ZERO:
		b.color(Color("#14161c"), 0.8)
		b.tube([p + Vector3(0.45, 0.012, 0.2), p + Vector3(0.9, 0.012, 0.6), Vector3(to.x, 0.012, p.z + 1.0), Vector3(to.x, 0.012, to.z)], 0.012, 5)


## Coluna de luzes da largada (duas vermelhas e uma verde) com alto-falante. Devolve as três lâmpadas (de cima para baixo).
static func start_lights(parent: Node3D, p: Vector3) -> Array:
	var b := Build.new()
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(p + Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5))
	b.cyl(p, p + Vector3(0, 1.5, 0), 0.03, 8)
	b.box(p + Vector3(0, 1.85, 0), Vector3(0.24, 0.72, 0.16))
	b.color(Color("#3a4050"), 0.6)
	b.box(p + Vector3(0, 1.32, 0.02), Vector3(0.3, 0.2, 0.2))
	b.cyl(p + Vector3(0, 1.32, 0.12), p + Vector3(0, 1.32, 0.13), 0.07, 10)
	parent.add_child(b.node())
	var out: Array = []
	for i in 3:
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.075
		sp.height = 0.15
		sp.radial_segments = 14
		sp.rings = 7
		m.mesh = sp
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color("#30141a") if i < 2 else Color("#10301c")
		mt.emission_enabled = true
		mt.emission = Color("#ff3528") if i < 2 else Color("#30ff7a")
		mt.emission_energy_multiplier = 0.0
		m.material_override = mt
		m.position = p + Vector3(0, 2.06 - 0.21 * i, 0.07)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(m)
		out.append(m)
	return out


static func lamp(m: MeshInstance3D, on: bool) -> void:
	(m.material_override as StandardMaterial3D).emission_energy_multiplier = 3.5 if on else 0.0


## Colchão de segurança grosso em módulos de vinil, com cantos redondos, emendas cobertas por faixa costurada,
## rodapé e alças. c = centro no chão.
static func mat(b: Build, c: Vector3, sx: float, sz: float, h := 0.4, col := MATC) -> void:
	var nx := maxi(1, int(roundf(sx / 2.0)))
	var nz := maxi(1, int(roundf(sz / 2.0)))
	var w := sx / nx
	var d := sz / nz
	for i in nx:
		for j in nz:
			b.color(col.darkened(0.06 * ((i + j) % 2)), 0.75).mat("vinil")
			b.rbox(c + Vector3(-sx * 0.5 + w * (i + 0.5), h * 0.5, -sz * 0.5 + d * (j + 0.5)), Vector3(w - 0.012, h, d - 0.012), 0.045)
	# faixas de vinil que cobrem as emendas, com costura dos dois lados
	var lc := col.lightened(0.18)
	for i in range(1, nx):
		var x := c.x - sx * 0.5 + w * i
		b.color(lc, 0.7).mat("vinil")
		b.box(Vector3(x, c.y + h + 0.004, c.z), Vector3(0.2, 0.008, sz - 0.1))
		b.color(Color("#eef1f6"), 0.9)
		for e: float in [-0.085, 0.085]:
			b.seam([Vector3(x + e, c.y + h + 0.009, c.z - sz * 0.5 + 0.06), Vector3(x + e, c.y + h + 0.009, c.z + sz * 0.5 - 0.06)], Vector3.UP, 0.04, 0.005)
	for j in range(1, nz):
		var z := c.z - sz * 0.5 + d * j
		b.color(lc, 0.7).mat("vinil")
		b.box(Vector3(c.x, c.y + h + 0.005, z), Vector3(sx - 0.1, 0.008, 0.2))
		b.color(Color("#eef1f6"), 0.9)
		for e: float in [-0.085, 0.085]:
			b.seam([Vector3(c.x - sx * 0.5 + 0.06, c.y + h + 0.01, z + e), Vector3(c.x + sx * 0.5 - 0.06, c.y + h + 0.01, z + e)], Vector3.UP, 0.04, 0.005)
	# rodapé escuro, debrum na borda de cima e alças de fita
	b.color(col.darkened(0.45), 0.8).mat("vinil")
	b.box(c + Vector3(0, 0.06, sz * 0.5 + 0.004), Vector3(sx - 0.08, 0.12, 0.012))
	for sgn: float in [-1.0, 1.0]:
		b.box(c + Vector3(sgn * (sx * 0.5 + 0.004), 0.06, 0), Vector3(0.012, 0.12, sz - 0.08))
	b.color(col.darkened(0.3), 0.7).mat("vinil")
	b.piping([c + Vector3(-sx * 0.5 + 0.03, h - 0.02, sz * 0.5), c + Vector3(sx * 0.5 - 0.03, h - 0.02, sz * 0.5)], 0.012)
	b.color(Color("#101218"), 0.8).mat("tecido")
	for i in nx:
		var hx := c.x - sx * 0.5 + w * (i + 0.5)
		b.tube([Vector3(hx - 0.16, c.y + h * 0.6, c.z + sz * 0.5 + 0.004), Vector3(hx - 0.1, c.y + h * 0.5, c.z + sz * 0.5 + 0.03), Vector3(hx + 0.1, c.y + h * 0.5, c.z + sz * 0.5 + 0.03), Vector3(hx + 0.16, c.y + h * 0.6, c.z + sz * 0.5 + 0.004)], 0.012, 5)


## Pilar de fechamento ao lado da parede: caixão de chapa pintada com sapata chumbada, cantoneiras nas quinas,
## cintas com rebites, faixa de cor e uma régua de LED na frente. p = meio do pé.
static func pillar(b: Build, p: Vector3, w: float, h: float, d: float, accent := Color("#ff5a4e")) -> void:
	b.color(Color("#2a2f3a"), 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	b.color(Color("#3a4050"), 0.7).mat("ferro")
	b.box(p + Vector3(0, 0.03, 0), Vector3(w + 0.24, 0.06, d + 0.24))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.bolt(p + Vector3(sx * (w * 0.5 + 0.07), 0.06, sz * (d * 0.5 + 0.07)), Vector3.UP, 0.02)
	b.color(STEEL, 0.4).mat("galvanizado")
	for sx: float in [-1.0, 1.0]:
		b.beam(p + Vector3(sx * w * 0.5, 0.06, d * 0.5), p + Vector3(sx * w * 0.5, h, d * 0.5), 0.05, 0.05, Vector3.BACK)
	var y := 1.2
	while y < h - 0.3:
		b.color(STEEL, 0.4).mat("galvanizado")
		b.box(p + Vector3(0, y, 0), Vector3(w + 0.016, 0.07, d + 0.016))
		for sz: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
			for sx: float in [-1.0, 1.0]:
				b.rivet(p + Vector3(sx * (w * 0.5 + 0.008), y, sz * d * 0.5), Vector3(sx, 0, 0), 0.01)
		y += 2.4
	b.color(accent, 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, h - 0.25, d * 0.5 + 0.006), Vector3(w * 0.86, 0.34, 0.012))
	if w > 0.4:
		b.color(Color("#fff4d8"), 0.3).mat("led")
		b.glow = 1.6
		b.box(p + Vector3(0, h * 0.5, d * 0.5 + 0.01), Vector3(0.05, h - 1.6, 0.012))
		b.glow = 0.0


## Costura (fita expressa): chapeleta na parede, fita e mosquetão. t = ponto da parede. Devolve o ponto do mosquetão.
static func quickdraw(b: Build, t: Transform3D, col := Color("#f08a1c")) -> Vector3:
	var o := t.origin
	var z := t.basis.z
	b.color(Color("#c8ccd4"), 0.3)
	b.box(o + z * 0.012, Vector3(0.05, 0.06, 0.02))
	b.ring(o + z * 0.03 + Vector3(0, -0.04, 0), 0.028, 0.006, Vector3.RIGHT, 10, 5)
	b.color(col, 0.8)
	b.box(o + z * 0.035 + Vector3(0, -0.14, 0), Vector3(0.022, 0.16, 0.008))
	b.color(Color("#dfe3ea"), 0.25)
	var p := o + z * 0.04 + Vector3(0, -0.255, 0)
	b.ring(p, 0.034, 0.006, Vector3.RIGHT, 10, 5)
	return p


## Escova em haste (para limpar agarras altas), encostada. O pé fica em t; inclina para -Z.
static func brush(b: Build, t: Transform3D, L := 2.6) -> void:
	b.at(t)
	var top := Vector3(0, L * 0.97, -L * 0.24)
	b.color(Color("#d8b46a"), 0.6)
	b.cyl(Vector3.ZERO, top, 0.014, 6)
	b.color(Color("#2a2e38"), 0.7)
	b.box(top + Vector3(0, 0.06, 0.01), Vector3(0.05, 0.14, 0.03))
	b.color(Color("#efe9d8"), 0.95)
	b.box(top + Vector3(0, 0.07, 0.035), Vector3(0.045, 0.11, 0.025))
	b.at(Transform3D.IDENTITY)


## Balde de magnésio com pó dentro e manchas no chão.
static func chalk_bucket(b: Build, t: Transform3D, col := Color("#30364f")) -> void:
	b.at(t)
	b.color(col, 0.7)
	b.lathe(Vector3.ZERO, [[0.0, 0.0], [0.13, 0.0], [0.17, 0.3], [0.18, 0.3], [0.185, 0.32]], 14)
	b.color(Color("#f3f1ea"), 1.0)
	b.cyl(Vector3(0, 0.24, 0), Vector3(0, 0.25, 0), 0.158, 14)
	b.cyl(Vector3(0.22, 0.001, 0.1), Vector3(0.22, 0.004, 0.1), 0.12, 10)
	b.cyl(Vector3(-0.12, 0.001, 0.24), Vector3(-0.12, 0.004, 0.24), 0.08, 9)
	b.color(Color("#c8ccd4"), 0.3)
	b.ring(Vector3(0, 0.32, 0), 0.2, 0.006, Vector3.RIGHT, 12, 4)
	b.at(Transform3D.IDENTITY)


## Marca de saída (fitas de marcação ao lado das agarras de partida) ou de zona. t = ponto da parede.
static func tape(b: Build, t: Transform3D, col := Color("#101218"), n := 2) -> void:
	b.at(t)
	b.color(col, 0.6)
	for i in n:
		b.box(Vector3(0.16 + 0.05 * i, 0.0, 0.004), Vector3(0.022, 0.13, 0.004), Basis(Vector3.BACK, -0.5))
	b.at(Transform3D.IDENTITY)


## Zona de isolamento: tenda fechada no fundo, com cerca, cadeiras e um painel de aquecimento. Frente para +Z.
## Devolve os lugares das cadeiras.
static func isolation(parent: Node3D, t: Transform3D, w := 7.0, d := 4.0) -> Array:
	var b := Build.new()
	b.at(t)
	b.color(Color("#d8dce6"), 0.4)
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			b.cyl(Vector3(x, 0, z), Vector3(x, 2.5, z), 0.04, 6)
	# lona: fundo, laterais até meia profundidade e duas águas
	b.color(Color("#f1f3f7"), 0.9).mat("lona")
	b.box(Vector3(0, 1.25, -d * 0.5), Vector3(w, 2.5, 0.02))
	b.color(Color("#0b1437"), 0.85)
	b.box(Vector3(0, 2.25, d * 0.5 + 0.012), Vector3(w, 0.5, 0.02))
	b.color(Color("#f1f3f7"), 0.9).mat("lona")
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * w * 0.5, 1.25, -d * 0.2), Vector3(0.02, 2.5, d * 0.6))
	b.color(Color("#e3e6ee"), 0.9).mat("lona")
	for sg: float in [-1.0, 1.0]:
		var p0 := Vector3(-w * 0.5 - 0.15, 2.5, sg * (d * 0.5 + 0.15))
		var p1 := Vector3(w * 0.5 + 0.15, 2.5, sg * (d * 0.5 + 0.15))
		var p2 := Vector3(w * 0.5 + 0.15, 3.25, 0)
		var p3 := Vector3(-w * 0.5 - 0.15, 3.25, 0)
		b.quad(p0, p1, p2, p3)
		b.quad(p0, p3, p2, p1)
	# painel de aquecimento com agarras
	b.color(Color("#c9b68c"), 0.9)
	b.box(Vector3(-w * 0.26, 1.3, -d * 0.5 + 0.12), Vector3(2.4, 2.3, 0.12), Basis(Vector3.RIGHT, -0.12))
	var rg := RandomNumberGenerator.new()
	rg.seed = 77
	for i in 16:
		b.color(Color(["#ffc83d", "#17c3b2", "#ff5a4e", "#8f6bff"][i % 4]), 0.8)
		b.ball(Vector3(-w * 0.26 + rg.randf_range(-1.0, 1.0), 0.5 + rg.randf_range(0.0, 1.7), -d * 0.5 + 0.2 + 0.02), 0.05, 7, Vector3(1.3, 0.8, 0.7))
	b.at(Transform3D.IDENTITY)
	var seats: Array = []
	for i in 4:
		seats.append(Props.chair(b, t * Props.xf(Vector3(w * 0.05 + 0.75 * i, 0, -d * 0.2), 0.0)))
	Props.bag(b, t * Props.xf(Vector3(-w * 0.4, 0, d * 0.2), 35.0))
	Props.bag(b, t * Props.xf(Vector3(w * 0.42, 0, d * 0.1), -20.0), Props.CORAL)
	b.at(Transform3D.IDENTITY)
	parent.add_child(b.node())
	var l := Stage.label(parent, "ISOLAMENTO", t * Vector3(0, 2.25, d * 0.5 + 0.03), 0.3, Color.WHITE)
	l.rotation.y = t.basis.get_euler().y
	return seats


## Poste de rua com luminária.
static func street_lamp(b: Build, p: Vector3, h := 6.5, yaw := 0.0) -> void:
	b.at(Props.xf(p, yaw))
	b.color(Color("#3a4050"), 0.5)
	b.tube([Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h, 0), Vector3(0, h + 0.25, 0.5), Vector3(0, h + 0.25, 1.3)], [0.09, 0.07, 0.055, 0.05, 0.045], 7)
	b.box(Vector3(0, 0.15, 0), Vector3(0.3, 0.3, 0.3))
	b.box(Vector3(0, h + 0.25, 1.4), Vector3(0.26, 0.09, 0.6))
	b.color(Color("#fff0c8"), 0.3)
	b.glow = 2.6
	b.box(Vector3(0, h + 0.2, 1.4), Vector3(0.2, 0.02, 0.5))
	b.glow = 0.0
	b.at(Transform3D.IDENTITY)


## Bandeira-pluma de evento (haste curva com pano alto).
static func feather(b: Build, p: Vector3, col: Color, h := 4.2) -> void:
	b.color(Color("#2a2e38"), 0.6)
	b.cyl(p, p + Vector3(0, 0.04, 0), 0.22, 10)
	b.color(Color("#d8dce6"), 0.4)
	b.tube([p, p + Vector3(0, h * 0.7, 0), p + Vector3(0.12, h * 0.95, 0), p + Vector3(0.42, h, 0)], [0.02, 0.016, 0.012, 0.01], 5)
	b.color(col, 0.85)
	var pts := PackedVector2Array([Vector2(0.03, 0.7), Vector2(0.62, 0.9), Vector2(0.66, h * 0.8), Vector2(0.42, h - 0.03), Vector2(0.12, h * 0.94), Vector2(0.03, h * 0.7)])
	b.at(Transform3D(Basis.IDENTITY, p))
	b.prism(pts, -0.004, 0.004)
	b.color(Color.WHITE, 0.85)
	b.prism(PackedVector2Array([Vector2(0.03, h * 0.42), Vector2(0.64, h * 0.47), Vector2(0.65, h * 0.55), Vector2(0.03, h * 0.5)]), -0.006, 0.006)
	b.at(Transform3D.IDENTITY)


## Caminhão de transmissão (unidade móvel) com antena.
static func tv_truck(b: Build, t: Transform3D) -> void:
	b.at(t)
	b.color(Color("#eef0f4"), 0.5)
	b.box(Vector3(0, 1.9, 0), Vector3(2.5, 2.7, 7.0))
	b.color(Color("#0b1437"), 0.5)
	b.box(Vector3(0, 1.0, 0), Vector3(2.52, 0.5, 7.02))
	b.color(Color("#ff5a4e"), 0.5)
	b.box(Vector3(0, 1.32, 0), Vector3(2.53, 0.12, 7.03))
	b.color(Color("#d8dce6"), 0.5)
	b.box(Vector3(0, 1.5, 4.5), Vector3(2.4, 1.9, 1.9))
	b.color(Color("#1a2030"), 0.2)
	b.box(Vector3(0, 1.9, 5.46), Vector3(2.1, 0.8, 0.02))
	b.color(Color("#15171c"), 0.9)
	for z: float in [-2.4, -1.3, 4.4]:
		for x: float in [-1.15, 1.15]:
			b.cyl(Vector3(x - 0.13, 0.48, z), Vector3(x + 0.13, 0.48, z), 0.48, 14)
	b.color(Color("#c8ccd4"), 0.35)
	b.cyl(Vector3(0.4, 3.25, -1.5), Vector3(0.4, 4.0, -1.5), 0.05, 6)
	b.lathe(Vector3(0.4, 4.0, -1.5), [[0.0, 0.0], [0.35, 0.12], [0.7, 0.42], [0.72, 0.44], [0.0, 0.06]], 16)
	b.at(Transform3D.IDENTITY)


## Entorno urbano comum: praça com postes, bandeiras-pluma, grades, caminhão de TV, árvores e torres de luz.
## hw = meia largura livre na frente da parede; zf = onde começa a arquibancada do fundo; towers = pés das torres de luz.
static func plaza(parent: Node3D, hw: float, zf: float, towers: Array = []) -> void:
	var b := Build.new()
	for i in 5:
		var x := lerpf(-hw - 16.0, hw + 16.0, i / 4.0)
		street_lamp(b, Vector3(x, 0, -9.0), 7.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		for i in 4:
			feather(b, Vector3(sx * (hw + 1.6 + 0.0 * i), 0, 3.0 + 2.6 * i), [Props.CORAL, Props.TEAL, Props.GOLD, Color("#6c3bd1")][i % 4])
		Props.barrier(b, Vector3(sx * (hw + 1.0), 0, 1.0), Vector3(sx * (hw + 1.0), 0, zf - 1.0))
	for q: Vector3 in towers:
		light_tower(b, q, 13.0, Vector3(0, 6, 0))
	tv_truck(b, Props.xf(Vector3(-hw - 9.0, 0, -6.0), 70.0))
	Props.barrier(b, Vector3(-hw - 14.0, 0, -1.5), Vector3(-hw - 4.0, 0, -1.5))
	parent.add_child(b.node())
	var pts: Array = []
	for i in 9:
		pts.append(Vector3(lerpf(-hw - 30.0, hw + 30.0, i / 8.0), 0, -14.0 - 3.0 * (i % 2)))
	for sx: float in [-1.0, 1.0]:
		for i in 4:
			pts.append(Vector3(sx * (hw + 14.0 + 3.0 * (i % 2)), 0, -4.0 + 9.0 * i))
	Stage.trees(parent, pts, "arvore", 5)
