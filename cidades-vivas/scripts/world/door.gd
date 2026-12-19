class_name Door
extends Node3D
## Porta de verdade: abre sozinha quando alguém autorizado chega perto (como nos simuladores de
## vida), fecha depois, e pode estar trancada. Trancada, uma barreira na camada "portas" segura o
## jogador; os moradores passam. Arrombar destranca para sempre e faz barulho.

signal opened(by: Node)

const LAYER_DOOR := 8   # camada 4 ("portas")
## Camada 12 ("camera"): só a câmera aberta bate nela. A folha fechada segura a câmera dentro de
## casa (senão ela recua pela porta e mostra a rua); aberta, a folha gira junto e sai do caminho.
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
var _inside_count := 0
var _hold := 0.0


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
	_area.collision_mask = 2 | 4   # atores e veículos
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


func break_open() -> void:
	set_physics_process(true)
	broken = true
	locked = false
	_update_blocker()
	_target = 1.0


func allowed(actor: Node) -> bool:
	if not locked:
		return true
	if actor and actor.has_method("has_key_for"):
		return actor.has_key_for(building, unit)
	return false


func _update_blocker() -> void:
	if _blocker:
		_blocker.collision_layer = LAYER_DOOR if locked else 0


func _on_enter(body: Node) -> void:
	if allowed(body):
		set_physics_process(true)
		_inside_count += 1
		if locked:
			# morador entrando com a chave: destranca enquanto passa
			_blocker.collision_layer = 0
		opened.emit(body)


func _on_exit(body: Node) -> void:
	_inside_count = max(0, _inside_count - 1)
	_hold = 0.6
	set_physics_process(true)


func open_side_for(from_world: Vector3) -> float:
	var local := to_local(from_world)
	return -1.0 if local.z > 0.0 else 1.0


func _physics_process(delta: float) -> void:
	if _inside_count > 0:
		_target = 1.0
		_hold = 0.6
	else:
		_hold -= delta
		if _hold <= 0.0 and not broken:
			_target = 0.0
			_update_blocker()
	var prev := _open
	_open = move_toward(_open, _target, delta * 3.2)
	if prev != _open and _leaf_pivot:
		var e := ease(_open, -1.8)
		_leaf_pivot.rotation.y = -e * deg_to_rad(95.0) * swing_sign

	# A área continua detectando passagens enquanto a folha está em repouso.
	if _open == _target and (_inside_count > 0 or _hold <= 0.0):
		set_physics_process(false)
