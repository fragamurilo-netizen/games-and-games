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
	var noses := {}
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
		noses[roundi(hp[7].x * 1000)] = true
		_check(hp[7].x - hp[8].x >= 0.097, "Ponta sem espaço para a narina", i)
		# Evita encurtar o terço médio e deslocar a boca para cima do queixo.
		var height := rig._socket_center.y - hp[14].y
		var subnasal := (rig._socket_center.y - hp[8].y) / height
		var lip := (rig._socket_center.y - hp[10].y) / height
		_check(subnasal >= 0.315 and subnasal <= 0.49, "Base do nariz fora de altura", i)
		_check(lip >= 0.514 and lip <= 0.696, "Altura da boca desproporcional", i)
		_check(hp[8].y - hp[9].y >= 0.09, "Filtro comprimido", i)
		_check(absf(hp[11].x - hp[13].x) < 0.071, "Queixo desalinhado do lábio inferior", i)
		for j in range(5, 15):
			_check(hp[j].y < hp[j-1].y, "Marcos faciais invertidos", i)
		var eye := rig._eye_pts
		_check(eye.size() == rig._eye_cols.size() and eye.size() == rig._eye_lash.size() * 2, "Pálpebra incompleta", i)
		for j in range(0, eye.size(), 2):
			_check(eye[j].y >= eye[j+1].y and (j == 0 or eye[j].x > eye[j-2].x), "Pálpebra invertida", i)
		_check(rig._socket_center.x + eye[-1].x < hp[5].x, "Olho fora do perfil", i)
		_check(rig._eye_iris.z > 0 and rig._eye_iris.x + 0.005 < eye[-4].x, "Íris fora da córnea", i)
		var gaze := inverse_lerp(eye[0].x, eye[-4].x, rig._eye_iris.x)
		_check(gaze > 0.56 and gaze < 0.84, "Íris encostada no canto do olho", i)
		_check(rig._lip_corner(1.0).x < hp[10].x - 0.12, "Boca sem comissura", i)
		if i < 16:
			rig._prepare_face_planes(contour)
			var patch := rig._facial_patch
			var rim := rig._jaw_rim
			_check(rim.size() > 2 and rig._jaw_tint.size() == rim.size(), "Sombra da mandíbula sem borda", i)
			_check(patch.size() == rig._facial_shade.size(), "Cores da face incompletas", i)
			for opening in [0.41, 1.0]:
				var moved := rig._jaw_mesh(patch, opening, rig._facial_hinge)
				_check(moved != patch and moved == rig._jaw_mesh(patch, opening), "Sombra não acompanha a fala", i)
				var opened := rig._jaw_mesh(contour, opening)
				var shifted_rim := rig._jaw_mesh(rim, opening)
				for j in range(0, rim.size(), 2):
					_check(opened.has(shifted_rim[j]), "Borda solta do queixo", i)
	_check(noses.size() > 35, "Pouca variação na projeção do nariz", -1)
	_check(unique.size() == 128, "Contornos repetidos", -1)
	print("Perfis distintos %d/128, falhas %d" % [unique.size(),failures])
	quit(0 if failures == 0 else 1)
