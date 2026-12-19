class_name CameraRig
extends Node3D
## A gerencial mantém o enquadramento e os controles do protótipo. As câmeras próximas
## acompanham a representação já interpolada do chefe e reutilizam a navegação do escritório.

enum Mode { GERENCIAL, TERCEIRA, PRIMEIRA, CINEMA, OBSERVAR }

signal clicked(screen_pos: Vector2)
signal mode_changed(mode: int)

const UI := preload("res://scripts/ui/office_theme.gd")
const LABELS := ["Gerencial", "Terceira pessoa", "Primeira pessoa", "Cinema", "Observar"]
## V alterna só as três primeiras; C liga o cinema e O a observação de quem está na ficha.
const V_CYCLE := 3
const BLEND_TIME := 0.7
const PLAYER_LAYER := 20
const CUT_HEIGHT := 1.05
const WALL_HALF := 0.065
const ARM_PADDING := 0.14
const STEP_DISTANCE := 0.64
const STEP_PERIOD := 0.16
const SENSITIVITY := 0.0027

var target := Vector3.ZERO
var yaw := deg_to_rad(-35.0)
var pitch := deg_to_rad(-48.0)
var distance := 22.0
var bounds := AABB(Vector3(-5, 0, -5), Vector3(40, 3, 40))
var follow: Node3D = null
static var focus := Vector3.ZERO
static var cutaway_enabled := true

var conversation := preload("res://scripts/world/conversation_camera.gd").new()
var cam: Camera3D
var mode := Mode.GERENCIAL
var management_full_walls := false
var _player: Worker
var _layout: OfficeLayout
var _walls: Array[AABB] = []
var _arm_boxes: Array[AABB] = []
var _player_body: Node3D
var _mask := 0
var _world_blocked := false
var _mouse_owned := false
var _rot := false
var _pan := false
var _world_pressed := false
var _press_pos := Vector2.ZERO
var _smooth_target := Vector3.ZERO
var _smooth_dist := 22.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _view_distance := 2.7
## Câmeras de mostrar: cinema (órbita lenta com troca de assunto e desfoque) e observação (por cima
## do ombro de um funcionário). `subject` é quem a câmera mostra; sem ninguém, o cinema escolhe.
var subject: Node3D = null
var _cine_t := 0.0
var _cine_yaw := 0.0
var _cine_subject: Node3D = null
var _cine_next := 0.0
var _show_pos := Vector3.INF
var _show_look := Vector3.INF
var _blend_from := Transform3D.IDENTITY
var _blend_t := 1.0
var _arm_len := 0.0
var _view_y := 0.0
var _step_left := 0.0
var _step_goal := Vector3.INF
var _port: PanelContainer
var _buttons: Array[Button] = []
var _wall_button: Button
var _crosshair: Label


func _ready() -> void:
	# Depois do Game e de seus Workers, para não seguir o quadro anterior do chefe.
	process_priority = 8
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.1
	cam.far = 1500.0
	add_child(cam)
	cam.make_current()
	_mask = cam.cull_mask
	_smooth_target = target
	_smooth_dist = distance
	_sync_cutaway()
	_apply_management()


func configure_player(player: Worker, layout: OfficeLayout) -> void:
	_player = player
	_layout = layout
	_build_collision()
	_mark_geometry(_player)
	_player_body = _player.body
	if _port == null:
		_build_controls()


func look_at_point(p: Vector3, dist := -1.0) -> void:
	target = p
	if dist > 0.0:
		distance = dist


func is_management() -> bool:
	return mode == Mode.GERENCIAL


func is_show() -> bool:
	return mode == Mode.CINEMA or mode == Mode.OBSERVAR


func is_mouse_look_active() -> bool:
	return _mouse_owned


func set_mode(next: int) -> bool:
	if next < Mode.GERENCIAL or next > Mode.OBSERVAR or not is_instance_valid(_player):
		return false
	if _world_blocked or _text_editing():
		return false
	if conversation.active:
		conversation.dismiss(self)
	if next == mode:
		return true
	var from_management := is_management()
	# transição: a câmera sai de onde está e desliza até o novo enquadramento
	_blend_from = cam.global_transform
	_blend_t = 0.0
	_release_mouse()
	_reset_mouse_gestures()
	if from_management:
		# O avatar olha para +Z e a Camera3D, para -Z. Não use o giro da vista aérea.
		_look_yaw = wrapf(_player.rotation.y + PI, -PI, PI)
	_look_pitch = deg_to_rad(-16.0) if next == Mode.TERCEIRA else 0.0
	mode = next
	_step_left = 0.0
	_step_goal = Vector3.INF
	_sync_cutaway()
	cam.attributes = null
	if is_management():
		cam.fov = 42.0
		cam.near = 0.1
		cam.cull_mask = _mask
		_apply_management()
	elif is_show():
		cam.fov = 38.0 if mode == Mode.CINEMA else 55.0
		cam.near = 0.05
		cam.cull_mask = _mask
		cam.set_cull_mask_value(PLAYER_LAYER, true)
		_show_pos = Vector3.INF
		_cine_t = 0.0
		_cine_next = 0.0
		_cine_yaw = randf() * TAU
		if mode == Mode.CINEMA and GraphicsQuality.current_id() in ["alta", "ultra"]:
			var at := CameraAttributesPractical.new()
			at.dof_blur_far_enabled = true
			at.dof_blur_far_distance = 4.5
			at.dof_blur_far_transition = 4.0
			at.dof_blur_amount = 0.06
			cam.attributes = at
		_apply_show_view(0.0)
	else:
		cam.fov = 68.0 if mode == Mode.TERCEIRA else 72.0
		cam.near = 0.045
		_apply_player_view(0.0, true)
		if mode == Mode.PRIMEIRA:
			_capture_mouse()
	_refresh_controls()
	mode_changed.emit(mode)
	return true


func set_world_input_blocked(blocked: bool) -> void:
	if _world_blocked == blocked:
		return
	_world_blocked = blocked
	if blocked:
		_release_mouse()
		_reset_mouse_gestures()
		_step_left = 0.0
		_step_goal = Vector3.INF
	_refresh_controls()


func _text_editing() -> bool:
	var control := get_viewport().gui_get_focus_owner()
	return control is LineEdit or control is TextEdit


func set_full_walls(show_full: bool) -> bool:
	if not is_management() or _world_blocked or _text_editing():
		return false
	management_full_walls = show_full
	_sync_cutaway()
	_refresh_controls()
	return true


func _sync_cutaway() -> void:
	cutaway_enabled = is_management() and not management_full_walls and not conversation.active
	# Mantém o building_id de produção: só muda a altura máxima do recorte.
	var height := CUT_HEIGHT if cutaway_enabled or _layout == null else _layout.height + 1.0
	RenderingServer.global_shader_parameter_set("cv_cut_height", height)


func _capture_mouse() -> void:
	if mode == Mode.PRIMEIRA and not _world_blocked and not _text_editing():
		_mouse_owned = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_controls()


func _release_mouse() -> void:
	if _mouse_owned:
		_mouse_owned = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_controls()


func _reset_mouse_gestures() -> void:
	_rot = false
	_pan = false
	_world_pressed = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_mouse()
		_reset_mouse_gestures()


func _exit_tree() -> void:
	_release_mouse()
	if not cutaway_enabled:
		cutaway_enabled = true
		RenderingServer.global_shader_parameter_set("cv_cut_height", CUT_HEIGHT)


func _input(e: InputEvent) -> void:
	# Limpa botão do meio/direito ainda que a soltura caia em cima do HUD.
	if e is InputEventMouseButton and not e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_rot = false
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_pan = false
	if not is_instance_valid(_player) or _world_blocked or _text_editing():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if conversation.active and e.keycode in [KEY_ESCAPE, KEY_C]:
			conversation.dismiss(self)
			if mode == Mode.CINEMA:
				set_mode(Mode.GERENCIAL)
			get_viewport().set_input_as_handled()
			return
		if conversation.active and e.keycode in [KEY_A, KEY_W, KEY_S, KEY_D, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_B]:
			conversation.dismiss(self)
		if e.keycode == KEY_V:
			set_mode((mode + 1) % V_CYCLE if mode < V_CYCLE else Mode.GERENCIAL)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_C:
			set_mode(Mode.GERENCIAL if mode == Mode.CINEMA else Mode.CINEMA)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_O:
			set_mode(Mode.GERENCIAL if mode == Mode.OBSERVAR else Mode.OBSERVAR)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_B and is_management():
			set_full_walls(not management_full_walls)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_ESCAPE and not is_management():
			# O jogo consome Esc para cancelar o uso do móvel antes de trocar a vista.
			if _player.sim != null and _player.sim.boss.task.has("object_index"):
				return
			set_mode(Mode.GERENCIAL)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_TAB and mode == Mode.PRIMEIRA:
			if _mouse_owned:
				_release_mouse()
			else:
				_capture_mouse()
			_world_pressed = false
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and mode == Mode.PRIMEIRA and _mouse_owned:
		_look_yaw = wrapf(_look_yaw - e.screen_relative.x * SENSITIVITY, -PI, PI)
		_look_pitch = clampf(_look_pitch - e.screen_relative.y * SENSITIVITY, deg_to_rad(-75), deg_to_rad(75))
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if _world_blocked or _text_editing():
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if conversation.active and mb.pressed:
			conversation.dismiss(self)
			if mode == Mode.CINEMA:
				set_mode(Mode.GERENCIAL)
			# O ponto do clique pertence à câmera que saiu da tela.
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_world_pressed = false
				get_viewport().set_input_as_handled()
				return
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				if mb.pressed and mode == Mode.PRIMEIRA:
					_capture_mouse()
					get_viewport().set_input_as_handled()
				else:
					_rot = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_pan = mb.pressed and is_management()
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					if is_management():
						distance = maxf(3.0, distance * 0.88)
					elif mode == Mode.TERCEIRA:
						_view_distance = maxf(1.25, _view_distance - 0.26)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					if is_management():
						distance = minf(60.0, distance * 1.13)
					elif mode == Mode.TERCEIRA:
						_view_distance = minf(4.25, _view_distance + 0.26)
			MOUSE_BUTTON_LEFT:
				var pos := get_viewport().get_visible_rect().get_center() if _mouse_owned else mb.position
				if mb.pressed:
					_press_pos = pos
					_world_pressed = true
				else:
					if _world_pressed and pos.distance_to(_press_pos) < 6.0:
						clicked.emit(pos)
					_world_pressed = false
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if is_management():
			if _rot:
				yaw -= mm.relative.x * 0.006
				pitch = clampf(pitch - mm.relative.y * 0.005, deg_to_rad(-85), deg_to_rad(-12))
			elif _pan:
				_pan_by(Vector2(-mm.relative.x, -mm.relative.y) * distance * 0.0016)
				follow = null
		elif mode == Mode.TERCEIRA and _rot:
			_look_yaw = wrapf(_look_yaw - mm.screen_relative.x * SENSITIVITY, -PI, PI)
			_look_pitch = clampf(_look_pitch - mm.screen_relative.y * SENSITIVITY, deg_to_rad(-55), deg_to_rad(16))


func _key_vector() -> Vector2:
	var k := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): k.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): k.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): k.y += 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): k.y -= 1
	return k


func _pan_by(d: Vector2) -> void:
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	target += right * d.x - fwd * d.y


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.001)
	if conversation.frame(self, dt):
		return
	if is_show():
		_apply_show_view(dt)
		_blend_transition(dt)
		return
	if not is_management():
		if is_instance_valid(_player):
			_apply_player_view(dt)
		_blend_transition(dt)
		return
	if not _world_blocked and not _text_editing():
		var k := _key_vector()
		if k != Vector2.ZERO:
			_pan_by(Vector2(k.x, -k.y) * distance * 0.9 * dt)
			follow = null
		if Input.is_key_pressed(KEY_BRACKETLEFT): yaw += 1.6 * dt
		if Input.is_key_pressed(KEY_BRACKETRIGHT): yaw -= 1.6 * dt
	if is_instance_valid(follow):
		target = follow.global_position
	target = Vector3(clampf(target.x, bounds.position.x, bounds.end.x), clampf(target.y, 0.0, 2.0), clampf(target.z, bounds.position.z, bounds.end.z))
	_smooth_target = _smooth_target.lerp(target, 1.0 - exp(-10.0 * dt))
	_smooth_dist = lerpf(_smooth_dist, distance, 1.0 - exp(-10.0 * dt))
	_apply_management()
	_blend_transition(dt)


## Mistura o enquadramento anterior com o novo depois de trocar de câmera (sem corte seco).
func _blend_transition(dt: float) -> void:
	if _blend_t >= 1.0:
		return
	_blend_t = minf(_blend_t + dt / BLEND_TIME, 1.0)
	var k := smoothstep(0.0, 1.0, _blend_t)
	cam.global_transform = _blend_from.interpolate_with(cam.global_transform, k)


func _show_subject() -> Node3D:
	if is_instance_valid(subject) and subject.is_visible_in_tree():
		return subject
	if mode == Mode.OBSERVAR:
		return _player
	# cinema sem assunto: a cada 12 s escolhe alguém que está trabalhando, conversando ou andando
	if _cine_t >= _cine_next or not is_instance_valid(_cine_subject) or not _cine_subject.is_visible_in_tree():
		var pool: Array = []
		for n: Node in get_tree().get_nodes_in_group("work_day_workers"):
			if n is Node3D and (n as Node3D).is_visible_in_tree() and n != _cine_subject:
				pool.append(n)
		if not pool.is_empty():
			_cine_subject = pool[randi() % pool.size()]
			_cine_yaw = randf() * TAU
			_show_pos = Vector3.INF
			_blend_from = cam.global_transform
			_blend_t = 0.35
		_cine_next = _cine_t + 12.0
	return _cine_subject if is_instance_valid(_cine_subject) else _player


func _apply_show_view(dt: float) -> void:
	var subj := _show_subject()
	if not is_instance_valid(subj):
		return
	_cine_t += dt
	var hh := 1.65
	var seat := 0.0
	if subj is Worker:
		var w := subj as Worker
		hh = w.head_h
		if is_instance_valid(w.anim):
			seat = w.anim._cur_root.y
	var head := subj.global_position + Vector3(0, hh * 0.92 + seat, 0)
	var fwd := subj.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var wished: Vector3
	var look_at_p: Vector3
	if mode == Mode.CINEMA:
		# órbita lenta, raio e altura respirando, olhar um pouco à frente do rosto
		var a := _cine_yaw + _cine_t * 0.11
		var r := 2.3 + 0.55 * sin(_cine_t * 0.21)
		wished = head + Vector3(sin(a) * r, 0.12 + 0.32 * sin(_cine_t * 0.17), cos(a) * r)
		look_at_p = head - Vector3(0, 0.12, 0) + fwd * 0.25
	else:
		var right := Vector3.UP.cross(fwd).normalized()
		wished = head - fwd * 1.15 - right * 0.38 + Vector3(0, 0.18, 0)
		look_at_p = head + fwd * 1.6 - Vector3(0, 0.35 + seat * 0.2, 0)
	wished.y = clampf(wished.y, 0.45, (_layout.height if _layout != null else 3.0) - 0.25)
	# colisão: recolhe o braço antes de atravessar parede ou móvel alto
	var allowed := _arm_limit(head, wished)
	var dir := (wished - head).normalized()
	var pos := head + dir * maxf(allowed, 0.35)
	var f := 1.0 if dt <= 0.0 or _show_pos == Vector3.INF else 1.0 - exp(-4.0 * dt)
	_show_pos = pos if _show_pos == Vector3.INF else _show_pos.lerp(pos, f)
	_show_look = look_at_p if _show_look == Vector3.INF or f >= 1.0 else _show_look.lerp(look_at_p, 1.0 - exp(-6.0 * dt))
	cam.global_position = _show_pos
	if _show_pos.distance_to(_show_look) > 0.05:
		cam.look_at(_show_look, Vector3.UP)
	if cam.attributes is CameraAttributesPractical:
		(cam.attributes as CameraAttributesPractical).dof_blur_far_distance = _show_pos.distance_to(head) + 1.2
	focus = head
	RenderingServer.global_shader_parameter_set("cv_focus", focus)


func _apply_management() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	cam.global_position = _smooth_target + dir * _smooth_dist
	cam.look_at(_smooth_target, Vector3.UP)
	focus = _smooth_target
	RenderingServer.global_shader_parameter_set("cv_focus", focus)


func snap() -> void:
	_smooth_target = target
	_smooth_dist = distance
	if is_management():
		_apply_management()
	elif is_instance_valid(_player):
		_apply_player_view(0.0, true)


func _mark_geometry(node: Node) -> void:
	for child: Node in node.get_children():
		if child is VisualInstance3D:
			var visual := child as VisualInstance3D
			visual.set_layer_mask_value(1, false)
			visual.set_layer_mask_value(PLAYER_LAYER, true)
		_mark_geometry(child)


func _apply_player_view(dt: float, immediately := false) -> void:
	if _player.body != _player_body:
		_player_body = _player.body
		if is_instance_valid(_player_body):
			_mark_geometry(_player_body)
	var base := _player.global_position
	var seated_offset := _player.anim._cur_root.y if is_instance_valid(_player.anim) else 0.0
	var wanted_y := _player.head_h - 0.13 + seated_offset if mode == Mode.PRIMEIRA else 1.23 + seated_offset * 0.75
	wanted_y = clampf(wanted_y, 0.58, _layout.height - 0.30)
	_view_y = wanted_y if immediately else lerpf(_view_y, wanted_y, 1.0 - exp(-12.0 * dt))
	var eye := base + Vector3.UP * _view_y
	var look := Basis.from_euler(Vector3(_look_pitch, _look_yaw, 0.0))
	focus = eye
	RenderingServer.global_shader_parameter_set("cv_focus", focus)
	cam.global_basis = look
	if mode == Mode.PRIMEIRA:
		cam.global_position = eye
		cam.set_cull_mask_value(PLAYER_LAYER, false)
		return
	var wished := eye + look.z * _view_distance + look.x * 0.28
	wished.y = clampf(wished.y, 0.30, _layout.height - 0.20)
	var arm := wished - eye
	var allowed := _arm_limit(eye, wished)
	# Recolhe imediatamente na quina, estende suavemente ao sair. O pivô usa
	# a posição do Worker, já suavizada, para não aplicar um segundo atraso em X/Z.
	_arm_len = allowed if immediately else minf(allowed, lerpf(_arm_len, allowed, 1.0 - exp(-9.5 * dt)))
	cam.global_position = eye + arm.normalized() * _arm_len
	if _arm_len > 0.08:
		cam.look_at(eye, Vector3.UP)
	cam.set_cull_mask_value(PLAYER_LAYER, _arm_len > 0.36)


func _segment_box(a: Vector2, b: Vector2, low: float, high: float, padding: float) -> AABB:
	var mi := a.min(b)
	var ma := a.max(b)
	return AABB(Vector3(mi.x - padding, low, mi.y - padding), Vector3(ma.x - mi.x + 2.0 * padding, high - low, ma.y - mi.y + 2.0 * padding))


func _build_collision() -> void:
	# O cenário usa malhas batched, sem physics bodies. Proxies do layout,
	# com pad para o plano próximo, evitam duplicar malhas ou um SpringArm sem colisores.
	_walls.clear()
	_arm_boxes.clear()
	for w: Dictionary in _layout.walls:
		_walls.append(_segment_box(w["a"], w["b"], 0.0, _layout.height, WALL_HALF))
	for d: Dictionary in _layout.doors:
		var a: Vector2 = d["a"]
		var b: Vector2 = d["b"]
		var frame := (b - a).normalized() * 0.085
		_walls.append(_segment_box(a, a + frame, 0.0, 2.15, WALL_HALF))
		_walls.append(_segment_box(b - frame, b, 0.0, 2.15, WALL_HALF))
		if _layout.height > 2.15:
			_walls.append(_segment_box(a, b, 2.15, _layout.height, WALL_HALF))
	for wall: AABB in _walls:
		_arm_boxes.append(wall.grow(ARM_PADDING))
	for f: Dictionary in _layout.furniture:
		var xf: Transform3D = f["xf"]
		var definition: Dictionary = f["def"]
		# Usam o footprint sólido e a altura nominal da receita, não as malhas individuais.
		var h := clampf(float(definition.get("alt", 1.0)), 0.35, _layout.height)
		for rec: Array in definition.get("bloqueia", []):
			var box := AABB(Vector3(rec[0], 0.0, rec[1]), Vector3(float(rec[2]) - float(rec[0]), h, float(rec[3]) - float(rec[1])))
			_arm_boxes.append((xf * box).grow(ARM_PADDING))


func add_view_blocks(boxes: Array[AABB]) -> void:
	# Preservar o alinhamento wall->proxy: os móveis ficam depois de todas as paredes.
	for box: AABB in boxes:
		_arm_boxes.insert(_walls.size(), box.grow(ARM_PADDING))
		_walls.append(box)


func _arm_limit(origin: Vector3, wished: Vector3) -> float:
	var limit := origin.distance_to(wished)
	for i in _arm_boxes.size():
		var box: AABB = _arm_boxes[i]
		# O olho pode ficar na margem inflada de uma parede ao virar uma quina.
		# Use a parede real em vez de liberar o braço através dela.
		if box.has_point(origin):
			if i >= _walls.size():
				continue # cadeira/mesa que já contém o pivô
			box = _walls[i]
			if box.has_point(origin):
				return 0.0
		var hit: Variant = box.intersects_segment(origin, wished)
		if hit is Vector3:
			limit = minf(limit, maxf(0.0, origin.distance_to(hit) - 0.035))
	return limit


func _wall_clear(from: Vector3, to: Vector3) -> bool:
	for box: AABB in _walls:
		if box.intersects_segment(from, to) is Vector3:
			return false
	return true


func interaction_visible(world_pos: Vector3) -> bool:
	return is_management() or is_show() or _wall_clear(cam.global_position, world_pos)


func step_player_navigation(sim: OfficeSim, dt: float, clock_running: bool) -> void:
	if is_management() or is_show() or _world_blocked or _text_editing() or not clock_running:
		return
	var keys := _key_vector()
	if keys == Vector2.ZERO:
		_step_left = 0.0
		return
	_step_left -= dt
	if _step_left > 0.0:
		return
	_step_left = STEP_PERIOD
	var b: Dictionary = sim.boss
	if not (b["task"] as Dictionary).is_empty():
		return # não interrompe conversa/ação ou ida à mesa pendentes
	var to := _walking_target(b["pos"], keys.normalized())
	if to.is_finite() and (not bool(b["moving"]) or to.distance_to(_step_goal) > 0.21):
		_step_goal = to
		sim.boss_walk_to(to)


func _walking_target(from: Vector3, keys: Vector2) -> Vector3:
	var look := Basis(Vector3.UP, _look_yaw)
	var direction := look.x * keys.x - look.z * keys.y
	var result := Vector3.INF
	var got_free := false
	for i in range(1, 9):
		var p := from + direction * STEP_DISTANCE * float(i) / 8.0
		if p.x < 0.09 or p.x >= float(_layout.W) - 0.09 or p.z < 0.09 or p.z >= float(_layout.D) - 0.09:
			break
		if not _wall_clear(from + Vector3.UP * 0.85, p + Vector3.UP * 0.85):
			break
		if _layout.nav.is_point_solid(_layout.to_cell(p)):
			if got_free:
				break
			continue # pode começar na vaga de uma cadeira; só aceita um destino livre
		got_free = true
		if i >= 2:
			result = p
	return result


func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var root := Control.new()
	root.theme = UI.create(true)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_port = PanelContainer.new()
	_port.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_port)
	_port.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_port.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_port.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_port.offset_left = -185
	_port.offset_right = 185
	_port.offset_top = -76
	_port.offset_bottom = -14
	_port.add_theme_stylebox_override("panel", UI.housing(7, 6))
	var row := HBoxContainer.new()
	_port.add_child(row)
	var tips := ["V alterna a câmera. Botão direito ou [ e ] giram", "WASD anda e o botão direito gira", "WASD anda e Tab libera o cursor", "C ou Esc para voltar", "Segue a pessoa da ficha. O ou Esc para voltar"]
	for i in LABELS.size():
		var button := Button.new()
		button.name = "Modo%d" % i
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		UI.key(button, UI.Icon.PLAN + i, LABELS[i] + "  ·  " + tips[i], 50, 44, 29)
		button.pressed.connect(func() -> void:
			if i == Mode.CINEMA and conversation.active:
				conversation.dismiss(self)
				if mode == Mode.CINEMA:
					set_mode(Mode.GERENCIAL)
			else:
				set_mode(i)
			_refresh_controls())
		row.add_child(button)
		_buttons.append(button)
	_wall_button = Button.new()
	_wall_button.name = "ParedesInteiras"
	_wall_button.toggle_mode = true
	UI.key(_wall_button, UI.Icon.WALLS, "Paredes inteiras ou recortadas (B)", 50, 44, 29)
	_wall_button.focus_mode = Control.FOCUS_NONE
	_wall_button.toggled.connect(func(on: bool) -> void: set_full_walls(on); _refresh_controls())
	row.add_child(_wall_button)
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	_crosshair.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_crosshair.add_theme_constant_override("shadow_offset_x", 1)
	_crosshair.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(_crosshair)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -14
	_crosshair.offset_right = 14
	_crosshair.offset_top = -13
	_crosshair.offset_bottom = 13
	_refresh_controls()


func _refresh_controls() -> void:
	if not is_instance_valid(_port):
		return
	_port.visible = not _world_blocked
	var highlighted := Mode.CINEMA if conversation.active else mode
	_buttons[Mode.CINEMA].tooltip_text = "Diálogo · C ou Esc para voltar" if conversation.available else "Cinema · C ou Esc para voltar"
	for i in _buttons.size():
		var key: Button = _buttons[i]
		key.set_pressed_no_signal(i == highlighted)
		key.text = ("DIÁLOGO" if conversation.active else str(LABELS[i]).to_upper()) if i == highlighted else ""
		key.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == highlighted else HORIZONTAL_ALIGNMENT_CENTER
	_wall_button.visible = is_management()
	_wall_button.set_pressed_no_signal(management_full_walls)
	_crosshair.visible = _mouse_owned and not _world_blocked
