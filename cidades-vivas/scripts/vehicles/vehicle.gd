class_name Vehicle
extends CharacterBody3D
## Um veículo do mundo. Três jeitos de existir:
##   PARKED — parado na vaga (dá para arrombar e levar);
##   AI     — no trânsito, posicionado pelo Traffic ao longo das faixas;
##   PLAYER — dirigido pelo jogador (física de arcade: aceleração, freio, esterço pela velocidade,
##            derrapagem lateral, batidas que tiram velocidade e lataria).
## Frente = +Z. Lanchas só andam onde é água.

enum { PARKED, AI, PLAYER, RACE }     ## RACE: adversário de corrida, dirigido com a física completa

const LAYER_VEHICLE := 4
const LAYER_TRAFFIC := 32
const G := 9.8
## Contato com normal mais em pé que isto é chão (rampa, lombada, beirada que a roda sobe):
## o carro passa por cima, não conta como batida.
const GROUND_NORMAL_Y := 0.6
const BOUNCE_WALL := 0.12        ## quanto volta batendo em muro, poste, prédio
const BOUNCE_CAR := 0.25         ## quanto volta batendo em outro veículo
const HIT_MIN_DV := 1.5          ## variação de velocidade (m/s) abaixo da qual é só encostar
const DAMAGE_K := 0.24           ## lataria perdida por (m/s)² de variação de velocidade
const COAST_FRICTION := 6.5      ## m/s² que um carro empurrado sem motorista perde (pneu de lado)

const BLINK_HZ := 1.45           ## igual ao do vehicle.gdshaderinc
const HAZARD := 2                ## pisca-alerta em set_signal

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
var _squeal := 0.0             # segundos até a próxima freada cantar o pneu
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
var signal_side := 0           # seta: 1 esquerda, -1 direita, HAZARD os dois lados, 0 desligada
var reversing := false
var _turned := 0.0             # quanto já virou para o lado da seta (rad)
var _wheel_angle := 0.0
var _siren_t := 0.0
var _water_check := 0.0
var terrain: Terrain           # para lancha
var mass := 1300.0             # kg (data/vehicles.json, "massa")
var _pitch := 0.0              # balanço da carroceria (frente baixa ao frear, traseira ao acelerar)
var _roll := 0.0               # inclinação para fora da curva
var _pitch_v := 0.0
var _roll_v := 0.0
var _last_speed := 0.0
var power: Powertrain          # motor, câmbio e tração (data/mecanica.json)
var skid: SkidMarks.Trail      # marcas de pneu que este veículo está deixando
var chassis: Chassis           # suspensão, pneus e chão (só quando alguém dirige)
var damage: BodyDamage         # lataria amassando por região e peças que soltam
var clearance := 0.26          # vão livre: o que for mais baixo que isso a roda sobe (meio-fio)
var wrecked := false           # tirado do trânsito por uma batida
var _shape: CollisionShape3D
var _shape_center := Vector3.ZERO
var _tilt := Vector2.ZERO      # inclinação do chão sob as rodas (x = frente, y = lado)
var _vy := 0.0                 # velocidade de queda (saiu de uma beirada)
var _engine_load := 0.0        # resposta do motor ao pressionar o pedal
var _reverse_delay := 0.0      # parada curta entre freada e ré com o mesmo gatilho
var _sample_on_entry := true
var _spin := 0.0               # giro extra de uma batida fora do centro (rad/s)
var _coast := Vector3.ZERO     # sem motorista e empurrado: desliza até parar
var _smoke: GPUParticles3D     # fumaça do motor quando a lataria está ruim
var _smoke_h := 100.0
var _alarm_t := 0.0
var _alarm_beep := 0.0
## Bicicleta e skate andam pela perna (BikeRide/SkateRide); prancha é carregada e vai para a
## água com o jogador (SurfRide). O jogador preenche ride_jump/ride_sprint antes de drive().
var ride: RefCounted
var ride_jump := false
var ride_sprint := false


const FrontDoors := preload("res://scripts/vehicles/front_doors.gd")
var _doors: FrontDoors


## +X é o motorista. Abertura de 0 a 1, já temporizada pela animação de embarque.
func set_front_door(side: float, amount: float) -> void:
	if not parts or def.get("classe") != "carro" or is_zero_approx(side):
		return
	if not _doors:
		if amount <= 0.0:
			return
		_doors = FrontDoors.new()
	if _doors.move(parts, signf(side), clampf(amount, 0.0, 1.0)):
		_doors = null


## Estoura o vidro da porta da frente (1 esquerda, -1 direita). Falso se ela não tem vidro.
func break_window(side: float) -> bool:
	if not parts or def.get("classe") != "carro" or is_zero_approx(side):
		return false
	var shut := _doors == null
	if shut:
		_doors = FrontDoors.new()
	var pane := _doors.break_glass(parts, signf(side))
	if not pane.is_empty() and is_inside_tree():
		var body := parts.body.global_transform
		var at := body * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), pane["at"])
		GlassBurst.burst(get_parent(), at, pane["size"], 0.7, global_position.y + 0.01, (body * Vector3(0, parts.front_door_sill, 0)).y)
		CarSounds.play(self, "vidro", 2.0)
		Bus.noise.emit(global_position, 16.0, "vidro", self)
	if shut and _doors.move(parts, signf(side), 0.0):
		_doors = null
	return not pane.is_empty()


## Alarme de fábrica: buzina em pulsos e pisca-alerta por `seconds`.
func start_alarm(seconds := 14.0) -> void:
	if _alarm_t <= 0.0:
		set_signal(HAZARD)
		_alarm_beep = 0.0
	_alarm_t = maxf(_alarm_t, seconds)


func stop_alarm() -> void:
	if _alarm_t > 0.0:
		_alarm_t = 0.0
		set_signal(0)


func alarm_on() -> bool:
	return _alarm_t > 0.0


## Malha inteira da lataria, com as portas fechadas (é a que amassa e a que a oficina troca).
func shell_mesh() -> ArrayMesh:
	return _doors.closed if _doors else parts.body.mesh as ArrayMesh


func set_shell_mesh(mesh: ArrayMesh) -> void:
	if _doors:
		_doors.replace_body(parts, mesh)
	else:
		parts.body.mesh = mesh


static var _serial := 0
var plate := ""


static var _dirt_n := 0


## Quanto pó e barro este veículo carrega: a maioria limpa ou com um pó leve, alguns bem sujos;
## caminhão e moto de trilha sempre um pouco, viatura e ambulância quase sempre limpas.
## Sequência fixa (razão áurea), sem mexer no gerador de sorteios do trânsito.
func _pick_dirt() -> float:
	var cls := String(def.get("classe", ""))
	if not cls in ["carro", "onibus", "caminhao", "moto"]:
		return 0.0
	_dirt_n += 1
	var r := fposmod(_dirt_n * 0.6180339 + 0.13, 1.0)
	var d := 0.0
	if r >= 0.85:
		d = lerpf(0.55, 0.9, (r - 0.85) / 0.15)
	elif r >= 0.4:
		d = lerpf(0.15, 0.45, (r - 0.4) / 0.45)
	if cls == "caminhao" or kind.contains("trail"):
		d = maxf(d, 0.3) + 0.15
	if is_police or service in ["ambulancia", "bombeiros"]:
		d *= 0.35
	return clampf(d, 0.0, 1.0)


## Permutação do espaço LLLNLNN. Não usa o gerador de sorteios do trânsito.
static func _next_plate() -> String:
	_serial += 1
	var number := (_serial * 7919537 + 32123456) % 456976000
	var code := ""
	for base: int in [10, 10, 26, 10, 26, 26, 26]:
		code = String.chr((65 if base == 26 else 48) + number % base) + code
		number = floori(float(number) / base)
	return code


func setup(vdef: Dictionary, col: Color, extra := {}) -> void:
	def = vdef
	kind = vdef.get("id", "sedan")
	color = col
	length = float(vdef.get("comp", 4.3))
	width = float(vdef.get("larg", 1.75))
	service = vdef.get("servico", "")
	is_bus = service == "onibus"
	is_taxi = kind == "taxi" or service == "taxi"
	is_police = kind == "viatura" or service == "policia"
	mass = float(vdef.get("massa", 1300.0))
	name = "%s_%d" % [kind, get_instance_id()]
	# A placa pertence ao carro. Não armazenar um molde visual por registro.
	var registration := String(extra.get("placa", ""))
	if extra.has("placa"):
		extra = extra.duplicate()
		extra.erase("placa")
	parts = VehicleCache.build(vdef, col, extra)   # molde reaproveitado (ver vehicle_cache.gd)
	add_child(parts.root)
	var dirt := _pick_dirt()
	if dirt > 0.0:
		parts.set_dirt(dirt)
	if def.get("classe") == "carro":
		plate = registration if not registration.is_empty() else _next_plate()
		for region in ["frente", "tras"]:
			for piece: Node3D in parts.loose.get(region, []):
				var label := piece.get_node_or_null("placa") as Label3D
				if label:
					label.text = plate
	# caixa de colisão da carroceria: começa no vão livre (meio-fio, lombada e rampa ficam com as
	# rodas, não com a lataria) e vai até perto do teto; inclina junto com o chão
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var h := float(vdef.get("alt", 1.45))
	var top := h * 0.8
	if is_boat():
		clearance = h * 0.1
	else:
		clearance = clampf(parts.wheel_r * 0.85, 0.05, 0.42) if parts.wheel_r > 0.0 else 0.2
		if def.get("classe", "") == "skate":
			clearance = 0.08    # rodinha + truck: emenda de calçada passa; meio-fio (15 cm) não
		top = maxf(h * 0.85, clearance + 0.7)
	bs.size = Vector3(width * 0.96, top - clearance, length * 0.97)
	cs.shape = bs
	_shape_center = Vector3(0, (top + clearance) * 0.5, 0)
	if def.get("classe") == "carro":
		cs.shape = VehicleBuilder.car_hull(def, Vector3(width, h, length), clearance)
		_shape_center = Vector3.ZERO
	cs.position = _shape_center
	add_child(cs)
	_shape = cs
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	power = Powertrain.new()
	power.setup(def, mass)
	chassis = Chassis.new()
	chassis.setup(self)
	damage = BodyDamage.new()
	damage.setup(self)
	match def.get("classe", ""):
		"bicicleta":
			ride = BikeRide.new()
			ride.setup(self)
		"skate":
			ride = SkateRide.new()
			ride.setup(self)
		"prancha":
			cs.disabled = true     # prancha é pega na mão, não é obstáculo
	set_mode(PARKED)
	set_physics_process(false)


func set_mode(m: int) -> void:
	if mode == PLAYER and m != PLAYER and chassis:
		chassis.stop_spray()
		if skid:
			skid.stop()
	if m == PLAYER and mode != PLAYER and chassis:
		_reverse_delay = 0.0
		_engine_load = 0.0
		_sample_on_entry = true
		chassis.yaw_rate = 0.0
		chassis.v_lat = 0.0
		chassis._sample_t = 0.0
	if m == PARKED and mode != PARKED:
		if signal_side != HAZARD:
			set_signal(0)
		set_reverse_light(false)
	mode = m
	if parts.stand:
		_kickstand(m == PARKED)
	if m == AI:
		collision_layer = LAYER_TRAFFIC
		collision_mask = 0
	else:
		collision_layer = LAYER_VEHICLE
		collision_mask = 1 | LAYER_VEHICLE | LAYER_TRAFFIC | 2 if m == PLAYER or m == RACE else 0


## Moto parada sem ninguém: descanso no chão, corpo deitado para a esquerda e guidão virado.
func _kickstand(down: bool) -> void:
	lean_on_stand(1.0 if down else 0.0)


## Entre em pé (0) e apoiada no descanso (1): quem monta endireita a moto antes de recolhê-lo.
func lean_on_stand(k: float) -> void:
	parts.stand.rotation = MotoBuilder.STAND_UP * (1.0 - smoothstep(0.0, 0.35, k))
	parts.root.rotation.z = MotoBuilder.PARK_LEAN * k
	steer = 0.75 * k
	_aim_front()


func is_board() -> bool:
	return def.get("classe", "") == "prancha"


## Sem motor: bicicleta, skate e prancha (não têm lataria nem fumaça; quem cai é quem vai em cima).
func is_light() -> bool:
	return def.get("classe", "") in ["bicicleta", "skate", "prancha"]


## Pulo (bunny hop, ollie): sai do chão com `vz` m/s para cima e cai pela gravidade.
func hop(vz: float) -> void:
	_vy = vz
	global_position.y += 0.02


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


func can_board() -> bool:
	return absf(speed) <= 1.5 and moving_velocity().length_squared() <= 2.25


func exit_point() -> Vector3:
	return global_transform * parts.exit_left


## Inclinação atual da caixa de colisão (segue o chão debaixo das rodas).
func tilt_basis() -> Basis:
	return Basis(Vector3.RIGHT, -_tilt.x) * Basis(Vector3.BACK, _tilt.y)


func set_brake(on: bool) -> void:
	if on == braking:
		return
	braking = on
	parts.set_lights(3.0 if lights_on else 0.0, 2.5 if on else (0.9 if lights_on else 0.3))


func set_lights(on: bool) -> void:
	lights_on = on
	parts.set_lights(3.0 if on else 0.0, 2.5 if braking else (0.9 if on else 0.3))


## Liga a seta (1 esquerda, -1 direita), o pisca-alerta (HAZARD) ou desliga (0).
func set_signal(side: int) -> void:
	if side == signal_side:
		return
	signal_side = side
	_send_signals()


func set_reverse_light(on: bool) -> void:
	if on == reversing:
		return
	reversing = on
	_send_signals()


## Quem dirige à mão liga a seta e ela desarma sozinha depois da curva, como no carro de verdade.
func _cancel_signal(yaw_step: float) -> void:
	if signal_side != 1 and signal_side != -1:
		_turned = 0.0
		return
	_turned += yaw_step * signal_side
	if _turned > 0.75 and absf(steer) < 0.06:
		_turned = 0.0
		set_signal(0)


func _send_signals() -> void:
	var left := 1.0 if signal_side == 1 or signal_side == HAZARD else 0.0
	var right := 1.0 if signal_side == -1 or signal_side == HAZARD else 0.0
	parts.set_signals(left, right, 1.0 if reversing else 0.0, float(get_instance_id() % 97) / 97.0)


func spin_wheels(dist: float) -> void:
	if parts.wheel_r <= 0.0:
		return
	_wheel_angle += dist / parts.wheel_r
	for w: Node3D in parts.wheels:
		w.rotation.x = _wheel_angle
	_aim_front()


## Vira as rodas da frente; na moto, também o garfo, em volta do eixo inclinado da direção.
func _aim_front() -> void:
	var turn := Basis(parts.steer_axis, front_angle())
	for fw: Node3D in parts.front_wheels:
		fw.basis = turn
	if parts.stand:
		parts.bars.basis = turn
	elif parts.steering:
		parts.steering.rotation.z = steering_angle()


## Quanto o volante está virado (rad, + = esquerda), pouco mais de uma volta de batente a batente.
func steering_angle() -> float:
	return clampf(steer * 5.5, -3.6, 3.6)


## Olhos de quem dirige, no espaço de `parts.root` (frente = +Z). É onde vai a câmera em
## primeira pessoa; na moto e na bicicleta acompanha a inclinação por estar no mesmo nó.
func driver_eye() -> Vector3:
	if parts.eye != Vector3.ZERO:
		return parts.eye
	var st: Dictionary = parts.seats[0] if not parts.seats.is_empty() else {"p": Vector3.ZERO, "h": 0.5}
	var at: Vector3 = st["p"]
	var h := float(st.get("h", 0.0))
	if st.has("moto"):
		return at + Vector3(0, h + 0.68, 0.16)
	return at + Vector3(0, h + (0.77 if h > 0.0 else 1.62), 0.06)


## Ângulo visível das rodas da frente (rad). A moto em velocidade vira inclinando, não no guidão.
func front_angle() -> float:
	var lock := 0.6
	if parts.stand:
		lock = lerpf(0.6, 0.16, clampf(absf(speed) / 14.0, 0.0, 1.0))
	return steer * lock


func _process(delta: float) -> void:
	if _alarm_t > 0.0:
		_alarm_t -= delta
		_alarm_beep -= delta
		if _alarm_beep <= 0.0:
			_alarm_beep = 1.0
			CarSounds.play(self, "alarme", -4.0, 0.92 + float(hash(kind) % 17) * 0.01)
			Bus.noise.emit(global_position, 26.0, "alarme", self)
		if _alarm_t <= 0.0:
			set_signal(0)
	if health != _smoke_h:
		_smoke_h = health
		_update_smoke()
	if siren_on and parts.siren.size() == 2:
		_siren_t += delta
		var on := int(_siren_t * 6.0) % 2 == 0
		(parts.siren[0].material_override as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.2
		(parts.siren[1].material_override as StandardMaterial3D).emission_energy_multiplier = 0.2 if on else 6.0


## Motor batido solta fumaça: cinza abaixo de 45% de lataria, preta abaixo de 20% (em zero o
## motor não liga mais).
func _update_smoke() -> void:
	if is_boat() or is_light():
		return
	var lvl := 0 if health > 45.0 else (1 if health > 20.0 else 2)
	if lvl == 0:
		if _smoke:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = GPUParticles3D.new()
		_smoke.name = "fumaca"
		_smoke.amount = 40
		_smoke.lifetime = 2.2
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, -0.2)
		pm.spread = 18.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 1.4
		pm.gravity = Vector3(0, 0.5, 0)
		pm.scale_min = 0.8
		pm.scale_max = 2.4
		pm.damping_min = 0.3
		pm.damping_max = 0.8
		_smoke.process_material = pm
		var qm := SphereMesh.new()
		qm.radius = 0.22
		qm.height = 0.44
		qm.radial_segments = 6
		qm.rings = 3
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.material = mat
		_smoke.draw_pass_1 = qm
		var h := float(def.get("alt", 1.45))
		_smoke.position = Vector3(0, h * 0.72, length * 0.32)
		parts.root.add_child(_smoke)
	_smoke.emitting = true
	_smoke.amount_ratio = 0.5 if lvl == 1 else 1.0
	var m := (_smoke.draw_pass_1 as SphereMesh).material as StandardMaterial3D
	m.albedo_color = Color(0.62, 0.62, 0.6, 0.28) if lvl == 1 else Color(0.08, 0.08, 0.08, 0.5)


# ------------------------------------------------------------------ direção do jogador

## Velocidade no sentido da marcha escolhida, antes do atrito e da gravidade.
## Só o motor respeita a máxima. Uma pancada ou descida ainda pode superá-la
## e nesse caso o carro perde o excesso aos poucos, sem saltar para o limite.
func _powered_speed(current: float, limit: float, force: float, pedal: float, delta: float) -> float:
	_engine_load = minf(pedal, _engine_load + delta * 6.0)
	var drag := 1.5 + absf(current) * 0.05
	if current >= limit:
		return move_toward(current, limit * _engine_load, drag * delta)
	var ratio := clampf(current / limit, 0.0, 1.0)
	var pull := force * _engine_load * (1.0 - 0.85 * ratio)
	# Um toque leve no gatilho não sustenta velocidade de rodovia.
	pull -= drag * (1.0 - _engine_load) * smoothstep(0.0, 2.0, current)
	return current + minf(pull, (limit - current) * 1.5) * delta


func drive(delta: float, throttle: float, brake: float, steer_in: float, handbrake: bool) -> void:
	## throttle/brake 0..1, steer_in -1..1 (positivo = esquerda).
	if ride:
		ride.drive(delta, throttle, brake, steer_in, ride_jump, ride_sprint)
		ride_jump = false
		return
	throttle = clampf(throttle, 0.0, 1.0)
	brake = clampf(brake, 0.0, 1.0)
	steer_in = clampf(steer_in, -1.0, 1.0)
	var vmax := maxf(0.1, max_speed())
	var accel := float(def.get("acel", 7.0))
	var brk := float(def.get("freio", 14.0))
	var turn_rate := float(def.get("giro", 2.2))
	var boat := is_boat()
	if _sample_on_entry and not boat:
		chassis.sample(0.0)
		_sample_on_entry = false
	var air := not boat and (_vy != 0.0 or not chassis.has_ground)
	if health <= 0.0:
		throttle = 0.0
	var s_in := speed
	var holding := false
	var driven := false          # o Powertrain já andou neste passo
	if brake <= 0.0 or throttle > 0.0:
		_reverse_delay = 0.0
	# Os dois pedais juntos acionam o freio, sem engatar a ré nem
	# disparar para frente. O freio de mão também corta a tração.
	if throttle > 0.0 and brake > 0.0:
		holding = true
		speed = move_toward(speed, 0.0, brk * brake * delta)
	elif throttle > 0.0 and not handbrake:
		if speed < -0.05:
			holding = true
			speed = move_toward(speed, 0.0, brk * throttle * delta)
		elif boat:
			speed = _powered_speed(speed, vmax, accel, throttle, delta)
		else:
			speed = power.push(speed, throttle, accel, delta)
			driven = true
	elif brake > 0.0:
		if speed > 0.05:
			_reverse_delay = 0.25
		elif not air:
			_reverse_delay = maxf(0.0, _reverse_delay - delta)
		if speed > 0.05 or _reverse_delay > 0.0 or health <= 0.0 or handbrake:
			holding = true
			speed = move_toward(speed, 0.0, brk * brake * delta)
		else:
			speed = -_powered_speed(-speed, vmax * 0.25, accel * 0.6, brake, delta)
	elif boat:
		speed = move_toward(speed, 0.0, (1.5 + absf(speed) * 0.05) * delta)
	elif not air:
		speed = power.coast(speed, delta)
		driven = true
	if not driven and not boat:
		power.follow(speed, throttle if air else (brake if speed < 0.0 else 0.0), delta)
	if handbrake:
		speed = move_toward(speed, 0.0, brk * 0.6 * delta)
	if holding or handbrake or air or (throttle <= 0.0 and brake <= 0.0):
		_engine_load = 0.0
	set_brake(holding or handbrake)
	set_reverse_light(speed < -0.1 or (_reverse_delay > 0.0 and brake > 0.0 and absf(speed) < 0.1 and throttle <= 0.0))
	_squeal = maxf(_squeal - delta, 0.0)
	if not air and not boat and _squeal <= 0.0 and absf(s_in) > 8.0 and (brake > 0.65 or handbrake):
		_squeal = 1.6
		Bus.noise.emit(global_position, 24.0, "freada", self)
	# o chão limita tração e freio (asfalto quase nada; areia e lama patinam e seguram)
	if air:
		speed = s_in
	elif not boat:
		speed = chassis.traction(s_in, speed, throttle, delta, holding or handbrake)
	if not boat:
		var hard := brake if holding and brake > 0.85 and not power.abs_brakes else 0.0
		chassis.locked = 0.0 if air else maxf(hard, 0.8 if handbrake else 0.0)
		# freada funda não trava com ABS, mas canta e marca de leve
		if holding and brake > 0.95 and power.abs_brakes and not air:
			chassis.locked = maxf(chassis.locked, 0.35)
	_turn_wheel(steer_in, turn_rate / 2.2, vmax, handbrake, boat, delta)
	var yaw_kin := speed * tan(steer) / maxf(length * 0.62, 0.5) * (turn_rate / 2.2)
	if handbrake and absf(speed) > 4.0:
		yaw_kin *= 1.6
	# devagar: geometria pura (manobra, ré). Rápido: pneus de verdade, que saturam e derrapam
	var k_dyn := 0.0 if boat or air else smoothstep(4.0, 8.0, speed)
	var yaw_rate := yaw_kin
	var v_lat := chassis.v_lat
	var budget := Vector2(speed, v_lat).length()
	var side_limit := (chassis.grip * power.tire * G if not boat else 5.0) * delta
	if handbrake:
		side_limit *= 0.55
	if air:
		yaw_rate = chassis.yaw_rate
	else:
		var side := v_lat * cos(yaw_kin * delta) - speed * sin(yaw_kin * delta)
		v_lat = move_toward(side, 0.0, side_limit)
	if k_dyn > 0.0:
		var acc := (speed - s_in) / maxf(delta, 0.0001)
		var pull := 1 if throttle > 0.0 and not holding else (-1 if holding else 0)
		var dyn := chassis.lateral(speed, steer * (turn_rate / 2.2), acc, handbrake, delta, pull)
		yaw_rate = lerpf(yaw_kin, float(dyn[1]), k_dyn)
		v_lat = lerpf(v_lat, float(dyn[0]), k_dyn)
		speed = lerpf(speed, float(dyn[2]), k_dyn)
	elif not air:
		chassis.sliding = clampf((absf(v_lat) - 1.0) / 5.0, 0.0, 1.0)
	# Virar o volante não acelera o carro. No ar conserva a trajetória
	# inercial. Na pancada a lataria gira sem levar o impulso inteiro junto.
	var local := Vector2(speed, v_lat).limit_length(budget)
	local = local.rotated(-(_spin + (yaw_rate if air else 0.0)) * delta)
	speed = local.x
	v_lat = local.y
	chassis.v_lat = v_lat
	chassis.yaw_rate = yaw_rate
	rotate_y((yaw_rate + _spin) * delta)
	_cancel_signal(yaw_rate * delta)
	_spin = move_toward(_spin, 0.0, (2.5 + absf(_spin) * 2.0) * delta)
	var fwd := global_transform.basis.z
	var lateral := global_transform.basis.x
	velocity = fwd * speed + lateral * v_lat
	velocity.y = 0.0
	var before := global_position
	if boat:
		_boat_move(delta)
	else:
		var pre := velocity
		move_and_slide()
		var v_new := _resolve_hits(pre)
		speed = v_new.dot(fwd)
		chassis.v_lat = v_new.dot(lateral)
		velocity = v_new
		chassis.sample(delta)
		_follow_ground(delta)
		if Ocean.current:
			# água: freia pela profundidade, afoga o motor no fundo (cap. 12.5)
			speed *= Ocean.current.car_step(self, delta)
	_push_loose_props(delta, fwd)
	if not boat:
		# Objetos soltos e água freiam o carro depois da resolução dos contatos.
		velocity = fwd * speed + lateral * chassis.v_lat
	var moved := (global_position - before).dot(fwd)
	spin_wheels(moved + signf(speed + 0.01) * chassis.wheelspin * 0.5)
	if not is_boat():
		_body_motion(delta)
		SkidMarks.track(self)


## Volante. O ângulo vai só até onde o pneu responde nesta velocidade (Chassis.steer_limit), gira
## mais devagar em veículo pesado e volta ao centro mais rápido do que vira. Quando a traseira
## escapa, a roda da frente acompanha o rumo do carro e o jogador ganha ângulo para corrigir.
func _turn_wheel(steer_in: float, lock: float, vmax: float, handbrake: bool, boat: bool, delta: float) -> void:
	if boat:
		var old := steer_in * lerpf(0.6, 0.18, clampf(absf(speed) / vmax, 0.0, 1.0))
		steer = move_toward(steer, old, delta * 2.5)
		return
	var cap := chassis.steer_limit(absf(speed)) / maxf(lock, 0.2)
	var drift := chassis.drift_angle(speed)
	var target := steer_in * cap
	# carro com asa anda normalmente com mais deriva; o adversário corrige sozinho o volante
	if mode != RACE and absf(drift) > 0.06 + 0.04 * power.downforce and not air_borne():
		if steer_in * drift > 0.0:
			target = steer_in * minf(cap + absf(drift), 0.7)
		target += drift * (0.3 if handbrake else 0.35 + 0.3 * power.stability)
	target = clampf(target, -0.7, 0.7)
	var heavy := pow(clampf(1300.0 / mass, 0.08, 1.4), 0.3)
	var rate := maxf(cap * 4.2, 0.7) * heavy
	if absf(target) < absf(steer) or target * steer < 0.0:
		rate *= 1.7
	steer = move_toward(steer, target, rate * delta)


func air_borne() -> bool:
	return _vy != 0.0 or not chassis.has_ground


# ------------------------------------------------------------------ batidas

## Resolve os contatos do último move_and_slide como batidas de verdade: só conta o que é parede
## (chão e rampa a roda sobe), cada coisa uma vez por quadro, e a velocidade muda pela troca de
## momento ao longo da normal (muro não se mexe; carro mais leve perde mais; pessoa quase nada).
## O dano vem da variação de velocidade, não da velocidade em si: raspar de lado tira pouco,
## bater de frente a 50 km/h tira metade da lataria. Devolve a velocidade depois das batidas.
func _resolve_hits(pre: Vector3) -> Vector3:
	var v := Vector3(pre.x, 0.0, pre.z)
	var seen := {}
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if n.y > GROUND_NORMAL_Y:
			continue
		var nh := Vector3(n.x, 0.0, n.z)
		if nh.length() < 0.05:
			continue
		nh = nh.normalized()
		var other: Object = col.get_collider()
		var oid := other.get_instance_id() if other else 0
		if seen.has(oid):
			continue
		seen[oid] = true
		var at := col.get_position()
		var u := -v.dot(nh)          # velocidade contra a superfície (m/s)
		if other is NpcBody:
			v = _hit_person(other as NpcBody, nh, u, v, at)
			continue
		if other is Breakable and u > 1.0:
			# vidro, cerca, hidrante: se a batida vence a resistência, quebra e o carro passa
			var bk := other as Breakable
			if bk.hit_by_vehicle(mass, u, pre, driver_id == -2):
				v *= clampf(1.0 - bk.mass / (bk.mass + mass) * 2.0, 0.6, 1.0)
				health -= clampf(bk.mass * u * 0.004 * fragility(), 0.0, 20.0)
				damage_at(at, nh, u * 0.5)
				crashed.emit(u * 0.4, bk)
				continue
		var ov := other as Vehicle
		var m2 := INF
		var u2 := 0.0
		var e := BOUNCE_WALL
		if ov:
			m2 = ov.mass
			u2 = -ov.moving_velocity().dot(nh)
			e = BOUNCE_CAR
		elif other is CharacterBody3D:
			m2 = 80.0        # policial, jogador a pé
			e = 0.0
		if u - u2 <= 0.05:
			continue          # já está se afastando
		var u_new := -e * u if m2 == INF else (mass * u + m2 * u2 - m2 * e * (u - u2)) / (mass + m2)
		var dv := u - u_new
		v += nh * dv
		# atrito na raspada: parte do impulso freia ao longo da parede
		var vt := v - nh * v.dot(nh)
		if vt.length() > 0.01:
			v -= vt.normalized() * minf(dv * 0.3, vt.length())
		_spin_from(at, nh * dv)
		if ov:
			var u2_new := (mass * u + m2 * u2 + mass * e * (u - u2)) / (mass + m2)
			ov.knock(-nh * (u2_new - u2), at, self)
		_take_hit(dv, at, nh, other)
	return v


## Pancada que muda a velocidade em `dv` m/s: amassa, tira lataria e avisa (câmera, polícia).
func _take_hit(dv: float, at: Vector3, normal: Vector3, other: Object) -> void:
	if dv < HIT_MIN_DV:
		return
	damage_at(at, normal, dv)
	health -= DAMAGE_K * pow(dv - HIT_MIN_DV, 2.0) * fragility()
	if dv > 3.0:
		crashed.emit(dv, other)


## Impulso fora do centro faz o carro girar (bater na quina traseira roda o carro).
func _spin_from(at: Vector3, dv: Vector3) -> void:
	var r := at - global_position
	r.y = 0.0
	var inertia := (length * length + width * width) / 12.0
	_spin = clampf(_spin + r.cross(dv).y / inertia * 0.5, -2.5, 2.5)


## Bateu numa pessoa. Rápido: atropela (o motorista decide o que acontece com ela; o carro mal
## sente 70 kg). Devagar: empurra, ela cambaleia ou cai. Criança e adolescente pulam de lado.
func _hit_person(nb: NpcBody, nh: Vector3, u: float, v: Vector3, at: Vector3) -> Vector3:
	if u <= 3.0:
		if absf(speed) > 0.25:
			nb.pushed_by_vehicle(self, -nh, absf(speed))
		return v
	var driver: Variant = {"age": 30, "player": driver_id == -2}
	if not ActionGate.allows("atropelamento", driver, nb.person):
		nb.pushed_by_vehicle(self, -nh, u)
		return v
	var dv := u * 75.0 / (75.0 + mass)
	if u > 7.0:
		damage_at(at, nh, u * 0.35)
	crashed.emit(u, nb)
	return v + nh * dv


## Velocidade atual, seja quem for que move o veículo.
func moving_velocity() -> Vector3:
	if mode == PLAYER or mode == RACE:
		return velocity
	if mode == AI:
		return global_transform.basis.z * speed
	return _coast


## Levou uma pancada de outro veículo (`dv` = mudança de velocidade). Dirigido: entra na
## velocidade. Estacionado: sai deslizando. No trânsito: sai do trânsito (o motorista para).
func knock(dv: Vector3, at: Vector3, by: Object) -> void:
	if is_boat():
		return
	dv.y = 0.0
	var amount := dv.length()
	if mode == PLAYER or mode == RACE:
		var fwd := global_transform.basis.z
		velocity += dv
		speed += dv.dot(fwd)
		chassis.v_lat += dv.dot(global_transform.basis.x)
		_spin_from(at, dv)
		_take_hit(amount, at, dv.normalized() if amount > 0.01 else Vector3.UP, by)
		return
	if mode == AI:
		if amount < 0.6:
			return   # encostou de leve: o trânsito segue
		var tr := get_parent() as Traffic
		if tr:
			tr.wreck(self)
		else:
			set_mode(PARKED)
	_coast += dv
	_spin_from(at, dv)
	if amount >= HIT_MIN_DV:
		damage_at(at, dv.normalized(), amount)
		health -= DAMAGE_K * pow(amount - HIT_MIN_DV, 2.0) * fragility()
	set_physics_process(true)


## Sem motorista, depois de uma pancada: desliza com os pneus de lado até parar, batendo no
## que tiver no caminho (e empurrando o próximo carro).
func _physics_process(delta: float) -> void:
	if mode != PARKED or (_coast.length() < 0.05 and absf(_spin) < 0.05):
		_coast = Vector3.ZERO
		_spin = 0.0
		if mode == PARKED:
			collision_mask = 0
		set_physics_process(false)
		return
	collision_mask = 1 | LAYER_VEHICLE | LAYER_TRAFFIC
	speed = _coast.dot(global_transform.basis.z)
	velocity = _coast
	var pre := velocity
	move_and_slide()
	_coast = _resolve_hits(pre).move_toward(Vector3.ZERO, COAST_FRICTION * chassis.grip * delta)
	rotate_y(_spin * delta)
	_spin = move_toward(_spin, 0.0, (3.0 + absf(_spin) * 2.0) * delta)
	speed = 0.0
	chassis.sample(delta)
	_follow_ground(delta)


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
	var lat := speed * chassis.yaw_rate
	if two_wheels():
		chassis.spring(delta)
		parts.root.position.y = chassis.heave
		_pitch = lerpf(_pitch, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		parts.root.rotation.z = lerpf(parts.root.rotation.z, -steer * clampf(speed / 10.0, 0.0, 1.0) * 0.6, delta * 6.0)
		parts.root.rotation.x = -chassis.pitch
		return
	# mola de verdade: mergulha na freada, senta na arrancada, deita na curva e balança ao parar
	var firm := power.suspension
	var tall := clampf(float(def.get("alt", 1.45)) / 1.5, 0.85, 1.6)
	var pitch_to := clampf(acc * 0.0055, -0.06, 0.045) * tall / firm
	var roll_to := clampf(lat * 0.0065, -0.075, 0.075) * tall / firm
	var h := delta / 3.0
	for k in 3:
		_pitch_v += (70.0 * firm * (pitch_to - _pitch) - 7.0 * sqrt(firm) * _pitch_v) * h
		_pitch += _pitch_v * h
		_roll_v += (60.0 * firm * (roll_to - _roll) - 7.0 * sqrt(firm) * _roll_v) * h
		_roll += _roll_v * h
	# suspensão: cada roda no seu chão, carroceria na mola (meio-fio, lombada, rampa)
	chassis.spring(delta)
	parts.root.position.y = chassis.heave
	parts.root.rotation.x = -_pitch - chassis.pitch
	parts.root.rotation.z = _roll + chassis.roll


## Acompanha o chão pelas rodas (raio em cada uma, ver Chassis.sample): a altura é a média do
## chão debaixo delas e a caixa de colisão inclina com ele (rampa, morro, ponte, meio-fio). Se o
## chão some (beirada, fim da ponte), o carro cai com gravidade e sente a aterrissagem.
func _follow_ground(delta: float) -> void:
	var gy: float = chassis.ground_y
	var falling := not chassis.has_ground
	if falling or (gy < global_position.y - 0.065 and not is_light()):
		# Um pneu pode afundar na vala de uma cabeceira, mas a carroceria
		# continua apoiada no tabuleiro. Sem apoio, o raio longo mede a queda.
		var space := get_world_3d().direct_space_state
		var from := global_position + Vector3(0, clearance, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -60.0 if falling else -1.0, 0), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() and falling:
			_vy = 0.0
			return    # nada embaixo (célula ainda carregando): fica onde está
		if not hit.is_empty():
			var center := (hit["position"] as Vector3).y
			gy = center if falling else maxf(gy, center - 0.035)
	var y := global_position.y
	var hs := Vector2(velocity.x, velocity.z).length()
	if gy < y - (0.06 + hs * delta * 0.4) or _vy < -0.5 or _vy > 0.0:
		# no ar
		_vy -= G * delta
		y += _vy * delta
		if y <= gy:
			y = gy
			var land := -_vy
			_vy = 0.0
			chassis.bump(-land * 0.04)
			if land > 5.0:
				health -= DAMAGE_K * pow(land - 5.0, 2.0) * fragility() * 0.6
				crashed.emit(land * 0.6, null)
	else:
		_vy = 0.0
		y = lerpf(y, gy, clampf(delta * 18.0, 0.0, 1.0)) if gy > y else gy
	global_position.y = y
	# a lataria (colisão) deita com o chão
	_tilt = _tilt.lerp(Vector2(chassis.ground_pitch, chassis.ground_roll), clampf(delta * 14.0, 0.0, 1.0))
	if _shape:
		var b := tilt_basis()
		_shape.transform = Transform3D(b, b * _shape_center)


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
