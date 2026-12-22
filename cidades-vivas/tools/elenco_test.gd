extends Node
## Verifica os modelos do elenco, as quatro expressões de cada personagem e o encontro
## em uma missão acima do nível do mar, sem subir a cidade inteira.

class Stage:
	extends Node
	var player := Player.new()
	var hud := StoryPanel.new()
	var phone: Node

class StoryPanel:
	extends Node
	var dialogue := DialogueBox.new()
	func toast(_message: String, _type: String) -> void:
		pass
	func set_waypoint(_waypoint: Vector3) -> void:
		pass

var errors := 0

func _require(valid: bool, what: String) -> void:
	if not valid:
		push_error(what)
		errors += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var portraits := 0
	var profiles := {}
	HumanBuilder.warm_up()
	for id: String in DB.characters:
		var looks: Dictionary = DB.characters[id].get("aparencia", {})
		_require(not looks.is_empty(), "Elenco sem modelo: " + id)
		if looks.is_empty():
			continue
		var signature := JSON.stringify(looks)
		_require(not profiles.has(signature), "Perfil duplicado: " + id)
		profiles[signature] = true
		var person := HumanBuilder.build(looks)
		_require(person.skeleton.get_bone_count() == 60 and person.mesh.get_surface_count() >= 2, "Esqueleto ou roupas: " + id)
		person.skeleton.free()
		for expr: String in DialogueBox.EXPRESSIONS:
			var path := DialogueBox.portrait_path(id, expr)
			if not ResourceLoader.exists(path):
				_require(false, "Retrato ausente: " + path)
				continue
			var img := DialogueBox.find_portrait(id, expr)
			_require(img != null and img.get_size() == Vector2(512, 512) and img.resource_path == path, "Retrato incorreto: " + path)
			portraits += 1
	for row: Dictionary in DB.story.missoes:
		_require(row.expressao in DialogueBox.EXPRESSIONS and DB.characters.has(DialogueGraph.speaker_for(row.quem)), "Interlocutor inválido, missão %d" % row.id)
	await _encounter()
	print("elenco_test: %d modelos, %d retratos, %d missões, %d falhas" % [profiles.size(), portraits, DB.story.missoes.size(), errors])
	get_tree().quit(1 if errors else 0)


func _encounter() -> void:
	var scene := Stage.new()
	add_child(scene)
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	scene.add_child(scene.player)
	scene.add_child(scene.hud)
	scene.hud.add_child(scene.hud.dialogue)
	var font := ThemeDB.fallback_font
	scene.hud.dialogue.setup(font, font, font)
	var board := Missions.new()
	scene.add_child(board)
	board.setup(scene)
	var ground := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(10, 1, 10)
	ground.add_child(collider)
	scene.add_child(ground)
	scene.player.position = board.marker() + Vector3.UP * 510.0
	ground.position = scene.player.position - Vector3.UP * 0.51
	var limit := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < limit and (not board._actor or not board._actor.visible):
		await get_tree().process_frame
	_require(board._actor != null and board._actor.visible, "Interlocutor ausente no piso elevado")
	board.talk()
	_require(scene.hud.dialogue.visible and not scene.hud.dialogue.used_fallback, "Fala sem retrato")
	_require(scene.hud.dialogue.current_expr == board.current().expressao, "Expressão incorreta")
	scene.hud.dialogue.advance()
	scene.hud.dialogue.advance()
	_require(board.current_id == 2 and board._actor == null, "Interlocutor não saiu com a transição")
	scene.queue_free()
