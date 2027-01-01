extends SceneTree
## godot --headless --script res://tools/physique_3d_probe.gd
## Altera uma medida de cada vez sobre o mesmo corpo adulto gerado no jogo.
## Mede o volume antes da pose e o deslocamento da pele no molde, em decímetros.
var _errors := 0
var _checks := 0
var _d: HumanData


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _sample(r: Rig2D) -> PackedVector3Array:
	var p := _d.pos.duplicate()
	HumanShape.sculpt(r, _d, p)
	return p


func _axis(r: Rig2D, name: String, amount: float, landmark: Vector3, direction: Vector3) -> void:
	var a: Dictionary = r.face.anatomy
	var initial: float = a[name]
	a[name] = -amount
	var low := _sample(r)
	a[name] = amount
	var high := _sample(r)
	a[name] = initial
	var n := 0
	var displacement := 0.0
	var fixed := true
	var range_body: Array = _d.info.parts.body
	for id in range(int(range_body[0]), int(range_body[1])):
		var index := _d.rpos[id]
		var q := _d.pos[index]
		if q.y < -7.15 or q.y > 6.4 or absf(q.z) > 4.05:
			fixed = fixed and high[index].is_equal_approx(low[index])
		if q.distance_squared_to(landmark) < 0.28 * 0.28:
			displacement += direction.dot(high[index] - low[index])
			n += 1
	_check(fixed, name + " alterou uma extremidade")
	_check(n > 0 and displacement / n > 0.02, name + " não deslocou o volume no sentido esperado")


func _body(r: Rig2D, muscle: float, fat: float) -> float:
	r.face.muscle = muscle
	r.face.body_fat = fat
	var root3 := Node3D.new()
	var body := Human3D.make(r, root3)
	var waist: int = HumanFit.KEYS.find("waist")
	var widths := HumanFit.widths(_d, body.shape_pos, body.shape_joints, r.height_k)
	var kg := HumanFit.kilos(_d, body.shape_pos, fat, float(r.face.stature_cm))
	_check(absf(kg / float(r.face.weight_kg) - 1.0) < 0.085, "Massa fora da ficha")
	_check(body.cloth_mesh.mesh.get_surface_count() > 0, "Roupa de luta ausente")
	root3.free()
	return widths[waist]


func _initialize() -> void:
	_d = HumanData.get_one()
	var w := GameWorld.new()
	w.rng.seed = 21
	for div: String in ["M77", "F57", "M120", "F61"]:
		var fighter := FighterGenerator.make(w, div, 72.0, 28, false, "BRA")
		var r := Rig2D.from_fighter(w, fighter, 1.0)
		if div in ["M120", "F61"]:
			r.equip_boxer(fighter, div == "F61")
		var before := w.rng.state
		r.face.muscle = 0.76
		r.face.body_fat = 0.12
		_axis(r, "bicep_peak", 0.092, Vector3(0.53, 4.44, 2.33), Vector3.RIGHT)
		_axis(r, "calf_height", 0.082, Vector3(-0.55, -4.54, 1.84), Vector3.LEFT)
		_axis(r, "slope", 0.106, Vector3(0.30, 5.62, 1.43), Vector3.DOWN)
		_axis(r, "waist_height", 0.091, Vector3(0.62, 1.82, 1.45), Vector3.BACK)
		var lean := _body(r, 0.76, 0.12)
		var soft := _body(r, 0.31, 0.34)
		_check(soft > lean, "Distribuição de volume da cintura em " + div)
		_check(is_equal_approx(lean, _body(r, 0.76, 0.12)), "Voltar à ficha inicial não restaurou o corpo")
		_check(w.rng.state == before, "O visual avançou o sorteio da carreira")
		print(div, " · ", "boxe" if r.boxing else "MMA", " · cintura %.3f a %.3f" % [lean, soft])
	print("Físico 3D · %d verificações · %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
