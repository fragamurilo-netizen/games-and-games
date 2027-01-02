extends RefCounted
## A pele de um atleta, medida na malha dele em repouso: para cada parte do corpo, o raio em cada altura e em cada lado do
## osso. Com ela um golpe para onde a pele começa, e não dentro do corpo nem a um palmo dele.
const ROWS := 16
const COLS := 24


## Uma parte do corpo, com o eixo dela em pé (y).
class Part extends RefCounted:
	var bone := 0
	var back := Transform3D.IDENTITY
	var low := 0.0
	var high := 0.0
	var radii := PackedFloat32Array()

	func _init(of: int, points: PackedVector3Array, from: Vector3, to: Vector3) -> void:
		bone = of
		var up := (to - from).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
		back = Transform3D(Basis(side, up, side.cross(up)), from).affine_inverse()
		low = INF
		high = -INF
		var here := PackedVector3Array()
		for p in points:
			var q := back * p
			here.append(q)
			low = minf(low, q.y)
			high = maxf(high, q.y)
		radii.resize(ROWS * COLS)
		var sum := PackedFloat32Array()
		var count := PackedFloat32Array()
		sum.resize(ROWS * COLS)
		count.resize(ROWS * COLS)
		for q in here:
			var row := clampi(int((q.y - low) / maxf(0.0001, high - low) * ROWS), 0, ROWS - 1)
			var col := posmod(int(floor((atan2(q.z, q.x) / TAU + 1.0) * COLS)), COLS)
			var far := Vector2(q.x, q.z).length()
			radii[row * COLS + col] = maxf(radii[row * COLS + col], far)
			sum[row * COLS + col] += far
			count[row * COLS + col] += 1.0
		# Entre o ponto mais alto da casa e a média dela: um músculo não engorda o lado vizinho.
		for n in radii.size():
			if count[n] > 0.0:
				radii[n] = lerpf(radii[n], sum[n] / count[n], 0.6)
		# Casa sem ponto pega a média das vizinhas do mesmo anel; anel sem ponto nenhum, a do anel ao lado.
		for row in ROWS:
			for turn in COLS:
				var holes := false
				for col in COLS:
					if radii[row * COLS + col] == 0.0:
						var l := radii[row * COLS + (col + COLS - 1) % COLS]
						var r := radii[row * COLS + (col + 1) % COLS]
						if l > 0.0 or r > 0.0:
							radii[row * COLS + col] = (l + r) / (float(l > 0.0) + float(r > 0.0))
						else:
							holes = true
				if not holes:
					break
		for row in range(1, ROWS):
			for col in COLS:
				if radii[row * COLS + col] == 0.0:
					radii[row * COLS + col] = radii[(row - 1) * COLS + col]

	## O raio da pele na altura e no lado do ponto `q`, sem degrau de uma casa para a outra.
	func radius(q: Vector3) -> float:
		var y := clampf((q.y - low) / (high - low) * ROWS - 0.5, 0.0, ROWS - 1.001)
		var x := (atan2(q.z, q.x) / TAU + 1.0) * COLS - 0.5
		var row := int(y)
		var col := int(floorf(x))
		var fx := x - col
		col = col % COLS
		var next := (col + 1) % COLS
		var fy := y - row
		var a := row * COLS
		var b := a + COLS
		return lerpf(lerpf(radii[a + col], radii[a + next], fx), lerpf(radii[b + col], radii[b + next], fx), fy)

	## Quanto uma bola de raio `r` em `q` precisa andar por `a` (os dois no eixo da parte) para só encostar na pele. Negativo é
	## o vão que ainda falta do outro lado; menos infinito quando o caminho dela não passa por esta parte.
	func clear(q: Vector3, r: float, a: Vector3) -> float:
		var flat := a.x * a.x + a.z * a.z
		if flat < 0.0001:
			return -INF
		var half := q.x * a.x + q.z * a.z
		var far := q.x * q.x + q.z * q.z
		var go := 0.0
		for n in 4:
			var at := q + a * go
			if at.y < low - r * 0.6 or at.y > high + r * 0.6:
				return -INF if n == 0 else go
			var room := radius(at) + r
			var root := half * half - flat * (far - room * room)
			if root <= 0.0:
				return -INF
			var to := (sqrt(root) - half) / flat
			if absf(to - go) < 0.002:
				return to
			go = to
		return go


var _parts := {}


## `groups` é osso -> pontos da malha em repouso (os membros são os do lado 0).
func _init(body: Human3D, groups: Dictionary) -> void:
	var j := body.joint_pos
	var bars := {
		Body3D.side_bone(0, Body3D.P_THIGH): [j["l-upper-leg"], j["l-knee"]], Body3D.side_bone(0, Body3D.P_SHIN): [j["l-knee"], j["l-ankle"]],
		Body3D.side_bone(0, Body3D.P_UARM): [j["l-shoulder"], j["l-elbow"]], Body3D.side_bone(0, Body3D.P_FARM): [j["l-elbow"], j["l-hand"]]}
	for bone: int in groups:
		var points: PackedVector3Array = groups[bone]
		if points.size() < 12:
			continue
		if bars.has(bone):
			_parts[bone] = Part.new(bone, points, bars[bone][0], bars[bone][1])
			continue
		var mid := Vector3.ZERO
		for p in points:
			mid += p
		mid /= points.size()
		_parts[bone] = Part.new(bone, points, mid, mid + Vector3.UP)


## A parte do osso `bone` e a transformação do mundo para o eixo dela, com o atleta `f` como está agora. O lado esquerdo usa a
## medida do direito, espelhada.
func at(f: Dictionary, bone: int) -> Array:
	var twin := bone
	if bone >= Body3D.B_SIDE + 5 and bone < Body3D.B_SIDE + 10:
		twin = bone - 5
	var part: Part = _parts.get(twin)
	if part == null:
		return []
	var here := ((f.root as Node3D).transform * (f.body as Human3D).block(bone)).affine_inverse()
	if twin != bone:
		here = Transform3D(Basis.from_scale(Vector3(1, 1, -1)), Vector3.ZERO) * here
	return [part, part.back * here]
