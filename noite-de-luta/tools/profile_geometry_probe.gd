extends SceneTree
## godot --headless --path . --script res://tools/profile_geometry_probe.gd

var failures := 0


func _check(valid: bool, label: String, index: int) -> void:
	if not valid:
		failures += 1
		if failures < 5:
			push_error("%s (perfil %d)" % [label, index])


func _initialize() -> void:
	var unique := {}
	for i in 128:
		var rig := Rig2D.new()
		rig.fem = i % 2 == 1
		rig.dir = -1.0 if i % 4 < 2 else 1.0
		rig.face = FaceGen.features(7382 + i, i % 8, 19 + i % 35, {"fem":rig.fem, "bd":0,"hs":1})
		rig._read_face()
		rig._prep_head_shapes()
		var hp := rig._hp
		unique[hash(hp)] = true
		var contour := Rig2D._profile_curve(hp)
		_check(not Geometry2D.triangulate_polygon(contour).is_empty(), "Contorno inválido", i)
		_check(not Geometry2D.triangulate_polygon(rig._jaw_mesh(contour, 1.0)).is_empty(), "Mandíbula aberta inválida", i)
		_check(hp[7].x > maxf(hp[9].x, hp[13].x), "Ponta do nariz recuada", i)
		for j in range(5, 15):
			_check(hp[j].y < hp[j-1].y, "Marcos faciais invertidos", i)
		var eye := rig._eye_pts
		_check(eye.size() == rig._eye_cols.size() and eye.size() == rig._eye_lash.size() * 2, "Pálpebra incompleta", i)
		for j in range(0, eye.size(), 2):
			_check(eye[j].y >= eye[j+1].y and (j == 0 or eye[j].x > eye[j-2].x), "Pálpebra invertida", i)
		_check(rig._socket_center.x + eye[-1].x < hp[5].x, "Olho fora do perfil", i)
	_check(unique.size() == 128, "Contornos repetidos", -1)
	print("Perfis distintos %d/128, falhas %d" % [unique.size(),failures])
	quit(0 if failures == 0 else 1)
