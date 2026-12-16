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
	# esterço: menos ângulo em alta velocidade
	var steer_target := steer_in * lerpf(0.6, 0.18, clampf(absf(speed) / vmax, 0.0, 1.0))
	steer = move_toward(steer, steer_target, delta * 2.5)
	var yaw_rate := speed * tan(steer) / maxf(length * 0.62, 0.5) * (turn_rate / 2.2)
	if handbrake and absf(speed) > 4.0:
		yaw_rate *= 1.6
	rotate_y(yaw_rate * delta)
	var fwd := global_transform.basis.z
	var lateral := global_transform.basis.x
	var v := velocity
	var v_lat := v.dot(lateral)
	var grip := 0.25 if handbrake else 0.06
	v_lat *= pow(grip, delta * 6.0)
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
	# batidas
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		var impact := absf(velocity.dot(n)) + absf(speed) * maxf(-fwd.dot(n), 0.0)
		if impact > 3.0:
			speed *= 0.4
			health -= impact * 1.2
			crashed.emit(impact, col.get_collider())
	var moved := (global_position - before).dot(fwd)
	spin_wheels(moved)
	if two_wheels():
		parts.root.rotation.z = lerpf(parts.root.rotation.z, -steer * clampf(speed / 10.0, 0.0, 1.0) * 0.6, delta * 6.0)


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
