extends Node
## --headless -- --tool=routine_motion_test
## Exercita o integrador de olhares do Worker e as articulações em medidas do esqueleto.
const Glance = preload("res://scripts/actors/office_glance.gd")
const B = preload("res://scripts/actors/body/bones.gd")
var checks := 0
var failed := 0
var sim := OfficeSim.new()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	for company: String in ["agencia", "advocacia", "atendimento"]:
		sim = OfficeSim.new()
		sim.setup(company, "f", 507)
		_glances()
	for height: float in [1.45, 1.74, 2.02]:
		_support(height)
	print("ROTINA | verificações ", checks, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _anim(height: float, seed_v: int) -> HumanAnimator:
	var j := HumanBuilder.proportions({"altura":height, "sexo":"f", "idade":34})
	var sk := HumanBuilder.make_skeleton(j)
	add_child(sk)
	var a := HumanAnimator.new()
	a.setup(sk, j, seed_v)
	return a


func _worker(person: Employee, pos: Vector3, yaw: float) -> Worker:
	var w := Worker.new()
	add_child(w)
	w.sim = sim
	w._common()
	w.anim = _anim(1.72, absi(hash(str(yaw))))
	if person:
		w.emp = person
		person.pos = pos
		person.yaw = yaw
		person.status = "presente"
		person.pose = "em_pe"
		person.moving = false
		person.vida.estado_civil = "solteiro"
		person.estado.estresse = 15.0
	else:
		w.is_boss = true
		sim.boss.merge({"pos":pos, "yaw":yaw, "pose":"em_pe", "sentado":false, "moving":false}, true)
	w.tick(0.03, 0.03)
	return w


func _glances() -> void:
	var a := _worker(sim.staff[0], Vector3(4.4, 0, 4.2), PI * 0.5)
	var b := _worker(sim.staff[1], Vector3(5.6, 0, 4.2), -PI * 0.5)
	var boss := _worker(null, Vector3(8.4, 0, 4.2), 0.0)
	var ab := a.emp.rel(b.emp.id)
	var ba := b.emp.rel(a.emp.id)
	for row: Dictionary in [ab, ba]:
		row.merge({"amizade":21.0, "atracao":85.0, "confianca":50.0, "blocked":false, "boundary":false}, true)
	var before := [ab, ba, a.emp.memoria, b.emp.memoria].duplicate(true)
	Worker.arrange_speech({a.emp.id:a, b.emp.id:b}, boss)
	_check(a.anim.glance.kind == "shared" and b.anim.glance.kind == "shared", "interesse mútuo em " + sim.company.id)
	for i in 42:
		sim.abs_min += 1.0 / 90.0
		a.tick(1.0/60, 1.0/60)
		b.tick(1.0/60, 1.0/60)
		if i == 9:
			_check(a.anim.glance.weight != b.anim.glance.weight, "o olhar de volta tem atraso")
	_check(a.anim.emo.sorriso > 0.4 and b.anim.emo.sorriso > 0.4, "sorriso de ambos")
	_check(before == [ab, ba, a.emp.memoria, b.emp.memoria], "olhar sem alterar relação ou memória")
	ba.boundary = true
	a.tick(1.0/60, 1.0/60)
	b.tick(1.0/60, 1.0/60)
	_check(a.anim.glance.weight == 0.0 and b.anim.glance.weight == 0.0, "limite interrompe o gesto")
	_check(not Glance.begin(a, b), "nenhum novo olhar depois de uma recusa")
	ba.boundary = false
	ba.atracao = 0.0
	_check(Glance.begin(a, b) and a.anim.glance.kind == "friendly", "interesse de um lado só preserva amizade")
	ba.atracao = 85.0
	b.emp.vida.estado_civil = "casado"
	_check(Glance.begin(a, b) and b.anim.glance.kind != "shared", "compromisso respeitado")
	b.emp.vida.estado_civil = "solteiro"
	ab.amizade = -100.0
	_check(Glance.begin(a, b) and a.anim.glance.kind == "cold" and b.anim.glance.kind == "notice", "reação negativa é individual")
	sim.abs_min += 0.5
	a.tick(0.16, 0.16)
	_check(a.anim.emo.franze > 0.55 and a.anim.emo.sorriso < -0.22, "sobrancelha e boca em antipatia")
	var mark := sim.layout.walls.size()
	sim.layout.walls.append({"a":Vector2(5, 3), "b":Vector2(5, 6), "kind":"parede"})
	_check(not Glance.begin(a, b), "parede bloqueia o olhar")
	sim.layout.walls.resize(mark)
	b.rotation.y = PI * 0.5
	_check(not Glance.begin(a, b), "sem contato visual pelas costas")
	b.rotation.y = -PI * 0.5
	boss.global_position = b.global_position
	boss.rotation.y = -PI * 0.5
	a.emp.recusou = true
	_check(not Glance.begin(a, boss), "chefia respeita limite")
	for w: Worker in [a, b, boss]:
		w.anim.sk.free()
		w.free()


func _support(height: float) -> void:
	var a := _anim(height, 83)
	a.snap_pose("em_pe")
	var marks := {}
	var drift := 0.0
	var max_step := 0.0
	var previous := a._cur_root
	for i in 1080:
		a.stress = 1.0 if i % 87 > 41 else 0.0
		a.update(1.0 / 40.0)
		max_step = maxf(max_step, previous.distance_to(a._cur_root))
		previous = a._cur_root
		for bone: int in [B.DEDOS_PE_E, B.DEDOS_PE_D]:
			var at := a.sk.get_bone_global_pose(bone).origin
			if marks.has(bone):
				drift = maxf(drift, at.distance_to(marks[bone]))
			else:
				marks[bone] = at
	_check(drift < 0.009, "base dos dedos fixa no piso")
	_check(max_step < 0.009, "estresse não desloca quadril de repente")
	a.seat_h = 0.46
	a.set_pose("sentado_mesa", 1.15)
	var arm := a.sk.get_bone_pose_rotation(B.ANTEBRACO_E)
	for i in 80:
		a.update(1.0 / 60.0)
		if i == 31:
			_check(arm.angle_to(a.sk.get_bone_pose_rotation(B.ANTEBRACO_E)) > 0.1, "braço acompanha descida")
	var seated := a._cur_root
	var motion := 0.0
	for i in 680:
		a.update(1.0 / 40.0)
		motion = maxf(motion, seated.distance_to(a._cur_root))
	_check(motion > 0.005 and motion < 0.05, "ajuste contido no assento")
	print("Altura ",height, " | passo do quadril ", max_step, " | desvio máximo da ponta do pé ", drift, " | ajuste no assento ",motion)
	a.lod = 4
	a.seat_h = 0.40
	a.snap_pose("em_pe")
	a.set_pose("sentado_mesa", 1.15)
	var drop := 0.0
	for frame in 82:
		var last := a._cur_root
		a.update(1.0 / 60.0)
		drop = maxf(drop, last.distance_to(a._cur_root))
	_check(drop < 0.035, "sem salto na cadeira ao reduzir a taxa de animação")
	a.sk.free()
