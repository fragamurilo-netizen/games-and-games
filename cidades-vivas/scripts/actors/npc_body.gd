class_name NpcBody
extends CharacterBody3D
## O corpo na tela de uma pessoa da simulação. Segue o que a Person está fazendo (andar, correr,
## sentar, deitar, conversar, trabalhar), mostra o balão de fala e recebe golpes e tiros
## (camada "atores"). Some quando a pessoa fica longe da câmera; a pessoa continua vivendo.

const LAYER_ACTOR := 2

var person: Person
var sim: SimWorld
var body: Node3D
var anim: HumanAnimator
var head_h := 1.7
var _uniform := false
var _last_pos := Vector3.ZERO
var _speed := 0.0
var hidden_by_cut := false
var ragdoll: Ragdoll                 # montado só quando o corpo cai (golpe forte, carro, morte)
var _rag_t := 0.0
var _cap: CollisionShape3D
var face_down := false               # caiu de bruços (decide a pose no chão e o jeito de levantar)
var _shove_frame := -1
var _getup := 0.0                    # segundos que ainda faltam para terminar de levantar
const MAX_RAGDOLLS := 14
static var _active_ragdolls := 0


func setup(p: Person, s: SimWorld) -> void:
	person = p
	sim = s
	name = "npc_%d" % p.id
	collision_layer = LAYER_ACTOR
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var h := float(p.looks.get("altura", 1.7))
	cap.radius = 0.28 if p.is_adult() else 0.2
	cap.height = h
	cs.shape = cap
	cs.position = Vector3(0, h * 0.5, 0)
	add_child(cs)
	_cap = cs
	head_h = h
	_rebuild()
	global_position = p.pos
	rotation.y = p.yaw
	_last_pos = p.pos


func _rebuild() -> void:
	_end_ragdoll(false)
	ragdoll = null
	if body:
		body.queue_free()
	_uniform = person.in_uniform
	body = HumanBuilder.instantiate(person.current_looks())
	add_child(body)
	anim = HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), person.id * 31 + 7)


func has_key_for(building: Node, unit: String) -> bool:
	var b := building as Building
	return b != null and b.bid == person.home_bid and (unit == person.home_unit or unit == "" or unit == "comum")


func _process(delta: float) -> void:
	var p := person
	if ragdoll and ragdoll.active:
		_ragdoll_tick(delta)
		return
	if p.in_uniform != _uniform:
		_rebuild()
	var target := p.pos
	global_position = target
	var moved := (target - _last_pos).length()
	_speed = lerpf(_speed, moved / maxf(delta, 0.001), clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = target
	rotation.y = lerp_angle(rotation.y, p.yaw, clampf(delta * 10.0, 0.0, 1.0))
	var pose := p.pose
	if _getup > 0.0:
		_getup -= delta
		# levantando: o corpo fica onde caiu; a pessoa da simulação espera
		p.pos = global_position
		_last_pos = p.pos
		anim.update(delta)
		return
	match p.state:
		Person.WALK:
			pose = "andar"
		Person.FLEE:
			pose = "correr"
		Person.DEAD:
			pose = "morto"
		Person.WAIT:
			pose = "celular" if p.id % 3 == 0 else "em_pe"
		Person.IDLE:
			pose = "em_pe"
	if p.fear > 0.6 and p.state == Person.ACT and pose != "caido":
		pose = "encolhido"
	if face_down and pose in ["caido", "morto"]:
		pose = pose + "_brucos"
	if anim.pose in ["caido", "caido_brucos"] and pose not in ["caido", "caido_brucos", "morto", "morto_brucos"] \
			and p.alive():
		# estava no chão e agora vai fazer outra coisa: levanta antes, do jeito que caiu
		anim.set_pose("levantar_brucos" if face_down else "levantar_costas", 0.2)
		_getup = HumanAnimator.GETUP_TIME
		face_down = false
		p.pos = global_position
		_last_pos = p.pos
		anim.update(delta)
		return
	if pose not in ["caido_brucos", "morto_brucos", "caido", "morto"]:
		face_down = false
	anim.set_pose(pose, 0.3)
	anim.speed = (Sim_speed(p) if p.state in [Person.WALK, Person.FLEE] else 0.0)
	if p.seat > 0.0:
		anim.seat_h = p.seat
		anim.lie_h = p.seat
	anim.update(delta)


## Derruba o corpo: liga o ragdoll e segura a pessoa no chão enquanto ele cai e rola.
func knock_down(impulse: Vector3) -> void:
	_getup = 0.0
	if ragdoll == null:
		if _active_ragdolls >= MAX_RAGDOLLS:
			anim.set_pose("caido", 0.15)
			return
		var kg := 45.0 + float(person.looks.get("peso", 0.4)) * 60.0
		if not person.is_adult():
			kg *= 0.7
		ragdoll = Ragdoll.build(body.get_node("esqueleto"), kg)
	if not ragdoll.active:
		_active_ragdolls += 1
	ragdoll.start(impulse)
	_rag_t = 0.0
	_cap.disabled = true
	if person.alive() and person.goal.get("act", "") != "nocaute":
		sim.fall_down(person, 4.0)


func _ragdoll_tick(delta: float) -> void:
	_rag_t += delta
	var pel := ragdoll.pelvis_position()
	# a pessoa da simulação acompanha onde o corpo foi parar
	person.pos = Vector3(pel.x, person.pos.y, pel.z)
	if not person.alive():
		if _rag_t > 6.0 and ragdoll.speed() < 0.15:
			_end_ragdoll(true)
		return
	var lying: bool = person.goal.get("act", "") in ["nocaute", "caido_chao"]
	if _rag_t > 2.2 and ragdoll.speed() < 0.4 or _rag_t > 6.0:
		if lying and person.goal.get("act", "") == "nocaute":
			_end_ragdoll(true)
		elif _rag_t > 2.2:
			_end_ragdoll(true)


## Desliga o ragdoll e devolve o corpo à animação, deitado onde caiu. A animação começa da
## pose exata em que a física deixou o corpo e se ajeita até a pose de caído (de costas ou de
## bruços), virada para onde o corpo ficou; depois a pessoa levanta do jeito certo.
func _end_ragdoll(settle: bool) -> void:
	if ragdoll == null or not ragdoll.active:
		return
	var pel := ragdoll.pelvis_position()
	var world := ragdoll.bone_world_transforms()
	var up := ragdoll.face_up()
	var head_dir := ragdoll.head_direction()
	ragdoll.stop()
	_active_ragdolls = maxi(_active_ragdolls - 1, 0)
	_cap.disabled = false
	if settle:
		face_down = not up
		# de costas a cabeça fica para trás do corpo (-Z); de bruços, para a frente (+Z)
		var fwd := head_dir if face_down else -head_dir
		var yaw := atan2(fwd.x, fwd.z) if fwd.length() > 0.01 else rotation.y
		person.pos = Vector3(pel.x, person.pos.y, pel.z)
		person.yaw = yaw
		global_position = person.pos
		rotation.y = yaw
		_last_pos = person.pos
		var p := "morto" if not person.alive() else "caido"
		if face_down:
			p += "_brucos"
		var snap := ragdoll.local_pose(world, anim.current_rotations())
		anim.blend_from(snap[0], snap[1], p, 0.6)
		anim.update(0.016)


func _exit_tree() -> void:
	if ragdoll and ragdoll.active:
		_active_ragdolls = maxi(_active_ragdolls - 1, 0)


static func Sim_speed(p: Person) -> float:
	return SimWorld.RUN if p.running else SimWorld.WALK


## Empurrão lento (carro em baixa velocidade, multidão): a pessoa é deslocada para fora do
## caminho e cambaleia, sem dano. Devolve false se o corpo está caído (ragdoll).
func shove(push: Vector3) -> bool:
	if ragdoll and ragdoll.active or _getup > 0.0 or not person.alive():
		return false
	if _shove_frame == Engine.get_physics_frames():
		return true      # já foi empurrada neste quadro (várias colisões do mesmo carro)
	_shove_frame = Engine.get_physics_frames()
	push.y = 0.0
	person.pos = global_position + push
	global_position = person.pos
	_last_pos = person.pos
	if anim.action == "":
		anim.play_action("cambalear")
	return true


## Carro encostando abaixo da velocidade de atropelamento (quem chama já passou pelo
## ActionGate). Até ~5 km/h a pessoa é empurrada para o lado e reclama; entre ~5 e ~11 km/h
## cai de leve, com pouco dano. Devolve "empurrado", "caiu" ou "".
func car_nudge(push: Vector3, spd: float, from: Vector3, dt: float) -> String:
	if not person.alive():
		return ""
	if spd < 1.5:
		if not shove(push * (spd * dt * 1.15 + 0.004)):
			return ""
		if person.line == "":
			person.say(sim._line("empurrado_carro"), 2.5)
		person.fear = maxf(person.fear, 0.3)
		return "empurrado"
	if ragdoll and ragdoll.active:
		return ""
	var kg := 70.0
	hit(spd * 2.0, from, "atropelamento", push * spd * kg * 0.8 + Vector3.UP * spd * kg * 0.15)
	return "caiu"


func hit(dmg: float, from: Vector3, action := "soco", impulse := Vector3.ZERO) -> void:
	var was_alive := person.alive()
	var applied := sim.hurt(person, dmg, from, true, action)
	if applied <= 0.0:
		return
	# cai de verdade (ragdoll): carro, objeto arremessado, golpe forte, nocaute ou morte
	var strong := applied >= 18.0 or action in ["atropelamento", "arremesso", "tiro"]
	var down: bool = not person.alive() or person.goal.get("act", "") == "nocaute"
	if strong or down or (was_alive and not person.alive()):
		var dir := global_position - from
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else -global_transform.basis.z
		if impulse == Vector3.ZERO:
			impulse = (dir * 2.2 + Vector3.UP * 0.6) * minf(applied, 60.0) * 1.2
		knock_down(impulse)
	else:
		anim.play_action("cambalear")
