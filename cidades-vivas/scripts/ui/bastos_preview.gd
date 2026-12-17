extends SubViewportContainer
## Provador isolado da cena jogável. Há no máximo uma montagem em andamento;
## durante um arraste só interessa a ficha mais nova. A câmera não recria a
## malha, e a prévia não continua renderizando quando a pessoa para de mexer.

signal busy_changed(busy: bool)

var actor: Node3D
var view := 0
var angle := 0.0
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _job: HumanBuilder.BuildJob
var _looks := {}
var _generation := 0
var _drag := false


func _ready() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_viewport.own_world_3d = true
	_viewport.gui_disable_input = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#203239")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c7dbe6")
	env.ambient_light_energy = 0.6
	sky.environment = env
	_viewport.add_child(sky)
	_light(Vector3(-32, -32, 0), "#fff1d4", 1.25)
	_light(Vector3(-26, 148, 0), "#96dce3", 0.95)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.05
	_camera.far = 6.0
	_viewport.add_child(_camera)
	_camera.make_current()
	resized.connect(_frame)
	set_process(false)


func _light(rot: Vector3, color: String, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = rot
	lamp.light_color = Color.html(color)
	lamp.light_energy = energy
	_viewport.add_child(lamp)


func dress(looks: Dictionary) -> void:
	if _looks == looks:
		return
	_looks = looks
	_generation += 1
	if _job == null:
		busy_changed.emit(true)
		_job = HumanBuilder.start(_looks, _generation)
		set_process(true)


func _process(_dt: float) -> void:
	if not _job.done():
		return
	if _job.tag != _generation:
		_job.drop()
		_job = HumanBuilder.start(_looks, _generation)
		return
	if is_instance_valid(actor):
		actor.free()
	actor = HumanBuilder.assemble(_job.take())
	_job = null
	_viewport.add_child(actor)
	var anim := HumanAnimator.new()
	anim.setup(actor.get_node("esqueleto"), actor.get_meta("j"), 1)
	anim.set_pose("em_pe", 0.0)
	anim.update(0.04)
	_frame()
	set_process(false)
	busy_changed.emit(false)


func turn(delta: float) -> void:
	angle = wrapf(angle + delta, -PI, PI)
	_frame()


func switch_view(index: int) -> void:
	view = index
	_frame()


func _frame() -> void:
	if not is_instance_valid(actor):
		return
	actor.rotation.y = angle
	var j: Dictionary = actor.get_meta("j")
	var h: float = j["H"]
	var y := h * 0.515
	var span := h * 1.18
	if view == 1:
		y = h * 0.68
		span = h * 0.83
	elif view == 2:
		var head: float = j["head_h"]
		y = float(j["chin"]) + head * 0.43
		span = head * 2.12
	var target := Vector3(0, y, 0)
	_camera.position = target + Vector3(0, 0.035, 2.35)
	_camera.look_at(target, Vector3.UP)
	_camera.size = span * maxf(1, size.y * 0.72 / maxf(size.x, 1.0))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
		accept_event()
	elif ev is InputEventMouseMotion and _drag:
		turn(ev.relative.x * 0.012)
		accept_event()


func _exit_tree() -> void:
	if _job:
		_job.drop()
		_job = null
