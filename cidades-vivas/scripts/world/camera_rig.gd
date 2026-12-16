class_name CameraRig
extends Node3D
## Câmera isométrica: projeção ortográfica, zoom na rodinha, segue o alvo com suavidade. Leva o
## pós-processo de contorno (estilo "maquete") colado na lente.
## Controle (pensado para ser fácil): segurar Q/R gira em volta do jogador; arrastar com o botão
## do meio gira para os lados e inclina para cima e para baixo; PgUp/PgDn inclinam; Home (ou
## clique duplo no botão do meio) volta para a vista isométrica padrão.

signal rotated(yaw: float)

const PITCH := -38.0          ## inclinação padrão (vista isométrica)
const PITCH_MIN := -82.0      ## quase de cima
const PITCH_MAX := -16.0      ## quase rente ao chão
const YAW_DEFAULT := 45.0
const KEY_YAW_SPEED := 120.0  ## graus por segundo segurando Q/R
const KEY_PITCH_SPEED := 60.0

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
## 0 = isométrica (padrão); 1 = câmera aberta em perspectiva atrás do jogador, que mostra o
## horizonte, a serra ao longe e o céu (tecla V). Mesmo zoom e mesmo giro nas duas.
var view := 0
var _view_k := 0.0              ## 0..1, transição suave entre as duas


func _ready() -> void:
	var o := TitleScreen.load_options()
	mouse_sens = float(o.get("sens_camera", mouse_sens))
	invert_y = bool(o.get("inverter_y", false))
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
	target = n
	if n:
		focus = n.global_position
	_apply(true)


func rotate_step(dir: int) -> void:
	yaw_deg += (90.0 if view == 0 else 30.0) * dir


func toggle_view() -> void:
	view = 1 - view
	_apply(false)


## Gira e inclina pelo arrasto do mouse (pixels).
func orbit(rel: Vector2) -> void:
	yaw_deg -= rel.x * mouse_sens
	tilt(rel.y * mouse_sens * (-1.0 if invert_y else 1.0))


func tilt(deg: float) -> void:
	pitch_deg = clampf(pitch_deg - deg, PITCH_MIN, PITCH_MAX)


func reset_view() -> void:
	# volta ao ângulo isométrico mais próximo do atual (não dá meia-volta)
	yaw_deg = YAW_DEFAULT + roundf((yaw_deg - YAW_DEFAULT) / 90.0) * 90.0
	pitch_deg = PITCH


func zoom_by(f: float) -> void:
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
	if target and is_instance_valid(target):
		var tp := target.global_position + offset
		focus = focus.lerp(tp, clampf(delta * 8.0, 0.0, 1.0))
	else:
		focus = focus.lerp(focus + offset * 0.0, 1.0)
	var turn := Input.get_axis("girar_esq", "girar_dir") if InputMap.has_action("girar_esq") else 0.0
	if turn != 0.0:
		yaw_deg += turn * KEY_YAW_SPEED * delta
	if InputMap.has_action("camera_cima"):
		var t := Input.get_axis("camera_baixo", "camera_cima")
		if t != 0.0:
			tilt(t * KEY_PITCH_SPEED * delta)
	_pitch_cur = lerpf(_pitch_cur, pitch_deg, clampf(delta * 12.0, 0.0, 1.0))
	_yaw_cur = lerpf(_yaw_cur, yaw_deg, clampf(delta * 12.0, 0.0, 1.0))
	if absf(_yaw_cur - yaw_deg) > 0.01:
		rotated.emit(deg_to_rad(_yaw_cur))
	_zoom_cur = lerpf(_zoom_cur, zoom, clampf(delta * 10.0, 0.0, 1.0))
	shake = move_toward(shake, 0.0, delta * 2.0)
	_view_k = move_toward(_view_k, float(view), delta * 2.5)
	_apply(false)


func _apply(snap: bool) -> void:
	if snap:
		_yaw_cur = yaw_deg
		_pitch_cur = pitch_deg
		_zoom_cur = zoom
	if cam == null:
		return
	var basis := Basis.from_euler(Vector3(deg_to_rad(_pitch_cur), deg_to_rad(_yaw_cur), 0.0), EULER_ORDER_YXZ)
	var back := basis.z
	var jitter := Vector3.ZERO
	if shake > 0.0:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	global_position = focus
	if snap:
		_view_k = float(view)
	if _view_k > 0.5:
		# perspectiva: mais baixa e mais perto quanto menor o zoom; enxerga até o horizonte
		var zk := clampf((_zoom_cur - zoom_min) / maxf(minf(zoom_max, 70.0) - zoom_min, 1.0), 0.0, 1.0)
		var pitch := lerpf(-9.0, -32.0, zk)
		var pb := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(_yaw_cur), 0.0), EULER_ORDER_YXZ)
		var dist := lerpf(5.5, 60.0, zk * zk)
		var eye := focus + Vector3(0, 1.6, 0)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 52.0
		cam.near = 0.15
		cam.far = 16000.0
		cam.global_transform = Transform3D(pb, eye + pb.z * dist + pb * jitter)
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.near = 1.0
		cam.far = maxf(400.0, distance * 3.0)
		cam.global_transform = Transform3D(basis, focus + back * distance + basis * jitter)
		cam.size = _zoom_cur


func ground_point(screen_pos: Vector2, plane_y := 0.0) -> Vector3:
	var o := cam.project_ray_origin(screen_pos)
	var d := cam.project_ray_normal(screen_pos)
	if absf(d.y) < 0.0001:
		return o
	var t := (plane_y - o.y) / d.y
	return o + d * t
