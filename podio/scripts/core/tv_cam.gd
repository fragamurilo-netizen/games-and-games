class_name TvCam
extends Camera3D
## Câmera de transmissão: segue um ponto com suavidade, corta e treme. As provas pedem o enquadramento
## com to() e cut(); o jogador escolhe a vista (V ou a alavanca direita) e ela é aplicada por cima.
## Na vista "TV" a câmera trabalha como numa transmissão de verdade: fica mais longe com lente longa (o mesmo
## enquadramento, com a perspectiva achatada e o fundo desfocado) e, nas provas que pedem, fica presa a um ponto
## (tripé), girando e dando zoom para acompanhar, e troca de ponto com corte seco.

const MODES := ["TV", "Próxima", "Alta", "No atleta"]
static var mode := 0
static var shake_k := 1.0          # opção de acessibilidade: 0 tira o tremor
var locked := false                # provas de mira mandam na câmera
var follow: Callable               # devolve [posição, giro, distância, altura] do atleta, ou [] se não houver
var _yaw := 0.0
var tele := 1.0                    # quantas vezes mais longe que o pedido (a lente fecha na mesma medida)
var tripod := false                # presa a um ponto: gira e dá zoom; muda de ponto com corte
var live := true                   # falso na apresentação: aí vale o movimento pedido pela prova
var pan_max := 46.0                # graus que o tripé gira antes de passar para a câmera seguinte
var cuts := 0                      # quantos cortes já fez (para testes)
var _anchor := Vector3.ZERO
var _has_anchor := false
var _shot_t := 0.0
var _last_at := Vector3.ZERO
var _vel := Vector3.ZERO
var _snap := false
var _dt := -1.0

var pos := Vector3(0, 5, 10)
var at := Vector3.ZERO
var zoom := 40.0
var k := 5.0
var shake := 0.0
var _p := Vector3(0, 5, 10)
var _a := Vector3.ZERO
var _z := 40.0
var _t := 0.0


func _init() -> void:
	near = 0.08
	far = 2200.0
	fov = 40.0
	attributes = CameraAttributesPractical.new()


func to(p: Vector3, look: Vector3, z := 40.0, speed := 5.0) -> void:
	pos = p
	at = look
	zoom = z
	k = speed


func cut(p: Vector3, look: Vector3, z := 40.0) -> void:
	to(p, look, z, k)
	_has_anchor = false
	_last_at = look
	_vel = Vector3.ZERO
	_dt = 0.0
	var v := _view()
	_p = v[0]
	_a = v[1]
	_z = v[2]
	step(0.0)


func step(dt: float) -> void:
	_t += dt
	_dt = dt
	var w := 1.0 - exp(-k * dt)
	var v := _view()
	if _snap:
		# corte seco para a câmera seguinte
		_snap = false
		cuts += 1
		_p = v[0]
		_a = v[1]
		_z = v[2]
	_p = _p.lerp(v[0], w)
	_a = _a.lerp(v[1], w)
	_z = lerpf(_z, v[2], w)
	shake = maxf(0.0, shake - dt * 1.8)
	var s := shake * shake * 0.25 * shake_k
	var o := Vector3(sin(_t * 47.0), sin(_t * 53.0 + 1.0), sin(_t * 41.0 + 2.0)) * s
	# o operador nunca fica perfeitamente parado: quanto mais fechada a lente, mais aparece
	var dist := _p.distance_to(_a)
	o += Vector3(sin(_t * 0.7), sin(_t * 0.9 + 1.0), 0) * 0.006 * shake_k * maxf(1.0, dist * 0.12)
	position = _p + o
	if _p.distance_squared_to(_a) > 0.0001:
		var up := Vector3.UP if absf((_a - _p).normalized().y) < 0.99 else Vector3.FORWARD
		look_at_from_position(_p + o, _a + o * 0.5, up)
	fov = _z
	# lente longa desfoca o fundo
	var ca := attributes as CameraAttributesPractical
	if ca != null:
		var on := Stage.quality >= 1 and _z < 26.0 and not locked
		ca.dof_blur_far_enabled = on
		if on:
			ca.dof_blur_far_distance = dist * 1.9 + 4.0
			ca.dof_blur_far_transition = dist * 2.2 + 6.0
			ca.dof_blur_amount = clampf((26.0 - _z) * 0.006, 0.0, 0.085)


## A vista "TV": de mais longe, com lente longa; com tripé, de um ponto fixo.
func _tv(dt: float) -> Array:
	var kt := maxf(tele, 1.0)
	var d := pos - at
	var p := at + d * kt
	var z := rad_to_deg(2.0 * atan(tan(deg_to_rad(zoom) * 0.5) / kt))
	if not tripod or not live:
		_has_anchor = false
		return [p, at, z]
	var jump := at.distance_to(_last_at)
	if dt > 0.0:
		if jump < 2.5:
			_vel = _vel.lerp((at - _last_at) / dt, 0.08)
		_last_at = at
	_shot_t += dt
	var need := not _has_anchor or jump > 6.0
	if _has_anchor:
		var d1 := _anchor - at
		var ang := rad_to_deg(d.angle_to(d1))
		var ratio := d1.length() / maxf(d.length() * kt, 0.01)
		if (ang > pan_max or ratio > 2.3 or ratio < 0.5) and _shot_t > 1.8:
			need = true
		if ang > 75.0 or ratio > 3.5 or ratio < 0.3:
			need = true
	if need:
		# a câmera seguinte fica adiante do movimento, para o plano durar: o atleta vem, passa e vai embora
		var lead := Vector3(_vel.x, 0, _vel.z) * 3.2
		var far_max := d.length() * kt * 1.75
		_anchor = p + lead
		if (_anchor - at).length() > far_max:
			_anchor = at + (_anchor - at).normalized() * far_max
		_anchor.y = maxf(p.y, 0.5)
		_snap = _has_anchor or _shot_t > 0.5
		_has_anchor = true
		_shot_t = 0.0
	var dn := (_anchor - at).length()
	var zz := clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(zoom) * 0.5) * d.length() / maxf(dn, 0.1))), 4.0, 70.0)
	# o operador deixa espaço na frente de quem corre
	return [_anchor, at + _vel * 0.12, zz]


## Enquadramento pedido pela prova, visto do jeito que o jogador escolheu.
func _view() -> Array:
	if locked:
		return [pos, at, zoom]
	if mode == 0:
		return _tv(get_process_delta_time() if _dt < 0.0 else _dt)
	var d := pos - at
	var L := d.length()
	if mode == 3 and follow.is_valid():
		var f: Array = follow.call()
		if f.size() == 4:
			_yaw = lerp_angle(_yaw, float(f[1]), 0.06)
			var fw := Vector3(sin(_yaw), 0, cos(_yaw))
			var c: Vector3 = f[0]
			return [c - fw * float(f[2]) + Vector3.UP * float(f[3]), c + fw * 5.0 + Vector3.UP * float(f[3]) * 0.42, 52.0]
	if mode == 2:
		return [at + Vector3(d.x * 0.78, maxf(d.y, 0.0) + L * 0.55 + 0.5, d.z * 0.78), at, zoom]
	return [at + d * 0.64 + Vector3(0, 0.15, 0), at, zoom]
