class_name Player
extends CharacterBody3D
## O jogador. A pé: anda relativo à câmera (WASD), corre (Shift), anda agachado (C), sobe meio-fio
## e escada; pula, transpõe mureta e escala muro (Espaço, Traversal); interage (E) com portas, móveis, gavetas, balcões e pessoas; entra, rouba e dirige
## veículos (F); chama táxi (T); espia com binóculo (B); bate, atira, assalta (botões do mouse,
## 1-3 trocam a arma). Dirigindo: W/S acelera e freia/ré, A/D esterça, Espaço freio de mão,
## H buzina, G sirene (viatura). No táxi: escolhe o destino (1-9) e paga a corrida.
## Bicicleta e skate (F sobe): W pedala/rema, Shift em pé/forte, S freia, A/D curva, Espaço pula
## (bunny hop, ollie; no ar de novo = kickflip). Prancha (F pega e carrega): ao entrar no mar o
## jogador deita e rema (SurfRide); Espaço levanta na onda, C fura a onda ou agacha no tubo.
## Queda (bicicleta, skate): voa, rola no chão e levanta sozinho.
## A cavalo (F perto de um cavalo): WASD leva o cavalo para onde aponta, Shift sobe o andamento,
## C desce, Espaço salta, F desmonta; a pé, H assobia para o seu cavalo e E escova. Pescando (E na
## beira da água): clique arremessa, fisga e recolhe; 1-4 troca a isca; E para de pescar.

signal prompt_changed(text: String)
signal binoculars_changed(on: bool)
signal taxi_menu(open: bool, options: Array)

var _walk_shape: CapsuleShape3D

enum { FOOT, DRIVE, TAXI, USE, SLEEP, SURF, FALLEN, RIDE, FISH, BOARDING }

var _access: CarAccess

const WALK := 1.55
const RUN := 4.4
const SNEAK := 0.9
const GRAV := 19.6
const LAYER_ACTOR := 2

var game: Node                    # GameRoot
var mode := FOOT
var body: Node3D
var anim: HumanAnimator
var looks: Dictionary = {}
var vehicle: Vehicle
var health := 100.0
var fighter := preload("res://scripts/combat/fighter.gd").new()
var weapon := "punhos"            # id da arma na mão (DB.weapons) ou "punhos"
var weapons: Array = []           # ids na ordem dos atalhos (1 a 9, Tab passa para a próxima)
var arsenal: Dictionary = {}      # id -> Weapon (estado de cada arma: carregador, modo, desgaste)
var reserve: Dictionary = {}      # calibre (ou id do arremessável) -> quantidade na mochila
var ammo := 0                     # balas no carregador da arma atual (o HUD lê daqui)
var held: HeldWeapon
var _reload_w: Weapon
var _shot_rng := RandomNumberGenerator.new()
var binoculars := false
var aim := false
var aim_point := Vector3.ZERO
var _tab_ms := 0
var aim_lock := false             # ferramentas de foto e cenas: o cursor não mexe na mira
var free_aim := false             # 1ª e 3ª pessoa: aim_point é o ponto exato no centro da tela
var aim_body: NpcBody             # quem está no centro da tela (free_aim)
var aim_sky := false              # o centro da tela aponta para o céu (free_aim)
var prompt := ""
var _prompt_delay := 0.0
var _prompt_mode := -1
var _act: Callable
var _cool := 0.0
var _use_obj := -1
var _seat_exit: SeatExit      # levantando do assento
var _lift: PickUp             # abaixando para pegar um objeto
var _use_slot := -1
var _taxi: Vehicle
var _taxi_dest := Vector3.ZERO
var _arrival_fare := 0
var _taxi_start := Vector3.ZERO
var _taxi_options: Array = []
var _taxi_pick := 0               # destino marcado no controle (direcional ↑↓, ✕ confirma)
var _crash_ms := 0
var _crash_v := 0.0               # velocidade do veículo no quadro anterior (vibração de batida)
const BREAK_TIME := 1.4
var _break_t := 0.0
var _door_option: Door
var _held_door: Door
var _speed := 0.0
var _crouch := false
var traversal := Traversal.new()  # pular, transpor, escalar e o peso da queda
var run_toggle := false           # Opções: um toque liga e desliga a corrida e o agachar
var crouch_toggle := false
var _run_on := false
var _crouch_on := false
var _still_t := 0.0
var _want_act := 0.0              # apertou E um instante antes de chegar: vale quando chegar
var _choice := 0                  # qual das ações ao alcance a tecla E faz (Z troca)
var _choices := PackedStringArray()
var _footstep_noise := 0.0
var bag: Array = []               # itens de valor no bolso
var _hurt_t := 99.0
var age := 31                     # o protagonista é sempre adulto (ActionGate)
var swim := Swimmer.new()         # água: andar no raso, nadar, correnteza, afogar
var carrying: PhysProp            # objeto na mão (pegar com E, arremessar com o botão de ataque)
const CARRY_MAX_KG := 30.0
const THROW_SPEED := 13.0
var surf := SurfRide.new()        # prancha no mar
var board: Vehicle                # prancha carregada debaixo do braço (a pé)
var _fall_t := 0.0
var _fall_getup := false
var _getup_pos := Vector3.ZERO
var _jump_q := false              # apertou o pulo neste quadro (bicicleta, skate, prancha)
var contact := FootContact.new()  # empurrar de propósito, debruçar, encostar
var horse: Horse                  # montado neste cavalo (modo RIDE)
var fishing: Fishing              # vara, linha, boia e caixa de isopor (modo FISH)
var _thrown_t := 0.0                # caído no chão (derrubado do cavalo)
var _groom_t := 0.0


func is_player_actor() -> bool:
	return true


func setup(g: Node, lk: Dictionary) -> void:
	age = maxi(int(lk.get("idade", 31)), ActionGate.ADULT_MIN)
	game = g
	looks = lk.duplicate(true)
	name = "Jogador"
	add_to_group("jogador")
	collision_layer = LAYER_ACTOR
	collision_mask = 1 | 2 | 4 | 8 | 32 | PhysProp.LAYER_PROP   # não atravessa gente nem objeto solto
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	_walk_shape = cap
	cap.radius = 0.3
	cap.height = float(lk.get("altura", 1.75))
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	body = HumanBuilder.instantiate(lk)
	add_child(body)
	anim = HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 1)
	_init_arsenal()
	fishing = Fishing.new()
	g.world.add_child(fishing)


## O guarda-roupa e as mudanças graduais de físico usam a mesma ficha.
## Mantém pose, objeto na mão e a transformação do corpo, inclusive deitado.
func refresh_body() -> void:
	if not is_instance_valid(body):
		return
	var previous := body
	var updated := HumanBuilder.instantiate(looks)
	updated.transform = previous.transform
	updated.visible = previous.visible
	remove_child(previous)
	body = updated
	add_child(body)
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 1)
	anim.update(0.0)
	refresh_weapon()
	if game.get("camera") and game.camera.target == self:
		game.camera.refresh_silhouette()
	previous.queue_free()
	if "profile" in game:
		game.profile["aparencia"] = looks.duplicate(true)


## Opções que mudam o jeito de andar.
func apply_options(o: Dictionary) -> void:
	run_toggle = bool(o.get("correr_alterna", false))
	crouch_toggle = bool(o.get("agachar_alterna", false))
	_run_on = false
	_crouch_on = false


func _collide(on: bool) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


func has_key_for(building: Node, unit: String) -> bool:
	var b := building as Building
	if b == null:
		return false
	var home: Dictionary = game.sim.player_home
	if CivicService.has_key(b, unit):
		return true
	if game.get("consequences") and game.consequences.has_key(b, unit):
		return true
	return b.bid == int(home.get("bid", -2)) and (unit == home.get("unit", "") or unit == "" or unit == "comum")


# ------------------------------------------------------------------ quadro a quadro

func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_hurt_t += delta
	swim.dry(self, delta)
	if _hurt_t > 6.0 and health < 100.0:
		health = minf(health + delta * 4.0, 100.0)
	match mode:
		BOARDING:
			_access_tick(delta)
			anim.update(delta)
			return
		FOOT:
			_foot(delta)
			_weapon_tick(delta)
		DRIVE:
			_drive(delta)
		TAXI:
			global_position = _taxi.global_position
		SURF:
			_surf_tick(delta)
		FALLEN:
			_fallen_tick(delta)
		RIDE:
			_ride(delta)
		FISH:
			_fish(delta)
		USE, SLEEP:
			if _seat_exit:
				var out := _seat_exit.step(delta)
				global_position = _seat_exit.pos
				rotation.y = _seat_exit.yaw
				if out:
					_stop_use()
	_jump_q = false
	if mode != FOOT and binoculars:
		binoculars = false
		binoculars_changed.emit(false)
	_ride_body()
	# A dica é visual. O comando em si sempre consulta o alcance no instante do uso.
	_prompt_delay -= delta
	if mode != _prompt_mode or _prompt_delay <= 0.0:
		_prompt_delay = 0.10
		_prompt_mode = mode
		_update_prompt()
	if _want_act > 0.0:
		_want_act -= delta
		if mode == FOOT and _act.is_valid() and not has_hold_prompt() and not carrying:
			_want_act = 0.0
			_act.call()
	if _held_door != null or _break_t > 0.0:
		_hold_step(delta)
	_update_fight(delta)
	anim.update(delta)
	if mode == FOOT:
		body.position.y = traversal.step
		traversal.pose(anim)
	if fighter.move != "" and not fighter.finished:
		_strike()


func has_hold_prompt() -> bool:
	return is_instance_valid(_door_option)


func hold_progress() -> float:
	return clampf(_break_t / BREAK_TIME, 0.0, 1.0)


func _hold_step(delta: float) -> void:
	# Se o alvo mudar durante a espera, a outra porta exige uma nova pressão.
	if mode != FOOT or not is_instance_valid(_held_door) or _held_door != _door_option \
			or weapon != "pe_de_cabra" or not Input.is_action_pressed("interagir") \
			or global_position.distance_squared_to(_held_door.global_position) > 2.25:
		_held_door = null
		_break_t = 0.0
		return
	_break_t += delta
	if _break_t >= BREAK_TIME:
		_update_prompt()
		if _held_door == _door_option and _act.is_valid():
			_act.call()
			Pad.rumble(0.4, 0.7, 0.15)
			_prompt_delay = 0.0
		_held_door = null
		_break_t = 0.0


var _body_rest: Transform3D
var _riding := false


func _ride_body() -> void:
	## Dirigindo ou de táxi, o protagonista aparece no banco (vidro de verdade: dá para ver).
	if held and (mode in [DRIVE, TAXI] or _riding):
		held.visible = mode not in [DRIVE, TAXI]
	if mode == RIDE and is_instance_valid(horse):
		if not _riding:
			_riding = true
			_body_rest = body.transform
		body.visible = true
		body.global_transform = Horse.rider_xform(horse.seat(), body)
		anim.set_pose(horse.rider_pose(), 0.3)
		return
	var v: Vehicle = vehicle if mode == DRIVE else (_taxi if mode == TAXI else null)
	if v == null or not is_instance_valid(v) or v.parts == null or v.parts.seats.is_empty():
		if _riding:
			_riding = false
			body.transform = _body_rest
			RiderHelmet.take_off(body)
		return
	if not _riding:
		_riding = true
		_body_rest = body.transform
	var seats: Array = v.parts.seats
	var si := _passenger_seat(v) if mode == TAXI else 0
	var st: Dictionary = seats[si]
	body.visible = true
	body.global_transform = v.parts.root.global_transform * Transform3D(Basis(Vector3.UP, float(st.get("yaw", 0.0))), st["p"])
	if st.has("ceiling"):
		anim.wheel_turn = v.steering_angle() if v.parts.steering else 0.0
		if st.get("capacete", false):
			RiderHelmet.put_on(body, 0, false, "#e9eaea")
		anim.sit_in_car(st)
		return
	if st.has("moto"):
		if v.owner_id == -2:       # na moto que é dele; em moto levada na rua não há capacete
			RiderHelmet.put_on(body, 0, st["moto"]["estilo"] == "scooter")
		anim.ride_moto(st, v.speed, v.front_angle())
		return
	if float(st.get("h", 0.0)) > 0.0:
		anim.seat_h = float(st["h"])
	if mode == DRIVE and v.ride:
		anim.crank = float(v.ride.get("crank")) if v.ride is BikeRide else 0.0
		anim.ride_lean = rad_to_deg(float(v.ride.get("lean")))
		anim.push_phase = float(v.ride.get("push_phase")) if v.ride is SkateRide else 0.0
		anim.ride_crouch = 0.3 + 0.4 * clampf(absf(v.speed) / 8.0, 0.0, 1.0)
		anim.set_pose(v.ride.rider_pose(), 0.18)
		return
	anim.set_pose("dirigir" if mode == DRIVE else String(st.get("pose", "sentado")), 0.25)


func _foot(delta: float) -> void:
	if _thrown_t > 0.0:
		# derrubado: fica no chão um instante e levanta
		_thrown_t -= delta
		velocity = Vector3(0, -2.0, 0)
		move_and_slide()
		anim.set_pose("caido" if _thrown_t > 1.6 else "levantar_costas", 0.2)
		return
	_groom_t = maxf(_groom_t - delta, 0.0)
	if _groom_t > 0.0:
		anim.set_pose("escovar", 0.25)
		return
	if _lift:
		if _lift.step(delta):
			_lift = null
		_carry_tick()
		return
	var cam: CameraRig = game.camera
	var inp := Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras", Pad.DEAD)
	var wish := cam.right_flat() * inp.x - cam.forward_flat() * inp.y
	if traversal.busy():
		traversal.advance(self, delta)
		_speed = 0.0
		anim.set_pose("em_pe", 0.12)
		return
	_crouch = _crouch_held()
	_run_latch(wish, delta)
	var sprint := _run_held() and not _crouch and not (aim and _firearm())
	var spd := (SNEAK if _crouch else (RUN if sprint else WALK)) * _ground_walk(delta)
	if sprint and game.get("daily"):
		spd *= game.daily.run_factor()
	if fighter.move != "" or fighter.stagger > 0.0:
		spd = minf(spd, 0.47 if fighter.move != "" else 0.18)
	elif aim and weapon == "punhos":
		spd = minf(spd, 1.25)
	if binoculars:
		spd = 0.0
	var hv := wish * spd
	if board and _board_water_ok():
		_start_surf()
		return
	var water := swim.update(self, wish, _run_held(), delta)
	if water["swim"]:
		_swim_frame(wish, water, delta)
		return
	hv = hv * float(water["slow"]) + (water["push"] as Vector3)
	# Um único limite de aceleração, inclusive na diagonal. Correndo na lama
	# a passada cede mais e uma mudança brusca de direção leva mais tempo.
	# Parar é mais rápido do que arrancar; no ar quase não se muda de rumo.
	var grip := _foot_accel * (1.35 if wish.length() < 0.1 else 1.0)
	if traversal.state == Traversal.AIR:
		grip = 3.5
	var next := Vector2(velocity.x, velocity.z).move_toward(Vector2(hv.x, hv.z), delta * grip)
	var shove := fighter.take_step(delta) / maxf(0.001, delta)
	velocity.x = next.x + shove.x
	velocity.z = next.y + shove.z
	var grounded := is_on_floor()
	if grounded and traversal.state != Traversal.AIR:
		velocity.y = -0.5
	else:
		velocity.y -= GRAV * delta
	var vel_before := velocity
	var y_before := global_position.y
	move_and_slide()
	if shove != Vector3.ZERO:
		# O impulso já foi consumido neste quadro.
		velocity.x = next.x
		velocity.z = next.y
	_bump(vel_before)
	_carry_tick()
	_board_tick()
	# sobe meio-fio e degrau baixo
	if is_on_wall() and wish.length() > 0.1:
		var up := Vector3(0, 0.34, 0)
		if not test_move(global_transform, up):
			var t2 := global_transform.translated(up)
			var fwd := wish.normalized() * 0.18
			if not test_move(t2, fwd):
				global_position += up + fwd
	if grounded and is_on_floor() and absf(global_position.y - y_before) > 0.09:
		# o corpo e a câmera sobem ou descem o degrau aos poucos, sem tranco
		traversal.step = clampf(traversal.step + y_before - global_position.y, -0.4, 0.4)
	_landed(traversal.after_move(self, delta))
	_speed = Vector2(velocity.x, velocity.z).length()
	var face := Vector3.ZERO
	if aim or binoculars or _firearm() and Input.is_action_pressed("atacar"):
		face = aim_point - global_position
		if cam.is_perspective():
			face = cam.forward_flat()
	elif cam.is_perspective() and (Input.is_action_pressed("atacar") or fighter.move != ""):
		face = cam.forward_flat()
	elif wish.length() > 0.1:
		face = wish
	face.y = 0
	if face.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), clampf(delta * 12.0, 0.0, 1.0))
	if cam.is_first():
		# nos olhos do jogador o corpo acompanha o olhar na hora
		var ahead := cam.forward_flat()
		rotation.y = atan2(ahead.x, ahead.z)
	var pose := "em_pe"
	if binoculars:
		pose = "binoculo"
	elif _speed > 0.2:
		pose = "esgueirar" if _crouch else ("correr" if _speed > 2.6 else "andar")
	elif _crouch:
		pose = "agachado"
	if contact.pushing and _speed > 0.05:
		pose = "empurrar"
	# parado perto de um apoio: debruça, encosta ou olha a beirada
	var still := fighter.active <= 0.0 and pose == "em_pe" and wish.length() < 0.1 and carrying == null and _speed < 0.15 and not cam.is_first()
	var lp := contact.idle(self, still, delta)
	if lp != "":
		pose = lp
		anim.lean_h = float(contact.lean.get("h", 1.0))
		anim.lean_off = float(contact.lean.get("off", 0.0))
		rotation.y = lerp_angle(rotation.y, float(contact.lean["yaw"]), clampf(delta * 6.0, 0.0, 1.0))
	if game.get("careers") and game.careers.get("duty") and game.careers.duty.active():
		pose = game.careers.duty.pose()
	anim.carrying = carrying != null
	anim.set_pose(pose, 0.35 if lp != "" else 0.2)
	anim.speed = _speed
	# o pé fica onde pisou nas curvas e o corpo pende para dentro, como nos moradores
	anim.pedestrian = _speed > 0.2 and carrying == null
	var bend := 0.0
	if anim.pedestrian and wish.length() > 0.1:
		bend = clampf(angle_difference(rotation.y, atan2(wish.x, wish.z)), -0.76, 0.76)
	anim.turn = lerpf(anim.turn, bend, 1.0 - exp(-delta * 9.0))
	# barulho de passos correndo assusta pouco; agachado não faz barulho
	if _speed > 3.0:
		_footstep_noise += delta


func _swim_frame(wish: Vector3, water: Dictionary, delta: float) -> void:
	## O corpo já foi movido pelo Swimmer; aqui só a pose, o giro e o afogamento.
	binoculars = false
	_crouch = false
	_speed = Vector2(velocity.x, velocity.z).length()
	if wish.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(wish.x, wish.z), clampf(delta * 5.0, 0.0, 1.0))
	anim.set_pose("nadando", 0.35)
	anim.speed = _speed
	if water.get("drown", false):
		health -= float(Ocean.current.cfg.get("nado", {}).get("dano_afogando", 9.0)) * delta
		_hurt_t = 0.0
		if health <= 0.0:
			swim.stamina = 1.0
			game.on_player_down("afogado")


func _crouch_held() -> bool:
	return _crouch_on if crouch_toggle else Input.is_action_pressed("agachar")


## Com a corrida por toque, ficar parado um instante volta ao passo normal.
func _run_latch(wish: Vector3, delta: float) -> void:
	if not _run_on:
		return
	_still_t = 0.0 if wish.length() > 0.1 else _still_t + delta
	if _still_t > 0.35 or not run_toggle:
		_run_on = false


## Espaço (✕ ou A no controle, quando não há nada para usar): transpõe, escala ou pula.
func try_jump() -> void:
	if mode != FOOT or _thrown_t > 0.0 or _groom_t > 0.0 or binoculars or carrying or board \
			or swim.state != Swimmer.DRY or fighter.move != "" or fighter.stagger > 0.0:
		return
	var inp := Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras", Pad.DEAD)
	var cam: CameraRig = game.camera
	var dir := cam.right_flat() * inp.x - cam.forward_flat() * inp.y
	if traversal.start(self, dir) != "":
		_crouch_on = false
		aim = false


func _landed(speed: float) -> void:
	if speed < 5.5:
		return
	Pad.rumble(0.2, clampf(speed / 16.0, 0.2, 1.0), 0.12)
	if game.get("camera"):
		game.camera.shake = maxf(game.camera.shake, clampf(speed / 40.0, 0.05, 0.4))
	velocity.x *= 0.55
	velocity.z *= 0.55
	var dmg := Traversal.fall_damage(speed)
	if dmg > 1.0:
		_thrown_t = 1.5 if dmg > 12.0 else 0.0
		hurt(dmg, global_position)


## Areia fofa, lama e terra deixam o passo mais lento (data/config.json, "chao").
var _ground_t := 0.0
var _ground_k := 1.0
var _foot_accel := 18.0


func _ground_walk(delta: float) -> float:
	_ground_t -= delta
	if _ground_t <= 0.0:
		_ground_t = 0.15
		var indoors := game != null and game.get("camera") is CameraRig and bool(game.camera.indoor)
		var floor_info := Terrain.ground_at(global_position, indoors)
		_ground_k = float(floor_info.get("andar", 1.0))
		_foot_accel = 18.0 * sqrt(clampf(float(floor_info.get("atrito", 1.0)), 0.3, 1.0))
	return _ground_k


func _drive(delta: float) -> void:
	if not is_instance_valid(vehicle):
		_exit_vehicle(true)
		return
	# Mexer no mouse ou trocar de dispositivo nunca transforma o eixo Y em pedal.
	var thr := maxf(Input.get_action_strength("acelerar"), Input.get_action_strength("pedal_frente"))
	var brk := maxf(Input.get_action_strength("frear"), Input.get_action_strength("pedal_re"))
	var st := Input.get_action_strength("mover_esq") - Input.get_action_strength("mover_dir")
	_crash_rumble(delta)
	if vehicle.ride:
		_ride_drive(delta, thr, brk, st)
		return
	vehicle.drive(delta, thr, brk, st, Input.is_action_pressed("freio_mao"))
	global_position = vehicle.global_position


# ------------------------------------------------------------------ entrada

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pausar") or mode == BOARDING:
		return
	if ev.is_action_pressed("celular") and game and game.phone:
		game.phone.toggle()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("salvar") and game:
		if SaveGame.write(game) and game.hud:
			game.hud.toast("Partida salva.", "info")
		get_viewport().set_input_as_handled()
		return
	if game and game.phone and game.phone.visible:
		return
	if ev.is_action_pressed("interagir") and game and mode == FOOT and not carrying:
		if game.get("careers") and game.careers.prompt() != "":
			game.careers.interact()
			get_viewport().set_input_as_handled()
			return
		if game.get("college") and game.college.prompt() != "":
			game.college.interact()
			get_viewport().set_input_as_handled()
			return
	if ev.is_action_pressed("interagir") and game and mode == FOOT and game.get("race") and game.race.prompt() != "":
		game.race.interact()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("interagir") and game and mode == FOOT and game.get("dealers") and game.dealers.prompt() != "":
		game.dealers.interact()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("interagir") and game and mode == FOOT and game.get("daily") and game.daily.prompt() != "":
		game.daily.interact()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("interagir") and game and game.get("ferry") and game.ferry.prompt() != "":
		game.ferry.board()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("interagir") and game and game.missions and mode == FOOT:
		var said: String = game.missions.talk()
		if said != "":
			if not game.hud.dialogue or not game.hud.dialogue.visible:
				game.hud.toast(said, "missao")
			get_viewport().set_input_as_handled()
			return
	if mode == FISH:
		if ev.is_action_pressed("interagir") or ev.is_action_pressed("veiculo"):
			_stop_fishing()
		elif fishing.handle_input(ev):
			pass
		return
	if mode == RIDE:
		if ev.is_action_pressed("veiculo"):
			_dismount()
		elif ev.is_action_pressed("correr"):
			horse.gait_up()
		elif ev.is_action_pressed("agachar"):
			horse.gait_down()
		elif ev.is_action_pressed("freio_mao"):
			horse.jump()
		return
	if mode == FOOT and _thrown_t > 0.0:
		return
	if ev.is_action_pressed("buzina") and mode == FOOT and game.horses:
		var msg: String = game.horses.whistle(self)
		if msg != "":
			game.hud.toast("Você assobiou. " + msg, "info")
		anim.play_action("aceno")
		return
	if ev.is_action_pressed("veiculo") and mode == FOOT and _horse_first():
		_mount(_nearest_horse(2.6))
		return
	if mode == TAXI:
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var k: int = (ev as InputEventKey).keycode - KEY_1
			if k >= 0 and k < _taxi_options.size() and _taxi_dest == Vector3.ZERO:
				_taxi_go(_taxi_options[k])
		if _taxi_dest == Vector3.ZERO and not _taxi_options.is_empty() and ev is InputEventJoypadButton and ev.pressed:
			var jb := (ev as InputEventJoypadButton).button_index
			if jb in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
				_taxi_pick = posmod(_taxi_pick + (1 if jb == JOY_BUTTON_DPAD_DOWN else -1), _taxi_options.size())
				game.hud.taxi_highlight(_taxi_pick)
				return
			if jb == JOY_BUTTON_A:
				_taxi_go(_taxi_options[clampi(_taxi_pick, 0, _taxi_options.size() - 1)])
				return
		if ev.is_action_pressed("freio_mao") and _taxi_dest != Vector3.ZERO:
			_taxi_skip()
		if ev.is_action_pressed("veiculo"):
			_taxi_leave()
		return
	if ev.is_action_pressed("freio_mao") and (mode == SURF or mode == DRIVE and vehicle and vehicle.ride):
		_jump_q = true
	if mode == FALLEN:
		return
	if ev.is_action_pressed("veiculo"):
		if mode == DRIVE:
			_exit_vehicle()
		elif mode == SURF:
			game.hud.toast("A prancha está presa no pé pelo leash. Volte para o raso para largar.", "info")
		elif mode == FOOT and board and _nearest_vehicle(3.2, true) == null:
			_drop_board()
		elif mode == FOOT:
			_try_enter_vehicle()
	elif ev.is_action_pressed("interagir") and carrying and mode == FOOT:
		_drop()
	elif ev.is_action_pressed("interagir"):
		if mode == FOOT:
			_update_prompt()
		if mode == USE or mode == SLEEP:
			_get_up()
		elif mode == FOOT and _act.is_valid():
			if has_hold_prompt():
				_held_door = _door_option
				_break_t = 0.0
			else:
				_act.call()
		elif mode == FOOT and ev is InputEventJoypadButton:
			try_jump()
		elif mode == FOOT:
			_want_act = 0.3
	elif ev.is_action_pressed("freio_mao") and mode == FOOT and not ev is InputEventJoypadButton:
		if not ev.is_echo():
			try_jump()
	elif ev.is_action_pressed("trocar_acao") and mode == FOOT:
		_choice += 1
		_update_prompt()
	elif ev.is_action_pressed("correr") and mode == FOOT and run_toggle and not ev is InputEventJoypadButton:
		_run_on = not _run_on
		_crouch_on = false
	elif ev.is_action_pressed("agachar") and mode == FOOT and crouch_toggle:
		_crouch_on = not _crouch_on
		_run_on = false
	elif ev.is_action_pressed("taxi") and mode == FOOT:
		_call_taxi()
	elif ev.is_action_pressed("binoculo") and mode == FOOT:
		binoculars = not binoculars
		binoculars_changed.emit(binoculars)
	elif ev.is_action_pressed("buzina") and mode == DRIVE:
		game.sim.scare(vehicle.global_position + vehicle.global_transform.basis.z * 6.0, 7.0, "buzina", false)
		Bus.noise.emit(vehicle.global_position, 28.0, "buzina", vehicle)
		game.hud.toast("Bííí!", "info")
	elif ev.is_action_pressed("seta_esq") and mode == DRIVE and not vehicle.is_light():
		vehicle.set_signal(0 if vehicle.signal_side == 1 else 1)
	elif ev.is_action_pressed("seta_dir") and mode == DRIVE and not vehicle.is_light():
		vehicle.set_signal(0 if vehicle.signal_side == -1 else -1)
	elif ev.is_action_pressed("alerta") and mode == DRIVE and not vehicle.is_light():
		vehicle.set_signal(0 if vehicle.signal_side == Vehicle.HAZARD else Vehicle.HAZARD)
	elif ev.is_action_pressed("farol") and mode == DRIVE and not vehicle.is_light():
		vehicle.set_lights(not vehicle.lights_on)
	elif ev.is_action_pressed("sirene") and mode == DRIVE and vehicle.is_police:
		vehicle.siren_on = not vehicle.siren_on
	elif ev.is_action_pressed("roda_armas"):
		_tab_ms = Time.get_ticks_msec()
	elif ev.is_action_released("roda_armas") and mode == FOOT:
		# toque curto troca para a próxima; segurar abre a roda (weapon_wheel.gd)
		if Time.get_ticks_msec() - _tab_ms < 180:
			var i := weapons.find(weapon)
			_set_weapon(weapons[(i + 1) % weapons.size()])
	elif ev.is_action_pressed("modo_tiro") and _hands_free():
		if fighter.next_style():
			game.hud.toast(fighter.style_name() + "  ·  Nível " + str(fighter.level()), "info")
	elif ev.is_action_pressed("recarregar") and _hands_free():
		_attack(true)
	elif ev.is_action_pressed("recarregar") and mode == FOOT:
		_reload()
	elif ev.is_action_pressed("modo_tiro") and mode == FOOT and arsenal.has(weapon):
		var w: Weapon = arsenal[weapon]
		if w.modes().size() > 1:
			game.hud.toast("Modo: %s" % {"semi": "semiautomático", "auto": "automático", "rajada3": "rajada de 3"}.get(w.next_mode(), w.mode()), "arma")
	elif _slot_key(ev) >= 0 and mode == FOOT:
		var k := _slot_key(ev)
		if k < weapons.size():
			_set_weapon(weapons[k])
	elif ev.is_action_pressed("atacar") and mode == FOOT and not binoculars:
		_attack()
	elif ev.is_action_pressed("mirar") and mode == FOOT:
		aim = true
	elif ev.is_action_released("mirar"):
		aim = false


## Shift no teclado; no controle, L3 segurado ou tocado (fica correndo até soltar o analógico).
func _run_held() -> bool:
	if run_toggle:
		return _run_on or Pad.running()
	return Input.is_action_pressed("correr") or Pad.running()


## Batida forte de carro: a velocidade cai de uma vez de um quadro para o outro.
func _crash_rumble(delta: float) -> void:
	var v := absf(vehicle.speed)
	var now := Time.get_ticks_msec()
	if now - _crash_ms > 250:
		_crash_v = v
	_crash_ms = now
	var drop := _crash_v - v
	_crash_v = v
	if delta > 0.0 and drop / delta > 25.0 and drop > 2.0:
		Pad.rumble(0.6, clampf(drop / 12.0, 0.3, 1.0), clampf(drop / 30.0, 0.15, 0.5))


func _slot_key(ev: InputEvent) -> int:
	for i in 9:
		if InputMap.has_action("arma_%d" % (i + 1)) and ev.is_action_pressed("arma_%d" % (i + 1)):
			return i
	return -1


func _set_weapon(w: String) -> void:
	if not w in weapons:
		return
	weapon = w
	_reload_w = null
	refresh_weapon()
	game.hud.toast(weapon_label(), "arma")


func refresh_weapon() -> void:
	var w := weapon
	var def: Dictionary = DB.weapons.get(w, {})
	anim.hold = String(def.get("empunhadura", "")) if def.size() > 0 and w != "punhos" else ""
	anim.recoil = float(def.get("recuo", 1.0))
	held = HeldWeapon.equip(body, def if w != "punhos" else {})
	ammo = (arsenal[w] as Weapon).mag if arsenal.has(w) else 0


## Armas e munição do começo (data/config.json, "jogador"); "pistola" antiga vira a T9.
func _init_arsenal() -> void:
	var cfg: Dictionary = DB.cfg("jogador", {})
	var ids: Array = cfg.get("arsenal", ["punhos", "pe_de_cabra", "pst_tapajos_t9"])
	weapons.clear()
	for id: String in ids:
		var wid := "pst_tapajos_t9" if id == "pistola" else id
		give_weapon(wid, false)
	var mun: Dictionary = cfg.get("municao", {"9mm": 48})
	for k: String in mun:
		reserve[k] = int(mun[k])
	weapon = "punhos"
	_shot_rng.seed = 2026


## Ganha uma arma (compra, achado, roubo). Repetida só soma munição.
func give_weapon(wid: String, toast := true) -> void:
	if wid == "pistola":
		wid = "pst_tapajos_t9"
	if wid == "punhos":
		if not "punhos" in weapons:
			weapons.insert(0, "punhos")
		return
	var def: Dictionary = DB.weapons.get(wid, {})
	if def.is_empty():
		return
	if def.get("classe", "") == "arremesso":
		reserve[wid] = int(reserve.get(wid, 0)) + 1
	if not wid in weapons:
		weapons.append(wid)
		arsenal[wid] = Weapon.make(wid, _shot_rng)
	elif (arsenal[wid] as Weapon).is_firearm():
		var c := (arsenal[wid] as Weapon).calibre()
		reserve[c] = int(reserve.get(c, 0)) + (arsenal[wid] as Weapon).capacity()
	if toast and game:
		game.hud.toast("Pegou: %s" % String(def.get("nome", wid)), "arma")


## Preso: a polícia leva as armas de fogo e a munição; fica com o que é ferramenta.
func confiscate_weapons() -> void:
	for wid: String in weapons.duplicate():
		var w: Weapon = arsenal.get(wid)
		if w and (w.is_firearm() or w.is_throw() or String(w.def.get("legal", "civil")) != "civil"):
			weapons.erase(wid)
			arsenal.erase(wid)
	for k: String in reserve.keys():
		reserve.erase(k)
	_set_weapon("punhos")


func _firearm() -> bool:
	return arsenal.has(weapon) and (arsenal[weapon] as Weapon).is_firearm()


func _armed() -> bool:
	return _firearm() or arsenal.has(weapon) and (arsenal[weapon] as Weapon).is_melee() and (arsenal[weapon] as Weapon).category() == "branca"


## Para a roda de armas: um slot por arma que o jogador tem, na ordem dos atalhos.
## {categoria, id, nome, municao, reserva} (municao -1 = não usa bala).
func weapon_slots() -> Array:
	var out: Array = []
	for wid: String in weapons:
		var w: Weapon = arsenal.get(wid)
		var slot := {"id": wid, "nome": "Punhos" if w == null else w.nome(), "categoria": "maos" if w == null else w.category(), "municao": -1, "reserva": 0}
		if w and w.is_firearm():
			slot["municao"] = w.mag
			slot["reserva"] = int(reserve.get(w.calibre(), 0))
		elif w and w.is_throw():
			slot["reserva"] = int(reserve.get(wid, 0))
		out.append(slot)
	return out


## Troca a arma na mão (roda de armas, atalhos).
func select_weapon(wid: String) -> void:
	_set_weapon(wid)


func weapon_label() -> String:
	if weapon == "punhos":
		return "Punhos"
	return String((DB.weapons.get(weapon, {}) as Dictionary).get("nome", weapon))


func ammo_label() -> String:
	if not arsenal.has(weapon):
		return ""
	var w: Weapon = arsenal[weapon]
	if w.is_throw():
		return "%d na mochila" % int(reserve.get(weapon, 0))
	if not w.is_firearm():
		return ""
	var extra := ""
	if w.reloading():
		extra = "  ·  recarregando"
	elif w.jammed:
		extra = "  ·  TRAVOU (%s)" % (Pad.label("x") if Pad.active else Keymap.label("recarregar"))
	elif w.modes().size() > 1:
		extra = "  ·  " + {"semi": "semi", "auto": "auto", "rajada3": "rajada"}.get(w.mode(), w.mode())
	return "%d / %d%s" % [w.mag, int(reserve.get(w.calibre(), 0)), extra]


func _reload() -> void:
	if not _firearm():
		return
	var w: Weapon = arsenal[weapon]
	var jam := w.jammed
	var len := w.start_reload(int(reserve.get(w.calibre(), 0)))
	if len <= 0.0:
		if int(reserve.get(w.calibre(), 0)) <= 0 and w.mag < w.capacity():
			game.hud.toast("Sem munição de %s" % String(w.cal.get("nome", w.calibre())), "info")
		return
	_reload_w = w
	anim.play_action("destravar" if jam else "recarregar", 1.0, len)


## Gatilho, recarga, arma na mão e mira (a pé).
func _weapon_tick(delta: float) -> void:
	for w: Weapon in arsenal.values():
		w.tick(delta)
	if _reload_w and not _reload_w.reloading():
		var c := _reload_w.calibre()
		reserve[c] = int(reserve.get(c, 0)) - _reload_w.finish_reload(int(reserve.get(c, 0)))
		_reload_w = null
	var fwd := global_transform.basis.z
	var aim_dir := _aim_target() - (global_position + Vector3(0, 1.4, 0))
	anim.aiming = aim or (_firearm() and Input.is_action_pressed("atacar"))
	anim.aim_pitch = rad_to_deg(atan2(aim_dir.y, Vector2(aim_dir.x, aim_dir.z).length()))
	if held and is_instance_valid(held):
		held.place(aim_dir, anim.aiming, fwd)
	if not _firearm() or mode != FOOT or binoculars or carrying:
		return
	var w: Weapon = arsenal[weapon]
	var n := w.pull(Input.is_action_pressed("atacar") and not game.get_tree().paused, _shot_rng)
	if n == -1 and Input.is_action_just_pressed("atacar"):
		game.hud.toast("A arma travou. %s para destravar." % (Pad.label("x") if Pad.active else Keymap.label("recarregar")), "arma")
	elif n == -2 and Input.is_action_just_pressed("atacar"):
		game.hud.toast("Clique. Sem bala." if int(reserve.get(w.calibre(), 0)) <= 0 else "Carregador vazio. %s recarrega." % (Pad.label("x") if Pad.active else Keymap.label("recarregar")), "arma")
	if n == 1:
		if swim.gun_misfires(game.rng):
			game.hud.toast("Clique. A arma molhada falhou.", "arma")
			return
		_shoot(w)
	ammo = w.mag


## Onde o tiro vai: o ponto do cursor, na altura do peito de quem estiver ali (mirando com calma,
## na cabeça), ou na altura do peito no chão vazio.
func _aim_target() -> Vector3:
	if free_aim:
		return aim_point
	var t := aim_point + Vector3(0, 1.15, 0)
	var best := _aim_body()
	if best:
		var h := best.head_h
		if best.ragdoll and best.ragdoll.active:
			return best.ragdoll.pelvis_position() + Vector3(0, 0.1, 0)
		t = best.global_position + Vector3(0, h * (0.9 if aim else 0.72), 0)
	return t


## Quem está sob a mira (a pessoa mais perto do ponto do cursor, até 0,9 m), ou null.
func _aim_body() -> NpcBody:
	if free_aim:
		return aim_body if is_instance_valid(aim_body) else null
	var best: NpcBody = null
	var bd := 0.9
	for nb: NpcBody in game.npcs.bodies.values():
		if nb.hidden_by_cut:
			continue
		var d := Vector2(nb.global_position.x - aim_point.x, nb.global_position.z - aim_point.z).length()
		if d < bd:
			bd = d
			best = nb
	return best


## Tudo que a mira na tela precisa saber (hud_crosshair.gd). `tipo` é "fogo", "arremesso" ou ""
## (soco e arma branca não têm mira). `dispersao` em graus, `recarga` 0..1 ou -1.
func aim_info() -> Dictionary:
	if mode != FOOT or binoculars or carrying or not arsenal.has(weapon):
		return {"tipo": ""}
	var w: Weapon = arsenal[weapon]
	if w.is_throw():
		# o mesmo limite de _throw_weapon: mais longe que o alcance, cai no alcance
		var flat := Vector3(aim_point.x - global_position.x, 0, aim_point.z - global_position.z)
		var far := flat.length() > w.reach()
		var arc := _throw_arc(w)
		return {"tipo": "arremesso", "alvo": arc["fim"], "arco": arc["pontos"], "parede": arc["parede"], "longe": far, "mirando": aim}
	if not w.is_firearm():
		return {"tipo": ""}
	var wd: Wounds = get_meta("dano") if has_meta("dano") else null
	var nb := _aim_body()
	var from := held.muzzle() if held and is_instance_valid(held) else global_position + Vector3(0, 1.38, 0)
	var tgt := _aim_target()
	# o que está no caminho do cano até o alvo: onde a bala para de verdade (parede, motor, poste)
	# e por onde ela passa (vidro, cerca, lataria), com a mesma penetração do tiro, sem contar gente
	var block := Vector3.INF
	var seg := tgt - from
	var pv := Ballistics.preview(get_world_3d(), from, seg.normalized(), seg.length(), w.penetration(), [get_rid()])
	var stop: Vector3 = pv["para"]
	if stop != Vector3.INF and stop.distance_to(tgt) > 0.4:
		block = stop
	var thru: Array = []
	for tp: Vector3 in pv["atravessa"]:
		if tp.distance_to(tgt) > 0.4 and (block == Vector3.INF or from.distance_to(tp) < from.distance_to(block)):
			thru.append(tp)
	return {
		"tipo": "fogo",
		"alvo": tgt,
		"bloqueio": block,
		"atravessa": thru,
		"chao": aim_point,
		"de": from,
		"pessoa": nb,
		"crianca": nb != null and nb.person != null and nb.person.is_child(),
		"dispersao": w.spread(clampf(_speed / RUN, 0.0, 1.0), aim, wd.arm_hurt if wd else 0.0, 0.55),
		"chumbo": w.pellets() > 1,
		"mirando": aim,
		"recarga": (1.0 - w.reload_t / maxf(w.reload_len, 0.01)) if w.reloading() else -1.0,
		"travada": w.jammed,
		"vazia": w.mag <= 0,
	}


func _shoot(w: Weapon) -> void:
	var from := held.muzzle() if held and is_instance_valid(held) else global_position + Vector3(0, 1.38, 0) + global_transform.basis.z * 0.45
	var target := _aim_target()
	var dir := (target - from).normalized()
	var wd: Wounds = get_meta("dano") if has_meta("dano") else null
	var spread := w.spread(clampf(_speed / RUN, 0.0, 1.0), aim, wd.arm_hurt if wd else 0.0, 0.55)
	var r := Ballistics.fire(w, self, self, from, dir, spread, _shot_rng, [get_rid()])
	anim.play_action("disparo")
	if held and is_instance_valid(held):
		held.flash_now()
		if GoreFx.current and w.pellets() >= 1 and w.mode() != "dupla" and w.hold() != "revolver":
			GoreFx.current.eject_casing(held.global_transform * Vector3(0, 0.06, 0.02), held.ejection_side())
	game.fx.shot(from, r["fim"])
	game.camera.shake = maxf(game.camera.shake, 0.06 * w.recoil())
	Pad.rumble(0.25 + 0.1 * w.recoil(), clampf(0.12 * w.recoil(), 0.08, 0.9), 0.07 + 0.02 * w.recoil())
	var killed := false
	for h: Dictionary in r["acertos"]:
		if h.get("matou", false):
			killed = true
			var p = (h["alvo"] as Node).get("person")
			game.crime.commit("homicidio", h["ponto"], (p as Person).id if p is Person else -1)
		elif h.get("tipo", "") == "pessoa" and (h["alvo"] is Cop):
			game.crime.commit("ataque_policial", h["ponto"])
		elif h.get("tipo", "") == "pessoa" and not h.get("bloqueado", false):
			var p2 = (h["alvo"] as Node).get("person")
			if p2 is Person:
				game.crime.commit("agressao", h["ponto"], (p2 as Person).id)
	if not killed:
		game.crime.commit("disparo", global_position)
	game.sim.scare(global_position, w.noise(), "disparo", true)
	Bus.noise.emit(global_position, w.noise(), "disparo", self)
	if w.mode() == "bomba" and w.mag > 0:
		anim.play_action("bombear")
	elif w.mode() == "ferrolho" and w.mag > 0:
		anim.play_action("ferrolho")


# ------------------------------------------------------------------ combate

func _hands_free() -> bool:
	return weapon == "punhos" and mode == FOOT and _thrown_t <= 0.0 and _groom_t <= 0.0 \
		and not binoculars and not carrying and not board and swim.state < Swimmer.SWIM


func fight_info() -> Dictionary:
	return fighter.info() if _hands_free() else {}


func _update_fight(delta: float) -> void:
	if not _hands_free():
		if fighter.active > 0.0:
			fighter.cancel()
			fighter.pose(anim)
		if fighter.stamina < 1.0:
			fighter.tick(delta, "")
		return
	if not aim and fighter.active <= 0.0 and fighter.stamina >= 1.0:
		return
	var stance := ("baixa" if _crouch else "alta") if aim else ""
	if game and game.get("daily"):
		var body_data: Dictionary = game.daily.metabolism.body
		fighter.weight = float(body_data.get("peso", 74.0))
		fighter.strength = float(body_data.get("forca", 0.35))
		fighter.condition = float(body_data.get("folego", 0.35))
	fighter.tick(delta, stance)
	var kcal := fighter.spent()
	if kcal > 0.0 and game and game.get("daily"):
		game.daily.metabolism.exert(kcal)
	if fighter.move != "" and anim.action.begins_with("reacao_"):
		fighter.interrupt(0.11)
	fighter.pose(anim)


func _strike() -> void:
	var candidates := []
	# No preparo só precisamos acompanhar a posição do membro. Adia a
	# consulta de vizinhos até o primeiro quadro da janela de impacto.
	if fighter.elapsed >= fighter.length * 0.33:
		for nb: NpcBody in game.npcs.bodies.values():
			if nb.global_position.distance_squared_to(global_position) < 3.24 and nb.can_fight(self):
				candidates.append(nb)
		for c: Cop in game.crime.cops:
			if is_instance_valid(c) and c.alive() and ActionGate.allows("soco", self, c):
				candidates.append(c)
	var impact := fighter.sweep(self, candidates)
	if impact.is_empty():
		if fighter.elapsed >= fighter.length * 0.59 and not fighter.struck:
			fighter.finished = true
			if anim.action != "":
				return
			var attack: Dictionary = fighter.catalog.golpes[fighter.move]
			_strike_object({"alcance":0.79, "dano":attack.dano}, "soco", global_basis.z)
		return
	var target: Node3D = impact.alvo
	if target is Cop:
		var result := fighter.resolve(null, impact.regiao, true)
		target.hit(result.dano, global_position)
		game.crime.commit("ataque_policial", global_position)
	elif target is NpcBody:
		target.exchange(self, impact.regiao)
		game.crime.commit("agressao", global_position, target.person.id)
	Pad.rumble(0.17, 0.35, 0.09)
	game.camera.shake = maxf(game.camera.shake, 0.11)


func receive_blow(damage: float, from: Vector3, fall: bool, region: String) -> void:
	if _thrown_t > 0.0 or mode != FOOT or damage <= 0.0:
		return
	var down := damage >= health - 1.0
	hurt(minf(maxf(health - 1.0, 0.0), damage), from)
	if down or fall:
		fighter.cancel()
		fighter.pose(anim)
		_thrown_t = 4.5 if down else 2.6
		if down:
			game.hud.toast("Nocaute", "info")
	elif damage >= 6.0:
		anim.play_action(fighter.reaction(region), 1.0, 0.23)


func _attack(heavy := false) -> void:
	if _cool > 0.0:
		return
	if carrying:
		_throw()
		_cool = 0.5
		return
	if weapon == "punhos":
		if _hands_free():
			if fighter.request(heavy) and not anim.action.begins_with("reacao_"):
				anim.action = ""
		return
	if _firearm():
		return       # o gatilho é lido a cada quadro (_weapon_tick): semi, rajada e automático
	var w: Weapon = arsenal.get(weapon)
	if w and w.is_throw():
		_throw_weapon(w)
		return
	var it: Dictionary = DB.weapons.get(weapon, DB.items.get(weapon, {}))
	var act: String = it.get("acao", "soco")
	_cool = float(it.get("cadencia", 0.55))
	var golpe := String(it.get("golpe", "soco"))
	var two := w != null and w.two_handed()
	match golpe:
		"corte":
			anim.play_action("golpe_duplo" if two else "corte")
		"estocada":
			anim.play_action("estocada")
		"serra":
			anim.play_action("serrar")
		"golpe":
			anim.play_action("golpe_duplo" if two else "corte")
		_:
			anim.play_action("soco")
	var fwd := global_transform.basis.z
	var cop: Node = game.crime.cop_near(global_position + fwd * 0.8, 1.6)
	if cop:
		cop.hit(float(it.get("dano", 10)), global_position)
		game.crime.commit("ataque_policial", global_position)
		return
	if w:
		var cands: Array = game.npcs.bodies.values().filter(func(nb: NpcBody) -> bool: return not nb.hidden_by_cut)
		var r := Ballistics.melee(w, self, self, _shot_rng, cands)
		if not r.is_empty() and not r.get("bloqueado", false):
			var p = (r["alvo"] as Node).get("person")
			if p is Person:
				game.crime.commit("homicidio" if r.get("morto", false) and r.get("dano", 0.0) > 0.0 else "agressao", global_position, (p as Person).id)
			game.sim.scare(global_position, 8.0, "briga", true)
			return
		if game.get("wildlife") and game.wildlife and game.wildlife.melee(self, w.reach() + 0.3, float(it.get("dano", 10))):
			return
	_strike_object(it, act, fwd)


func _strike_object(it: Dictionary, act: String, fwd: Vector3) -> void:
	# soco ou golpe num objeto solto: empurra, derruba, faz voar se for leve
	var reach := float(it.get("alcance", 1.4))
	var xf := Transform3D(global_transform.basis, global_position + fwd * (reach * 0.5 + 0.3) + Vector3(0, 0.9, 0))
	# vidro, cerca ou hidrante bem na frente: o golpe vai nele
	var rq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, 1.1, 0) + fwd * (reach + 0.4), 1)
	rq.exclude = [get_rid()]
	var rh := get_world_3d().direct_space_state.intersect_ray(rq)
	if rh and rh["collider"] is Breakable:
		(rh["collider"] as Breakable).hit(float(it.get("dano", 10)) * (1.6 if act != "soco" else 1.0), global_position)
		return
	if rh:
		return
	for p: PhysProp in PhysProp.overlapping(get_world_3d(), xf, Vector3(0.45, 0.9, reach * 0.5 + 0.3)):
		var force := float(it.get("dano", 10)) * (3.2 if p.kind == "leve" else 2.2)
		p.knock((fwd + Vector3.UP * 0.25).normalized() * force, p.global_position + Vector3(0, p.size.y * 0.7, 0))
		game.sim.scare(p.global_position, 5.0, "barulho", true)
		break


## Olhando para o céu, o arremesso vai longe naquela direção e cai na altura do chão.
func _throw_goal() -> Vector3:
	return Vector3(aim_point.x, global_position.y, aim_point.z) if free_aim and aim_sky else aim_point


## De onde sai e com que velocidade sai o arremesso: [from, vel]. Usado pelo arremesso de
## verdade e pela prévia da mira (`aim_info`), para os dois darem o mesmo arco.
func _throw_launch(w: Weapon) -> Array:
	var from := global_position + Vector3(0, 1.7, 0) + global_transform.basis.z * 0.3
	var to := _throw_goal()
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var dist := clampf(flat.length(), 1.0, w.reach())
	var ang := deg_to_rad(32.0)
	var g := 9.8
	var dy := to.y - from.y
	var v2 := g * dist * dist / (2.0 * cos(ang) * cos(ang) * maxf(dist * tan(ang) - dy, 0.3))
	var spd := clampf(sqrt(maxf(v2, 1.0)), 4.0, 26.0)
	var dir := flat.normalized() if flat.length() > 0.01 else global_transform.basis.z
	return [from, dir * cos(ang) * spd + Vector3.UP * sin(ang) * spd]


## O arco do arremesso no mundo: pontos da parábola (com a gravidade do projeto) até a primeira
## coisa que o objeto toca ou até cair abaixo do chão mirado. {pontos, fim, parede}.
func _throw_arc(w: Weapon) -> Dictionary:
	var l := _throw_launch(w)
	var p: Vector3 = l[0]
	var v: Vector3 = l[1]
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var space := get_world_3d().direct_space_state
	var pts := PackedVector3Array([p])
	var floor_y := _throw_goal().y
	var dt := 0.04
	for i in 120:
		var nv := v + Vector3.DOWN * g * dt
		var np := p + (v + nv) * 0.5 * dt
		var q := PhysicsRayQueryParameters3D.create(p, np, 1 | 4 | 32 | 64 | 128)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit:
			pts.append(hit["position"])
			return {"pontos": pts, "fim": hit["position"], "parede": (hit["normal"] as Vector3).y < 0.6}
		if np.y <= floor_y and nv.y < 0.0:
			var t := (p.y - floor_y) / maxf(p.y - np.y, 0.0001)
			var land := p.lerp(np, clampf(t, 0.0, 1.0))
			pts.append(land)
			return {"pontos": pts, "fim": land, "parede": false}
		p = np
		v = nv
		pts.append(p)
	return {"pontos": pts, "fim": p, "parede": false}


## Arremessa granada, coquetel, pedra ou garrafa na direção do cursor, num arco que chega lá.
func _throw_weapon(w: Weapon) -> void:
	if int(reserve.get(weapon, 0)) <= 0:
		game.hud.toast("Acabou: %s" % w.nome(), "info")
		return
	reserve[weapon] = int(reserve[weapon]) - 1
	_cool = 1.0
	anim.play_action("arremessar")
	var l := _throw_launch(w)
	Thrown.launch(w.def, l[0], l[1], self, self)
	if int(reserve[weapon]) <= 0:
		weapons.erase(weapon)
		arsenal.erase(weapon)
		_set_weapon("punhos")


# ------------------------------------------------------------------ pegar e arremessar

func carry_limit() -> float:
	if not game or not game.get("daily"):
		return CARRY_MAX_KG
	var strength := clampf(float(game.daily.metabolism.body.get("forca", 0.3)), 0.0, 1.0)
	return CARRY_MAX_KG * (0.85 + 0.5 * strength)


func _pick(p: PhysProp) -> void:
	if carrying or not is_instance_valid(p) or not p.pickable or p.mass > carry_limit():
		return
	carrying = p
	_lift = PickUp.new(self, p)
	p.knock(Vector3.ZERO)
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.add_collision_exception_with(self)
	add_collision_exception_with(p)
	game.hud.toast("Segurando: %s  ·  clique para arremessar, E para largar" % p.display_name(), "info")


func _carry_tick() -> void:
	if carrying == null:
		return
	if not is_instance_valid(carrying):
		carrying = null
		_lift = null
		return
	var fwd := global_transform.basis.z
	var hold := global_position + fwd * (0.45 + carrying.size.z * 0.5) + Vector3(0, 1.05 - carrying.size.y * 0.5, 0)
	var xf := Transform3D(global_transform.basis, hold)
	carrying.global_transform = _lift.place(xf) if _lift else xf


func _drop(throw_vel := Vector3.ZERO) -> void:
	if carrying == null:
		return
	var p := carrying
	carrying = null
	_lift = null
	p.freeze = false
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.sleeping = false
	p.linear_velocity = throw_vel
	p.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-2, 2), randf_range(-4, 4)) if throw_vel != Vector3.ZERO else Vector3.ZERO
	if throw_vel != Vector3.ZERO:
		p.thrown_by(self)
	# volta a colidir com o jogador depois de sair da mão
	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.remove_collision_exception_with(self)
			remove_collision_exception_with(p))


func _throw() -> void:
	if _lift:
		return             # ainda está tirando do chão
	var target := aim_point
	var from := global_position + Vector3(0, 1.2, 0)
	var dir := target - from
	dir.y = 0.0
	if dir.length() < 0.5:
		dir = global_transform.basis.z
	dir = dir.normalized()
	rotation.y = atan2(dir.x, dir.z)
	anim.play_action("arremessar")
	var spd := THROW_SPEED * clampf(sqrt(8.0 * carry_limit() / (CARRY_MAX_KG * maxf(carrying.mass, 1.0))), 0.55, 1.3)
	_drop(dir * spd + Vector3.UP * spd * 0.22)


## Contato a pé: objeto leve é empurrado (correndo, voa um pouco); médio desliza devagar.
## Esbarrar correndo numa pessoa faz ela cambalear para o lado e reclamar.
var _bump_cool := 0.0


func _bump(v: Vector3) -> void:
	_bump_cool = maxf(_bump_cool - get_physics_process_delta_time(), 0.0)
	var hv := Vector3(v.x, 0.0, v.z)
	if hv.length() < 0.3:
		contact.end_frame()
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other: Object = col.get_collider()
		if other is PhysProp:
			# encostar não mexe; empurrar é andar contra o objeto de propósito (FootContact)
			if other != carrying:
				contact.touch_prop(other as PhysProp, col.get_normal(), col.get_position(), hv, get_physics_process_delta_time())
		elif other is NpcBody and _bump_cool <= 0.0 and hv.length() > 2.6:
			var nb := other as NpcBody
			var per := nb.person
			if not per.alive():
				continue
			_bump_cool = 0.8
			var side := (nb.global_position - global_position)
			side.y = 0.0
			per.pos += side.normalized() * 0.35
			nb.global_position = per.pos
			nb.anim.play_action("cambalear")
			if per.line == "":
				per.say(game.sim._line("esbarrao"), 2.5)
			if not per.rel.has(-1):
				per.rel[-1] = {"tipo": "conhecido", "afeto": -0.1}
			else:
				per.rel[-1]["afeto"] = maxf(float(per.rel[-1]["afeto"]) - 0.05, -1.0)
	contact.end_frame()


func hurt(dmg: float, _from: Vector3) -> void:
	if dmg >= 8.0:
		anim.play_action("reacao_peito")
	health -= dmg
	_hurt_t = 0.0
	game.camera.shake = 0.6
	Pad.rumble(0.4, clampf(dmg / 30.0, 0.25, 1.0), 0.25)
	if health <= 0.0:
		game.on_player_down("morto")


# ------------------------------------------------------------------ interações

func _update_prompt() -> void:
	var txt := ""
	_act = Callable()
	_door_option = null
	match mode:
		DRIVE:
			if vehicle and vehicle.ride is BikeRide:
				txt = "W  Pedalar     Shift  Em pé     Espaço  Pular     F  Descer"
			elif vehicle and vehicle.ride is SkateRide and (vehicle.ride as SkateRide).grinding:
				txt = "A/D  Equilíbrio     Espaço  Sair com ollie"
			elif vehicle and vehicle.ride is SkateRide:
				txt = "W  Remar     Espaço  Ollie (de novo no ar: kickflip)     S  Freio     F  Descer"
			else:
				txt = "F  Sair do veículo" + ("     G  Sirene" if vehicle and vehicle.is_police else "")
		SURF:
			match surf.state:
				SurfRide.STAND:
					txt = "A/D  Cavar a borda     W  Bombear     C  Agachar (tubo)"
				SurfRide.WIPEOUT:
					txt = "Caldo!"
				_:
					txt = "WASD  Remar     Shift  Forte     C  Furar a onda     Espaço  Levantar na onda"
		FALLEN:
			txt = ""
		TAXI:
			txt = "Espaço  Pular a viagem     F  Descer" if _taxi_dest != Vector3.ZERO else "1-%d  Escolher destino     F  Descer" % _taxi_options.size()
		RIDE:
			txt = "F  Desmontar     Shift/C  Andamento     Espaço  Saltar\n" + (horse.status_text() if is_instance_valid(horse) else "")
		FISH:
			txt = "E  Parar de pescar"
		USE:
			txt = "E  Levantar"
		SLEEP:
			txt = "E  Acordar"
		FOOT:
			var r := _pick_interaction()
			txt = r[0]
			_act = r[1]
			if _horse_first():
				var h := _nearest_horse(2.6)
				var ftxt := "F  Montar %s" % (h.display_name if h.owner_kind == "jogador" else "o cavalo")
				txt = ftxt if txt == "" else txt + "     " + ftxt
			else:
				var v := _nearest_vehicle(3.2, board != null)
				var secondary := ""
				if v:
					secondary = "F  " + _vehicle_prompt(v)
				elif board:
					secondary = "F  Largar a prancha     Entre no mar para remar"
				if secondary != "":
					txt = secondary if txt == "" else txt + "     " + secondary
	if mode in [DRIVE, FOOT] and game.get("ferry"):
		var passage: String = game.ferry.prompt()
		if passage != "" and (not game.get("daily") or game.daily.prompt() == "") and (not game.get("careers") or game.careers.prompt() == ""):
			_door_option = null
			txt = passage
	if txt != prompt:
		prompt = txt
		prompt_changed.emit(txt)


## Quando uma pessoa e outra coisa estão ao alcance, E faz a primeira e Z passa para a outra.
func _pick_interaction() -> Array:
	var first := _find_interaction()
	if carrying or _near_person == null:
		_choice = 0
		_choices = PackedStringArray()
		return first
	var other := _object_interaction()
	if not (other[1] as Callable).is_valid():
		_choice = 0
		_choices = PackedStringArray()
		return first
	var now := PackedStringArray([first[0], other[0]])
	if now != _choices:
		_choices = now
		_choice = 0
	var pick: Array = first if _choice % 2 == 0 else other
	# no controle a escolha é pelo olhar: não há botão livre
	return [String(pick[0]) + ("" if Pad.active else "     Z  Outra ação"), pick[1]]


## Para onde a pessoa está prestando atenção: o olhar em 1ª e 3ª pessoa, o corpo na isométrica.
func _attention() -> Vector3:
	var cam := game.get("camera") as CameraRig
	return cam.forward_flat() if cam and cam.is_perspective() else global_transform.basis.z


var _near_person: NpcBody


func _find_interaction() -> Array:
	_near_person = null
	if carrying:
		return _pick_prompt(global_position)
	if game.get("careers"):
		var task: String = game.careers.prompt()
		if task != "":
			return [task, game.careers.interact]
	if game.get("race"):
		var grid: String = game.race.prompt()
		if grid != "":
			return [grid, game.race.interact]
	if game.get("dealers"):
		var offer: String = game.dealers.prompt()
		if offer != "":
			return [offer, game.dealers.interact]
	if game.get("college"):
		var lesson: String = game.college.prompt()
		if lesson != "":
			return [lesson, game.college.interact]
	if game.get("outings"):
		var invitation: String = game.outings.prompt()
		if invitation != "":
			return [invitation, game.outings.join]
	if game.get("daily"):
		var service: String = game.daily.prompt()
		if service != "":
			return [service, func() -> void: game.daily.interact()]
	var pos := global_position
	var fwd := _attention()
	var armed := _armed()
	# pessoa na frente
	var npc: NpcBody = null
	var nd := INF
	for nb: NpcBody in game.npcs.bodies.values():
		if nb.hidden_by_cut:
			continue
		var to := nb.global_position - pos
		if to.length_squared() >= 4.0 or absf(to.y) >= 1.0 or not nb.person.alive():
			continue
		# Virar para alguém dá preferência a essa pessoa em uma roda de conversa.
		var facing := fwd.dot(to.normalized())
		if facing < -0.35 and to.length_squared() > 1.0:
			continue   # está atrás: não rouba a ação do que está à frente
		var score := to.length() - 0.5 * facing
		if score >= nd:
			continue
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.25,
			nb.global_position + Vector3.UP * 1.25, 1 | Door.LAYER_DOOR)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			nd = score
			npc = nb
	if npc:
		_near_person = npc
		var p := npc.person
		if armed and ActionGate.allows("assalto", self, p):
			return ["E  Assaltar %s" % p.display_name(), func() -> void: _rob_person(p)]
		return ["E  Conversar com %s" % p.display_name(), func() -> void: _talk(p)]
	return _object_interaction()


## Tudo que não é gente: porta trancada, bicho, móvel, balcão, objeto solto.
func _object_interaction() -> Array:
	var pos := global_position
	var fwd := _attention()
	var idx: WorldIndex = game.city.index
	var armed := _armed()
	_door_option = null
	var closest: Door
	var distance := 1.5
	for d: Door in game.doors:
		if not is_instance_valid(d) or not d.locked:
			continue
		var dist := d.global_position.distance_to(pos)
		if dist <= distance and not d.allowed(self):
			closest = d
			distance = dist
	if closest:
		if weapon == "pe_de_cabra":
			_door_option = closest
			return ["E  Arrombar a porta (segure)", _break_door.bind(closest)]
		return ["Porta trancada · Requer pé de cabra", Callable()]
	# bicho morto do lado: carnear (a carne vai para a caixa de isopor)
	if game.get("wildlife") and game.wildlife:
		var dead: Animal = game.wildlife.dead_near(pos, 2.4)
		if dead:
			return ["E  Carnear %s" % dead.display_name.to_lower(), func() -> void:
				var msg: String = game.wildlife.carve(dead, fishing.cooler)
				if msg != "":
					game.hud.toast(msg, "dinheiro")]
	# seu cavalo do lado: escovar
	var hz := _nearest_horse(2.4)
	if hz and hz.owner_kind == "jogador" and hz.mode != Horse.RIDDEN:
		return ["E  Escovar %s" % hz.display_name, func() -> void: _groom(hz)]
	# objetos com uso perto
	var best := {}
	var bd := INF
	var here := {}
	for o: Dictionary in idx.near(pos, 3.0):
		var op: Vector3 = o["pos"]
		if absf(op.y - pos.y) > 1.2:
			continue
		var flat := Vector3(op.x - pos.x, 0.0, op.z - pos.z)
		if flat.length_squared() >= 2.56:
			continue
		# entre dois móveis vizinhos ganha aquele para onde se olha
		var d := flat.length() - 0.55 * fwd.dot(flat.normalized())
		if d < bd:
			# A posição do jogador decide o acesso, inclusive em hotéis e lojas.
			if here.is_empty():
				here = idx.building_at(pos + Vector3.UP * 0.3)
			if not _can_reach_object(idx.building(int(o["building"])), o, here):
				continue
			bd = d
			best = o
	if best.is_empty():
		var pk := _pick_prompt(pos)
		if String(pk[0]) == "" and carrying == null:
			var w := Fishing.find_spot(self)
			if not w.is_empty():
				return ["E  Pescar (%s)" % FishWater.label(String(w["tipo"])), func() -> void: _start_fishing()]
		return pk
	var od: Dictionary = DB.objects.get(best["def"], {})
	var nome: String = od.get("nome", best["def"])
	var mine: bool = int(best["building"]) == int(game.sim.player_home.get("bid", -2)) and best["unit"] == game.sim.player_home.get("unit", "")
	var cont: String = best.get("container", "")
	var tags: Array = best["tags"]
	if "guarda_roupa" in tags and game.get("closet"):
		var building := idx.building(int(best["building"]))
		if mine or (building and has_key_for(building, String(best["unit"]))):
			return ["E  Trocar de roupa", game.open_closet]
	if mine and game.get("household"):
		var kitchen: Array = game.household.kitchen_prompt(tags)
		if not kitchen.is_empty():
			return kitchen
	if armed and ("caixa" in tags) and _worker_at(best):
		return ["E  Anunciar assalto ao caixa", func() -> void: _rob_register(best)]
	if fishing and not fishing.cooler.is_empty() and _buys_fish(tags) and _worker_at(best):
		return ["E  Vender os peixes (R$ %d)" % fishing.cooler_value(), func() -> void: _sell_fish()]
	# hospital, hotel, mercado e delegacia dos prédios de serviço
	var cs := CivicService.prompt(self, best, idx)
	if not cs.is_empty():
		return cs
	# autódromo e zoológico: ingresso, dia de pista, calendário de corridas e mapa do parque
	var vs := VenueService.prompt(self, best, idx)
	if not vs.is_empty():
		return vs
	# rodoviária e aeroporto: passagem, check-in, raio-x, painel e portão de embarque
	var ts := TerminalService.prompt(self, best, idx)
	if not ts.is_empty():
		return ts
	# prédio de escritórios: elevador, portaria, quadro de empresas e recepção da empresa
	var os_ := OfficeService.prompt(self, best, idx)
	if not os_.is_empty():
		return os_
	# comércio de bairro do mapa: padaria, bar, oficina, banco, salão…
	var bs := BusinessService.prompt(self, best, idx)
	if not bs.is_empty():
		return bs
	if ("caixa" in tags or "balcao_padaria" in tags or "balcao_quiosque" in tags or "balcao_bar" in tags) and _worker_at(best):
		return ["E  Comprar (%s)" % _shop_item(best)["nome"], func() -> void: _buy(best)]
	if cont != "" and not best.get("looted", false):
		return ["E  Revirar %s" % nome.to_lower(), func() -> void: _loot(best, mine)]
	var si := idx.free_slot(best)
	if si >= 0:
		var s: Dictionary = best["slots"][si]
		var verb := "Usar"
		match String(s["pose"]):
			"deitado":
				var unit := String(best["unit"])
				var rented := unit.begins_with("quarto_") and CivicService.has_key(idx.building(int(best["building"])), unit)
				verb = "Dormir" if mine or rented else "Deitar"
			"sentado", "sentado_mesa", "sentado_alto", "reclinado":
				verb = "Sentar"
			"banho":
				verb = "Tomar banho"
		return ["E  %s · %s" % [verb, nome.to_lower()], func() -> void: _use(best, si, verb == "Dormir")]
	return _pick_prompt(pos)


func _can_reach_object(b: Building, obj: Dictionary, here: Dictionary) -> bool:
	if b == null:
		return not here["inside"]
	var room: Dictionary = b.rooms.get("%d:%s" % [obj["floor"], obj["room"]], {})
	if room.get("externo", false):
		return not here["inside"]
	return here["building"] == b and here["inside"] and here["floor"] == obj["floor"] \
			and here["unit"] == obj["unit"] and here["room"] == obj["room"]


func _pick_prompt(pos: Vector3) -> Array:
	if carrying:
		return ["Clique  Arremessar     E  Largar", Callable()]
	var fwd := _attention()
	var xf := Transform3D(Basis.IDENTITY, pos + fwd * 0.6 + Vector3(0, 0.6, 0))
	var best: PhysProp = null
	var bd := INF
	for p: PhysProp in PhysProp.overlapping(get_world_3d(), xf, Vector3(0.9, 0.8, 0.9)):
		var to := p.global_position - pos
		if to.length_squared() >= 2.56:
			continue
		to.y = 0.0
		var d := to.length() - 0.55 * fwd.dot(to.normalized())
		if p.pickable and d < bd and p != carrying:
			if not game.npcs.can_see(p.global_position):
				continue
			bd = d
			best = p
	if best == null:
		return ["", Callable()]
	if best.mass > carry_limit():
		return ["Pesado demais  ·  %.1f kg  ·  Limite %.1f kg" % [best.mass, carry_limit()], Callable()]
	return ["E  Pegar %s" % best.display_name().to_lower(), func() -> void: _pick(best)]


func _worker_at(o: Dictionary) -> bool:
	for s: Dictionary in o["slots"]:
		if s["role"] == "funcionario" and int(s["user"]) >= 0:
			# o funcionário pode ser morador do mapa gerado (HomeLife): ids a partir de RegionSim.ID0
			var p: Person = game.life.find(int(s["user"])) if game.get("life") else game.sim.people[int(s["user"])]
			return p != null and p.state == Person.ACT and p.alive()
	return false


func _shop_item(o: Dictionary) -> Dictionary:
	var tags: Array = o["tags"]
	var iid := "coxinha"
	if "balcao_padaria" in tags:
		iid = "pao_frances" if Clock.hour_f() < 11.0 else "coxinha"
	elif "balcao_quiosque" in tags:
		iid = "agua_coco"
	elif "balcao_bar" in tags:
		iid = "cerveja"
	elif "caixa" in tags:
		iid = "marmita"
	return DB.items.get(iid, {"nome": "Lanche", "preco": 5})


func _buy(o: Dictionary) -> void:
	var it := _shop_item(o)
	var price := int(it.get("preco", 5))
	if Game.money < price:
		game.hud.toast("Dinheiro insuficiente", "info")
		return
	Game.add_money(-price)
	if DB.items.has(it.get("id", "")):
		bag.append(String(it.id))
	game.hud.toast("Comprou %s  −R$ %d" % [it.get("nome", "?"), price], "dinheiro")


func _loot(o: Dictionary, mine: bool) -> void:
	var table: Array = DB.loot.get(o.get("container", ""), [])
	o["looted"] = true
	var got: Array = []
	var cash := 0
	for e: Array in table:
		if e[0] == "dinheiro":
			cash += game.rng.randi_range(int(e[1]), int(e[2]))
		elif game.rng.randf() < float(e[1]):
			bag.append(e[0])
			got.append((DB.items.get(e[0], {}) as Dictionary).get("nome", e[0]))
	if cash > 0:
		Game.add_money(cash)
		got.push_front("R$ %d" % cash)
	anim.play_action("mexer")
	game.hud.toast("Achou: " + (", ".join(got) if not got.is_empty() else "nada"), "dinheiro")
	if not mine:
		game.crime.commit("furto", global_position)


func _talk(p: Person) -> void:
	if game.get("consequences") and game.consequences.talk(p):
		return
	var lines := "cumprimento_noite" if Clock.hour_f() > 19.0 or Clock.hour_f() < 5.0 else "cumprimento"
	if p.fear > 0.4 or p.relation_to(-1) == "inimigo":
		lines = "panico"
	p.say(game.sim._line(lines), 4.0)
	p.yaw = atan2(global_position.x - p.pos.x, global_position.z - p.pos.z)
	if not p.rel.has(-1):
		p.rel[-1] = {"tipo": "conhecido", "afeto": 0.1}
	else:
		p.rel[-1]["afeto"] = minf(float(p.rel[-1]["afeto"]) + 0.05, 1.0)
	anim.set_pose("em_pe_falando", 0.2)


func _rob_person(p: Person) -> void:
	var take := clampi(p.money, 0, 2000)
	p.money -= take
	Game.add_money(take)
	p.rel[-1] = {"tipo": "inimigo", "afeto": -1.0}
	p.say(game.sim._line("assaltado"), 3.5)
	game.hud.toast("Assalto: +R$ %d" % take, "dinheiro")
	game.crime.commit("assalto", global_position, p.id)
	game.sim.flee(p, global_position)


func _rob_register(o: Dictionary) -> void:
	var cash: int = game.rng.randi_range(180, 900)
	Game.add_money(cash)
	o["looted"] = true
	game.hud.toast("O caixa entregou R$ %d" % cash, "dinheiro")
	game.crime.commit("assalto", global_position)
	game.sim.scare(global_position, 14.0, "assalto", true)


func _break_door(d: Door) -> void:
	d.break_open()
	game.camera.shake = 0.3
	var b: Building = d.building
	var home := b != null and (b.kind == "residencia" or b.kind == "apartamentos")
	game.crime.commit("arrombamento" if not home else "invasao", global_position)
	game.sim.scare(global_position, 12.0, "arrombamento", true)
	if home and game.get("consequences"):
		game.consequences.break_in(d)


func _use(o: Dictionary, si: int, sleep: bool) -> void:
	var s: Dictionary = o["slots"][si]
	s["user"] = -2
	_use_obj = o["uid"]
	_use_slot = si
	global_position = s["use"]
	rotation.y = float(s["yaw"])
	velocity = Vector3.ZERO
	mode = SLEEP if sleep else USE
	anim.seat_h = float(s.get("seat", 0.46))
	anim.lie_h = float(s.get("seat", 0.58))
	anim.set_pose("dormir" if sleep else String(s["pose"]), 0.3)
	_collide(false)
	if sleep:
		Clock.boost = 45.0
		game.hud.toast("Dormindo… (E para acordar)", "info")


## Sentado, levanta e sai andando; das outras posições sai direto.
func _get_up() -> void:
	if _seat_exit:
		return
	var slot: Dictionary = game.city.index.objects[_use_obj]["slots"][_use_slot] if _use_obj >= 0 else {}
	if not slot.is_empty() and anim.pose in HumanAnimator.SEATS and SeatExit.fits(global_position, slot["approach"]):
		_seat_exit = SeatExit.new(anim, global_position, rotation.y, slot["approach"])
	else:
		_stop_use()


func _stop_use() -> void:
	_seat_exit = null
	if _use_obj >= 0:
		var o: Dictionary = game.city.index.objects[_use_obj]
		var s: Dictionary = o["slots"][_use_slot]
		s["user"] = -1
		global_position = s["approach"] + Vector3(0, 0.05, 0)
	_use_obj = -1
	Clock.boost = 1.0
	mode = FOOT
	_collide(true)


func wake_if_morning() -> void:
	if mode == SLEEP and Clock.hour_f() > 6.9 and Clock.hour_f() < 8.0:
		_stop_use()
		game.hud.toast("Bom dia! %s" % Clock.long_label(), "info")


# ------------------------------------------------------------------ veículos

## Mede até a porta do lado em que a pessoa está, com passagem até a maçaneta.
func _door_distance(v: Vehicle) -> float:
	var local := v.to_local(global_position)
	if absf(local.x) < v.width * 0.42 or absf(local.y) > 0.65 or not v.can_board():
		return INF
	var door := Vector3(signf(local.x) * v.width * 0.5, 0, v.parts.exit_left.z)
	var d := local.distance_to(door)
	if d > 1.4:
		return INF
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP,
		v.to_global(door) + Vector3.UP, collision_mask, [get_rid(), v.get_rid()])
	return d if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else INF


## Confere chão, passagem e espaço para a cápsula inteira antes de soltar o jogador.
func _car_exit(v: Vehicle, passenger := false) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _walk_shape
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	for side: float in ([-1.0, 1.0] if passenger else [1.0, -1.0]):
		var door := v.parts.exit_left
		door.x *= side
		var point := v.to_global(door)
		var floor_ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.55,
			point + Vector3.DOWN * 0.85, 1, [v.get_rid(), get_rid()])
		var ground := space.intersect_ray(floor_ray)
		if ground.is_empty() or ground.normal.y < cos(floor_max_angle):
			continue
		var feet: Vector3 = ground.position + Vector3.UP * 0.06
		var start := v.to_global(Vector3(side * v.width * 0.45, 0.9, door.z))
		var path := PhysicsRayQueryParameters3D.create(start, feet + Vector3.UP * 0.9,
			collision_mask, [get_rid(), v.get_rid()])
		if not space.intersect_ray(path).is_empty():
			continue
		query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (_walk_shape.height * 0.5))
		if space.intersect_shape(query, 1).is_empty():
			return feet
	return Vector3.INF


func _nearest_vehicle(r: float, rideable := false) -> Vehicle:
	var best: Vehicle = null
	var bd := r
	for v: Vehicle in game.all_vehicles():
		if v == board or rideable and not v.is_light():
			continue
		var d := v.global_position.distance_to(global_position) - v.width * 0.5
		if v.def.get("classe") == "carro":
			if d > r:
				continue
			d = _door_distance(v)
		if d < bd:
			bd = d
			best = v
	return best


func _passenger_seat(v: Vehicle) -> int:
	for i in v.parts.seats.size():
		var seat: Dictionary = v.parts.seats[i]
		if seat.papel == "passageiro" and (seat.p as Vector3).x < 0.0:
			return i
	return v.parts.seats.size() - 1


func _start_access(v: Vehicle, feet: Vector3, entering: bool, taxi := false) -> void:
	var index := _passenger_seat(v) if taxi else 0
	_access = MotoAccess.new(v, feet, rotation.y, entering, _firearm()) if v.def.get("classe") == "moto" else CarAccess.new(v, feet, rotation.y, entering, taxi, index, _firearm())
	if not _riding:
		_body_rest = body.transform
	mode = BOARDING
	velocity = Vector3.ZERO
	_speed = 0.0
	aim = false
	anim.aiming = false
	anim.action = ""
	fighter.cancel()
	if binoculars:
		binoculars = false
		binoculars_changed.emit(false)
	if held:
		held.visible = _access.method == CarAccess.RENDER
	body.visible = true
	_collide(false)
	_update_prompt()
	_prompt_delay = 0.0
	if taxi and not entering:
		taxi_menu.emit(false, [])


func _clear_access() -> void:
	_access.clear()
	_access = null
	_riding = false
	body.transform = _body_rest
	if held:
		held.visible = true


func _cancel_access() -> void:
	if not _access:
		return
	global_position = _access.outside
	_clear_access()
	mode = DRIVE if is_instance_valid(vehicle) else (TAXI if is_instance_valid(_taxi) else FOOT)
	if mode == FOOT:
		_collide(true)
		anim.set_pose("em_pe", 0.15)
		game.camera.set_target(self)


func _access_tick(delta: float) -> void:
	var seq := _access
	if not is_instance_valid(seq.car) or seq.car.is_queued_for_deletion():
		_cancel_access()
		return
	if not seq.step(self, delta):
		return
	if not seq.entering:
		# Um pedestre pode ter chegado à porta enquanto o jogador descia.
		var safe := seq.outside if seq is MotoAccess else _car_exit(seq.car, seq.side < 0.0)
		if not safe.is_finite() or safe.distance_to(seq.outside) > 0.45:
			game.hud.toast("A passagem ficou bloqueada. Tente sair de novo.", "info")
			_clear_access()
			mode = TAXI if seq.taxi else DRIVE
			global_position = seq.car.global_position
			_ride_body()
			if seq.taxi and _taxi_dest == Vector3.ZERO:
				taxi_menu.emit(true, _taxi_options)
			return
		seq.outside = safe
	_clear_access()
	if seq.entering:
		if seq.taxi:
			_board_taxi(seq.car)
		else:
			_take_vehicle(seq.car)
		global_position = seq.car.global_position
		_ride_body()
	elif seq.taxi:
		_finish_taxi_leave(seq.outside)
	else:
		_finish_exit(seq.outside)
	if mode == FOOT:
		anim.set_pose("em_pe", 0.12)


func _try_enter_vehicle() -> void:
	if mode != FOOT:
		return
	var v := _nearest_vehicle(3.2, board != null)
	if v == null:
		return
	if carrying:
		_drop()
	if v.is_light() and not _pay_rental(v):
		return
	if v.is_board():
		_take_board(v)
		return
	if board:
		_drop_board()
	if v.is_light() and v.locked:
		# bicicleta presa no cadeado / skate de alguém: levar é furto
		game.crime.commit("furto", v.global_position)
		game.hud.toast("Cadeado cortado. Você levou a %s." % String(v.def.get("nome", "bicicleta")).to_lower() if v.def.get("classe", "") == "bicicleta" else "Você pegou o skate de alguém.", "crime")
		v.locked = false
	var taxi: bool = v.is_taxi and v.mode == Vehicle.AI and _cab_desk(v) != null
	if v.def.get("classe") == "carro" and not v.def.get("cockpit", false) and not v.parts.seats.is_empty():
		if v.mode == Vehicle.AI and (v.to_local(global_position).x > 0.0) == taxi:
			game.hud.toast("Entre pelo lado do passageiro." if taxi else "Vá até a porta do motorista.", "info")
			return
		_start_access(v, global_position, true, taxi)
		return
	if v.def.get("classe") == "moto" and v.parts.seats[0].has("moto"):
		_start_access(v, global_position, true)
		return
	if taxi:
		_board_taxi(v)
		return
	_take_vehicle(v)


func _take_vehicle(v: Vehicle) -> void:
	if v.mode == Vehicle.AI:
		# tira o motorista e leva o carro
		game.traffic.release(v)
		if v not in game.loose_vehicles:
			game.loose_vehicles.append(v)
		game.crime.commit("roubo_veiculo", v.global_position)
		game.hud.toast("Você tomou o carro do motorista!", "crime")
	elif v.locked:
		game.crime.commit("roubo_veiculo", v.global_position)
		game.hud.toast("Você forçou a porta e levou o veículo.", "crime")
		v.locked = false
	vehicle = v
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	v.set_lights(game.is_night())
	if not v.crashed.is_connected(_on_crash):
		v.crashed.connect(_on_crash)
	if not v.pushed_person.is_connected(_on_push_person):
		v.pushed_person.connect(_on_push_person)
	mode = DRIVE
	body.visible = false
	_collide(false)
	game.camera.set_target(v)
	if v.ride:
		v.parts.root.rotation = Vector3.ZERO
		v.ride.set("stamina", swim.stamina)


func _exit_vehicle(force := false) -> void:
	if mode == BOARDING:
		if not force:
			return
		_cancel_access()
		if mode != DRIVE:
			return
	var out := global_position + Vector3(2.0, 0, 0)
	if is_instance_valid(vehicle):
		out = vehicle.exit_point() + Vector3.UP * 0.3
		if vehicle.def.get("classe") == "carro":
			if not force and not vehicle.can_board():
				game.hud.toast("Reduza a velocidade para sair.", "info")
				return
			var safe := _car_exit(vehicle)
			if safe.is_finite():
				out = safe
				if not force and not vehicle.def.get("cockpit", false) and not vehicle.parts.seats.is_empty():
					_start_access(vehicle, out, false)
					return
			elif not force:
				game.hud.toast("Portas bloqueadas. Estacione em outro lugar.", "info")
				return
		elif vehicle.def.get("classe") == "moto" and not force and vehicle.parts.seats[0].has("moto"):
			if not vehicle.can_board():
				game.hud.toast("Reduza a velocidade para descer.", "info")
				return
			_start_access(vehicle, out, false)
			return
	_finish_exit(out)


func _finish_exit(out: Vector3) -> void:
	if is_instance_valid(vehicle):
		vehicle.set_mode(Vehicle.PARKED)
		vehicle.velocity = Vector3.ZERO
		vehicle.speed = 0.0
		vehicle.driver_id = -1
		vehicle.locked = false
		if vehicle.ride:
			vehicle.set_brake(false)
			vehicle.parts.root.rotation.z = -0.25 if vehicle.ride is BikeRide else 0.0
	vehicle = null
	mode = FOOT
	body.visible = true
	_collide(true)
	global_position = out
	game.camera.set_target(self)


func _on_crash(impact: float, other: Object) -> void:
	game.camera.shake = clampf(impact * 0.05, 0.1, 0.8)
	if other is NpcBody:
		var nb := other as NpcBody
		if nb.person.alive() and ActionGate.allows("atropelamento", self, nb.person):
			var kg := 70.0
			nb.hit(impact * 9.0, global_position, "atropelamento", vehicle.velocity * kg * 0.55 + Vector3.UP * impact * kg * 0.25 if vehicle else Vector3.ZERO)
			game.crime.commit("homicidio" if not nb.person.alive() else "atropelamento", nb.global_position, nb.person.id)


## Derrubou alguém empurrando devagar com o carro: é agressão (não atropelamento).
func _on_push_person(nb: Node, fell: bool) -> void:
	if fell and mode == DRIVE and nb is NpcBody:
		game.crime.commit("agressao", (nb as NpcBody).global_position, (nb as NpcBody).person.id)


# ------------------------------------------------------------------ táxi

## Quem comanda este táxi: o trânsito da área inicial ou o das ruas do estado. Nulo se está ocupado.
func _cab_desk(t: Vehicle) -> Node:
	if game.traffic.car_of(t) != null:
		return game.traffic
	var rt: RegionTraffic = game.region_traffic
	return rt.service if rt and rt.service.boardable(t) else null


func _call_taxi() -> void:
	var t: Vehicle
	var out: bool = game.region_traffic != null and game.costa != null and not game.costa.in_handmade_slice(global_position)
	if out:
		t = game.region_traffic.service.nearest_taxi(global_position)
	else:
		t = game.traffic.nearest_taxi(global_position, 400.0)
	if t == null:
		game.hud.toast("Nenhum táxi livre por perto.", "info")
		return
	if _cab_desk(t).call_taxi(t, global_position):
		_taxi = t
		anim.play_action("aceno")
		game.hud.toast("Táxi a caminho. Espere na calçada.", "info")
		game.hud.mark_taxi(t)
	else:
		game.hud.toast("O táxi não acha caminho até aqui.", "info")


func on_taxi_arrived(t: Vehicle) -> void:
	if t != _taxi:
		return
	if mode == TAXI and _taxi_dest != Vector3.ZERO:
		_taxi_finish()
	elif mode == FOOT:
		game.hud.toast("Seu táxi chegou! F para entrar.", "info")


func _board_taxi(t: Vehicle) -> void:
	_taxi = t
	_cab_desk(t).hold_taxi(t)
	mode = TAXI
	_taxi_dest = Vector3.ZERO
	_taxi_start = t.global_position
	body.visible = false
	_collide(false)
	game.camera.set_target(t)
	_taxi_options = game.destinations()
	_taxi_pick = 0
	taxi_menu.emit(true, _taxi_options)


func _taxi_go(opt: Dictionary) -> void:
	_taxi_dest = opt["pos"]
	var desk := _cab_desk(_taxi)
	if desk == null or not desk.send_taxi_to(_taxi, _taxi_dest):
		game.hud.toast("O taxista não sabe chegar lá.", "info")
		_taxi_dest = Vector3.ZERO
		return
	taxi_menu.emit(false, [])
	game.hud.toast("Para %s. Espaço pula a viagem." % opt["nome"], "info")


func _fare() -> int:
	return 6 + int(_taxi_start.distance_to(_taxi.global_position) * 0.035)


func _taxi_finish() -> void:
	_arrival_fare = _fare()
	_taxi_leave()


func _taxi_skip() -> void:
	var d := _taxi.global_position.distance_to(_taxi_dest)
	Clock.advance(d / 9.0 / 60.0 * 8.0 + 3.0)
	var fare := 6 + int((_taxi_start.distance_to(_taxi_dest)) * 0.035)
	Game.add_money(-mini(fare, Game.money))
	game.hud.toast("Corrida: R$ %d" % fare, "dinheiro")
	_arrival_fare = 0
	if _cab_desk(_taxi):
		_cab_desk(_taxi).free_taxi(_taxi)
	mode = FOOT
	body.visible = true
	_collide(true)
	if game.costa and not game.costa.in_handmade_slice(_taxi_dest):
		game.teleport_player(Vector2(_taxi_dest.x, _taxi_dest.z))
	else:
		global_position = game.sidewalk_near(_taxi_dest)
	game.camera.set_target(self)
	game.camera._apply(true)
	_taxi = null
	_taxi_dest = Vector3.ZERO


func _taxi_leave() -> void:
	if mode != TAXI:
		return
	if is_instance_valid(_taxi):
		if not _taxi.can_board():
			game.hud.toast("Espere o táxi parar.", "info")
			return
		var safe := _car_exit(_taxi, true)
		if not safe.is_finite():
			game.hud.toast("As duas portas estão bloqueadas.", "info")
			return
		if _taxi.def.get("classe") == "carro" and not _taxi.parts.seats.is_empty():
			_start_access(_taxi, safe, false, true)
			return
		global_position = safe
	_finish_taxi_leave(global_position)


func _finish_taxi_leave(feet: Vector3) -> void:
	if is_instance_valid(_taxi) and _cab_desk(_taxi):
		_cab_desk(_taxi).free_taxi(_taxi)
	global_position = feet
	if _arrival_fare > 0:
		Game.add_money(-mini(_arrival_fare, Game.money))
		game.hud.toast("Corrida: R$ %d" % _arrival_fare, "dinheiro")
		_arrival_fare = 0
	taxi_menu.emit(false, [])
	mode = FOOT
	body.visible = true
	_collide(true)
	game.camera.set_target(self)
	_taxi = null
	_taxi_dest = Vector3.ZERO


# ------------------------------------------------------------------ bicicleta, skate e prancha

func _vehicle_prompt(v: Vehicle) -> String:
	if v.is_taxi and v.mode == Vehicle.AI and _cab_desk(v):
		return "Pegar o táxi" if v.to_local(global_position).x < 0.0 else "Táxi · use a porta do passageiro"
	if v.is_light():
		var price := int(v.get_meta("aluguel", 0))
		var nm := String(v.def.get("nome", "")).to_lower()
		if price > 0:
			return "%s %s (R$ %d)" % ["Alugar a" if v.is_board() or v.def.get("classe", "") == "bicicleta" else "Alugar o", nm, price]
		if v.is_board():
			return "Pegar a prancha" if not v.locked else "Levar a prancha de alguém"
		if v.locked:
			return "Cortar o cadeado e levar" if v.def.get("classe", "") == "bicicleta" else "Levar o skate de alguém"
		return "Subir na " + nm if v.def.get("classe", "") == "bicicleta" else "Subir no " + nm
	if v.mode == Vehicle.AI:
		if v.def.get("classe") == "carro" and v.to_local(global_position).x < 0.0:
			return "Use a porta do motorista"
		return "Tomar o veículo do motorista"
	return "Entrar no veículo" if not v.locked else "Roubar o veículo"


## Aluguel (bicicleta compartilhada, barraca de pranchas): paga ao pegar; depois é do jogador
## até ele largar.
func _pay_rental(v: Vehicle) -> bool:
	var price := int(v.get_meta("aluguel", 0))
	if price <= 0:
		return true
	if Game.money < price:
		game.hud.toast("Sem dinheiro: o aluguel custa R$ %d." % price, "crime")
		return false
	Game.add_money(-price)
	v.remove_meta("aluguel")
	v.locked = false
	game.hud.toast("%s alugada: R$ %d." % [String(v.def.get("nome", "")), price] if v.is_board() or v.def.get("classe", "") == "bicicleta" else "Alugado: R$ %d." % price, "info")
	return true


func _take_board(v: Vehicle) -> void:
	if board:
		_drop_board()
	if v.locked:
		game.crime.commit("furto", v.global_position)
		game.hud.toast("Você levou a prancha de alguém.", "crime")
		v.locked = false
	board = v
	v.set_mode(Vehicle.PARKED)
	v.driver_id = -2
	game.hud.toast("%s debaixo do braço. Entre no mar para remar." % String(v.def.get("nome", "Prancha")), "info")


func _drop_board() -> void:
	if board == null:
		return
	var b := board
	board = null
	b.driver_id = -1
	var at := global_position + global_transform.basis.x * 0.6
	var gy := at.y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, -3.0, 0), 1)
	var hit := space.intersect_ray(q)
	if hit:
		gy = (hit["position"] as Vector3).y
	b.global_transform = Transform3D(Basis(Vector3.UP, rotation.y + PI * 0.5), Vector3(at.x, gy, at.z))


## Prancha debaixo do braço direito, em pé ao lado do corpo, acompanhando o passo.
func _board_tick() -> void:
	if board == null or not is_instance_valid(board):
		board = null
		return
	var L := float(board.def.get("comp", 1.8))
	var side := -global_transform.basis.x
	var f := global_transform.basis.z
	var hand := global_position + side * 0.3 + Vector3(0, 0.95, 0)
	# deitada de lado (borda para baixo), bico para a frente
	var bz := (f + Vector3(0, 0.25, 0)).normalized()
	var by := side
	var bx := by.cross(bz).normalized()
	board.global_transform = Transform3D(Basis(bx, by, bz), hand - by * 0.04 - bz * L * 0.05)


func _board_water_ok() -> bool:
	if Ocean.current == null or not (Water.at(global_position.x, global_position.z) is Ocean):
		return false
	return Ocean.current.water_depth_at(global_position.x, global_position.z) > float(DB.rides.get("surf", {}).get("entra_m", 0.6))


func _start_surf() -> void:
	mode = SURF
	binoculars = false
	_crouch = false
	surf.start(board, global_position, rotation.y)
	surf.stamina = swim.stamina
	surf.breath = swim.breath
	_collide(false)
	swim.state = Swimmer.SWIM


func _surf_tick(delta: float) -> void:
	if board == null or not is_instance_valid(board):
		_leave_surf()
		return
	var cam: CameraRig = game.camera
	var inp := Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras")
	var wish := cam.right_flat() * inp.x - cam.forward_flat() * inp.y
	var turn := Input.get_action_strength("mover_esq") - Input.get_action_strength("mover_dir")
	var fwd := Input.get_action_strength("mover_frente") - Input.get_action_strength("mover_tras")
	fwd = clampf(fwd + Input.get_action_strength("acelerar") - Input.get_action_strength("frear"), -1.0, 1.0)
	surf.step(delta, wish, turn, fwd, _jump_q, _run_held(), Input.is_action_pressed("agachar"))
	swim.stamina = surf.stamina
	swim.breath = surf.breath
	swim.wet = 1.0
	swim.wet_h = 2.0
	var xf := surf.rider_xform()
	global_position = Vector3(surf.pos.x, xf.origin.y, surf.pos.z)
	rotation.y = surf.heading
	body.global_transform = xf
	anim.ride_lean = rad_to_deg(surf.lean)
	anim.ride_crouch = surf.crouch
	anim.push_phase = surf.push_phase
	anim.set_pose(surf.rider_pose(), 0.3 if surf.state != SurfRide.STAND else 0.22)
	_speed = surf.vel.length()
	match surf.event:
		"dropou":
			game.hud.toast("Dropou!", "missao")
		"sem_onda":
			game.hud.toast("Levantou sem onda: a rabeta afundou.", "info")
		"atrasou":
			game.hud.toast("Atrasou: a onda passou por baixo. Reme mais forte antes de levantar.", "info")
		"de_lado":
			game.hud.toast("Prancha de lado: aponte para a praia para dropar.", "info")
		"vaca", "fechou", "borda":
			game.camera.shake = 0.5
			game.hud.toast({"vaca": "Vaca! O bico enterrou.", "fechou": "A onda fechou em cima de você.", "borda": "A borda pegou na curva."}[surf.event], "crime")
	if surf.last_score >= 0.0:
		if surf.last_score > 0.0:
			game.hud.toast("Nota da onda: %.1f" % surf.last_score, "missao")
		surf.last_score = -1.0
	if surf.breath <= 0.0 and surf.state == SurfRide.WIPEOUT:
		health -= 6.0 * delta
		_hurt_t = 0.0
		if health <= 0.0:
			game.on_player_down("afogado")
	if surf.done:
		_leave_surf()


func _leave_surf() -> void:
	mode = FOOT
	_collide(true)
	body.transform = _body_rest if _riding else body.transform
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	var p := surf.pos
	var gy := p.y
	if Ocean.current:
		gy = maxf(Ocean.current.bed_at(p.x, p.z), gy - 1.2)
	global_position = Vector3(p.x, gy + 0.05, p.z)
	velocity = Vector3.ZERO
	anim.set_pose("em_pe", 0.3)


## Bicicleta ou skate: entrada, fôlego, manobras e queda.
func _ride_drive(delta: float, thr: float, brk: float, st: float) -> void:
	var v := vehicle
	v.ride_jump = _jump_q
	v.ride_sprint = Input.is_action_pressed("correr")
	v.ride.set("stamina", swim.stamina)
	v.drive(delta, thr, brk, st, false)
	swim.stamina = float(v.ride.get("stamina"))
	global_position = v.global_position
	if v.ride is SkateRide:
		var sk := v.ride as SkateRide
		if sk.trick_done != "":
			game.hud.toast(sk.trick_done, "missao")
			sk.trick_done = ""
	var why := String(v.ride.get("fall"))
	if why != "":
		_ride_fall(why, v.global_transform.basis.z * float(v.ride.get("fall_speed")))


const FALL_TEXT := {
	"derrapou": "A roda escorregou na curva.",
	"bateu": "Bateu e voou por cima.",
	"travou": "A rodinha travou no chão fofo.",
	"pedrinha": "Pedrinha na rodinha.",
	"curva": "Curva fechada demais.",
	"tremedeira": "Tremedeira: o shape sacudiu e jogou você.",
	"pouso": "Pousou torto.",
	"equilibrio": "Perdeu o equilíbrio no grind.",
}


## O ciclista/skatista voa para a frente, rola no chão e levanta. A bicicleta tomba; o skate
## segue sozinho.
func _ride_fall(why: String, vel: Vector3) -> void:
	Pad.rumble(0.7, 0.9, 0.35)
	var v := vehicle
	var at := v.seat_world()
	var spd := vel.length()
	v.set_mode(Vehicle.PARKED)
	v.driver_id = -1
	v.locked = false
	v.set_brake(false)
	v.velocity = Vector3.ZERO
	if v.ride is BikeRide:
		v.parts.root.rotation.z = 1.45 if randf() < 0.5 else -1.45
		v.speed = 0.0
	else:
		v.speed = 0.0
		v._coast = vel * 0.55
		v.set_physics_process(true)
	vehicle = null
	mode = FALLEN
	body.visible = true
	_riding = false
	body.transform = _body_rest
	_collide(true)
	game.camera.set_target(self)
	global_position = at + Vector3(0, 0.1, 0)
	velocity = vel * 0.75 + Vector3.UP * minf(spd * 0.35, 3.5)
	if spd > 0.1:
		rotation.y = atan2(vel.x, vel.z)
	_fall_t = 0.0
	_fall_getup = false
	anim.set_pose("caido", 0.18)
	var dmg := clampf((spd - 2.5) * 4.5, 0.0, 70.0)
	if dmg > 0.0:
		hurt(dmg, global_position)
	game.camera.shake = clampf(spd * 0.06, 0.2, 0.8)
	game.hud.toast(FALL_TEXT.get(why, "Caiu."), "crime")


func _fallen_tick(delta: float) -> void:
	_fall_t += delta
	if not _fall_getup:
		if is_on_floor():
			velocity.y = -0.5
			var h := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, 7.5 * delta)
			velocity.x = h.x
			velocity.z = h.z
		else:
			velocity.y -= GRAV * delta
		move_and_slide()
		if _fall_t > 0.8 and Vector2(velocity.x, velocity.z).length() < 0.2 and is_on_floor():
			_fall_getup = true
			_fall_t = 0.0
			_getup_pos = global_position
			anim.set_pose("levantar_costas", 0.25)
		return
	if _fall_t >= HumanAnimator.pose_length("levantar_costas"):
		var off := global_transform.basis.z * HumanAnimator.getup_offset("levantar_costas", anim.H)
		off.y = 0.0
		global_position = _getup_pos + off
		anim.set_pose("em_pe", 0.25)
		anim.shift_root(Vector3(0, 0, HumanAnimator.getup_offset("levantar_costas", anim.H)))
		mode = FOOT


# ------------------------------------------------------------------ cavalos

func _nearest_horse(r: float) -> Horse:
	if game.horses == null:
		return null
	return game.horses.nearest(global_position, r, true)


func _horse_first() -> bool:
	## F monta o cavalo quando ele está mais perto que qualquer veículo.
	var h := _nearest_horse(2.6)
	if h == null:
		return false
	var v := _nearest_vehicle(3.2)
	return v == null or h.global_position.distance_to(global_position) < v.global_position.distance_to(global_position) - v.width * 0.5


func _mount(h: Horse) -> void:
	if h == null or not h.can_mount():
		return
	if carrying:
		_drop()
	binoculars = false
	horse = h
	h.mount(self)
	if not h.threw_rider.is_connected(_on_thrown):
		h.threw_rider.connect(_on_thrown)
	if h.owner_kind != "jogador":
		# cavalo de fazenda: levar é furto de animal (abigeato), se alguém vir
		game.crime.commit("furto_animal", h.global_position)
	mode = RIDE
	_collide(false)
	game.camera.set_target(h)
	game.hud.toast("%s · Shift acelera o andamento, C reduz, Espaço salta." % h.display_name, "info")


func _dismount(thrown := false) -> void:
	var h := horse
	horse = null
	mode = FOOT
	_riding = false
	body.transform = _body_rest
	_collide(true)
	if is_instance_valid(h):
		var side := h.global_transform.basis.x * (1.4 if not thrown else 2.2)
		var out := h.global_position + side
		h.dismount()
		if h.threw_rider.is_connected(_on_thrown):
			h.threw_rider.disconnect(_on_thrown)
		global_position = out + Vector3(0, 0.4, 0)
		rotation.y = h.rotation.y
	game.camera.set_target(self)


func _on_thrown(h: Horse) -> void:
	if h != horse:
		return
	var spd := h.speed
	_dismount(true)
	_thrown_t = 2.6
	health -= float(DB.horses.get("montaria", {}).get("dano_queda", 12.0)) * (1.0 + spd / 6.0)
	Pad.rumble(0.7, 1.0, 0.4)
	_hurt_t = 0.0
	game.camera.shake = 0.4
	game.hud.toast("%s se assustou e derrubou você." % h.display_name, "info")
	if health <= 0.0:
		game.on_player_down("queda do cavalo")


func _ride(delta: float) -> void:
	if not is_instance_valid(horse) or horse.mode == Horse.DEAD:
		_dismount(true)
		return
	var cam: CameraRig = game.camera
	var inp := Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras")
	var wish := cam.right_flat() * inp.x - cam.forward_flat() * inp.y
	horse.ride_input(wish, false)
	global_position = horse.global_position
	rotation.y = horse.rotation.y


func _groom(h: Horse) -> void:
	h.groom()
	_groom_t = 4.0
	rotation.y = atan2(h.global_position.x - global_position.x, h.global_position.z - global_position.z)
	game.hud.toast("Você escovou %s. Vínculo %d%%." % [h.display_name, int(round(h.bond * 100.0))], "info")


# ------------------------------------------------------------------ pesca

func _start_fishing() -> void:
	if carrying:
		_drop()
	binoculars = false
	mode = FISH
	velocity = Vector3.ZERO
	fishing.begin(self)


func _stop_fishing() -> void:
	fishing.end()
	mode = FOOT


func _fish(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAV * delta
	move_and_slide()
	# gira devagar com A/D fora da briga, para mirar o arremesso
	if fishing.state == Fishing.READY or fishing.state == Fishing.CHARGE:
		var turn := Input.get_action_strength("mover_esq") - Input.get_action_strength("mover_dir")
		rotation.y += turn * delta * 1.2
	fishing.tick(delta)
	anim.set_pose("pescar_puxar" if fishing.state == Fishing.FIGHT else "pescar", 0.3)


func _buys_fish(tags: Array) -> bool:
	for t: String in DB.fishing.get("compradores", []):
		if t in tags:
			return true
	return false


func _sell_fish() -> void:
	var n := fishing.cooler.size()
	var v := fishing.sell_all()
	Game.add_money(v)
	game.hud.toast("Vendeu %d peixe(s)  +R$ %d" % [n, v], "dinheiro")


## Sai de carro, táxi, cavalo, prancha, pesca ou de dentro de um móvel antes de um teleporte.
## O mapa chama isto e em seguida coloca o jogador no destino.
func release_for_teleport() -> void:
	traversal.cancel()
	_cancel_access()
	if held:
		held.visible = true
	binoculars = false
	aim = false
	fighter.cancel()
	fighter.pose(anim)
	_thrown_t = 0.0
	_groom_t = 0.0
	if carrying:
		_drop()
	match mode:
		DRIVE:
			_exit_vehicle(true)
		TAXI:
			_force_leave_taxi()
		RIDE:
			_dismount()
		SURF:
			_leave_surf()
		FISH:
			_stop_fishing()
		USE, SLEEP:
			_stop_use()
		FALLEN:
			_fall_t = 0.0
			_fall_getup = false
			mode = FOOT
			anim.set_pose("em_pe", 0.2)
	if mode != FOOT:
		_force_on_foot()
	velocity = Vector3.ZERO
	_riding = false
	if body:
		body.visible = true
		if _body_rest != Transform3D():
			body.transform = _body_rest
		else:
			body.position = Vector3.ZERO
			body.rotation = Vector3.ZERO
	_collide(true)
	if game and game.camera:
		game.camera.set_target(self)


func _force_leave_taxi() -> void:
	if is_instance_valid(_taxi) and game.traffic:
		game.traffic.free_taxi(_taxi)
	taxi_menu.emit(false, [])
	_arrival_fare = 0
	_taxi = null
	_taxi_dest = Vector3.ZERO
	mode = FOOT
	if body:
		body.visible = true
	_collide(true)
	if game.camera:
		game.camera.set_target(self)


func _force_on_foot() -> void:
	if is_instance_valid(vehicle):
		vehicle.set_mode(Vehicle.PARKED)
		vehicle.velocity = Vector3.ZERO
		vehicle.speed = 0.0
		vehicle.driver_id = -1
	vehicle = null
	if is_instance_valid(_taxi) and game.traffic:
		game.traffic.free_taxi(_taxi)
	_taxi = null
	_taxi_dest = Vector3.ZERO
	taxi_menu.emit(false, [])
	if is_instance_valid(horse):
		if horse.threw_rider.is_connected(_on_thrown):
			horse.threw_rider.disconnect(_on_thrown)
		horse.dismount()
	horse = null
	mode = FOOT
