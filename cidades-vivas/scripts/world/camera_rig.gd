class_name CameraRig
extends Node3D
## Isométrica ortográfica ou terceira pessoa. Cada vista conserva a própria órbita e zoom.
## V alterna; botão do meio ou analógico direito gira; Home/R3 reenquadra o alvo.
## A terceira pessoa colide com o cenário, cede em espaços apertados e segue o veículo.

signal rotated(yaw: float)

const PITCH := -38.0          ## inclinação padrão (vista isométrica)
const PITCH_MIN := -82.0      ## quase de cima
const PITCH_MAX := -16.0      ## quase rente ao chão
const YAW_DEFAULT := 45.0
const KEY_YAW_SPEED := 120.0  ## graus por segundo segurando Q/R
const KEY_PITCH_SPEED := 60.0
const VIEW_PATH := "user://camera.cfg"
const CAMERA_MASK := 1 | Door.LAYER_CAMERA | Vehicle.LAYER_VEHICLE | Vehicle.LAYER_TRAFFIC
const THIRD_PITCH := -11.0
const THIRD_RADIUS := 0.22
const THIRD_RETURN_DELAY := 1.35
enum { ISOMETRIC, THIRD_PERSON }

var cam: Camera3D
var target: Node3D
var focus := Vector3.ZERO
var yaw_deg := 45.0
var _yaw_cur := 45.0
var pitch_deg := PITCH
var _pitch_cur := PITCH
var mouse_sens := 0.28        ## graus por pixel arrastado
var invert_y := false
var zoom := 26.0
var _zoom_cur := 26.0
var zoom_min := 9.0
var zoom_max := 70.0
var distance := 90.0
var offset := Vector3.ZERO      ## deslocamento extra (binóculo)
var outline: MeshInstance3D
var shake := 0.0
var view := ISOMETRIC:
	set(value):
		var next := THIRD_PERSON if value == THIRD_PERSON else ISOMETRIC
		if view == next:
			return
		if next == THIRD_PERSON:
			_iso_pose = Vector3(yaw_deg, pitch_deg, zoom)
			yaw_deg = _behind_target() if not _third_started or is_instance_valid(target) and (target is Vehicle or target is Horse) else _third_yaw
			_third_started = true
			pitch_deg = _third_pitch
		else:
			_third_yaw = yaw_deg
			_third_pitch = pitch_deg
			yaw_deg = _iso_pose.x
			pitch_deg = _iso_pose.y
			zoom = _iso_pose.z
		view = next
		_apply(true)

var indoor := false
var profile_path := VIEW_PATH
var aim_lens := false
var scope_lens := false
var _third_started := false
var _iso_pose := Vector3(YAW_DEFAULT, PITCH, 26.0)
var _third_yaw := YAW_DEFAULT
var _third_pitch := THIRD_PITCH
var _arm_scale := 1.0
var _manual_time := 0.0
var _pull := -1.0
var _anchor := Vector3.ZERO
var _aim_blend := 0.0
var _speed_blend := 0.0
var _physics_delta := 1.0 / 60.0
var _probe := SphereShape3D.new()
var _sweep := PhysicsShapeQueryParameters3D.new()


static func load_view(path := VIEW_PATH) -> int:
	var cf := ConfigFile.new()
	if cf.load(path) == OK and cf.get_value("camera", "vista", "") == "terceira_pessoa":
		return THIRD_PERSON
	return ISOMETRIC


static func save_view(mode: int, path := VIEW_PATH) -> Error:
	var cf := ConfigFile.new()
	cf.set_value("camera", "vista", "terceira_pessoa" if mode == THIRD_PERSON else "isometrica")
	return cf.save(path)


func _ready() -> void:
	var o := TitleScreen.load_options()
	mouse_sens = float(o.get("sens_camera", mouse_sens))
	invert_y = bool(o.get("inverter_y", false))
	_probe.radius = THIRD_RADIUS
	_sweep.shape = _probe
	_sweep.collision_mask = CAMERA_MASK
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 1.0
	cam.far = 400.0
	cam.current = true
	add_child(cam)
	if bool(DB.cfg("grafico.contorno", true)):
		outline = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		outline.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/outline.gdshader")
		outline.material_override = m
		outline.extra_cull_margin = 16384.0
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outline.position = Vector3(0, 0, -2)
		cam.add_child(outline)
	_apply(true)


func set_target(n: Node3D) -> void:
	var changed := target != n
	target = n
	if n:
		focus = n.global_position
	if changed and is_perspective():
		# Ao entrar, alinha com o veículo. Ao sair dele, conserva a direção que o jogador via.
		if n is Vehicle or n is Horse:
			yaw_deg = _behind_target()
		pitch_deg = THIRD_PITCH
		_aim_blend = 0.0
		_speed_blend = 0.0
		_manual_time = 0.0
	_apply(true)


func _behind_target() -> float:
	if not is_instance_valid(target):
		return YAW_DEFAULT
	var forward := target.global_basis.z
	return rad_to_deg(atan2(-forward.x, -forward.z))


func rotate_step(dir: int) -> void:
	yaw_deg += (30.0 if is_perspective() else 90.0) * dir
	_manual_time = THIRD_RETURN_DELAY


func toggle_view() -> void:
	view = ISOMETRIC if is_perspective() else THIRD_PERSON
	if save_view(view, profile_path) != OK:
		push_warning("Não foi possível salvar a vista da câmera.")


func orbit(rel: Vector2) -> void:
	yaw_deg -= rel.x * mouse_sens
	tilt(rel.y * mouse_sens * (-1.0 if invert_y else 1.0))


func orbit_pad(stick: Vector2, delta: float) -> void:
	yaw_deg -= stick.x * KEY_YAW_SPEED * 1.2 * delta
	tilt(stick.y * KEY_PITCH_SPEED * delta * (-1.0 if invert_y else 1.0))


func tilt(deg: float) -> void:
	_manual_time = THIRD_RETURN_DELAY
	pitch_deg = clampf(pitch_deg - deg, -62.0, 24.0) if is_perspective() else clampf(pitch_deg - deg, PITCH_MIN, PITCH_MAX)


func reset_view() -> void:
	if is_perspective():
		yaw_deg = _behind_target()
		pitch_deg = THIRD_PITCH
		_manual_time = 0.0
	else:
		# Volta ao ângulo isométrico mais próximo sem dar meia-volta.
		yaw_deg = YAW_DEFAULT + roundf((yaw_deg - YAW_DEFAULT) / 90.0) * 90.0
		pitch_deg = PITCH


func zoom_by(f: float) -> void:
	if is_perspective():
		_arm_scale = clampf(_arm_scale * f, 0.82, 1.45)
	else:
		zoom = clampf(zoom * f, zoom_min, zoom_max)


func yaw_rad() -> float:
	return deg_to_rad(_yaw_cur)


func forward_flat() -> Vector3:
	## Direção "para cima da tela" no chão (para mover o jogador relativo à câmera).
	var y := yaw_rad()
	return Vector3(-sin(y), 0, -cos(y))


func right_flat() -> Vector3:
	var y := yaw_rad()
	return Vector3(cos(y), 0, -sin(y))


func _process(delta: float) -> void:
	var tracking := is_instance_valid(target)
	if tracking:
		var tp := target.global_position + (offset if not is_perspective() else Vector3.ZERO)
		if focus.distance_squared_to(tp) > 49.0 and is_perspective():
			focus = tp
		else:
			focus = focus.lerp(tp, clampf(delta * 8.0, 0.0, 1.0))
	_manual_time = maxf(0.0, _manual_time - delta)
	var turn := Input.get_axis("girar_esq", "girar_dir") if InputMap.has_action("girar_esq") else 0.0
	if turn != 0.0:
		yaw_deg += turn * KEY_YAW_SPEED * delta
		_manual_time = THIRD_RETURN_DELAY
	if InputMap.has_action("camera_cima"):
		var t := Input.get_axis("camera_baixo", "camera_cima")
		if t != 0.0:
			tilt(t * KEY_PITCH_SPEED * delta)
	if is_perspective() and tracking and target is Vehicle and absf((target as Vehicle).speed) > 1.8 and _manual_time <= 0.0:
		yaw_deg = rad_to_deg(lerp_angle(deg_to_rad(yaw_deg), deg_to_rad(_behind_target()), _damp(3.0, delta)))
		pitch_deg = lerpf(pitch_deg, THIRD_PITCH, _damp(2.4, delta))
	if is_perspective():
		_pitch_cur = lerpf(_pitch_cur, pitch_deg, _damp(12.0, delta))
		_yaw_cur = rad_to_deg(lerp_angle(deg_to_rad(_yaw_cur), deg_to_rad(yaw_deg), _damp(12.0, delta)))
	else:
		_pitch_cur = lerpf(_pitch_cur, pitch_deg, clampf(delta * 12.0, 0.0, 1.0))
		_yaw_cur = lerpf(_yaw_cur, yaw_deg, clampf(delta * 12.0, 0.0, 1.0))
	if absf(angle_difference(deg_to_rad(_yaw_cur), deg_to_rad(yaw_deg))) > 0.0002:
		rotated.emit(deg_to_rad(_yaw_cur))
	_zoom_cur = lerpf(_zoom_cur, zoom, clampf(delta * 10.0, 0.0, 1.0))
	shake = move_toward(shake, 0.0, delta * 2.0)
	_aim_blend = lerpf(_aim_blend, float(aim_lens), _damp(9.0, delta))
	var fast := clampf(absf((target as Vehicle).speed) / 32.0, 0.0, 1.0) if tracking and target is Vehicle else 0.0
	_speed_blend = lerpf(_speed_blend, fast, _damp(3.0, delta))
	_physics_delta = delta
	_apply(false)


static func _damp(v: float, delta: float) -> float:
	return 1.0 - exp(-v * delta)


func is_perspective() -> bool:
	return view == THIRD_PERSON


func _apply(snap: bool) -> void:
	if snap:
		_yaw_cur = yaw_deg
		_pitch_cur = pitch_deg
		_zoom_cur = zoom
		_pull = -1.0
	if cam == null:
		return
	var jitter := Vector3.ZERO
	if shake > 0.0:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	global_position = focus
	if is_perspective():
		_third_person(jitter, snap)
	else:
		var basis := _basis(_pitch_cur)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.near = 1.0
		cam.far = maxf(400.0, distance * 3.0)
		cam.global_transform = Transform3D(basis, focus + basis.z * distance + basis * jitter)
		cam.size = _zoom_cur


func _basis(pitch: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(_yaw_cur), 0.0), EULER_ORDER_YXZ)


func _third_person(jitter: Vector3, snap: bool) -> void:
	var basis := _basis(_pitch_cur)
	var subject := target if is_instance_valid(target) else null
	var vehicle := subject as Vehicle
	var walking := vehicle == null and not (subject is Horse)
	var player := subject as Player
	var height := 1.42
	var arm := 3.9
	var side := lerpf(0.58, 0.82, _aim_blend)
	var lead := 0.0
	if vehicle:
		height = clampf(float(vehicle.def.get("alt", 1.45)) * 0.7 + 0.56, 1.5, 3.1)
		arm = clampf(vehicle.length * 0.84 + 2.1, 4.0, 12.0)
		side = 0.0
		lead = lerpf(0.5, 2.4, _speed_blend)
	elif subject is Horse:
		height = (subject as Horse).seat().origin.y - subject.global_position.y + 0.6
		arm = 4.8
		side = 0.0
	elif player and player._crouch:
		height = 1.03
	if walking:
		arm = lerpf(arm, 2.15, _aim_blend)
		if indoor:
			arm = minf(arm, 2.8)
	var pos := subject.global_position if subject else focus
	_anchor = pos + Vector3.UP * height
	# O início da varredura acompanha o alvo real, não um pivot atrasado do outro lado da parede.
	# Só a posição desejada é suavizada. O ombro e o tremor também passam pela varredura.
	var shoulder := basis.x * side
	var wanted := (focus - pos).limit_length(1.1) + basis.z * arm * _arm_scale + shoulder + basis * jitter
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = lerpf(58.0, 46.0, _aim_blend) if walking else 63.0 + 8.0 * _speed_blend
	if scope_lens:
		cam.fov = 31.0
	cam.far = 16000.0
	var resolved := _clear_arm(_anchor, wanted, snap)
	cam.near = clampf(resolved.length() * 0.32, 0.025, 0.12)
	# O enquadramento do carro enxerga mais pista à frente sem puxar a câmera para a lataria.
	var orientation := basis
	if vehicle and resolved.length_squared() > 0.2:
		var gaze := -basis.z * lead - resolved
		orientation = Basis.looking_at(gaze, Vector3.UP)
	cam.global_transform = Transform3D(orientation, _anchor + resolved)


func _clear_arm(anchor: Vector3, arm: Vector3, snap: bool) -> Vector3:
	var wanted := arm.length()
	if wanted <= 0.001:
		return Vector3.ZERO
	var free := wanted
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var exclude: Array[RID] = []
		if is_instance_valid(target) and target is CollisionObject3D:
			exclude.append((target as CollisionObject3D).get_rid())
		_sweep.exclude = exclude
		_sweep.transform = Transform3D(Basis.IDENTITY, anchor)
		_sweep.motion = Vector3.ZERO
		# Cast_motion ignora formas já sobrepostas. Perto de parede/teto, usa uma esfera menor
		# para partir do limite, não permite atravessar o obstáculo e nunca força recuo mínimo.
		_probe.radius = THIRD_RADIUS
		while not space.intersect_shape(_sweep, 1).is_empty():
			if _probe.radius < 0.045:
				free = 0.0
				break
			_probe.radius *= 0.5
		if free > 0.0:
			_sweep.motion = arm
			var limits := space.cast_motion(_sweep)
			if limits.size() == 2 and limits[0] < 1.0:
				free = maxf(wanted * limits[0] - 0.05, 0.0)
	if snap or _pull < 0.0 or free < _pull:
		_pull = free
	else:
		_pull = lerpf(_pull, free, _damp(5.0, _physics_delta))
	return arm * (minf(_pull, wanted) / wanted)


func ground_point(screen_pos: Vector2, plane_y := 0.0) -> Vector3:
	var o := cam.project_ray_origin(screen_pos)
	var d := cam.project_ray_normal(screen_pos)
	if absf(d.y) < 0.0001:
		if is_perspective():
			return Vector3(o.x + d.x * 45.0, plane_y, o.z + d.z * 45.0)
		return o
	var t := (plane_y - o.y) / d.y
	if is_perspective() and (t <= 0.0 or t > 80.0):
		# Um raio para o céu não deve fazer o personagem mirar para trás.
		var fallback := o + d * 45.0
		fallback.y = plane_y
		return fallback
	return o + d * t
