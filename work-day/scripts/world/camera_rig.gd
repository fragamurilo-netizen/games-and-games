class_name CameraRig
extends Node3D
## Câmera de jogo de gestão: orbita em volta de um ponto do escritório. Botão direito gira,
## botão do meio (ou WASD) arrasta, roda do mouse aproxima, Q/E giram. O ponto focado vai para o
## shader (cv_focus) para o recorte das paredes acompanhar. Clique esquerdo sem arrastar emite
## `clicked` com a posição na tela (o jogo decide o que foi clicado).

signal clicked(screen_pos: Vector2)

var target := Vector3.ZERO
var yaw := deg_to_rad(-35.0)
var pitch := deg_to_rad(-48.0)
var distance := 22.0
var bounds := AABB(Vector3(-5, 0, -5), Vector3(40, 3, 40))
var follow: Node3D = null
static var focus := Vector3.ZERO   # mesmo foco do recorte de paredes (cv_focus)

var cam: Camera3D
var _rot := false
var _pan := false
var _press_pos := Vector2.ZERO
var _smooth_target := Vector3.ZERO
var _smooth_dist := 22.0


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.1
	cam.far = 1500.0
	add_child(cam)
	cam.current = true
	_smooth_target = target
	_smooth_dist = distance
	_apply(true)


func look_at_point(p: Vector3, dist := -1.0) -> void:
	target = p
	if dist > 0.0:
		distance = dist


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_rot = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_pan = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					distance = maxf(3.0, distance * 0.88)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					distance = minf(60.0, distance * 1.13)
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press_pos = mb.position
				elif mb.position.distance_to(_press_pos) < 6.0:
					clicked.emit(mb.position)
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _rot:
			yaw -= mm.relative.x * 0.006
			pitch = clampf(pitch - mm.relative.y * 0.005, deg_to_rad(-85), deg_to_rad(-12))
		elif _pan:
			_pan_by(Vector2(-mm.relative.x, -mm.relative.y) * distance * 0.0016)
			follow = null


func _pan_by(d: Vector2) -> void:
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	target += right * d.x - fwd * d.y


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.001)   # câmera em tempo real, não no do jogo
	var k := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): k.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): k.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): k.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): k.y -= 1
	if k != Vector2.ZERO:
		_pan_by(Vector2(k.x, -k.y) * distance * 0.9 * dt)
		follow = null
	if Input.is_key_pressed(KEY_Q): yaw += 1.6 * dt
	if Input.is_key_pressed(KEY_E): yaw -= 1.6 * dt
	if follow and is_instance_valid(follow):
		target = follow.global_position
	target = Vector3(clampf(target.x, bounds.position.x, bounds.end.x), clampf(target.y, 0.0, 2.0), clampf(target.z, bounds.position.z, bounds.end.z))
	_smooth_target = _smooth_target.lerp(target, 1.0 - exp(-10.0 * dt))
	_smooth_dist = lerpf(_smooth_dist, distance, 1.0 - exp(-10.0 * dt))
	_apply(false)


func _apply(_snap: bool) -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	cam.global_position = _smooth_target + dir * _smooth_dist
	cam.look_at(_smooth_target, Vector3.UP)
	RenderingServer.global_shader_parameter_set("cv_focus", _smooth_target)
	focus = _smooth_target


func snap() -> void:
	_smooth_target = target
	_smooth_dist = distance
	_apply(true)
