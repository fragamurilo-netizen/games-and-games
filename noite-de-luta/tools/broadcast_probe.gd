extends SceneTree
## Exercita o enquadramento de uma mesma dupla nos dois sentidos de
## circulação. A base da projeção é a interseção do atleta com a lona.
var errors := 0
var samples := 0


func _check(ok: bool, issue: String) -> void:
	if not ok:
		errors += 1
		if errors <= 12:
			printerr(issue)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := GameWorld.new()
	world.rng.seed = 7
	var a := FighterGenerator.make(world, "M77", 77, 26, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 77, 26, false, "GEO")
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	stage.custom_minimum_size = Vector2.ZERO
	stage.set_process(false)
	root.add_child(stage)
	stage.set_process(false)
	var prior := AppSettings.reduce_motion
	AppSettings.reduce_motion = false
	var seen := {}
	for dims: Vector2 in [Vector2(888,600), Vector2(390,360), Vector2(600,380)]:
		stage.size = dims
		for side in 2:
			var direction := 1.0 if side == 0 else -1.0
			stage.st.merge({"move":"cortar", "space":0.21 * direction, "lane":0.84 * direction, "angle":0.36, "dist":1, "mover":side}, true)
			stage._plan_len = 600.0
			for step in 150:
				stage._process(1.0 / 60.0)
			_check(absf(stage.rigs[side].pose.orbit) < absf(stage.rigs[1 - side].pose.orbit), "Os dois percorreram o mesmo arco")
			for plan in 4:
				stage._plan = plan
				stage._camera(0.0, true)
				stage._frame_setup()
				seen[stage._lens_distance] = true
				for i in 2:
					var rig: Rig2D = stage.rigs[i]
					var proj := stage._project_athlete(rig, stage._origin_x())
					var mat := Vector2(rig.px, -float(rig.pose.orbit)).rotated(-stage._azimuth)
					var base := stage._proj(mat.x, 0.0, mat.y)
					var joint := rig.joints(proj.x, proj.y, proj.z)
					var lens := Vector3(stage._cam, stage._lens_height, stage._lens_distance)
					var ground := Vector2(proj.x + rig.px * proj.z, proj.y)
					_check(ground.distance_to(base) < 0.002, "Escalas da lona e do corpo divergiram")
					rig.project_feet(joint, proj.x, proj.z, lens)
					var tip: Vector2 = joint.na_wr
					rig._project_guard(joint, proj.x, proj.z, lens)
					_check(tip.distance_to(joint.na_wr) > 0.001, "Guarda sem perspectiva")
					for key: String in ["nl_toe", "fl_toe", "head", "na_wr", "fa_wr"]:
						var pixel := stage._vo + Vector2(joint[key]) * stage._vzd
						_check(Rect2(Vector2.ZERO, dims).has_point(pixel), "%s fora do plano %d em %s, ponto %s" % [key,plan,dims,pixel])
						samples += 1
	_check(seen.size() == 4, "As lentes perderam a diferença de perspectiva")
	var r: Rig2D = stage.rigs[0]
	r.pose.orbit = 0.0
	var j := r.joints(230.0, 500.0, 45.0)
	var unchanged := j.duplicate()
	r._project_guard(j,230.0,45.0,Vector3(2.1, 6.15, 22.8))
	_check(j == unchanged, "A projeção deslocou o punho no plano de contato")
	AppSettings.reduce_motion = true
	stage._camera(0.0, true)
	_check(is_equal_approx(stage._lens_distance, FightStage2D.CAM_D) and is_zero_approx(stage._lens_focus) and stage._handheld() == Vector2.ZERO, "Movimento reduzido")
	AppSettings.reduce_motion = prior
	stage.free()
	print("Câmeras · %d lentes · %d pontos · falhas %d" % [seen.size(), samples, errors])
	quit(1 if errors > 0 else 0)
