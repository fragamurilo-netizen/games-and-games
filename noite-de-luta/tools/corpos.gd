extends RefCounted
## Quanto a pele de um atleta entra no corpo do outro, em centímetros, na pose que está na tela.
## Cada parte do corpo vira uma tabela de raios tirada da própria malha em repouso (altura x ângulo em volta do osso).
## Uma amostra dos vértices do outro atleta, já na pose, é levada ao repouso dessa parte e comparada com o raio.
const ROWS := 20
const COLS := 28
## Parte: [ossos da malha, quantos vértices amostrar]. `_l`/`_r` saem do nome do osso.
const PARTS := ["cabeca", "peito", "ventre", "bacia", "braco", "antebraco", "mao", "coxa", "canela", "pe"]
const COUNT := {"cabeca": 110, "peito": 160, "ventre": 90, "bacia": 90, "braco": 50, "antebraco": 60, "mao": 60, "coxa": 90, "canela": 90, "pe": 70}

var body: Human3D
var parts: Array[Dictionary] = []
## Centímetros por unidade da luta, tirados da altura do atleta e da malha em repouso.
var cm := 1.0


static func part_of(bone: int) -> String:
	var side := func(s: int) -> String: return "_l" if s == 0 else "_r"
	if bone == Body3D.B_PELVIS:
		return "bacia"
	if bone == Human3D.B_WAIST:
		return "ventre"
	if bone in [Human3D.B_SPINE, Body3D.B_CHEST]:
		return "peito"
	if bone == Body3D.B_HEAD:
		return "cabeca"
	if bone >= Body3D.B_SIDE and bone < Human3D.B_WAIST:
		var n := bone - Body3D.B_SIDE
		return ["braco", "antebraco", "coxa", "canela", "pe"][n % 5] + side.call(n / 5)
	if bone >= Human3D.B_FTW and bone < Human3D.B_FTW + 2:
		return "antebraco" + side.call(bone - Human3D.B_FTW)
	if bone >= Human3D.B_UTW and bone < Human3D.B_UTW + 2:
		return "braco" + side.call(bone - Human3D.B_UTW)
	if bone >= Human3D.B_HAND and bone < Human3D.B_HAND + 2:
		return "mao" + side.call(bone - Human3D.B_HAND)
	if bone >= Human3D.B_BALL and bone < Human3D.B_BALL + 2:
		return "pe" + side.call(bone - Human3D.B_BALL)
	if bone >= Human3D.B_FING and bone < Human3D.B_FING + 30:
		return "mao" + side.call((bone - Human3D.B_FING) / 15)
	return ""


static func _main(part: String) -> int:
	var s := 1 if part.ends_with("_r") else 0
	match part.get_slice("_", 0):
		"bacia": return Body3D.B_PELVIS
		"ventre": return Human3D.B_WAIST
		"peito": return Body3D.B_CHEST
		"cabeca": return Body3D.B_HEAD
		"braco": return Body3D.side_bone(s, Body3D.P_UARM)
		"antebraco": return Body3D.side_bone(s, Body3D.P_FARM)
		"coxa": return Body3D.side_bone(s, Body3D.P_THIGH)
		"canela": return Body3D.side_bone(s, Body3D.P_SHIN)
		"pe": return Body3D.side_bone(s, Body3D.P_FOOT)
	return Human3D.B_HAND + s


func _init(of: Human3D, height_cm: float) -> void:
	body = of
	var floor_y := INF
	var top_y := -INF
	var groups := {}
	for source: MeshInstance3D in [body.mesh_i, body.head_mesh]:
		var arr := source.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in v.size():
			floor_y = minf(floor_y, v[i].y)
			top_y = maxf(top_y, v[i].y)
			var best := 0
			for k in 4:
				if ws[i * 4 + k] > ws[i * 4 + best]:
					best = k
			var name := part_of(bs[i * 4 + best])
			if name == "":
				continue
			if not groups.has(name):
				groups[name] = []
			groups[name].append([v[i], [bs[i * 4], bs[i * 4 + 1], bs[i * 4 + 2], bs[i * 4 + 3]], [ws[i * 4], ws[i * 4 + 1], ws[i * 4 + 2], ws[i * 4 + 3]]])
	cm = height_cm / (top_y - floor_y)
	for name: String in groups:
		parts.append(_table(name, groups[name]))


func _table(name: String, all: Array) -> Dictionary:
	var kind := name.get_slice("_", 0)
	# Eixo mais comprido da parte; o tronco sempre em pé.
	var mid := Vector3.ZERO
	for q: Array in all:
		mid += q[0]
	mid /= all.size()
	var axis := Vector3.UP
	if kind not in ["cabeca", "peito", "ventre", "bacia"]:
		for n in 12:
			var next := Vector3.ZERO
			for q: Array in all:
				var d: Vector3 = q[0] - mid
				next += d * d.dot(axis)
			axis = next.normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.BACK).normalized()
	var frame := Transform3D(Basis(side, axis, side.cross(axis)), mid)
	var back := frame.affine_inverse()
	var low := INF
	var high := -INF
	var reach := 0.0
	for q: Array in all:
		var p: Vector3 = back * (q[0] as Vector3)
		low = minf(low, p.y)
		high = maxf(high, p.y)
		reach = maxf(reach, p.length())
	var radii := PackedFloat32Array()
	radii.resize(ROWS * COLS)
	for q: Array in all:
		var p: Vector3 = back * (q[0] as Vector3)
		var at := _cell(p, low, high)
		radii[at] = maxf(radii[at], Vector2(p.x, p.z).length())
	# Casas sem vértice pegam a média das vizinhas do mesmo anel.
	for row in ROWS:
		for pass_n in COLS:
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
	# A casca em pontos, para medir a saída mais curta e não só a do raio.
	var shell := PackedVector3Array()
	for row in ROWS:
		for col in COLS:
			var turn := (col + 0.5) / COLS * TAU
			var r := radii[row * COLS + col]
			shell.append(Vector3(cos(turn) * r, lerpf(low, high, (row + 0.5) / ROWS), sin(turn) * r))
	var picked := []
	var step := maxf(1.0, float(all.size()) / float(COUNT[kind]))
	var n := 0.0
	while int(n) < all.size():
		picked.append(all[int(n)])
		n += step
	return {"name": name, "kind": kind, "bone": _main(name), "back": back, "frame": frame, "low": low, "high": high, "reach": reach, "radii": radii, "shell": shell, "points": picked}


static func _cell(p: Vector3, low: float, high: float) -> int:
	var row := clampi(int((p.y - low) / maxf(0.0001, high - low) * ROWS), 0, ROWS - 1)
	var col := posmod(int(floor((atan2(p.z, p.x) / TAU + 1.0) * COLS)), COLS)
	return row * COLS + col


## Pele na pose deste quadro. Chamar uma vez por quadro, antes de `into`.
func pose(root: Transform3D) -> void:
	var now: Array[Transform3D] = []
	var res := body._skin_res
	for b in body.skel.get_bone_count():
		now.append(root * body.skel.get_bone_global_pose(b) * res.get_bind_pose(b))
	for part in parts:
		var out := PackedVector3Array()
		for q: Array in part.points:
			var at := Vector3.ZERO
			for k in 4:
				var w: float = q[2][k]
				if w > 0.0:
					at += (now[q[1][k]] * (q[0] as Vector3)) * w
			out.append(at)
		part.skin = out
		var to := now[part.bone]
		part.rest = (part.back as Transform3D) * to.affine_inverse()
		part.center = to * (part.frame as Transform3D).origin


## [profundidade em cm, parte minha, parte dele, ponto] de cada par que se atravessa.
func into(foe: RefCounted) -> Array:
	var out := []
	for mine in parts:
		for his: Dictionary in foe.parts:
			if (mine.center as Vector3).distance_to(his.center) > float(mine.reach) + float(his.reach):
				continue
			var worst := 0.0
			var spot := Vector3.ZERO
			var rest: Transform3D = his.rest
			for p: Vector3 in mine.skin:
				var q := rest * p
				if q.y <= float(his.low) or q.y >= float(his.high):
					continue
				var deep: float = his.radii[_cell(q, his.low, his.high)] - Vector2(q.x, q.z).length()
				if deep <= worst:
					continue
				for s: Vector3 in his.shell:
					deep = minf(deep, q.distance_to(s))
				if deep > worst:
					worst = deep
					spot = p
			if worst > 0.0:
				out.append([worst * cm, mine.name, his.name, spot])
	return out


## Menor distância em cm entre a pele das partes `kinds` deste atleta e o corpo do outro. Zero: encostou.
func gap(foe: RefCounted, kinds: Array, targets: Array = []) -> float:
	var least := INF
	for mine in parts:
		if mine.kind not in kinds:
			continue
		for his: Dictionary in foe.parts:
			if not targets.is_empty() and his.kind not in targets:
				continue
			var rest: Transform3D = his.rest
			if (mine.center as Vector3).distance_to(his.center) > float(mine.reach) + float(his.reach) + 1.0:
				continue
			for p: Vector3 in mine.skin:
				var q := rest * p
				if q.y > float(his.low) and q.y < float(his.high) and Vector2(q.x, q.z).length() <= float(his.radii[_cell(q, his.low, his.high)]):
					return 0.0
				for s: Vector3 in his.shell:
					least = minf(least, q.distance_squared_to(s))
	return sqrt(least) * cm
