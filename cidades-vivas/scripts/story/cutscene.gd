extends CanvasLayer
## Cena no espaço do encontro. Suspende o resto da partida e toma a câmera
## somente entre a confirmação de conversa e a última deixa. Nenhuma fala
## pode escolher pelo jogador, nem se ele pular a sequência.

signal completed(option_id: String, canceled: bool)
signal warning_presented

const UI := preload("res://scripts/ui/aurora.gd")
const ACTOR := preload("res://scripts/story/story_actor.gd")
const PROTAGONIST := "protagonista"
var _box: DialogueBox
var _camera: CameraRig
var _player: Player
var _actors: Dictionary
var _nodes: Dictionary
var _state: Dictionary
var _current := ""
var _selected := ""
var _gesture := ""
var _speaker := ""
var _menu: VBoxContainer
var _caption: Label
var _skip: Button
var _host: Control
var _snapshot: Dictionary
var _active := false
var _still := false
var _shot_time := 0.0
var _shot_start := 46.0
var _shot_focus := Vector3.ZERO
var _axis := Vector3.RIGHT
var _box_index := 0
var _warning := ""
var _memorial := {}
var _memorial_pos := Vector3.ZERO
var _mourner: Node3D
var _opener: BoneAttachment3D


func begin(game: Node, row: Dictionary, cast: Dictionary, graph: Dictionary, state: Dictionary) -> void:
	layer = 18
	process_mode = PROCESS_MODE_ALWAYS
	_camera = game.camera
	_player = game.player
	_actors = cast
	_nodes = graph
	_state = state
	_still = bool(TitleScreen.load_options().get("reduzir_movimento", false))
	_box = game.hud.dialogue
	_host = _box.get_parent()
	_box_index = _box.get_index()
	var cam := _camera.cam
	var anim := _player.anim
	_camera._hide_head(false)
	_snapshot = {"xf": cam.global_transform, "projection": cam.projection, "size": cam.size, "near": cam.near,
		"far": cam.far, "fov": cam.fov, "host": _host.visible, "yaw": _player.rotation.y,
		"pose": anim.pose, "talk": anim.talking, "smile": anim.smile, "paused": get_tree().paused}
	_active = true
	get_tree().paused = true
	_host.hide()
	_box.reparent(self, false)
	_box.cinematic = true
	_box.finished.connect(_advanced)
	_overlay(row)
	var other := _opposite()
	if other != _player:
		_axis = (other.global_position - _player.global_position).slide(Vector3.UP).normalized()
	else:
		_axis = _player.global_basis.z
	_warning = String(row.get("aviso", ""))
	_memorial = row.get("memorial", {})
	if not _memorial.is_empty():
		_prepare_memorial(game)
	_next(String(row.get("chave", "m%d" % int(row.id))))


func _overlay(row: Dictionary) -> void:
	var band := ColorRect.new()
	band.color = Color(UI.INK, 0.91)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 85
	add_child(band)
	var heading := UI.label("%02d    %s    /    %s" % [row.id, String(row.capitulo).to_upper(), row.nome], UI.HEAD, 35)
	heading.position = Vector2(48, 18)
	add_child(heading)
	_caption = UI.label(String(row.cidade).to_upper(), UI.MED, 23, UI.TEAL)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.offset_left = -220
	_caption.offset_right = 220
	_caption.offset_top = 29
	add_child(_caption)
	_skip = UI.button("", skip)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_skip.offset_left = -338
	_skip.offset_right = -44
	_skip.offset_top = 15
	_skip.offset_bottom = 69
	_skip.focus_mode = Control.FOCUS_NONE
	add_child(_skip)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.panel(18, UI.PANEL, UI.EDGE, 20, 18))
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	frame.offset_left = -540
	frame.offset_right = 540
	frame.offset_bottom = -45
	frame.offset_top = -45
	frame.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(frame)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 10)
	frame.add_child(_menu)
	frame.hide()


func _input(ev: InputEvent) -> void:
	if not _active:
		return
	Pad.note(ev)
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("pausar"):
		get_viewport().set_input_as_handled()
		skip()
	elif _box.visible and (ev.is_action_pressed("interagir") or ev.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_box.advance()
	elif _box.visible and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if not _skip.get_global_rect().has_point(ev.position):
			get_viewport().set_input_as_handled()
			_box.advance()
	elif _menu.is_visible_in_tree() and ev.is_action_pressed("interagir"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and _menu.is_ancestor_of(focused) and not focused.disabled:
			get_viewport().set_input_as_handled()
			focused.pressed.emit()


func _advanced() -> void:
	_next(_nodes[_current].next)


func _next(id: String, fast := false) -> void:
	while true:
		_current = id
		var node: Dictionary = _nodes[id]
		if node.has("end"):
			_return(false)
			return
		if node.has("choices"):
			_offer(node.choices)
			return
		if not fast and DialogueGraph.eligible(node, _state):
			_speaker = node.speaker
			_gesture = node.gesture
			_box.show_line(_speaker, node.line, node.expr)
			_skip.text = "%s    Pular cena" % (Pad.label("b") if Pad.active else "Esc")
			_frame(node.remote)
			return
		id = node.next


func _offer(branches: Array) -> void:
	_speaker = ""
	_gesture = ""
	_caption.text = "SUA DECISÃO"
	_skip.text = "%s    Sair sem decidir" % (Pad.label("b") if Pad.active else "Esc")
	_menu.get_parent().show()
	# Até quem pula as falas lê o aviso na própria decisão. A primeira
	# opção, que recebe o foco, sempre permite sair do encontro.
	if not _warning.is_empty():
		var warning := UI.label(_warning, UI.BODY, 26, UI.GOLD)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_menu.add_child(warning)
		warning_presented.emit()
	var first: Button
	for branch: Dictionary in branches:
		var opt: Dictionary = branch.option
		var btn := UI.button(opt.texto, _pick.bind(branch))
		btn.disabled = not DialogueGraph.available(opt, _state)
		if btn.disabled:
			btn.text += "    ·    " + String(opt.motivo)
		elif not first:
			first = btn
		btn.add_theme_font_size_override("font_size", 25)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_menu.add_child(btn)
	if first:
		first.grab_focus()


func _pick(branch: Dictionary) -> void:
	if not _active or _selected != "" or not DialogueGraph.available(branch.option, _state):
		return
	_selected = branch.option.id
	_menu.get_parent().hide()
	_caption.text = "DECISÃO    /    " + String(branch.option.texto).to_upper()
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_next(branch.to)


func skip() -> void:
	if not _active:
		return
	if _menu.is_visible_in_tree():
		_return(true)
	else:
		_box.cancel()
		_box.cinematic = true
		_next(_current, true)


func _return(canceled: bool) -> void:
	close()
	completed.emit(_selected, canceled)


func close() -> void:
	if not _active:
		return
	_active = false
	hide()
	_box.finished.disconnect(_advanced)
	_box.cancel()
	_box.reparent(_host, false)
	_host.move_child(_box, _box_index)
	_host.visible = _snapshot.host
	if _snapshot.has("player_visible"):
		_player.visible = _snapshot.player_visible
	var cam := _camera.cam
	cam.global_transform = _snapshot.xf
	cam.projection = _snapshot.projection
	cam.size = _snapshot.size
	cam.fov = _snapshot.fov
	cam.near = _snapshot.near
	cam.far = _snapshot.far
	_camera.set_silhouette(_player.mode in [Player.FOOT, Player.USE, Player.SLEEP])
	_player.rotation.y = _snapshot.yaw
	_player.anim.set_pose(_snapshot.pose, 0.22)
	_player.anim.talking = _snapshot.talk
	_player.anim.smile = _snapshot.smile
	get_tree().paused = _snapshot.paused


func _opposite() -> Node3D:
	for actor: Node3D in _actors.values():
		if actor.visible:
			return actor
	return _player


func _process(delta: float) -> void:
	if not _active:
		return
	if not _memorial.is_empty():
		_memorial_tick(delta)
		return
	var partner: Node3D = _actors.get(_speaker, _opposite())
	if not partner.visible:
		partner = _opposite()
	var offset := partner.global_position - _player.global_position
	if offset.length_squared() > 0.001:
		_player.rotation.y = lerp_angle(_player.rotation.y, atan2(offset.x, offset.z), minf(delta * 8.5, 1.0))
	ACTOR.direct(_player.anim, delta, _speaker == PROTAGONIST, _box.current_expr if _speaker == PROTAGONIST else "", _gesture)
	for actor: Node3D in _actors.values():
		actor._assemble()
		var target := _player if _speaker == PROTAGONIST or actor == partner else partner
		actor.perform(delta, target.global_position, _gesture)
	if not _still and _shot_time >= 0.0:
		_shot_time += delta
		_camera.cam.fov = _shot_start - smoothstep(0.0, 3.8, _shot_time) * 2.6


## A linha de ação conserva o interlocutor do mesmo lado da tela. A lente se move
## somente no espaço livre ligado ao jogador. Dentro, permanece a câmera de jogo.
func _frame(remote: bool) -> void:
	_shot_time = -1.0
	if not _memorial.is_empty():
		_memorial_frame()
		return
	if _still or _camera.indoor:
		return
	var other: Node3D = _actors.get(_speaker, _opposite())
	var from := _player.global_position + Vector3.UP * 1.44
	var to := other.global_position + Vector3.UP * 1.44 if other.visible else from
	var reverse := _speaker == PROTAGONIST or remote
	var focus := from if reverse else to
	var wide := _current.begins_with("m") and not _current.contains("_") and from != to
	if wide:
		focus = from.lerp(to, 0.5)
	var side := _axis.cross(Vector3.UP)
	var space := _player.get_world_3d().direct_space_state
	var cam := _camera.cam
	for arc in [0.0, 0.35, -0.48, 0.82]:
		var back := (side * 0.85 + _axis * (0.0 if wide else (0.85 if reverse else -0.85))).normalized()
		back = back.rotated(Vector3.UP, float(arc))
		var eye := focus + back * (3.15 if wide else 1.83) + Vector3.UP * 0.22
		if not _clear(space, from, eye) or not _clear(space, eye, focus):
			continue
		_camera.set_silhouette(false)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.09
		_shot_start = 47.0 if wide else 41.0
		cam.fov = _shot_start
		cam.look_at_from_position(eye, focus - Vector3.UP * (0.34 if wide else 0.10), Vector3.UP)
		_shot_time = 0.0
		return


func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.19
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, a)
	q.motion = b - a
	q.collision_mask = 1 | Door.LAYER_CAMERA
	var sweep := space.cast_motion(q)
	return sweep.size() == 2 and sweep[0] >= 1.0


## A câmera visita o farol na cidade que já está montada. O corpo do jogador,
## o relógio e a simulação ficam na última hora do turno, fora do plano.
func _prepare_memorial(game: Node) -> void:
	_camera.set_silhouette(false)
	_snapshot["player_visible"] = _player.visible
	_player.hide()
	_mourner = _actors.get(_memorial.ator)
	var point: Array = DB.story.missoes[56].destino.ponto
	_memorial_pos = Vector3(point[0], 0, point[1])
	if "city" in game and game.city and game.city.terrain:
		_memorial_pos.y = game.city.terrain.height(point[0], point[1])
		var cast := PhysicsRayQueryParameters3D.create(_memorial_pos + Vector3.UP * 1.5,
				_memorial_pos - Vector3.UP * 1.5, 1)
		var floor_hit := _player.get_world_3d().direct_space_state.intersect_ray(cast)
		if not floor_hit.is_empty():
			_memorial_pos.y = floor_hit.position.y + 0.02
	if _mourner:
		_mourner.global_position = _memorial_pos
		_mourner.rotation.y = 0.93
		_mourner._placed = true
		_mourner.visible = _mourner._anim != null
		# A montagem do corpo corre em outra thread. O tempo de leitura
		# começa quando Rô e o abridor estão em cena. Pular continua ativo.
		_box.cinematic = false
	_caption.text = _memorial.titulo
	_camera.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.cam.near = 0.09


func _memorial_frame() -> void:
	var close_up := _current != "m57_despedida" and not _still
	# A torre de dezoito metros fica sete metros a oeste da marca de Rô.
	var target := _memorial_pos + (Vector3.UP * 1.32 if close_up else Vector3(-2.8, 6.7, 0.0))
	var eye := _memorial_pos + (Vector3(2.2, 1.58, 0.8) if close_up else Vector3(11.6, 3.4, 9.4))
	_camera.cam.look_at_from_position(eye, target, Vector3.UP)
	_camera.cam.fov = 44.0 if close_up else 68.0


func _memorial_tick(delta: float) -> void:
	if not _mourner:
		return
	_mourner._assemble()
	if not _mourner._anim:
		return
	if not _opener:
		_opener = BoneAttachment3D.new()
		_mourner._anim.sk.add_child(_opener)
		_opener.bone_idx = HumanBuilder.MAO_E
		var ring := TorusMesh.new()
		ring.inner_radius = 0.016
		ring.outer_radius = 0.024
		ring.rings = 16
		ring.ring_segments = 6
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color("ded2b8")
		steel.metallic = 0.8
		steel.roughness = 0.32
		var head := MeshInstance3D.new()
		head.mesh = ring
		head.material_override = steel
		head.rotation.x = PI * 0.5
		head.position = Vector3(0, -0.16, 0.03)
		_opener.add_child(head)
		var grip := MeshInstance3D.new()
		var handle := BoxMesh.new()
		handle.size = Vector3(0.023, 0.12, 0.012)
		grip.position = Vector3(0, -0.08, 0.03)
		grip.mesh = handle
		grip.material_override = steel
		_opener.add_child(grip)
		_box.cinematic = true
	_mourner.perform(delta, _memorial_pos + Vector3(2.0, 0, 1.4), _gesture)
