extends Node3D
## Interlocutor de uma cena da campanha. Usa a mesma montagem
## assíncrona dos moradores, sem criar uma segunda pessoa no simulador ou alterar saves.

var _player: Player
var _dialogue: DialogueBox
var _job: HumanBuilder.BuildJob
var _anim: HumanAnimator
var _character := ""
var _height := 1.7
var _retry := 0.0
var _placed := false
var _slot := 0
var _origin := Vector3.INF


func setup(player: Player, box: DialogueBox, character: String, looks: Dictionary, slot := 0) -> void:
	_player = player
	_slot = slot
	_dialogue = box
	_character = character
	_height = float(looks["altura"])
	name = "elenco_" + character
	visible = false
	_job = HumanBuilder.start(looks)


func _exit_tree() -> void:
	if _job:
		_job.drop()
		_job = null


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _placed:
		if _player.global_position.distance_squared_to(_origin) <= 16.0 and _accessible(global_position):
			return
		visible = false
		_placed = false
		_retry = 0.0
	# Se a cena começar no carro, espera o desembarque. Não bloqueia o diálogo.
	if not _placed:
		if _player.mode != Player.FOOT or _player.swim.state >= Swimmer.SWIM:
			return
		_retry -= delta
		if _retry > 0.0:
			return
		_retry = 0.5
		var spot := _find_spot(_player)
		if not spot.is_finite():
			return
		_origin = _player.global_position
		global_position = spot
		var diff := _player.global_position - spot
		rotation.y = atan2(diff.x, diff.z)
		_placed = true
		if _anim:
			visible = true


func _process(delta: float) -> void:
	_assemble()
	if visible and _anim and is_instance_valid(_player):
		perform(delta, _player.global_position)


func _assemble() -> void:
	if _job and _job.done():
		var body := HumanBuilder.assemble(_job.take())
		_job = null
		add_child(body)
		_anim = HumanAnimator.new()
		_anim.setup(body.get_node("esqueleto"), body.get_meta("j"), absi(_character.hash()))
		visible = _placed


func perform(delta: float, target: Vector3, gesture := "") -> void:
	if not visible or _anim == null or not is_instance_valid(_player):
		return
	var toward := target - global_position
	if toward.length_squared() < 64.0:
		rotation.y = lerp_angle(rotation.y, atan2(toward.x, toward.z), minf(1.0, 8.0 * delta))
	var speaking := is_instance_valid(_dialogue) and _dialogue.visible and _dialogue.current_id == _character
	_anim.lod = 0 if toward.length_squared() < 100.0 else 2
	direct(_anim, delta, speaking, _dialogue.current_expr if speaking else "", gesture)


static func direct(anim: HumanAnimator, delta: float, speaking: bool, expression: String, gesture: String) -> void:
	anim.talking = speaking
	anim.smile = float({"feliz": 0.85, "triste": -0.5, "brava": -0.9}.get(expression, 0.0))
	var pose := "em_pe_falando" if speaking else "escutar"
	if speaking and gesture != "":
		pose = "celular" if gesture == "celular" else "cena_" + gesture
	if anim.pose != pose:
		anim.set_pose(pose, 0.22)
	anim.update(delta)


func _accessible(pos: Vector3) -> bool:
	var host := _player.game
	return not host or not "npcs" in host or not host.npcs or host.npcs.can_see(pos)


## Confere piso, linha de visão e folga da cápsula. Não projeta ninguém no vazio.
func _find_spot(player: Player) -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.height = _height
	shape.radius = 0.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = player.collision_mask
	var start := player.global_position
	var start_slot: int = [0, 1, 7, 2][_slot % 4]
	for i in 8:
		var candidate := start + Vector3.BACK.rotated(Vector3.UP, player.rotation.y + (i + start_slot) * PI / 4.0) * 1.85
		var ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 0.55, candidate + Vector3.DOWN * 0.85, 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.83:
			continue
		var feet: Vector3 = hit.position + Vector3.UP * 0.025
		if not _accessible(feet) or _occupied(feet):
			continue
		var path := PhysicsRayQueryParameters3D.create(start + Vector3.UP, feet + Vector3.UP,
				player.collision_mask, [player.get_rid()])
		if not space.intersect_ray(path).is_empty():
			continue
		query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * _height * 0.5)
		if space.intersect_shape(query, 1).is_empty():
			return feet
	return Vector3.INF


func _occupied(feet: Vector3) -> bool:
	for other in get_parent().get_children():
		if other != self and other.get_script() == get_script() and other._placed and other.global_position.distance_squared_to(feet) < 0.9:
			return true
	return false
