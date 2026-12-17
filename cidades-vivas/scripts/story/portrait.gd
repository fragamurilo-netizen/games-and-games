extends SubViewportContainer
## Retrato original, iluminado numa cena isolada: mesmas proporções, rosto,
## cabelo e figurino do ator que está na rua. Renderiza só quando troca.

var _vp: SubViewport
var _rig: Node3D
var _cam: Camera3D
var _actor: Node3D
var _job: HumanBuilder.BuildJob
var _look: Dictionary = {}
var _pending := ""
var _shown := ""
var _expr := "neutra"
var _anim: HumanAnimator


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(142, 142)
	_vp = SubViewport.new()
	_vp.size = Vector2i(256, 256)
	_vp.own_world_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	_rig = Node3D.new()
	_vp.add_child(_rig)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#25383f")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#becdda")
	env.environment.ambient_light_energy = 0.6
	_rig.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -27, 12)
	key.light_color = Color("#fff2d8")
	key.light_energy = 1.1
	_rig.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 140, 0)
	rim.light_color = Color("#a7dbde")
	rim.light_energy = 0.65
	_rig.add_child(rim)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.04
	_cam.far = 4.0
	_rig.add_child(_cam)
	_cam.make_current()
	set_process(false)


func show_person(id: String, look: Dictionary, expr := "neutra") -> void:
	_pending = "%s:%d:%s" % [id, hash(look), expr]
	if _pending == _shown:
		return
	_look = look.duplicate(true)
	_expr = expr
	if _job == null:
		_start()


func _start() -> void:
	_job = HumanBuilder.start(_look, _pending)
	set_process(true)


func _process(_dt: float) -> void:
	if _job == null or not _job.done():
		return
	if _job.tag != _pending:
		_job.drop()
		_start()
		return
	if is_instance_valid(_actor):
		_actor.queue_free()
	_actor = HumanBuilder.assemble(_job.take())
	_job = null
	_rig.add_child(_actor)
	var j: Dictionary = _actor.get_meta("j")
	_anim = HumanAnimator.new()
	_anim.setup(_actor.get_node("esqueleto"), j, 0)
	_anim.set_pose("em_pe", 0)
	_anim.update(0.04)
	var head: float = j["head_h"]
	var center := Vector3(0, float(j["chin"]) + head * 0.15, 0)
	_cam.position = center + Vector3(0.095, head * 0.48, 0.83)
	_cam.look_at(center, Vector3.UP)
	_cam.size = head * 1.82
	match _expr:
		"triste": _actor.rotation.z = deg_to_rad(-5.0)
		"brava": _actor.rotation.y = deg_to_rad(10.0)
		"feliz": _actor.rotation.y = deg_to_rad(-8.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shown = _pending
	set_process(false)


func _exit_tree() -> void:
	if _job:
		_job.drop()
