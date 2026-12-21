extends Node3D
## godot --headless --path . -- --tool=car_transition_test

const B = preload("res://scripts/actors/human_builder.gd")
var _fails := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 10:
			printerr("FALHA: ", msg)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for h: float in [1.55, 1.75, 1.95]:
		var body := B.instantiate({"sexo": "m", "idade": 32, "altura": h})
		add_child(body)
		var anim := HumanAnimator.new()
		anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 43)
		for side: float in [1.0, -1.0]:
			_test(anim, side)
		body.queue_free()
	_test_driver_exit()
	print("Transições de carro: ", _fails, " falhas")
	get_tree().quit(1 if _fails else 0)


func _test(anim: HumanAnimator, side: float) -> void:
	var st := {"papel": "motorista" if side > 0 else "passageiro", "h": 0.37, "ceiling": 1.24,
		"foot_z": 0.64, "wheel_center": Vector3(0.0, 0.77, 0.53)}
	var hand := B.MAO_E if side > 0 else B.MAO_D
	var sk := anim.sk
	anim.car_transition(st, side, 0, 0, 0)
	anim.update(0.0)
	var rest := sk.get_bone_global_pose(hand).origin
	anim.car_transition(st, side, 0, 1, 0)
	anim.update(0.0)
	var opened := sk.get_bone_global_pose(hand).origin
	_check(opened.z > rest.z + 0.16, "alcançar a maçaneta")
	anim.car_transition(st, side, 0, 1, 1)
	anim.update(0.0)
	_check(sk.get_bone_global_pose(hand).origin.z < opened.z - 0.05, "recuo ao puxar")
	var last := {}
	var bones := [B.PE_E, B.PE_D, B.MAO_E, B.MAO_D, B.CABECA, B.RAIZ]
	for i in 61:
		var k := float(i) / 60
		anim.car_transition(st, side, k, 1.0 - k, 0)
		anim.update(1.0 / 60.0)
		if k >= 0.67:
			var head := sk.get_bone_global_pose(B.CABECA)
			var crown := head * (Vector3.UP * (anim.H - sk.get_bone_global_rest(B.CABECA).origin.y))
			_check(crown.y <= float(st.ceiling) + 0.035, "cabeça acima do teto no passo %d (%.3f m)" % [i, crown.y])
		for b: int in bones:
			var pos := sk.get_bone_global_pose(b).origin
			_check(pos.is_finite(), "posição inválida")
			if i > 0:
				_check(pos.distance_to(last[b]) < 0.15, "salto em %d no passo %d" % [b, i])
			last[b] = pos
	anim.sit_in_car(st)
	anim.update(0.0)
	for b: int in bones:
		_check(sk.get_bone_global_pose(b).origin.distance_to(last[b]) < 0.001, "encaixe no banco")
	anim.car_transition(st, side, 0, 0, 0)
	anim.update(0.0)
	_check(sk.get_bone_global_pose(hand).origin.distance_to(rest) < 0.05, "voltar à postura em pé")


func _test_driver_exit() -> void:
	var v := Vehicle.new()
	for id in DB.vehicles:
		var vd: Dictionary = DB.vehicles[id]
		if vd.get("classe") == "carro":
			v.setup(vd, Color.GRAY, {})
			break
	add_child(v)
	v.set_process(false)
	v.rotation.y = 1.7
	v.set_mode(Vehicle.AI)
	var sim := SimWorld.new()
	sim.nav = Nav.new()
	var crew := VehicleCrew.new()
	crew.sim = sim
	var cr := {"v": v, "ids": [], "seats": {}}
	var p := Person.new()
	p.looks = {"sexo": "m", "idade": 32, "altura": 1.75}
	sim.people.append(p)
	var seat := crew._seat_of(v.parts.seats, "motorista", 0)
	var st: Dictionary = v.parts.seats[seat]
	crew._sit(cr, p, seat, "")
	var body := NpcBody.new()
	add_child(body)
	body.setup(p, sim)
	body.set_process(false)
	body._ride_tick(0.016)
	var seated := body.global_position
	v.set_meta("boarding", true)
	v.set_meta("boarding_side", 1.0)
	var player := Vector3(v.width * 0.5 + 0.46, 0, st.p.z - 0.65)
	v.set_meta("driver_exit", 0.0)
	body._ride_tick(0.016)
	_check(body.global_position.is_equal_approx(seated), "partida no banco")
	for i in 39:
		var old := body.global_position
		v.set_meta("driver_exit", float(i) / 38.0)
		body._ride_tick(0.016)
		var local := v.to_local(body.global_position)
		_check(local.distance_to(player) > 0.6, "espaço para o jogador")
		_check(old.distance_to(body.global_position) < 0.10, "trajeto contínuo pela porta")
	var outside := body.global_position
	_check(v.to_local(outside).x > v.width * 0.5 + 0.5, "motorista fora")
	v.set_mode(Vehicle.PLAYER)
	v.remove_meta("boarding")
	v.remove_meta("boarding_side")
	v.remove_meta("driver_exit")
	body._ride_tick(0.016)
	_check(body.global_position.is_equal_approx(outside), "não volta ao banco ao trocar de condutor")
	crew._eject(cr, v, true)
	_check(p.pos.is_equal_approx(outside) and p.state == Person.FLEE, "fuga do mesmo ponto")
	body.free()
	crew.free()
	sim.free()
	v.free()
