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
signal pushed_person(nb: Node, fell: bool)   # encostou devagar numa pessoa e a derrubou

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
var chassis: Chassis           # suspensão, pneus e chão (só quando alguém dirige)
var damage: BodyDamage         # lataria amassando por região e peças que soltam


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
	chassis = Chassis.new()
	chassis.setup(self)
	damage = BodyDamage.new()
	damage.setup(self)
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
	var s_in := speed
	# aceleração / freio / ré
	if throttle > 0.0:
		if speed < -0.5:
			speed = move_toward(speed, 0.0, brk * delta)
		else:
			speed += accel * throttle * (1.0 - clampf(speed / vmax, 0.0, 1.0) * 0.85) * delta
	elif brake > 0.0:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, brk * brake * delta)
		else:
			speed = move_toward(speed, -vmax * 0.25, accel * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, (1.5 + absf(speed) * 0.05) * delta)
	if handbrake:
		speed = move_toward(speed, 0.0, brk * 0.6 * delta)
	set_brake(brake > 0.0 and speed > 0.3 or handbrake)
	# o chão limita tração e freio (asfalto quase nada; areia e lama patinam e seguram)
	if not is_boat():
		damage.tick(delta)
		chassis.sample(delta)
		speed = chassis.traction(s_in, speed, throttle, delta)
	# esterço: menos ângulo em alta velocidade
	var steer_target := steer_in * lerpf(0.6, 0.18, clampf(absf(speed) / vmax, 0.0, 1.0))
	steer = move_toward(steer, steer_target, delta * 2.5)
	var yaw_kin := speed * tan(steer) / maxf(length * 0.62, 0.5) * (turn_rate / 2.2)
	if handbrake and absf(speed) > 4.0:
		yaw_kin *= 1.6
	var lat0 := global_transform.basis.x
	var grip := 0.25 if handbrake else 0.06
	# devagar: geometria pura (manobra, ré). Rápido: pneus de verdade, que saturam e derrapam
	var k_dyn := 0.0 if is_boat() or speed < 0.0 else smoothstep(4.0, 8.0, speed)
	var yaw_rate := yaw_kin
	var dyn: Array = []
	if k_dyn > 0.0:
		var acc := (speed - s_in) / maxf(delta, 0.0001)
		dyn = chassis.lateral(speed, steer * (turn_rate / 2.2), acc, handbrake, delta)
		yaw_rate = lerpf(yaw_kin, float(dyn[1]), k_dyn)
	# arcade: a velocidade lateral vem do giro da carroceria e morre pela aderência
	var v_lat := velocity.dot(lat0.rotated(Vector3.UP, yaw_rate * delta)) * pow(grip, delta * 6.0)
	if k_dyn > 0.0:
		v_lat = lerpf(v_lat, float(dyn[0]), k_dyn)
	chassis.v_lat = v_lat
	chassis.yaw_rate = yaw_rate
	rotate_y(yaw_rate * delta)
	var fwd := global_transform.basis.z
	var lateral := global_transform.basis.x
	velocity = fwd * speed + lateral * v_lat
	velocity.y = 0.0
	var before := global_position
	if is_boat():
		_boat_move(delta)
	else:
		move_and_slide()
		_settle_height(delta)
		if Ocean.current:
			# água: freia pela profundidade, afoga o motor no fundo (cap. 12.5)
			speed *= Ocean.current.car_step(self, delta)
	# batidas: o dano vem da energia do impacto (½·m·v², só a parte contra a superfície);
	# bater de frente para quase tudo, raspar de lado perde pouco
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		var head_on := maxf(-fwd.dot(n), 0.0)
		var impact := absf(speed) * head_on + absf(velocity.dot(n)) * (1.0 - head_on)
		if col.get_collider() is Breakable and impact > 1.0:
			# vidro, cerca, hidrante: se a batida vence a resistência, quebra e o carro passa
			var bk := col.get_collider() as Breakable
			if bk.hit_by_vehicle(mass, impact, velocity, driver_id == -2):
				speed *= clampf(1.0 - bk.mass / (bk.mass + mass) * 2.0, 0.6, 1.0)
				health -= clampf(bk.mass * impact * 0.004 * fragility(), 0.0, 20.0)
				damage_at(col.get_position(), n, impact * 0.5)
				crashed.emit(impact * 0.4, bk)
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
			# a lataria amassa onde bateu; o outro carro também
			damage_at(col.get_position(), n, impact)
			if other is Vehicle:
				(other as Vehicle).damage_at(col.get_position(), -n, impact * keep)
			# dano cresce com o quadrado da velocidade (energia por kg); moto e bicicleta
			# são mais frágeis que carro, ônibus é mais robusto
			health -= clampf(impact * impact * 0.06 * fragility(), 0.0, 100.0)
			crashed.emit(impact, other)
		elif col.get_collider() is NpcBody and absf(speed) > 0.25:
			# devagar contra uma pessoa: o carro empurra, ela cambaleia e reclama (ou cai)
			(col.get_collider() as NpcBody).pushed_by_vehicle(self, -n, absf(speed))
	_push_loose_props(delta, fwd)
	if get_slide_collision_count() > 0:
		chassis.v_lat = velocity.dot(lateral)
	var moved := (global_position - before).dot(fwd)
	spin_wheels(moved + signf(speed + 0.01) * chassis.wheelspin * 0.5)
	if not is_boat():
		_body_motion(delta)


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


## Pancada na lataria (batida, tiro, objeto): amassa ali e pode soltar peças da região.
func damage_at(at: Vector3, normal: Vector3, impact: float) -> void:
	if damage and not is_boat():
		damage.hit(at, normal, impact)


## Balanço da carroceria: mola simples entre a aceleração e a inclinação visual.
func _body_motion(delta: float) -> void:
	var acc := (speed - _last_speed) / maxf(delta, 0.0001)
	_last_speed = speed
	var lat := speed * absf(speed) * tan(steer) / maxf(length * 0.62, 0.5) * 0.1
	if two_wheels():
		chassis.spring(delta)
		parts.root.position.y = chassis.heave
		_pitch = lerpf(_pitch, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		parts.root.rotation.z = lerpf(parts.root.rotation.z, -steer * clampf(speed / 10.0, 0.0, 1.0) * 0.6, delta * 6.0)
		parts.root.rotation.x = 0.0
		return
	var soft := 1.0 if kind != "onibus" else 0.6
	_pitch = lerpf(_pitch, clampf(acc * 0.006, -0.06, 0.045) * soft, clampf(delta * 6.0, 0.0, 1.0))
	_roll = lerpf(_roll, clampf(lat * 0.01, -0.07, 0.07) * soft, clampf(delta * 5.0, 0.0, 1.0))
	# suspensão: cada roda no seu chão, carroceria na mola (meio-fio, lombada, rampa)
	chassis.spring(delta)
	parts.root.position.y = chassis.heave
	parts.root.rotation.x = -_pitch - chassis.pitch
	parts.root.rotation.z = _roll + chassis.roll


func _settle_height(delta: float) -> void:
	# acompanha o chão (rua, calçada, rampa) com um raio para baixo
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -4.0, 0), 1)
	var hit := space.intersect_ray(q)
	if hit:
		global_position.y = lerpf(global_position.y, (hit["position"] as Vector3).y, clampf(delta * 12.0, 0.0, 1.0))


func _boat_move(delta: float) -> void:
	if Ocean.current:
		# casco segue a onda, corrente leva, encalha no raso, rastro de espuma
		var r := Ocean.current.boat_step(self, velocity, delta)
		if r["stop"]:
			speed = 0.0
			velocity = Vector3.ZERO
			return
		parts.root.rotation.x = float(r["pitch"]) * -1.0 - clampf(speed / max_speed(), 0.0, 1.0) * 0.12
		parts.root.rotation.z = float(r["roll"])
		return
	var nxt := global_position + velocity * delta
	if terrain and terrain.height(nxt.x, nxt.z) > terrain.sea_level - 0.35:
		speed = 0.0
		velocity = Vector3.ZERO
		return
	global_position = nxt
	global_position.y = (terrain.sea_level if terrain else -0.6) - 0.35 + sin(Time.get_ticks_msec() * 0.002) * 0.05
	parts.root.rotation.x = -clampf(speed / max_speed(), 0.0, 1.0) * 0.12
