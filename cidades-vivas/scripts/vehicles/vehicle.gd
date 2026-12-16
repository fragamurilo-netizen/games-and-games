class_name Vehicle
extends CharacterBody3D
## Um veículo do mundo. Três jeitos de existir:
##   PARKED — parado na vaga (dá para arrombar e levar);
##   AI     — no trânsito, posicionado pelo Traffic ao longo das faixas;
##   PLAYER — dirigido pelo jogador (física de arcade: aceleração, freio, esterço pela velocidade,
##            derrapagem lateral, batidas que tiram velocidade e lataria).
## Frente = +Z. Lanchas só andam onde é água.

enum { PARKED, AI, PLAYER }

const LAYER_VEHICLE := 4
const LAYER_TRAFFIC := 32

signal crashed(impact: float, other: Object)
## Encostou devagar numa pessoa (abaixo da velocidade de atropelamento): quem dirige decide se
## a pessoa é empurrada, cambaleia ou cai (ActionGate).
signal nudged(other: Object, push: Vector3, speed: float)

var def: Dictionary = {}
var kind := ""
var color := Color.WHITE
var mode := PARKED
var parts: VehicleBuilder.Parts
var length := 4.3
var width := 1.75
var speed := 0.0               # m/s ao longo da frente (negativo = ré)
var steer := 0.0
var health := 100.0
var locked := true
var owner_id := -1             # pessoa dona (estacionado)
var driver_id := -1            # pessoa dirigindo (-1 ninguém; -2 jogador)
var is_bus := false
var is_taxi := false
var is_police := false
var service := ""
var siren_on := false
var lights_on := false
var braking := false
var _wheel_angle := 0.0
var _siren_t := 0.0
var _water_check := 0.0
var terrain: Terrain           # para lancha
var mass := 1300.0             # kg (data/vehicles.json, "massa")
var _pitch := 0.0              # balanço da carroceria (frente baixa ao frear, traseira ao acelerar)
var _roll := 0.0               # inclinação para fora da curva
var _last_speed := 0.0
var _yaw_rate := 0.0           # rad/s (pneus)
var grip := 1.0                # atrito do chão debaixo do carro
var damage: BodyDamage         # amassados e peças soltas (criado na primeira batida)
var _ground: Dictionary = {}   # piso atual (Terrain.GROUND)
var slip := 0.0                # velocidade lateral (m/s): derrapando quando passa de ~1,5
# suspensão por roda (só visual; a colisão continua sendo a caixa do carro)
var _wheel_nodes: Array = []   # suporte de cada roda, fora da carroceria (não inclina com ela)
var _wheel_rest: Array = []    # posição local de repouso de cada suporte
var _corner_y: PackedFloat32Array = PackedFloat32Array()   # altura da carroceria em cada roda
var _corner_v: PackedFloat32Array = PackedFloat32Array()   # velocidade da mola em cada roda
var _terrain_pitch := 0.0
var _terrain_roll := 0.0


func setup(vdef: Dictionary, col: Color, extra := {}) -> void:
	def = vdef
	kind = vdef.get("id", "sedan")
	color = col
	length = float(vdef.get("comp", 4.3))
	width = float(vdef.get("larg", 1.75))
	service = vdef.get("servico", "")
	is_bus = service == "onibus"
	is_taxi = kind == "taxi"
	is_police = kind == "viatura"
	mass = float(vdef.get("massa", 1300.0))
	name = "%s_%d" % [kind, get_instance_id()]
	parts = VehicleBuilder.build(vdef, col, extra)
	add_child(parts.root)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var h := float(vdef.get("alt", 1.45))
	bs.size = Vector3(width * 0.96, h * 0.7, length * 0.97)
	cs.shape = bs
	cs.position = Vector3(0, h * 0.45, 0)
	add_child(cs)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	_setup_suspension()
	set_mode(PARKED)


func set_mode(m: int) -> void:
	mode = m
	if m == AI:
		collision_layer = LAYER_TRAFFIC
		collision_mask = 0
	else:
		collision_layer = LAYER_VEHICLE
		collision_mask = 1 | LAYER_VEHICLE | LAYER_TRAFFIC | 2 if m == PLAYER else 0


func is_boat() -> bool:
	return def.get("classe", "") == "barco"


func two_wheels() -> bool:
	return def.get("classe", "") in ["moto", "bicicleta", "skate"]


func fragility() -> float:
	return float(def.get("fragil", {"moto": 1.8, "bicicleta": 2.5, "skate": 2.5, "onibus": 0.5, "barco": 1.0}.get(def.get("classe", ""), 1.0)))


func max_speed() -> float:
	return float(def.get("vel_max", 40.0))


func seat_world() -> Vector3:
	return global_transform * parts.seat_driver


func exit_point() -> Vector3:
	return global_transform * parts.exit_left


func set_brake(on: bool) -> void:
	if on == braking:
		return
	braking = on
	parts.brake_mat.emission_energy_multiplier = 2.5 if on else (0.9 if lights_on else 0.3)


func set_lights(on: bool) -> void:
	lights_on = on
	parts.head_mat.emission_energy_multiplier = 3.0 if on else 0.0
	if not braking:
		parts.brake_mat.emission_energy_multiplier = 0.9 if on else 0.3


func spin_wheels(dist: float) -> void:
	if parts.wheel_r <= 0.0:
		return
	_wheel_angle += dist / parts.wheel_r
	for w: Node3D in parts.wheels:
		w.rotation.x = _wheel_angle
	for fw: Node3D in parts.front_wheels:
		fw.rotation.y = steer * 0.6


func _process(delta: float) -> void:
	if siren_on and parts.siren.size() == 2:
		_siren_t += delta
		var on := int(_siren_t * 6.0) % 2 == 0
		(parts.siren[0].material_override as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.2
		(parts.siren[1].material_override as StandardMaterial3D).emission_energy_multiplier = 0.2 if on else 6.0


# ------------------------------------------------------------------ direção do jogador

func drive(delta: float, throttle: float, brake: float, steer_in: float, handbrake: bool) -> void:
	## Física de arcade. throttle/brake 0..1, steer_in -1..1 (positivo = esquerda).
	var vmax := max_speed()
	var accel := float(def.get("acel", 7.0))
	var brk := float(def.get("freio", 14.0))
	var turn_rate := float(def.get("giro", 2.2))
	if health <= 0.0:
		throttle = 0.0
	# aceleração / freio / ré
	if throttle > 0.0:
		if speed < -0.5:
			speed = move_toward(speed, 0.0, brk * delta)
		else:
			speed += accel * throttle * minf(grip * 1.25, 1.0) * (1.0 - clampf(speed / vmax, 0.0, 1.0) * 0.85) * delta
	elif brake > 0.0:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, brk * brake * delta)
		else:
			speed = move_toward(speed, -vmax * 0.25, accel * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, (1.5 + absf(speed) * 0.05) * delta)
	if handbrake:
		speed = move_toward(speed, 0.0, brk * 0.6 * delta)
	# piso mole: areia fofa e lama seguram o carro e o pneu patina ao acelerar
	var sink := float(_ground.get("atolar", 0.0)) * (1.6 if two_wheels() else (0.7 if kind == "onibus" else 1.0))
	if sink > 0.0:
		# cresce com a velocidade: devagar o carro sai do lugar, rápido não passa de ~30 km/h
		# na areia fofa nem de ~13 km/h na lama
		speed = move_toward(speed, 0.0, sink * clampf(absf(speed) / 8.0, 0.1, 1.5) * delta)
	set_brake(brake > 0.0 and speed > 0.3 or handbrake)
	# esterço: menos ângulo em alta velocidade
	var steer_target := steer_in * lerpf(0.6, 0.18, clampf(absf(speed) / vmax, 0.0, 1.0))
	steer = move_toward(steer, steer_target, delta * 2.5)
	_tires(delta, handbrake, turn_rate)
	velocity.y = 0.0
	var fwd := global_transform.basis.z
	var lateral := global_transform.basis.x
	var before := global_position
	if is_boat():
		_boat_move(delta)
	else:
		move_and_slide()
		_settle_height(delta)
	# batidas: o dano vem da energia do impacto (½·m·v², só a parte contra a superfície);
	# bater de frente para quase tudo, raspar de lado perde pouco
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		var head_on := maxf(-fwd.dot(n), 0.0)
		var impact := absf(speed) * head_on + absf(velocity.dot(n)) * (1.0 - head_on)
		var hit_obj: Object = col.get_collider()
		if hit_obj is Breakable and not (hit_obj as Breakable).broken_flag:
			# cerca, vidro, hidrante: quebra se vier rápido; o carro passa perdendo um pouco
			var keep_b := (hit_obj as Breakable).car_impact(impact, fwd * signf(speed), mass)
			if keep_b >= 0.0:
				speed *= keep_b
				health -= impact * 0.25 * fragility()
				crashed.emit(impact * 0.3, hit_obj)
				continue
		if impact > 3.0:
			var other: Object = col.get_collider()
			var other_mass := 1.0e9
			if other is Vehicle:
				other_mass = (other as Vehicle).mass
			elif other is CharacterBody3D:
				other_mass = 80.0
			# parte da velocidade que sobra depende de quem é mais pesado
			var keep := clampf(1.0 - other_mass / (other_mass + mass), 0.0, 0.9)
			speed *= lerpf(0.15 + keep * 0.6, 0.85, 1.0 - head_on)
			# dano cresce com o quadrado da velocidade (energia por kg); moto e bicicleta
			# são mais frágeis que carro, ônibus é mais robusto
			health -= clampf(impact * impact * 0.06 * fragility(), 0.0, 100.0)
			# lataria: amassa onde bateu (e o outro carro também)
			var now := Time.get_ticks_msec() * 0.001
			dent(col.get_position(), n, impact, now)
			if other is Vehicle:
				(other as Vehicle).dent(col.get_position(), -n, impact * 0.8, now)
			crashed.emit(impact, other)
		elif absf(speed) > 0.3 and col.get_collider() is NpcBody:
			# empurra para a frente e para o lado em que a pessoa está, para ela sair do caminho
			var to_p := (col.get_collider() as Node3D).global_position - global_position
			var push := -n + lateral * signf(to_p.dot(lateral) + 0.001) * 0.7
			push.y = 0.0
			nudged.emit(col.get_collider(), push.normalized(), absf(speed))
	_push_loose_props(delta, fwd)
	var moved := (global_position - before).dot(fwd)
	spin_wheels(moved)
	if not is_boat():
		_body_motion(delta)


## Amassa a lataria no ponto (mundo); a normal aponta para dentro deste carro.
func dent(at: Vector3, normal: Vector3, impact: float, now: float) -> void:
	if damage == null:
		damage = BodyDamage.new(self)
	damage.hit(at, normal, impact, now)


## Pneus (modelo de bicicleta): cada eixo gera força lateral pelo ângulo de deriva, com
## saturação (o pneu agarra até um limite e depois escorrega). A força depende do atrito do
## chão (grip) e do peso em cada eixo; freio de mão tira aderência da traseira (derrapa).
## Em baixa velocidade vira o modelo cinemático (manobra sem tremer).
func _tires(delta: float, handbrake: bool, turn_rate: float) -> void:
	var fwd := global_transform.basis.z
	var lateral := global_transform.basis.x
	var u := speed
	var v := velocity.dot(lateral)
	var wb := maxf(length * 0.62, 0.5)
	var a := wb * 0.5
	var b := wb * 0.5
	var iz := mass * (length * length + width * width) / 12.0
	var g := 9.8
	grip = surface_grip()
	var mu := grip * (1.0 if not two_wheels() else 0.9)
	var nf := mass * g * b / wb
	var nr := mass * g * a / wb
	var mu_r := mu * (0.35 if handbrake else 1.0)
	var steer_eff := steer * (turn_rate / 2.2)
	# ré e manobra: modelo cinemático; de frente acima de ~5 km/h os pneus mandam
	var k_dyn := clampf((u - 1.5) / 3.0, 0.0, 1.0)
	var steps := 4
	var h := delta / float(steps)
	var r := _yaw_rate
	for i in steps:
		var su := maxf(u, 0.5)
		var af := atan2(v + a * r, su) - steer_eff
		var ar := atan2(v - b * r, su)
		# traseira um pouco mais firme que a dianteira: o carro sai de frente (sobesterço) no
		# limite, como carro de rua, e só sai de traseira com freio de mão
		var fyf := -mu * nf * tire_curve(af, 0.085)
		var fyr := -mu_r * nr * tire_curve(ar, 0.06)
		var dv := (fyf * cos(steer_eff) + fyr) / mass - u * r
		var dr := (a * fyf * cos(steer_eff) - b * fyr) / iz
		v += dv * h
		r += dr * h
		if k_dyn > 0.0:
			u += v * r * h * k_dyn     # girando de lado, a velocidade para a frente vira lateral
	# manobra: devagar o carro segue o esterço sem derrapar
	var r_kin := u * tan(steer_eff) / wb
	r = lerpf(r_kin, r, k_dyn)
	v = lerpf(v * pow(0.02, delta), v, k_dyn)
	_yaw_rate = r
	speed = u
	slip = absf(v)
	rotate_y(r * delta)
	fwd = global_transform.basis.z
	lateral = global_transform.basis.x
	velocity = fwd * u + lateral * v


## Curva do pneu: sobe quase reto até ~5° de deriva, pico perto de 8° e cai um pouco depois.
static func tire_curve(alpha: float, scale := 0.07) -> float:
	var x := alpha / scale
	return sin(1.4 * atan(x)) / sin(1.4 * atan(1.6)) * 0.98


## Atrito do chão sob o carro (1 = asfalto seco): areia, terra e lama escorregam.
func surface_grip() -> float:
	_ground = Terrain.ground(global_position.x, global_position.z)
	return float(_ground.get("grip", 1.0))


## Objetos soltos na frente (lixeira, vaso, cone): o carro não para neles como num muro.
## Leve: é arremessado e o carro quase não sente. Médio: é empurrado e o carro perde velocidade.
func _push_loose_props(_delta: float, fwd: Vector3) -> void:
	if absf(speed) < 0.6:
		return
	var h := float(def.get("alt", 1.45))
	var ahead := fwd * signf(speed) * (length * 0.5 + 0.2)
	var xf := Transform3D(global_transform.basis, global_position + ahead * 0.5 + Vector3(0, h * 0.4, 0))
	for p: PhysProp in PhysProp.overlapping(get_world_3d(), xf, Vector3(width * 0.5, h * 0.4, length * 0.5 + 0.25)):
		if p.linear_velocity.length() > absf(speed) * 0.8:
			continue   # já está voando à frente
		var v := absf(speed)
		var dir := (fwd * signf(speed) + (p.global_position - global_position).normalized() * 0.4)
		dir.y = 0.0
		dir = dir.normalized()
		var up := 0.35 if p.kind == "leve" else 0.12
		p.knock((dir * 1.25 + Vector3.UP * up) * v * p.mass, p.global_position + Vector3(0, p.size.y * 0.75, 0))
		speed *= clampf(1.0 - p.mass / (p.mass + mass) * 1.6, 0.4, 1.0)
		health -= p.mass * v * 0.002
		crashed.emit(v * 0.3, p)


## Balanço da carroceria: mola simples entre a aceleração e a inclinação visual.
## Tira as rodas de dentro da carroceria para que fiquem no chão enquanto ela balança sobre as
## molas. Moto, bicicleta e barco ficam como estão (inclinam junto).
func _setup_suspension() -> void:
	if two_wheels() or is_boat() or parts.wheels.is_empty():
		return
	for w: Node3D in parts.wheels:
		var holder := w.get_parent() as Node3D
		if holder == null or holder == parts.root:
			continue
		var xf := holder.transform
		parts.root.remove_child(holder)
		add_child(holder)
		holder.transform = xf
		_wheel_nodes.append(holder)
		_wheel_rest.append(xf.origin)
	_corner_y.resize(_wheel_nodes.size())
	_corner_v.resize(_wheel_nodes.size())


## Cada roda acha o chão com um raio e acompanha meio-fio, rampa e buraco; a carroceria segue as
## quatro molas (mola e amortecedor por canto), então inclina ao subir na calçada com uma roda
## e quica um pouco depois de um degrau.
func _suspension(delta: float) -> void:
	if _wheel_nodes.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var xf := global_transform
	var inv := xf.affine_inverse()
	var k := float(def.get("mola", 180.0 if kind != "onibus" else 120.0))
	var c := 2.0 * sqrt(k) * 0.45
	var n := _wheel_nodes.size()
	var sum_front := 0.0
	var sum_rear := 0.0
	var nf := 0
	var nr := 0
	var sum_left := 0.0
	var sum_right := 0.0
	var mean := 0.0
	for i in n:
		var rest: Vector3 = _wheel_rest[i]
		var top := xf * Vector3(rest.x, 0.6, rest.z)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3(0, -1.6, 0), 1)
		var hit := space.intersect_ray(q)
		var ground := 0.0
		if hit:
			ground = clampf((inv * (hit["position"] as Vector3)).y, -0.25, 0.3)
		var holder: Node3D = _wheel_nodes[i]
		holder.position.y = rest.y + ground
		# mola: a carroceria nesse canto persegue a altura do chão
		var acc := k * (ground - _corner_y[i]) - c * _corner_v[i]
		_corner_v[i] += acc * delta
		_corner_y[i] += _corner_v[i] * delta
		mean += _corner_y[i]
		if rest.z > 0.0:
			sum_front += _corner_y[i]
			nf += 1
		else:
			sum_rear += _corner_y[i]
			nr += 1
		if rest.x > 0.0:
			sum_left += _corner_y[i]
		else:
			sum_right += _corner_y[i]
	mean /= float(n)
	var wb := 0.0
	var track := width * 0.8
	for r: Vector3 in _wheel_rest:
		wb = maxf(wb, absf(r.z) * 2.0)
		track = maxf(track, absf(r.x) * 2.0)
	var pitch := 0.0
	if nf > 0 and nr > 0:
		pitch = atan2(sum_front / nf - sum_rear / nr, maxf(wb, 1.0))
	var roll := atan2((sum_left - sum_right) / (n * 0.5), maxf(track, 0.8))
	parts.root.position.y = mean
	_terrain_pitch = pitch
	_terrain_roll = roll


func _body_motion(delta: float) -> void:
	var acc := (speed - _last_speed) / maxf(delta, 0.0001)
	_last_speed = speed
	var lat := speed * absf(speed) * tan(steer) / maxf(length * 0.62, 0.5) * 0.1
	if two_wheels():
		_pitch = lerpf(_pitch, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		parts.root.rotation.z = lerpf(parts.root.rotation.z, -steer * clampf(speed / 10.0, 0.0, 1.0) * 0.6, delta * 6.0)
		parts.root.rotation.x = 0.0
		return
	var soft := 1.0 if kind != "onibus" else 0.6
	_pitch = lerpf(_pitch, clampf(acc * 0.006, -0.06, 0.045) * soft, clampf(delta * 6.0, 0.0, 1.0))
	_roll = lerpf(_roll, clampf(lat * 0.01, -0.07, 0.07) * soft, clampf(delta * 5.0, 0.0, 1.0))
	_suspension(delta)
	parts.root.rotation.x = -_pitch - _terrain_pitch
	parts.root.rotation.z = _roll + _terrain_roll


func _settle_height(delta: float) -> void:
	# acompanha o chão (rua, calçada, rampa) com um raio para baixo
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -4.0, 0), 1)
	var hit := space.intersect_ray(q)
	if hit:
		global_position.y = lerpf(global_position.y, (hit["position"] as Vector3).y, clampf(delta * 12.0, 0.0, 1.0))


func _boat_move(delta: float) -> void:
	var nxt := global_position + velocity * delta
	if terrain and terrain.height(nxt.x, nxt.z) > terrain.sea_level - 0.35:
		speed = 0.0
		velocity = Vector3.ZERO
		return
	global_position = nxt
	global_position.y = (terrain.sea_level if terrain else -0.6) - 0.35 + sin(Time.get_ticks_msec() * 0.002) * 0.05
	parts.root.rotation.x = -clampf(speed / max_speed(), 0.0, 1.0) * 0.12
