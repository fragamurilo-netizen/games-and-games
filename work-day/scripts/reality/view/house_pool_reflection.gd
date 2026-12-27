extends Node


const LAYER := 1 << 17
const WATERLINE := -0.12
const MARGIN := 0.13
var target: ShaderMaterial
var plane: Rect2
var _viewport: SubViewport
var _camera: Camera3D
var _env: Environment
var _last_eye := Vector3.INF
var _next := 0.0
var _enabled := false
var _frequency := 24.0


func setup(pool: Rect2, mat: ShaderMaterial, environment: Environment, level: int) -> void:
	_env = environment
	plane = pool.grow(MARGIN)
	target = mat
	process_priority = 90
	var active := level >= 2 and DisplayServer.get_name() != "headless"
	set_process(active)
	target.set_shader_parameter("plano_ativo", 0.0)
	_enabled = false
	if not active:
		if is_instance_valid(_viewport):
			target.set_shader_parameter("plano", null)
			_viewport.queue_free()
			_viewport = null
			_camera = null
		return
	if _viewport == null:
		_viewport = SubViewport.new()
		_viewport.name = "ReflexoPiscina"
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_viewport.positional_shadow_atlas_size = 0
		_viewport.mesh_lod_threshold = 5.0
		_viewport.use_hdr_2d = true
		_viewport.gui_disable_input = true
		_camera = Camera3D.new()
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.cull_mask = (1 << 15) | (1 << 16) | (1 << 10) | 1
		_viewport.add_child(_camera)
		add_child(_viewport)
		var e: Environment = _env.duplicate()
		e.ssao_enabled = false
		e.ssil_enabled = false
		e.ssr_enabled = false
		e.sdfgi_enabled = false
		e.glow_enabled = false
		e.volumetric_fog_enabled = false
		e.adjustment_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.0
		_camera.environment = e
	_frequency = 18.0 if level == 2 else 30.0
	var height := 224 if level == 2 else 384
	_viewport.size = Vector2i(roundi(height * plane.size.x / plane.size.y), height)
	target.set_shader_parameter("plano", _viewport.get_texture())
	target.set_shader_parameter("quadro", Vector4(plane.get_center().x, plane.get_center().y, plane.size.x, plane.size.y))
	_next = 0.0


func _visible(cam: Camera3D, eye: Vector3) -> bool:
	if cam.cull_mask & LAYER == 0 or cam.projection != Camera3D.PROJECTION_PERSPECTIVE: return false
	if eye.y < WATERLINE + 0.28 or eye.y > 11.0 or eye.z < 16.9: return false
	if plane.get_center().distance_squared_to(Vector2(eye.x, eye.z)) > 18.0 * 18.0: return false
	var center := Vector3(plane.get_center().x, WATERLINE, plane.get_center().y)
	var half := Vector3(plane.size.x * 0.5, 0.12, plane.size.y * 0.5)
	for side in cam.get_frustum():
		if side.distance_to(center) > side.normal.abs().dot(half): return false
	return true


func _process(dt: float) -> void:
	if not is_instance_valid(_camera): return
	var main := get_viewport().get_camera_3d()
	var active := main != null and _visible(main, main.global_position)
	if active != _enabled:
		_enabled = active
		target.set_shader_parameter("plano_ativo", 1.0 if active else 0.0)
		_next = 0.0
	if not active: return
	_next -= dt
	var eye := main.global_position
	if _next > 0.0 and _last_eye.distance_squared_to(eye) < 0.0121: return
	_last_eye = eye
	_next = 1.0 / _frequency
	var reflected := Vector3(eye.x, 2.0 * WATERLINE - eye.y, eye.z)
	var offset := plane.get_center() - Vector2(eye.x, eye.z)
	_camera.global_transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), reflected)
	_camera.set_frustum(plane.size.y, offset, eye.y - WATERLINE, 68.0)
	var e := _camera.environment
	e.ambient_light_color = _env.ambient_light_color
	e.ambient_light_energy = _env.ambient_light_energy
	e.background_energy_multiplier = _env.background_energy_multiplier
	e.fog_light_color = _env.fog_light_color
	e.fog_density = _env.fog_density
	e.fog_mode = _env.fog_mode
	e.fog_depth_begin = _env.fog_depth_begin
	e.fog_depth_end = _env.fog_depth_end
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
