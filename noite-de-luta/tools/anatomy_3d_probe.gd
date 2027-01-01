extends SceneTree
## godot --headless --path . --script res://tools/anatomy_3d_probe.gd
## Confere a malha, os pesos das juntas e a ficha de 32 atletas adultos fictícios.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const DIVS := ["M77", "F57", "M61", "M70", "M120", "M93", "F61", "F52"]
var errors := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		errors += 1


func _weights(body: Human3D) -> void:
	var used := {}
	var count := body.skel.get_bone_count()
	for part: MeshInstance3D in [body.mesh_i, body.cloth_mesh]:
		var arr := part.mesh.surface_get_arrays(0)
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		_check(bs.size() == vertices.size() * 4 and ws.size() == bs.size(), "Quatro pesos por vértice")
		var valid := true
		for i in range(0, ws.size(), 4):
			var total := 0.0
			for k in 4:
				var bone := bs[i + k]
				var weight := ws[i + k]
				valid = valid and weight >= 0.0 and bone >= 0 and bone < count
				if weight > 0.0:
					used[bone] = true
				total += weight
			valid = valid and absf(total - 1.0) < 0.0002
		_check(valid, "Pesos da pele e do tecido")
	for name: String in Human3D.HINGES:
		_check(used.has(body.skel.find_bone(name)), "Junta sem vértices " + name)


func _bend(body: Human3D, rig: Rig2D) -> void:
	Studio._stand(body, rig)
	for angle: float in [0.10, 1.35, 2.42]:
		for side in 2:
			var upper := Body3D.side_bone(side, Body3D.P_UARM)
			var thigh := Body3D.side_bone(side, Body3D.P_THIGH)
			var elbow: Vector3 = body._limb[upper][1]
			var knee: Vector3 = body._limb[thigh][1]
			var wrist := elbow + Vector3(sin(angle), -cos(angle), 0) * rig.forearm
			var ankle := knee + Vector3(-sin(angle), -cos(angle), 0) * rig.shin_length
			body.pose_limb(upper + 1, elbow, wrist, Vector3(0.5, 1, 0.1))
			body.pose_limb(thigh + 1, knee, ankle, Vector3(0.5, 1, 0.1))
			body.pose_limb(thigh + 2, ankle, ankle + Vector3.RIGHT * 0.55, Vector3.UP)
			body.pose_hand(side, Vector3.BACK.rotated(Vector3.UP, angle), 0.14)
		body.settle(Vector3.INF, Vector3(25.0, 6.0, 0.0))
		for name: String in Human3D.HINGES:
			var bone := body.skel.find_bone(name)
			var transform := body.skel.get_bone_pose(bone)
			var det := transform.basis.determinant()
			_check(transform.is_finite() and det > 0.05 and det < 4.0, "Flexão inválida em " + name)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 21
	var d := HumanData.get_one()
	var mass := 0.0
	var worst := 0.0
	var arm := 0.0
	var calf := 0.0
	var ratio := 0.0
	var count := 0
	for cycle in 4:
		for div: String in DIVS:
			var athlete := FighterGenerator.make(w, div, 72.0, 28, false, "BRA")
			var r := Rig2D.from_fighter(w, athlete, 1.0)
			var holder := Node3D.new()
			var b := Human3D.make(r, holder)
			if count == 0:
				_weights(b)
			_bend(b, r)
			var kg := HumanFit.kilos(d, b.shape_pos, float(r.face.body_fat), float(athlete.height_cm))
			var delta := absf(kg / float(r.face.weight_kg) - 1.0)
			mass += delta
			worst = maxf(worst, delta)
			var got := HumanFit.widths(d, b.shape_pos, b.shape_joints, b.H)
			var goal := HumanFit.targets(r)
			var u := HumanFit.KEYS.find("arm")
			var v := HumanFit.KEYS.find("calf")
			arm += absf(got[u] / goal[u] - 1.0)
			calf += absf(got[v] / goal[v] - 1.0)
			ratio = maxf(ratio, got[HumanFit.KEYS.find("forearm")] / got[u])
			count += 1
			holder.free()
	_check(ratio < 1.0, "Antebraço mais volumoso que o braço")
	_check(mass / count < 0.025 and worst < 0.09, "Volume incompatível com o peso da ficha")
	_check(arm / count < 0.04 and calf / count < 0.04, "Raio dos membros fora da ficha")
	print("Anatomia 3D · %d atletas · erros médios de massa %.2f%% (pior %.2f%%), braço %.2f%% e panturrilha %.2f%% · razão máxima antebraço/braço %.3f · %d falhas" % [
		count, mass * 100.0 / count, worst * 100.0, arm * 100.0 / count, calf * 100.0 / count, ratio, errors])
	quit(int(errors > 0))
