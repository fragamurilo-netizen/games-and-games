class_name Portrait
extends RefCounted
## Apresentação de um atleta. A luz pertence à cena, os gestos ao atleta.
## Não modifica as câmeras nem a iluminação que a prova usa depois da largada.

var subject: Athlete
var elapsed := 0.0
var _lights: Node3D
var _key: SpotLight3D
var _edge: SpotLight3D
var _head := Vector3.ZERO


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
	if is_instance_valid(_lights):
		_lights.visible = false


## Acompanha o rosto sem transmitir o balanço de cada respiração à lente.
func frame(a: Athlete, dt: float) -> Vector3:
	var head := a.bone_pos(Athlete.Bn.CABECA) + Vector3.UP * 0.062
	if subject != a:
		stop()
		subject = a
		elapsed = 0.0
		_head = head
		if a.mode == 0 and Athlete.STAND.has(a.clip) and not a.held[0] and not a.held[1]:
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
