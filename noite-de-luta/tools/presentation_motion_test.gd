extends SceneTree
## godot --headless --script res://tools/presentation_motion_test.gd

var failures := 0
var checks := 0


func _require(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 3:
			push_error(title)


func _walk(stage: FightStage2D, number: int) -> void:
	stage._girl_n = number
	var rig := stage.girl
	rig.dir = -stage._girl_side()
	var last := {}
	var landings := 0
	for frame in 421:
		var t := frame / 60.0
		rig.px = stage._girl_x(t)
		stage._girl_steps(t)
		_require(minf(rig.feet_up.nl, rig.feet_up.fl) < 0.0001, "Apoio perdido")
		for leg in ["nl", "fl"]:
			var x := float(rig.feet[leg])
			var up := float(rig.feet_up[leg]) > 0.0001
			_require(absf(x - rig.px) < 1.55, "Passada longa")
			if not up and last.has(leg):
				if last[leg].up:
					landings += 1
				else:
					_require(absf(x - last[leg].x) < .004, "Sola deslizando")
			if t >= 2.8 and t <= 3.8:
				_require(not up and absf(x) <= .25, "Base instável na marca")
			last[leg] = {"x": x, "up": up}
	_require(landings >= 12 and landings <= 14, "Cadência da caminhada")
	# A posição deve sobreviver a um corte direto para o meio da passada.
	stage._girl_steps(4.13)
	var snapshot := [rig.feet.duplicate(), rig.feet_up.duplicate(), rig.foot_pitch.duplicate()]
	stage._girl_steps(1.77)
	stage._girl_steps(4.13)
	_require(snapshot == [rig.feet, rig.feet_up, rig.foot_pitch], "Passo mudou após corte")


func _initialize() -> void:
	var stage := FightStage2D.new()
	var random := RandomNumberGenerator.new()
	random.seed = 135
	stage.girl = Rig2D.ring_girl(random)
	_walk(stage, 2)
	_walk(stage, 3)
	stage.free()
	var style := {"amp": 21.0, "arm": 16.0, "elbow": 25.0, "torso": 1.0, "head": 0.0}
	AppSettings.reduce_motion = false
	for time in [9.44, 9.86]:
		var tap: Vector2 = Walkout.pose_at(0.0, style, "agitado", time).get("chest_tap", Vector2.ZERO)
		_require(tap == Vector2.ONE, "Batida fora de tempo")
	_require(not Walkout.pose_at(0.0, style, "bandeira", 9.44).has("chest_tap"), "Mastro solto")
	AppSettings.reduce_motion = true
	_require(not Walkout.pose_at(0.0, style, "agitado", 9.44).has("chest_tap"), "Movimento reduzido")
	print("Apresentação — %d verificações, %d falhas" % [checks, failures])
	quit(int(failures > 0))
