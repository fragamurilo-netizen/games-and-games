class_name Portrait
extends RefCounted
## Apresentação de um atleta. A luz pertence à cena, os gestos ao atleta.
## Não modifica as câmeras nem a iluminação que a prova usa depois da largada.

const POSE := 1.85
const DETAIL := 3.05
const FACE := 4.05
const END := 5.60

var subject: Athlete
var elapsed := 0.0
var _lights: Node3D
var _key: SpotLight3D
var _edge: SpotLight3D
var _head := Vector3.ZERO
var _axis := Vector3.BACK
var _angle := 0.0
var _shot := -1
var _center := Vector3.ZERO
var _lens: TvCam
var _saved_lens := Vector3.ZERO


func _spot(tint: Color, energy: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.light_specular = 0.55
	light.spot_angle = angle
	light.spot_range = 2.8
	light.spot_angle_attenuation = 1.35
	light.shadow_enabled = false
	_lights.add_child(light)
	return light


func stop() -> void:
	if is_instance_valid(subject):
		subject.portrait_look = null
		subject.face.portrait_t = -1.0
	subject = null
	_shot = -1
	if is_instance_valid(_lens):
		_lens.foco = _saved_lens.x
		_lens.abertura = _saved_lens.y
		_lens.mao = _saved_lens.z
	_lens = null
	if is_instance_valid(_lights):
		_lights.visible = false


## Acompanha o rosto sem transmitir o balanço de cada respiração à lente.
func frame(a: Athlete, dt: float) -> Vector3:
	var head := (a.bone_pos(Athlete.Bn.OLHO_E) + a.bone_pos(Athlete.Bn.OLHO_D)) * 0.5
	if subject != a:
		stop()
		subject = a
		elapsed = 0.0
		_head = head
		if not Hud.calm and a.mode == 0 and Athlete.STAND.has(a.clip) and not a.held[0] and not a.held[1]:
			a.fidget(true)
	elapsed += dt
	_head = _head.lerp(head, 1.0 - exp(-dt * 6.0))
	var x := a.global_basis.orthonormalized()
	var u := smoothstep(0.0, 2.6, elapsed) if not Hud.calm else 0.7
	var eye := _head + x.z * 2.4 + x.x * lerpf(0.80, 0.30, u)
	# O ponto do olhar é separado do alvo dado pela prova (bola, rede, rival).
	var direction := str(a.info.get("traco", ""))
	var glance := 1.0 - smoothstep(0.45, 1.15, elapsed)
	match direction:
		"timido":
			eye += (x.x * -0.85 - Vector3.UP * 0.94) * glance
		"emotivo":
			eye += Vector3.UP * 1.4 * glance
		"showman":
			eye += x.x * sin(elapsed * 3.1) * glance
		"focado":
			eye -= Vector3.UP * 0.60 * glance
	a.portrait_look = eye
	a.face.portrait_t = elapsed
	if Gfx.at(Gfx.MEDIA) and DisplayServer.get_name() != "headless":
		if not is_instance_valid(_lights):
			_lights = Node3D.new()
			a.get_parent().add_child(_lights)
			_key = _spot(Color("#ffefdf"), 1.70, 39.0)
			_edge = _spot(Color("#d3e6ff"), 2.25, 44.0)
			if Gfx.at(Gfx.ALTA):
				_key.shadow_enabled = true
				_key.shadow_normal_bias = 0.60
				_key.shadow_bias = 0.02
				_key.shadow_blur = 2.0
				_key.light_size = 0.095 if Gfx.at(Gfx.ULTRA) else 0.0
		_lights.visible = true
		_key.look_at_from_position(_head + x.z * 0.93 + x.x * 0.90 + Vector3.UP * 0.58, _head - Vector3.UP * 0.14)
		_edge.look_at_from_position(_head - x.z * 0.80 - x.x * 0.64 + Vector3.UP * 0.60, _head - Vector3.UP * 0.16)
	return _head


## Um time tem reservas e árbitro. Em uma chave só a dupla da vez
## está no palco. O índice da ficha não é o índice da malha em cena.
func athlete(s: Sport, index: int) -> Athlete:
	if index >= 0 and index < s.people.size():
		var person: Dictionary = s.people[index]
		for a in s.ath:
			if is_instance_valid(a) and is_same(a.info, person) and a.is_visible_in_tree():
				return a
	return null


## Atravessa a linha de atletas sem enquadrar o colega da raia ao lado.
## Escolhe o ponto de câmera só no corte, nunca durante o movimento.
func _clear_angle(s: Sport, center: Vector3, distance: float, preferred: float) -> float:
	var near: Array[Vector3] = []
	for a in s.ath:
		if a != subject and is_instance_valid(a) and a.is_visible_in_tree() and a.global_position.distance_to(center) < distance + 2.0:
			near.append(a.bone_pos(Athlete.Bn.PEITO))
			near.append(a.bone_pos(Athlete.Bn.CABECA))
	var best := preferred
	var cost := INF
	for angle: float in [preferred, -preferred, 0.0, 0.58, -0.58, 0.95, -0.95]:
		var pos := center + _axis.rotated(Vector3.UP, angle) * distance
		var score := absf(angle - preferred) * 0.08
		for q in near:
			var point := Geometry3D.get_closest_point_to_segment(q, center, pos)
			var gap := Vector2(q.x - point.x, q.z - point.z).length()
			score += maxf(0.0, 0.55 - gap) * 3.0
		if score < cost:
			cost = score
			best = angle
		if cost < 0.001:
			break
	return best


## Plano de corpo, detalhe da modalidade e olhar. Para a ficha interativa,
## mantém um enquadramento estável entre os dois painéis de informações.
func present(s: Sport, cam: TvCam, a: Athlete, time: float, dt: float, card := false) -> void:
	var eyes := frame(a, dt)
	var kind := str(s.ev["script"])
	var kit := str(s.ev["kit"])
	var climbing := kind in ["climb", "climb_speed"]
	var aquatic := kit in ["natacao", "polo", "sunga", "praia"] or kind in ["swim", "surf"]
	var scale := clampf(float(a.body["L"]["H"]) / 1.75, 0.78, 1.24)
	var shot := 3 if card or Hud.calm else (0 if time < DETAIL else (1 if time < FACE else 2))
	var cut := shot != _shot
	if cut and _lens != cam:
		_lens = cam
		_saved_lens = Vector3(cam.foco, cam.abertura, cam.mao)
	if not card:
		# A segunda expressão da ficha coincide com o close.
		a.face.portrait_t = maxf(0.0, time - DETAIL)
	var hip := a.bone_pos(Athlete.Bn.RAIZ)
	var shoulder := (a.bone_pos(Athlete.Bn.BRACO_E) + a.bone_pos(Athlete.Bn.BRACO_D)) * 0.5
	var center := eyes
	var span := 1.0
	var distance := 2.45
	var angle := 0.30
	var rise := 0.0
	var arc := -0.12
	var u := 0.0
	match shot:
		0:
			# Do chão à cabeça, ou a distância real até o assento e o aparelho.
			u = smoothstep(POSE - 0.18, DETAIL + 0.22, time)
			var feet := (a.bone_pos(Athlete.Bn.PE_E) + a.bone_pos(Athlete.Bn.PE_D)) * 0.5
			center = eyes.lerp(feet, 0.46)
			span = maxf(1.45 * scale, absf(eyes.y - feet.y) + 0.72 * scale) * lerpf(1.08, 0.96, u)
			distance = 3.40
			angle = -0.48
			arc = 0.23
			rise = lerpf(0.14, 0.02, u)
			if kind in ["equestrian", "dirt", "skate", "boat_race", "slalom", "sail", "surf"]:
				angle = -0.85
				span += 0.55
				rise = 0.45
			if kind in ["grapple", "fight", "volley", "fencing"]:
				distance = 2.25
				angle = 0.72
		1:
			# A câmera parte do número de peito e sobe para os ombros.
			u = smoothstep(DETAIL - 0.12, FACE + 0.15, time)
			center = shoulder.lerp(hip, lerpf(0.29, 0.14, u))
			span = 0.59 * scale
			distance = 1.74
			angle = 0.27
			arc = 0.17
			if kind in ["fight", "fencing", "archery", "shooting", "skeet", "racket", "field_throw"]:
				var hands := (a.palm(0) + a.palm(1)) * 0.5
				center = center.lerp(hands, 0.47)
				span = 0.87 * scale
				angle = 0.62
			elif aquatic or kit in ["ciclismo", "collant", "collant_curto", "hipismo", "skate", "colete", "vela"]:
				center = shoulder.lerp(eyes, 0.48)
				angle = 0.85
				span = 0.75 * scale
				rise = 0.12
		2:
			u = smoothstep(FACE - 0.28, END + 0.30, time)
			center = eyes - Vector3.UP * 0.085 * scale
			span = lerpf(0.76, 0.61, u) * scale
			angle = -0.26
			arc = 0.22
			rise = 0.05
		3:
			u = smoothstep(0.0, 2.7, elapsed) if not Hud.calm else 0.5
			center = eyes - Vector3.UP * 0.20 * scale
			span = lerpf(1.18, 0.98, u) * scale
			angle = 0.25
			rise = 0.04
	if kind in ["surf", "sail", "boat_race", "slalom"] or kit == "polo":
		rise = maxf(rise, 0.20)
	if cut:
		var facing := a.bone_xf(Athlete.Bn.CABECA).basis.z
		facing.y = 0.0
		_axis = facing.normalized() if facing.length_squared() > 0.04 else a.global_basis.z.normalized()
		_angle = _clear_angle(s, center, distance, angle)
		_center = center
		_shot = shot
	if climbing:
		# Olhar lateral alto na parede. Uma posição frontal ficaria dentro da via.
		_axis = Vector3.BACK
		_angle = 1.33 if a.global_position.x < 0.0 else -1.33
		rise = distance * 0.83
		arc = 0.0
	_center = _center.lerp(center, 1.0 - exp(-dt * 9.0))
	var forward := _axis.rotated(Vector3.UP, _angle + (0.0 if Hud.calm else arc * (u - 0.5)))
	var p := _center + forward * distance + Vector3.UP * rise
	var target := _center
	if not card:
		target -= Vector3.UP.cross(forward) * span * 0.11
	var depth := p.distance_to(target)
	var fov := rad_to_deg(2.0 * atan2(span * 0.5, depth))
	cam.foco = depth
	cam.abertura = 1.12 if card else 1.38
	cam.mao = 0.0 if Hud.calm else 0.44
	if card:
		# A câmera TV já multiplica a distância por tele e compensa o ângulo.
		var tele := maxf(cam.tele, 1.0) if TvCam.mode == 0 and not cam.locked else 1.0
		cam.to(target + (p - target) / tele, target, rad_to_deg(2.0 * atan2(span * tele * 0.5, depth)), 6.0)
		if cut:
			cam.cut(cam.pos, cam.at, cam.zoom)
	else:
		cam.place(p, target, fov, dt)
