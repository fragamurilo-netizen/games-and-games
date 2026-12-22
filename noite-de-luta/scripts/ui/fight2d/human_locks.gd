class_name HumanLocks
extends RefCounted
## Cabelo comprido e preso do corpo 3D: rabo, tranças, coques, puffs, dreads e o cabelo solto que
## cai da nuca. O penteado é o mesmo do retrato e do boneco 2D (`Rig2D.hair_shape` e `Rig2D.tie`).
## Os caminhos estão no espaço do molde (dm) e acompanham o crânio deste atleta.

const LOCK := preload("res://scripts/ui/fight2d/human_lock.gdshader")
const SIDES := 9

var d: HumanData
var p: PackedVector3Array
var unit := 1.0
var _roots := PackedInt32Array()
var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var col := PackedColorArray()
var idx := PackedInt32Array()


static func build(r: Rig2D, data: HumanData, points: PackedVector3Array, scale: float) -> Array:
	if r.bald or r.hair_shape.is_empty():
		return []
	var k := HumanLocks.new()
	k.d = data
	k.p = points
	k.unit = scale
	k._shape(r)
	if k.v.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(k.v.size() * 4)
	weights.resize(k.v.size() * 4)
	for i in k.v.size():
		bones[i * 4] = Human3D.B_HEAD
		weights[i * 4] = 1.0
	arr[Mesh.ARRAY_VERTEX] = k.v
	arr[Mesh.ARRAY_NORMAL] = k.n
	arr[Mesh.ARRAY_TEX_UV] = k.uv
	arr[Mesh.ARRAY_COLOR] = k.col
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = k.idx
	return arr


## Como o cabelo está preso nesta luta: 0 solto, senão um dos `HairShape.BUN_*`; tranças em `braids`.
static func bound(r: Rig2D) -> int:
	if r.tie >= 3:
		return [HairShape.BUN_LOW, HairShape.BUN_TOP, HairShape.BUN_TAIL][r.tie - 3]
	return int(r.hair_shape.get("bun", HairShape.BUN_NONE))


func _shape(r: Rig2D) -> void:
	var hs := r.hair_shape
	var back := float(hs.get("back", 0.0))
	var curl := 1.0 if bool(hs.get("curly", false)) else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(r.face.get("hair_seed", 7)), "mechas"])
	if r.tie == 1 or r.tie == 2:
		# Duas tranças dos lados da nuca, ou uma no meio, até a altura das escápulas.
		for z: float in ([0.34, -0.34] if r.tie == 1 else [0.0]):
			_tube([Vector3(-0.20, 7.05, z * 0.9), Vector3(-0.38, 6.55, z), Vector3(-0.62, 5.75, z * 1.15), Vector3(-0.74, 4.95, z * 1.2)],
				[0.13, 0.135, 0.12, 0.05], 0.62 if r.tie == 1 else 0.7, 0.0, 1.0)
		return
	match bound(r):
		HairShape.BUN_TOP:
			var big := bool(hs.get("puff", false)) or curl > 0.0
			_ball(Vector3(-0.16, 8.42, 0.0), 0.44 if big else 0.33, curl)
			return
		HairShape.BUN_LOW:
			_ball(Vector3(-0.52, 6.95, 0.0), 0.31, curl)
			return
		HairShape.BUN_PUFFS:
			_ball(Vector3(0.12, 8.36, 0.52), 0.38, 1.0)
			_ball(Vector3(0.12, 8.36, -0.52), 0.38, 1.0)
			return
		HairShape.BUN_TAIL:
			var high := clampf(float(r._hair_style.get("height", 0.58)), 0.0, 1.0)
			var y := lerpf(7.05, 8.05, high)
			var root := Vector3(-0.30, y, 0.0)
			_ball(root + Vector3(-0.10, 0.02, 0.0), 0.13, curl)
			var fat := 0.20 + 0.06 * curl
			for s: float in [-1.0, 0.0, 1.0]:
				_tube([root, root + Vector3(-0.42, 0.06, 0.05 * s), Vector3(-0.80, y - 0.75, 0.12 * s), Vector3(-0.70, y - 1.75 - 0.1 * absf(s), 0.10 * s)],
					[0.09, fat * 0.85, fat, 0.03], 1.0, curl, 0.0)
			return
	if bool(hs.get("strands", false)):
		var drop := 0.55 + back * 1.35
		for row in 3:
			var count := 13 - row * 2
			for i in count:
				var a := lerpf(-2.35, 2.35, float(i) / (count - 1)) + rng.randf_range(-0.05, 0.05)
				var at := _around(a, 7.95 - row * 0.32, 0.03)
				var out := Vector3(at.x - 0.42, 0.0, at.z).normalized()
				var l := drop * rng.randf_range(0.82, 1.08) + 0.32 * (2 - row)
				_tube([at, at + out * 0.17 + Vector3(0, -0.10, 0), at + out * 0.20 + Vector3(-0.03, -l * 0.55, 0), at + out * 0.13 + Vector3(-0.07, -l, 0)],
					[0.055, 0.06, 0.055, 0.03], 1.0, 0.25, 0.0)
		return
	if back < 0.2 or bool(hs.get("ridge", false)):
		return
	# Solto: mechas largas que saem da parte de trás e das laterais e se sobrepõem.
	var fall := 0.25 + back * 1.25
	for row in 2:
		for i in 15:
			var a := lerpf(-1.0, 1.0, i / 14.0) * (1.95 if back > 0.8 else 1.2) + rng.randf_range(-0.04, 0.04)
			var at := _around(a, 7.55 - row * 0.42, 0.02)
			var out := Vector3(at.x - 0.42, 0.0, at.z).normalized()
			var l := fall * rng.randf_range(0.86, 1.06) + 0.35 * (1 - row)
			_tube([at, at + out * 0.09 + Vector3(0, -l * 0.25, 0), at + out * 0.13 + Vector3(-0.05, -l * 0.7, 0), at + out * 0.04 + Vector3(-0.10, -l, 0)],
				[0.10, 0.15, 0.13, 0.02], 0.55, curl, 0.0)


## Ponto do crânio na direção `a` (0 é a nuca), na altura `y`, `off` dm para dentro da pele.
func _around(a: float, y: float, off: float) -> Vector3:
	var top := smoothstep(7.4, 8.4, y)
	return Vector3(0.52 - cos(a) * (lerpf(0.90, 0.60, top) - off), y, sin(a) * (lerpf(0.80, 0.55, top) - off))


## Leva um ponto do molde para a malha deste atleta pelo ponto mais próximo do couro cabeludo.
func _fit(q: Vector3) -> Vector3:
	if _roots.is_empty():
		for t in range(0, d.tris["head"].size(), 9):
			var i := d.rpos[d.tris["head"][t]]
			if d.pos[i].x < 0.9 and d.pos[i].y > 6.6:
				_roots.append(i)
	var best := _roots[0]
	var near := INF
	for i in _roots:
		var dist := d.pos[i].distance_squared_to(q)
		if dist < near:
			near = dist
			best = i
	return p[best] - d.pos[best] * unit


func _tube(path: Array, radii: Array, flat: float, curl: float, plait: float) -> void:
	var shift := _fit(path[0])
	var rings := 22 if plait > 0.0 or curl > 0.0 else 12
	var base := v.size()
	var phase := float(base % 17)
	var long := 0.0
	var last := Vector3.INF
	for i in rings + 1:
		var t := float(i) / rings
		var f := t * (path.size() - 1)
		var s := mini(int(f), path.size() - 2)
		var u := f - s
		var a: Vector3 = path[maxi(0, s - 1)]
		var b: Vector3 = path[s]
		var c: Vector3 = path[s + 1]
		var e: Vector3 = path[mini(path.size() - 1, s + 2)]
		var at := b.cubic_interpolate(c, a, e, u)
		var dir := (b.cubic_interpolate(c, a, e, minf(1.0, u + 0.05)) - b.cubic_interpolate(c, a, e, maxf(0.0, u - 0.05))).normalized()
		var rad := lerpf(radii[s], radii[s + 1], smoothstep(0.0, 1.0, u))
		if last != Vector3.INF:
			long += at.distance_to(last)
		last = at
		if curl > 0.0:
			at += Vector3(cos(t * 15.0 + phase), 0.0, sin(t * 15.0 + phase)) * 0.045 * curl * smoothstep(0.0, 0.2, t)
			rad *= 1.0 + 0.10 * curl * sin(t * 24.0 + phase)
		if plait > 0.0:
			rad *= 0.82 + 0.26 * absf(sin(t * PI * 9.0))
		# O lado achatado acompanha a cabeça: `out` aponta para longe do crânio.
		var out := Vector3(at.x - 0.42, 0.0, at.z)
		out = (out - dir * out.dot(dir)).normalized()
		var side := dir.cross(out).normalized()
		for k in SIDES:
			var ang := TAU * k / (SIDES - 1)
			var way := out * cos(ang) * flat + side * sin(ang)
			v.append((at + way * rad) * unit + shift)
			n.append((out * cos(ang) / maxf(0.3, flat) + side * sin(ang)).normalized())
			uv.append(Vector2(float(k) / (SIDES - 1), long))
			col.append(Color(t, plait, curl, fposmod(phase * 0.137, 1.0)))
	for i in rings:
		for k in SIDES - 1:
			var q := base + i * SIDES + k
			idx.append_array([q, q + 1, q + SIDES, q + 1, q + SIDES + 1, q + SIDES])


func _ball(at: Vector3, rad: float, curl: float) -> void:
	var shift := _fit(at)
	var base := v.size()
	for i in 13:
		var a := PI * i / 12.0
		for k in 19:
			var b := TAU * k / 18.0
			var way := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			var bump := 1.0 + 0.05 * sin(b * 5.0 + a * 4.0) * sin(a) + 0.05 * curl * sin(b * 9.0) * sin(a * 8.0)
			v.append((at + way * rad * bump * Vector3(1.0, 0.86, 1.0)) * unit + shift)
			n.append(way)
			uv.append(Vector2(k / 18.0 * 3.0, i / 12.0 * rad * 2.0))
			col.append(Color(0.5, 0.0, curl, 0.4))
	for i in 12:
		for k in 18:
			var q := base + i * 19 + k
			idx.append_array([q, q + 1, q + 19, q + 1, q + 20, q + 19])
