extends Node
## Testes matemáticos das poses, sem fingir avaliação visual.
## godot --headless --path . -- --tool=animation_regression
var passed := 0
var failed := 0
var checks: Array = []

func _ready() -> void:
	if _run() != true:
		_check(false, "runner terminou sem erro de runtime")
	print("ANIMATION_REPORT ", JSON.stringify({"passed": passed, "failed": failed, "checks": checks}))
	get_tree().quit(1 if failed > 0 else 0)

func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + label)
	checks.append({"label": label, "pass": ok})

func _new_anim(height: float) -> HumanAnimator:
	var j := HumanBuilder.proportions({"altura": height, "sexo": "f", "idade": 30})
	var sk := HumanBuilder.make_skeleton(j)
	add_child(sk)
	var a := HumanAnimator.new()
	a.setup(sk, j, 137)
	return a

func _settle(a: HumanAnimator, p: String) -> void:
	a.set_pose(p, 0.01)
	a.update(0.02)

func _run() -> bool:
	_check(DB.errors.is_empty(), "DB íntegro")
	var s := OfficeSim.new()
	s.setup("agencia", "m", 22)
	var e: Employee = s.staff[0]
	e.status = "presente"
	e.moving = false
	e.pos = Vector3(4, 0, 5)
	e.yaw = 1.2
	e.phase = "fazendo"
	e.slot = {"pose": "sentado_mesa", "seat": 0.46}
	e.act = {"id": "enrolar"}
	var w := Worker.new()
	add_child(w)
	w.emp = e
	w.sim = s
	w._common()
	w.anim = _new_anim(1.7)
	e.pose = "celular"
	_check(w._anim_pose(e.pose) == "sentar_celular", "celular na mesa mantém assento")
	e.act = {"id": "almocar"}
	e.pose = "sentado"
	_check(w._anim_pose(e.pose) == "comer", "almoço usa animação de comer")
	e.act = {"id": "reuniao_rapida"}
	e.pose = "sentado_mesa"
	_check(w._anim_pose(e.pose) == "sentado_reuniao", "reunião não digita em teclado imaginário")
	e.act = {"id": "trabalhar"}
	e.talking = true
	_check(w._anim_pose(e.pose) == "sentar_falando", "conversa à mesa permanece sentada")
	e.talking = false
	w.position = e.pos
	w.tick(1.0 / 60, 1.0 / 60)
	var target_hip := 0.46 + 0.055 * w.anim.H + w.anim._rest_root.y - float(w.anim.j["hip"])
	_check(absf(w.anim.sk.get_bone_pose_position(HumanBuilder.RAIZ).y - target_hip) < 0.02, "primeira aparição já está sentada")
	e.moving = true
	e.pose = "andar"
	var start := w.position
	e.pos += Vector3(4, 0, 0)
	w.tick(1.0 / 60, 1.0 / 60)
	_check(w.position.distance_to(start) < 1.0, "alvo distante não provoca teleporte de 4m")
	for i in 180:
		w.tick(1.0 / 60, 1.0 / 60)
	var phase: float = w.anim._phase
	for i in 30:
		w.tick(1.0 / 60, 1.0 / 60)
	_check(absf(w.anim._phase - phase) < 0.001, "pés param quando posição não avança")
	_check(w.position.distance_to(e.pos) < 0.001, "aproximação converge sem mudar simulação")
	var a := _new_anim(1.7)
	a.speed = 1.33
	_settle(a, "andar")
	var clock := a.t
	a.update(0.5)
	_check(absf(a.t - clock - 0.5) < 0.00001, "avanço rápido preserva 0.5s de animação")
	_settle(a, "sentado_mesa")
	a.t = 2.0
	a.update(0.016)
	var f1 := a.sk.get_bone_pose_rotation(HumanBuilder.Bn.finger(1, 1, 1))
	var f2 := a.sk.get_bone_pose_rotation(HumanBuilder.Bn.finger(1, 3, 1))
	_check(f1.angle_to(Quaternion.IDENTITY) > 0.03, "digitação articula os dedos")
	_check(f1.angle_to(f2) > 0.005, "dedos não batem em sincronia")
	var max_foot_error := 0.0
	var max_step := 0.0
	var finite := true
	for height in [1.45, 1.70, 2.05]:
		var b := _new_anim(height)
		for seat in [0.4, 0.46, 0.53]:
			b.seat_h = seat
			_settle(b, "sentado_mesa")
			b.sk.force_update_all_bone_transforms()
			for foot in [HumanBuilder.PE_E, HumanBuilder.PE_D]:
				max_foot_error = maxf(max_foot_error, absf(b.sk.get_bone_global_pose(foot).origin.y - float(b.j["ankle"])))
		for p: String in ["andar", "sentado_mesa", "sentar_celular", "sentar_falando", "sentado_reuniao", "comer", "imprimir", "conversar", "em_pe"]:
			b.set_pose(p, 0.65)
			var previous: Vector3 = b._cur_root
			for frame in 45:
				b.update(1.0 / 60)
				max_step = maxf(max_step, previous.distance_to(b._cur_root))
				previous = b._cur_root
				finite = finite and previous.is_finite()
				for q: Quaternion in b._cur_rot:
					finite = finite and q.is_finite() and absf(q.length() - 1.0) < 0.002
		b.sk.free()
	_check(max_foot_error < 0.035, "pés no piso em 3 estaturas e 3 assentos (erro %.4fm)" % max_foot_error)
	_check(max_step < 0.08, "transições sem salto de quadril (máximo %.4fm/quadro)" % max_step)
	_check(finite, "27 sequências de pose com ossos finitos e normalizados")
	a.sk.free()
	w.anim.sk.free()
	w.free()
	return true
