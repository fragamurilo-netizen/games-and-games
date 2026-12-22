class_name CameraRig
extends Node3D
## Câmera isométrica: projeção ortográfica, zoom na rodinha, segue o alvo com suavidade. Leva o
## pós-processo de contorno (estilo "maquete") colado na lente.
## Controle (pensado para ser fácil): segurar Q/R gira em volta do jogador; arrastar com o botão
## do meio gira para os lados e inclina para cima e para baixo; PgUp/PgDn inclinam; Home (ou
## clique duplo no botão do meio) volta para a vista isométrica padrão.
## V alterna três vistas: isométrica, 3ª pessoa (atrás do ombro) e 1ª pessoa (nos olhos). Nas duas
## últimas o mouse fica preso na tela e olha em volta (LookInput), a pé, em veículo, a cavalo e na
## água. O corpo do jogador é sempre o mesmo: na 1ª pessoa o shader recolhe só a cabeça dele.

signal rotated(yaw: float)
signal view_changed(view: int)

enum { ISO, THIRD, FIRST }
const VIEWS := ["isometrica", "terceira", "primeira"]   ## valores salvos nas opções
const LOOK_MIN := -74.0       ## olhar para o chão
const LOOK_MAX := 72.0        ## olhar para o céu
const LOOK_REST := -7.0
const TP_NEAR := 1.6          ## 3ª pessoa: distância mínima e máxima até o jogador
const TP_FAR := 7.5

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
var view := ISO
var look_deg := LOOK_REST     ## inclinação do olhar em 1ª e 3ª pessoa
var fov_first := 80.0         ## campo de visão vertical em 1ª pessoa (Opções)
var head_bob := 0.5           ## quanto o passo balança a vista em 1ª pessoa (0 = nada)
var tp_dist := 3.1
var _tp_cur := 3.1
var _pull := -1.0             ## recuo livre até a parede, suavizado (-1 = sem limite)
var _fov_cur := 66.0
var shoulder_side := 1.0      ## 1 = câmera sobre o ombro direito, -1 = esquerdo
var pad_sens := 1.0           ## analógico direito (Opções)
var aim_sens := 1.0           ## multiplica o mouse e o analógico enquanto mira
var _shoulder := 0.42
var _pivot_h := 1.5
var _eye_off := Vector3.ZERO
var _anchor_prev := Vector3.ZERO
var _anchor_cur := Vector3.ZERO
var _heading := 0.0
var _look_idle := 0.0
var _head_hidden := false
var _probe := SphereShape3D.new()
var _pl: Player
var _grip := GripPose.new()
var _lift := 0.0              ## sobe a vista do veículo quando outro carro tapa atrás


func _ready() -> void:
	var o := TitleScreen.load_options()
	mouse_sens = float(o.get("sens_camera", mouse_sens))
	invert_y = bool(o.get("inverter_y", false))
	fov_first = float(o.get("campo_visao", fov_first))
	head_bob = float(o.get("balanco", head_bob))
	pad_sens = float(o.get("sens_controle", pad_sens))
	aim_sens = float(o.get("sens_mira", aim_sens))
	shoulder_side = -1.0 if String(o.get("ombro", "direito")) == "esquerdo" else 1.0
	_probe.radius = 0.2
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
	var look := LookInput.new()
	look.rig = self
	add_child(look)
	_apply(true)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("cv_fp_head", Vector4.ZERO)


## Vista de fora ou dos olhos, sempre em perspectiva: sem recorte de prédio nem silhueta.
func is_perspective() -> bool:
	return view != ISO


## Nos olhos do jogador. O binóculo em 3ª pessoa também olha pelos olhos.
func is_first() -> bool:
	return view == FIRST or view == THIRD and _binoculars()


func set_view(v: int) -> void:
	v = clampi(v, ISO, FIRST)
	if v == view:
		return
	var from_iso := view == ISO
	view = v
	if outline:
		outline.visible = view == ISO
	if Atmosphere.current:
		Atmosphere.current.set_street_view(view != ISO)
	if view == ISO:
		_hide_head(false)
		reset_view()
	else:
		set_silhouette(false)
		if from_iso:
			_face_target()
	_apply(true)
	view_changed.emit(view)


func cycle_view() -> void:
	set_view((view + 1) % 3)


## Vira a câmera para onde o jogador (ou o veículo) está olhando.
func _face_target() -> void:
	look_deg = LOOK_REST
	if is_instance_valid(target):
		_heading = _target_heading()
		yaw_deg = rad_to_deg(_heading) + 180.0


func set_target(n: Node3D) -> void:
	set_silhouette(false)
	var nearby := is_instance_valid(target) and n != null and target != n and focus.distance_to(n.global_position) < zoom * 0.35
	target = n
	_lead = Vector3.ZERO
	offset = Vector3.ZERO
	_travel_zoom = 0.0
	if n is Player:
		_pl = n
	refresh_silhouette()
	if n:
		_heading = _target_heading()
		_anchor_cur = n.global_position
		_anchor_prev = _anchor_cur
		_look_idle = 9.0
		if n is Vehicle and is_perspective():
			yaw_deg = rad_to_deg(_heading) + 180.0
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
	on = on and view == ISO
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
	if is_perspective():
		look_deg = clampf(look_deg - deg, LOOK_MIN, LOOK_MAX)
		_look_idle = 0.0
		return
	pitch_deg = clampf(pitch_deg - deg, PITCH_MIN, PITCH_MAX)


## Mouse preso na tela: mover para a direita olha para a direita, para cima olha para cima.
func look(rel: Vector2) -> void:
	# Com a lente fechada (mira, binóculo) o mesmo gesto gira menos.
	var k := mouse_sens * 0.36 * clampf(_fov_cur / 70.0, 0.12, 1.0) * _aim_factor()
	yaw_deg -= rel.x * k
	tilt(rel.y * k * (-1.0 if invert_y else 1.0))


## Analógico direito em 1ª e 3ª pessoa: gira nos dois eixos.
func look_stick(stick: Vector2, delta: float) -> void:
	if stick.length_squared() < 0.0004:
		return
	var v := stick * lerpf(0.3, 1.0, stick.length())
	var k := delta * pad_sens * clampf(_fov_cur / 70.0, 0.12, 1.0) * _aim_factor()
	yaw_deg -= v.x * 170.0 * k
	tilt(v.y * 105.0 * k * (-1.0 if invert_y else 1.0))


func _aim_factor() -> float:
	return aim_sens if target is Player and (target as Player).aim else 1.0


## 3ª pessoa: passa a câmera para o outro ombro (espiar pela quina do outro lado).
func swap_shoulder() -> void:
	shoulder_side = -shoulder_side
	TitleScreen.Preferences.store("ombro", "direito" if shoulder_side > 0.0 else "esquerdo")


func reset_view(reset_zoom := false) -> void:
	if is_perspective():
		_face_target()
		tp_dist = 3.1
		return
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
	elif is_perspective():
		tp_dist = clampf(tp_dist * f, TP_NEAR, TP_FAR)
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
	var dt := delta * pad_sens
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


func _physics_process(_delta: float) -> void:
	if is_perspective() and is_instance_valid(target):
		_anchor_prev = _anchor_cur
		_anchor_cur = target.global_position
		if _anchor_prev.distance_squared_to(_anchor_cur) > 9.0:
			_anchor_prev = _anchor_cur


func _process(delta: float) -> void:
	if is_perspective():
		_look_idle += delta
	else:
		_follow(delta)
	if InputMap.has_action("camera_aproximar"):
		var step := Input.get_axis("camera_afastar", "camera_aproximar")
		if step != 0.0:
			zoom_by(exp(-step * 1.35 * delta))
	var turn := Input.get_axis("girar_esq", "girar_dir") if InputMap.has_action("girar_esq") else 0.0
	if turn != 0.0:
		yaw_deg += turn * KEY_YAW_SPEED * delta
		_look_idle = 0.0
	if InputMap.has_action("camera_cima"):
		var t := Input.get_axis("camera_baixo", "camera_cima")
		if t != 0.0:
			tilt(t * KEY_PITCH_SPEED * delta)
	if is_perspective():
		shake = move_toward(shake, 0.0, delta * 2.0)
		_perspective(delta, false)
		return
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
	if is_perspective():
		_perspective(0.0, snap)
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


# ------------------------------------------------------------------ 1ª e 3ª pessoa

func _target_heading() -> float:
	var f := target.global_basis.z
	return atan2(f.x, f.z)


func _perspective(delta: float, snap: bool) -> void:
	if not is_instance_valid(target):
		return
	var veh := target as Vehicle
	var heading := _target_heading()
	if veh:
		# O olhar é relativo ao veículo: a curva leva a vista junto. Sem mexer no mouse, em
		# movimento, ela volta devagar para a frente.
		yaw_deg += rad_to_deg(wrapf(heading - _heading, -PI, PI))
		if _look_idle > 1.3 and absf(veh.speed) > 2.0:
			var k := 1.0 - exp(-2.6 * delta)
			yaw_deg += wrapf(rad_to_deg(heading) + 180.0 - yaw_deg, -180.0, 180.0) * k
			look_deg = lerpf(look_deg, LOOK_REST, k)
	_heading = heading
	var prev := _yaw_cur
	_yaw_cur = yaw_deg
	if not is_equal_approx(prev, _yaw_cur):
		rotated.emit(deg_to_rad(_yaw_cur))
	# Entre dois passos da física, a posição do alvo é interpolada: sem isso a rua treme em
	# monitores acima de 60 Hz.
	var at := target.global_position
	if not snap and _anchor_cur.distance_squared_to(at) < 9.0:
		at = _anchor_prev.lerp(_anchor_cur, Engine.get_physics_interpolation_fraction())
	var basis := Basis.from_euler(Vector3(deg_to_rad(look_deg), deg_to_rad(_yaw_cur), 0.0), EULER_ORDER_YXZ)
	var jitter := Vector3.ZERO
	if shake > 0.0:
		jitter = basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.05
	if target is Player and (target as Player).mode == Player.FOOT:
		at.y += (target as Player).traversal.step
	focus = at
	global_position = focus
	var xf := _first(delta, snap, basis, at, veh) if is_first() else _third(delta, snap, basis, at, veh)
	xf.origin += jitter
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.far = 16000.0
	cam.fov = _fov_cur
	cam.global_transform = xf
	if is_instance_valid(_pl) and target == _pl and _pl.mode == Player.FOOT and not _pl.binoculars \
			and _pl._firearm() and is_instance_valid(_pl.held) and _pl.held.firearm:
		if is_first():
			_grip.first_person(_pl, xf, delta)
		else:
			_grip.third_person(_pl)


func _ease_fov(to: float, delta: float, snap: bool) -> void:
	_fov_cur = to if snap else lerpf(_fov_cur, to, 1.0 - exp(-12.0 * delta))


func _third(delta: float, snap: bool, basis: Basis, at: Vector3, veh: Vehicle) -> Transform3D:
	var aiming := target is Player and (target as Player).aim
	var side := 0.42
	var h := 1.5
	var want := tp_dist
	if veh:
		var size := _vehicle_size(veh)
		side = 0.0
		h = size.y * 0.8 + 0.25
		# velocidade abre a lente e afasta um pouco
		want = size.z * 0.55 + 1.2 + tp_dist * 0.6 + clampf(absf(veh.speed) / 30.0, 0.0, 1.0) * 1.1
	elif target is Player:
		h = clampf(_head_center(_pl).y - _pl.global_position.y - _pl.traversal.step - 0.08, 0.35, 1.75)
		if aiming:
			side = 0.55
			want = minf(tp_dist, 1.7)
	elif target is Horse:
		side = 0.0
		h = 2.15
		want = tp_dist + 2.2
	if indoor:
		want = minf(want, 2.3)
	var k := 1.0 if snap else 1.0 - exp(-9.0 * delta)
	_shoulder = lerpf(_shoulder, side * shoulder_side, k)
	_pivot_h = lerpf(_pivot_h, h, k)
	_tp_cur = lerpf(_tp_cur, want, k)
	var speed_fov := clampf(absf(veh.speed) / 34.0, 0.0, 1.0) * 9.0 if veh else 0.0
	_ease_fov(48.0 if aiming else 64.0 + speed_fov, delta, snap)
	if veh and not snap:
		# Carro parado logo atrás taparia a vista: a câmera sobe por cima dele.
		var behind := _free_way(at + Vector3.UP * _pivot_h, basis.z, _tp_cur, 1 | 4 | 32, veh)
		_lift = lerpf(_lift, 1.0 if behind < _tp_cur * 0.95 else 0.0, 1.0 - exp(-4.0 * delta))
	else:
		_lift = 0.0
	var eye := at + Vector3.UP * (_pivot_h + _lift * 1.15)
	var right := basis.x
	# O ombro também respeita a parede; depois a câmera recua a partir dele.
	eye += right * signf(_shoulder) * _free_way(eye, right * signf(_shoulder), absf(_shoulder))
	var free := _free_way(eye, basis.z, _tp_cur)
	if snap or _pull < 0.0 or free < _pull:
		_pull = free
	else:
		_pull = lerpf(_pull, free, 1.0 - exp(-5.0 * delta))
	cam.near = 0.08
	# Encostado na parede a lente entra no jogador: recolhe a cabeça para não tapar a vista.
	_hide_head(target is Player and _pull < 0.55)
	return Transform3D(basis, eye + basis.z * _pull)


func _first(delta: float, snap: bool, basis: Basis, at: Vector3, veh: Vehicle) -> Transform3D:
	var bino := _binoculars()
	var aiming := target is Player and (target as Player).aim
	_ease_fov(_bino_zoom if bino else (fov_first * 0.72 if aiming else fov_first), delta, snap)
	# No binóculo o corte próximo tira as mãos e o próprio aparelho da frente.
	cam.near = 0.5 if bino else 0.04
	_hide_head(true)
	if veh:
		var root: Node3D = veh.parts.root if veh.parts and veh.parts.root else veh
		var rb := root.global_basis.orthonormalized()
		# Rampa, suspensão e a inclinação da moto passam para a vista; o balanço fica pela metade.
		var lean := (rb * Basis(Vector3.UP, _heading).inverse()).orthonormalized()
		basis = Basis.IDENTITY.slerp(lean, 0.55) * basis
		var eye := _head_center(_pl) if _pl else at + Vector3.UP * 1.2
		if veh.has_method("driver_eye") and _pl and _pl.mode == Player.DRIVE:
			eye = root.global_transform * (veh.call("driver_eye") as Vector3)
		return Transform3D(basis, eye)
	if not is_instance_valid(_pl):
		return Transform3D(basis, at + Vector3.UP * 1.6)
	# O passo mexe a cabeça animada; `head_bob` diz quanto disso chega à vista.
	var raw := _head_center(_pl) - _pl.global_position
	if _pl.mode == Player.FOOT:
		raw.y -= _pl.traversal.step   # já veio em `at`
	var steady := 1.0 if snap else 1.0 - exp(-6.0 * delta)
	_eye_off = _eye_off.lerp(raw, steady)
	var off := _eye_off.lerp(raw, clampf(head_bob, 0.0, 1.0) * 0.7)
	var ahead := -basis.z
	ahead.y = 0.0
	# Olhando para baixo a cabeça de verdade avança: a vista passa à frente do peito e do pescoço.
	var reach := 0.07 + 0.15 * smoothstep(20.0, 70.0, -look_deg)
	ahead = ahead.normalized() * reach if ahead.length_squared() > 0.0001 else Vector3.ZERO
	var center := at + off
	# A testa não atravessa a parede em que o jogador encosta.
	return Transform3D(basis, center + ahead * (_free_way(center, ahead, reach) / reach))


## Centro dos olhos na pose atual, qualquer que seja ela (de pé, sentado, nadando, deitado).
func _head_center(p: Player) -> Vector3:
	if p == null or p.anim == null or not is_instance_valid(p.anim.sk):
		return (p.global_position if p else focus) + Vector3.UP * 1.6
	var sk := p.anim.sk
	var bone := sk.global_transform * sk.get_bone_global_pose(HumanAnimator.B.CABECA)
	var hh := float(p.anim.j.get("head_h", 0.23))
	return bone * Vector3(0.0, hh * 0.44, hh * 0.18)


func _hide_head(on: bool) -> void:
	if on and _pl and _pl.anim and is_instance_valid(_pl.anim.sk):
		var c := _head_center(_pl)
		var r := float(_pl.anim.j.get("head_h", 0.23)) * 0.86
		RenderingServer.global_shader_parameter_set("cv_fp_head", Vector4(c.x, c.y, c.z, r))
		_head_hidden = true
		_hide_helmet(true)
	elif _head_hidden:
		_head_hidden = false
		_hide_helmet(false)
		RenderingServer.global_shader_parameter_set("cv_fp_head", Vector4.ZERO)


## Capacete da moto: peça presa ao osso, fora do shader do corpo. Some da lente, fica na sombra.
func _hide_helmet(on: bool) -> void:
	if _pl == null or _pl.anim == null or not is_instance_valid(_pl.anim.sk):
		return
	var helmet := _pl.anim.sk.get_node_or_null("capacete")
	if helmet == null:
		return
	for m: GeometryInstance3D in helmet.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _vehicle_size(v: Vehicle) -> Vector3:
	for c in v.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3(1.8, 1.5, 4.2)


## Quanto dá para andar nessa direção sem entrar em parede, laje, chão ou porta fechada.
func _free_way(from: Vector3, dir: Vector3, want: float, mask := 1 | Door.LAYER_CAMERA, skip: CollisionObject3D = null) -> float:
	if want <= 0.001 or not is_inside_tree():
		return maxf(want, 0.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = dir.normalized() * want
	q.collision_mask = mask
	if skip:
		q.exclude = [skip.get_rid()]
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return want * r[0] if r.size() == 2 else want


## O que está no centro da tela: {ponto, corpo}. Começa à frente do jogador, para a câmera de
## 3ª pessoa não mirar no que ficou atrás dele.
func center_hit(exclude: Array[RID], reach := 400.0) -> Dictionary:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var skip := 0.0 if is_first() else _pull
	var q := PhysicsRayQueryParameters3D.create(from + dir * skip, from + dir * reach, 1 | 2 | 4 | 8 | 32 | PhysProp.LAYER_PROP)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {"ponto": from + dir * reach, "corpo": null}
	return {"ponto": hit["position"], "corpo": hit["collider"]}


func ground_point(screen_pos: Vector2, plane_y := 0.0) -> Vector3:
	var o := cam.project_ray_origin(screen_pos)
	var d := cam.project_ray_normal(screen_pos)
	if absf(d.y) < 0.0001:
		return o
	var t := (plane_y - o.y) / d.y
	return o + d * t
