extends Node3D
## A turma existe somente na sala do aluno. Cada ator usa uma carteira física
## e a mesma montagem assíncrona de corpo e animação usada pelos moradores.

var room := ""
var pending := []
var seated := []
var _player: Player


func setup(game: Node, here: Dictionary, names: Array) -> void:
	room = "%s:%s:%s" % [here.campus, here.info.floor, here.info.room]
	_player = game.player
	var chairs := {}
	for uid in here.b.object_uids:
		var obj: Dictionary = game.city.index.objects[uid]
		if obj.floor != here.info.floor or obj.room != here.info.room or obj.slots.is_empty():
			continue
		var slot: Dictionary = obj.slots[0]
		if slot.user != -1 or _player.global_position.distance_squared_to(slot.use) < 0.7:
			continue
		if obj.def == "mesa_professor":
			chairs[0] = slot
		elif obj.def == "carteira_universitaria" and not chairs.has(2):
			chairs[2 if chairs.has(1) else 1] = slot
	var factory := SimWorld.new()
	for i: int in chairs:
		var seed_v := absi(String(names[i]).hash())
		factory.rng.seed = seed_v
		var person := factory._make_person("m" if i == 1 else "f", [46, 27, 22][i], "", null, null)
		if i == 0:
			factory._dress(person.looks, "social")
		pending.append({"job": HumanBuilder.start(person.looks), "slot": chairs[i], "seed": seed_v, "docente": i == 0})
	factory.free()


func _exit_tree() -> void:
	for task in pending:
		task.job.drop()


func _process(delta: float) -> void:
	# Monta no máximo um corpo por quadro. A sala pode ser descarregada antes do fim.
	if not pending.is_empty() and pending.back().job.done():
		var task: Dictionary = pending.pop_back()
		var body := HumanBuilder.assemble(task.job.take())
		add_child(body)
		body.global_position = task.slot.use
		body.global_rotation = Vector3(0.0, task.slot.yaw, 0.0)
		var anim := HumanAnimator.new()
		anim.setup(body.get_node("esqueleto"), body.get_meta("j"), task.seed)
		anim.seat_h = task.slot.seat
		anim.set_pose(task.slot.pose, 0.0)
		anim.talking = task.docente
		anim.lod = 1
		seated.append({"body":body, "anim":anim, "slot":task.slot})
	for actor in seated:
		actor.body.visible = actor.slot.user == -1 and _player.global_position.distance_squared_to(actor.slot.use) > 0.45
		if actor.body.visible:
			actor.anim.update(delta)
