extends SceneTree
## godot --headless --path . --script res://tools/ragdoll_probe.gd
const Body := preload("res://scripts/ui/fight2d/fall_dynamics.gd")
var failures := 0
var cases := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 4:
			push_error(what)
		failures += 1


func _run(kind: int, direction: float, wall: bool, hz: int, heavy: bool) -> Dictionary:
	var rig := Rig2D.new()
	rig.dir = direction
	rig.height_k = 1.08 if heavy else 0.94
	rig.inertia = 1.16 if heavy else 0.88
	rig.px = (13.7 if kind == 1 else -13.7) * direction if wall else 0.0
	rig.pose = Rig2D.GUARDS["thai" if heavy else "mma"].duplicate()
	rig.reset_feet()
	var body := Body.new()
	body.start(rig, {"base_loss":0.21, "impulse":1.2}, kind, 1.36, 0.72, -0.75 * direction, 15.0, 0.53)
	var peak := 0.0
	var prev_rot := 0.0
	var midway := {}
	var frame := {}
	var rate := float(hz)
	for frame_id in range(1, hz * 3 / 2 + 1):
		frame = body.sample(float(frame_id) / rate)
		if frame_id == hz / 2:
			midway = frame.duplicate()
		_check(is_finite(frame.x) and absf(rig.px + frame.x * direction) < 15.0, "Quadril fora da grade")
		_check(absf(float(frame.rot) - prev_rot) <= 840.0 / rate, "Tronco invertido")
		prev_rot = frame.rot
		peak = maxf(peak, float(frame.y))
		_check(frame.y >= 0.0 and frame.y <= 0.09, "Repique vertical")
		for k in ["na_e","fa_e","nl_k","fl_k"]:
			_check(frame[k] >= 0.0 and frame[k] < 145.0, "Dobrou ao contrário " + k)
		for j in body.joints.size():
			var p: Vector2 = body.joints[j]
			_check(p.is_finite() and p.y <= -body.radius[j] + 0.001 and p.x >= body.low - 0.001 and p.x <= body.high + 0.001, "Penetração na lona ou grade")
	_check(body.contact >= 0.25 and body.contact < 1.3 and peak > 0.0, "Contato com o solo")
	_check(not wall or body.wall, "A grade não absorveu a queda")
	_check(body.hits.size() >= 1 and body.hits.size() <= 3, "Contato duplicado")
	_check(midway == body.sample(0.5), "Retrocesso no replay")
	cases += 1
	return {"a":midway, "b":frame, "collisions":body.hits}


func _initialize() -> void:
	for k in [-1, 0, 1, 2, 3]:
		for side: float in [-1.0, 1.0]:
			for fence in [true,false]:
				var ref := _run(k, side, fence, 30, false)
				_check(_run(k, side, fence, 120, false) == ref, "Variação entre 30 e 120 Hz")
				_check(_run(k, side, fence, 60, true).a != ref.a, "Queda indiferente ao atleta")
	print("Quedas ", cases, ", dois lados, grade, retorno e limite articular, falhas ", failures)
	quit(int(failures > 0))
