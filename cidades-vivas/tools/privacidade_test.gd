extends Node3D
## godot --headless --path . -- --tool=privacidade_test
## Com renderização e --out=/tmp/privacidade salva também as vistas de referência.

var _game: Node
var _index := WorldIndex.new()
var _player := Player.new()
var _camera := CameraRig.new()
var _npcs := NpcManager.new()
var _resident := NpcBody.new()
var _out := ""
var _fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALHA: ", msg)


func _shot(tag: String) -> void:
	if _out.is_empty():
		return
	for i in 5:
		await get_tree().process_frame
	var path := _out.path_join(tag + ".png")
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)


func _move(pos: Vector3, yaw := 37.0, zoom := 14.0) -> void:
	_player.global_position = pos
	_camera.yaw_deg = yaw
	_camera.zoom = zoom
	_camera.set_target(_player)
	RenderingServer.global_shader_parameter_set("cv_focus", pos)
	_game._update_cut()


func _run() -> void:
	_game = load("res://scripts/game_root.gd").new()
	_game.city = CityBuilder.Result.new()
	_game.city.index = _index
	_game.npcs = _npcs
	_game.player = _player
	_player.game = _game
	_game.camera = _camera
	_npcs.index = _index
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_resident.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_player)
	add_child(_camera)
	_player.body = HumanBuilder.instantiate(DB.characters["protagonista"]["aparencia"])
	_player.add_child(_player.body)
	var mesh: MeshInstance3D = _player.body.get_node("esqueleto/malha")
	var sky := SkyRig.new()
	add_child(sky)
	sky.fixed_hour = 15.5
	sky.update_sky()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	ground.mesh = plane
	ground.material_override = Mats.surface("calcada")
	add_child(ground)
	ground.position = Vector3(101, 58.1, -43)
	var b := BuildingBuilder.build(DB.buildings["predio_apartamentos"], {"pos": [101, 58, -43], "rot": 27}, 0, _index)
	_index.buildings.append(b)
	add_child(b)
	var xf := b.world_xf()
	var hall := xf * (b.plan.cell_center(8, 11) + Vector3.UP * Plan.GROUND_Y)
	var left := xf * (b.plan.cell_center(4, 10) + Vector3.UP * Plan.GROUND_Y)
	var right := xf * (b.plan.cell_center(14, 10) + Vector3.UP * Plan.GROUND_Y)
	var door := b.plan.cell_center(8, 13) + Vector3.UP * Plan.GROUND_Y
	var outside := xf * (door + Vector3.BACK * 0.3)
	add_child(_resident)
	_resident.global_position = left
	_player.aim_point = left
	_resident.person = Person.new()
	_resident.person.pos = left
	_npcs.bodies[0] = _resident
	_npcs._refresh_visibility()
	_move(outside)
	_check(b.roof.visible and _game._cut == null and not _resident.visible, "calçada ao lado da porta")
	_check(mesh.material_overlay != null, "silhueta do jogador")
	_check(_player._aim_body() == null, "mira sem acesso ao morador pela parede")
	_player.binoculars = true
	_camera.offset = hall - outside
	_game._update_cut()
	_check(b.roof.visible and not _resident.visible, "binóculo não entra na casa")
	_player.binoculars = false
	_camera.offset = Vector3.ZERO
	_check(not b.locate(xf * (door + Vector3(1, 0, 0.25)))["inside"], "lado de fora da parede")
	_check(not b.locate(hall - Vector3.UP * 1.0)["inside"], "sob a casa em desnível")
	_check(not b.locate(hall + Vector3.UP * 9.0)["inside"], "sobre o telhado")
	_move(outside, 202, 12)
	await _shot("01_rua")
	_move(xf * (door - Vector3.BACK * 0.3))
	_check(b.cut_unit == "comum" and b.cut_level == 0, "após a soleira do hall")
	_move(hall, 34, 16)
	_check(not b.roof.visible and not b.floor_nodes[1].visible, "andares acima do hall")
	_check(b._privacy_cover and b._privacy_cover.visible and not _resident.visible, "unidades fechadas no hall")
	await _shot("02_hall")
	_move(left)
	_check(b.cut_unit == "101" and _resident.visible, "morador do apartamento atual")
	_check(_player._aim_body() == _resident, "mira no mesmo cômodo")
	_check(b.locate(xf * (b.plan.cell_center(9, 8) + Vector3.UP * b.plan.floor_y(1)))["unit"] == "comum", "escada do hall")
	_check(not _npcs.can_see(right) and not _npcs.can_see(left + Vector3.UP * 3), "vizinhos")
	await _shot("03_apartamento")
	_move(left + Vector3.UP * 3)
	_check(b.cut_unit == "201" and b.cut_level == 1 and not _resident.visible, "apartamento no segundo piso")
	_check(b.floor_nodes[0].visible and b.floor_nodes[1].visible and not b.floor_nodes[2].visible, "andares visíveis")
	for yaw in [30.0, 120.0, 210.0, 300.0]:
		_move(left, yaw, _camera.zoom_min)
		_check(_camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL and b.cut_unit == "101", "giro perto do morador")
		_check(_resident.visible and not _npcs.can_see(right), "vizinhos ocultos com zoom")
	_index.buildings.append(null)
	_move(outside)
	_check(not _resident.visible and b.roof.visible and not b._privacy_cover.visible, "saída imediata")
	var spec := {"uso": "sobrado", "semente": 42, "w": 9, "d": 12, "andares": 2, "classe": "C"}
	var gen := BuildingBuilder.build(InteriorGen.generate(spec), {"pos": [121, 58, -40], "rot": 17}, 1, _index)
	_index.buildings[1] = gen
	add_child(gen)
	var front := gen.world_xf() * Vector3(0, Plan.GROUND_Y, 6.4)
	_move(front, 206, 10)
	_check(gen.roof.visible and _game._cut == null, "sobrado visto da rua")
	await _shot("04_sobrado_rua")
	var room_pos := Vector3.ZERO
	for room: Dictionary in gen.rooms.values():
		if not room["externo"] and room["floor"] == 0:
			var cell: Vector2i = room["cells"][0]
			room_pos = gen.world_xf() * (gen.plan.cell_center(cell.x, cell.y) + Vector3.UP * Plan.GROUND_Y)
			break
	_move(room_pos)
	_check(_game._cut == gen and not gen.roof.visible and b.roof.visible, "entrada no interior gerado")
	await _shot("05_sobrado_dentro")
	_game._clear_cut()
	_index.remove_building(1)
	_check(gen.roof.visible and not _index.building_at(room_pos)["inside"], "descarga do interior gerado")
	# Terraço externo em cima de uma sala e recuo da fachada superior.
	var def := {"comodos": {"a": {}, "v": {"externo": true}}, "andares": [
		["#######", "#aaaaa#", "#aaaaa#", "#aaaaa#", "##P####"],
		["####   ", "#aa#   ", "#aaDvvv", "#aa#   ", "####   "]]}
	var step := BuildingBuilder.build(def, {"pos": [60, 58, -41]}, 2, _index)
	_index.buildings.append(step)
	add_child(step)
	var upper := Vector3.UP * step.plan.floor_y(1)
	_move(step.world_xf() * (step.plan.cell_center(1, 2) + upper))
	_check(step.cut_level == 1 and step.lower_roofs.has(0) and step.lower_roofs[0].visible, "laje inferior protegida")
	_move(step.world_xf() * (step.plan.cell_center(5, 2) + upper))
	_check(step.roof.visible and _game._cut == null, "terraço descoberto")
	_game.free()
	_npcs.free()
	_resident.free()
	print("privacidade_test: %d falha(s)" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
