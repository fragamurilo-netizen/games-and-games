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
var _bino_zoom := 11.0
var _lead := Vector3.ZERO
var _travel_zoom := 0.0
var zoom_min := 9.0
var zoom_max := 70.0
var distance := 90.0
var offset := Vector3.ZERO      ## deslocamento extra (binóculo)
var outline: MeshInstance3D
var _player_mesh: MeshInstance3D
var _silhouette: ShaderMaterial
var shake := 0.0
## A posição do jogador determina o recorte e o enquadramento das cenas de diálogo.
var indoor := false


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
	m.render_priority = 4
	if not bool(DB.cfg("grafico.contorno", true)):
		m.set_shader_parameter("strength", 0.0)
		m.set_shader_parameter("vignette", 0.0)
	_apply(true)


func set_target(n: Node3D) -> void:
	set_silhouette(false)
	var nearby := is_instance_valid(target) and n != null and target != n and focus.distance_to(n.global_position) < zoom * 0.35
	target = n
	_lead = Vector3.ZERO
	offset = Vector3.ZERO
	_travel_zoom = 0.0
	refresh_silhouette()
	# Acompanhe a troca de assento. Teleportes começam diretamente no destino.
	if n and not nearby:
		focus = n.global_position
		_apply(true)


## Trocar de roupa ou mudar de corpo conserva o enquadramento da câmera.
func refresh_silhouette() -> void:
	var covered := is_instance_valid(_player_mesh) and _player_mesh.material_overlay != null
	_player_mesh = null
	if target is Player and (target as Player).body:
		_player_mesh = (target as Player).body.get_node_or_null("esqueleto/malha")
		set_silhouette(covered)


## A silhueta acompanha a própria pele animada, sem alterar o material
## compartilhado com os NPCs. O shader descarta a parte que já está à vista.
func set_silhouette(on: bool) -> void:
	if not is_instance_valid(_player_mesh):
		return
	if on and _silhouette == null:
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = load("res://assets/shaders/player_silhouette.gdshader")
		_silhouette.render_priority = 10
	var overlay := _silhouette if on else null
	if _player_mesh.material_overlay != overlay:
		_player_mesh.material_overlay = overlay


func rotate_step(dir: int) -> void:
	yaw_deg += 90.0 * dir


## Gira e inclina pelo arrasto do mouse (pixels).
func orbit(rel: Vector2) -> void:
	yaw_deg -= rel.x * mouse_sens
	tilt(rel.y * mouse_sens * (-1.0 if invert_y else 1.0))


func tilt(deg: float) -> void:
	pitch_deg = clampf(pitch_deg - deg, PITCH_MIN, PITCH_MAX)


func reset_view(reset_zoom := false) -> void:
	# volta ao ângulo isométrico mais próximo do atual (não dá meia-volta)
	yaw_deg = YAW_DEFAULT + roundf((yaw_deg - YAW_DEFAULT) / 90.0) * 90.0
	pitch_deg = PITCH
	if reset_zoom:
		if _binoculars():
			_bino_zoom = 11.0
		else:
			zoom = clampf(26.0, zoom_min, zoom_max)


func _binoculars() -> bool:
	return is_instance_valid(target) and target is Player and (target as Player).binoculars


func zoom_by(f: float) -> void:
	# O binóculo guarda sua própria ampliação entre usos.
	if _binoculars():
		_bino_zoom = clampf(_bino_zoom * f, zoom_min, 18.0)
	else:
		zoom = clampf(zoom * f, zoom_min, zoom_max)


func scroll(steps: float, incline: bool) -> void:
	if incline:
		tilt(-4.0 * steps)
	else:
		zoom_by(pow(0.88, steps))


func control_stick(stick: Vector2, delta: float, incline: bool) -> bool:
	# Uma pequena diagonal involuntária ao girar não deve mudar o zoom.
	if stick.length_squared() < 0.0004:
		return false
	var x := stick.x * smoothstep(0.19, 0.55, absf(stick.x) / stick.length())
	var y := stick.y * smoothstep(0.23, 0.57, absf(stick.y) / stick.length())
	orbit_stick(Vector2(x, y if incline else 0.0), delta)
	if not incline and y != 0.0:
		zoom_by(exp(y * lerpf(0.52, 1.48, absf(y)) * delta))
	return true


func orbit_stick(stick: Vector2, delta: float) -> void:
	# Curva suave para pequenos acertos no analógico.
	var v := stick * lerpf(0.36, 1.0, stick.length())
	var dt := delta * clampf(mouse_sens / 0.28, 0.25, 3.0)
	yaw_deg -= v.x * KEY_YAW_SPEED * 1.2 * dt
	tilt(v.y * KEY_PITCH_SPEED * dt * (-1.0 if invert_y else 1.0))


func yaw_rad() -> float:
	return deg_to_rad(_yaw_cur)


func forward_flat() -> Vector3:
	## Direção "para cima da tela" no chão (para mover o jogador relativo à câmera).
	var y := yaw_rad()
	return Vector3(-sin(y), 0, -cos(y))


func right_flat() -> Vector3:
	var y := yaw_rad()
	return Vector3(cos(y), 0, -sin(y))


## A velocidade real também cobre ré, derrapagem e táxi. O limite em função do
## zoom reserva espaço para o veículo durante uma curva com a lente bem próxima.
func _follow(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var driving := target is Vehicle
	var ahead := Vector3.ZERO
	var extra := 0.0
	if not indoor and driving:
		var v := (target as Vehicle).moving_velocity()
		v.y = 0.0
		ahead = (v * 0.42).limit_length(zoom * 0.22)
		extra = smoothstep(4.0, 28.0, v.length()) * minf(zoom * 0.36, 10.0)
	elif not indoor and target is Player:
		var pl := target as Player
		if pl.mode == Player.FOOT and not pl.aim and not pl.binoculars:
			ahead = Vector3(pl.velocity.x, 0.0, pl.velocity.z).limit_length(6.0) * 0.24
	_lead = _lead.lerp(ahead, 1.0 - exp(-5.5 * delta))
	_travel_zoom = lerpf(_travel_zoom, extra, 1.0 - exp(-2.3 * delta))
	# Com a mira no limite da tela, até o zoom mais próximo mantém o jogador à vista.
	var displacement := offset
	if target is Player and not _binoculars():
		displacement = offset.limit_length(_zoom_cur * 0.25)
	var tp := target.global_position + displacement
	var dst := tp + _lead
	var k := 1.0 - exp(-(16.0 if driving else 10.0) * delta)
	focus = focus.lerp(dst, k)
	if driving:
		# Frear e inverter a marcha nunca deixa o carro sair do enquadramento.
		focus = tp + (focus - tp).limit_length(_zoom_cur * 0.25)


func _process(delta: float) -> void:
	_follow(delta)
	if InputMap.has_action("camera_aproximar"):
		var step := Input.get_axis("camera_afastar", "camera_aproximar")
		if step != 0.0:
			zoom_by(exp(-step * 1.35 * delta))
	var turn := Input.get_axis("girar_esq", "girar_dir") if InputMap.has_action("girar_esq") else 0.0
	if turn != 0.0:
		yaw_deg += turn * KEY_YAW_SPEED * delta
	if InputMap.has_action("camera_cima"):
		var t := Input.get_axis("camera_baixo", "camera_cima")
		if t != 0.0:
			tilt(t * KEY_PITCH_SPEED * delta)
	var angular := 1.0 - exp(-14.0 * delta)
	_pitch_cur = lerpf(_pitch_cur, pitch_deg, angular)
	var prev := _yaw_cur
	_yaw_cur = lerpf(_yaw_cur, yaw_deg, angular)
	if not is_equal_approx(prev, _yaw_cur):
		rotated.emit(deg_to_rad(_yaw_cur))
	var size := _bino_zoom if _binoculars() else minf(zoom + _travel_zoom, zoom_max)
	_zoom_cur = lerpf(_zoom_cur, size, 1.0 - exp(-10.0 * delta))
	shake = move_toward(shake, 0.0, delta * 2.0)
	_apply(false)


func _apply(snap: bool) -> void:
	if snap:
		_yaw_cur = yaw_deg
		_pitch_cur = pitch_deg
		_zoom_cur = _bino_zoom if _binoculars() else zoom
	if cam == null:
		return
	var basis := Basis.from_euler(Vector3(deg_to_rad(_pitch_cur), deg_to_rad(_yaw_cur), 0.0), EULER_ORDER_YXZ)
	var back := basis.z
	var jitter := Vector3.ZERO
	if shake > 0.0:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	global_position = focus
	# Somente a direção das cenas assume a lente enquanto a partida está pausada.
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
