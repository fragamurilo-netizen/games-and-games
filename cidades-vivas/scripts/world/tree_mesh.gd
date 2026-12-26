class_name TreeMesh
extends RefCounted
## Peças das árvores: tronco e galhos com casca, cartas de ramo do atlas de folhagem, folhas
## compridas dobradas na nervura (palmeira, samambaia, bananeira) e pedras. Usado pelas plantas do
## mapa (Vegetation) e pelas árvores dos objetos de Porto Aurora (ObjectBuilder).
##
## 'far' troca as cartas pequenas por poucas grandes: a mesma silhueta, para quando a árvore está
## longe. As duas versões nascem da mesma semente e têm o mesmo tronco.

## Lugar de cada ramo no atlas (assets/textures/natureza/folhas.png), em UV. O pé fica embaixo.
const CELLS := {
	"larga": Rect2(0.0, 0.0, 0.25, 0.25), "redonda": Rect2(0.25, 0.0, 0.25, 0.25),
	"comprida": Rect2(0.5, 0.0, 0.25, 0.25), "miuda": Rect2(0.75, 0.0, 0.25, 0.25),
	"flor": Rect2(0.0, 0.25, 0.25, 0.25), "eucalipto": Rect2(0.25, 0.25, 0.25, 0.25),
	"agulha": Rect2(0.5, 0.25, 0.25, 0.25), "embauba": Rect2(0.75, 0.25, 0.25, 0.25),
	"palmeira": Rect2(0.0, 0.5, 0.25, 0.5), "samambaia": Rect2(0.25, 0.5, 0.25, 0.5),
	"bananeira": Rect2(0.5, 0.5, 0.25, 0.5), "araucaria": Rect2(0.75, 0.5, 0.25, 0.5),
}
const GOLDEN := 2.39996


# ------------------------------------------------------------------ tronco e galhos

static func bark(b: MeshBatch, pts: PackedVector3Array, radii: PackedFloat32Array, mat: Material, segs: int,
		sway0 := 0.0, sway1 := 0.0, flare := 0.0, light := 1.0) -> void:
	## Tubo com casca. sway vai do pé à ponta; flare abre o pé em raízes (fração do raio).
	var s := b._s(mat)
	var base: int = s["v"].size()
	var n := pts.size()
	var turns := maxf(1.0, roundf(TAU * radii[0]))
	var side := Vector3.RIGHT
	var along := 0.0
	for k in n:
		var t := (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		side = side - t * side.dot(t)
		if side.length() < 0.01:
			side = t.cross(Vector3.FORWARD)
		side = side.normalized()
		var up := t.cross(side)
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
		var open := flare * exp(-along / maxf(radii[0] * 1.6, 0.05))
		var c := Color(1, light * lerpf(0.62, 1.0, clampf(along / 0.5, 0.0, 1.0)) if flare > 0.0 else light, 0, lerpf(sway0, sway1, float(k) / (n - 1)))
		for i in segs + 1:
			var a := TAU * i / segs
			var d := side * cos(a) + up * sin(a)
			var r := radii[k] * (1.0 + open * (0.55 + 0.45 * cos(a * 5.0 + 0.7)))
			b._vert(s, pts[k] + d * r, d, c, Vector2(turns * i / segs, along / 1.5))
	for k in n - 1:
		for i in segs:
			var p := base + k * (segs + 1) + i
			var q := p + segs + 1
			var facing: Vector3 = s["n"][p] + s["n"][q + 1]
			b._tri_idx(s, p, p + 1, q + 1, facing)
			b._tri_idx(s, p, q + 1, q, facing)


static func limb(b: MeshBatch, from: Vector3, to: Vector3, r0: float, r1: float, mat: Material, rng: RandomNumberGenerator,
		segs: int, sway0: float, sway1: float, lift := 0.18) -> void:
	## Galho: sai do tronco, sobe em arco torto e afina até a ponta.
	var L := from.distance_to(to)
	if L < 0.02:
		return
	var wob := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * L * 0.07
	var pts := PackedVector3Array([from, from.lerp(to, 0.36) - Vector3.UP * L * lift * 0.35 + wob, from.lerp(to, 0.7) - Vector3.UP * L * lift * 0.25 - wob * 0.6, to])
	bark(b, pts, PackedFloat32Array([r0, lerpf(r0, r1, 0.45), lerpf(r0, r1, 0.75), r1]), mat, segs, sway0, sway1, 0.0, 0.72)


static func trunk(b: MeshBatch, height: float, lean: Vector3, r: float, top: float, mat: Material, rng: RandomNumberGenerator, segs: int, sway := 0.12) -> PackedVector3Array:
	## Tronco em pé com leve sinuosidade e raízes abertas no pé. Devolve o caminho.
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	var wob := rng.randf() * TAU
	for y: float in [-0.12, 0.10, 0.45, 1.1]:
		if y < height * 0.4:
			pts.append(Vector3(0, y, 0))
			rs.append(r * lerpf(1.12, 1.0, clampf(y / 1.1, 0.0, 1.0)))
	var n := 4
	for k in range(1, n + 1):
		var u := lerpf(0.4, 1.0, float(k) / n)
		pts.append(Vector3(cos(wob + u * 3.0), 0, sin(wob + u * 3.0)) * r * 0.45 * sin(u * PI) + lean * u * u + Vector3.UP * height * u)
		rs.append(r * lerpf(1.0, top, u))
	bark(b, pts, rs, mat, segs, 0.0, sway, 0.42)
	return pts


# ------------------------------------------------------------------ cartas de ramo

static func spray(b: MeshBatch, mat: Material, cell: Rect2, foot: Vector3, dir: Vector3, side: Vector3, w: float, h: float,
		bend: Vector3, center: Vector3, tone: float, light: float, dry: float, sway: float, segs := 2) -> void:
	## Um ramo: do pé ao longo de dir, com a ponta caindo por bend. A normal sai do volume da copa.
	var s := b._s(mat)
	for k in segs + 1:
		var t := float(k) / segs
		var p := foot + dir * h * t + bend * t * t
		var v := cell.position.y + cell.size.y * lerpf(0.998, 0.004, t)
		for e: float in [-0.5, 0.5]:
			var q := p + side * w * e
			var out := q - center
			var nm := (out.normalized() + Vector3.UP * 0.30).normalized() if out.length() > 0.01 else Vector3.UP
			b._vert(s, q, nm, Color(tone, light, dry, sway * lerpf(0.7, 1.0, t)), Vector2(cell.position.x + cell.size.x * lerpf(0.004, 0.996, e + 0.5), v))
		if k > 0:
			var i: int = s["v"].size() - 4
			var f: Vector3 = s["n"][i] + s["n"][i + 3]
			b._tri_idx(s, i, i + 1, i + 3, f)
			b._tri_idx(s, i, i + 3, i + 2, f)


static func lobe(b: MeshBatch, mat: Material, cells: Array, c: Vector3, r: Vector3, n: int, size: float, crown: Vector3, crown_r: Vector3,
		rng: RandomNumberGenerator, sway: float, dry := 0.03, droop := 0.16, segs := 2) -> void:
	## Um tufo da copa: ramos numa casca de elipsoide, quase deitados sobre ela e apontando para fora.
	var start := rng.randf() * TAU
	for i in n:
		var y := 1.0 - 1.72 * (i + 0.5) / n
		var rr := sqrt(maxf(0.0, 1.0 - y * y))
		var a := start + i * GOLDEN
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		var p := c + d * r * rng.randf_range(0.34, 0.66)
		# Ramo que cresceria para dentro da copa não aparece: fica do lado de fora.
		var rel := (c + d * r - crown) / crown_r
		if rel.length() < 0.42 and i % 3 != 0:
			d = (d + rel.normalized()).normalized()
			p = c + d * r * 0.6
		var tang := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
		var dir := (d * rng.randf_range(0.35, 0.95) + tang * 0.75 + Vector3.UP * 0.18).normalized()
		var side := dir.cross(d + tang.cross(d) * rng.randf_range(-0.45, 0.45)).normalized()
		if side.length() < 0.5:
			side = dir.cross(Vector3.UP).normalized()
		var h := size * rng.randf_range(0.82, 1.18)
		p -= dir * h * 0.30
		var tip := (p + dir * h * 0.6 - crown) / crown_r
		var light := clampf(0.40 + 0.42 * tip.length() + 0.20 * tip.y, 0.36, 1.0)
		var cell: Rect2 = CELLS[cells[rng.randi() % cells.size()]]
		spray(b, mat, cell, p, dir, side, h * rng.randf_range(0.9, 1.08), h, Vector3.DOWN * h * droop, c.lerp(crown, 0.55) - Vector3.UP * r.y * 0.2,
			rng.randf(), light, rng.randf_range(0.12, 0.38) if rng.randf() < dry else 0.0, sway, segs)


static func crown(b: MeshBatch, leaf: Material, wood: Material, cells: Array, center: Vector3, rad: float, lobes: int, flat: float,
		stem: PackedVector3Array, stem_r: float, rng: RandomNumberGenerator, far: bool, dense := 1.0, sway := 1.0) -> void:
	## Copa inteira: tufos em espiral (miolo alto, saia mais baixa), cada um na ponta de um galho.
	var start := rng.randf() * TAU
	var cr := Vector3(rad, rad * flat, rad)
	for i in lobes:
		var ang := start + i * GOLDEN + rng.randf_range(-0.2, 0.2)
		var t := sqrt(float(i) / lobes)
		var d := rad * t * rng.randf_range(0.58, 0.76)
		var y := rad * flat * (0.44 - 0.66 * t + rng.randf_range(-0.12, 0.14))
		var c := center + Vector3(cos(ang) * d, y, sin(ang) * d)
		var r := rad * rng.randf_range(0.42, 0.56) * (1.0 if lobes < 12 else 0.9)
		var u := clampf(rng.randf_range(0.62, 0.98), 0.0, 1.0)
		if stem.size() > 1:
			var k := u * (stem.size() - 1)
			var from := stem[int(k)].lerp(stem[mini(int(k) + 1, stem.size() - 1)], fposmod(k, 1.0))
			limb(b, from, c - Vector3.UP * r * 0.2, stem_r * lerpf(0.62, 0.42, t), stem_r * 0.12, wood, rng, 4 if far else 6, sway * 0.12, sway * 0.7)
			if not far:
				for q in 3:
					var a2 := ang + (q - 1) * 1.5 + rng.randf_range(-0.4, 0.4)
					limb(b, from.lerp(c, 0.62), c + Vector3(cos(a2), rng.randf_range(0.1, 0.7), sin(a2)) * r * 0.62, stem_r * 0.17, stem_r * 0.05, wood, rng, 4, sway * 0.5, sway * 0.9)
		var n := int(round((9 if far else 34) * dense))
		lobe(b, leaf, cells, c, Vector3(r, r * lerpf(flat, 1.0, 0.35), r), n, r * (1.30 if far else 0.84), center, cr, rng, sway, 0.10, 0.16, 1 if far else 2)


# ------------------------------------------------------------------ folhas compridas

static func frond(b: MeshBatch, mat: Material, cell: Rect2, start: Vector3, angle: float, length: float, rise: float, sag: float, width: float,
		segs: int, tone: float, light: float, dry := 0.0, fold := 0.35, sway := 1.0) -> void:
	## Folha inteira da base à ponta, em duas abas dobradas na nervura. rise sobe e sag puxa a ponta.
	var s := b._s(mat)
	var dir := Vector3(cos(angle), 0, sin(angle))
	var across := dir.cross(Vector3.UP).normalized()
	for i in segs + 1:
		var t := float(i) / segs
		var c := start + dir * length * t + Vector3.UP * (rise * t - sag * t * t)
		var up := (Vector3.UP * length - dir * (rise - 2.0 * sag * t)).normalized()
		var v := cell.position.y + cell.size.y * lerpf(0.997, 0.003, t)
		for e: float in [-1.0, 0.0, 1.0]:
			var half := width * 0.5 * e
			var q := c + across * half - up * absf(half) * fold
			var nm := (up + across * e * fold * 0.8 + Vector3.UP * 0.25).normalized()
			b._vert(s, q, nm, Color(tone, light, dry, sway * t * t), Vector2(cell.position.x + cell.size.x * lerpf(0.004, 0.996, e * 0.5 + 0.5), v))
		if i > 0:
			var k: int = s["v"].size() - 6
			for j in 2:
				var f: Vector3 = s["n"][k + j] + s["n"][k + j + 4]
				b._tri_idx(s, k + j, k + j + 1, k + j + 4, f)
				b._tri_idx(s, k + j, k + j + 4, k + j + 3, f)


# ------------------------------------------------------------------ pedra

static func rock(b: MeshBatch, mat: Material, center: Vector3, size: Vector3, rng: RandomNumberGenerator, rings := 9, segs := 14) -> void:
	## Matacão: elipsoide irregular cortado por planos, com quinas gastas. Enterrado no chão.
	var planes: Array[Plane] = []
	for i in 9:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(Plane(d, rng.randf_range(0.62, 0.86)))
	var ph := Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	var s := b._s(mat)
	var base: int = s["v"].size()
	for j in rings + 1:
		var phi := lerpf(-0.55, PI * 0.5, float(j) / rings)
		for i in segs + 1:
			var a := TAU * (i % segs) / segs
			var p := Vector3(cos(a) * cos(phi), sin(phi), sin(a) * cos(phi))
			p *= 1.0 + 0.09 * sin(p.x * 4.1 + ph.x) * sin(p.z * 3.7 + ph.y) + 0.05 * sin(p.y * 7.0 + p.x * 5.0 + ph.z)
			for pl in planes:
				var over := pl.distance_to(p)
				if over > 0.0:
					p -= pl.normal * over * 0.88
			b._vert(s, center + p * size, Vector3.ZERO, Color(1, clampf(p.y * 1.6 + 0.15, 0.0, 1.0), 0, 0))
	var acc := PackedVector3Array()
	acc.resize((rings + 1) * (segs + 1))
	for j in rings:
		for i in segs:
			var p := j * (segs + 1) + i
			for tri: Array in [[p, p + segs + 2, p + 1], [p, p + segs + 1, p + segs + 2]]:
				var va: Vector3 = s["v"][base + tri[0]]
				var vb: Vector3 = s["v"][base + tri[1]]
				var vc: Vector3 = s["v"][base + tri[2]]
				var f := (vb - va).cross(vc - va)
				if f.length_squared() < 1e-14:
					continue
				if f.dot((va + vb + vc) / 3.0 - center) < 0.0:
					f = -f
				for q: int in tri:
					acc[q] += f
				b._tri_idx(s, base + tri[0], base + tri[1], base + tri[2], f)
	var normals: PackedVector3Array = s["n"]
	for j in rings + 1:
		var row := j * (segs + 1)
		var seam := acc[row] + acc[row + segs]
		acc[row] = seam
		acc[row + segs] = seam
		for i in segs + 1:
			var f := acc[row + i]
			normals[base + row + i] = f.normalized() if f.length_squared() > 1e-14 else Vector3.UP
	s["n"] = normals
