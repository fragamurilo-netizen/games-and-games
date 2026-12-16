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
	head_h = h
	_rebuild()
	global_position = p.pos
	rotation.y = p.yaw
	_last_pos = p.pos


func _rebuild() -> void:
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
	if p.in_uniform != _uniform:
		_rebuild()
	var wpose := NpcWater.update(p, delta)   # no mar: anda no raso, foge da onda, a corrente leva
	NpcWater.wet_clothes(self, p, delta)    # roupa molhada (água ou chuva) e secando
	var target := p.pos
	global_position = target
	var moved := (target - _last_pos).length()
	_speed = lerpf(_speed, moved / maxf(delta, 0.001), clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = target
	rotation.y = lerp_angle(rotation.y, p.yaw, clampf(delta * 10.0, 0.0, 1.0))
	var pose := p.pose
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
	if p.fear > 0.6 and p.state == Person.ACT:
		pose = "encolhido"
	if wpose != "":
		pose = wpose
	anim.set_pose(pose, 0.3)
	if pose == "nadando" and Ocean.current:
		global_position.y = Swimmer.float_y(target)   # boia e sobe e desce com a onda
	anim.speed = (Sim_speed(p) if p.state in [Person.WALK, Person.FLEE] else 0.0)
	if p.state == Person.ACT and pose in ["andar", "correr", "nadando"]:
		anim.speed = _speed     # no mar e no resgate quem move é NpcWater/BeachSafety
	if p.seat > 0.0:
		anim.seat_h = p.seat
		anim.lie_h = p.seat
	anim.update(delta)


static func Sim_speed(p: Person) -> float:
	return SimWorld.RUN if p.running else SimWorld.WALK


func hit(dmg: float, from: Vector3, action := "soco") -> void:
	sim.hurt(person, dmg, from, true, action)
	anim.play_action("soco")
