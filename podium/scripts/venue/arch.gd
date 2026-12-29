class_name Arch
extends RefCounted
## Arquitetura dos ginásios e estádios: anéis de arquibancada com camarotes, parede com painéis, dutos, passarelas,
## treliças, refletores, caixas de som e coberturas. Stage.arena, Stage.bowl e Stage.stand montam tudo por aqui.
## O estilo do ginásio vem de quem chama (o: porte, planta, teto) ou da prova (STYLES).

## Estilo por prova ou por script: [porte 0 pequeno / 1 médio / 2 grande, planta "ret" / "oval" / "aquatico", teto "espacial" / "arco" / "forro"]
const STYLES := {
	"fight": [2, "ret", "espacial"], "grapple": [1, "oval", "arco"], "volley": [2, "oval", "espacial"], "basket": [2, "oval", "arco"],
	"team": [2, "ret", "arco"], "routine": [2, "oval", "espacial"], "fencing": [1, "ret", "forro"], "lifting": [0, "ret", "forro"],
	"racket": [1, "ret", "espacial"], "shooting": [0, "ret", "forro"], "air": [1, "ret", "arco"],
	"mesa_m": [0, "ret", "espacial"], "squash": [0, "ret", "forro"], "tkd": [1, "ret", "espacial"], "luta": [1, "ret", "espacial"],
	"50livre": [1, "aquatico", "arco"], "100costas": [1, "aquatico", "arco"], "100peito": [1, "aquatico", "arco"], "100borboleta": [1, "aquatico", "arco"],
	"200medley": [1, "aquatico", "arco"], "plataforma": [1, "aquatico", "arco"], "trampolim3": [1, "aquatico", "arco"], "sincro10": [1, "aquatico", "arco"],
	"nado_art": [1, "aquatico", "arco"], "polo_m": [1, "aquatico", "arco"], "polo_f": [1, "aquatico", "arco"],
}
const CS := [[3, 1], [1, 2], [2, 0], [0, 3]]      # lados que cada canto junta
const STEEL := Color(0.56, 0.59, 0.66)
const DARK := Color("#161b2e")
const WALL := Color("#2a3150")

static var _glass: StandardMaterial3D


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.55, 0.72, 0.86, 0.22)
		_glass.roughness = 0.04
		_glass.metallic = 0.2
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


## Retângulo de cantos redondos: nós [pos, normal, marca] em ordem de ângulo crescente. A marca vale para o trecho
## que começa no nó: 0 a 3 = lado (0: z-, 1: z+, 2: x-, 3: x+), 10 + j = canto j. bay > 0 divide os lados em vãos.
static func rrect(A: float, B: float, c: float, m: int, bay := 0.0) -> Array:
	var out: Array = []
	var after := [1, 2, 0, 3]
	for j in 4:
		var cc := Vector3((1.0 if j == 0 or j == 3 else -1.0) * (A - c), 0, (1.0 if j < 2 else -1.0) * (B - c))
		for k in m + 1:
			var a := (j + k / float(m)) * PI * 0.5
			var n := Vector3(cos(a), 0, sin(a))
			out.append([cc + n * c, n, (10 + j) if k < m else int(after[j])])
		if bay > 0.0:
			var jn := (j + 1) % 4
			var a1 := jn * PI * 0.5
			var n1 := Vector3(cos(a1), 0, sin(a1))
			var p0: Vector3 = out[-1][0]
			var p1 := Vector3((1.0 if jn == 0 or jn == 3 else -1.0) * (A - c), 0, (1.0 if jn < 2 else -1.0) * (B - c)) + n1 * c
			var ns := maxi(1, int(round(p0.distance_to(p1) / bay)))
			for s in range(1, ns):
				out.append([p0.lerp(p1, s / float(ns)), n1, int(after[j])])
	return out


static func _skip(tag: int, off: Array) -> bool:
	if tag < 10:
		return tag in off
	return int(CS[tag - 10][0]) in off or int(CS[tag - 10][1]) in off


## Base com x ao longo da parede, y para cima e z para dentro (contra a normal n).
static func fr(p: Vector3, n: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), p)


# Setores da arquibancada. O primeiro algarismo identifica o lado e os dois
# seguintes o corredor. Placa presa por duas hastes ao guarda-corpo da frente.
const SEGMENTS := [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
static var _step_mesh: ArrayMesh


static func _sector(b: Build, frame: Transform3D, code: int) -> void:
	var old := b.xf
	b.at(frame)
	b.color("#69727d", 0.4).mat("galvanizado")
	for x: float in [-0.25, 0.25]:
		b.box(Vector3(x, -0.24, 0), Vector3(0.038, 0.37, 0.032), Basis.IDENTITY, 0)
	b.color("#151e2a", 0.48).mat("metal_pintado")
	b.box(Vector3.ZERO, Vector3(0.84, 0.39, 0.074))
	b.color(Stage.GOLD, 0.5)
	b.box(Vector3(-0.358, 0, 0.039), Vector3(0.034, 0.29, 0.008))
	b.color("#e6eff3", 0.56).mat("pintura")
	b.glow = 0.44
	for place in 3:
		var mask: int = SEGMENTS[int(code / [100, 10, 1][place]) % 10]
		for k in 7:
			if (mask & (1 << k)) == 0:
				continue
			var x := (place - 1) * 0.209 + 0.036 + float([0, 1, 1, 0, -1, -1, 0][k]) * 0.064
			var y := float([2, 1, -1, -2, -1, 1, 0][k]) * 0.065
			var a := 0.016 if k in [1, 2, 4, 5] else 0.061
			var h := 0.016 if k in [0, 3, 6] else 0.056
			b.quad(Vector3(x-a,y-h,0.039),Vector3(x-a,y+h,0.039),Vector3(x+a,y+h,0.039),Vector3(x+a,y-h,0.039))
	b.glow = 0.0
	b.at(old)


## Balizadores embutidos nos espelhos dos degraus intermediários. O vão das
## entradas fica livre. O lote inteiro usa uma malha e não participa das sombras.
static func aisles(parent: Node3D, bd: Build, a: Vector3, b: Vector3, back: Vector3, rows: int, o: Dictionary) -> Array[Transform3D]:
	if not Sport.draw_anim or Stage.quality == 0 or rows < 6:
		return []
	var span := a.distance_to(b)
	var n := int(span / 0.56)
	if n <= 24:
		return []
	var h := float(o.get("base", 1.1))
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var tunnel: Array = o.get("tunel", [])
	var turn := Mount.world(parent).basis * back
	var side := (1 if turn.z < 0.0 else 3) if absf(turn.z) > absf(turn.x) else (2 if turn.x > 0.0 else 4)
	var land := int(rows * 0.38)
	var spots: Array[Transform3D] = []
	var face := fr(Vector3.ZERO, back).basis
	for i in range(0, n - 1, 22):
		var along := (i + 1.0) / n
		if not tunnel.is_empty() and absf(along - float(tunnel[0])) * span < float(tunnel[1]) + 0.65:
			continue
		var front := a.lerp(b, along)
		_sector(bd, Transform3D(face, front + Vector3.UP * (h + 0.59)), side * 100 + int(i / 22) + 1)
		if Stage.quality < 2:
			continue
		for r in rows:
			if rows >= 12 and r >= land and r < land + 5 and int(i / 22) % 2 == 1 and i + 4 < n:
				continue
			var c := front + back * ((r + 0.5) * depth) + Vector3.UP * (h - 0.35 + (r + 0.25) * rise)
			spots.append(Transform3D(face, c))
	if spots.is_empty():
		return []
	if _step_mesh == null:
		var fixture := Build.new()
		fixture.sharp = true
		for sign_x: float in [-1.0, 1.0]:
			var x := sign_x * 0.37
			fixture.color("#283140", 0.46).mat("metal_pintado")
			fixture.box(Vector3(x,0,0.009), Vector3(0.212,0.085,0.018))
			fixture.color("#ffd69a", 0.35).mat("led")
			fixture.glow = 1.9
			fixture.quad(Vector3(x-0.083,-0.02,0.02), Vector3(x-0.083,0.009,0.02), Vector3(x+0.083,0.009,0.02), Vector3(x+0.083,-0.02,0.02))
			fixture.glow = 0.0
		_step_mesh = fixture.mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _step_mesh
	mm.instance_count = spots.size()
	for j in spots.size():
		mm.set_instance_transform(j, spots[j])
	var set_lights := MultiMeshInstance3D.new()
	set_lights.multimesh = mm
	set_lights.material_override = Build.material()
	set_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_lights.visibility_range_end = 90.0
	set_lights.visibility_range_end_margin = 8.0
	parent.add_child(set_lights)
	return spots


## Barra de quatro faces, sem tampas (treliças vistas de longe).
static func bar(b: Build, p: Vector3, q: Vector3, r: float) -> void:
	var d := (q - p).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * r
	var v := d.cross(u)
	b.quad(p + u, q + u, q + v, p + v)
	b.quad(p + v, q + v, q - u, p - u)
	b.quad(p - u, q - u, q - v, p - v)
	b.quad(p - v, q - v, q + u, p + u)


## Treliça de quatro banzos (caixa) entre dois pontos, com diagonais nas quatro faces.
static func box_truss(b: Build, a: Vector3, c: Vector3, s := 0.5, r := 0.035) -> void:
	var d := (c - a).normalized()
	var u := d.cross(Vector3.UP).normalized() * s * 0.5
	if u.length() < 0.01:
		u = Vector3.RIGHT * s * 0.5
	var v := d.cross(u).normalized() * s * 0.5
	var co := [u + v, u - v, -u - v, -u + v]
	for k: Vector3 in co:
		bar(b, a + k, c + k, r)
	var n := maxi(2, int(a.distance_to(c) / (s * 1.6)))
	for i in n:
		var p := a.lerp(c, i / float(n))
		var q := a.lerp(c, (i + 1.0) / n)
		for k in 4:
			var k0: Vector3 = co[k]
			var k1: Vector3 = co[(k + 1) % 4]
			bar(b, p + k0, q + k1, r * 0.6)
		if i % 2 == 0:
			for k in 4:
				bar(b, p + (co[k] as Vector3), p + (co[(k + 1) % 4] as Vector3), r * 0.6)


## Refletor modelado: garfo, corpo, aletas e lente acesa. Devolve o centro da lente.
static func spot(b: Build, p: Vector3, aim: Vector3, k := 1.0) -> Vector3:
	var d := (aim - p).normalized()
	var s := d.cross(Vector3.UP).normalized()
	if s.length() < 0.5:
		s = Vector3.RIGHT
	var body := p + Vector3.DOWN * 0.42 * k
	b.color(Color("#2a2f40"), 0.5)
	bar(b, p, p + Vector3.DOWN * 0.14 * k, 0.03 * k)
	bar(b, p + Vector3.DOWN * 0.14 * k - s * 0.27 * k, p + Vector3.DOWN * 0.14 * k + s * 0.27 * k, 0.025 * k)
	for e: float in [-1.0, 1.0]:
		bar(b, p + Vector3.DOWN * 0.14 * k + s * 0.27 * k * e, body + s * 0.27 * k * e, 0.022 * k)
	b.color(Color("#12151f"), 0.45)
	b.tube([body - d * 0.30 * k, body - d * 0.24 * k, body + d * 0.26 * k, body + d * 0.30 * k], [0.13 * k, 0.19 * k, 0.24 * k, 0.25 * k], 9)
	var up := s.cross(d)
	for e: Array in [[s, up], [-s, up], [up, s], [-up, s]]:
		var o: Vector3 = e[0]
		var w: Vector3 = e[1]
		var q := body + d * 0.30 * k + o * 0.25 * k
		b.quad(q - w * 0.2 * k, q + w * 0.2 * k, q + w * 0.17 * k + (d * 0.22 + o * 0.12) * k, q - w * 0.17 * k + (d * 0.22 + o * 0.12) * k)
	b.color(Color(1, 0.98, 0.92), 0.3)
	b.glow = 3.4
	b.tube([body + d * 0.285 * k, body + d * 0.30 * k], [0.21 * k, 0.21 * k], 9)
	b.glow = 0.0
	return body + d * 0.3 * k


## Cacho de caixas de som (line array) pendurado: grade, caixas em curva e cabos até o teto.
static func speakers(b: Build, top: Vector3, yaw: float, roof_y: float, n := 7) -> void:
	var bs := Basis(Vector3.UP, yaw)
	b.color(Color("#3a3f50"), 0.5)
	b.box(top, Vector3(1.15, 0.08, 0.8), bs)
	for e: float in [-0.45, 0.45]:
		bar(b, top + bs * Vector3(e, 0, 0), Vector3(top.x, roof_y, top.z) + bs * Vector3(e, 0, 0), 0.015)
	var p := top + Vector3.DOWN * 0.24
	var tilt := 0.04
	for i in n:
		var q := bs * Basis(Vector3.RIGHT, tilt)
		b.color(Color("#1a1d27"), 0.6)
		b.box(p, Vector3(1.1, 0.34, 0.62), q)
		b.color(Color("#2e3344"), 0.35)
		b.box(p + q * Vector3(0, 0, 0.32), Vector3(1.0, 0.28, 0.02), q)
		b.color(Color("#0c0e14"), 0.8)
		for e: float in [-0.3, 0.3]:
			b.box(p + q * Vector3(e, 0, 0.335), Vector3(0.24, 0.22, 0.012), q)
		p += q * Vector3(0, -0.36, -0.03 - tilt * 0.12)
		tilt += 0.075


## Passarela técnica: piso de grade, rodapé, dois corrimãos, montantes e tirantes até o teto.
static func catwalk(b: Build, a: Vector3, c: Vector3, roof_y: float, w := 1.0) -> void:
	var d := (c - a).normalized()
	var s := d.cross(Vector3.UP).normalized() * w * 0.5
	b.color(Color("#2b3150"), 0.8)
	b.quad(a - s, a + s, c + s, c - s)
	b.color(Color("#3a4160"), 0.6)
	for e: float in [-1.0, 1.0]:
		b.quad(a + s * e, a + s * e + Vector3.UP * 0.12, c + s * e + Vector3.UP * 0.12, c + s * e)
		bar(b, a + s * e + Vector3.UP * 1.0, c + s * e + Vector3.UP * 1.0, 0.022)
		bar(b, a + s * e + Vector3.UP * 0.55, c + s * e + Vector3.UP * 0.55, 0.016)
	var n := maxi(1, int(a.distance_to(c) / 2.4))
	for i in n + 1:
		var p := a.lerp(c, i / float(n))
		for e: float in [-1.0, 1.0]:
			bar(b, p + s * e, p + s * e + Vector3.UP * 1.0, 0.018)
			if i % 3 == 0:
				bar(b, p + s * e + Vector3.UP * 1.0, Vector3(p.x, roof_y, p.z) + s * e, 0.02)


## Cortina em pregas entre a e c, de y0 a y1.
static func curtain(b: Build, a: Vector3, c: Vector3, y0: float, y1: float, col: Color, n: Vector3) -> void:
	var m := maxi(2, int(a.distance_to(c) / 0.45))
	for i in m:
		var p := a.lerp(c, i / float(m)) + n * (0.09 if i % 2 == 0 else -0.09)
		var q := a.lerp(c, (i + 1.0) / m) + n * (0.09 if i % 2 == 1 else -0.09)
		b.color(col if i % 2 == 0 else col.darkened(0.22), 0.95)
		b.quad(p + Vector3.UP * y0, p + Vector3.UP * y1, q + Vector3.UP * y1, q + Vector3.UP * y0)


## Faixa de LED contínua por vários trechos [a, b] (mesmo material de Stage.boards), numa malha só.
static func ribbon(parent: Node3D, segs: Array, h: float, row := 0) -> void:
	if segs.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit := h * 16.0
	var run := 0.0
	for sg: Array in segs:
		var a: Vector3 = sg[0]
		var c: Vector3 = sg[1]
		var L := a.distance_to(c)
		if L < 0.05:
			continue
		var d := (c - a) / L
		var nrm := d.cross(Vector3.UP)
		var x := 0.0
		while x < L - 0.001:
			var cell := int(floorf((run + x) / unit + 0.0005))
			var x1 := minf(L, (cell + 1) * unit - run)
			if x1 - x < 0.002:
				x1 = minf(L, x + unit)
			var u0 := clampf((run + x) / unit - cell, 0.0, 1.0)
			var u1 := u0 + (x1 - x) / unit
			var rw := float((row + cell) % 12)
			var p := [a + d * x, a + d * x1, a + d * x1 + Vector3.UP * h, a + d * x + Vector3.UP * h]
			var uv := [Vector2(u0, rw + 0.999), Vector2(u1, rw + 0.999), Vector2(u1, rw + 0.001), Vector2(u0, rw + 0.001)]
			var mt := [Vector2(run + x, 0), Vector2(run + x1, 0), Vector2(run + x1, h), Vector2(run + x, h)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color.WHITE)
				st.set_normal(nrm)
				st.set_uv(uv[k])
				st.set_uv2(mt[k])
				st.add_vertex(p[k])
			x = x1
		run += L
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Stage.board_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Parede lateral em degraus que fecha a ponta de uma arquibancada (p = canto da frente, n = para o fundo).
static func end_wall(b: Build, p: Vector3, n: Vector3, rows: int, depth: float, rise: float, y0: float, ybot: float, col: Color) -> void:
	b.color(col, 0.75)
	for r in rows:
		var y := y0 + r * rise + 0.95
		var a := p + n * (r * depth)
		var c := p + n * ((r + 1) * depth)
		b.quad(Vector3(a.x, ybot, a.z), Vector3(a.x, y, a.z), Vector3(c.x, y, c.z), Vector3(c.x, ybot, c.z))
	b.color(Color(0.82, 0.84, 0.88), 0.3)
	var pts: Array = []
	for r in rows + 1:
		pts.append(p + n * (r * depth) + Vector3.UP * (y0 + minf(r, rows - 1) * rise + 1.0 - p.y))
	for i in rows:
		bar(b, pts[i], pts[i + 1], 0.025)


## Corte de custo do anel de cima (longe da câmera): na qualidade baixa senta gente em metade dos lugares,
## na média em três de cada quatro.
static func thin(seats: Array) -> Array:
	if Stage.quality >= 2:
		return seats
	var out: Array = []
	for i in seats.size():
		if (i % 2 == 0) if Stage.quality <= 0 else (i % 4 != 3):
			out.append(seats[i])
	return out


## Estilo do ginásio: o que quem chama pediu ou o da prova em cena.
static func style(parent: Node, o: Dictionary, rows: int) -> Array:
	var st: Array = [1 if rows >= 13 else 0, "ret", "espacial"]
	var sp := Grass._scene(parent)
	if sp is Sport:
		var ev: Dictionary = (sp as Sport).ev
		var id := str(ev.get("par", ev.get("id", "")))      # a versão do outro sexo usa o mesmo ginásio
		if STYLES.has(id):
			st = (STYLES[id] as Array).duplicate()
		elif STYLES.has(str(ev.get("script", ""))):
			st = (STYLES[str(ev["script"])] as Array).duplicate()
	var site := Lugares.site_of(parent)
	if site != 0:
		# Uma piscina continua com suas duas paredes de vidro livres.
		# A opção de porte preserva o número de anéis e a planta.
		if str(st[1]) != "aquatico":
			st[1] = "oval" if site in [Lugares.PASADENA, Lugares.TOKYO] else "ret"
		st[2] = ["", "espacial", "arco", "forro", "arco"][site]
	if o.has("porte"):
		st[0] = int(o["porte"])
	if o.has("planta"):
		st[1] = str(o["planta"])
	if o.has("teto"):
		st[2] = str(o["teto"])
	return st


## Ginásio completo em volta de uma área de jogo de meia largura hw (X) e meio comprimento hd (Z).
## o: seat, seat2, open (lados sem arquibancada), height (pé-direito mínimo), fill, porte, planta, teto.
static func arena(parent: Node3D, hw: float, hd: float, rows: int, o: Dictionary) -> void:
	var st := style(parent, o, rows)
	var porte := int(st[0])
	var planta := str(st[1])
	var teto := str(st[2])
	var aqua := planta == "aquatico"
	var q := Stage.quality
	var open: Array = (o.get("open", []) as Array).duplicate()
	var nost: Array = open.duplicate()          # lados sem arquibancada
	if aqua:
		for s: int in [2, 3]:
			if not (s in nost):
				nost.append(s)
	var g := 1.5 if planta == "oval" else 0.0
	var c := 5.0 if planta == "oval" else 0.5
	var mc := (8 if q >= 2 else 5) if planta == "oval" else (6 if q >= 2 else 4)
	var A := hw + g
	var B := hd + g
	var seat: Color = o.get("seat", Stage.VIOLET)
	var seat2: Color = o.get("seat2", Color("#3b2a8a"))
	var site := Lugares.site_of(parent)
	var wall_color := Stage.NAVY
	if site != 0:
		wall_color = Lugares.SEATS[site][2]
		var sport := Grass._scene(parent) as Sport
		if sport != null and Lugares.quadra(Lugares.familia(sport.ev)) == 0:
			seat = Lugares.SEATS[site][0]
			seat2 = Lugares.SEATS[site][1]
	var depth := 0.82
	var rise := 0.42
	var d1 := rows * depth
	var y1 := 1.3 - 0.35 + rows * rise
	var R2 := [0, 7, 12][porte] as int
	var dS := d1 + 1.8
	var dU := d1 + 0.6
	var y2 := y1 + 3.3
	var off3 := dU + R2 * 0.8
	var y3 := y2 + R2 * 0.52
	var offW := (off3 + 2.2) if porte > 0 else (d1 + 3.0)
	var hmin := float(o.get("height", 13.0 + rows * 0.35))
	var H := maxf(hmin + 1.0, (y3 + 6.3) if porte > 0 else (y1 + 8.0))
	var yv := y3 if porte > 0 else y1           # de onde a parede aparece
	var bd := Build.new()
	var gl := Build.new()
	var seats: Array = []
	var coarse := rrect(A, B, c, mc)
	var N := coarse.size()
	var tun := 3 if hw >= hd else 0             # lado do túnel dos atletas: um dos lados curtos (z-: longe da câmera principal)
	if tun in nost:
		tun = 2 if hw >= hd else 1
	if tun in nost or rows < 9:
		tun = -1
	# ---- anel de baixo, cantos fechados e túnel
	var so := {"base": 1.3, "seat": seat, "seat2": seat2, "wall": wall_color, "depth": depth, "rise": rise}
	var up := {"base": 0.9, "seat": seat2, "seat2": seat, "wall": wall_color, "depth": 0.8, "rise": 0.52, "piso": y2 - 1.1, "piso_fundo": y2 - 1.1, "faixas": false}
	var leds: Array = []
	for i in N:
		var a: Array = coarse[i]
		var b: Array = coarse[(i + 1) % N]
		var tag := int(a[2])
		var pa: Vector3 = a[0]
		var pb: Vector3 = b[0]
		var na: Vector3 = a[1]
		var nb: Vector3 = b[1]
		if _skip(tag, nost) or pa.distance_to(pb) < 0.02:
			continue
		var s1 := so.duplicate()
		if tag == tun:
			s1["tunel"] = [0.5, 2.3]
			_portal(parent, bd, pa.lerp(pb, 0.5), na, y1, rise, depth, seat)
		seats.append_array(Stage._stand_part(bd, pb, pa, nb, na, rows, s1))
		if tag < 10:
			aisles(parent, bd, pb, pa, na, rows, s1)
		var prev := int(coarse[(i - 1 + N) % N][2])
		var next := int(b[2])
		if _skip(prev, nost):
			end_wall(bd, pa, na, rows, depth, rise, 0.95, 0.0, Stage.NAVY)
		if _skip(next, nost):
			end_wall(bd, pb, nb, rows, depth, rise, 0.95, 0.0, Stage.NAVY)
		if porte > 0:
			var ua := pa + na * dU + Vector3.UP * (y2 - 0.55)
			var ub := pb + nb * dU + Vector3.UP * (y2 - 0.55)
			seats.append_array(thin(Stage._stand_part(bd, ub, ua, nb, na, R2, up)))
			leds.append([ua + Vector3.UP * (-0.42) - na * 0.05, ub + Vector3.UP * (-0.42) - nb * 0.05])
			if _skip(prev, nost):
				end_wall(bd, ua, na, R2, 0.8, 0.52, y2, y2 - 1.1, Stage.NAVY)
			if _skip(next, nost):
				end_wall(bd, ub, nb, R2, 0.8, 0.52, y2, y2 - 1.1, Stage.NAVY)
	# ---- camarotes, tribuna de imprensa e forro do balanço
	var bays := rrect(A, B, c, mc, 4.4)
	var NB := bays.size()
	var press_done := false
	for i in NB:
		var a: Array = bays[i]
		var b: Array = bays[(i + 1) % NB]
		var tag := int(a[2])
		if _skip(tag, nost):
			continue
		var na: Vector3 = a[1]
		var nb: Vector3 = b[1]
		var pa: Vector3 = a[0]
		var pb: Vector3 = b[0]
		if porte == 0 and not (tag == (0 if hw >= hd else 2)):
			continue
		if porte == 0:
			# tribuna de imprensa em balanço na parede de um lado comprido
			_suite(bd, gl, pa + na * (d1 + 0.9), pb + nb * (d1 + 0.9), na, nb, y1 + 2.0, 2.1, true, i)
			continue
		var press := tag == (0 if hw >= hd else 2)
		_suite(bd, gl, pa + na * dS, pb + nb * dS, na, nb, y1, 3.2, press, i)
		if press and not press_done and absf((pa as Vector3).x if hw >= hd else (pa as Vector3).z) < 2.3:
			press_done = true
			var t := fr(pa + na * (dS - 0.06) + Vector3.UP * (y1 + 0.5), na)
			Stage.label(parent, "IMPRENSA", t.origin + t.basis.x * 2.2, 0.42, Color(0.92, 0.94, 1.0), Vector3(0, rad_to_deg(atan2(-na.x, -na.z)), 0))
		# piso do corredor atrás do anel de baixo e forro do balanço com luminárias
		bd.color(Color(0.42, 0.44, 0.50), 0.9)
		bd.quad(pa + na * d1 + Vector3.UP * y1, pa + na * dS + Vector3.UP * y1, pb + nb * dS + Vector3.UP * y1, pb + nb * d1 + Vector3.UP * y1)
		bd.color(Color("#20263c"), 0.8)
		bd.quad(pa + na * dU + Vector3.UP * (y2 - 1.1), pa + na * dS + Vector3.UP * (y2 - 0.1), pb + nb * dS + Vector3.UP * (y2 - 0.1), pb + nb * dU + Vector3.UP * (y2 - 1.1))
		# corredor de cima, atrás do segundo anel
		bd.color(Color(0.40, 0.42, 0.48), 0.9)
		bd.quad(pa + na * off3 + Vector3.UP * y3, pa + na * offW + Vector3.UP * y3, pb + nb * offW + Vector3.UP * y3, pb + nb * off3 + Vector3.UP * y3)
	if q >= 1:
		ribbon(parent, leds, 0.7, 1)
	# ---- parede de fora: pilares, painéis, portas, janelas altas, dutos
	var Ax := A + offW
	var Bz := B + offW
	var cw := c + offW
	if aqua:
		Ax = A + 7.0
		cw = 2.0
	var wall := rrect(Ax, Bz, cw, mc, 4.6)
	var NW := wall.size()
	var doors := 0
	var marks: Array = []                       # centros dos lados curtos, para os placares de parede
	for i in NW:
		var a: Array = wall[i]
		var b: Array = wall[(i + 1) % NW]
		var pa: Vector3 = a[0]
		var pb: Vector3 = b[0]
		var na: Vector3 = a[1]
		var nb: Vector3 = b[1]
		var tag := int(a[2])
		var wlen := pa.distance_to(pb)
		if wlen < 0.05:
			continue
		var glassy := aqua and (tag == 2 or tag == 3)
		var y0 := 0.0 if (_skip(tag, nost)) else yv
		_wall_bay(bd, gl, pa, pb, na, nb, y0, H, i, glassy, tag >= 10, site)
		if not glassy and i % 3 == 1 and tag < 10:
			_door(bd, fr(pa.lerp(pb, 0.5) - na * 0.1 + Vector3.UP * y0, na))
			doors += 1
		# duto de ar redondo com difusores e tirantes
		if q >= 1 and not glassy:
			var da := pa - na * 1.5 + Vector3.UP * (H - 2.9)
			var db := pb - nb * 1.5 + Vector3.UP * (H - 2.9)
			bd.color(Color(0.66, 0.69, 0.74), 0.35)
			bd.tube([da, db], 0.42, 10)
			bd.color(Color(0.50, 0.53, 0.60), 0.4)
			bd.tube([da - (db - da).normalized() * 0.05, da + (db - da).normalized() * 0.05], 0.47, 10)
			bar(bd, da + Vector3.UP * 0.4, da + Vector3.UP * 2.6, 0.02)
			var dm := da.lerp(db, 0.5)
			var nm := (na + nb).normalized()
			bd.tube([dm - nm * 0.3, dm - nm * 0.75 + Vector3.DOWN * 0.25], [0.2, 0.26], 8)
		if tag < 10 and absf(pa.lerp(pb, 0.5).x if (tag == 0 or tag == 1) else pa.lerp(pb, 0.5).z) < 2.4 and not glassy:
			# um só por lado: o vão mais perto do meio (com dois vãos vizinhos os letreiros se sobrepunham)
			var mid := pa.lerp(pb, 0.5)
			var dm2 := absf(mid.x if (tag == 0 or tag == 1) else mid.z)
			var had := false
			for mk: Array in marks:
				if int(mk[2]) == tag:
					had = true
					if dm2 < float(mk[3]):
						mk[0] = mid
						mk[1] = (na + nb).normalized()
						mk[3] = dm2
			if not had:
				marks.append([mid, (na + nb).normalized(), tag, dm2])
	# placares de parede com relógio nos lados curtos e nome dos jogos nos compridos
	for mk: Array in marks:
		var tag := int(mk[2])
		var short := (tag >= 2) == (hw >= hd)
		var y0 := 0.0 if tag in nost else yv
		if H - y0 < 7.5:
			continue
		var t := fr((mk[0] as Vector3) - (mk[1] as Vector3) * 0.45 + Vector3.UP * (y0 + (H - y0) * 0.5 + 0.4), mk[1])
		if short:
			_wall_board(parent, bd, t, minf(11.0, (H - y0) * 1.5), minf(4.4, (H - y0) * 0.5))
		else:
			_wall_sign(parent, bd, t, minf(16.0, (H - y0) * 2.2))
	# ---- piso de serviço em volta da área de jogo
	var fl := PackedVector2Array()
	for a: Array in wall:
		fl.append(Vector2((a[0] as Vector3).x, (a[0] as Vector3).z))
	# em anel: o miolo (área de jogo, que na piscina tem a água abaixo do piso) fica livre
	var big := maxf(Ax, Bz) + 20.0
	var ki := 0
	for rc: Array in [[-big, -big, big, -hd], [-big, hd, big, big], [-big, -hd, -hw, hd], [hw, -hd, big, hd]]:
		var clip := PackedVector2Array([Vector2(rc[0], rc[1]), Vector2(rc[2], rc[1]), Vector2(rc[2], rc[3]), Vector2(rc[0], rc[3])])
		for pg: PackedVector2Array in Geometry2D.intersect_polygons(fl, clip):
			if pg.size() < 3:
				continue
			var fm := Stage.patch(parent, "concreto", pg, -0.03, {"col": Color("#39415e") if not aqua else Color("#8fa3b0"), "col2": Color("#333a55") if not aqua else Color("#8799a6")})
			fm.name = "piso_servico%d" % ki
			ki += 1
	# ---- cobertura
	var Xi := hw + d1 * (0.55 if porte > 0 else 0.3)
	var Zi := hd + d1 * (0.55 if porte > 0 else 0.3)
	match teto:
		"arco":
			_roof_arch(bd, gl, wall, H, Ax, Bz, hw >= hd, aqua, q)
		"forro":
			_roof_tiles(bd, wall, H, Ax, Bz, cw, q)
		_:
			_roof_space(bd, wall, H, Ax, Bz, cw, Xi * 0.55, Zi * 0.55, q)
	# ---- passarelas técnicas, treliças de luz, refletores e caixas de som
	var yc := H - 3.4
	var beams: Array = []
	var lrows: Array = []
	var longx := hw >= hd
	var half_l := (Ax if longx else Bz) - 3.0
	var half_s := (hd if longx else hw)
	bd.color(STEEL, 0.45)
	for e: float in [-1.0, 1.0]:
		var off := e * (half_s * 0.72 + 2.5)
		var a := Vector3(-half_l, yc, off) if longx else Vector3(off, yc, -half_l)
		var b := Vector3(half_l, yc, off) if longx else Vector3(off, yc, half_l)
		catwalk(bd, a, b, H, 1.0)
		# treliça de luz por dentro da passarela, com os refletores virados para a quadra
		var ta := a + (Vector3(0, -0.3, -e * 1.3) if longx else Vector3(-e * 1.3, -0.3, 0))
		var tb := b + (Vector3(0, -0.3, -e * 1.3) if longx else Vector3(-e * 1.3, -0.3, 0))
		var la := ta.lerp(tb, 0.12)
		var lb := ta.lerp(tb, 0.88)
		bd.color(STEEL, 0.4)
		box_truss(bd, la, lb, 0.5, 0.03)
		var nh := maxi(2, int(la.distance_to(lb) / 9.0))
		for k in nh + 1:
			var hp := la.lerp(lb, k / float(nh))
			bar(bd, hp + Vector3.UP * 0.25, Vector3(hp.x, H - 0.4, hp.z), 0.018)
		lrows.append([la, lb])
		var ns := clampi(int(la.distance_to(lb) / (2.1 if q >= 2 else 3.4)), 4, 26)
		for k in ns:
			var sp := la.lerp(lb, (k + 0.5) / ns) + Vector3.DOWN * 0.28
			var aim := Vector3(sp.x * 0.55, 0, 0) if longx else Vector3(0, 0, sp.z * 0.55)
			var lens := spot(bd, sp, aim)
			if k % 3 == 1:
				beams.append(lens)
	# travessas entre as duas passarelas
	for e: float in [-0.6, 0.0, 0.6]:
		var a := Vector3(e * half_l, yc, -(half_s * 0.72 + 2.5)) if longx else Vector3(-(half_s * 0.72 + 2.5), yc, e * half_l)
		var b := Vector3(e * half_l, yc, half_s * 0.72 + 2.5) if longx else Vector3(half_s * 0.72 + 2.5, yc, e * half_l)
		if absf(e) > 0.1:
			catwalk(bd, a, b, H, 0.8)
	Stage._beams(parent, beams, yc)
	Lights.mark(parent, lrows, yc, hw, hd, H)
	var sx := (hw if longx else hd) * 0.55 + 2.0
	var sz := (hd if longx else hw) * 0.35 + 1.0
	for e: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1]] + ([[0, -1], [0, 1]] if porte >= 2 else []):
		var p := Vector3(float(e[0]) * sx, yc + 0.6, float(e[1]) * sz * 2.0) if longx else Vector3(float(e[1]) * sz * 2.0, yc + 0.6, float(e[0]) * sx)
		speakers(bd, p, atan2(-p.x * 0.25, -p.z) if longx else atan2(-p.x, -p.z * 0.25), H - 0.3, 7 if q >= 1 else 4)
	# bandeiras dos países no teto, por dentro das passarelas
	if longx:
		Stage._banners(parent, half_l * 0.62, half_s * 0.72 + 1.0, yc - 1.05)
	else:
		var hold := Node3D.new()
		hold.rotation.y = PI * 0.5
		parent.add_child(hold)
		Stage._banners(hold, half_l * 0.62, half_s * 0.72 + 1.0, yc - 1.05)
	var pavilion := bd.node(null, false)
	pavilion.name = "Pavilhao"
	pavilion.set_meta("arena_roof", teto)
	pavilion.set_meta("arena_plan", planta)
	parent.add_child(pavilion)
	var gn := gl.node(glass(), false)
	parent.add_child(gn)
	Stage.crowd(parent, seats, float(o.get("fill", 0.88)), 11)
	# placas de LED junto à quadra
	var bl: Array = []
	if not (0 in open):
		bl.append([Vector3(-hw + 0.05, 0.02, -hd + 0.06), Vector3(hw - 0.05, 0.02, -hd + 0.06)])
	if not (1 in open):
		bl.append([Vector3(hw - 0.05, 0.02, hd - 0.06), Vector3(-hw + 0.05, 0.02, hd - 0.06)])
	if not (3 in open):
		bl.append([Vector3(hw - 0.06, 0.02, -hd), Vector3(hw - 0.06, 0.02, hd)])
	if not (2 in open):
		bl.append([Vector3(-hw + 0.06, 0.02, hd), Vector3(-hw + 0.06, 0.02, -hd)])
	for i in bl.size():
		Stage.boards(parent, bl[i][0], bl[i][1], 1.0, i)


## Portal do túnel dos atletas: bloco que atravessa as seis primeiras fileiras, boca escura, moldura e toldo.
static func _portal(parent: Node3D, b: Build, p: Vector3, n: Vector3, _y1: float, rise: float, depth: float, col: Color) -> void:
	var t := fr(p, n)
	var top := 0.95 + 6 * rise
	b.at(t)
	b.color(Color(0.50, 0.52, 0.58), 0.85)
	b.box(Vector3(0, top * 0.5, -depth * 3.0 - 0.05), Vector3(5.0, top, depth * 6.0))
	b.color(Color(0.03, 0.035, 0.05), 1.0)
	b.box(Vector3(0, 1.35, 0.06), Vector3(3.6, 2.7, 0.06))
	# moldura em arco chanfrado, com faixa de luz
	b.color(col.darkened(0.15), 0.55)
	for e: float in [-1.0, 1.0]:
		b.box(Vector3(e * 2.05, 1.5, 0.22), Vector3(0.5, 3.0, 0.5))
		b.box(Vector3(e * 1.62, 2.86, 0.22), Vector3(0.62, 0.3, 0.5), Basis(Vector3.BACK, e * -0.6))
	b.box(Vector3(0, 3.12, 0.22), Vector3(4.6, 0.5, 0.5))
	b.color(Color(1, 0.95, 0.85), 0.3)
	b.glow = 2.2
	b.box(Vector3(0, 2.84, 0.3), Vector3(2.9, 0.05, 0.3))
	b.glow = 0.0
	# guarda-corpo em cima do bloco, dos três lados
	b.color(Color(0.82, 0.84, 0.88), 0.3)
	for hh: float in [0.55, 1.0]:
		b.tube([Vector3(-2.5, top + hh, -depth * 6.0), Vector3(-2.5, top + hh, 0.0), Vector3(2.5, top + hh, 0.0), Vector3(2.5, top + hh, -depth * 6.0)], 0.022, 5)
	for k in 5:
		b.cyl(Vector3(-2.5 + k * 1.25, top, 0), Vector3(-2.5 + k * 1.25, top + 1.0, 0), 0.02, 5)
	# toldo retrátil e tapete
	b.color(Stage.NAVY, 0.8)
	b.quad(Vector3(-2.0, 2.75, 0.4), Vector3(2.0, 2.75, 0.4), Vector3(2.0, 2.45, 1.9), Vector3(-2.0, 2.45, 1.9))
	for e: float in [-1.0, 1.0]:
		b.cyl(Vector3(e * 2.0, 2.75, 0.4), Vector3(e * 2.0, 2.45, 1.9), 0.025, 5)
	b.at(Transform3D.IDENTITY)
	var l := Stage.label(parent, "ATLETAS", t * Vector3(0, 3.12, 0.49), 0.34, Color.WHITE, Vector3(0, rad_to_deg(atan2(-n.x, -n.z)), 0))
	l.no_depth_test = false


## Camarote (ou bancada de imprensa) envidraçado entre a e b. y = piso, h = altura do vão.
static func _suite(b: Build, gl: Build, a: Vector3, c: Vector3, na: Vector3, nc: Vector3, y: float, h: float, press: bool, idx: int) -> void:
	var up := Vector3.UP
	var dp := 3.0
	var a2 := a + na * dp
	var c2 := c + nc * dp
	var w := a.distance_to(c)
	# peitoril, vidro e testeira
	b.color(Color("#1b2140"), 0.6)
	b.quad(a + up * (y - 0.25), a + up * (y + 0.85), c + up * (y + 0.85), c + up * (y - 0.25))
	b.color(Color(0.80, 0.82, 0.86), 0.3)
	bar(b, a + up * (y + 0.9) - na * 0.05, c + up * (y + 0.9) - nc * 0.05, 0.03)
	gl.quad(a + up * (y + 0.9), a + up * (y + h - 0.45), c + up * (y + h - 0.45), c + up * (y + 0.9))
	b.color(Color("#141830"), 0.6)
	b.quad(a + up * (y + h - 0.45), a + up * (y + h), c + up * (y + h), c + up * (y + h - 0.45))
	b.color(Color(1, 0.86, 0.62), 0.3)
	b.glow = 1.6
	b.quad(a + up * (y + h - 0.44) - na * 0.02, a + up * (y + h - 0.38) - na * 0.02, c + up * (y + h - 0.38) - nc * 0.02, c + up * (y + h - 0.44) - nc * 0.02)
	b.glow = 0.0
	# montantes
	b.color(Color(0.70, 0.72, 0.78), 0.3)
	bar(b, a + up * (y + 0.85), a + up * (y + h - 0.45), 0.05)
	bar(b, a.lerp(c, 0.5) + up * (y + 0.9), a.lerp(c, 0.5) + up * (y + h - 0.45), 0.025)
	# interior: piso, fundo iluminado, divisória e teto
	b.color(Color("#3a2f3c") if not press else Color("#2c3348"), 0.9)
	b.quad(a + up * (y + 0.05), a2 + up * (y + 0.05), c2 + up * (y + 0.05), c + up * (y + 0.05))
	b.color(Color("#8a6a4c") if not press else Color("#5a6480"), 0.8)
	b.glow = 0.35
	b.quad(a2 + up * y, a2 + up * (y + h), c2 + up * (y + h), c2 + up * y)
	b.glow = 0.0
	b.color(Color("#4a4458") if not press else Color("#3a425c"), 0.85)
	b.quad(a + up * y, a + up * (y + h), a2 + up * (y + h), a2 + up * y)
	b.color(Color("#262a40"), 0.9)
	b.quad(a + up * (y + h - 0.46), a2 + up * (y + h - 0.46), c2 + up * (y + h - 0.46), c + up * (y + h - 0.46))
	# porta no fundo e quadro
	var m := a2.lerp(c2, 0.72)
	var nm := (na + nc).normalized()
	var t := fr(m - nm * 0.03 + up * y, nm)
	b.at(t)
	b.color(Color("#2a2430"), 0.6)
	b.box(Vector3(0, 1.05, 0), Vector3(0.9, 2.1, 0.05))
	b.color(Color("#d8c9a8"), 0.5)
	b.glow = 0.5
	b.box(Vector3(-w * 0.38, 1.55, 0), Vector3(minf(1.2, w * 0.3), 0.7, 0.04))
	b.glow = 0.0
	b.at(Transform3D.IDENTITY)
	# luminárias pendentes
	b.color(Color(1, 0.9, 0.7), 0.3)
	for e: float in [0.28, 0.72]:
		var lp := a.lerp(c, e) + nm * 1.3 + up * (y + h - 0.95)
		bar(b, lp, lp + up * 0.5, 0.008)
		b.glow = 2.4
		b.ball(lp, 0.09, 6)
		b.glow = 0.0
	var tm := fr(a.lerp(c, 0.5) + up * (y + 0.05), nm)
	b.at(tm)
	if press:
		# duas bancadas com monitores e cadeiras
		for r in 2:
			var z := -0.45 - r * 1.25
			var yy := r * 0.3
			b.color(Color("#d8dbe2"), 0.5)
			b.box(Vector3(0, 0.74 + yy, z), Vector3(w * 0.9, 0.05, 0.55))
			b.color(Color("#3a4058"), 0.7)
			b.box(Vector3(0, 0.37 + yy, z + 0.2), Vector3(w * 0.9, 0.74, 0.04))
			if r == 1:
				b.box(Vector3(0, 0.15, z + 0.35), Vector3(w, 0.3, 1.3))
			var nm2 := maxi(2, int(w / 1.1))
			for k in nm2:
				var x := (k + 0.5) / nm2 * w * 0.86 - w * 0.43
				b.color(Color("#15181f"), 0.4)
				b.box(Vector3(x, 0.98 + yy, z + 0.1), Vector3(0.5, 0.32, 0.03))
				b.color(Color("#7fb6e8") if (k + idx + r) % 3 != 0 else Color("#e8e2c8"), 0.3)
				b.glow = 1.3
				b.box(Vector3(x, 0.98 + yy, z + 0.083), Vector3(0.45, 0.27, 0.01))
				b.glow = 0.0
				b.color(Color("#20242f"), 0.7)
				b.box(Vector3(x, 0.78 + yy, z - 0.5), Vector3(0.42, 0.5, 0.06))
	else:
		# duas fileiras de poltronas junto ao vidro, balcão alto com banquetas e TV
		var ns := maxi(2, int(w / 0.72))
		for r in 2:
			for k in ns:
				var x := (k + 0.5) / ns * w * 0.88 - w * 0.44
				b.color(Color("#5a2630") if (idx % 2 == 0) else Color("#243a5a"), 0.75)
				b.box(Vector3(x, 0.62 + r * 0.32, -0.42 - r * 0.85), Vector3(0.56, 0.62, 0.1))
				b.box(Vector3(x, 0.38 + r * 0.32, -0.20 - r * 0.85), Vector3(0.56, 0.1, 0.45))
		b.color(Color("#3a2f3c"), 0.9)
		b.box(Vector3(0, 0.16, -1.25), Vector3(w, 0.32, 0.9))
		b.color(Color("#c9a070"), 0.4)
		b.box(Vector3(-w * 0.18, 1.08, -2.3), Vector3(w * 0.45, 0.06, 0.5))
		b.color(Color("#2a2430"), 0.6)
		b.box(Vector3(-w * 0.18, 0.54, -2.3), Vector3(w * 0.4, 1.02, 0.4))
		b.color(Color("#12141c"), 0.3)
		b.box(Vector3(w * 0.2, 1.75, -2.93), Vector3(1.3, 0.75, 0.05))
		b.color(Color("#5c9ad8"), 0.3)
		b.glow = 1.4
		b.box(Vector3(w * 0.2, 1.75, -2.9), Vector3(1.2, 0.66, 0.01))
		b.glow = 0.0
	b.at(Transform3D.IDENTITY)


## Um vão da parede de fora: pano de fundo, pilar com mísula, rodapé, painéis acústicos ripados, cornija com luz e
## janelas altas. glassy: pele de vidro inteira (parque aquático).
static func _wall_bay(b: Build, gl: Build, pa: Vector3, pb: Vector3, na: Vector3, nb: Vector3, y0: float, H: float, idx: int, glassy: bool, corner: bool, site := 0) -> void:
	var up := Vector3.UP
	var w := pa.distance_to(pb)
	var nm := (na + nb).normalized()
	var t := fr(pa.lerp(pb, 0.5), nm)
	# pilar de concreto com mísula e sapata
	var tp := fr(pa, na)
	b.at(tp)
	b.color(Color("#4a5274") if not glassy else Color(0.84, 0.86, 0.90), 0.75)
	b.box(Vector3(0, H * 0.5, 0.28), Vector3(0.55, H, 0.6))
	b.box(Vector3(0, H - 0.8, 0.85), Vector3(0.45, 0.5, 0.7), Basis(Vector3.RIGHT, 0.5))
	b.color(Color("#3a4160"), 0.8)
	b.box(Vector3(0, y0 + 0.25, 0.32), Vector3(0.75, 0.5, 0.75))
	b.at(Transform3D.IDENTITY)
	if glassy:
		# pele de vidro: montantes, travessas e a claridade de fora
		# lá fora: faixa de jardim embaixo, céu que escurece para cima
		for band: Array in [[0.0, 2.6, Color(0.42, 0.58, 0.44), 0.35], [2.6, H * 0.45, Color(0.74, 0.84, 0.94), 0.6], [H * 0.45, H * 0.75, Color(0.60, 0.76, 0.93), 0.6], [H * 0.75, H, Color(0.46, 0.66, 0.90), 0.6]]:
			b.color(band[2], 0.5)
			b.glow = float(band[3])
			b.quad(pa + na * 0.25 + up * float(band[0]), pa + na * 0.25 + up * float(band[1]), pb + nb * 0.25 + up * float(band[1]), pb + nb * 0.25 + up * float(band[0]))
		b.glow = 0.0
		gl.quad(pa + up * 0.6, pa + up * H, pb + up * H, pb + up * 0.6)
		b.color(Color("#dfe4ea"), 0.4)
		b.quad(pa, pa + up * 0.6, pb + up * 0.6, pb)
		b.color(Color(0.72, 0.75, 0.80), 0.3)
		var ny := maxi(2, int(H / 3.2))
		for k in range(1, ny + 1):
			bar(b, pa + up * (0.6 + (H - 0.6) * k / ny) - na * 0.06, pb + up * (0.6 + (H - 0.6) * k / ny) - nb * 0.06, 0.05)
		for k in range(1, 3):
			var p := pa.lerp(pb, k / 3.0)
			bar(b, p + up * 0.6 - nm * 0.06, p + up * H - nm * 0.06, 0.04)
		return
	b.color(WALL if site == 0 else Lugares.SEATS[site][2], 0.95)
	b.quad(pb, pb + up * H, pa + up * H, pa)
	var hv := H - y0
	if hv < 2.5:
		return
	b.at(t)
	# rodapé escuro e cornija com fita de luz
	b.color(Color("#1e2440"), 0.8)
	b.box(Vector3(0, y0 + 0.55, 0.06), Vector3(w, 1.1, 0.1))
	var yk := y0 + minf(3.0, hv * 0.42)
	b.color(Color("#4a5274"), 0.6)
	b.box(Vector3(0, yk, 0.14), Vector3(w, 0.22, 0.28))
	b.color(Color(1.0, 0.90, 0.72) if site == 0 else Lugares.SEATS[site][1], 0.3)
	b.glow = 1.3
	b.box(Vector3(0, yk - 0.13, 0.2), Vector3(w - 0.7, 0.04, 0.1))
	b.glow = 0.0
	# janelas altas sob o teto, com caixilho e veneziana
	var yw := H - 1.35
	b.color(Color("#0f1630"), 0.25)
	b.glow = 0.25
	b.box(Vector3(0, yw, 0.05), Vector3(w - 0.75, 1.3, 0.06))
	b.glow = 0.0
	b.color(Color(0.60, 0.63, 0.70), 0.4)
	b.box(Vector3(0, yw - 0.7, 0.1), Vector3(w - 0.6, 0.1, 0.16))
	b.box(Vector3(0, yw + 0.7, 0.1), Vector3(w - 0.6, 0.1, 0.16))
	var nv := maxi(2, int(w / 1.1))
	for k in range(1, nv):
		b.box(Vector3(-w * 0.5 + 0.35 + (w - 0.7) * k / nv, yw, 0.1), Vector3(0.06, 1.3, 0.12))
	# painéis acústicos ripados entre a cornija e as janelas
	var p0 := yk + 0.35
	var p1 := yw - 0.95
	if site != 0 and w > 1.2:
		Stage.District.wall_panel(b, w, p0, p1, idx, site)
		b.at(Transform3D.IDENTITY)
		return
	if p1 - p0 > 1.2:
		var nr := maxi(1, int((p1 - p0) / 2.3))
		var nc := 1 if corner else 2
		var ph := (p1 - p0) / nr
		var pw := (w - 0.8) / nc
		for r in nr:
			for k in nc:
				var cx := -w * 0.5 + 0.4 + pw * (k + 0.5)
				var cy := p0 + ph * (r + 0.5)
				var tone := (r + k + idx) % 3
				b.color([Color("#3d4568"), Color("#343b5c"), Color("#46507a")][tone], 0.95)
				b.box(Vector3(cx, cy, 0.09), Vector3(pw - 0.18, ph - 0.18, 0.14))
				if tone == 0:
					# painel ripado de madeira
					b.color(Color("#8a6a48"), 0.7)
					var ns := maxi(3, int((pw - 0.3) / 0.22))
					for s in ns:
						b.box(Vector3(cx - (pw - 0.3) * 0.5 + (pw - 0.3) * (s + 0.5) / ns, cy, 0.19), Vector3(0.09, ph - 0.34, 0.06))
	# flâmula vertical nas cores dos jogos, em vãos alternados
	if idx % 3 == 0 and not corner and p1 - p0 > 3.0:
		var fc: Color = [Stage.CORAL, Stage.GOLD, Stage.TEAL, Stage.VIOLET][(idx / 3) % 4]
		var fh := minf(p1 - p0 - 0.4, 4.6)
		b.color(Color(0.8, 0.82, 0.86), 0.3)
		b.cyl(Vector3(-0.75, p1 - 0.1, 0.55), Vector3(0.75, p1 - 0.1, 0.55), 0.025, 5)
		b.cyl(Vector3(0, p1 - 0.1, 0.1), Vector3(0, p1 - 0.1, 0.55), 0.02, 5)
		b.color(Stage._mute(fc), 0.9)
		b.box(Vector3(0, p1 - 0.12 - fh * 0.5, 0.55), Vector3(1.3, fh, 0.02))
		b.color(Color(0.95, 0.95, 0.92), 0.9)
		b.box(Vector3(0, p1 - 0.12 - fh * 0.22, 0.565), Vector3(1.3, fh * 0.07, 0.01))
		b.box(Vector3(0, p1 - 0.12 - fh * 0.80, 0.565), Vector3(0.7, fh * 0.2, 0.01), Basis(Vector3.BACK, 0.785))
	b.at(Transform3D.IDENTITY)


## Porta dupla de emergência com barras antipânico, visores e sinal verde aceso em cima.
static func _door(b: Build, t: Transform3D) -> void:
	b.at(t)
	b.color(Color(0.62, 0.65, 0.72), 0.4)
	b.box(Vector3(0, 1.12, 0.0), Vector3(2.1, 2.24, 0.12))
	for e: float in [-1.0, 1.0]:
		b.color(Color("#8e2a2a"), 0.55)
		b.box(Vector3(e * 0.49, 1.06, 0.05), Vector3(0.94, 2.08, 0.08))
		b.color(Color("#bfd6e8"), 0.15)
		b.glow = 0.3
		b.box(Vector3(e * 0.49, 1.55, 0.095), Vector3(0.28, 0.5, 0.01))
		b.glow = 0.0
		b.color(Color(0.85, 0.86, 0.9), 0.25)
		b.box(Vector3(e * 0.49, 1.02, 0.12), Vector3(0.74, 0.05, 0.05))
	b.color(Color("#0f8a4a"), 0.4)
	b.glow = 2.2
	b.box(Vector3(0, 2.5, 0.1), Vector3(0.78, 0.26, 0.08))
	b.glow = 2.6
	b.color(Color(0.95, 1.0, 0.95), 0.4)
	b.box(Vector3(-0.2, 2.5, 0.145), Vector3(0.1, 0.16, 0.01))
	b.box(Vector3(0.12, 2.5, 0.145), Vector3(0.26, 0.05, 0.01))
	b.tri(Vector3(0.22, 2.58, 0.145), Vector3(0.22, 2.42, 0.145), Vector3(0.33, 2.5, 0.145))
	b.glow = 0.0
	b.at(Transform3D.IDENTITY)


## Placar de parede: moldura, tela, relógio e nome dos jogos.
static func _wall_board(parent: Node3D, b: Build, t: Transform3D, w: float, h: float) -> void:
	b.at(t)
	b.color(Color("#1a1f34"), 0.5)
	b.box(Vector3(0, 0, 0.0), Vector3(w + 0.5, h + 0.5, 0.5))
	b.color(Color("#0a1030"), 0.2)
	b.glow = 0.5
	b.box(Vector3(0, 0, 0.26), Vector3(w, h, 0.02))
	b.glow = 1.6
	b.color(Stage.CORAL, 0.3)
	b.box(Vector3(0, h * 0.5 - 0.12, 0.275), Vector3(w, 0.16, 0.01))
	b.color(Stage.TEAL, 0.3)
	b.box(Vector3(0, -h * 0.5 + 0.12, 0.275), Vector3(w, 0.16, 0.01))
	b.glow = 0.0
	b.color(STEEL, 0.4)
	for e: float in [-0.3, 0.3]:
		b.box(Vector3(e * w, 0, -0.3), Vector3(0.14, h + 1.2, 0.2))
	b.at(Transform3D.IDENTITY)
	var yaw := rad_to_deg(t.basis.get_euler().y)
	Stage.label(parent, "JOGOS MUNDIAIS 2028", t * Vector3(0, h * 0.20, 0.3), h * 0.2, Color.WHITE, Vector3(0, yaw, 0))
	Stage.label(parent, "20:28", t * Vector3(0, -h * 0.17, 0.3), h * 0.3, Stage.GOLD, Vector3(0, yaw, 0), "numero")


## Letreiro corrido dos jogos na parede dos lados compridos.
static func _wall_sign(parent: Node3D, b: Build, t: Transform3D, w: float) -> void:
	b.at(t)
	b.color(Color("#1a1f34"), 0.5)
	b.box(Vector3(0, 0, 0.1), Vector3(w + 0.4, 1.9, 0.3))
	b.color(Color("#0a1030"), 0.2)
	b.glow = 0.4
	b.box(Vector3(0, 0, 0.26), Vector3(w, 1.5, 0.02))
	b.glow = 0.0
	b.at(Transform3D.IDENTITY)
	Stage.label(parent, Lugares.SIGNS[Lugares.site_of(parent)], t * Vector3(0, 0, 0.3), 0.9, Color.WHITE, Vector3(0, rad_to_deg(t.basis.get_euler().y), 0))


static func _inside(x: float, z: float, Ax: float, Bz: float, c: float) -> bool:
	var dx := maxf(absf(x) - (Ax - c), 0.0)
	var dz := maxf(absf(z) - (Bz - c), 0.0)
	return absf(x) <= Ax and absf(z) <= Bz and dx * dx + dz * dz <= c * c


## Teto plano com estrutura espacial (duas malhas de banzos e diagonais) e claraboia central.
static func _roof_space(b: Build, wall: Array, H: float, Ax: float, Bz: float, cw: float, sx: float, sz: float, q: int) -> void:
	# laje: leque do contorno até a borda da claraboia
	b.color(Color("#1d2340"), 1.0)
	var n := wall.size()
	for i in n:
		var p: Vector3 = wall[i][0]
		var r: Vector3 = wall[(i + 1) % n][0]
		var pc := Vector3(clampf(p.x, -sx, sx), H, clampf(p.z, -sz, sz))
		var rc := Vector3(clampf(r.x, -sx, sx), H, clampf(r.z, -sz, sz))
		b.quad(p + Vector3.UP * H, pc, rc, r + Vector3.UP * H)
	# claraboia: caixilho alto, vidro claro e grade
	b.color(Color("#2a3150"), 0.8)
	for e: Array in [[Vector3(-sx, H, -sz), Vector3(sx, H, -sz)], [Vector3(sx, H, -sz), Vector3(sx, H, sz)], [Vector3(sx, H, sz), Vector3(-sx, H, sz)], [Vector3(-sx, H, sz), Vector3(-sx, H, -sz)]]:
		b.quad(e[0], (e[0] as Vector3) + Vector3.UP * 1.6, (e[1] as Vector3) + Vector3.UP * 1.6, e[1])
	b.color(Color(0.62, 0.74, 0.90), 0.4)
	b.glow = 0.75
	b.quad(Vector3(-sx, H + 1.6, -sz), Vector3(-sx, H + 1.6, sz), Vector3(sx, H + 1.6, sz), Vector3(sx, H + 1.6, -sz))
	b.glow = 0.0
	b.color(Color("#1c2238"), 0.6)
	var gx := maxi(3, int(sx * 2.0 / 2.6))
	var gz := maxi(2, int(sz * 2.0 / 2.6))
	for i in gx + 1:
		bar(b, Vector3(-sx + 2 * sx * i / gx, H + 1.45, -sz), Vector3(-sx + 2 * sx * i / gx, H + 1.45, sz), 0.07)
	for i in gz + 1:
		bar(b, Vector3(-sx, H + 1.45, -sz + 2 * sz * i / gz), Vector3(sx, H + 1.45, -sz + 2 * sz * i / gz), 0.07)
	# estrutura espacial
	var M := clampf(maxf(Ax, Bz) * 2.0 / (15.0 if q >= 2 else 9.0), 3.6, 9.0)
	var nx := int(ceilf(Ax * 2.0 / M))
	var nz := int(ceilf(Bz * 2.0 / M))
	var yt := H - 0.3
	var yb := H - 0.3 - M * 0.5
	var r1 := 0.075
	b.color(Color("#6a7290"), 0.5)
	for i in nx + 1:
		for k in nz + 1:
			var x := -Ax + i * M
			var z := -Bz + k * M
			var ok := _inside(x, z, Ax, Bz, cw)
			if ok and i < nx and _inside(x + M, z, Ax, Bz, cw):
				bar(b, Vector3(x, yt, z), Vector3(x + M, yt, z), r1)
			if ok and k < nz and _inside(x, z + M, Ax, Bz, cw):
				bar(b, Vector3(x, yt, z), Vector3(x, yt, z + M), r1)
			if i < nx and k < nz:
				var cx := x + M * 0.5
				var cz := z + M * 0.5
				if not _inside(cx, cz, Ax - 0.5, Bz - 0.5, cw):
					continue
				var bc := Vector3(cx, yb, cz)
				if i < nx - 1 and _inside(cx + M, cz, Ax - 0.5, Bz - 0.5, cw):
					bar(b, bc, bc + Vector3(M, 0, 0), r1)
				if k < nz - 1 and _inside(cx, cz + M, Ax - 0.5, Bz - 0.5, cw):
					bar(b, bc, bc + Vector3(0, 0, M), r1)
				for e: Array in [[0, 0], [1, 0], [0, 1], [1, 1]]:
					var tx := x + M * float(e[0])
					var tz := z + M * float(e[1])
					if _inside(tx, tz, Ax, Bz, cw):
						bar(b, bc, Vector3(tx, yt, tz), r1 * 0.62)
				if q >= 2:
					b.ball(bc, 0.16, 6)


## Forro modular com luminárias embutidas, sancas e dutos retangulares aparentes.
static func _roof_tiles(b: Build, wall: Array, H: float, Ax: float, Bz: float, cw: float, q: int) -> void:
	b.color(Color("#252b48"), 1.0)
	var n := wall.size()
	for i in n:
		var p: Vector3 = wall[i][0]
		var r: Vector3 = wall[(i + 1) % n][0]
		b.tri(p + Vector3.UP * H, Vector3(0, H, 0), r + Vector3.UP * H)
	var yf := H - 0.5
	var M := 2.4 if q >= 2 else 4.8
	var nx := int(Ax * 2.0 / M)
	var nz := int(Bz * 2.0 / M)
	b.color(Color("#3a4264"), 0.7)
	for i in nx + 1:
		var x := -nx * M * 0.5 + i * M
		var zz := Bz - (cw - sqrt(maxf(cw * cw - pow(maxf(absf(x) - (Ax - cw), 0.0), 2.0), 0.0)))
		bar(b, Vector3(x, yf, -zz), Vector3(x, yf, zz), 0.05)
	for k in nz + 1:
		var z := -nz * M * 0.5 + k * M
		var xx := Ax - (cw - sqrt(maxf(cw * cw - pow(maxf(absf(z) - (Bz - cw), 0.0), 2.0), 0.0)))
		bar(b, Vector3(-xx, yf, z), Vector3(xx, yf, z), 0.05)
	# placas de forro alternadas e luminárias
	for i in nx:
		for k in nz:
			var x := -nx * M * 0.5 + (i + 0.5) * M
			var z := -nz * M * 0.5 + (k + 0.5) * M
			if not _inside(x, z, Ax - 1.0, Bz - 1.0, cw):
				continue
			if (i % 3 == 1) and (k % 2 == 0):
				b.color(Color(1, 0.98, 0.92), 0.3)
				b.glow = 3.0
				b.box(Vector3(x, yf + 0.02, z), Vector3(M * 0.42, 0.04, M * 0.85))
				b.glow = 0.0
				b.color(Color("#151a2c"), 0.5)
				b.box(Vector3(x, yf + 0.09, z), Vector3(M * 0.5, 0.12, M * 0.92))
			elif (i + k) % 2 == 0:
				b.color(Color("#2e3556"), 0.95)
				b.box(Vector3(x, yf + 0.1, z), Vector3(M - 0.16, 0.05, M - 0.16))
	# dutos retangulares cruzando o forro, com difusores
	b.color(Color(0.62, 0.65, 0.71), 0.35)
	for e: float in [-0.5, 0.5]:
		var z := e * Bz
		b.box(Vector3(0, yf - 0.55, z), Vector3(Ax * 1.7, 0.6, 0.9))
		var nd := int(Ax * 1.7 / 4.0)
		for k in nd:
			var x := -Ax * 0.85 + Ax * 1.7 * (k + 0.5) / nd
			b.color(Color(0.48, 0.51, 0.58), 0.4)
			b.box(Vector3(x - 2.0, yf - 0.55, z), Vector3(0.08, 0.68, 0.98))
			b.box(Vector3(x, yf - 0.88, z), Vector3(0.7, 0.06, 0.7))
			bar(b, Vector3(x - 2.0, yf - 0.2, z - 0.4), Vector3(x - 2.0, yf + 0.5, z - 0.4), 0.015)
			bar(b, Vector3(x - 2.0, yf - 0.2, z + 0.4), Vector3(x - 2.0, yf + 0.5, z + 0.4), 0.015)
			b.color(Color(0.62, 0.65, 0.71), 0.35)


## Cobertura em arco (abóbada) com treliças curvas, terças, tirantes, faixa de claraboia no cume e tímpanos de vidro.
## longx: a abóbada corre ao longo de X (vence o vão em Z).
static func _roof_arch(b: Build, gl: Build, wall: Array, H: float, Ax: float, Bz: float, longx: bool, day: bool, q: int) -> void:
	var half := (Bz if longx else Ax) - 0.2            # meio vão
	var run := (Ax if longx else Bz) - 0.2             # meio comprimento
	var rise := half * 0.36
	var P := func(u: float, s: float, down: float) -> Vector3:
		# u: -1..1 ao longo do vão; s: posição no comprimento
		var a := u * PI * 0.5
		var y := H + cos(a) * (rise - down) - (down if absf(u) > 0.999 else 0.0)
		var v := sin(a) * (half - down * 0.6)
		return Vector3(s, y, v) if longx else Vector3(v, y, s)
	# cantos da laje entre a parede e o retângulo da abóbada
	b.color(Color("#1d2340"), 1.0)
	var n := wall.size()
	var hx := run if longx else half
	var hz := half if longx else run
	for i in n:
		var p: Vector3 = wall[i][0]
		var r: Vector3 = wall[(i + 1) % n][0]
		var pc := Vector3(clampf(p.x, -hx, hx), H, clampf(p.z, -hz, hz))
		var rc := Vector3(clampf(r.x, -hx, hx), H, clampf(r.z, -hz, hz))
		if pc.distance_to(p + Vector3.UP * H) > 0.05 or rc.distance_to(r + Vector3.UP * H) > 0.05:
			b.quad(p + Vector3.UP * H, pc, rc, r + Vector3.UP * H)
	# casca: telha escura, com faixas translúcidas e claraboia no cume
	var nu := 20 if q >= 2 else 12
	var nsg := maxi(4, int(run * 2.0 / 6.5))
	for i in nu:
		var u0 := -1.0 + 2.0 * i / nu
		var u1 := -1.0 + 2.0 * (i + 1) / nu
		var mid := absf((u0 + u1) * 0.5)
		var sky := mid < 0.11 or (day and mid > 0.36 and mid < 0.50)
		for k in nsg:
			var s0 := -run + 2.0 * run * k / nsg
			var s1 := -run + 2.0 * run * (k + 1) / nsg
			if sky:
				b.color(Color(0.66, 0.78, 0.92) if day else Color(0.30, 0.38, 0.58), 0.4)
				b.glow = 1.0 if day else 0.5
			else:
				b.color(Color("#1f2544") if not day else Color("#c9d0d8"), 0.9)
				b.glow = 0.0
			b.quad(P.call(u0, s0, 0.0), P.call(u1, s0, 0.0), P.call(u1, s1, 0.0), P.call(u0, s1, 0.0))
	b.glow = 0.0
	# treliças em arco com banzo de baixo, montantes e diagonais; tirante com pendural
	b.color(Color("#9aa2bc") if not day else Color("#e8ecf0"), 0.45)
	var dp := clampf(half * 0.09, 1.1, 2.4)
	for k in nsg + 1:
		var s := -run + 2.0 * run * k / nsg
		var prev_t: Vector3 = P.call(-1.0, s, 0.25)
		var prev_b: Vector3 = P.call(-1.0, s, dp)
		prev_b.y = prev_t.y - 0.2
		var m := nu
		for i in range(1, m + 1):
			var u := -1.0 + 2.0 * i / m
			var tp: Vector3 = P.call(u, s, 0.25)
			var bp: Vector3 = P.call(u, s, dp)
			if i == m:
				bp.y = tp.y - 0.2
			bar(b, prev_t, tp, 0.11)
			bar(b, prev_b, bp, 0.09)
			bar(b, prev_b, tp, 0.05)
			bar(b, tp, bp, 0.05)
			prev_t = tp
			prev_b = bp
		var ta: Vector3 = P.call(-1.0, s, 0.3)
		var tb: Vector3 = P.call(1.0, s, 0.3)
		bar(b, ta + Vector3.UP * 0.4, tb + Vector3.UP * 0.4, 0.04)
		bar(b, ta.lerp(tb, 0.5) + Vector3.UP * 0.4, P.call(0.0, s, dp), 0.03)
	# terças ao longo do comprimento
	for i in range(1, nu, 2):
		var u := -1.0 + 2.0 * i / nu
		bar(b, P.call(u, -run, 0.2), P.call(u, run, 0.2), 0.06)
	# tímpanos: leque de montantes e vidro
	for e: float in [-1.0, 1.0]:
		var s := e * run
		var cen: Vector3 = P.call(0.0, s, 0.0)
		cen.y = H
		for i in nu:
			var u0 := -1.0 + 2.0 * i / nu
			var u1 := -1.0 + 2.0 * (i + 1) / nu
			var p0: Vector3 = P.call(u0, s, 0.0)
			var p1: Vector3 = P.call(u1, s, 0.0)
			b.color(Color(0.70, 0.82, 0.94) if day else Color("#101a3a"), 0.3)
			b.glow = 0.9 if day else 0.3
			b.quad(Vector3(p0.x, H, p0.z), p0, p1, Vector3(p1.x, H, p1.z))
			b.glow = 0.0
			if i % 2 == 0:
				b.color(Color("#9aa2bc") if not day else Color("#e8ecf0"), 0.45)
				bar(b, Vector3(p0.x, H, p0.z) - (Vector3(e, 0, 0) if longx else Vector3(0, 0, e)) * 0.08, p0 - (Vector3(e, 0, 0) if longx else Vector3(0, 0, e)) * 0.08, 0.07)
		b.color(Color("#9aa2bc") if not day else Color("#e8ecf0"), 0.45)
		for f: float in [0.33, 0.66]:
			var uu := sqrt(1.0 - f * f) * half
			var l := Vector3(s, H + rise * f, -uu) if longx else Vector3(-uu, H + rise * f, s)
			var r := Vector3(s, H + rise * f, uu) if longx else Vector3(uu, H + rise * f, s)
			bar(b, l, r, 0.06)


## Salão oval de velódromo em volta de uma arquibancada em anel: parede com pilares, painéis e janelas altas,
## nervuras curvas até a espinha central, claraboia no cume, dutos, anel de refletores e passarela sobre a pista.
## pts: nós [frente, normal] do anel; off: distância da frente até a parede; y0: piso do corredor atrás da
## arquibancada; H: altura da parede; Hc: altura do cume; L: meia reta.
static func hall(parent: Node3D, pts: Array, off: float, y0: float, H: float, Hc: float, L: float) -> void:
	var bd := Build.new()
	var gl := Build.new()
	var q := Stage.quality
	var bl := ArchOut.bays(pts, true, 6.5, off, [])
	var cnt := bl.size()
	if cnt > 2 and ((bl[0][0] as Vector3) + (bl[0][1] as Vector3) * off).distance_to((bl[cnt - 1][0] as Vector3) + (bl[cnt - 1][1] as Vector3) * off) < 0.3:
		cnt -= 1
	var up := Vector3.UP
	var st := 7 if q >= 2 else 4
	var rib := func(p: Vector3, t: float, down: float) -> Vector3:
		var sp := Vector3(clampf(p.x, -L, L), 0, 0)
		var h := Vector3(p.x, 0, p.z).lerp(sp, t)
		return h + up * (H + (Hc - H) * sin(t * PI * 0.5) - down)
	var beams: Array = []
	for i in cnt:
		var a: Array = bl[i]
		var c: Array = bl[(i + 1) % cnt]
		var na := (a[1] as Vector3).normalized()
		var nc := (c[1] as Vector3).normalized()
		var pa := (a[0] as Vector3) + (a[1] as Vector3) * off
		var pc := (c[0] as Vector3) + (c[1] as Vector3) * off
		pa.y = 0.0
		pc.y = 0.0
		_wall_bay(bd, gl, pa, pc, na, nc, y0, H, i, false, false)
		if i % 4 == 1:
			_door(bd, fr(pa.lerp(pc, 0.5) - (na + nc).normalized() * 0.1 + up * y0, (na + nc).normalized()))
		# corredor atrás da arquibancada
		bd.color(Color(0.40, 0.42, 0.48), 0.9)
		bd.quad((a[0] as Vector3) + (a[1] as Vector3) * (off - 3.0) + up * y0, pa + up * y0, pc + up * y0, (c[0] as Vector3) + (c[1] as Vector3) * (off - 3.0) + up * y0)
		# duto
		if q >= 1:
			bd.color(Color(0.66, 0.69, 0.74), 0.35)
			bd.tube([pa - na * 1.5 + up * (H - 2.9), pc - nc * 1.5 + up * (H - 2.9)], 0.42, 10)
			bd.color(Color(0.50, 0.53, 0.60), 0.4)
			bd.tube([pa - na * 1.5 + up * (H - 2.9), pa - na * 1.5 + up * (H - 2.9) + (pc - pa).normalized() * 0.1], 0.47, 10)
			bar(bd, pa - na * 1.5 + up * (H - 2.5), pa - na * 1.5 + up * (H - 0.2), 0.02)
		# nervura curva em treliça e casca entre nervuras
		for k in st:
			var t0 := k / float(st)
			var t1 := (k + 1.0) / st
			var d0 := lerpf(1.7, 0.7, t0)
			var d1 := lerpf(1.7, 0.7, t1)
			bd.color(Color("#9aa2bc"), 0.45)
			bar(bd, rib.call(pa, t0, 0.2), rib.call(pa, t1, 0.2), 0.12)
			bar(bd, rib.call(pa, t0, d0), rib.call(pa, t1, d1), 0.09)
			bar(bd, rib.call(pa, t0, d0), rib.call(pa, t1, 0.2), 0.05)
			bar(bd, rib.call(pa, t1, 0.2), rib.call(pa, t1, d1), 0.05)
			if k % 2 == 1:
				bar(bd, rib.call(pa, t1, 0.25), rib.call(pc, t1, 0.25), 0.06)
			if k == st - 1:
				bd.color(Color(0.62, 0.74, 0.90), 0.4)
				bd.glow = 0.8
			else:
				bd.color(Color("#1d2340") if (k + i) % 2 == 0 else Color("#222948"), 0.95)
			bd.quad(rib.call(pa, t0, 0.0), rib.call(pc, t0, 0.0), rib.call(pc, t1, 0.0), rib.call(pa, t1, 0.0))
			bd.glow = 0.0
		# anel de refletores sobre a pista, pendurado nas nervuras
		var la := (a[0] as Vector3) - na * 5.0 + up * (H - 0.6)
		var lc := (c[0] as Vector3) - nc * 5.0 + up * (H - 0.6)
		bd.color(STEEL, 0.4)
		box_truss(bd, la, lc, 0.5, 0.03)
		bar(bd, la + up * 0.25, la + up * 4.0, 0.02)
		var ns := maxi(1, int(la.distance_to(lc) / (2.4 if q >= 2 else 4.5)))
		for k in ns:
			var sp := la.lerp(lc, (k + 0.5) / ns) + Vector3.DOWN * 0.28
			var lens := spot(bd, sp, Vector3(sp.x * 0.6, 0, sp.z * 0.6))
			if (i * ns + k) % 5 == 0:
				beams.append(lens)
	# espinha do cume
	bd.color(Color("#9aa2bc"), 0.45)
	box_truss(bd, Vector3(-L, Hc - 0.8, 0), Vector3(L, Hc - 0.8, 0), 1.2, 0.07)
	catwalk(bd, Vector3(-L, Hc - 2.6, 0), Vector3(L, Hc - 2.6, 0), Hc - 1.4, 1.0)
	Stage._beams(parent, beams, H - 1.0)
	parent.add_child(bd.node(null, false))
	parent.add_child(gl.node(glass(), false))
