class_name PracaRender
extends RefCounted
## Monta na célula o desenho de uma praça (PracaPlan). Cada célula tocada pela praça monta só a
## parte dela: o piso é cortado pelos triângulos do relevo, então acompanha o chão sem fresta nem
## costura, e árvore, banco e luz entram na célula em que caem. Tudo aqui roda em thread.

# classes do piso em road.gdshader (praca.gdshaderinc)
const F_MOSAICO := 24.0
const F_SAIBRO := 26.0
const F_BORRACHA := 27.0
const F_QUADRA := 28.0
const F_CANTEIRO := 29.0
const F_PLACAS := 30.0
const F_BLOCO := 31.0
const F_GRAMA := 32.0
const F_TINTA := 33.0
const F_PEDRA := 34.0
const FLOOR := {"mosaico": F_MOSAICO, "saibro": F_SAIBRO, "borracha": F_BORRACHA, "placas": F_PLACAS, "bloco": F_BLOCO}
const KERB := Color("#a8a49a")
const STONE := Color("#b5aea0")
const WALL := WorldCell.S_PLAIN

var c: WorldCell
var plan: PracaPlan
var seed_v := 0.0


static func build(cell: WorldCell, a: Dictionary) -> void:
	var r := PracaRender.new()
	r.c = cell
	r.plan = PracaPlan.of(a, cell.data)
	r.seed_v = 30.0 + fmod(float(int(a["id"])) * 0.6180339, 1.0) * 0.98
	cell.gardens.append(r.plan)
	r._reserve()
	r._floors()
	r._edges()
	r._waters()
	r._objects()
	r._plants()
	r._lamps()


## Chão da praça: nenhuma árvore do bioma nasce nele. O valor 2 deixa a relva crescer onde o
## desenho tem gramado (GrassField pergunta ao plano).
func _reserve() -> void:
	var reach := Vector2(plan.hw, plan.hd).length()
	var res := WorldCell.OCC_RES
	var i0 := maxi(0, floori((plan.origem.x - reach - c.ox) / res))
	var i1 := mini(WorldCell.OCC_N - 1, ceili((plan.origem.x + reach - c.ox) / res))
	var j0 := maxi(0, floori((plan.origem.z - reach - c.oz) / res))
	var j1 := mini(WorldCell.OCC_N - 1, ceili((plan.origem.z + reach - c.oz) / res))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * WorldCell.OCC_N + i
			if c.occ[k] == 0 and plan.inside(plan.local(Vector3(c.ox + (i + 0.5) * res, 0, c.oz + (j + 0.5) * res)), -1.0):
				c.occ[k] = 2


# ------------------------------------------------------------------ piso

## Triângulo do plano (coordenadas locais) assentado no relevo desta célula.
func _drape(p: Array, uv: Array, lift: float, col: Color, t2: Vector2) -> void:
	var q := PackedVector2Array()
	for k: Vector2 in p:
		var w := plan.world(k)
		q.append(Vector2(w.x - c.ox, w.z - c.oz) / c.step)
	var area := (q[1] - q[0]).cross(q[2] - q[0])
	if absf(area) < 1e-6:
		return
	var lo := q[0].min(q[1]).min(q[2])
	var hi := q[0].max(q[1]).max(q[2])
	var top := c.n - 2
	for j in range(maxi(0, floori(lo.y)), mini(top, floori(hi.y)) + 1):
		for i in range(maxi(0, floori(lo.x)), mini(top, floori(hi.x)) + 1):
			for half in 2:
				var piece := PackedVector2Array(q)
				piece = _cut(piece, Vector2(1, 0), i) if lo.x < i else piece
				piece = _cut(piece, Vector2(-1, 0), -(i + 1)) if hi.x > i + 1 else piece
				piece = _cut(piece, Vector2(0, 1), j) if lo.y < j else piece
				piece = _cut(piece, Vector2(0, -1), -(j + 1)) if hi.y > j + 1 else piece
				piece = _cut(piece, Vector2(-1, -1), -(i + j + 1)) if half == 0 else _cut(piece, Vector2(1, 1), i + j + 1)
				if piece.size() < 3:
					continue
				var g := c.roads
				var first := g.size()
				for v in piece:
					var b := (v - q[0]).cross(q[2] - q[0]) / area
					var d := (q[1] - q[0]).cross(v - q[0]) / area
					var t: Vector2 = (uv[0] as Vector2) * (1.0 - b - d) + (uv[1] as Vector2) * b + (uv[2] as Vector2) * d
					var x := c.ox + v.x * c.step
					var z := c.oz + v.y * c.step
					g.vert(Vector3(x, c.grid_h(x, z) + lift, z), Vector3.UP, col, t, t2)
				for k in range(1, piece.size() - 1):
					if absf((piece[k] - piece[0]).cross(piece[k + 1] - piece[0])) > 1e-7:
						g._tri_face(first, first + k, first + k + 1, Vector3.UP)


## Parte do polígono convexo em que dot(p, n) >= d.
static func _cut(poly: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := poly.size()
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		var da := a.dot(n) - d
		var db := b.dot(n) - d
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


func _poly(poly: PackedVector2Array, lift: float, cls: float, col: Color, origin := Vector2.ZERO, rad := 50.0) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		var t := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
		_drape(t, t.map(func(v: Vector2) -> Vector2: return v - origin), lift, col, Vector2(cls, rad))


## [classe, cor] do material de um piso do desenho; a pedra portuguesa leva o motivo na cor.
func _material(piso: String, disc := false) -> Array:
	var m: Array = plan.estilo["piso"][piso]
	var cls: float = FLOOR[m[0]]
	if cls == F_MOSAICO:
		return [cls, Color(0, float(m[1]) / 8.0, 1.0 if disc else 0.0)]
	return [cls, Color(String(m[2]))]


func _off_road(p: Vector2) -> bool:
	var w := plan.world(p)
	return c._road_hw_at(Vector2(w.x, w.z), -1, 0.2, c._ground(w.x, w.z)) < 0.0


func _floors() -> void:
	var lawn := PracaPlan.rect(Vector2.ZERO, plan.hw * 2.0, plan.hd * 2.0)
	if plan.tema != "largo":
		_poly(lawn, 0.03, F_GRAMA, Color.WHITE)
	var layer := 0.0
	# manchas largas (bloco do largo, faixas de placas) embaixo dos caminhos
	for m: Dictionary in plan.manchas:
		match m["tipo"]:
			"bloco":
				_poly(m["poly"], 0.045, F_BLOCO, Color(String(plan.estilo["piso"]["passeio"][2])), Vector2.ZERO, 0.0)
			"placas":
				var tones := [plan.estilo["piso"]["caminho"][2], plan.estilo["piso"]["centro"][2], plan.estilo["piso"]["passeio"][2]]
				_poly(m["poly"], 0.05, F_PLACAS, Color(String(tones[int(m["cor"]) % 3])))
	for f: Dictionary in plan.faixas:
		layer += 0.0015
		var mat := _material(f["piso"])
		_ribbon(f["pts"], float(f["w"]), (0.075 if f["piso"] == "passeio" else 0.055) + layer * 0.6, mat[0], mat[1], f["laco"])
	for d: Dictionary in plan.discos:
		var mat := _material(d["piso"], true)
		_round(d["c"], float(d["r0"]), float(d["r1"]), 0.105, mat[0], mat[1])
	layer = 0.0
	var paints: Array = PracaPlan.settings()["tintas"]
	for m: Dictionary in plan.manchas:
		layer += 0.002
		match m["tipo"]:
			"quadra":
				_poly(m["poly"], 0.085, F_QUADRA, Color(float(m["w"]) / 40.0, float(m["d"]) / 40.0, float(m["cor"]) / 4.0), m["c"])
			"borracha":
				_poly(m["poly"], 0.11 + layer, F_BORRACHA, Color(String(paints[int(m["cor"]) % paints.size()])))
			"tinta":
				_poly(m["poly"], 0.06 + layer, F_TINTA, Color(String(paints[int(m["cor"]) % paints.size()])))
			"canteiro":
				_poly(m["poly"], 0.08, F_CANTEIRO, Color.WHITE)


## Fita de piso ao longo de uma linha; UV = (metros do eixo, metros percorridos).
func _ribbon(pts: PackedVector2Array, w: float, lift: float, cls: float, col: Color, closed: bool) -> void:
	var sides := _sides(pts, closed)
	var half := w * 0.5
	var arc := 0.0
	var plain := cls == F_PLACAS
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var len := a.distance_to(b)
		var parts := maxi(1, ceili(len / 8.0))
		for k in parts:
			var t0 := float(k) / parts
			var t1 := float(k + 1) / parts
			var p := a.lerp(b, t0)
			var q := a.lerp(b, t1)
			if not _off_road((p + q) * 0.5):
				continue
			var na := sides[i].lerp(sides[i + 1], t0) * half
			var nb := sides[i].lerp(sides[i + 1], t1) * half
			var quad := [p - na, p + na, q + nb, q - nb]
			var uv := quad if plain else [Vector2(-half, arc + len * t0), Vector2(half, arc + len * t0), Vector2(half, arc + len * t1), Vector2(-half, arc + len * t1)]
			_drape([quad[0], quad[1], quad[2]], [uv[0], uv[1], uv[2]], lift, col, Vector2(cls, half))
			_drape([quad[0], quad[2], quad[3]], [uv[0], uv[2], uv[3]], lift, col, Vector2(cls, half))
		arc += len


## Normal para o lado em cada ponto, já esticada nas quinas para a largura não afinar.
static func _sides(pts: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var before := pts[i] - pts[i - 1] if i > 0 else (pts[0] - pts[n - 2] if closed else pts[1] - pts[0])
		var after := pts[i + 1] - pts[i] if i < n - 1 else (pts[1] - pts[0] if closed else before)
		var na := before.normalized().orthogonal()
		var nb := after.normalized().orthogonal()
		var mid := (na + nb).normalized()
		out.append(mid / maxf(0.6, mid.dot(na)))
	return out


func _round(at: Vector2, r0: float, r1: float, lift: float, cls: float, col: Color) -> void:
	var segs := 40
	var rings := maxi(1, ceili((r1 - r0) / 2.6))
	for k in segs:
		var a0 := k * TAU / segs
		var a1 := (k + 1) * TAU / segs
		for j in rings:
			var s0 := lerpf(r0, r1, float(j) / rings)
			var s1 := lerpf(r0, r1, float(j + 1) / rings)
			var p := [at + Vector2.from_angle(a0) * s0, at + Vector2.from_angle(a0) * s1, at + Vector2.from_angle(a1) * s1, at + Vector2.from_angle(a1) * s0]
			var uv := p if cls == F_PLACAS else [Vector2(s0, a0), Vector2(s1, a0), Vector2(s1, a1), Vector2(s0, a1)]
			_drape([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], lift, col, Vector2(cls, r1))
			if s0 > 0.01:
				_drape([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], lift, col, Vector2(cls, r1))


# ------------------------------------------------------------------ guias

## Guia fina de concreto na beira do piso e dos canteiros. Some onde outro piso encosta.
func _edges() -> void:
	if plan.tema == "largo":
		return
	for f: Dictionary in plan.faixas:
		var sides := _sides(f["pts"], f["laco"])
		for s: float in [-1.0, 1.0]:
			var line := PackedVector2Array()
			for i in sides.size():
				line.append((f["pts"] as PackedVector2Array)[i] + sides[i] * s * float(f["w"]) * 0.5)
			_kerb(line, s, 0.12, 0.13, true)
	for d: Dictionary in plan.discos:
		var ring := PracaPlan.circle(d["c"], d["r1"], 40)
		ring.append(ring[0])
		_kerb(ring, -1.0, 0.12, 0.14, true)
	for m: Dictionary in plan.manchas:
		if m["tipo"] in ["canteiro", "borracha", "quadra"]:
			var line: PackedVector2Array = (m["poly"] as PackedVector2Array).duplicate()
			var s := -1.0 if Geometry2D.is_polygon_clockwise(line) else 1.0
			line.append(line[0])
			_kerb(line, -s, 0.12 if m["tipo"] != "canteiro" else 0.14, 0.13 if m["tipo"] != "canteiro" else 0.22, m["tipo"] == "borracha")


## s = lado de fora (1 = orthogonal() do sentido da linha).
func _kerb(line: PackedVector2Array, s: float, width: float, height: float, breaks: bool) -> void:
	for i in line.size() - 1:
		var len := line[i].distance_to(line[i + 1])
		if len < 0.05:
			continue
		var parts := maxi(1, ceili(len / 1.3))
		var out := (line[i + 1] - line[i]).normalized().orthogonal() * s
		for k in parts:
			var a := line[i].lerp(line[i + 1], float(k) / parts)
			var b := line[i].lerp(line[i + 1], float(k + 1) / parts)
			var mid := (a + b) * 0.5 + out * width * 0.5
			var at := plan.world(mid)
			if not c._owns(at) or not plan.inside(mid, 0.3):
				continue
			if breaks and plan.paved(mid + out * 0.05) < 0.06:
				continue
			_curb_piece(a, b, out, width, height)


func _curb_piece(a: Vector2, b: Vector2, out: Vector2, width: float, height: float) -> void:
	var n := plan.base * Vector3(out.x, 0, out.y)
	var top: Array[Vector3] = []
	for p: Vector2 in [a, b, b + out * width, a + out * width]:
		var w := plan.world(p)
		w.y = c._ground(w.x, w.z) + height
		top.append(w)
	var len := a.distance_to(b)
	var t2 := Vector2(WALL, seed_v)
	var g := c.structs
	g.quad(top[0], top[1], top[2], top[3], Vector3.UP, KERB, Vector2.ZERO, Vector2(len, 0), Vector2(len, width), Vector2(0, width), t2)
	var down := Vector3.DOWN * height
	g.quad(top[0] + down, top[1] + down, top[1], top[0], -n, KERB, Vector2.ZERO, Vector2(len, 0), Vector2(len, height), Vector2(0, height), t2)
	g.quad(top[3] + down, top[2] + down, top[2], top[3], n, KERB, Vector2.ZERO, Vector2(len, 0), Vector2(len, height), Vector2(0, height), t2)


# ------------------------------------------------------------------ água

func _waters() -> void:
	for w: Dictionary in plan.agua:
		var poly: PackedVector2Array = w["poly"]
		var lake: bool = w["tipo"] == "lago"
		var level: float = w["nivel"]
		_poly(poly, 0.06, F_CANTEIRO if lake else F_PLACAS, Color("#2c3a3c"))
		var mid := Vector2.ZERO
		var world := PackedVector2Array()
		for p in poly:
			mid += p / poly.size()
			var q := plan.world(p)
			world.append(Vector2(q.x, q.z))
		if c._owns(plan.world(mid)):
			c.waters.append({"poly": world, "y": level, "kind": "verde" if lake else "lago"})
		_rim(poly, level + (0.10 if lake else 0.05), 0.46 if lake else 0.34)
		if lake:
			_lilies(poly, level)


## Borda de pedra em volta da água, nivelada, com a face de fora descendo até o chão.
func _rim(poly: PackedVector2Array, top: float, width: float) -> void:
	var line := poly.duplicate()
	line.append(poly[0])
	var sides := _sides(line, true)
	var s := 1.0 if not Geometry2D.is_polygon_clockwise(poly) else -1.0
	# orthogonal() aponta para dentro no sentido anti-horário
	if Geometry2D.is_point_in_polygon((line[0] + line[1]) * 0.5 + (line[1] - line[0]).normalized().orthogonal() * s * 0.05, poly):
		s = -s
	var arc := 0.0
	var g := c.roads
	for i in line.size() - 1:
		var len := line[i].distance_to(line[i + 1])
		var mid := (line[i] + line[i + 1]) * 0.5
		if c._owns(plan.world(mid)):
			var v: Array[Vector3] = []
			for p: Vector2 in [line[i] - sides[i] * s * 0.10, line[i + 1] - sides[i + 1] * s * 0.10, line[i + 1] + sides[i + 1] * s * width, line[i] + sides[i] * s * width]:
				var w := plan.world(p)
				w.y = top
				v.append(w)
			var t2 := Vector2(F_PEDRA, width)
			var out := (line[i + 1] - line[i]).normalized().orthogonal() * s
			var n := plan.base * Vector3(out.x, 0, out.y)
			g.quad(v[0], v[1], v[2], v[3], Vector3.UP, STONE, Vector2(-0.25, arc), Vector2(-0.25, arc + len), Vector2(0.24, arc + len), Vector2(0.24, arc), t2)
			var lo := minf(c._ground(v[2].x, v[2].z), c._ground(v[3].x, v[3].z)) - 0.05
			var hh := top - lo
			for face in 2:
				var a := v[3] if face == 0 else v[0]
				var b := v[2] if face == 0 else v[1]
				g.quad(Vector3(a.x, lo, a.z), Vector3(b.x, lo, b.z), b, a, n if face == 0 else -n, STONE.darkened(0.12), Vector2(0, arc), Vector2(0, arc + len), Vector2(hh, arc + len), Vector2(hh, arc), t2)
			var at := plan.world(mid + out * width * 0.45)
			at.y = top - 0.3
			c.boxes.append([Transform3D(plan.base * Basis(Vector3.UP, PracaPlan.face(out)), at), Vector3(len + 0.1, 0.6, width)])
		arc += len


## Folhas de vitória-régia boiando em grupos.
func _lilies(poly: PackedVector2Array, level: float) -> void:
	var n := poly.size()
	var mid := Vector2.ZERO
	for p in poly:
		mid += p / n
	for k in 16:
		var h := hash(Vector2i(plan.semente, k))
		var p := poly[(plan.semente + (k / 6) * n / 3 + (h % 5)) % n].lerp(mid, 0.18 + float(h % 97) / 97.0 * 0.34)
		var w := plan.world(p)
		if not c._owns(w) or not Geometry2D.is_point_in_polygon(p, poly):
			continue
		w.y = level + 0.012 + k * 0.0006
		var r := 0.20 + float((h / 97) % 50) / 50.0 * 0.26
		var turn := float(h % 628) / 100.0
		var green := Color("#4d7a35").lerp(Color("#6d9440"), float(h % 13) / 13.0)
		var g := c.structs
		var t2 := Vector2(WALL, seed_v)
		var hub := g.vert(w, Vector3.UP, green.darkened(0.2), Vector2.ZERO, t2)
		var last := -1
		for i in 13:
			var a := turn + i * (TAU - 0.5) / 12.0
			var v := g.vert(w + Vector3(cos(a), 0, sin(a)) * r, Vector3.UP, green, Vector2(cos(a), sin(a)) * r, t2)
			if last >= 0:
				g._tri_face(hub, last, v, Vector3.UP)
			last = v


# ------------------------------------------------------------------ objetos, plantas e luz

func _objects() -> void:
	for o: Dictionary in plan.objetos:
		var id := String(o["id"])
		var def: Dictionary = DB.objects.get(id, {})
		var at := plan.world(o["p"])
		if def.is_empty() or not c._owns(at) or not _off_road(o["p"]):
			continue
		at.y = c._ground(at.x, at.z) + float(o.get("y", 0.05))
		var tam: Array = def.get("tam", [1.0, 1.0, 1.0])
		var basis := plan.base * Basis(Vector3.UP, float(o["yaw"]))
		var xf := Transform3D(basis, at)
		var sx := float(o.get("sx", 1.0))
		var drawn := Transform3D(basis * Basis.from_scale(Vector3(sx, 1, 1)), at)
		var nv := ObjectBuilder.variant_count(def)
		var vi := int(o["vi"]) % nv
		var key := id if vi == 0 else "%s#%d" % [id, vi]
		if not c.poles.has(key):
			c.poles[key] = []
		(c.poles[key] as Array).append(drawn)
		match id:
			"coreto":
				_bandstand(xf)
			"chafariz_pedra":
				_basin(xf)
			"caramanchao":
				for s: float in [-1.0, 1.0]:
					_solid(xf, Vector3(0, 0.25, s * 1.12), Vector3(5.6, 0.5, 0.5))
			"varal_luzes":
				for s: float in [-1.0, 1.0]:
					_solid(xf, Vector3(s * 5.0, 2.0, 0), Vector3(0.2, 4.0, 0.2))
				var bulb := xf * Vector3(0, 3.1, 0)
				c.lights.append(bulb)
				c.glows.append(Vector3(at.x, c._ground(at.x, at.z), at.z))
			_:
				if def.get("bloqueia", true):
					_solid(xf, Vector3(0, float(tam[2]) * 0.5, 0), Vector3(float(tam[0]) * sx, tam[2], tam[1]))


func _solid(xf: Transform3D, at: Vector3, size: Vector3) -> void:
	c.boxes.append([xf * Transform3D(Basis.IDENTITY, at), size])


## Água das três bacias do chafariz.
func _basin(xf: Transform3D) -> void:
	for level: Vector2 in [Vector2(3.6, 0.50), Vector2(1.68, 1.63), Vector2(1.0, 2.46)]:
		c.structs.cyl(xf.origin + Vector3(0, level.y - 0.02, 0), level.x, 0.02, 32, Color("#3f94a6"), Vector2(WorldCell.S_POOL, seed_v))
	_solid(xf, Vector3(0, 0.4, 0), Vector3(6.4, 0.8, 6.4))
	_solid(Transform3D(xf.basis * Basis(Vector3.UP, PI * 0.25), xf.origin), Vector3(0, 0.4, 0), Vector3(6.4, 0.8, 6.4))
	_solid(xf, Vector3(0, 1.4, 0), Vector3(1.0, 2.8, 1.0))


## Coreto em que se entra: piso em três caixas giradas, rampa na escada, guarda-corpo em sete
## lados e o telhado octogonal numa malha à parte, que o jogo esconde com alguém embaixo.
func _bandstand(xf: Transform3D) -> void:
	for k in 4:
		_solid(xf * Transform3D(Basis(Vector3.UP, k * PI * 0.25), Vector3.ZERO), Vector3(0, 0.45, 0), Vector3(2.5, 0.9, 6.1))
	var ramp := Basis(Vector3.RIGHT, atan2(0.9, 1.55))
	c.boxes.append([xf * Transform3D(ramp, Vector3(0, 0.45 - 0.09, 3.1 + 0.72)), Vector3(1.9, 0.2, 1.85)])
	for k in range(1, 8):
		_solid(xf * Transform3D(Basis(Vector3.UP, k * PI * 0.25), Vector3.ZERO), Vector3(0, 1.4, 2.83), Vector3(2.4, 1.0, 0.08))
	for s: float in [-1.0, 1.0]:
		_solid(xf, Vector3(s * 1.06, 0.45, 3.65), Vector3(0.24, 0.9, 1.3))
	var g := GeoBuf.new()
	var tile := Color("#9a4e30")
	_octagon(g, xf, 3.95, 3.40, 1.35, 4.62, tile)
	_octagon(g, xf, 1.35, 5.12, 0.0, 5.95, tile)
	var t2 := Vector2(WALL, seed_v)
	var iron := Color("#23382f")
	var cream := Color("#e8e0cc")
	for k in 8:
		var p := _corner(k, 3.95)
		var q := _corner(k + 1, 3.95)
		var n := (p + q).normalized()
		# testeira, forro de madeira e o lanternim entre os dois telhados
		g.quad(xf * (p + Vector3.UP * 3.28), xf * (q + Vector3.UP * 3.28), xf * (q + Vector3.UP * 3.41), xf * (p + Vector3.UP * 3.41), xf.basis * n, iron, Vector2.ZERO, Vector2(3, 0), Vector2(3, 0.13), Vector2(0, 0.13), t2)
		g.quad(xf * (p + Vector3.UP * 3.29), xf * (q + Vector3.UP * 3.29), xf * (_corner(k + 1, 1.3) + Vector3.UP * 4.55), xf * (_corner(k, 1.3) + Vector3.UP * 4.55), Vector3.DOWN, Color("#c9b48a"), Vector2.ZERO, Vector2(3, 0), Vector2(2, 2.9), Vector2(1, 2.9), Vector2(WorldCell.S_WOOD, seed_v))
		g.quad(xf * (_corner(k, 1.12) + Vector3.UP * 4.6), xf * (_corner(k + 1, 1.12) + Vector3.UP * 4.6), xf * (_corner(k + 1, 1.12) + Vector3.UP * 5.16), xf * (_corner(k, 1.12) + Vector3.UP * 5.16), xf.basis * n, cream, Vector2.ZERO, Vector2(0.9, 0), Vector2(0.9, 0.56), Vector2(0, 0.56), t2)
		# espigões de telha
		var a := _corner(k, 3.98) + Vector3.UP * 3.44
		var b := _corner(k, 1.35) + Vector3.UP * 4.66
		var along := (b - a).normalized()
		var ridge := Transform3D(xf.basis * Basis.looking_at(along, Vector3.UP), xf * ((a + b) * 0.5))
		g.box(ridge, Vector3(0.16, 0.09, a.distance_to(b)), tile.darkened(0.15), WALL, WALL, seed_v)
	g.cyl(xf * Vector3(0, 5.9, 0), 0.05, 0.75, 8, iron, t2)
	g.box(Transform3D(xf.basis, xf * Vector3(0.17, 6.5, 0)), Vector3(0.36, 0.16, 0.03), iron, WALL, WALL, seed_v)
	c.roofs.append([g, xf.origin, 3.6])
	c.lights.append(xf * Vector3(0, 3.0, 0))


static func _corner(k: int, r: float) -> Vector3:
	var a := (k + 0.5) * TAU / 8.0
	return Vector3(cos(a) * r, 0, sin(a) * r)


func _octagon(g: GeoBuf, xf: Transform3D, r0: float, y0: float, r1: float, y1: float, col: Color) -> void:
	for k in 8:
		var a := _corner(k, r0) + Vector3.UP * y0
		var b := _corner(k + 1, r0) + Vector3.UP * y0
		var d := _corner(k + 1, r1) + Vector3.UP * y1
		var e := _corner(k, r1) + Vector3.UP * y1
		var n := (b - a).cross(e - a).normalized()
		if n.y < 0.0:
			n = -n
		var half := a.distance_to(b) * 0.5
		var top := half * r1 / r0
		var slope := ((a + b) * 0.5).distance_to((d + e) * 0.5)
		var t2 := Vector2(WorldCell.S_TELHA, seed_v)
		if r1 > 0.0:
			g.quad(xf * a, xf * b, xf * d, xf * e, xf.basis * n, col, Vector2(-half, 0), Vector2(half, 0), Vector2(top, slope), Vector2(-top, slope), t2)
		else:
			var i := g.vert(xf * a, xf.basis * n, col, Vector2(-half, 0), t2)
			g.vert(xf * b, xf.basis * n, col, Vector2(half, 0), t2)
			g.vert(xf * e, xf.basis * n, col, Vector2(0, slope), t2)
			g._tri_face(i, i + 1, i + 2, xf.basis * n)


func _plants() -> void:
	for k in plan.plantas.size():
		var p: Dictionary = plan.plantas[k]
		var at := plan.world(p["p"])
		if not c._owns(at):
			continue
		var sp := String(p["sp"])
		var radius := c.veg.collision_radius(sp)
		if radius > 0.0:
			# copa não atravessa viaduto nem casa vizinha
			var flat := Vector2(at.x, at.z)
			if c._road_hw_at(flat, -1, 2.5) >= 0.0 or c._inside_building(at, 1.6):
				continue
		at.y = c._ground(at.x, at.z) + float(p.get("y", 0.02))
		var s: float = p["s"]
		c._plant_xf(sp, Transform3D(Basis(Vector3.UP, float(hash(Vector2i(plan.semente, k)) % 6283) / 1000.0).scaled(Vector3.ONE * s), at))
		if radius > 0.0:
			c.trunks.append([at, radius * s, 4.0])


func _lamps() -> void:
	var id := String(plan.estilo["luz"])
	var high := 3.75 if id == "lampiao_praca" else 4.15
	for l: Dictionary in plan.luzes:
		var at := plan.world(l["p"])
		if not c._owns(at) or not _off_road(l["p"]):
			continue
		var ground := c._ground(at.x, at.z)
		at.y = ground + 0.03
		var xf := Transform3D(plan.base * Basis(Vector3.UP, float(l["yaw"])), at)
		if not c.poles.has(id):
			c.poles[id] = []
		(c.poles[id] as Array).append(xf)
		c.trunks.append([at, 0.12, 4.0])
		c.lights.append(at + Vector3(0, high, 0))
		c.glows.append(Vector3(at.x, ground, at.z))
