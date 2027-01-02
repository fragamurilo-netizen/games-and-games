class_name BeltStage
extends Control
## O cinturão em 3D na vitrine de um menu: fechado, em pé, com o nome do campeão gravado. Gira com o dedo, o mouse ou o
## direcional; parado, balança devagar para a luz correr pelo metal. Um toque chega perto da placa. O gesto na vertical
## continua rolando a página (grupo SIDE, ver TouchScroll).
##
##   lista.add_child(BeltStage.make(OrgLook.top(w), 240.0, {"info": {"name": "Silva", "nation": "BRA", "wins": 2}}))
##
## `want` é o mesmo de BeltStudio.photo: kind, vacant e info. Sem placa de vídeo aparece o desenho simples.

## Quem está neste grupo fica com o arrasto de lado; a rolagem e a troca de seção não o tomam.
const SIDE := &"gira_de_lado"
const TURN := .0085
## Quanto o balanço parado gira para cada lado.
const SWAY := .34

var look := {}
var want := {}
var yaw := 0.0
var _spin := 0.0
var _rest := 9.0
var _age := 0.0
var _close := 0.0
var _near := false
var _held := false
var _moved := Vector2.ZERO
var _belt: Belt3D
var _vp: SubViewport
var _cam: Camera3D
var _task := -1
var _raw := {}
var _style := {}
var _shown := Vector2.INF
var _wait := 0.0
var _flat := false


static func make(p_look: Dictionary, height: float, p_want: Dictionary = {}) -> BeltStage:
	var s := BeltStage.new()
	s.look = p_look
	s.want = p_want
	s.custom_minimum_size = Vector2(0, height)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


## Troca o cinturão da vitrine sem mexer no giro (o editor chama a cada cor escolhida).
func change(p_look: Dictionary, p_want: Dictionary = {}) -> void:
	look = p_look
	want = p_want
	var was := String(_style.get("id", ""))
	_style = BeltDesigns.of(look, String(want.get("kind", "")))
	if _flat:
		queue_redraw()
	elif was == String(_style.id) and _belt != null:
		_dress()
	else:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_raw = {}
		if _vp != null:
			_vp.queue_free()
			_vp = null
			_belt = null
		_load()


func _ready() -> void:
	_style = BeltDesigns.of(look, String(want.get("kind", "")))
	_flat = not BeltStudio.available() or String(_style.id).is_empty()
	mouse_filter = MOUSE_FILTER_IGNORE if _flat else MOUSE_FILTER_PASS
	clip_contents = true
	if _flat:
		set_process(false)
		return
	add_to_group(SIDE)
	focus_mode = Control.FOCUS_ALL
	accessibility_name = I18n.t("Cinturão em 3D")
	tooltip_text = I18n.t("Arraste para girar. Toque para ver de perto.")
	resized.connect(_fit)
	_load()


func _load() -> void:
	if not BeltForge.ready(_style.id):
		_task = WorkerThreadPool.add_task(func() -> void: _raw = BeltForge.read(_style.id), false, "cinturão")


func _dress() -> void:
	_belt.dress(BeltStudio.vacant(_style) if want.get("vacant", false) else _style)
	_belt.engrave(look, BeltDesigns.inscription(want.get("info", {}), _style), 2048 if PcAssets.on() else 1536)
	_shown = Vector2.INF


func _draw() -> void:
	if _flat:
		var w := minf(size.x * .86, size.y / .36 * .8)
		BeltArt.draw_belt(self, Rect2((size - Vector2(w, w * .36)) * .5, Vector2(w, w * .36)), look, bool(want.get("vacant", false)))
	elif _belt != null and _belt.ink.texture != null:
		draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, size), false)
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), UIColors.RED, false, 2.0)


func _build() -> void:
	_belt = Belt3D.make(_style.id)
	if _belt == null:
		_flat = true
		set_process(false)
		queue_redraw()
		return
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.positional_shadow_atlas_size = 0
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 13.0
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_vp.add_child(_cam)
	_vp.add_child(_belt)
	_belt.pose(_belt.standing())
	_belt.mat.set_shader_parameter("luz", Vector3.ONE * 1.28)
	_dress()
	_belt.ink.inked.connect(func(_t: Texture2D) -> void:
		_shown = Vector2.INF
		if Anim.on() and modulate.a > .99 and _age < .1:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, .25))
	_ground()
	_fit()


## Sombra no chão da vitrine, para o cinturão não flutuar.
func _ground() -> void:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(.5, .5)
	soft.fill_to = Vector2(1.0, .5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(0, 0, 0, .72), Color(0, 0, 0, 0)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = soft
	var pane := PlaneMesh.new()
	pane.size = Vector2(.62, .46)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = pane
	floor_.material_override = m
	floor_.position.y = -float(_belt.meta.campos.placa[1]) * .0005 - .012
	_vp.add_child(floor_)


func _fit() -> void:
	if _vp == null or size.x < 8.0 or size.y < 8.0:
		return
	var dense := get_screen_transform().get_scale().x if is_inside_tree() else 1.0
	_vp.size = Vector2i((size * clampf(dense, 1.0, 4.0)).min(Vector2(2600, 1400)))
	_shown = Vector2.INF


func _process(dt: float) -> void:
	if _belt == null:
		if _task >= 0:
			if not WorkerThreadPool.is_task_completed(_task):
				return
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			BeltForge.keep(_raw)
			_raw = {}
		if is_visible_in_tree():
			_build()
		return
	if _belt.ink.texture == null or not is_visible_in_tree() or not get_viewport_rect().intersects(get_global_rect()):
		return
	_age += dt
	_rest = 0.0 if _held else _rest + dt
	if has_focus():
		var push := Input.get_axis(&"ui_left", &"ui_right")
		if absf(push) > .1:
			_rest = 0.0
			_spin = lerpf(_spin, push * 2.6, 1.0 - exp(-8.0 * dt))
	if not _held:
		yaw += _spin * dt
		_spin *= exp(-2.2 * dt)
		# Solto, ele volta de mansinho com a placa para a frente.
		var home := SWAY * sin(_age * .62) if Anim.on() else 0.0
		yaw = lerp_angle(yaw, home, 1.0 - exp(-1.9 * smoothstep(1.6, 4.0, _rest) * dt))
	_close = move_toward(_close, 1.0 if _near else 0.0, dt / .38) if Anim.on() else (1.0 if _near else 0.0)
	# Balançando sozinho, trinta quadros por segundo bastam no celular.
	_wait += dt
	if _wait < 1.0 / 32.0 and not _held and absf(_spin) < .2 and OS.has_feature("mobile"):
		return
	_wait = 0.0
	_show()


func _show() -> void:
	var now := Vector2(yaw, _close)
	if now.is_equal_approx(_shown):
		return
	_shown = now
	_belt.rotation.y = yaw
	var k := ease(_close, -2.0)
	var tall := float(_belt.meta.campos.placa[1]) * .001
	# De longe cabe a volta inteira; de perto, a placa.
	var span := maxf(tall * 1.20, .485 * size.y / maxf(1.0, size.x))
	span = lerpf(span, maxf(tall * .80, float(_belt.meta.campos.placa[0]) * .00086 * size.y / maxf(1.0, size.x)), k)
	var lift := deg_to_rad(lerpf(9.0, 3.0, k))
	var target := Vector3(0, lerpf(.004, 0.0, k), .15)
	_cam.position = target + Vector3(0, sin(lift), cos(lift)) * (span * .5 / tan(deg_to_rad(_cam.fov * .5)))
	_cam.look_at(target)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_held = true
			_moved = Vector2.ZERO
			_spin = 0.0
		elif _held:
			_held = false
			if _moved.length() < 9.0:
				_near = not _near
				_rest = 0.0
				accept_event()
	elif e is InputEventMouseMotion and _held:
		if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_held = false
			return
		_moved += e.relative
		if absf(_moved.x) < absf(_moved.y):
			return
		yaw += e.relative.x * TURN
		_spin = lerpf(_spin, clampf(e.velocity.x * TURN, -9.0, 9.0), .4)
		accept_event()
	elif e.is_action_pressed(&"ui_accept") and not e.is_echo():
		_near = not _near
		_rest = 0.0
		accept_event()
	elif has_focus() and (e.is_action(&"ui_left") or e.is_action(&"ui_right")):
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT and _held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_held = false
	elif what == NOTIFICATION_EXIT_TREE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
