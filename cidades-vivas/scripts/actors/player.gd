class_name Player
extends CharacterBody3D
## O jogador. A pé: anda relativo à câmera (WASD), corre (Shift), anda agachado (C), sobe meio-fio
## e escada; interage (E) com portas, móveis, gavetas, balcões e pessoas; entra, rouba e dirige
## veículos (F); chama táxi (T); espia com binóculo (B); bate, atira, assalta (botões do mouse,
## 1-3 trocam a arma). Dirigindo: W/S acelera e freia/ré, A/D esterça, Espaço freio de mão,
## H buzina, G sirene (viatura). No táxi: escolhe o destino (1-9) e paga a corrida.
## A cavalo (F perto de um cavalo): WASD leva o cavalo para onde aponta, Shift sobe o andamento,
## C desce, Espaço salta, F desmonta; a pé, H assobia para o seu cavalo e E escova. Pescando (E na
## beira da água): clique arremessa, fisga e recolhe; 1-4 troca a isca; E para de pescar.

signal prompt_changed(text: String)
signal binoculars_changed(on: bool)
signal taxi_menu(open: bool, options: Array)

enum { FOOT, DRIVE, TAXI, USE, SLEEP, RIDE, FISH }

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
var weapon := "punhos"
var weapons: Array = ["punhos", "pe_de_cabra", "pistola"]
var ammo := 48
var binoculars := false
var aim := false
var aim_point := Vector3.ZERO
var prompt := ""
var _act: Callable
var _cool := 0.0
var _use_obj := -1
var _use_slot := -1
var _taxi: Vehicle
var _taxi_dest := Vector3.ZERO
var _taxi_start := Vector3.ZERO
var _taxi_options: Array = []
var _break_t := 0.0
var _speed := 0.0
var _crouch := false
var _footstep_noise := 0.0
var bag: Array = []               # itens de valor no bolso
var _hurt_t := 99.0
var age := 31                     # o protagonista é sempre adulto (ActionGate)
var swim := Swimmer.new()         # água: andar no raso, nadar, correnteza, afogar
var carrying: PhysProp            # objeto na mão (pegar com E, arremessar com o botão de ataque)
const CARRY_MAX_KG := 30.0
const THROW_SPEED := 13.0
var contact := FootContact.new()  # empurrar de propósito, debruçar, encostar
var horse: Horse                  # montado neste cavalo (modo RIDE)
var fishing: Fishing              # vara, linha, boia e caixa de isopor (modo FISH)
var _fall_t := 0.0                # caído no chão (derrubado do cavalo)
var _groom_t := 0.0


func is_player_actor() -> bool:
	return true


func setup(g: Node, lk: Dictionary) -> void:
	age = maxi(int(lk.get("idade", 31)), ActionGate.ADULT_MIN)
	game = g
	looks = lk
	name = "Jogador"
	collision_layer = LAYER_ACTOR
	collision_mask = 1 | 2 | 4 | 8 | 32 | PhysProp.LAYER_PROP   # não atravessa gente nem objeto solto
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = float(lk.get("altura", 1.75))
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	body = HumanBuilder.instantiate(lk)
	add_child(body)
	anim = HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 1)
	fishing = Fishing.new()
	g.world.add_child(fishing)


func _collide(on: bool) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


func has_key_for(building: Node, unit: String) -> bool:
	var b := building as Building
	if b == null:
		return false
	var home: Dictionary = game.sim.player_home
	return b.bid == int(home.get("bid", -2)) and (unit == home.get("unit", "") or unit == "" or unit == "comum")


# ------------------------------------------------------------------ quadro a quadro

func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_hurt_t += delta
	swim.dry(self, delta)
	if _hurt_t > 6.0 and health < 100.0:
		health = minf(health + delta * 4.0, 100.0)
	match mode:
		FOOT:
			_foot(delta)
		DRIVE:
			_drive(delta)
		TAXI:
			global_position = _taxi.global_position
		RIDE:
			_ride(delta)
		FISH:
			_fish(delta)
		USE, SLEEP:
			pass
	_ride_body()
	_update_prompt()
	anim.update(delta)


var _body_rest: Transform3D
var _riding := false


func _ride_body() -> void:
	## Dirigindo ou de táxi, o protagonista aparece no banco (vidro de verdade: dá para ver).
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
		return
	if not _riding:
		_riding = true
		_body_rest = body.transform
	var seats: Array = v.parts.seats
	var si := 0
	if mode == TAXI:
		# de táxi vai atrás, do lado do passageiro
		si = seats.size() - 1
		for i in seats.size():
			if String(seats[i]["papel"]) == "passageiro" and (seats[i]["p"] as Vector3).x < 0.0 and i > 1:
				si = i
				break
	var st: Dictionary = seats[si]
	body.visible = true
	body.global_transform = v.parts.root.global_transform * Transform3D(Basis(Vector3.UP, float(st.get("yaw", 0.0))), st["p"])
	if float(st.get("h", 0.0)) > 0.0:
		anim.seat_h = float(st["h"])
	anim.set_pose("dirigir" if mode == DRIVE else String(st.get("pose", "sentado")), 0.25)


func _foot(delta: float) -> void:
	if _fall_t > 0.0:
		# derrubado: fica no chão um instante e levanta
		_fall_t -= delta
		velocity = Vector3(0, -2.0, 0)
		move_and_slide()
		anim.set_pose("caido" if _fall_t > 1.6 else "levantar_costas", 0.2)
		return
	_groom_t = maxf(_groom_t - delta, 0.0)
	if _groom_t > 0.0:
		anim.set_pose("escovar", 0.25)
		return
	var cam: CameraRig = game.camera
	var inp := Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras")
	var wish := cam.right_flat() * inp.x - cam.forward_flat() * inp.y
	_crouch = Input.is_action_pressed("agachar")
	var spd := (SNEAK if _crouch else (RUN if Input.is_action_pressed("correr") else WALK)) * _ground_walk(delta)
	if binoculars:
		spd = 0.0
	var hv := wish * spd
	var water := swim.update(self, wish, Input.is_action_pressed("correr"), delta)
	if water["swim"]:
		_swim_frame(wish, water, delta)
		return
	hv = hv * float(water["slow"]) + (water["push"] as Vector3)
	velocity.x = move_toward(velocity.x, hv.x, delta * 18.0)
	velocity.z = move_toward(velocity.z, hv.z, delta * 18.0)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAV * delta
	var vel_before := velocity
	move_and_slide()
	_bump(vel_before)
	_carry_tick()
	# sobe meio-fio e degrau baixo
	if is_on_wall() and wish.length() > 0.1:
		var up := Vector3(0, 0.34, 0)
		if not test_move(global_transform, up):
			var t2 := global_transform.translated(up)
			var fwd := wish.normalized() * 0.18
			if not test_move(t2, fwd):
				global_position += up + fwd
	_speed = Vector2(velocity.x, velocity.z).length()
	var face := Vector3.ZERO
	if aim or binoculars or weapon == "pistola" and Input.is_action_pressed("atacar"):
		face = aim_point - global_position
	elif wish.length() > 0.1:
		face = wish
	face.y = 0
	if face.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), clampf(delta * 12.0, 0.0, 1.0))
	var pose := "em_pe"
	if binoculars:
		pose = "binoculo"
	elif aim and weapon == "pistola":
		pose = "mirar"
	elif _speed > 0.2:
		pose = "esgueirar" if _crouch else ("correr" if _speed > 2.6 else "andar")
	elif _crouch:
		pose = "agachado"
	if contact.pushing and _speed > 0.05:
		pose = "empurrar"
	# parado perto de um apoio: debruça, encosta ou olha a beirada
	var still := pose == "em_pe" and wish.length() < 0.1 and carrying == null and _speed < 0.15
	var lp := contact.idle(self, still, delta)
	if lp != "":
		pose = lp
		anim.lean_h = float(contact.lean.get("h", 1.0))
		anim.lean_off = float(contact.lean.get("off", 0.0))
		rotation.y = lerp_angle(rotation.y, float(contact.lean["yaw"]), clampf(delta * 6.0, 0.0, 1.0))
	anim.set_pose(pose, 0.35 if lp != "" else 0.2)
	anim.speed = _speed
	# segurando E para arrombar
	if _break_t > 0.0:
		if Input.is_action_pressed("interagir"):
			_break_t += delta
			if _break_t > 1.4:
				_break_t = 0.0
				if _act.is_valid():
					_act.call()
		else:
			_break_t = 0.0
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
## Areia fofa, lama e terra deixam o passo mais lento (data/config.json, "chao").
var _ground_t := 0.0
var _ground_k := 1.0


func _ground_walk(delta: float) -> float:
	_ground_t -= delta
	if _ground_t <= 0.0:
		_ground_t = 0.25
		_ground_k = float(Terrain.ground_at(global_position).get("andar", 1.0))
	return _ground_k


func _drive(delta: float) -> void:
	if not is_instance_valid(vehicle):
		_exit_vehicle(true)
		return
	var thr := Input.get_action_strength("mover_frente")
	var brk := Input.get_action_strength("mover_tras")
	var st := Input.get_action_strength("mover_esq") - Input.get_action_strength("mover_dir")
	vehicle.drive(delta, thr, brk, st, Input.is_action_pressed("freio_mao"))
	global_position = vehicle.global_position


# ------------------------------------------------------------------ entrada

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pausar"):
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
	if mode == FOOT and _fall_t > 0.0:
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
		if ev.is_action_pressed("freio_mao") and _taxi_dest != Vector3.ZERO:
			_taxi_skip()
		if ev.is_action_pressed("veiculo"):
			_taxi_leave()
		return
	if ev.is_action_pressed("veiculo"):
		if mode == DRIVE:
			_exit_vehicle()
		elif mode == FOOT:
			_try_enter_vehicle()
	elif ev.is_action_pressed("interagir") and carrying and mode == FOOT:
		_drop()
	elif ev.is_action_pressed("interagir"):
		if mode == USE or mode == SLEEP:
			_stop_use()
		elif mode == FOOT and _act.is_valid():
			if prompt.contains("segure"):
				_break_t = 0.01
			else:
				_act.call()
	elif ev.is_action_pressed("taxi") and mode == FOOT:
		_call_taxi()
	elif ev.is_action_pressed("binoculo") and mode == FOOT:
		binoculars = not binoculars
		binoculars_changed.emit(binoculars)
	elif ev.is_action_pressed("buzina") and mode == DRIVE:
		game.sim.scare(vehicle.global_position + vehicle.global_transform.basis.z * 6.0, 7.0, "buzina", false)
		game.hud.toast("Bííí!", "info")
	elif ev.is_action_pressed("sirene") and mode == DRIVE and vehicle.is_police:
		vehicle.siren_on = not vehicle.siren_on
	elif ev.is_action_pressed("arma_1"):
		_set_weapon("punhos")
	elif ev.is_action_pressed("arma_2"):
		_set_weapon("pe_de_cabra")
	elif ev.is_action_pressed("arma_3"):
		_set_weapon("pistola")
	elif ev.is_action_pressed("atacar") and mode == FOOT and not binoculars:
		_attack()
	elif ev.is_action_pressed("mirar"):
		aim = true
	elif ev.is_action_released("mirar"):
		aim = false


func _set_weapon(w: String) -> void:
	if w in weapons:
		weapon = w
		game.hud.toast((DB.items.get(w, {}) as Dictionary).get("nome", w), "arma")


# ------------------------------------------------------------------ combate

func _attack() -> void:
	var it: Dictionary = DB.items.get(weapon, {})
	if _cool > 0.0:
		return
	if carrying:
		_throw()
		_cool = 0.5
		return
	_cool = float(it.get("cadencia", 0.5))
	if it.get("corpo_a_corpo", false):
		anim.play_action("soco")
		var act: String = it.get("acao", "soco")
		var fwd := global_transform.basis.z
		var best: NpcBody = null
		var bd := float(it.get("alcance", 1.4)) + 0.4
		for nb: NpcBody in game.npcs.bodies.values():
			var d := nb.global_position - global_position
			d.y = 0
			if d.length() < bd and d.normalized().dot(fwd) > 0.35 and nb.person.alive() and ActionGate.allows(act, self, nb.person):
				bd = d.length()
				best = nb
		var cop: Node = game.crime.cop_near(global_position + fwd * 0.8, 1.6)
		if cop:
			cop.hit(float(it.get("dano", 10)), global_position)
			game.crime.commit("ataque_policial", global_position)
		elif best:
			best.hit(float(it.get("dano", 10)), global_position, act)
			game.crime.commit("homicidio" if not best.person.alive() else "agressao", global_position, best.person.id)
		else:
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
			for p: PhysProp in PhysProp.overlapping(get_world_3d(), xf, Vector3(0.45, 0.9, reach * 0.5 + 0.3)):
				var force := float(it.get("dano", 10)) * (3.2 if p.kind == "leve" else 2.2)
				p.knock((fwd + Vector3.UP * 0.25).normalized() * force, p.global_position + Vector3(0, p.size.y * 0.7, 0))
				game.sim.scare(p.global_position, 5.0, "barulho", true)
				break
		return
	if weapon == "pistola":
		if ammo <= 0:
			game.hud.toast("Sem munição", "info")
			return
		if swim.gun_misfires(game.rng):
			game.hud.toast("Clique. A pistola molhada falhou.", "arma")
			return
		ammo -= 1
		var from := global_position + Vector3(0, 1.38, 0) + global_transform.basis.z * 0.45
		var target := aim_point + Vector3(0, 1.1, 0)
		var dir := (target - from).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(it.get("alcance", 45)), 1 | 2 | 4 | 32)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		# a bala passa por quem o ActionGate protege (crianças e adolescentes)
		for k in 4:
			if not (hit and hit["collider"] is NpcBody) or ActionGate.allows(String(it.get("acao", "tiro")), self, (hit["collider"] as NpcBody).person):
				break
			q.exclude = q.exclude + [(hit["collider"] as NpcBody).get_rid()]
			hit = get_world_3d().direct_space_state.intersect_ray(q)
		var end := from + dir * float(it.get("alcance", 45))
		if hit:
			end = hit["position"]
			var col: Object = hit["collider"]
			if col is NpcBody:
				var nb := col as NpcBody
				var was_alive := nb.person.alive()
				nb.hit(float(it.get("dano", 30)) * (1.8 if end.y - nb.global_position.y > 1.45 else 1.0), from, String(it.get("acao", "tiro")))
				if was_alive and not nb.person.alive():
					game.crime.commit("homicidio", end, nb.person.id)
			elif col is Vehicle:
				(col as Vehicle).health -= 12.0
				(col as Vehicle).damage_at(end, -dir, 2.0)
			elif col is Breakable:
				(col as Breakable).hit(float(it.get("dano", 30)), from)
			elif col is Horse:
				(col as Horse).hurt(float(it.get("dano", 30)), from)
				game.crime.commit("maus_tratos_animal", end)
			elif col and col.has_method("hit"):
				col.hit(float(it.get("dano", 30)), from)
				game.crime.commit("ataque_policial", end)
		game.fx.shot(from, end)
		game.crime.commit("disparo", global_position)
		game.sim.scare(global_position, float(it.get("barulho", 45)), "disparo", true)
		Bus.noise.emit(global_position, float(it.get("barulho", 45)), "disparo", self)


# ------------------------------------------------------------------ pegar e arremessar

func _pick(p: PhysProp) -> void:
	if carrying or not is_instance_valid(p):
		return
	carrying = p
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
		return
	var fwd := global_transform.basis.z
	var hold := global_position + fwd * (0.45 + carrying.size.z * 0.5) + Vector3(0, 1.05 - carrying.size.y * 0.5, 0)
	carrying.global_transform = Transform3D(global_transform.basis, hold)


func _drop(throw_vel := Vector3.ZERO) -> void:
	if carrying == null:
		return
	var p := carrying
	carrying = null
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
	var target := aim_point
	var from := global_position + Vector3(0, 1.2, 0)
	var dir := target - from
	dir.y = 0.0
	if dir.length() < 0.5:
		dir = global_transform.basis.z
	dir = dir.normalized()
	rotation.y = atan2(dir.x, dir.z)
	anim.play_action("soco")
	var spd := THROW_SPEED * clampf(sqrt(8.0 / maxf(carrying.mass, 1.0)), 0.55, 1.3)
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
	health -= dmg
	_hurt_t = 0.0
	game.camera.shake = 0.6
	if health <= 0.0:
		game.on_player_down("morto")


# ------------------------------------------------------------------ interações

func _update_prompt() -> void:
	var txt := ""
	_act = Callable()
	match mode:
		DRIVE:
			txt = "F  Sair do veículo" + ("     G  Sirene" if vehicle and vehicle.is_police else "")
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
			var r := _find_interaction()
			txt = r[0]
			_act = r[1]
			if _horse_first():
				var h := _nearest_horse(2.6)
				var ftxt := "F  Montar %s" % (h.display_name if h.owner_kind == "jogador" else "o cavalo")
				txt = ftxt if txt == "" else txt + "     " + ftxt
			var v := _nearest_vehicle(3.2)
			if v and txt == "" and not _horse_first():
				txt = "F  " + ("Pegar o táxi" if v.is_taxi and v.mode == Vehicle.AI else ("Entrar" if not v.locked else "Roubar o veículo"))
	if txt != prompt:
		prompt = txt
		prompt_changed.emit(txt)


func _find_interaction() -> Array:
	var pos := global_position
	var fwd := global_transform.basis.z
	var idx: WorldIndex = game.city.index
	var armed := weapon == "pistola"
	# pessoa na frente
	var npc: NpcBody = null
	var nd := 2.0
	for nb: NpcBody in game.npcs.bodies.values():
		var d := nb.global_position.distance_to(pos)
		if d < nd and nb.person.alive() and absf(nb.global_position.y - pos.y) < 1.0:
			nd = d
			npc = nb
	if npc:
		var p := npc.person
		if armed and ActionGate.allows("assalto", self, p):
			return ["E  Assaltar %s" % p.display_name(), func() -> void: _rob_person(p)]
		return ["E  Conversar com %s" % p.display_name(), func() -> void: _talk(p)]
	# porta trancada perto
	for d: Door in game.doors:
		if not is_instance_valid(d) or d.global_position.distance_to(pos) > 1.5 or absf(d.global_position.y - pos.y) > 1.5:
			continue
		if d.locked and not d.allowed(self):
			if weapon == "pe_de_cabra":
				return ["E  Arrombar a porta (segure)", func() -> void: _break_door(d)]
			return ["Trancada  ·  2 pé de cabra", Callable()]
	# seu cavalo do lado: escovar
	var hz := _nearest_horse(2.4)
	if hz and hz.owner_kind == "jogador" and hz.mode != Horse.RIDDEN:
		return ["E  Escovar %s" % hz.display_name, func() -> void: _groom(hz)]
	# objetos com uso perto
	var best := {}
	var bd := 1.6
	for o: Dictionary in idx.near(pos, 3.0):
		var op: Vector3 = o["pos"]
		if absf(op.y - pos.y) > 1.2:
			continue
		var d := Vector2(op.x - pos.x, op.z - pos.z).length()
		if d < bd:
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
	if armed and ("caixa" in tags) and _worker_at(best):
		return ["E  Anunciar assalto ao caixa", func() -> void: _rob_register(best)]
	if fishing and not fishing.cooler.is_empty() and _buys_fish(tags) and _worker_at(best):
		return ["E  Vender os peixes (R$ %d)" % fishing.cooler_value(), func() -> void: _sell_fish()]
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
				verb = "Dormir" if mine else "Deitar"
			"sentado", "sentado_mesa", "sentado_alto", "reclinado":
				verb = "Sentar"
			"banho":
				verb = "Tomar banho"
		return ["E  %s · %s" % [verb, nome.to_lower()], func() -> void: _use(best, si, verb == "Dormir")]
	return _pick_prompt(pos)


func _pick_prompt(pos: Vector3) -> Array:
	if carrying:
		return ["Clique  Arremessar     E  Largar", Callable()]
	var xf := Transform3D(Basis.IDENTITY, pos + global_transform.basis.z * 0.6 + Vector3(0, 0.6, 0))
	var best: PhysProp = null
	var bd := 1.6
	for p: PhysProp in PhysProp.overlapping(get_world_3d(), xf, Vector3(0.9, 0.8, 0.9)):
		var d := p.global_position.distance_to(pos)
		if p.pickable and p.mass <= CARRY_MAX_KG and d < bd and p != carrying:
			bd = d
			best = p
	if best == null:
		return ["", Callable()]
	return ["E  Pegar %s" % best.display_name().to_lower(), func() -> void: _pick(best)]


func _worker_at(o: Dictionary) -> bool:
	for s: Dictionary in o["slots"]:
		if s["role"] == "funcionario" and int(s["user"]) >= 0:
			var p: Person = game.sim.people[int(s["user"])]
			return p.state == Person.ACT and p.alive()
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
	anim.play_action("soco")
	game.hud.toast("Achou: " + (", ".join(got) if not got.is_empty() else "nada"), "dinheiro")
	if not mine:
		game.crime.commit("furto", global_position)


func _talk(p: Person) -> void:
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


func _stop_use() -> void:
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

func _nearest_vehicle(r: float) -> Vehicle:
	var best: Vehicle = null
	var bd := r
	for v: Vehicle in game.all_vehicles():
		var d := v.global_position.distance_to(global_position) - v.width * 0.5
		if d < bd:
			bd = d
			best = v
	return best


func _try_enter_vehicle() -> void:
	if carrying:
		_drop()
	var v := _nearest_vehicle(3.2)
	if v == null:
		return
	if v.is_taxi and v.mode == Vehicle.AI:
		_board_taxi(v)
		return
	if v.mode == Vehicle.AI:
		# tira o motorista e leva o carro
		game.traffic.release(v)
		game.crime.commit("roubo_veiculo", v.global_position)
		game.hud.toast("Você tomou o carro do motorista!", "crime")
	elif v.locked:
		game.crime.commit("roubo_veiculo", v.global_position)
		game.hud.toast("Vidro quebrado, ligação direta feita.", "crime")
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


func _exit_vehicle(force := false) -> void:
	var out := global_position + Vector3(2.0, 0, 0)
	if is_instance_valid(vehicle):
		out = vehicle.exit_point()
		vehicle.set_mode(Vehicle.PARKED)
		vehicle.velocity = Vector3.ZERO
		vehicle.speed = 0.0
		vehicle.driver_id = -1
		vehicle.locked = false
		if not force and absf(vehicle.speed) > 6.0:
			health -= 25.0
	vehicle = null
	mode = FOOT
	body.visible = true
	_collide(true)
	global_position = out + Vector3(0, 0.3, 0)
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

func _call_taxi() -> void:
	var t: Vehicle = game.traffic.nearest_taxi(global_position, 400.0)
	if t == null:
		game.hud.toast("Nenhum táxi livre por perto.", "info")
		return
	if game.traffic.call_taxi(t, global_position):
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
	game.traffic.free_taxi(t)
	(game.traffic.car_of(t) as Traffic.Car).taxi_job = {"busy": true}
	mode = TAXI
	_taxi_dest = Vector3.ZERO
	_taxi_start = t.global_position
	body.visible = false
	_collide(false)
	game.camera.set_target(t)
	_taxi_options = game.destinations()
	taxi_menu.emit(true, _taxi_options)


func _taxi_go(opt: Dictionary) -> void:
	_taxi_dest = opt["pos"]
	if not game.traffic.send_taxi_to(_taxi, _taxi_dest):
		game.hud.toast("O taxista não sabe chegar lá.", "info")
		_taxi_dest = Vector3.ZERO
		return
	taxi_menu.emit(false, [])
	game.hud.toast("Para %s. Espaço pula a viagem." % opt["nome"], "info")


func _fare() -> int:
	return 6 + int(_taxi_start.distance_to(_taxi.global_position) * 0.035)


func _taxi_finish() -> void:
	var fare := _fare()
	Game.add_money(-mini(fare, Game.money))
	game.hud.toast("Corrida: R$ %d" % fare, "dinheiro")
	_taxi_leave()


func _taxi_skip() -> void:
	var d := _taxi.global_position.distance_to(_taxi_dest)
	Clock.advance(d / 9.0 / 60.0 * 8.0 + 3.0)
	var fare := 6 + int((_taxi_start.distance_to(_taxi_dest)) * 0.035)
	Game.add_money(-mini(fare, Game.money))
	game.hud.toast("Corrida: R$ %d" % fare, "dinheiro")
	game.traffic.free_taxi(_taxi)
	mode = FOOT
	body.visible = true
	_collide(true)
	global_position = game.sidewalk_near(_taxi_dest)
	game.camera.set_target(self)
	game.camera._apply(true)
	_taxi = null
	_taxi_dest = Vector3.ZERO


func _taxi_leave() -> void:
	taxi_menu.emit(false, [])
	if is_instance_valid(_taxi):
		game.traffic.free_taxi(_taxi)
		global_position = _taxi.exit_point() + Vector3(0, 0.3, 0)
	mode = FOOT
	body.visible = true
	_collide(true)
	game.camera.set_target(self)
	_taxi = null
	_taxi_dest = Vector3.ZERO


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
	_fall_t = 2.6
	health -= float(DB.horses.get("montaria", {}).get("dano_queda", 12.0)) * (1.0 + spd / 6.0)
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
