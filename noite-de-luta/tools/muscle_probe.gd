extends SceneTree
## Exercita o desenho da pele com o esqueleto imobilizado em cada pose.
## godot --headless --path . --script res://tools/muscle_probe.gd

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _measure(r: Rig2D, j: Dictionary, load_k: float) -> PackedFloat32Array:
	r.effort = load_k
	r.guard_load = load_k
	r._parts.clear()
	r._ol = 1.0
	r._arm(j, "na", r.skin, 1.0, j.U)
	var flexor := r._at(0.68, 1.0).distance_to(r._at(0.68, 0.0))
	var extensor := r._at(0.72, -1.0).distance_to(r._at(0.72, 0.0))
	var wrist := r._at(2.51, -1.0).distance_to(r._at(2.51, 1.0))
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	var quad := r._at(1.14, 1.0).distance_to(r._at(1.14, 0.0))
	var axis := ((j.neck as Vector2) - (j.hip as Vector2)).normalized()
	r._torso(j, r.skin, axis, Vector2(-axis.y, axis.x) * r.dir, 0.2, j.U)
	var chest := r._at(1.85, 1.0).distance_to(r._at(1.85, -1.0))
	r._ol = 0.0
	r._arm(j, "na", r.skin, 1.0, j.U)
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	r._torso(j, r.skin, axis, Vector2(-axis.y, axis.x) * r.dir, 0.2, j.U)
	var valid := r._mp.size() % 2 == 0 and r._mp.size() == r._mu.size() and r._mp.size() == r._mc.size()
	for point in r._mp:
		valid = valid and point.is_finite()
	_check(valid, "malha de musculatura inválida")
	r._mp.clear()
	r._mu.clear()
	r._mc.clear()
	return PackedFloat32Array([flexor, extensor, wrist, quad, chest])


func _run() -> void:
	var world := GameWorld.new()
	world.rng.seed = 27032
	var count := 0
	for category: String in ["M61", "M77", "M120", "F52", "F61"]:
		var athlete := FighterGenerator.make(world, category, 78.0, 27, false, "BRA")
		var stored := JSON.stringify(athlete.look)
		var rng := world.rng.state
		for facing: float in [1.0, -1.0]:
			var rig := Rig2D.from_fighter(world, athlete, facing)
			rig._prep()
			rig._ink_ready()
			for angle: int in [4, 41, 83, 111, 127]:
				rig.pose.merge({"na_s":66.0, "na_e":float(angle), "nl_k":31.0, "tw":15.0},true)
				var j := rig.joints(123.0, 389.0, 48.0)
				var rest := _measure(rig,j,0.0)
				var firm := _measure(rig,j,1.0)
				if angle > 90:
					_check(firm[0] > rest[0], "bíceps sem resposta na guarda")
				if angle < 10:
					_check(firm[1] > rest[1], "tríceps sem resposta na extensão")
				_check(is_equal_approx(firm[2],rest[2]), "contração chegou à articulação do punho")
				_check(firm[3] > rest[3], "quadríceps insensível à carga")
				_check(firm[4] > rest[4], "parede torácica insensível à carga")
				count += 2
		_check(stored == JSON.stringify(athlete.look) and world.rng.state == rng, "desenho alterou a carreira")
	print("Musculatura · %d poses, %d falhas" % [count, failures])
	quit(1 if failures else 0)
