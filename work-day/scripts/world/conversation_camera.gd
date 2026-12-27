extends RefCounted
## O encontro usa o mesmo olho e a mesma colisão das demais vistas.
## O modo, o seguimento e o zoom do jogador continuam onde estavam.
const UI := preload("res://scripts/ui/office_theme.gd")
var _caption: Label
var active := false
var available := false
var chatting := false
var _first: Worker
var _second: Worker
var _saved := {}
var _key := ""
var _skipped := ""
var _side := Vector3.ZERO
var _distance := 0.0
var _aim := Vector3.ZERO
var _cover := 0.0
var _time := 0.0


func prepare(rig: CameraRig, game: Node, blocked: bool) -> void:
	var chat: OfficeChatOverlay = game._chat_overlay
	var first: Worker = game.boss_w
	var sim: OfficeSim = game.sim
	var turn := {}
	if chat != null:
		turn = {"other": chat._chat._target, "since": -1}
	elif not blocked:
		turn = sim.encounter("boss")
		if turn.is_empty() and game.selected != "" and game.workers.has(game.selected):
			first = game.workers[game.selected]
			turn = sim.encounter(game.selected)
	var second: Worker = game.workers.get(turn.get("other", ""))
	var ready := is_instance_valid(second) and first.ready_body() and second.ready_body()
	if available != ready:
		available = ready
		rig._refresh_controls()
	if not ready:
		_skipped = ""
		restore(rig)
		return
	var key := "%s/%s/%s" % [first.name, second.name, turn.since]
	var auto: bool = turn.get("player_choice", false) and rig.is_management() and game.speed <= 3.0
	var wanted: bool = chat != null or rig.mode == CameraRig.Mode.CINEMA or (auto and _skipped != key)
	if not wanted or key != _key:
		restore(rig)
	if not wanted:
		return
	var panel: Control = game.hud._panel
	var screen := rig.get_viewport().get_visible_rect().size
	var right := 0.0
	if chat != null:
		right = chat.cover_fraction()
	elif panel.is_visible_in_tree() and panel.global_position.x > screen.x * 0.5:
		right = 1.0 - panel.global_position.x / screen.x
	if not active:
		_key = key
		_first = first
		_second = second
		_side = Vector3.ZERO
		_cover = right
		_time = 0.0
		var cam := rig.cam
		_saved = {"xf":cam.global_transform, "fov":cam.fov, "near":cam.near, "mask":cam.cull_mask, "attrs":cam.attributes}
		cam.near = 0.045
		cam.set_cull_mask_value(CameraRig.PLAYER_LAYER, true)
		cam.attributes = null
		if GraphicsQuality.current_id() in ["alta", "ultra"]:
			var focus := CameraAttributesPractical.new()
			focus.dof_blur_far_enabled = true
			focus.dof_blur_far_transition = 2.2
			focus.dof_blur_amount = 0.065
			cam.attributes = focus
		active = true
		chatting = chat != null
		rig._reset_mouse_gestures()
		rig._sync_cutaway()
		rig._refresh_controls()
	_cover = clampf(right, 0.0, 0.53)
	if not chatting:
		_subtitle(rig, turn, screen)


func _subtitle(rig: CameraRig, turn: Dictionary, screen: Vector2) -> void:
	if _caption == null:
		_caption = Label.new()
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rig._port.get_parent().add_child(_caption)
		_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_caption.add_theme_font_override("font", UI.FACE)
		_caption.add_theme_font_size_override("font_size", 26)
		_caption.add_theme_stylebox_override("normal", UI.box(Color(0.019, 0.052, 0.067, 0.93), 2, Color.TRANSPARENT, 22, 14))
	var speaker := _first if turn.speaking else _second
	var text := str(speaker.sim.boss.fala) if speaker.is_boss else speaker.emp.fala
	_caption.visible = not text.is_empty()
	if _caption.visible:
		var name := "Você" if speaker.is_boss else speaker.emp.apelido
		_caption.text = name + "    " + text
		_caption.add_theme_color_override("font_color", UI.GOLD if speaker.is_boss else UI.PAPER)
		_caption.size.x = minf(812, screen.x * 0.42)
		_caption.size.y = _caption.get_combined_minimum_size().y
		var x := clampf(screen.x * 0.5 * (1.0 - _cover) - _caption.size.x * 0.5, screen.x * 0.24, screen.x * 0.53)
		_caption.position = Vector2(x, screen.y - 176 - _caption.size.y)



func dismiss(rig: CameraRig) -> void:
	_skipped = _key
	restore(rig)


func restore(rig: CameraRig) -> void:
	if not active:
		return
	active = false
	if _caption != null:
		_caption.hide()
	chatting = false
	rig.cam.global_transform = _saved.xf
	rig.cam.fov = _saved.fov
	rig.cam.near = _saved.near
	rig.cam.cull_mask = _saved.mask
	rig.cam.attributes = _saved.attrs
	_saved.clear()
	_first = null
	_second = null
	rig._sync_cutaway()
	rig._refresh_controls()


func _face(w: Worker) -> Vector3:
	var seated := w.anim._cur_root.y if w.anim else 0.0
	return w.global_position + Vector3.UP * (0.92 * w.head_h + seated)


## Experimenta os dois lados do eixo de conversa. Evita uma câmera atrás
## da divisória mesmo que haja espaço diante de só um dos dois rostos.
func _choose(rig: CameraRig, a: Vector3, b: Vector3, center: Vector3, ideal: float) -> void:
	var normal := (b - a).cross(Vector3.UP).normalized()
	if normal.is_zero_approx():
		normal = Vector3.BACK
	var best := -INF
	for angle: float in [0.19, PI - 0.19, -0.34, PI + 0.34, 0.71, PI - 0.71]:
		var direction := normal.rotated(Vector3.UP, angle)
		var wanted := center + direction * ideal + Vector3.UP * 0.18
		var arm := rig._arm_limit(center, wanted)
		var eye := center.move_toward(wanted, arm)
		if arm < 0.65 or not rig._wall_clear(a, eye) or not rig._wall_clear(b, eye):
			continue
		# Prefere o lado que mostra o rosto do interlocutor, sem cortar o chefe.
		var score := minf(arm, ideal) + 0.32 * _second.global_basis.z.dot(direction)
		# Entre dois planos com os rostos livres, prefira o que mostra as
		# mãos. Uma mesa ou monitor junto da lente pode tapar os gestos.
		for face: Vector3 in [a, b]:
			var hands := face - Vector3.UP * 0.57
			if rig._arm_limit(hands, eye) + 0.04 < hands.distance_to(eye):
				score -= 0.52
		if score > best:
			best = score
			_side = direction
			_distance = minf(arm, ideal)
	_aim = center


func frame(rig: CameraRig, dt: float) -> bool:
	if not active:
		return false
	if not is_instance_valid(_first) or not is_instance_valid(_second):
		restore(rig)
		return false
	var a := _face(_first)
	var b := _face(_second)
	var ratio := rig.get_viewport().get_visible_rect().size.aspect()
	var center := (a + b) * 0.5 - Vector3.UP * 0.24
	var span := maxf(0.76 + absf(b.y - a.y) * 0.45, (a.distance_to(b) * 0.5 + 0.51) / (ratio * (1.0 - _cover)))
	if _side.is_zero_approx():
		_choose(rig, a, b, center, span / tan(deg_to_rad(21.0)))
		if _side.is_zero_approx():
			# Cabine sem espaço para ambos. Conserva a visão livre do jogador.
			dismiss(rig)
			return false
	_time += dt
	_aim = _aim.lerp(center, 1.0 - exp(-7.0 * dt))
	var wanted := _aim + _side * (_distance - 0.08 * smoothstep(0.0, 4.0, _time)) + Vector3.UP * 0.18
	var arm := rig._arm_limit(_aim, wanted)
	if arm < 0.6:
		dismiss(rig)
		return false
	var cam := rig.cam
	cam.global_position = _aim.move_toward(wanted, arm)
	cam.fov = clampf(rad_to_deg(2.0 * atan2(span, _distance)), 37.0, 77.0)
	var right := Vector3.UP.cross(_side)
	cam.look_at(_aim + right * _cover * ratio * span)
	if cam.attributes is CameraAttributesPractical:
		cam.attributes.dof_blur_far_distance = arm + 0.69
	CameraRig.focus = _aim
	RenderingServer.global_shader_parameter_set("cv_focus", _aim)
	return true
