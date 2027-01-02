class_name InkTouch
extends RefCounted
## Do ponto da pele para o lugar da tatuagem, e de volta. `place` desfaz as contas de `ink_uv` (human_skin.gdshader),
## `Body3D.paint_ink` e `InkSkin.anchor`: mude as quatro juntas. Com o corpo que está no palco, `hit` diz em que pele o dedo
## bateu e `find`, onde uma peça está e para que lado olha.
##
## Molde em decímetros: +X à frente, +Y para cima, +Z o lado direito do atleta. A peça: z lugar, s lado, x e y em centímetros.

const TRUNK := ["clav", "chest", "pec", "sternum", "belly", "flank", "back"]
const ARM := ["delt", "sleeve", "forearm"]
const LEG := ["thigh", "calf"]
const HEAD := ["rosto", "cabeca", "nuca", "neck"]
## Lugar grande perde para o pequeno que está dentro dele.
const SHARE := {"delt": 0.9, "chest": 1.4, "sternum": 1.1, "sleeve": 1.3, "clav": 0.9, "belly": 1.1}

## Pele do corpo no palco: vértices já na pose, a posição de cada um no molde, a parte (0 tronco, 1 braço, 2 perna) e os triângulos.
var _at := PackedVector3Array()
var _mold := PackedVector3Array()
var _part := PackedByteArray()
var _tri := PackedInt32Array()


# --- Lugar -----------------------------------------------------------------------------------------

## O lugar e os centímetros deste ponto da pele. {} fora de qualquer lugar. `only`: só este lugar, mesmo que o ponto passe um
## pouco da folga dele.
static func place(p: Vector3, part: int, only := "") -> Dictionary:
	var best := {}
	var least := INF
	for z: String in [only] if only != "" else _near(p, part):
		var at := _in(z, p, part)
		if at == Vector2.INF:
			continue
		var room: Vector3 = InkCatalog.ROOM[z]
		var far := maxf(absf(at.x) / room.x, absf(at.y) / room.y)
		if only == "" and far > 1.0:
			continue
		far = Vector2(at.x / room.x, at.y / room.y).length() * float(SHARE.get(z, 1.0))
		if far < least:
			least = far
			best = {"z": z, "s": 1 if p.z < 0.0 or z in InkCatalog.CENTRAL else -1, "x": at.x, "y": at.y}
	return best


static func _near(p: Vector3, part: int) -> Array:
	if part == 1:
		return ARM + ["mao"]
	if part == 2:
		return LEG + ["pe"]
	return HEAD if p.y > 5.45 else TRUNK


static func _in(z: String, p: Vector3, part: int) -> Vector2:
	var s := 1.0 if p.z > 0.0 else -1.0
	var q := Vector3(p.x, p.y, absf(p.z))
	if z in ARM:
		return _strip(z, _arm(q), s) if part == 1 else Vector2.INF
	if z in LEG:
		return _strip(z, _leg(q), s) if part == 2 else Vector2.INF
	if z in TRUNK:
		if part != 0:
			return Vector2.INF
		var spec: Vector4 = Body3D.INK_ZONES[z]
		var at := _trunk(p)
		var turn := wrapf(at.x - spec.z * s, -180.0, 180.0)
		return Vector2(-turn / 360.0 * float(Body3D.INK_GIRTH.get(z, 86.0)), (spec.x - at.y) * 22.1)
	match z:
		"mao":
			var h := q - InkSkin.WRIST
			if part != 1 or h.dot(InkSkin.HAND_A) < -0.1 or h.dot(InkSkin.HAND_N) < -0.06:
				return Vector2.INF
			return Vector2(h.dot(InkSkin.HAND_C) * 10.0 * s, (h.dot(InkSkin.HAND_A) - 0.52) * 10.0)
		"pe":
			var f := q - InkSkin.INSTEP
			if part != 2 or f.dot(InkSkin.FOOT_A) < -0.1 or f.dot(InkSkin.FOOT_N) < -0.26:
				return Vector2.INF
			return Vector2(-f.z * s * 10.0, (f.dot(InkSkin.FOOT_A) - 0.62) * 10.0)
		"cabeca":
			var around := deg_to_rad(104.0)
			var out := Vector3(cos(around), 0.0, sin(around) * s)
			var dir := (p - InkSkin.SKULL).normalized()
			if part != 0 or p.y < 6.9:
				return Vector2.INF
			# Visto de fora, x anda em volta do alto da cabeça.
			var right := Vector3.UP.cross(out).normalized()
			var down := atan2(dir.dot(out), dir.y)
			return Vector2(asin(clampf(dir.dot(right), -1.0, 1.0)), down - deg_to_rad(58.0)) * InkSkin.SKULL_R * 10.0
	if part != 0:
		return Vector2.INF
	var row: Vector4 = {"rosto": Vector4(deg_to_rad(46.0) * s, 7.05, InkSkin.SKULL_R, InkSkin.AXIS_X), "nuca": Vector4(PI, 6.34, InkSkin.NECK_R, 0.24),
		"neck": Vector4(deg_to_rad(78.0) * s, 5.98, InkSkin.NECK_R, 0.24)}[z]
	return Vector2(wrapf(row.x - atan2(p.z, p.x - row.w), -PI, PI) * row.z, row.y - p.y) * 10.0


static func _strip(z: String, at: Vector2, s: float) -> Vector2:
	var spec: Vector4 = Body3D.INK_ZONES[z]
	var turn := wrapf(at.x - spec.z, -180.0, 180.0) / 360.0 * float(Body3D.INK_GIRTH[z])
	return Vector2(turn * (-1.0 if s > 0.0 else 1.0), (at.y - spec.x) * (18.3 if z in ARM else 23.0))


## Volta (em graus, 0 a frente) e altura na faixa do braço, como no shader.
static func _arm(q: Vector3) -> Vector2:
	var a := Vector3(0.146, 5.244, 1.677)
	var b := Vector3(0.132, 3.493, 3.129)
	var c := Vector3(1.756, 2.451, 4.311)
	var d := b - a
	var t := (q - a).dot(d) / d.dot(d)
	var base := a
	var row := t * 1.35
	if t > 1.0:
		d = c - b
		t = maxf(0.0, (q - b).dot(d) / d.dot(d))
		base = b
		row = 1.35 + t * 1.25
	var y := d.normalized()
	var f := (Vector3.RIGHT - y * y.x).normalized()
	var o := y.cross(f)
	o *= signf(o.dot(Vector3(0.0, 0.6, 1.0)))
	var v := q - base
	return Vector2(rad_to_deg(atan2(v.dot(o), v.dot(f))), row)


static func _leg(q: Vector3) -> Vector2:
	var k := clampf((0.486 - q.y) / 4.18, 0.0, 1.0)
	var low := clampf((-3.694 - q.y) / 3.75, 0.0, 1.0)
	var c := Vector2(0.123, 1.104).lerp(Vector2(0.32, 1.581), k).lerp(Vector2(-0.01, 2.195), low)
	return Vector2(rad_to_deg(atan2(q.z - c.y, q.x - c.x)), (0.486 - q.y) / 7.93 * 3.62)


static func _trunk(p: Vector3) -> Vector2:
	var z := absf(p.z)
	var deep := p.x - 0.15
	var ang := atan2(z, deep)
	var even := minf(z / 1.9, 1.0) * 0.25 * TAU
	even = even if deep > 0.0 else PI - even
	ang = lerpf(ang, even, smoothstep(0.12, 0.55, absf(deep)) * (1.0 - smoothstep(5.35, 5.6, p.y)))
	var sag := 0.15 * maxf(0.0, z - 0.15) * smoothstep(0.3, 0.8, deep) * smoothstep(3.7, 4.2, p.y) * (1.0 - smoothstep(5.0, 5.3, p.y))
	return Vector2(rad_to_deg(ang) * (1.0 if p.z > 0.0 else -1.0), (p.y - sag - 0.486) / 5.4 * 2.56)


# --- No corpo do palco -------------------------------------------------------------------------------

## `skins`: as malhas de pele; `bones` e `rests`: as poses e os repousos dos ossos, no espaço do corpo.
static func of(skins: Array, bones: Array[Transform3D], rests: Array) -> InkTouch:
	var out := InkTouch.new()
	var way: Array[Transform3D] = []
	for i in bones.size():
		way.append(bones[i] * (rests[i] as Transform3D).affine_inverse())
	for arr: Array in skins:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var m: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := b.size() / maxi(1, v.size())
		var first := out._at.size()
		for i in v.size():
			var p := Vector3.ZERO
			for k in per:
				var heavy := w[i * per + k]
				if heavy > 0.001:
					p += (way[b[i * per + k]] * v[i]) * heavy
			out._at.append(p)
			out._mold.append(Vector3(m[i * 4], m[i * 4 + 1], m[i * 4 + 2]))
			out._part.append(1 if c[i].r > 0.5 else (2 if c[i].g > 0.5 else 0))
		for id in arr[Mesh.ARRAY_INDEX] as PackedInt32Array:
			out._tri.append(first + id)
	return out


## O lugar da pele que o raio encontra primeiro, na parte do corpo `only` quando ela vem. {} quando passa ao lado dela.
func hit(from: Vector3, dir: Vector3, only := "") -> Dictionary:
	dir = dir.normalized()
	var best := INF
	var out := {}
	for i in range(0, _tri.size(), 3):
		var a := _at[_tri[i]]
		var rel := a - from
		var along := rel.dot(dir)
		if along > best or (rel - dir * along).length_squared() > 0.16:
			continue
		var b := _at[_tri[i + 1]]
		var c := _at[_tri[i + 2]]
		var spot: Variant = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
		if spot == null:
			continue
		along = (spot as Vector3 - from).dot(dir)
		if along >= best:
			continue
		best = along
		var k := Geometry3D.get_triangle_barycentric_coords(spot, a, b, c)
		out = {"p": _mold[_tri[i]] * k.x + _mold[_tri[i + 1]] * k.y + _mold[_tri[i + 2]] * k.z, "part": _part[_tri[i]]}
	return place(out.p, out.part, only) if not out.is_empty() else {}


## Onde a peça está no corpo do palco: [ponto, direção para fora, [[ponto, centímetros], ...] em volta]. [] quando a pele dela não está à vista.
func find(it: Dictionary) -> Array:
	var z := String(it.z)
	var side := -1.0 if float(it.get("s", 1)) > 0.0 else 1.0
	var goal := Vector2(float(it.get("x", 0.0)), float(it.get("y", 0.0)))
	var part := 1 if z in ARM or z == "mao" else (2 if z in LEG or z == "pe" else 0)
	var best := -1
	var least := INF
	var around := []
	for i in _mold.size():
		if _part[i] != part or z not in InkCatalog.CENTRAL and _mold[i].z * side < 0.0:
			continue
		var at := _in(z, _mold[i], part)
		if at == Vector2.INF or part == 0 and z not in _near(_mold[i], 0):
			continue
		var far := at.distance_squared_to(goal)
		if far < 16.0:
			around.append([_at[i], at, far])
		if far < least:
			least = far
			best = i
	if best < 0:
		return []
	var spot := _at[best]
	var out := Vector3.ZERO
	for i in range(0, _tri.size(), 3):
		var a := _at[_tri[i]]
		if a.distance_squared_to(spot) < 0.25 and _part[_tri[i]] == part:
			out += (_at[_tri[i + 2]] - a).cross(_at[_tri[i + 1]] - a)
	# As mais perto: em volta do pescoço e das costelas a pele vira depressa.
	around.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return [spot, out.normalized(), around.slice(0, 24)]


## Quantos centímetros de pele valem um ponto da tela, aqui: [por ponto para a direita, por ponto para baixo]. O braço e a
## perna ficam inclinados, e o "para baixo" da peça não é o da tela. `seen`: [[lugar na tela, centímetros], ...].
static func slope(seen: Array) -> Array:
	if seen.size() < 4:
		return []
	var p := Vector2.ZERO
	var c := Vector2.ZERO
	for it: Array in seen:
		p += it[0]
		c += it[1]
	p /= seen.size()
	c /= seen.size()
	var xx := 0.0
	var xy := 0.0
	var yy := 0.0
	var right := Vector2.ZERO
	var down := Vector2.ZERO
	for it: Array in seen:
		var d: Vector2 = it[0] - p
		var e: Vector2 = it[1] - c
		xx += d.x * d.x
		xy += d.x * d.y
		yy += d.y * d.y
		right += e * d.x
		down += e * d.y
	var det := xx * yy - xy * xy
	return [(right * yy - down * xy) / det, (down * xx - right * xy) / det] if det > 1.0 else []
