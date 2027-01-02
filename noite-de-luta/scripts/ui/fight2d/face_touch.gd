extends RefCounted
## O rosto de um atleta medido na própria malha (4.63). O molde diz que ponto da pele é aquele; a malha diz onde ele ficou
## naquele rosto. Assim a ferramenta do cutman encosta na pele e o anel cai em cima da ferida em qualquer atleta.
## `at.x` vai de -1 (direita da pessoa) a 1 (esquerda dela) e `at.y` de -1 (queixo) a 1 (testa).
const P := preload("res://scripts/ui/fight2d/tv_scene_3d.gd").P
const Look := preload("res://scripts/ui/fight2d/tv_scene_3d.gd").Look
const COLS := 15
const ROWS := 15
## Do molde para o rosto: meio do rosto na altura do nariz.
const MID := 7.21
const TALL := 1.07
const WIDE := 1.10
const REACH := 1.25

## Para a frente, para cima e para a direita da pessoa, a partir do centro da cabeça.
var _net := PackedVector3Array()
var body: RefCounted


func _init(shown: RefCounted) -> void:
	body = shown
	var mesh: Mesh = body.head_mesh.mesh
	var arr := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var mold: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var skin: Skin = body.head_mesh.skin
	var rest := Transform3D.IDENTITY
	for n in skin.get_bind_count():
		if skin.get_bind_bone(n) == Body3D.B_HEAD:
			rest = skin.get_bind_pose(n)
	var size: Vector3 = body._world[Body3D.B_HEAD].basis.get_scale()
	var mass := PackedFloat32Array()
	_net.resize(COLS * ROWS)
	mass.resize(COLS * ROWS)
	var around := ceili(REACH)
	for i in pts.size():
		var deep := mold[i * 4]
		if deep < 0.35:
			continue
		var x := (1.0 - mold[i * 4 + 2] * WIDE) * 0.5 * (COLS - 1)
		var y := (1.0 + (mold[i * 4 + 1] - MID) * TALL) * 0.5 * (ROWS - 1)
		if x < -REACH or y < -REACH or x > COLS - 1 + REACH or y > ROWS - 1 + REACH:
			continue
		var here := rest * pts[i] * size
		for gy in range(maxi(0, roundi(y) - around), mini(ROWS, roundi(y) + around + 1)):
			for gx in range(maxi(0, roundi(x) - around), mini(COLS, roundi(x) + around + 1)):
				var far := Vector2(x - gx, y - gy).length_squared() / (REACH * REACH)
				if far >= 1.0:
					continue
				# Na ponta do nariz e no lábio a pele da frente vale mais que a dobra de trás.
				var w := (1.0 - far) * (1.0 - far) * deep * deep
				_net[gy * COLS + gx] += here * w
				mass[gy * COLS + gx] += w
	for n in _net.size():
		if mass[n] > 0.0:
			_net[n] /= mass[n]
	# Onde a malha não chega, vale a pele vizinha.
	for lap in COLS:
		var gaps := 0
		for n in _net.size():
			if mass[n] > 0.0:
				continue
			gaps += 1
			for m: int in [n - 1, n + 1, n - COLS, n + COLS]:
				if m >= 0 and m < _net.size() and mass[m] > 0.0 and absi(m % COLS - n % COLS) <= 1:
					_net[n] = _net[m]
					mass[n] = 1e-6
					break
		if gaps == 0:
			break


func _local(at: Vector2) -> Vector3:
	var x := clampf((at.x + 1.0) * 0.5 * (COLS - 1), 0.0, COLS - 1.001)
	var y := clampf((at.y + 1.0) * 0.5 * (ROWS - 1), 0.0, ROWS - 1.001)
	var n := int(y) * COLS + int(x)
	var fx := x - int(x)
	return _net[n].lerp(_net[n + 1], fx).lerp(_net[n + COLS].lerp(_net[n + COLS + 1], fx), y - int(y))


## O ponto da pele, no mundo.
func at(look: Look, where: Vector2) -> Vector3:
	var q := _local(where)
	var side := look.eyes.cross(look.crown).normalized()
	return look.p[P.HEAD] + look.eyes * q.x + side.cross(look.eyes).normalized() * q.y + side * q.z


## Para fora da pele naquele ponto.
func out(look: Look, where: Vector2) -> Vector3:
	const STEP := 0.16
	var across := at(look, where + Vector2(STEP, 0)) - at(look, where - Vector2(STEP, 0))
	var up := at(look, where + Vector2(0, STEP)) - at(look, where - Vector2(0, STEP))
	var n := up.cross(across).normalized()
	return n if n.dot(look.eyes) > 0.0 else -n
