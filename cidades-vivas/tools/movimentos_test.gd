extends Node
## Movimentos gravados: todo clipe citado existe, a sola não afunda nem flutua em corpo nenhum,
## trocar de pose não dá tranco, e quem anda balança o braço do lado contrário ao da perna.
## godot --headless --path . -- --tool=movimentos_test

const B = preload("res://scripts/actors/human_builder.gd")
const DT := 1.0 / 60.0
const BODIES := [{"altura": 1.78, "idade": 34}, {"altura": 1.62, "idade": 28, "sexo": "f"},
	{"altura": 1.24, "idade": 8}, {"altura": 1.55, "idade": 76, "sexo": "f"}, {"altura": 1.93, "idade": 24, "peso": 0.9}]
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", message)


func _run() -> void:
	_catalog()
	for body: Dictionary in BODIES:
		var j := B.proportions(body)
		var sk := B.make_skeleton(j)
		add_child(sk)
		_poses(sk, j, int(body["idade"]))
		_steps(sk, j)
		_seat(sk, j)
		sk.free()
	print("movimentos_test: ", "ok" if _fails == 0 else "%d falha(s)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _catalog() -> void:
	var clips := MotionClips.rules("clipes")
	var used := {"sentar": true, "levantar_assento": true}
	for rule: Dictionary in MotionClips.rules("poses").values():
		for key: String in ["clipes", "criancas", "falando", "bravo", "parado"]:
			for name: String in rule.get(key, []):
				used[name] = true
	for list: Array in MotionClips.rules("passos").values():
		for name: String in list:
			used[name] = true
	for rule: Dictionary in MotionClips.rules("acoes").values():
		used[rule["clipe"]] = true
	used.erase("")
	for name: String in used:
		_check(clips.has(name), "clipe sem origem: " + name)
	for name: String in clips:
		_check(used.has(name), "clipe que ninguém usa: " + name)
		for mirrored in [false, true]:
			var c := MotionClips.clip(name, mirrored)
			_check(c.frames > 1 and c.q.size() == c.frames * B.Bn.MAIN, "clipe incompleto: " + name)


func _low(a: HumanAnimator) -> float:
	var y := INF
	for bone in [B.PE_E, B.PE_D]:
		var foot := a.sk.get_bone_global_pose(bone)
		for z: float in [-0.029, 0.11]:
			y = minf(y, (foot * Vector3(0, -a._ankle, z * a.H)).y)
	return y


func _poses(sk: Skeleton3D, j: Dictionary, age: int) -> void:
	var a := HumanAnimator.new()
	a.setup(sk, j, 77)
	a.update(DT)
	for pose in ["em_pe", "em_pe_falando", "conversar", "escutar", "celular", "em_pe_usando", "dancar", "brincar", "agachado", "pegar_chao", "em_pe"]:
		a.set_pose(pose, 0.3)
		var low := INF
		var high := -INF
		var jerk := 0.0
		var last := a._cur_rot.duplicate()
		for i in 60 * 14:
			a.update(DT)
			for b in B.Bn.MAIN:
				jerk = maxf(jerk, rad_to_deg((last[b] as Quaternion).angle_to(a._cur_rot[b])))
			last.assign(a._cur_rot)
			if i > 30:
				var y := _low(a)
				low = minf(low, y)
				high = maxf(high, y)
			if age < 18 and pose == "dancar" and a._clip:
				_check(a._clip in [MotionClips.clip("danca_leve"), MotionClips.clip("danca_leve", true),
					MotionClips.clip("danca_charleston"), MotionClips.clip("danca_charleston", true)], "dança de adulto em criança")
		_check(low > -0.03 and high < 0.14, "%s, %.2f m: sola entre %.0f e %.0f mm" % [pose, a.H, low * 1000, high * 1000])
		_check(jerk < 19.0, "%s, %.2f m: tranco de %.1f° num quadro" % [pose, a.H, jerk])


func _steps(sk: Skeleton3D, j: Dictionary) -> void:
	for speed: float in [1.3, 4.2]:
		for seed_v in 6:
			var a := HumanAnimator.new()
			a.setup(sk, j, seed_v * 131)
			a.speed = speed
			a.set_pose("andar" if speed < 2.6 else "correr", 0.01)
			var cross := 0.0
			for i in 240:
				a.update(DT)
				if i > 60:
					var arm := sk.get_bone_global_pose(B.MAO_E).origin.z - sk.get_bone_global_pose(B.MAO_D).origin.z
					var leg := sk.get_bone_global_pose(B.PE_E).origin.z - sk.get_bone_global_pose(B.PE_D).origin.z
					cross += arm * leg
			_check(cross < 0.0, "%.2f m a %.1f m/s: braço e perna do mesmo lado juntos" % [a.H, speed])


func _seat(sk: Skeleton3D, j: Dictionary) -> void:
	var a := HumanAnimator.new()
	a.setup(sk, j, 5)
	a.update(DT)
	a.seat_h = 0.45
	a.set_pose("sentado", 0.25)
	var jump := 0.0
	var last := a._cur_root
	for i in 150:
		a.update(DT)
		jump = maxf(jump, a._cur_root.distance_to(last))
		last = a._cur_root
	var hip := float(j["hip"]) + a._cur_root.y
	_check(absf(hip - 0.45 - 0.055 * a.H) < 0.02, "%.2f m: quadril fora do assento" % a.H)
	_check(jump < 0.06, "%.2f m: pulo de %.0f mm ao sentar" % [a.H, jump * 1000])
	_leave(a, j)


## Levantar da cadeira: parte do assento, os pés não escorregam, termina em pé e chega ao destino.
func _leave(a: HumanAnimator, j: Dictionary) -> void:
	var from := Vector3(3, 0, 2)
	var to := from + Vector3(0.7, 0, 0.1)
	var out := SeatExit.new(a, from, 0.6, to)
	var most := out.length()
	var time := 0.0
	var jump := 0.0
	var slip := 0.0
	var deep := 0.0
	var hip := out.pos + Basis(Vector3.UP, out.yaw) * a._cur_root
	var sole := a.sk.get_bone_global_pose(B.PE_E).origin
	var done := false
	while not done and time < 5.0:
		done = out.step(DT)
		a.update(DT)
		time += DT
		var now := out.pos + Basis(Vector3.UP, out.yaw) * a._cur_root
		jump = maxf(jump, now.distance_to(hip))
		hip = now
		var foot := a.sk.get_bone_global_pose(B.PE_E).origin
		if time > 0.25 and time < HumanAnimator.pose_length("levantar_assento"):
			slip = maxf(slip, absf(foot.z - sole.z))
			deep = minf(deep, _low(a))
		sole = foot
	_check(done and time <= most, "%.2f m: levantar levou %.2f s, previsto até %.2f" % [a.H, time, most])
	_check(Vector2(out.pos.x - to.x, out.pos.z - to.z).length() < 0.07, "%.2f m: saiu do assento no lugar errado" % a.H)
	_check(jump < 0.06, "%.2f m: pulo de %.0f mm ao levantar" % [a.H, jump * 1000])
	_check(slip < 0.02, "%.2f m: pé escorrega %.0f mm por quadro ao levantar" % [a.H, slip * 1000])
	_check(deep > -0.03, "%.2f m: sola %.0f mm abaixo do chão ao levantar" % [a.H, deep * 1000])
