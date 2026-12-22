extends Node3D
## godot --headless --path . -- --tool=cutscene_test
## Com --partida usa o local de jogo. Em Vulkan, --out=/tmp/cena grava as fotos.

const UI := preload("res://scripts/ui/aurora.gd")
var _out := ""
var _fails := 0
var _full := false
var game: Node
var board: Missions
var box: DialogueBox

class Stage:
	extends Node
	var camera := CameraRig.new()
	var player := Player.new()
	var hud := StoryPanel.new()
	var phone: Phone

class StoryPanel:
	extends CanvasLayer
	var dialogue := DialogueBox.new()
	var root := Control.new()
	func toast(_message: String, _type: String) -> void:
		pass
	func set_waypoint(_waypoint: Vector3) -> void:
		pass


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
		elif a == "--partida":
			_full = true
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		printerr(msg)
		_fails += 1


func _shot(nm: String) -> void:
	if _out == "":
		return
	for i in 3:
		await get_tree().process_frame
	_check(get_viewport().get_texture().get_image().save_png(_out.path_join(nm + ".png")) == OK, nm)
	print("Cena ", nm)


func _prepare() -> void:
	if _full:
		game = load("res://scripts/game_root.gd").new()
		add_child(game)
		board = game.missions
		var pt := board.marker()
		game.teleport_player(Vector2(pt.x, pt.z))
		game.sky.fixed_hour = 15.25
		game.sky.update_sky()
		game.hud.intro.hide()
		return
	for action in ["interagir", "pausar"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	game = Stage.new()
	add_child(game)
	game.add_child(game.hud)
	game.hud.add_child(game.hud.root)
	game.hud.root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.hud.root.add_child(game.hud.dialogue)
	game.hud.dialogue.setup(UI.HEAD, UI.BODY, UI.MED)
	game.player.process_mode = PROCESS_MODE_DISABLED
	game.add_child(game.player)
	var actor: Player = game.player
	actor.body = HumanBuilder.instantiate(DB.characters.protagonista.aparencia)
	actor.add_child(actor.body)
	actor.anim = HumanAnimator.new()
	actor.anim.setup(actor.body.get_node("esqueleto"), actor.body.get_meta("j"), 1)
	game.add_child(game.camera)
	board = Missions.new()
	game.add_child(board)
	board.setup(game)
	var sky := SkyRig.new()
	game.add_child(sky)
	sky.fixed_hour = 15.25
	sky.update_sky()
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(30, 1, 30)
	ground.add_child(col)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = BoxMesh.new()
	floor_mesh.mesh.size = col.shape.size
	floor_mesh.material_override = Mats.surface("calcada")
	ground.add_child(floor_mesh)
	game.add_child(ground)
	actor.global_position = board.marker()
	ground.position = board.marker() - Vector3.UP * 0.51
	game.camera.set_target(actor)


func _run() -> void:
	_paths()
	_prepare()
	box = game.hud.dialogue
	box.apply_options({"texto_imediato": true})
	# O primeiro envio do cenário à GPU virtual pode demorar minutos. O
	# cronômetro da atriz só começa após o piso e o primeiro quadro pronto.
	if _out != "":
		if _full:
			for i in 12:
				await get_tree().physics_frame
				if game._land_frames <= 0:
					break
		await RenderingServer.frame_post_draw
	var limit := Time.get_ticks_msec() + (120000 if _out != "" else 20000)
	var frames := 0
	while frames < 5 or (Time.get_ticks_msec() < limit and (not board._actor or not board._actor.visible)):
		await get_tree().process_frame
		frames += 1
	_check(board._actor and board._actor.visible, "Rô sem posição válida no início da cena")
	var xf: Transform3D = game.camera.cam.global_transform
	var money := Game.money
	var parent := box.get_parent()
	_check(board.talk() != "" and box.visible, "A cena não abriu")
	if not board._director:
		get_tree().quit(1)
		return
	var scene: Node = board._director
	_check(get_tree().paused and not game.hud.root.visible, "Partida ativa por trás da cena")
	_check(game.camera.cam.projection == Camera3D.PROJECTION_PERSPECTIVE or scene._still or scene._camera.indoor, "Lente de diálogo não entrou")
	await _shot("01_chegada")
	box.advance()
	_check(box.current_id == "protagonista", "Contracampo")
	await _shot("02_resposta")
	scene.skip()
	_check(scene._menu.is_visible_in_tree() and scene._menu.get_child_count() == 2, "Pular escolheu pelo jogador")
	await _shot("03_referencia")
	scene.skip()
	_check(not get_tree().paused and board.current_id == 1 and board.choices.is_empty() and Game.money == money, "Sair sem decidir")
	_check(game.camera.cam.global_transform.is_equal_approx(xf) and box.get_parent() == parent, "Câmera ou HUD não restaurado")
	_check(game.camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "Projeção da conversa ficou no jogo")
	if board.talk() == "" or not board._director:
		printerr("Não reabriu a cena")
		get_tree().quit(1)
		return
	scene = board._director
	scene.skip()
	scene._menu.get_child(1).pressed.emit()
	_check(box.visible and board.current_id == 1, "Resposta da escolha não exibida")
	box.advance()
	await _shot("04_toldo")
	scene.skip()
	_check(board.current_id == 2 and board.choices.get(1) == "toldo", "Decisão do prólogo")
	_check(Game.money == money + 135 and not get_tree().paused, "Pagamento do encontro")
	var data: Dictionary = JSON.parse_string(JSON.stringify(board.snapshot()))
	board.restore(data)
	_check(board.choices.get(1) == "toldo" and board.current_id == 2, "Memória do prólogo em JSON")
	_check(not board.choose("toldo"), "Dupla confirmação")
	_modes()
	if _full:
		_destinations()
	else:
		await _endings()
	await get_tree().process_frame
	print("cutscene_test · falhas ", _fails)
	get_tree().quit(1 if _fails else 0)


func _modes() -> void:
	var original := board.snapshot()
	var meta: Dictionary = game.get_meta("opcoes_inicio", {})
	game.set_meta("opcoes_inicio", {"vida_livre": true})
	var sandbox := Missions.new()
	add_child(sandbox)
	sandbox.setup(game)
	_check(sandbox.free_play and sandbox.current().is_empty() and sandbox.stage == "livre", "Vida Livre abriu a campanha")
	_check(sandbox.talk() == "" and not sandbox.marker().is_finite(), "Rota inesperada na Vida Livre")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sandbox.snapshot()))
	sandbox.free()
	game.set_meta("opcoes_inicio", meta)
	board.restore(saved)
	_check(board.free_play and board.current_id == 0, "Vida Livre não persistiu")
	original.erase("vida_livre")
	board.restore(original)
	_check(not board.free_play and board.current_id == 2, "Partida antiga não recuperou a campanha")


func _destinations() -> void:
	var home: Dictionary = game.sim.player_home
	var house: Building = game.city.index.building(int(home.bid))
	_check(not board._at_home(house.entrance_world), "Cena do apartamento na rua")
	var interior := false
	for room: Dictionary in house.rooms.values():
		if room.externo:
			continue
		var cell: Vector2i = room.cells[0]
		var inside := house.world_xf() * (house.plan.cell_center(cell.x, cell.y) + Vector3.UP * house.plan.floor_y(room.floor))
		_check(board._at_home(inside) == (room.unit == home.unit), "Cena no apartamento errado")
		interior = interior or room.unit == home.unit
	_check(interior, "Apartamento inacessível")
	var original := board.current_id
	var found := {}
	for id in board.order:
		board.current_id = id
		var pos := board.marker()
		_check(pos.is_finite(), "Missão sem destino %d" % id)
		if not game.costa.data.pa_rect.has_point(Vector2(pos.x, pos.z)):
			_check(not game.costa.data.is_water(pos.x, pos.z), "Destino sobre a água %d" % id)
		found[pos] = true
	board.current_id = original
	print("Maré Alta · %d locais nas 57 missões" % found.size())


func _paths() -> void:
	var graph := DialogueGraph.build()
	var nodes: Dictionary = graph.nodes
	_check(DialogueGraph.problems(graph).is_empty(), "Grafo inválido")
	var lines := 0
	var paths := 0
	for row: Dictionary in DB.story.missoes + DB.story.get("encerramento", {}).values():
		var options: Array = row.get("opcoes", [{}])
		for op: Dictionary in options:
			var target := String(row.get("chave", "m%d" % int(row.id)))
			var flags: Dictionary = {}
			for group: String in ["apoios", "alternativas"]:
				for key in op.get(group, {}):
					if not op.has("maximo"):
						flags[int(key)] = op[group][key]
			_check(DialogueGraph.available(op, flags), "Opção inalcançável")
			if not flags.is_empty():
				_check(not DialogueGraph.available(op, {}), "Opção sem apoio liberada")
			var steps := 0
			while not nodes[target].get("end", false) and steps < 50:
				steps += 1
				var node: Dictionary = nodes[target]
				if node.has("choices"):
					var route := target
					for branch: Dictionary in node.choices:
						if branch.option.id == op.id:
							route = branch.to
					_check(route != target, "Ramo sem resposta")
					target = route
				else:
					if not node.condition.is_empty():
						_check(not DialogueGraph.eligible(node, {}), "Fala antecipada")
						for key in node.condition:
							flags[int(key)] = node.condition[key]
					_check(DialogueGraph.eligible(node, flags), "Fala ausente")
					_check(node.gesture in ["", "celular", "baixar", "oferecer", "acolher", "indicar"], "Gesto sem pose")
					lines += 1
					target = node.next
			_check(steps < 50, "Cena sem final")
			paths += 1
	print("Maré Alta · %d percursos, %d leituras de fala" % [paths, lines])


func _endings() -> void:
	var sim := Missions.new()
	add_child(sim)
	sim.setup(null)
	var allies := {4: "fiado", 19: "documento", 15: "kaique", 27: "negociar", 47: "apresentar", 48: "cargo"}
	for route in ["delatar", "publicacao", "chantagear", "senador", "destruir"]:
		sim.restore({"atual": 55, "etapa": "escolha", "escolhas": allies})
		_check(not sim.choose("cobrar"), "Cobrança sem risco com apoio")
		_check(sim.choose(route) and sim.final_id == route, "Rota antiga bloqueada " + route)
		sim.stage = "escolha"
		_check(sim.choose("servir") and sim.current_id == 57, "Comanda " + route)
		sim.stage = "escolha"
		_check(sim.choose("foto") and sim.stage == "feita" and sim.history.has(route), "Final " + route)
	sim.restore({"atual": 55, "etapa": "escolha", "escolhas": {15: "kaique"}})
	_check(not sim.choose("chantagear") and sim.choose("cobrar"), "Falta de apoio")
	sim.stage = "escolha"
	_check(sim.choose("cancelar") and sim.stage == "aviso", "Ameaça depois do turno")
	sim._settle("insistir")
	_check(sim.last_call.is_empty() and sim.stage == "aviso", "Insistência sem ameaça")
	var checkpoint: Dictionary = JSON.parse_string(JSON.stringify(sim.snapshot()))
	sim.free()
	for answer in ["sair", "insistir"]:
		if answer == "sair":
			# Também percorre a transição sem sair da conversa do último turno.
			board.restore({"atual": 56, "etapa": "falar", "feitas": [55], "escolhas": {55: "cobrar"}})
		else:
			board.restore(checkpoint)
		game.player.global_position = board.marker()
		if board.talk().is_empty() or not board._director:
			_check(false, "Ameaça depois de carregar o jogo")
			return
		if answer == "sair":
			var shift: Node = board._director
			shift.skip()
			shift._menu.get_child(0).pressed.emit()
			shift.skip()
			_check(board.stage == "aviso" and board._director != shift and board.choices.get(56) == "servir", "Do turno à cobrança")
		var scene: Node = board._director
		scene.skip()
		_check(board._warning_seen and scene._menu.get_child(0) is Label, "Pular omitiu ameaça")
		_check(scene._menu.get_child(1).has_focus(), "Saída segura sem foco")
		scene.skip()
		_check(not get_tree().paused and not board._warning_seen and board.last_call.is_empty(), "Cancelar aviso")
		board.talk()
		scene = board._director
		scene.skip()
		var last := Clock.minutes
		var before: Vector3 = game.player.global_position
		var wallet := Game.money
		scene._menu.get_child(1 if answer == "sair" else 2).pressed.emit()
		scene.skip()
		_check(board.last_call == answer and board.current_id == 57, "Resposta à ameaça")
		if answer == "sair":
			_check(board.final_id == "destruir" and not board.free_play and not get_tree().paused, "Saída de Rô")
			continue
		_check(board.stage == "despedida" and not game.player.visible and get_tree().paused, "O farol")
		if not board._director:
			return
		var limit := Time.get_ticks_msec() + 10000
		while board._director and not board._director._opener and Time.get_ticks_msec() < limit:
			await get_tree().process_frame
		if not board._director:
			_check(false, "Cena encerrada antes de montar o abridor no farol")
			return
		_check(board._director._opener != null and box.cinematic, "Abridor no farol")
		board._director.skip()
		_check(game.player.visible and not get_tree().paused and game.player.global_position == before, "Último lugar jogável")
		_check(game.camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "Projeção do farol ficou na Vida Livre")
		_check(Game.money == wallet and last == Clock.minutes and last == board.last_playable, "Último turno preservado")
		board.restore(JSON.parse_string(JSON.stringify(board.snapshot())))
		_check(board.free_play and board.current_id == 0 and board.history.has("morto"), "Histórico e vida livre após o farol")
		_check(board.choices.get(55) == "cobrar" and board.choices.get(56) == "cancelar" and board.last_call == "insistir", "Escolhas após o farol")
