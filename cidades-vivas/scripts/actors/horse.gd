class_name Horse
extends CharacterBody3D
## Um cavalo do mundo (cap. 12 e 15.4 do GDD). Solto, vive com a manada: pasta, anda pelo pasto,
## olha em volta, foge de tiro e de carro buzinando, e volta para o pasto dele. Montado, obedece
## o cavaleiro pelos andamentos da raça (passo, marcha, trote, galope e corrida), gasta e recupera
## fôlego, salta cerca, sobe barranco e entra no raso, e pode se assustar com tiro e derrubar quem
## está em cima (menos quanto maior o vínculo). Vínculo cresce montando, escovando e alimentando.
## O cavalo do jogador atende ao assobio. Corpo e animação: HorseBuilder e HorseAnimator.

signal threw_rider(h: Horse)
signal hurt_by_player(h: Horse, at: Vector3)    ## tiro ou explosão do jogador: maus-tratos

enum { FREE, RIDDEN, FOLLOW, FLEE, DEAD }

const LAYER_ACTOR := 2
const GRAV := 15.0
const GAIT_ORDER := ["passo", "marcha", "trote", "galope", "corrida"]

var looks: Dictionary = {}
var breed: Dictionary = {}
var display_name := ""
var owner_kind := "fazenda"          # "jogador", "fazenda"
var mode := FREE
var body: Node3D
var anim: HorseAnimator
var s := 1.0
var home := Vector3.ZERO
var home_r := 25.0
var stamina := 1.0
var bond := 0.0                      # vínculo com o jogador (0..1)
var health := 100.0
var speed := 0.0
var gait := "passo"
var gait_i := 0
var heading := 0.0                   # rad, para onde o corpo aponta
var rider: Node3D = null
var saddled := false
var _goal := Vector3.ZERO
var _think := 0.0
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _jump_t := -1.0
var _rear_t := -1.0
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _follow_to: Node3D
var _ride_min := 0.0
var _water_slow := 1.0
var _stuck_t := 0.0
var _frozen := false
var _ground_t := 0.0
var _detour_t := 0.0
var _detour_dir := 1.0


func setup(lk: Dictionary, at: Vector3, yaw: float, owner_k := "fazenda") -> void:
	looks = lk
	owner_kind = owner_k
	breed = DB.horses.get("racas", {}).get(String(lk.get("raca", "srd")), {})
	_cfg = DB.horses.get("montaria", {})
	display_name = String(lk.get("nome", "Cavalo"))
	saddled = bool(lk.get("sela", false))
	bond = float(lk.get("vinculo", 0.0))
	_rng.seed = int(lk.get("semente", 1))
	name = "Cavalo_" + display_name
	collision_layer = LAYER_ACTOR
	collision_mask = 1 | 2 | 4 | 8 | 32
	floor_max_angle = deg_to_rad(42)
	floor_snap_length = 0.6
	body = HorseBuilder.instantiate(lk)
	add_child(body)
	s = float(body.get_meta("s"))
	anim = HorseAnimator.new()
	anim.setup(body.get_node("esqueleto"), s, int(lk.get("semente", 1)))
	# corpo: cápsula em pé no meio (pisa no chão) e caixa do tronco (bate em muro e cerca)
	var cap := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.38 * s
	cs.height = 1.55 * s
	cap.shape = cs
	cap.position = Vector3(0, cs.height * 0.5, 0)
	add_child(cap)
	var bx := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.62, 0.62, 2.0) * s
	bx.shape = bs
	bx.position = Vector3(0, 1.15, 0) * s
	add_child(bx)
	home = at
	global_position = at
	heading = yaw
	rotation.y = yaw
	_goal = at
	_think = _rng.randf_range(0.5, 4.0)
	anim.set_state("pastar" if _rng.randf() < 0.6 else "parado")


func is_horse() -> bool:
	return true


func gaits() -> Array:
	## Andamentos desta raça na ordem (marchador tem marcha no lugar do trote).
	var a: Dictionary = breed.get("andamentos", {})
	var out: Array = []
	for g: String in GAIT_ORDER:
		if not a.has(g):
			continue
		if g == "trote" and a.has("marcha"):
			continue
		out.append(g)
	return out


func gait_speed(g: String) -> float:
	return float((breed.get("andamentos", {}) as Dictionary).get(g, 2.0)) * (0.92 + 0.12 * bond if owner_kind == "jogador" else 1.0)


func gait_label() -> String:
	return {"passo": "Passo", "marcha": "Marcha", "trote": "Trote", "galope": "Galope", "corrida": "Galope de corrida"}.get(gait, gait)


func can_mount() -> bool:
	return mode != DEAD and mode != FLEE and rider == null and anim.state != "empinar"


# ------------------------------------------------------------------ quadro a quadro

func _physics_process(delta: float) -> void:
	if mode == DEAD:
		anim.update(delta)
		return
	_water_slow = _water_check()
	match mode:
		FREE:
			_free(delta)
		FOLLOW:
			_follow(delta)
		FLEE:
			_flee(delta)
		RIDDEN:
			_ridden_tick(delta)
	_move(delta)
	anim.speed = speed
	anim.gait = gait
	if anim.state != "empinar" and anim.state != "salto" and anim.state != "pastar":
		anim.set_state("andar" if speed > 0.15 else "parado")
	anim.update(delta)


func _ground_below() -> float:
	## Altura do chão com colisão embaixo do cavalo (até 200 m acima ou abaixo), ou INF.
	return HorseHerds.ground_at(get_world_3d(), global_position)


func _move(delta: float) -> void:
	# longe da câmera o mapa ainda não tem chão: fica parado esperando, e quando o chão aparece
	# (célula montada) pousa nele
	if not is_on_floor() and _jump_t < 0.0:
		_ground_t -= delta
		if _ground_t <= 0.0:
			_ground_t = 0.5
			var gy := _ground_below()
			if gy == INF:
				_frozen = true
			elif _frozen or global_position.y < gy - 0.3:
				global_position.y = gy + 0.05
				_frozen = false
				velocity = Vector3.ZERO
		if _frozen:
			speed = 0.0
			return
	var fwd := Vector3(sin(heading), 0, cos(heading))
	var hv := fwd * speed * _water_slow
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor() and _jump_t < 0.0:
		velocity.y = -0.8
	else:
		velocity.y -= GRAV * delta
	rotation.y = heading
	var before := velocity
	move_and_slide()
	# sobe degrau, meio-fio e barranco baixo
	if is_on_wall() and speed > 0.3:
		var up := Vector3(0, 0.42 * s, 0)
		if not test_move(global_transform, up):
			var t2 := global_transform.translated(up)
			if not test_move(t2, fwd * 0.25):
				global_position += up + fwd * 0.2
				return
		# preso num obstáculo sem cavaleiro: contorna pelo lado mais aberto
		if mode != RIDDEN:
			_stuck_t += get_physics_process_delta_time()
			if _stuck_t > 0.4 and _detour_t <= 0.0:
				_detour_t = 1.6
				var n := get_wall_normal()
				_detour_dir = signf(fwd.cross(n).y) if absf(fwd.cross(n).y) > 0.05 else (1.0 if _rng.randf() < 0.5 else -1.0)
		# bateu de frente: perde a velocidade
		var hit_n := get_wall_normal()
		if hit_n.dot(fwd) < -0.6 and Vector2(before.x, before.z).length() > 6.0 and mode == RIDDEN:
			spook(global_position + fwd, 0.6)
		speed *= 0.4
	if _jump_t >= 0.0:
		_jump_t += delta
		if _jump_t > 0.85:
			_jump_t = -1.0
			anim.set_state("andar")



func _water_check() -> float:
	var d := Water.depth_at(global_position.x, global_position.z)
	if d <= 0.0:
		return 1.0
	if d > 1.4 * s:
		# fundo demais: nada devagar e quer sair
		return 0.35
	return lerpf(1.0, 0.45, clampf(d / (1.2 * s), 0.0, 1.0))


func _turn_toward(dir: Vector3, delta: float, rate: float) -> float:
	if dir.length() < 0.05:
		return 0.0
	var want := atan2(dir.x, dir.z)
	if _detour_t > 0.0 and mode != RIDDEN:
		_detour_t -= delta
		want += _detour_dir * 1.25
	if not is_on_wall():
		_stuck_t = maxf(_stuck_t - delta, 0.0)
	var diff := wrapf(want - heading, -PI, PI)
	var step := clampf(diff, -rate * delta, rate * delta)
	heading = wrapf(heading + step, -PI, PI)
	anim.turn = step / maxf(delta, 1e-4)
	return absf(diff)


func _approach(target_speed: float, delta: float, acc := 3.0, dec := 5.0) -> void:
	speed = move_toward(speed, target_speed, (acc if target_speed > speed else dec) * delta)


# ------------------------------------------------------------------ solto (manada)

func _free(delta: float) -> void:
	_think -= delta
	if _think <= 0.0:
		var r := _rng.randf()
		if r < 0.45:
			anim.set_state("pastar")
			_goal = global_position
			_think = _rng.randf_range(8.0, 30.0)
		elif r < 0.65:
			anim.set_state("parado")
			_goal = global_position
			_think = _rng.randf_range(4.0, 12.0)
		else:
			anim.set_state("andar")
			var a := _rng.randf() * TAU
			var rr := sqrt(_rng.randf()) * home_r
			_goal = home + Vector3(cos(a) * rr, 0, sin(a) * rr)
			_think = _rng.randf_range(10.0, 25.0)
	var to := _goal - global_position
	to.y = 0
	if anim.state == "pastar" or to.length() < 1.2:
		_approach(0.0, delta)
		if anim.state == "andar" and speed < 0.1:
			anim.set_state("parado")
		return
	gait = "passo"
	var off := _turn_toward(to, delta, 1.2)
	_approach(gait_speed("passo") * (0.4 if off > 1.0 else 1.0), delta, 1.5)


func _flee(delta: float) -> void:
	_flee_t -= delta
	var away := global_position - _flee_from
	away.y = 0
	if _flee_t <= 0.0 or away.length() > 70.0:
		mode = FREE
		gait = "trote" if gaits().has("trote") else "passo"
		_think = 0.0
		home = global_position
		return
	anim.set_state("andar")
	gait = "galope" if _flee_t > 2.0 else ("trote" if gaits().has("trote") else "marcha")
	_turn_toward(away, delta, 2.2)
	_approach(gait_speed(gait), delta, 5.0)


func _follow(delta: float) -> void:
	if not is_instance_valid(_follow_to):
		mode = FREE
		return
	var to := _follow_to.global_position - global_position
	to.y = 0
	var d := to.length()
	if d < 2.6:
		_approach(0.0, delta, 3.0, 6.0)
		if speed < 0.1:
			mode = FREE
			home = global_position
			home_r = 6.0
			_think = 20.0
			anim.set_state("parado")
		return
	anim.set_state("andar")
	gait = "galope" if d > 40.0 else (("marcha" if gaits().has("marcha") else "trote") if d > 10.0 else "passo")
	_turn_toward(to, delta, 2.4)
	_approach(gait_speed(gait), delta, 4.0)


func call_to(who: Node3D) -> bool:
	## Assobio: vem até quem chamou (só o cavalo do jogador).
	if mode == DEAD or mode == RIDDEN:
		return false
	_follow_to = who
	mode = FOLLOW
	return true


# ------------------------------------------------------------------ montado

var _in_dir := Vector3.ZERO
var _in_brake := false


func mount(who: Node3D) -> void:
	rider = who
	mode = RIDDEN
	gait_i = 0
	gait = "passo"
	anim.set_state("parado")
	_ride_min = 0.0


func dismount() -> void:
	rider = null
	mode = FREE
	home = global_position
	home_r = 6.0
	_think = 15.0
	_in_dir = Vector3.ZERO


func ride_input(dir: Vector3, brake: bool) -> void:
	## dir: direção desejada no chão (da câmera); vazio = parar.
	_in_dir = dir
	_in_brake = brake


func gait_up() -> void:
	var g := gaits()
	if gait_i < g.size() - 1:
		if g[gait_i + 1] == "corrida" and stamina < float(_cfg.get("folego_minimo_corrida", 0.15)):
			return
		gait_i += 1


func gait_down() -> void:
	gait_i = maxi(gait_i - 1, 0)


func jump() -> bool:
	if not is_on_floor() or _jump_t >= 0.0 or speed < gait_speed("passo") * 1.3 or stamina < 0.08:
		return false
	var h := float(_cfg.get("salto_altura", 1.25)) * s
	velocity.y = sqrt(2.0 * GRAV * h)
	_jump_t = 0.0
	anim.set_state("salto")
	stamina = maxf(stamina - 0.06, 0.0)
	return true


func _ridden_tick(delta: float) -> void:
	var g := gaits()
	gait_i = clampi(gait_i, 0, g.size() - 1)
	# fôlego: galope e corrida gastam, o resto recupera
	var cur: String = g[gait_i]
	if speed > 0.5 and cur == "corrida":
		stamina -= float(_cfg.get("folego_corrida", 0.15)) * delta / float(breed.get("folego", 1.0))
	elif speed > 0.5 and cur == "galope":
		stamina -= float(_cfg.get("folego_galope", 0.06)) * delta / float(breed.get("folego", 1.0))
	else:
		stamina += float(_cfg.get("folego_recupera", 0.05)) * delta * (2.0 if speed < 0.2 else 1.0)
	stamina = clampf(stamina, 0.0, 1.0)
	if stamina <= 0.0 and (cur == "corrida" or cur == "galope"):
		gait_i = maxi(g.find("galope") - 1, 0)
		cur = g[gait_i]
	_ride_min += delta / 60.0
	if owner_kind == "jogador":
		bond = minf(bond + float(_cfg.get("vinculo_por_minuto_montado", 0.012)) * delta / 60.0, 1.0)
	if anim.state == "empinar":
		_approach(0.0, delta, 0.0, 9.0)
		if anim.state_t > 1.4:
			anim.set_state("parado")
		return
	if _in_brake:
		_approach(0.0, delta, 0.0, 7.0)
	if _in_dir.length() < 0.1:
		_approach(0.0, delta, 0.0, 4.5 + speed * 0.4)
		if speed < 0.3:
			gait_i = 0
		gait = cur if speed > gait_speed("passo") * 1.2 else "passo"
		return
	gait = cur
	var rate := lerpf(float(_cfg.get("giro_parado", 1.9)), float(_cfg.get("giro_corrida", 0.65)), clampf(speed / 13.0, 0.0, 1.0))
	var off := _turn_toward(_in_dir, delta, rate)
	# virando muito: o cavalo reduz e gira quase no lugar
	var k := 1.0 if off < 0.6 else (0.55 if off < 1.6 else 0.25)
	if not _in_brake:
		_approach(gait_speed(cur) * k, delta, 2.2 + speed * 0.25, 4.0)


# ------------------------------------------------------------------ susto, cuidado e dano

func spook(from: Vector3, strength := 1.0) -> void:
	if mode == DEAD:
		return
	var temper := float(breed.get("susto", 0.35))
	if mode == RIDDEN:
		var p := temper * strength * (1.0 - bond * 0.8)
		if _rng.randf() < p:
			anim.set_state("empinar")
			if _rng.randf() < float(_cfg.get("derruba_chance", 0.55)) * (1.0 - bond * 0.7):
				threw_rider.emit(self)
		return
	if mode == FOLLOW and bond > 0.6 and strength < 1.2:
		return
	_flee_from = from
	_flee_t = 6.0 + 4.0 * temper * strength
	mode = FLEE
	if _rng.randf() < temper and global_position.distance_to(from) < 15.0:
		anim.set_state("empinar")


func groom() -> void:
	bond = minf(bond + float(_cfg.get("vinculo_escovar", 0.03)), 1.0)
	stamina = minf(stamina + 0.15, 1.0)


func feed() -> void:
	bond = minf(bond + float(_cfg.get("vinculo_comer", 0.04)), 1.0)
	health = minf(health + 20.0, 100.0)
	stamina = 1.0


func hurt(dmg: float, from: Vector3, by_player := false) -> void:
	if mode == DEAD:
		return
	if by_player:
		hurt_by_player.emit(self, global_position)
	health -= dmg
	if health <= 0.0:
		die()
		return
	if mode == RIDDEN:
		spook(from, 2.0)
	else:
		spook(from, 1.5)


func die() -> void:
	if rider:
		threw_rider.emit(self)
	mode = DEAD
	speed = 0.0
	anim.set_state("caido")
	# deita de lado
	var tw := create_tween()
	tw.tween_property(body, "rotation:z", deg_to_rad(84.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body, "position:y", -0.42 * s, 0.9)
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)


# ------------------------------------------------------------------ cavaleiro

static func saddle_xform(horse_body: Node3D, a: HorseAnimator) -> Transform3D:
	## Onde fica o assento (em cima da sela, de frente para a frente do cavalo).
	var sk: Skeleton3D = horse_body.get_node("esqueleto")
	var sc := float(horse_body.get_meta("s"))
	var bp := sk.get_bone_global_pose(HorseBuilder.RAIZ)
	return sk.global_transform * bp * Transform3D(Basis.IDENTITY, Vector3(0, 0.37 * sc, -0.04 * sc))


func seat() -> Transform3D:
	return saddle_xform(body, anim)


static func rider_xform(seat_xf: Transform3D, rider_body: Node3D) -> Transform3D:
	## Transform do corpo do cavaleiro (origem nos pés) para o quadril ficar no assento.
	var j: Dictionary = rider_body.get_meta("j", {})
	var hip := float(j.get("hip", 0.9))
	return seat_xf * Transform3D(Basis.IDENTITY, Vector3(0, -hip + 0.06, 0.02))


func rider_pose() -> String:
	return "montado_galope" if speed > 6.0 else "montado"


func status_text() -> String:
	var t := "%s · %s · fôlego %d%%" % [display_name, gait_label() if speed > 0.2 else "Parado", int(round(stamina * 100.0))]
	if owner_kind == "jogador":
		t += " · vínculo %d%%" % int(round(bond * 100.0))
	return t
