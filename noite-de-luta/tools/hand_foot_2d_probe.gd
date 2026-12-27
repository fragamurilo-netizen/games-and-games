extends SceneTree
## godot --headless --script res://tools/hand_foot_2d_probe.gd
## Mede o desenho em unidades da cabeça, sem alterar o solver da luta.

var failures := 0
var poses := 0
var peak_step := 0.0


func _check(ok: bool, why: String) -> void:
	if not ok:
		if failures < 5:
			push_error(why)
		failures += 1


func _hand(index: int, grip: float) -> void:
	var last := PackedVector2Array()
	for step in 101:
		var spread := maxf(step * 0.01, grip * 0.81)
		var fingers := Rig2D._finger_joints(index, spread, grip, true)
		for joint in range(1, 4):
			var length := fingers[joint].distance_to(fingers[joint-1])
			_check(length > 0.038 and length < 0.182, "Falange colapsou ou esticou")
			if not last.is_empty():
				var delta := last[joint].distance_to(fingers[joint])
				peak_step = maxf(peak_step, delta)
				_check(delta < 0.031, "A falange inverteu ao abrir a mão")
		if step == 0 and grip == 0.0:
			_check(fingers[3].x < fingers[1].x, "A ponta não recolheu na guarda")
		if step == 100 and grip == 0.0:
			_check(fingers[3].x > fingers[2].x, "O dedo não estendeu")
		last = fingers
		poses += 1


func _surface(r: Rig2D, height: float, weight: float, pivot: float, effort: float) -> Array:
	var org := Vector2(0.0, -height)
	var axis := Vector2(r.dir, 0.0)
	var shin := Vector2(0.54 * r.dir, -0.84).normalized()
	r.effort = effort
	r._begin()
	r._bare_foot(org, org, axis, shin, 1.0, r.skin, true, 0.0, 1.0 if height == 0.0 else 0.0, pivot, weight)
	return [r._cs.duplicate(), r._ns.duplicate(), r._fr.duplicate()]


func _foot(facing: float) -> void:
	var r := Rig2D.new()
	r.dir = facing
	var relaxed := _surface(r, 0.7, 0.0, 0.0, 0.0)
	var kick := _surface(r, 0.7, 0.0, 0.0, 1.0)
	var raised := Rig2D._foot_surface(relaxed, 0.821, 0.5).y - Rig2D._foot_surface(kick, 0.821, 0.5).y
	_check(raised > 0.039, "A ponta do pé não recolheu no chute")
	_check(Rig2D._foot_surface(relaxed, 0.54, 0.0).is_equal_approx(Rig2D._foot_surface(kick, 0.54, 0.0)), "A bola do pé saiu do alvo")
	for pivot: float in [0.0, 0.5, 1.0]:
		var unloaded := _surface(r, 0.0, 0.0, pivot, 0.0)
		var tip := Rig2D._foot_surface(unloaded, 0.821, 0.5)
		for step in 21:
			var weight := step * 0.05
			var data := _surface(r, 0.0, weight, pivot, 0.0)
			var edge := Rig2D._foot_surface(data, 0.821, 0.5)
			_check((edge.x - tip.x) * facing >= weight * 0.016, "A polpa recuou no apoio")
			for x: float in Rig2D.SOLE_X:
				var base := Rig2D._foot_surface(data, x, 0.0)
				var top := Rig2D._foot_surface(data, x, 1.0)
				_check(base.y <= 0.00001 and top.y < base.y, "A planta atravessou a lona ou o dorso")
			poses += 1


func _initialize() -> void:
	for index in 4:
		for grip in 11:
			_hand(index, grip * 0.1)
	for facing: float in [-1.0, 1.0]:
		_foot(facing)
	print("Mãos e pés 2D · %d poses · variação máxima %.4f U · %d falhas" % [poses, peak_step, failures])
	quit(1 if failures else 0)
