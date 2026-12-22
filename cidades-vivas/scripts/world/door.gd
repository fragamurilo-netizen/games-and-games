class_name Door
extends Node3D
## Porta de verdade: abre sozinha quando alguém autorizado chega perto (como nos simuladores de
## vida), fecha depois, e pode estar trancada. Trancada, uma barreira na camada "portas" segura o
## jogador; os moradores passam. Arrombar destranca para sempre e faz barulho.

signal opened(by: Node)

const REACH_WAIT := 0.7
const LAYER_DOOR := 8   # camada 4 ("portas")
## A câmera das cenas de diálogo testa a camada 12 para não atravessar a folha.
## O obstáculo gira com a porta aberta.
const LAYER_CAMERA := 1 << 11

var building: Node            ## Building dono
var unit := ""                ## unidade (casa, apto 101...) ou "" para porta pública
var lockable := false
var locked := false
var broken := false
var width := 0.9
var height := 2.1
var is_gate := false
var swing_sign := 1.0

static var _leaf_cache: Dictionary = {}   # folha igual (tamanho, material) = mesma malha

var _leaf_pivot: Node3D
var _blocker: StaticBody3D
var _area: Area3D
var _open := 0.0
var _target := 0.0
var _passing: Dictionary = {}  # id do ator autorizado -> recebeu exceção no trinco
var _hold := 0.0
var _opener: Node3D            # quem está com a mão na maçaneta
var _wait := 0.0               # a folha espera a mão chegar, no máximo isto


func setup(w: float, h: float, mat_leaf: Material, mat_handle: Material, gate := false) -> void:
	width = w
	height = h
	is_gate = gate
	_leaf_pivot = Node3D.new()
	_leaf_pivot.position = Vector3(-w * 0.5, 0, 0)
	add_child(_leaf_pivot)
	var key := "%.3f|%.3f|%d|%d|%s" % [w, h, mat_leaf.get_instance_id(), mat_handle.get_instance_id(), gate]
	var mi := MeshInstance3D.new()
	if _leaf_cache.has(key):
		mi.mesh = _leaf_cache[key]
	else:
		mi.mesh = _leaf_mesh(w, h, mat_leaf, mat_handle, gate)
		_leaf_cache[key] = mi.mesh
	_leaf_pivot.add_child(mi)
	_setup_bodies(w, h)
	if not gate:   # portão de grade deixa ver através
		_setup_camera_stop(w, h)
	set_physics_process(false)


func _leaf_mesh(w: float, h: float, mat_leaf: Material, mat_handle: Material, gate: bool) -> ArrayMesh:
	var b := MeshBatch.new()
	if gate:
		for i in 7:
			var x := 0.06 + i * (w - 0.12) / 6.0
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(x, 0.02, 0)), 0.018, 0.018, h - 0.04, mat_leaf, Color.WHITE, 6, false)
		b.box_at(Vector3(w * 0.5, h - 0.05, 0), Vector3(w, 0.05, 0.05), mat_leaf)
		b.box_at(Vector3(w * 0.5, 0.1, 0), Vector3(w, 0.05, 0.05), mat_leaf)
	else:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, h * 0.5, 0)), Vector3(w - 0.02, h - 0.02, 0.045), 0.012, mat_leaf)
		# almofadas da porta (relevo)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, h * 0.72, 0.026)), Vector3(w * 0.62, h * 0.34, 0.012), 0.006, mat_leaf)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, h * 0.27, 0.026)), Vector3(w * 0.62, h * 0.34, 0.012), 0.006, mat_leaf)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, h * 0.72, -0.026)), Vector3(w * 0.62, h * 0.34, 0.012), 0.006, mat_leaf)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, h * 0.27, -0.026)), Vector3(w * 0.62, h * 0.34, 0.012), 0.006, mat_leaf)
		for s: float in [-1.0, 1.0]:
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * s), Vector3(w - 0.1, 1.0, 0.03 * s)), 0.012, 0.012, 0.05, mat_handle, Color.WHITE, 8)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(w - 0.14, 1.0, 0.07 * s)), Vector3(0.11, 0.022, 0.022), 0.01, mat_handle)
	return b.commit()


func _setup_bodies(w: float, h: float) -> void:
	_blocker = StaticBody3D.new()
	_blocker.collision_layer = LAYER_DOOR
	_blocker.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.12)
	cs.shape = bs
	cs.position = Vector3(0, h * 0.5, 0)
	_blocker.add_child(cs)
	add_child(_blocker)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = (2 | 4) if is_gate else 2  # carro só abre portão
	_area.monitorable = false
	var acs := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	ab.size = Vector3(w + 0.4, 2.0, 2.6)
	acs.shape = ab
	acs.position = Vector3(0, 1.0, 0)
	_area.add_child(acs)
	add_child(_area)
	_area.body_entered.connect(_on_enter)
	_area.body_exited.connect(_on_exit)
	_update_blocker()


func _setup_camera_stop(w: float, h: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_CAMERA
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.06)
	cs.shape = bs
	cs.position = Vector3(w * 0.5, h * 0.5, 0)
	body.add_child(cs)
	_leaf_pivot.add_child(body)


func set_locked(v: bool) -> void:
	if broken:
		v = false
	if v == locked:
		return
	locked = v
	_update_blocker()
	# Se o horário virou com o morador no vão, deixe-o terminar de passar.
	if _area and _area.is_inside_tree():
		for actor in _area.get_overlapping_bodies():
			if _passing.has(actor.get_instance_id()):
				_permit(actor, locked)
			elif not locked:
				_on_enter(actor)


func break_open() -> void:
	set_physics_process(true)
	broken = true
	locked = false
	_update_blocker()
	_target = 1.0


func allowed(actor: Node) -> bool:
	if not locked:
		return true
	if actor and actor.has_method("has_key_for") and actor.has_key_for(building, unit):
		return true
	# A chave pode vencer enquanto o hóspede dorme. A maçaneta de
	# dentro continua livre, sem destrancar a passagem para o corredor.
	if lockable and not is_gate and actor is Node3D and building is Building:
		var room: Dictionary = building.locate(actor.global_position)
		return room.inside and room.unit == unit
	return false


func _update_blocker() -> void:
	if _blocker:
		_blocker.collision_layer = LAYER_DOOR if locked else 0


func _permit(body: Node, bypass: bool) -> void:
	# A chave serve só a quem a carrega. Abrir a folha para um hóspede
	# não desliga a barreira de todos os outros atores no corredor.
	var id := body.get_instance_id()
	if body is PhysicsBody3D and bypass != bool(_passing.get(id, false)):
		if bypass:
			body.add_collision_exception_with(_blocker)
		else:
			body.remove_collision_exception_with(_blocker)
	_passing[id] = bypass


func _on_enter(body: Node) -> void:
	if _passing.has(body.get_instance_id()) or not allowed(body):
		return
	if _open == 0.0 and _passing.is_empty() and body is Node3D and not is_gate:
		swing_sign = open_side_for(body.global_position)
		if body.get("anim") is HumanAnimator:
			_opener = body
			_wait = REACH_WAIT
	_permit(body, locked)
	set_physics_process(true)
	opened.emit(body)


func _on_exit(body: Node) -> void:
	if not _passing.has(body.get_instance_id()):
		return
	_permit(body, false)
	_passing.erase(body.get_instance_id())
	_hold = 0.6
	set_physics_process(true)


## A mão de quem abre segue a maçaneta. A folha só começa a girar quando a pessoa está ao alcance
## dela; quem vem correndo empurra de mais longe.
func _hand_on(delta: float) -> bool:
	if not is_instance_valid(_opener) or _open > 0.6:
		_opener = null
		return true
	var side := signf(to_local(_opener.global_position).z)
	(_opener.get("anim") as HumanAnimator).touch(_leaf_pivot.global_transform * Vector3(width - 0.14, 1.0, 0.09 * side))
	_wait -= delta
	var speed: float = (_opener.get("anim") as HumanAnimator).speed
	return _open > 0.0 or _wait <= 0.0 or absf(to_local(_opener.global_position).z) < maxf(0.5, speed * 0.38)


func open_side_for(from_world: Vector3) -> float:
	var local := to_local(from_world)
	return -1.0 if local.z > 0.0 else 1.0


func _physics_process(delta: float) -> void:
	if not _passing.is_empty():
		_target = 1.0
		_hold = 0.6
	else:
		_hold -= delta
		if _hold <= 0.0 and not broken:
			_target = 0.0
			_update_blocker()
	var prev := _open
	if _opener and _target > 0.0 and not _hand_on(delta):
		return
	_open = move_toward(_open, _target, delta * 3.2)
	if prev != _open and _leaf_pivot:
		var e := ease(_open, -1.8)
		_leaf_pivot.rotation.y = -e * deg_to_rad(95.0) * swing_sign

	# A área continua detectando passagens enquanto a folha está em repouso.
	if _open == _target and (not _passing.is_empty() or _hold <= 0.0):
		set_physics_process(false)
