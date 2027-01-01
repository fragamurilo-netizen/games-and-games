extends SceneTree
## godot --headless --script res://tools/torax_3d_probe.gd
## Mede a dobra entre triângulos vizinhos da base do peitoral masculino
## em três poses. Usa os quatro pesos da pele antes do relevo do shader.
## Na 4.50 havia faces dobradas sobre si mesmas sob o peitoral.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var _edges := []
var _angles := PackedFloat32Array()
var _errors := 0


func _pairs(d: HumanData) -> void:
	var edge := {}
	var tri: PackedInt32Array = d.tris.body
	for k in range(0, tri.size(), 3):
		var face := Vector3i(d.rpos[tri[k]], d.rpos[tri[k + 1]], d.rpos[tri[k + 2]])
		var q := (d.pos[face.x] + d.pos[face.y] + d.pos[face.z]) / 3.0
		if q.x < 0.95 or absf(q.z) > 1.12 or q.y < 3.22 or q.y > 4.17:
			continue
		for j in 3:
			var key := Vector2i(face[j], face[(j + 1) % 3])
			var reverse := Vector2i(key.y, key.x)
			if edge.has(reverse):
				_edges.append([key.x, key.y, face[(j + 2) % 3], edge[reverse]])
			edge[key] = face[(j + 2) % 3]


func _measure(b: Human3D) -> void:
	var bones: Array[Transform3D] = []
	for id in b.skel.get_bone_count():
		bones.append(b.skel.get_bone_pose(id) * b._inv[id])
	var pos := {}
	for line: Array in _edges:
		for v: int in line:
			if pos.has(v):
				continue
			var p := Vector3.ZERO
			for k in range(4 * v, 4 * v + 4):
				p += (bones[Human3D._skin_bones[k]] * b.shape_pos[v]) * Human3D._skin_weights[k]
			pos[v] = p
		var start: Vector3 = pos[line[0]]
		var along: Vector3 = pos[line[1]] - start
		var a := along.cross(pos[line[2]] - start)
		var c := along.cross(start - pos[line[3]])
		if not a.is_finite() or not c.is_finite() or a.length_squared() * c.length_squared() == 0.0:
			_errors += 1
			continue
		_angles.append(rad_to_deg(a.angle_to(c)))


func _exercise(b: Human3D, r: Rig2D) -> void:
	Studio._stand(b, r)
	_measure(b)
	for extension: float in [0.0, 1.0]:
		for s in 2:
			var arm := Body3D.side_bone(s, Body3D.P_UARM)
			var side := 1.0 if s == 0 else -1.0
			var center: Vector3 = b._limb[arm][0]
			var shoulder := center + Vector3(0.12, 0.08, 0.0) * extension
			var tilt := lerpf(0.48, 1.57, extension)
			var elbow := shoulder + Vector3(sin(tilt), -cos(tilt), side * 0.15).normalized() * r.upper_arm
			var wrist := elbow + Vector3(0.44 + extension, 1.0 - extension, -side * 0.09).normalized() * r.forearm
			b.pose_limb(arm, shoulder, elbow, Vector3(0.74, 1.0, side * 0.30))
			b.pose_limb(arm + 1, elbow, wrist, Vector3(0.50, 1.0, 0.10))
		b.settle(Vector3.INF, Vector3(25.0, 6.0, 0.0))
		_measure(b)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 11
	_pairs(HumanData.get_one())
	var n := 0
	for div: String in ["M84", "M57", "M61", "M66", "M70", "M77", "M93", "M120"]:
		for place: String in ["BRA", "USA"]:
			var f := FighterGenerator.make(w, div, 78.0, 28, false, place)
			var r := Studio._studio_rig(w, f)
			var holder := Node3D.new()
			_exercise(Human3D.make(r, holder), r)
			holder.free()
			n += 1
	if _edges.is_empty() or _angles.size() != _edges.size() * n * 3:
		push_error("Amostra do tórax incompleta")
		quit(1)
		return
	_angles.sort()
	var p95 := _angles[int(0.95 * _angles.size())]
	var high := _angles[-1]
	var folds := 0
	for angle in _angles:
		folds += int(angle > 90.0)
	print("Peitoral · %d atletas · 3 poses · %d arestas por pose · P95 %.2f° · pico %.2f° · %d acima de 90°" % [
		n, _edges.size(), p95, high, folds])
	quit(int(_errors > 0 or p95 > 25.0 or folds > 0))
