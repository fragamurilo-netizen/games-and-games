class_name PhysProp
extends RigidBody3D
## Objeto solto do mundo (lixeira, vaso, luminária, criado-mudo...): fica parado e congelado
## (custo zero) até alguém bater nele. Aí vira corpo rígido de verdade no Jolt: voa, tomba,
## rola e acaba dormindo onde parou. Tipo e massa vêm de "fisica" em data/objects.json:
##   leve  — o carro passa por cima e arremessa; a pessoa a pé empurra.
##   medio — o carro empurra e perde velocidade; a pessoa a pé só desloca um pouco.
## Camada 7 ("objetos soltos"): o chão do carro e os raios de navegação não enxergam estes objetos.

const LAYER_PROP := 64

var obj_id := ""
var kind := "leve"
var home := Transform3D.IDENTITY
var size := Vector3.ONE
var knocked := false
var pickable := false               # "pegavel" no catálogo: dá para pegar na mão e carregar
var _pushing := 0.0                 # sendo empurrado (segundos que ainda faltam acompanhar)
var index: WorldIndex               # se o objeto tem vagas de uso (cadeira, mesa), elas
var index_uid := -1                 # deixam de valer quando ele é derrubado
var _thrower: Node
var _hit_done: Array = []
var _speed_prev := 0.0              # velocidade antes do choque (o sinal chega depois dele)


static func make(def: Dictionary, obj: String, visual: Node3D, xf: Transform3D) -> PhysProp:
	var p := PhysProp.new()
	var f: Dictionary = def.get("fisica", {})
	p.obj_id = obj
	p.kind = String(f.get("tipo", "leve"))
	p.pickable = bool(f.get("pegavel", false))
	p.mass = maxf(float(f.get("massa", 10.0)), 0.5)
	p.name = "solto_" + obj
	var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
	p.size = Vector3(float(tam[0]), float(tam[2]) if tam.size() > 2 else 0.8, float(tam[1]))
	p.collision_layer = LAYER_PROP
	p.collision_mask = 1 | 2 | 4 | 8 | 32 | LAYER_PROP | 128
	p.transform = xf
	p.home = xf
	var cs := CollisionShape3D.new()
	if def.get("bloqueia", true):
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(p.size.x * 0.92, 0.08), maxf(p.size.y, 0.08), maxf(p.size.z * 0.92, 0.08))
		cs.shape = bs
	else:
		# objeto que não bloqueia a passagem (guarda-sol, banqueta): só o miolo tem corpo
		var cy := CylinderShape3D.new()
		cy.radius = 0.12
		cy.height = maxf(p.size.y, 0.2)
		cs.shape = cy
	cs.position = Vector3(0, p.size.y * 0.5, 0)
	p.add_child(cs)
	# centro de massa um pouco abaixo do meio: tomba, mas não fica de pé à toa
	p.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	p.center_of_mass = Vector3(0, p.size.y * 0.4, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	p.physics_material_override = pm
	p.linear_damp = 0.15
	p.angular_damp = 0.6
	p.can_sleep = true
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	visual.transform = Transform3D.IDENTITY
	p.add_child(visual)
	return p


## Empurrão vindo de fora (carro, pessoa, explosão): solta o objeto e aplica o impulso num
## ponto um pouco acima do centro, para ele girar e tombar em vez de deslizar.
func display_name() -> String:
	return String(DB.objects.get(obj_id, {}).get("nome", obj_id))


func knock(impulse: Vector3, at_world := Vector3.INF) -> void:
	if freeze:
		freeze = false
	if not knocked and index and index_uid >= 0:
		# derrubado: ninguém senta nem usa até alguém arrumar (as vagas ficam ocupadas)
		for s in index.objects[index_uid]["slots"]:
			if int(s["user"]) == -1:
				s["user"] = -3
	knocked = true
	sleeping = false
	var off := Vector3(0, size.y * 0.7, 0)
	if at_world != Vector3.INF:
		off = at_world - global_position
		off.y = clampf(off.y, size.y * 0.3, size.y)
	apply_impulse(impulse, off)


## Arremessado por alguém: o primeiro corpo em que bater rápido leva o golpe (e pode cair).
func thrown_by(thrower: Node) -> void:
	_thrower = thrower
	_hit_done.clear()
	contact_monitor = true
	max_contacts_reported = 4
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	set_physics_process(true)
	get_tree().create_timer(3.0).timeout.connect(_end_throw)


func _end_throw() -> void:
	## Fim do voo: método do próprio objeto, para a ligação sumir junto se ele for apagado antes.
	set_deferred("contact_monitor", false)
	set_physics_process(false)
	_thrower = null


func _ready() -> void:
	set_physics_process(false)
	home = global_transform


func _physics_process(delta: float) -> void:
	_speed_prev = linear_velocity.length()
	if _pushing > 0.0:
		_pushing -= delta
		if _pushing <= 0.0:
			_settle_after_push()


## Empurrado devagar por alguém a pé, de propósito: desliza no chão sem tombar (a força vai
## na altura do centro de massa). Não estraga o uso do objeto: quando ele para, as vagas
## (sentar, usar) vão junto para o lugar novo. Se tombar, fica derrubado como numa batida.
func push(vel: Vector3) -> void:
	if freeze:
		freeze = false
	sleeping = false
	var v := Vector3(vel.x, 0.0, vel.z)
	linear_velocity = Vector3(v.x, minf(linear_velocity.y, 0.0), v.z)
	angular_velocity = Vector3.ZERO
	# arrastado devagar, desliza em pé (quem empurra segura o objeto)
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	_pushing = 0.6
	set_physics_process(true)


func upright() -> bool:
	return global_transform.basis.y.dot(Vector3.UP) > 0.85


func _settle_after_push() -> void:
	axis_lock_angular_x = false
	axis_lock_angular_z = false
	if _thrower == null:
		set_physics_process(false)
	if knocked or index == null or index_uid < 0:
		return
	if not upright():
		knock(Vector3.ZERO)
		return
	# as vagas de uso acompanham o objeto (cadeira arrastada continua servindo para sentar)
	var rec: Dictionary = index.objects[index_uid]
	var delta_xf := global_transform * home.affine_inverse()
	var dyaw := delta_xf.basis.get_euler().y
	for sl: Dictionary in rec["slots"]:
		sl["use"] = delta_xf * (sl["use"] as Vector3)
		sl["approach"] = delta_xf * (sl["approach"] as Vector3)
		sl["yaw"] = float(sl["yaw"]) + dyaw
	rec["xf"] = global_transform
	rec["pos"] = global_position
	home = global_transform


func _on_body_entered(other: Node) -> void:
	if _thrower == null or other == _thrower or other in _hit_done:
		return
	var v := maxf(linear_velocity.length(), _speed_prev)
	if v < 3.5:
		return
	_hit_done.append(other)
	var dmg := clampf(mass * v * 0.18, 4.0, 45.0)
	var from := global_position - linear_velocity.normalized()
	var g: Node = _thrower.get("game")
	if other is NpcBody:
		var nb := other as NpcBody
		if not nb.person.alive():
			return
		var dir := (nb.global_position - from)
		dir.y = 0.0
		nb.hit(dmg, from, "arremesso", dir.normalized() * v * mass * 0.5 + Vector3.UP * mass * 1.5)
		if g and ActionGate.allows("arremesso", _thrower, nb.person):
			g.crime.commit("homicidio" if not nb.person.alive() else "agressao", global_position, nb.person.id)
	elif other.has_method("hit") and not other is NpcBody:
		other.call("hit", dmg, from)
		if g and other is Cop:
			g.crime.commit("ataque_policial", global_position)
	linear_velocity *= 0.35


func moved_from_home() -> float:
	return global_position.distance_to(home.origin)


static func is_loose(def: Dictionary) -> bool:
	return String(def.get("fisica", {}).get("tipo", "fixo")) in ["leve", "medio"]


## Todos os objetos soltos que encostam numa caixa (centro, meia-medida, rotação).
static func overlapping(world: World3D, xf: Transform3D, half: Vector3) -> Array:
	var bs := BoxShape3D.new()
	bs.size = half * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bs
	q.transform = xf
	q.collision_mask = LAYER_PROP
	var out: Array = []
	for hit in world.direct_space_state.intersect_shape(q, 16):
		if hit["collider"] is PhysProp:
			out.append(hit["collider"])
	return out
