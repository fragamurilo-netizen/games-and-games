class_name Animal
extends StaticBody3D
## Um bicho do mapa (Wildlife). Anda, pasta, cheira o chão, deita, foge de quem chega perto,
## de tiro e de carro; o predador caça outros bichos (persegue, derruba e fica comendo) e ataca
## gente quando provocado ou de perto à noite; o bravo (javali, jacaré) avança quando ferido ou
## encurralado; o cachorro late para estranhos; ave de chão sai voando no susto e ave de céu
## plana em círculos. Toma tiro e golpe (`hit`), morre e pode ser carneado pelo jogador.
##
## Corpo cinemático (camada de ator, para a bala achar), movido à mão pelo chão do mapa: sem
## física por bicho, para caberem dezenas na tela.

enum { IDLE, GRAZE, WALK, FLEE, CHASE, ATTACK, EAT, REST, FLY, SOAR, DEAD }

const LAYER_ACTOR := 2

var sp_id := ""
var def: Dictionary = {}
var display_name := ""
var wild: Wildlife
var body: Node3D
var state := IDLE
var health := 30.0
var home := Vector3.ZERO
var home_r := 40.0
var speed := 0.0
var heading := 0.0
var carved := false                 # já foi carneado
var provoked := 0.0                 # segundos de raiva (ferido ou encurralado)
var killed_by_player := false
var group_id := 0
var _goal := Vector3.ZERO
var _think := 0.0
var _threat := Vector3.INF
var _flee_t := 0.0
var _target: Node3D                 # presa ou pessoa sendo caçada
var _bite_cool := 0.0
var _phase := 0.0
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _legs: Array = []
var _limbs: Array[MeshInstance3D] = []
var _near_pose := true
var _was_bending := false
var _head: Node3D
var _tail: Node3D
var _wings: Array = []
var _alt := 0.5
var _air := 0.0                     # altura do voo acima do chão
var _bark_t := 0.0
var _soar_c := Vector3.ZERO
var _soar_a := 0.0


func setup(w: Wildlife, id: String, variant: int, at: Vector3, seed_v: int) -> void:
	wild = w
	sp_id = id
	def = (DB.animals.get("especies", {}) as Dictionary).get(id, {})
	var vars: Array = def.get("variantes", [])
	display_name = String(def.get("nome", id))
	if not vars.is_empty() and (vars[variant % vars.size()] as Dictionary).has("nome"):
		display_name = String((vars[variant % vars.size()] as Dictionary)["nome"])
	name = "Bicho_" + id
	_rng.seed = seed_v
	collision_layer = LAYER_ACTOR
	collision_mask = 0
	set_meta("material", "carne")
	body = AnimalBuilder.instantiate(id, variant)
	var sc := _rng.randf_range(0.88, 1.12)
	body.scale = Vector3.ONE * sc
	add_child(body)
	_alt = float(body.get_meta("altura", 0.5)) * sc
	_legs = body.get_meta("pernas", [])
	for leg: Node3D in _legs:
		var limb := leg.get_child(0) as MeshInstance3D
		limb.extra_cull_margin = leg.position.y * 0.16
		_limbs.append(limb)
	_head = body.get_meta("cabeca") if body.has_meta("cabeca") else null
	_tail = body.get_meta("rabo") if body.has_meta("rabo") else null
	for nm in ["asa_e", "asa_d"]:
		if body.has_meta(nm):
			_wings.append(body.get_meta(nm))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var rr := float(body.get_meta("raio", 0.5)) * sc
	bs.size = Vector3(maxf(rr * 0.8, 0.25), maxf(_alt, 0.25), maxf(rr * 2.0, 0.3))
	cs.shape = bs
	cs.position = Vector3(0, bs.size.y * 0.5, 0)
	add_child(cs)
	health = float(def.get("vida", 30))
	home = at
	position = at
	heading = _rng.randf() * TAU
	rotation.y = heading
	_think = _rng.randf_range(0.5, 5.0)
	_phase = _rng.randf() * TAU
	if String(def.get("jeito", "")) == "ave_ceu":
		_soar_c = at
		_soar_a = _rng.randf() * TAU
		_air = _rng.randf_range(35.0, 70.0) if not def.get("voo_baixo", false) else _rng.randf_range(14.0, 26.0)
		state = SOAR
	else:
		state = GRAZE if _rng.randf() < 0.5 else IDLE
		if not _wings.is_empty():
			_animate(0.1)


func is_dead() -> bool:
	return state == DEAD


func jeito() -> String:
	return String(def.get("jeito", "presa"))


# ------------------------------------------------------------------ quadro a quadro

func tick(delta: float, player_pos: Vector3, player_fast: bool) -> void:
	if state == DEAD:
		return
	# Fora da vizinhança do jogador, reduz o ritmo de pensamento e de pose
	# sem perder o tempo acumulado. Fuga e ataque têm resposta imediata.
	var distance_sq := position.distance_squared_to(player_pos)
	_near_pose = distance_sq < 2025.0
	if state not in [FLEE, FLY, CHASE] and distance_sq > 10000.0:
		_elapsed += delta
		if _elapsed < 0.111:
			return
		delta = _elapsed
		_elapsed = 0.0
	else:
		delta += _elapsed
		_elapsed = 0.0
	_bite_cool = maxf(_bite_cool - delta, 0.0)
	provoked = maxf(provoked - delta, 0.0)
	if state == SOAR:
		_soar(delta)
		_animate(delta)
		return
	if state == FLY:
		_fly(delta)
		_animate(delta)
		return
	_sense(player_pos, player_fast)
	match state:
		IDLE, GRAZE, REST:
			_idle(delta)
		WALK:
			_walk_to(_goal, float(def.get("andar", 1.0)), delta)
			if _flat(_goal - position).length() < 1.0:
				state = IDLE
				_think = _rng.randf_range(2.0, 8.0)
		FLEE:
			_flee_t -= delta
			var away := _flat(position - _threat)
			if away.length() < 0.1:
				away = Vector3(sin(heading), 0, cos(heading))
			_walk_to(position + away.normalized() * 8.0, float(def.get("correr", 6.0)), delta)
			if _flee_t <= 0.0:
				state = IDLE
				_think = _rng.randf_range(1.0, 3.0)
		CHASE:
			_chase(delta)
		EAT:
			_think -= delta
			if _think <= 0.0:
				state = IDLE
	_animate(delta)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _sense(pp: Vector3, fast: bool) -> void:
	if state in [FLEE, CHASE, EAT]:
		return
	var d := _flat(pp - position).length()
	var j := jeito()
	match j:
		"presa", "pastador", "ave_chao":
			var fd := float(def.get("fuga", 15.0)) * (1.6 if fast else 1.0)
			if d < fd:
				if j == "ave_chao" and def.get("voa", false):
					_take_off(pp)
				else:
					scare(pp, 1.0)
		"bravo":
			if d < float(def.get("ataque_dist", 4.0)) or (provoked > 0.0 and d < 30.0):
				_hunt(wild.player_node())
			elif d < float(def.get("fuga", 10.0)) * 0.6:
				scare(pp, 0.6)
		"predador":
			var hf := Clock.hour_f()
			var night := hf >= 19.0 or hf < 5.5
			if d < float(def.get("ataque_dist", 6.0)) and (provoked > 0.0 or night or d < 3.5):
				_hunt(wild.player_node())
			elif provoked > 0.0 and d < 40.0:
				_hunt(wild.player_node())
			elif d < 25.0 and provoked <= 0.0:
				scare(pp, 0.7)       # onça evita gente
		"domestico":
			if def.get("late", false) and d < 14.0:
				_bark_t -= get_process_delta_time()
				if _bark_t <= 0.0:
					_bark_t = _rng.randf_range(0.8, 2.0)
					var to := _flat(pp - position)
					heading = atan2(to.x, to.z)
					if _head:
						_head.rotation.x = -0.35
					Bus.noise.emit(position, 18.0, "latido", self)


func _idle(delta: float) -> void:
	_think -= delta
	speed = move_toward(speed, 0.0, delta * 4.0)
	if _think > 0.0:
		return
	# predador com fome procura presa perto
	if jeito() == "predador" and _rng.randf() < 0.35:
		var prey := wild.prey_near(self, 60.0)
		if prey:
			_hunt(prey)
			return
	var r := _rng.randf()
	if r < 0.4:
		state = GRAZE
		_think = _rng.randf_range(5.0, 18.0)
	elif r < 0.55:
		state = REST if jeito() != "ave_chao" else IDLE
		_think = _rng.randf_range(8.0, 30.0)
	else:
		state = WALK
		var a := _rng.randf() * TAU
		var rr := sqrt(_rng.randf()) * home_r
		_goal = home + Vector3(cos(a) * rr, 0, sin(a) * rr)
		if not wild.walkable(_goal, def.get("nada", false)):
			_goal = home
		_think = _rng.randf_range(4.0, 12.0)


func _walk_to(target: Vector3, v: float, delta: float) -> void:
	var to := _flat(target - position)
	if to.length() > 0.05:
		var want := atan2(to.x, to.z)
		heading = lerp_angle(heading, want, clampf(delta * 4.0, 0.0, 1.0))
	speed = move_toward(speed, v, delta * v * 2.5)
	var step := Vector3(sin(heading), 0, cos(heading)) * speed * delta
	var np := position + step
	if not wild.walkable(np, def.get("nada", false)) and state != CHASE:
		heading += PI * 0.5
		return
	np.y = wild.ground_y(np, def.get("nada", false))
	position = np
	rotation.y = heading


func scare(from: Vector3, strength := 1.0) -> void:
	if state == DEAD:
		return
	var j := jeito()
	if j == "domestico" or j == "ave_ceu":
		return
	if j == "ave_chao" and def.get("voa", false):
		_take_off(from)
		return
	if j == "predador" and provoked > 0.0:
		return
	_threat = from
	_flee_t = 5.0 + 5.0 * strength
	state = FLEE


func _hunt(t: Node3D) -> void:
	if t == null:
		return
	_target = t
	state = CHASE


func _chase(delta: float) -> void:
	if not is_instance_valid(_target):
		state = IDLE
		return
	if _target is Animal and (_target as Animal).is_dead():
		# fica comendo a presa
		state = EAT
		_think = _rng.randf_range(40.0, 90.0)
		return
	var tp := _target.global_position
	var d := _flat(tp - position).length()
	if d > 70.0:
		state = IDLE
		return
	if _target is Animal:
		(_target as Animal).scare(position, 1.4)
	if d > 1.4 + float(body.get_meta("raio", 0.5)):
		_walk_to(tp, float(def.get("correr", 8.0)), delta)
		return
	speed = 0.0
	if _bite_cool > 0.0:
		return
	_bite_cool = 1.2
	if _target is Animal:
		(_target as Animal).hit(float(def.get("dano", 20)) * 2.0, position, self)
	else:
		wild.bite_player(self, float(def.get("dano", 15)))
		if jeito() == "bravo" and provoked <= 0.0 and _rng.randf() < 0.4:
			scare(tp, 1.0)       # javali dá a investida e corre


func _take_off(from: Vector3) -> void:
	_threat = from
	state = FLY
	_flee_t = _rng.randf_range(4.0, 7.0)


func _fly(delta: float) -> void:
	_flee_t -= delta
	var away := _flat(position - _threat)
	if away.length() < 0.1:
		away = Vector3(1, 0, 0)
	heading = lerp_angle(heading, atan2(away.x, away.z), delta * 2.0)
	speed = move_toward(speed, float(def.get("correr", 6.0)) + 4.0, delta * 6.0)
	_air = minf(_air + delta * 3.0, 9.0) if _flee_t > 1.2 else maxf(_air - delta * 4.0, 0.0)
	var np := position + Vector3(sin(heading), 0, cos(heading)) * speed * delta
	np.y = wild.ground_y(np, true) + _air
	position = np
	rotation.y = heading
	if _flee_t <= 0.0 and _air <= 0.05:
		state = IDLE
		home = Vector3(position.x, 0, position.z)
		_think = _rng.randf_range(2.0, 6.0)


func _soar(delta: float) -> void:
	var r := 30.0 + float(group_id % 5) * 6.0
	_soar_a += delta * (float(def.get("correr", 9.0)) / r)
	var p := _soar_c + Vector3(cos(_soar_a), 0, sin(_soar_a)) * r
	var gy := wild.ground_y(p, true)
	p.y = gy + _air + sin(_soar_a * 0.7) * 2.0
	var to := p - position
	heading = atan2(to.x, to.z)
	position = p
	rotation.y = heading
	rotation.z = -0.25
	# o bando vai mudando de lugar devagar
	_soar_c += Vector3(cos(_soar_a * 0.05), 0, sin(_soar_a * 0.037)) * delta * 0.8


# ------------------------------------------------------------------ dano

## Tiro, golpe, mordida. `from` é de onde veio. Devolve true se matou.
func hit(dmg: float, from: Vector3, by: Node = null) -> bool:
	if state == DEAD:
		return false
	health -= dmg
	if GoreFx.current and dmg > 2.0:
		var dir := _flat(position - from).normalized()
		GoreFx.current.spray(position + Vector3(0, _alt * 0.6, 0), dir, dmg * 0.25, "perfuracao")
	var by_player := by == null or (by != null and by.is_in_group("jogador"))
	if health <= 0.0:
		die(by_player)
		return true
	provoked = 25.0
	match jeito():
		"bravo", "predador":
			if by_player:
				_hunt(wild.player_node())
			elif by is Node3D:
				_hunt(by as Node3D)
		_:
			scare(from, 1.5)
	return false


func die(by_player := true) -> void:
	state = DEAD
	speed = 0.0
	killed_by_player = by_player
	_air = 0.0
	position.y = wild.ground_y(position, false)
	rotation.z = 0.0
	var tw := create_tween()
	tw.tween_property(body, "rotation:z", deg_to_rad(86.0), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body, "position:y", -_alt * 0.18, 0.7)
	wild.on_death(self, by_player)


# ------------------------------------------------------------------ animação

func _animate(delta: float) -> void:
	var moving := speed > 0.15
	var flying := state == FLY or state == SOAR
	var hop: bool = moving and def.get("salta", false)
	var pace := clampf(speed / maxf(float(def.get("correr", 6.0)), 0.5), 0.0, 1.0)
	var amp := 0.306 + pace * 0.395 if moving else 0.0
	# A pata avança enquanto dobra. No apoio, volta ao chão e passa
	# para trás. Os pares diagonais se sincronizam quando começa o trote.
	var leg_length: float = _legs[0].position.y * body.scale.y
	var cadence := 2.0
	if moving:
		cadence = clampf(speed * PI / maxf(2.0 * leg_length * sin(amp), 0.034), 2.0, 29.0)
	_phase = fposmod(_phase + delta * cadence, TAU)
	var stride := amp * absf(sin(_phase))
	var bounce := stride * 0.054 * leg_length if moving and not flying else 0.0
	if hop:
		bounce += maxf(0.0, sin(_phase)) * 0.35 * _alt
	var rest := -_alt * 0.22 if state == REST else 0.0
	body.position.y = lerpf(body.position.y, bounce + rest, minf(delta * (17.0 if moving else 3.5), 1.0))
	var bending := _near_pose and moving and not flying
	var rear_phase := PI * lerpf(0.54, 1.0, smoothstep(0.15, 0.69, pace))
	var ease_leg := minf(delta * 24.0, 1.0)
	for i in _legs.size():
		var lg: Node3D = _legs[i]
		var ph := _phase + (PI if i % 2 == 1 else 0.0) + (rear_phase if i >= 2 else 0.0)
		if hop:
			ph = _phase + (PI if i >= 2 else 0.0)
		var angle := sin(ph) * amp
		lg.rotation.x = lerpf(lg.rotation.x, 1.33 if flying else angle, ease_leg)
		var length := 1.0
		if bending:
			var lift := maxf(0.0, -cos(ph)) * amp
			length = minf(1.19, (1.0 - 0.37 * lift) / cos(angle))
			var bend := lift * lg.position.y * (0.211 if i < 2 and _wings.is_empty() else -0.176)
			_limbs[i].set_instance_shader_parameter(&"limb", Vector2(1.0 / lg.position.y, bend))
		elif _was_bending:
			_limbs[i].set_instance_shader_parameter(&"limb", Vector2.ZERO)
		if state == REST:
			length = maxf(0.51, 1.0 + body.position.y / (lg.position.y * body.scale.y))
		lg.scale.y = lerpf(lg.scale.y, length, ease_leg)
	_was_bending = bending
	if _head:
		var want := 0.0
		if moving and not flying:
			want = sin(_phase * 2.0 - 0.54) * amp * (0.168 if not _wings.is_empty() else 0.073)
		match state:
			GRAZE, EAT:
				want = 0.75 + sin(Time.get_ticks_msec() * 0.003 + _phase) * 0.08
			REST:
				want = 0.35
			CHASE:
				want = 0.15
		_head.rotation.x = lerpf(_head.rotation.x, want, clampf(delta * 3.0, 0.0, 1.0))
		var look := sin(Time.get_ticks_msec() * 0.0007 + _phase) * 0.5 if state == IDLE else 0.0
		_head.rotation.y = lerp_angle(_head.rotation.y, look, minf(delta * 6.0, 1.0))
	if _tail:
		_tail.rotation.y = sin(Time.get_ticks_msec() * 0.004 + _phase) * (0.35 if not moving else 0.15)
	for i in _wings.size():
		var w: Node3D = _wings[i]
		var sgn := 1.0 if i == 0 else -1.0
		var flap := 0.0
		if state == FLY:
			var beat := clampf(24.0 / maxf(float(def.get("envergadura", 0.81)), 0.28), 12.0, 39.0)
			flap = sin(Time.get_ticks_msec() * 0.001 * beat) * 0.919
		elif state == SOAR:
			flap = 0.05 + sin(Time.get_ticks_msec() * 0.002 + _phase) * 0.08
		# Ao pousar, a ponta recolhe para trás, paralela ao dorso.
		var ease := minf(delta * 15.0, 1.0)
		var fold := 0.0 if flying else 1.0
		w.rotation.x = lerpf(w.rotation.x, fold * -1.193, ease)
		w.rotation.y = lerpf(w.rotation.y, fold * 1.384 * sgn, ease)
		w.rotation.z = lerpf(w.rotation.z, flap * sgn, ease)
		var length := float(def.comp)
		var span := float(def.get("envergadura", length * 1.6))
		w.scale.x = lerpf(w.scale.x, minf(1.0, length * 1.463 / span) if not flying else 1.0, ease)
		w.scale.z = lerpf(w.scale.z, 1.0 if flying else 0.762, ease)
