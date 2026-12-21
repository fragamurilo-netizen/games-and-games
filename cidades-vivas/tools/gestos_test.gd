extends Node
## Contato dos dois pés no mundo e gestos dos moradores HM08.
## godot --headless --path . -- --tool=gestos_test

const B = preload("res://scripts/actors/human_builder.gd")
const PEOPLE = preload("res://tools/preview_people.gd").PEOPLE
const DT := 1.0 / 60.0
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", message)


func _run() -> void:
	for i in [0, 3, 7]:
		var body := B.instantiate(PEOPLE[i])
		add_child(body)
		var normal := _curve(body, false)
		var anchored := _curve(body, true)
		print("Curva e frenagem, corpo %d | deslize acumulado %.1f mm, com apoio %.1f mm" % [i, normal * 1000.0, anchored * 1000.0])
		_check(normal > 0.04 and anchored < normal * 0.35, "o pé ainda desliza na curva")
		_flee(body)
		_wait(body, 197 + i * 93)
		body.free()
	_npc()
	print("gestos_test: ", "ok" if _fails == 0 else "%d falha(s)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


## Mesmo trajeto em arco cruzando o limite de ±PI, medindo a ponta dos pés
## entre o pouso do calcanhar e a elevação da sola, em coordenadas do mundo.
func _curve(body: Node3D, locked: bool) -> float:
	var a := HumanAnimator.new()
	a.setup(body.get_node("esqueleto"), body.get_meta("j"), 709)
	a.pedestrian = locked
	a.lod = 1
	a.set_pose("andar", 0.01)
	var last := [Vector3.INF, Vector3.INF]
	var slip := 0.0
	var low := 0.0
	body.position = Vector3.ZERO
	for i in 250:
		var time := i * DT
		a.speed = 1.48 - 0.53 * (smoothstep(0.9, 1.5, time) - smoothstep(2.2, 2.8, time))
		body.rotation.y = 2.4 + time * 0.42
		body.position += body.basis.z * a.speed * DT
		a.update(DT)
		for k in 2:
			var phase := fposmod(a._phase + 0.5 * k, 1.0) / a._stance
			var f := a.sk.global_transform * a.sk.get_bone_global_pose(B.PE_E if k == 0 else B.PE_D)
			var toe := f * Vector3(0, -a._ankle, 0.11 * a.H)
			low = minf(low, toe.y)
			if phase > 0.21 and phase < 0.66:
				if last[k] != Vector3.INF:
					slip += toe.distance_to(last[k])
				last[k] = toe
			else:
				last[k] = Vector3.INF
	_check(low > -0.002, "sola entrou no chão")
	if locked:
		body.position += Vector3(23, 0, 0)
		a.update(DT)
		_check(a._offsets[0] == Vector3.ZERO and a._offsets[1] == Vector3.ZERO, "apoio sobreviveu ao teleporte")
		a.lod = 3
		for i in 3:
			a.update(DT)
		_check(not a._planted, "apoio ativo longe da câmera")
	return slip


## Acelerando e dobrando esquinas de 90 graus em uma fuga. A pegada deve
## ceder para evitar cruzar os pés ou esticar demais a perna.
func _flee(body: Node3D) -> void:
	var a := HumanAnimator.new()
	a.setup(body.get_node("esqueleto"), body.get_meta("j"), 412)
	a.pedestrian = true
	body.transform = Transform3D.IDENTITY
	var safe := true
	var low := 0.0
	var high := 0.0
	for i in 210:
		var angle := PI * 0.5 if i >= 65 and i < 145 else 0.0
		body.rotation.y = lerp_angle(body.rotation.y, angle, DT * 10.0)
		a.speed = SimWorld.RUN if i > 40 and i < 150 else SimWorld.WALK
		a.set_pose("correr" if a.speed > 2.0 else "andar", 0.01)
		body.position += Basis(Vector3.UP, angle).z * a.speed * DT
		a.update(DT)
		var l := a.sk.get_bone_global_pose(B.PE_E)
		var r := a.sk.get_bone_global_pose(B.PE_D)
		safe = safe and l.is_finite() and r.is_finite() and l.origin.x > r.origin.x
		for foot: Transform3D in [l, r]:
			var heel := foot * Vector3(0, -a._ankle, -0.029 * a.H)
			var toe := foot * Vector3(0, -a._ankle, 0.11 * a.H)
			low = minf(low, minf(toe.y, heel.y))
			high = maxf(high, minf(toe.y, heel.y))
	_check(safe and low > -0.002 and high > 0.1, "passada instável na corrida")


func _wait(body: Node3D, seed_v: int) -> void:
	var a := HumanAnimator.new()
	a.setup(body.get_node("esqueleto"), body.get_meta("j"), seed_v)
	a.pedestrian = true
	var drift := 0.0
	var glance := 0.0
	var shift := 0.0
	for i in 720:
		a.update(DT)
		for bone in [B.PE_E, B.PE_D]:
			var foot := a.sk.get_bone_global_pose(bone)
			var sole := foot * Vector3(0, -a._ankle, 0)
			drift = maxf(drift, absf(sole.y))
		glance = maxf(glance, absf(a.sk.get_bone_pose_rotation(B.CABECA).get_euler().y))
		shift = maxf(shift, absf(a._cur_root.x))
	_check(drift < 0.001 and shift > 0.025 and glance > 0.20, "espera sem equilíbrio ou sem olhar ao redor")
	a.fight_style = "boxe"
	a.update(DT)
	_check(not a._street_motion, "postura de espera interferiu na luta")


func _npc() -> void:
	var p := Person.new()
	p.id = 5
	p.looks = PEOPLE[0]
	p.path = PackedVector3Array([Vector3(0, 0, 1.2), Vector3(3, 0, 1.2)])
	p.state = Person.WALK
	var nb := NpcBody.new()
	add_child(nb)
	nb.setup(p, null, B.build(p.looks))
	for i in 40:
		p.pos.z += 1.5 * DT
		nb._process(DT)
	_check(nb.anim.turn > 0.3 and nb.anim.sk.get_bone_pose_rotation(B.CABECA).get_euler().y > 0.1, "não antecipou a esquina")
	_check(nb.anim._grip > 0.1 and nb.anim._grip < 0.3, "mãos rígidas na caminhada")
	var phase := nb.anim._phase
	var foot := nb.anim.sk.get_bone_global_pose(B.PE_E)
	nb._apply_body(B.build(p.looks))
	_check(nb.anim._phase == phase and foot.origin.distance_to(nb.anim.sk.get_bone_global_pose(B.PE_E).origin) < 0.001, "perdeu a passada na troca de roupa")
	p.set_meta("gesto_rua", "agradecer_faixa")
	nb._process(DT)
	_check(nb.anim.action == "agradecer_faixa" and nb.anim._planted, "sinal na faixa soltou os pés")
	p.state = Person.WAIT
	nb._process(DT)
	_check(nb.anim.pose == "em_pe" and not nb.anim._planted, "apoio indevido no ponto de ônibus")
	nb.anim.lod = 2
	for i in 8:
		nb.anim.update(DT)
	_check(not nb.anim._street_motion and nb.anim._grip == 0.0, "gestos continuaram longe da câmera")
	nb.free()
