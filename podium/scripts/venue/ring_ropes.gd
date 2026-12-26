extends MultiMeshInstance3D
## Quatro cabos por lado, entre os esticadores de metal. Cada ponto pode
## ceder para fora do ringue e para baixo. As presilhas unem os cabos em
## dois lugares e levam parte do impacto até as cordas vizinhas.
const Bn := preload("res://scripts/athlete/bones.gd")
const SEG := 24
const ROW := SEG + 1
const SIDE := ROW * 4
const STRAPS := [8, 16]
const PARTS := SEG * 4 + 6
const Y0 := 1.30
const STEP := 0.30
const SCREW := 0.32
const RADIUS := 0.020

var _start := PackedVector3Array()
var _out := PackedVector3Array()
var _along := PackedVector3Array()
var _spacing := 0.0
var _awake := PackedFloat32Array([0, 0, 0, 0])
var _vel := PackedVector2Array()
var _touch := PackedFloat32Array()
var offset := PackedVector2Array()
var _rest := PackedVector3Array()



func setup(corners: Array, colors: Array) -> void:
	offset.resize(4 * SIDE)
	_rest.resize(4 * 4 * (SEG / 3) * 2)
	_vel.resize(4 * SIDE)
	_touch.resize(4 * SIDE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.61
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 0
	cyl.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = cyl
	multimesh.instance_count = PARTS * 4
	for s in 4:
		var a := (corners[s] as Vector3) * 0.95
		var b := (corners[(s + 1) % 4] as Vector3) * 0.95
		var d := (b - a).normalized()
		_spacing = (a.distance_to(b) - 2.0 * SCREW) / SEG
		_start.append(a + d * SCREW + Vector3.UP * Y0)
		_along.append(d)
		_out.append(d.cross(Vector3.UP))
		for k in PARTS:
			var c: Color = colors[k / SEG] if k < SEG * 4 else Color.WHITE
			multimesh.set_instance_color(s * PARTS + k, c)
		_draw_side(s)


func point(s: int, row: int, i: int) -> Vector3:
	var u := offset[s * SIDE + row * ROW + i]
	return _start[s] + _along[s] * (i * _spacing) + _out[s] * u.x + Vector3.UP * (STEP * row + u.y)


func _segment(k: int, a: Vector3, b: Vector3, radius: float) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.92 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := Basis(x * radius, y * (a.distance_to(b) + 0.0035), z * radius)
	multimesh.set_instance_transform(k, Transform3D(basis, (a + b) * 0.5))


func _draw_side(s: int) -> void:
	var k := s * PARTS
	for row in 4:
		var a := point(s, row, 0)
		for i in range(1, ROW):
			var b := point(s, row, i)
			_segment(k, a, b, RADIUS)
			k += 1
			a = b
	for i: int in STRAPS:
		for row in 3:
			_segment(k, point(s, row, i), point(s, row + 1, i), 0.018)
			k += 1


## Contato contínuo da silhueta e impulso pontual do golpe. A projeção
## sobre a normal elimina a componente tangencial ao deslizar na corda.
func press(p: Vector3, radius: float, v := Vector3.ZERO) -> void:
	for s in 4:
		var rel := p - _start[s]
		var depth := rel.dot(_out[s]) + radius + RADIUS
		if depth <= 0.0:
			continue
		var x := rel.dot(_along[s]) / _spacing
		var push := maxf(0.0, v.dot(_out[s]))
		for row in 4:
			var dy := rel.y - row * STEP
			if absf(dy) > radius + 0.12:
				continue
			for j in range(maxi(1, floori(x) - 2), mini(SEG, ceili(x) + 3)):
				var dx := (x - j) * _spacing
				var weight := 1.0 - smoothstep(0.0, radius + 0.13, Vector2(dx, dy).length())
				if weight <= 0.0:
					continue
				_awake[s] = 1.8
				var k := s * SIDE + row * ROW + j
				if v == Vector3.ZERO:
					_touch[k] = maxf(_touch[k], minf(depth, 0.26) * weight)
				elif push > 0.0:
					_vel[k] += Vector2(push, -0.28 * push) * weight * smoothstep(0.0, 0.14, depth)


func follow(a: Athlete) -> void:
	if maxf(absf(a.position.x), absf(a.position.z)) < 1.9:
		return
	press(a.bone_pos(Bn.PEITO), 0.26)
	press(a.bone_pos(Bn.RAIZ), 0.22)
	for b: int in [Bn.BRACO_E, Bn.BRACO_D, Bn.ANTEBRACO_E, Bn.ANTEBRACO_D, Bn.CANELA_E, Bn.CANELA_D]:
		press(a.bone_pos(b), 0.115)


func impact(a: Athlete, v: Vector3, high: bool) -> void:
	# A pancada projeta o ombro ou a cintura contra a corda.
	var p := a.bone_pos(Bn.PEITO if high else Bn.RAIZ)
	press(p + v.normalized() * 0.15, 0.32, v)


func advance(dt: float, upload := true) -> void:
	if dt <= 0.0:
		return
	var n := clampi(ceili(dt * 120.0), 1, 12)
	var h := minf(dt / n, 1.0 / 100.0)
	for s in 4:
		if _awake[s] <= 0.0:
			continue
		_awake[s] -= dt
		for sub in n:
			_integrate(s, h)
		for k in range(s * SIDE, (s + 1) * SIDE):
			_touch[k] = 0.0
			if _awake[s] <= 0.0:
				offset[k] = Vector2.ZERO
				_vel[k] = Vector2.ZERO
		if upload:
			_draw_side(s)


func _integrate(s: int, h: float) -> void:
	var damp := exp(-h * 5.9)
	for row in 4:
		for j in range(1, SEG):
			var k := s * SIDE + row * ROW + j
			var u := offset[k]
			var curve := offset[k - 1] + offset[k + 1] - 2.0 * u
			var pull := curve * (1680.0 + row * 190.0) - u * 122.0
			if j in STRAPS:
				if row > 0:
					pull += (offset[k - ROW] - u) * 680.0
				if row < 3:
					pull += (offset[k + ROW] - u) * 680.0
			if _touch[k] > u.x and _touch[k] > 0.0:
				pull += Vector2(1.0, -0.18) * (_touch[k] - u.x) * 4900.0
			_vel[k] = (_vel[k] + pull * h) * damp
	for k in range(s * SIDE, (s + 1) * SIDE):
		offset[k] = (offset[k] + _vel[k] * h).limit_length(0.28)


## Cada nó tem dois graus de liberdade. Três deslocamentos cabem em dois
## vetores, mantendo a interpolação linear, inclusive ao cruzar o repouso.
func snapshot() -> PackedVector3Array:
	if _awake[0] <= 0 and _awake[1] <= 0 and _awake[2] <= 0 and _awake[3] <= 0:
		return _rest
	var out := _rest.duplicate()
	var idx := 0
	for base in range(0, offset.size(), ROW):
		for k in range(base + 1, base + ROW, 3):
			var a := offset[k]
			var b := offset[k + 1]
			var c := offset[k + 2]
			out[idx] = Vector3(a.x, a.y, b.x)
			out[idx + 1] = Vector3(b.y, c.x, c.y)
			idx += 2
	return out


func display(samples: PackedVector3Array) -> void:
	if samples.size() != _rest.size() or samples.is_empty():
		return
	var live := offset
	offset = PackedVector2Array()
	offset.resize(live.size())
	var idx := 0
	for base in range(0, offset.size(), ROW):
		for k in range(base + 1, base + ROW, 3):
			var a := samples[idx]
			var b := samples[idx + 1]
			offset[k] = Vector2(a.x, a.y)
			offset[k + 1] = Vector2(a.z, b.x)
			offset[k + 2] = Vector2(b.y, b.z)
			idx += 2
	for s in 4:
		_draw_side(s)
	offset = live
