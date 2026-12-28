class_name CarAccess
extends RefCounted
## Uma única sequência em coordenadas do carro. O mesmo relógio comanda porta, mãos, deslocamento
## do corpo, vidro, partida e, em um roubo, a saída do motorista. O que acontece antes de a porta
## abrir depende da situação:
##   NORMAL  — destrancado: maçaneta, entra, fecha e gira a chave;
##   VIDRO   — carro moderno trancado: tenta a maçaneta, estoura o vidro com o cotovelo, destranca
##             por dentro, o alarme dispara e a partida é na ligação direta;
##   GAZUA   — carro antigo trancado: abre o trinco com uma lâmina, sem barulho; ligação direta;
##   PUXAR   — com motorista, de mãos vazias: abre a porta, agarra e arranca quem dirige;
##   RENDER  — com motorista, arma de fogo na mão: aponta, a pessoa ergue as mãos e desce sozinha.

enum { NORMAL, VIDRO, GAZUA, PUXAR, RENDER }

const DOOR := 0.36               ## segundos para abrir a porta
const MOVE := 0.62               ## da rua ao banco
## Antes de a porta abrir, por situação, e quanto depois disso o corpo começa a entrar.
const PREP := [0.06, 1.62, 1.72, 0.26, 0.95]
const WAIT := [0.34, 0.34, 0.34, 1.32, 1.62]
const HIT := 0.74                ## o cotovelo chega ao vidro
const KEY := 0.5
const HOTWIRE := 1.45

var car: Vehicle
var entering: bool
var taxi: bool
var occupied: bool
var locked: bool
var method := NORMAL
var side: float
var seat: Dictionary
var outside: Vector3
var elapsed := 0.0
var opened := 0.0
var seated := 0.0
var _start_yaw: float
var _approach: float
var _prep: float
var _slide: float
var _shut: float                 ## a porta terminou de fechar
var _start_len := 0.0            ## chave ou ligação direta, depois de fechar
var _done_events := {}
var _hands := {}


func _init(v: Vehicle = null, feet := Vector3.ZERO, yaw := 0.0, getting_in := true, hiring := false, index := 0, armed := false) -> void:
	if v == null:
		return
	car = v
	entering = getting_in
	taxi = hiring
	occupied = entering and not taxi and v.mode == Vehicle.AI
	locked = entering and not taxi and not occupied and v.locked
	side = signf(v.to_local(feet).x)
	outside = feet
	seat = v.parts.seats[index]
	_start_yaw = yaw
	_approach = clampf(v.to_local(feet).distance_to(_handle()) / 2.5, 0.21, 0.52) if entering else 0.0
	if occupied:
		method = RENDER if armed else PUXAR
	elif locked:
		method = GAZUA if old_lock(v.def) else VIDRO
	_prep = PREP[method]
	_slide = _prep + float(WAIT[method])
	_shut = _slide + 0.98
	if entering and not taxi and not occupied:
		_start_len = HOTWIRE if locked else KEY
	v.set_meta("boarding", true)
	v.set_meta("boarding_side", side)
	if occupied:
		v.set_meta("driver_mood", "rendido" if method == RENDER else "arrancado")
	v.speed = 0.0
	v.velocity = Vector3.ZERO
	v.set_brake(true)


## Trinco antigo, sem alarme nem imobilizador: abre com lâmina.
static func old_lock(def: Dictionary) -> bool:
	return def.get("antigo", float(def.get("cintura", 1.0)) == 0.0)


func _handle() -> Vector3:
	return Vector3(side * (car.width * 0.5 + 0.44), car.to_local(outside).y, car.parts.front_door_rear + 0.09)


func clear() -> void:
	if not is_instance_valid(car):
		return
	car.set_front_door(side, 0.0)
	for key: String in ["boarding", "boarding_side", "driver_exit", "driver_mood"]:
		if car.has_meta(key):
			car.remove_meta(key)
	car.set_brake(false)


## Verdadeiro uma única vez, quando o relógio passa de `at`.
func _once(event: String, t: float, at: float) -> bool:
	if t < at or _done_events.has(event):
		return false
	_done_events[event] = true
	return true


## Ponto da porta da frente no mundo, já com o ângulo em que ela está aberta.
func _door(inset: float, below: float, along: float) -> Vector3:
	var hinge := car.parts.front_door_hinge
	var pivot := Vector3(hinge.x * side, hinge.y, hinge.z)
	var at := Vector3(side * (hinge.x - inset), hinge.y - below, car.parts.front_door_rear + along)
	return car.parts.root.global_transform * (pivot + Basis(Vector3.UP, -side * Vehicle.FrontDoors.OPEN_ANGLE * opened) * (at - pivot))


func _cabin(at: Vector3) -> Vector3:
	return car.parts.root.global_transform * ((seat.p as Vector3) + at)


## Mão `s` (1 esquerda, -1 direita) em um ponto do mundo, com os dedos para `fwd`.
func _hold(s: int, at: Vector3, fwd: Vector3, thumb: Vector3, weight: float, pole := Vector3.DOWN) -> void:
	if weight > float((_hands.get(s, [0, 0, 0, 0.0]) as Array)[3]):
		_hands[s] = [at, fwd, thumb, clampf(weight, 0.0, 1.0), pole]


static func _pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


func step(p: Player, dt: float) -> bool:
	elapsed += dt
	_hands.clear()
	var handle := _handle()
	var seat_pos: Vector3 = seat.p
	var face := car.rotation.y - side * PI * 0.5
	var into := car.global_basis.x * -side           # da rua para dentro do carro
	var ahead := car.global_basis.z
	var near := int(side)                            # mão do lado da dobradiça
	var point: Vector3
	var yaw: float
	var reach: float
	var force := 0.0
	var lean := 0.0
	var done: bool
	if entering:
		var t := elapsed - _approach
		var walk := smoothstep(0.0, _approach, elapsed)
		var move := smoothstep(_slide, _slide + MOVE, t)
		opened = smoothstep(_prep, _prep + DOOR, t) * (1.0 - smoothstep(_slide + 0.56, _shut - 0.05, t))
		seated = smoothstep(_slide + 0.04, _slide + 0.58, t)
		reach = _pulse(t, _prep - 0.2, _prep + 0.02, _slide, _slide + 0.24)
		reach += 0.78 * _pulse(t, _slide + 0.41, _slide + 0.62, _slide + 0.66, _shut)
		# Recuar junto à coluna deixa livre o arco da porta e a passagem do condutor.
		var back := handle
		back.z = seat_pos.z - (0.65 if occupied else 0.4)
		back.x += side * 0.12
		var stance := handle.lerp(back, smoothstep(_prep, _prep + 0.28, t))
		yaw = lerp_angle(_start_yaw, face, walk)
		match method:
			VIDRO:
				# de ombro para o carro, o cotovelo vai na frente
				var turn := _pulse(t, 0.36, 0.62, 0.82, 1.08)
				yaw = lerp_angle(yaw, face + side * 1.25, turn)
				var blow := _pulse(t, HIT - 0.11, HIT, HIT + 0.03, HIT + 0.24)
				stance.x -= side * (0.15 * blow - 0.09 * _pulse(t, 0.42, 0.6, HIT - 0.1, HIT))
				stance.z += 0.16 * turn
				_smash(p, t, turn, blow, near, into, ahead)
				force = 0.8 * _pulse(t, 0.1, 0.2, 0.2, 0.36)
				reach = maxf(reach, _pulse(t, -0.1, 0.08, 0.3, 0.42))
				lean = 9.0 * _pulse(t, 1.02, 1.2, 1.5, _prep + 0.1)
			GAZUA:
				_pick(t, near, into)
				lean = 13.0 * _pulse(t, 0.0, 0.25, _prep - 0.2, _prep + 0.05)
			PUXAR:
				force = _drag(p, t, near, into)
			RENDER:
				_threaten(p, t)
		point = outside.lerp(car.to_global(stance), walk)
		point = point.lerp(car.parts.root.to_global(seat_pos), move)
		yaw = lerp_angle(yaw, car.rotation.y, smoothstep(_slide - 0.03, _slide + 0.55, t))
		_open_hand(t, near, into, ahead)
		if _once("puxou", t, _prep - 0.02):
			CarSounds.play(car, "macaneta", -6.0)
		if _once("bateu", t, _shut - 0.1):
			CarSounds.play(car, "porta_fecha", -3.0)
		if _start_len > 0.0:
			lean += _ignition(t - _shut + 0.1)
		done = t >= _shut + _start_len
	else:
		var t := elapsed - 0.3
		# desliga e solta o volante antes de abrir
		_hold(-1, _cabin(_key()), car.global_basis * Vector3(0.1, 0.1, 1.0), Vector3.UP, _pulse(elapsed, 0.0, 0.13, 0.2, 0.34))
		opened = _pulse(t, 0.08, 0.41, 0.98, 1.3)
		seated = 1.0 - smoothstep(0.38, 0.9, t)
		reach = _pulse(t, 0.0, 0.14, 0.32, 0.58)
		reach += _pulse(t, 0.65, 0.94, 1.0, 1.34)
		handle.z = seat_pos.z - 0.39
		_hold(near, _door(0.09, 0.15, 0.42), car.global_basis * Vector3(side * 0.6, 0, 1.0), Vector3.UP, _pulse(t, -0.05, 0.1, 0.28, 0.46))
		_hold(near, _door(0.0, -0.01, 0.07), into, ahead, _pulse(t, 0.66, 0.86, 1.18, 1.36))
		point = car.parts.root.to_global(seat_pos).lerp(car.to_global(handle), smoothstep(0.32, 0.95, t))
		point = point.lerp(outside, smoothstep(1.02, 1.42, t))
		yaw = lerp_angle(car.rotation.y, face, smoothstep(0.38, 0.97, t))
		if _once("puxou", t, 0.06):
			CarSounds.play(car, "macaneta", -6.0)
		if _once("bateu", t, 1.24):
			CarSounds.play(car, "porta_fecha", -3.0)
		done = t >= 1.42
	car.set_front_door(side, opened)
	p.global_position = point
	p.rotation.y = yaw
	var seated_basis := car.parts.root.global_basis * Basis(Vector3.UP, float(seat.get("yaw", 0.0)))
	var basis := Basis(Vector3.UP, yaw).slerp(seated_basis.orthonormalized(), seated)
	p.body.global_transform = Transform3D(basis, point)
	p.anim.car_transition(seat, side, seated, clampf(reach, 0.0, 1.0), force, lean, _in_body(p.body.global_transform))
	return done


## As mãos no espaço do corpo, com o pulso recuado para a palma ficar no ponto pedido.
func _in_body(body: Transform3D) -> Dictionary:
	var inv := body.affine_inverse()
	var out := {}
	for s: int in _hands:
		var h: Array = _hands[s]
		var fwd := (inv.basis * (h[1] as Vector3)).normalized()
		out[s] = [inv * (h[0] as Vector3) - fwd * 0.085, fwd, inv.basis * (h[2] as Vector3), h[3], inv.basis * (h[4] as Vector3)]
	return out


## Maçaneta, quina da porta enquanto entra e puxador interno para fechar.
func _open_hand(t: float, near: int, into: Vector3, ahead: Vector3) -> void:
	_hold(near, _door(-0.045, 0.10, 0.15), into, ahead * 0.3 + Vector3.UP, _pulse(t, _prep - 0.2, _prep, _prep + 0.24, _prep + 0.44))
	if not occupied:
		_hold(near, _door(0.0, -0.02, 0.10), into + ahead * 0.4, Vector3.UP, 0.9 * _pulse(t, _prep + 0.32, _prep + 0.5, _slide + 0.16, _slide + 0.4))
	_hold(near, _door(0.09, 0.15, 0.42), car.global_basis * Vector3(side * 0.6, 0, 1.0), Vector3.UP, _pulse(t, _slide + 0.44, _slide + 0.62, _shut - 0.08, _shut + 0.12))


func _smash(p: Player, t: float, turn: float, blow: float, near: int, into: Vector3, ahead: Vector3) -> void:
	# a maçaneta não cede
	_hold(near, _door(-0.045, 0.10, 0.15), into, ahead * 0.3 + Vector3.UP, _pulse(t, -0.14, 0.06, 0.28, 0.42))
	if _once("tentou", t, 0.16):
		CarSounds.play(car, "tranco", -8.0)
	# braço dobrado na frente do peito, cotovelo apontado para o vidro
	var chest := p.body.global_transform * Vector3(near * 0.06, 1.34 + 0.02 * blow, 0.24 - 0.08 * blow)
	_hold(-near, chest, p.body.global_basis * Vector3(near, 0.1, 0.25), Vector3.UP, turn, into + Vector3.UP * 0.1)
	if _once("vidro", t, HIT):
		if car.break_window(side):
			Pad.rumble(0.5, 0.7, 0.16)
		else:
			CarSounds.play(car, "tranco", -4.0)
		if not old_lock(car.def):
			car.start_alarm()
	# passa a mão pela janela e puxa o pino por dentro
	var inside := _door(0.10, 0.07 - 0.05 * _pulse(t, 1.28, 1.4, 1.4, 1.5), 0.24)
	_hold(near, inside, into + Vector3.DOWN * 0.9, ahead, _pulse(t, 1.04, 1.24, 1.42, 1.6), Vector3.UP * 0.4 - into)
	if _once("destrancou", t, 1.38):
		CarSounds.play(car, "macaneta", -10.0, 1.3)


## Lâmina entre o vidro e a borracha: uma mão firma a porta, a outra sobe e desce procurando o trinco.
func _pick(t: float, near: int, into: Vector3) -> void:
	var on := _pulse(t, -0.05, 0.2, _prep - 0.32, _prep - 0.12)
	var fish := 0.045 * sin(t * 11.0) + 0.02 * sin(t * 27.0)
	_hold(-near, _door(-0.05, -0.07 + fish, 0.30), into * 0.6 + Vector3.DOWN, -into, on)
	_hold(near, _door(-0.045, 0.06, 0.52), into, Vector3.UP, on * 0.95)
	for i in 3:
		if _once("gazua%d" % i, t, 0.3 + 0.42 * i):
			CarSounds.play(car, "fechadura", -12.0)


## Agarra quem dirige pela roupa com as duas mãos e puxa para fora com o peso do corpo.
func _drag(p: Player, t: float, near: int, into: Vector3) -> float:
	var pull_at := _prep + 0.5
	var progress := smoothstep(pull_at, _slide - 0.12, t)
	if t >= pull_at - 0.2:
		car.set_meta("driver_exit", progress)
	var grab := _pulse(t, _prep + 0.26, pull_at, _slide - 0.5, _slide - 0.22)
	var xf := VehicleCrew.exit_transform(car, car.parts.seats[0], progress)
	var chest := xf.origin + Vector3.UP * lerpf(float(seat.get("h", 0.4)) + 0.42, 1.18, progress) - into * 0.06
	var along := car.global_basis.z
	_hold(near, chest + along * 0.02 + Vector3.UP * 0.08, into + along, Vector3.UP, grab)
	_hold(-near, chest - along * 0.13 - Vector3.UP * 0.10, into + along * 0.7, Vector3.UP, grab)
	if _once("agarrou", t, pull_at):
		Pad.rumble(0.35, 0.55, 0.2)
	if progress >= 1.0 and _once("fora", t, 0.0):
		p.game.crew.throw_out(car, p.global_position, true)
	# abre com um tranco e depois arranca a pessoa
	return maxf(0.7 * _pulse(t, _prep, _prep + 0.14, _prep + 0.18, _prep + 0.36), _pulse(t, pull_at, pull_at + 0.22, _slide - 0.55, _slide - 0.2))


## Arma apontada; a pessoa ergue as mãos, abre a própria porta e desce.
func _threaten(p: Player, t: float) -> void:
	var out := _prep + 0.42
	var progress := smoothstep(out, _slide - 0.1, t)
	car.set_meta("driver_exit", progress)
	var xf := VehicleCrew.exit_transform(car, car.parts.seats[0], progress)
	if progress >= 1.0 and _once("fora", t, 0.0):
		p.game.crew.throw_out(car, p.global_position, false)
	var head := xf.origin + Vector3.UP * lerpf(float(seat.get("h", 0.4)) + 0.6, 1.4, progress)
	var shoulder := p.body.global_transform * Vector3(-0.17, 1.38, 0.05)
	var dir := (head - shoulder).normalized()
	_hold(-1, shoulder + dir * 0.52, dir, Vector3.UP, _pulse(t, -0.1, 0.2, _slide - 0.12, _slide + 0.1))


func _key() -> Vector3:
	return (seat.get("wheel_center", Vector3(0, 0.6, 0.4)) as Vector3) + Vector3(-0.19, -0.13, 0.02)


## Chave (ou botão) com a mão direita, ou os fios embaixo da coluna. Devolve a inclinação do tronco.
func _ignition(t: float) -> float:
	if t <= 0.0:
		return 0.0
	var fwd := car.global_basis * Vector3(0.12, 0.05, 1.0)
	var kind := "eletrico" if car.power.kind == "eletrico" else ("arranque_moto" if car.power.kind == "moto" else "arranque")
	if not locked:
		_hold(-1, _cabin(_key()), fwd, car.global_basis * Vector3(0.6 * sin(t * 6.0), 1, 0), _pulse(t, 0.0, 0.18, KEY - 0.1, KEY + 0.08))
		if _once("partida", t, 0.2):
			CarSounds.play(car, kind, -7.0)
		return 0.0
	var wheel: Vector3 = seat.get("wheel_center", Vector3(0, 0.6, 0.4))
	var on := _pulse(t, 0.0, 0.26, HOTWIRE - 0.22, HOTWIRE + 0.08)
	var work := 0.016 * sin(t * 13.0)
	var under := wheel + Vector3(0, -0.20, 0.05)
	_hold(1, _cabin(under + Vector3(0.05 + work, 0, 0)), car.global_basis * Vector3(-0.5, 0.25, 1.0), Vector3.UP, on)
	_hold(-1, _cabin(under + Vector3(-0.05 - work, 0.015, 0)), car.global_basis * Vector3(0.5, 0.25, 1.0), Vector3.UP, on)
	for i in 3:
		if _once("faisca%d" % i, t, 0.5 + 0.22 * i):
			CarSounds.play(car, "faisca", -10.0)
			_spark(_cabin(under + Vector3(0, 0.01, 0.03)))
	if _once("partida", t, 0.98):
		CarSounds.play(car, kind, -6.0)
		car.stop_alarm()
	return 20.0 * on


func _spark(at: Vector3) -> void:
	if not car.is_inside_tree():
		return
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.explosiveness = 0.9
	s.amount = 14
	s.lifetime = 0.35
	s.spread = 70.0
	s.direction = Vector3(0, 0.6, -1)
	s.initial_velocity_min = 0.5
	s.initial_velocity_max = 1.6
	var dot := BoxMesh.new()
	dot.size = Vector3(0.004, 0.004, 0.012)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.75, 0.35)
	mat.emission_energy_multiplier = 5.0
	dot.material = mat
	s.mesh = dot
	car.add_child(s)
	s.global_position = at
	s.emitting = true
	s.finished.connect(s.queue_free)
