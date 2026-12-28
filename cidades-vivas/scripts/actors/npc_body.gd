class_name NpcBody
extends CharacterBody3D
## O corpo na tela de uma pessoa da simulação. Segue o que a Person está fazendo (andar, correr,
## sentar, deitar, conversar, trabalhar), mexe a boca com a voz (Voices) e recebe golpes e tiros
## (camada "atores"). Some quando a pessoa fica longe da câmera; a pessoa continua vivendo.

const LAYER_ACTOR := 2
const STREET_STATES := [Person.WALK, Person.FLEE, Person.WAIT, Person.IDLE]
const Bn = preload("res://scripts/actors/body/bones.gd")

const Fighter = preload("res://scripts/combat/fighter.gd")
var _duelist: Fighter
var _reply_time := 0.0
var _exchange_count := 0
var person: Person
var sim: SimWorld
var body: Node3D
var anim: HumanAnimator
var head_h := 1.7
var _uniform := false
var _bump := 0                       # último encontrão já animado (Person.bump)
var _looks_rev := 0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _arrival_mesh: MeshInstance3D
var _walking_outside := false
var hidden_by_cut := false
var outside_time := 0.0             # segundos além da margem de retenção da câmera
var ragdoll: Ragdoll                 # montado só quando o corpo cai (golpe forte, carro, morte)
var _rag_t := 0.0
var _cap: CollisionShape3D
var _down_pose := ""                 # "caido" ou "caido_brucos": como o corpo ficou no chão
var _getup_t := 0.0                  # levantando (segura a pessoa no lugar até terminar)
var _getup_pos := Vector3.ZERO
const MAX_RAGDOLLS := 14
static var _active_ragdolls := 0
static var _outfit_frame := -20
## Nível de detalhe da animação: a câmera é lida uma vez por quadro (por quem rodar primeiro) e
## cada corpo escolhe o seu nível pelo tamanho na tela e pela distância do foco (ver HumanAnimator.lod).
static var _lod_frame := -1
static var _lod_cam: Camera3D
static var _lod_focus := Vector3.ZERO
static var _lod_rect := Rect2()
static var _lod_vh := 720.0


var weapon_def: Dictionary = {}     # arma na mão (policial, soldado de facção, morador armado)
var held: HeldWeapon

var _job: HumanBuilder.BuildJob      # corpo novo sendo montado em segundo plano (troca de roupa)


## `built` = corpo já montado em segundo plano (`HumanBuilder.BuildJob.take()`); sem ele o corpo
## é montado na hora (ferramentas e testes).
func setup(p: Person, s: SimWorld, built: Dictionary = {}, uniform: Variant = null) -> void:
	person = p
	_looks_rev = p.looks_rev
	sim = s
	name = "npc_%d" % p.id
	collision_layer = LAYER_ACTOR
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var h := float(p.looks.get("altura", 1.7))
	cap.radius = 0.28 if p.is_adult() else 0.2
	cap.height = h
	cs.shape = cap
	cs.position = Vector3(0, h * 0.5, 0)
	add_child(cs)
	_cap = cs
	head_h = h
	if built.is_empty():
		_rebuild()
	else:
		_uniform = person.in_uniform if uniform == null else bool(uniform)
		_apply_body(built)
	global_position = p.pos
	rotation.y = p.yaw
	_last_pos = p.pos
	# Só suaviza malhas que terminaram de montar já no campo de visão em plena rua.
	# Quem entrou por uma porta, já estava pronto fora da vista ou viaja não muda.
	if not built.is_empty() and p.bid < 0 and p.state in STREET_STATES and p.ride.is_empty():
		var cam := get_viewport().get_camera_3d()
		if cam and cam.is_position_in_frustum(p.pos + Vector3.UP):
			_arrival_mesh = body.get_node("esqueleto/malha")
			_arrival_mesh.transparency = 1.0


func _rebuild() -> void:
	_uniform = person.in_uniform
	_apply_body(HumanBuilder.build(person.current_looks()))


## Troca o corpo na tela pelo que acabou de ser montado (mantém a pose em que a pessoa estava).
func _apply_body(built: Dictionary) -> void:
	_end_ragdoll(false)
	ragdoll = null
	var previous := anim
	if body:
		_arrival_mesh = null
		body.queue_free()
	body = HumanBuilder.assemble(built)
	add_child(body)
	anim = HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), person.id * 31 + 7)
	if previous:
		anim.set_pose(previous.pose, 0.01)
		if previous.pedestrian:
			anim.resume_walk(previous)
			anim.update(0.0)
		else:
			anim.update(0.016)
	head_h = float((body.get_meta("j") as Dictionary)["H"])
	# membros perdidos continuam perdidos quando o corpo é refeito (troca de roupa, volta à tela)
	if person.has_meta("membros_perdidos"):
		for c: int in person.get_meta("membros_perdidos"):
			Dismember.cut(self, c, Vector3.ZERO, false)
	if weapon_def.size() > 0:
		held = HeldWeapon.equip(body, weapon_def)


## A aparência mudou (uniforme, roupa, corpo): monta o corpo novo em segundo plano; o antigo
## fica na tela até o novo chegar.
func refresh_looks() -> void:
	_uniform = person.in_uniform
	_job = HumanBuilder.start(person.current_looks(), _uniform)


func has_key_for(building: Node, unit: String) -> bool:
	var b := building as Building
	return b != null and b.bid == person.home_bid and (unit == person.home_unit or unit == "" or unit == "comum")


## Pequenos acertos de rota depois de desviar de alguém são distribuídos por alguns
## passos. Não interfere na posição simulada, nas escadas nem nas mudanças de cena.
func _street_target(delta: float, walking: bool) -> Vector3:
	var pos := person.pos
	var continuous := _walking_outside and walking
	_walking_outside = walking
	if not continuous or absf(pos.y - _last_pos.y) > 0.2:
		return pos
	var offset := pos - _last_pos
	offset.y = 0.0
	var speed := 6.0 if person.running or person.state == Person.FLEE else 2.6
	var distance := offset.length()
	if distance <= speed * delta or distance > 1.25:
		return pos
	var step := maxf(speed, distance * 7.0) * delta
	return pos - offset * maxf(0.0, 1.0 - step / distance)


func _process(delta: float) -> void:
	var p := person
	if _arrival_mesh:
		_arrival_mesh.transparency = move_toward(_arrival_mesh.transparency, 0.0, delta * 6.0)
		if _arrival_mesh.transparency <= 0.0:
			_arrival_mesh = null
	if anim:
		anim.lod = _anim_lod()
	if has_meta("dano"):
		var wd: Wounds = get_meta("dano")
		wd.tick(delta)
		if anim:
			anim.limp = wd.leg_hurt
			anim.arm_hurt = wd.arm_hurt
	if held and is_instance_valid(held):
		var fwd := global_transform.basis.z
		held.place(fwd, anim.aiming if anim else false, fwd)
	if (ragdoll and ragdoll.active) or not p.ride.is_empty():
		_forget_seat()
	if ragdoll and ragdoll.active:
		_walking_outside = false
		_ragdoll_tick(delta)
		return
	if _job and _job.done():
		var built := _job.take()
		_job = null
		_apply_body(built)
	if not p.ride.is_empty():
		_walking_outside = false
		anim.pedestrian = false
		_ride_tick(delta)
		return
	if _cap.disabled:
		# acabou de descer do veículo: volta a ficar em pé, com colisão
		_cap.disabled = false
		global_transform.basis = Basis(Vector3.UP, p.yaw)
		RiderHelmet.take_off(body)
	if not _job and (p.in_uniform != _uniform or p.looks_rev != _looks_rev):
		_looks_rev = p.looks_rev
		refresh_looks()
	elif not _job and (hidden_by_cut or anim.lod == 4) and p.alive():
		# Mudança de clima ou rotina só troca roupa fora da vista. Distribui o trabalho
		# para que uma chuva repentina não ocupe a fila de montagem de todos os corpos.
		var frame := Engine.get_process_frames()
		if frame - _outfit_frame >= 12 and (frame + p.id) % 91 == 0 and p.outfit_changed():
			_outfit_frame = frame
			refresh_looks()
	if _getup_t > 0.0 or _should_get_up():
		_walking_outside = false
		_getup_tick(delta)
		return
	var wpose := NpcWater.update(p, delta)   # no mar: anda no raso, foge da onda, a corrente leva
	NpcWater.wet_clothes(self, p, delta)    # roupa molhada (água ou chuva) e secando
	var walking := p.bid < 0 and (p.state == Person.WALK or p.state == Person.FLEE) and not p.halt
	var target := _street_target(delta, walking and wpose.is_empty() and not hidden_by_cut and Clock.boost <= 1.0)
	global_position = target
	var moved := Vector2(target.x - _last_pos.x, target.z - _last_pos.z).length()
	_speed = lerpf(_speed, moved / maxf(delta, 0.001), clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = target
	rotation.y = lerp_angle(rotation.y, p.yaw, clampf(delta * 10.0, 0.0, 1.0))
	var pose := p.pose
	match p.state:
		Person.WALK:
			pose = ("correr" if p.running else "andar") if p.pace > 0.08 and not p.halt else "em_pe"   # esperando alguém passar
		Person.FLEE:
			pose = "correr"
		Person.DEAD:
			pose = "morto"
		Person.WAIT:
			pose = _idle_pose(p)
		Person.IDLE:
			pose = "em_pe"
	if p.fear > 0.6 and p.state == Person.ACT:
		pose = "encolhido"
	var rival: Player
	if _duelist and p.state == Person.ACT and p.goal.get("act", "") == "duelo":
		rival = get_tree().get_first_node_in_group("jogador") as Player
		anim.lod = 0
		pose = _duel_step(delta, rival)
	elif _duelist and _duelist.active > 0.0:
		_duelist.cancel()
		_duelist.pose(anim)
	if p.state == Person.ACT and p.goal.get("act", "") == "revidar":
		_fight_tick(delta)
		pose = "em_pe"
	elif held and weapon_def.size() > 0 and p.weapon != "" and String(weapon_def.get("id", "")) == p.weapon and p.goal.get("act", "") != "revidar":
		arm_with("")      # guarda a arma de volta
	if p.state == Person.ACT and p.goal.get("act", "") == "ferido_grave":
		pose = "rastejar" if _down_pose == "caido_brucos" and fmod(Time.get_ticks_msec() * 0.001 + p.id, 14.0) < 5.0 else ("caido_brucos" if _down_pose == "caido_brucos" else "agonia")
	elif p.alive() and has_meta("dano") and (get_meta("dano") as Wounds).shock > 0.5 and p.state != Person.FLEE:
		pose = "choque"
	if wpose != "":
		pose = wpose
	if pose in ["caido", "morto"] and _down_pose == "caido_brucos":
		pose = "caido_brucos" if pose == "caido" else "morto_brucos"
	elif not pose in ["caido", "morto"]:
		_down_pose = ""
	if _leave_seat(pose, delta):
		return
	anim.working = p.state == Person.ACT
	anim.set_pose(pose, 0.3)
	_face(p, pose, delta)
	anim.dodge = lerpf(anim.dodge, person.dodge, clampf(delta * 9.0, 0.0, 1.0))
	if p.has_meta("gesto_rua"):
		var gesture := String(p.get_meta("gesto_rua"))
		p.remove_meta("gesto_rua")
		if p.state == Person.WALK and pose in ["em_pe", "andar", "correr"] and anim.hold == "" and (anim.action == "" or anim.action == "olhar_faixa"):
			anim.play_action(gesture, float(p.get_meta("lado_rua", 1.0)))
	if person.bump != _bump:
		# encontrão: quem levou a pancada de alguém correndo cambaleia; o resto recua o ombro
		_bump = person.bump
		anim.play_action("cambalear" if person.bump_hard else "esbarrao", person.bump_side)
	if pose == "nadando" and Ocean.current:
		global_position.y = Swimmer.float_y(target)   # boia e sobe e desce com a onda
	anim.speed = step_speed(p, moved, delta)
	anim.pedestrian = anim.lod <= 1 and p.is_adult() and wpose == "" and p.state in STREET_STATES
	if anim.pedestrian and (pose == "andar" or pose == "correr"):
		var turn := route_turn(p, rotation.y, anim.speed)
		anim.turn = lerpf(anim.turn, turn, 1.0 - exp(-delta * 9.0))
	else:
		anim.turn = 0.0
	if p.state == Person.ACT and pose in ["andar", "correr", "nadando"]:
		anim.speed = _speed     # no mar e no resgate quem move é NpcWater/BeachSafety
	if p.seat > 0.0:
		anim.seat_h = p.seat
		anim.lie_h = p.seat
	anim.update(delta)
	if rival:
		_duel_contact(rival)


## De sentada para em pé, perto da câmera: levanta onde estava e anda até o ponto em que a rotina
## a deixou, que espera por ela (`Person.rising`). Devolve verdadeiro enquanto isso.
func _leave_seat(pose: String, delta: float) -> bool:
	var p := person
	if pose in HumanAnimator.SEATS:
		_forget_seat()
		_seat_pos = global_position
		_seat_yaw = rotation.y
		return false
	var calm := pose in HumanAnimator.UPRIGHT and p.state != Person.FLEE and Clock.boost <= 1.0
	if not _seat_exit:
		if not calm or not _seat_pos.is_finite() or anim.lod > 1 or not SeatExit.fits(_seat_pos, p.pos):
			_forget_seat()
			return false
		_seat_exit = SeatExit.new(anim, _seat_pos, _seat_yaw, p.pos)
		p.pos = Vector3(_seat_exit.to.x, p.pos.y, _seat_exit.to.z)
		p.rising = _seat_exit.length()
	elif not calm:
		_forget_seat()
		return false
	var done := _seat_exit.step(delta)
	global_position = _seat_exit.pos
	rotation.y = _seat_exit.yaw
	_last_pos = global_position
	_face(p, pose, delta)
	if done:
		_forget_seat()
	anim.update(delta)
	return true


func _forget_seat() -> void:
	if _seat_exit:
		person.rising = 0.0
	_seat_exit = null
	_seat_pos = Vector3.INF


static func _lod_view(vp: Viewport) -> void:
	_lod_cam = vp.get_camera_3d() if vp else null
	if _lod_cam == null:
		return
	var r := vp.get_visible_rect()
	_lod_vh = maxf(r.size.y, 1.0)
	_lod_rect = r.grow(r.size.y * 0.12)    # folga: quem está na beirada já anima direito
	var rig := _lod_cam.get_parent() as CameraRig
	_lod_focus = rig.focus if rig else _lod_cam.global_position


func _anim_lod() -> int:
	return lod_for(anim, global_position, head_h, get_viewport())


## 0 = perto da câmera (rosto e dedos), 1 = todo quadro, 2/3 = pula quadros, 4 = fora da tela.
static func lod_for(an: HumanAnimator, pos: Vector3, h: float, vp: Viewport) -> int:
	var fr := Engine.get_process_frames()
	if fr != _lod_frame:
		_lod_frame = fr
		_lod_view(vp)
	if _lod_cam == null or not is_instance_valid(_lod_cam):
		return 0
	var c := pos + Vector3(0, h * 0.5, 0)
	if _lod_cam.is_position_behind(c) or not _lod_rect.has_point(_lod_cam.unproject_position(c)):
		return 4
	var px_m := 0.0
	if _lod_cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		px_m = _lod_vh / maxf(_lod_cam.size, 0.1)
	else:
		var dc := maxf(_lod_cam.global_position.distance_to(c), 0.1)
		px_m = _lod_vh / (2.0 * dc * tan(deg_to_rad(_lod_cam.fov) * 0.5))
	var px := h * px_m
	var d := Vector2(c.x - _lod_focus.x, c.z - _lod_focus.z).length()
	# quem conversa perto do foco (ou olha para o interlocutor) mantém o rosto
	if px >= 140.0 or an.get("focused") == true or (an.talking and d < 22.0):
		return 0
	var lvl := 1 if d < 22.0 else (2 if d < 45.0 else 3)
	if px < 36.0:
		lvl = maxi(lvl, 2)
	return lvl


## Antecipa a esquina pelo próximo trecho do caminho. Um degrau ou dois
## pontos coincidentes não devem atrair o olhar para uma direção arbitrária.
static func route_turn(p: Person, heading: float, speed: float) -> float:
	var target := p.yaw
	if p.path_i >= 0 and p.path_i + 1 < p.path.size():
		var corner := p.path[p.path_i]
		var distance := p.pos.distance_squared_to(corner)
		var reach := clampf(0.55 * speed, 0.45, 1.7)
		if distance < reach * reach:
			var next := p.path[p.path_i + 1] - corner
			if next.x * next.x + next.z * next.z > 0.01:
				var amount := 1.0 - smoothstep(0.0, reach * reach, distance)
				target = lerp_angle(target, atan2(next.x, next.z), amount)
	return clampf(angle_difference(heading, target), -0.76, 0.76)


func _idle_pose(p: Person) -> String:
	# O ponto de ônibus não garante parede ou parapeito junto ao morador.
	# As poses de apoio ficam reservadas a lugares com apoio de verdade.
	if p.id % 3 == 0:
		return "celular"
	return "em_pe"


func _face(p: Person, pose: String, delta: float) -> void:
	## O rosto acompanha o que a pessoa sente e se a boca está numa conversa.
	var smile := 0.0
	var talking := pose in ["conversar", "em_pe_falando", "sentar_falando", "telefone"]
	if p.mind != null:
		var m := p.mind as Mind
		smile = float(m.emo.get("alegria", 0.0)) - float(m.emo.get("raiva", 0.0)) * 0.85 - float(m.emo.get("tristeza", 0.0)) * 0.7 - float(m.emo.get("medo", 0.0)) * 0.35
		if String(p.goal.get("act", "")) == "conversar":
			talking = true
	var k := clampf(delta * 4.0, 0.0, 1.0)
	anim.smile = lerpf(anim.smile, clampf(smile, -1.0, 1.0), k)
	var voices: Voices = sim.life.game.get("voices") if sim and sim.life else null
	anim.mouth = voices.mouth(p) if voices else -1.0
	anim.talking = talking or anim.mouth > 0.0 or p.line != ""


## Saindo do lugar de quem dirige porque alguém tomou o veículo: rendido, com as mãos para o alto;
## arrancado, uma mão ainda procura o volante e a outra protege o rosto.
func _lose_seat(v: Vehicle, st: Dictionary, progress: float) -> void:
	var up := String(v.get_meta("driver_mood", "arrancado")) == "rendido"
	var brace := sin(PI * progress)
	var out := smoothstep(0.35, 0.85, progress)
	var hands := {}
	var h := float(st["h"])
	for s: int in [1, -1]:
		if up:
			var y := lerpf(minf(h + 0.74, float(st.get("ceiling", 9.0)) - 0.16), 1.62, out)
			hands[s] = [Vector3(s * lerpf(0.24, 0.32, out), y, lerpf(0.30, 0.16, out)), Vector3(0, 1, 0.12), Vector3(-s, 0, 0), 1.0, Vector3(s, -0.6, 0.2)]
		else:
			var grab: Vector3 = st.get("wheel_center", Vector3(0, h + 0.5, 0.4)) + Vector3(s * 0.17, 0.02, -0.08)
			var guard := Vector3(s * 0.10 + 0.05, lerpf(h + 0.62, 1.42, out), 0.34)
			hands[s] = [grab.lerp(guard, smoothstep(0.08, 0.4, progress)), Vector3(0, 0.8, 0.7), Vector3(-s, 0.2, 0), 1.0 - 0.55 * smoothstep(0.75, 1.0, progress), Vector3(s, -0.8, 0)]
	if st.has("moto"):
		anim.mount_moto(st, -float(v.get_meta("boarding_side", 1.0)), 1.0 - progress, -14.0 * brace if not up else 0.0, hands, 0.0)
	else:
		anim.car_transition(st, 1.0, 1.0 - progress, 0.0 if up else brace, 0.0 if up else brace * 0.48, 0.0, hands)


## Dentro de um veículo: o corpo vai preso ao lugar (banco do motorista, do passageiro, em pé
## no corredor do ônibus), na pose do lugar, sem colisão própria (quem bate é o veículo).
func _ride_tick(delta: float) -> void:
	var p := person
	var o: Variant = p.ride.get("v")
	if not is_instance_valid(o):
		return
	var v := o as Vehicle
	if v == null or v.parts == null:
		return
	var seats: Array = v.parts.seats
	var si := int(p.ride.get("seat", 0))
	if si < 0 or si >= seats.size():
		return
	var st: Dictionary = seats[si]
	_cap.disabled = true
	if v.has_meta("driver_exit") or p.ride.has("exiting"):
		var progress := VehicleCrew.driver_exit(v, p, st)
		if progress >= 0.0:
			global_transform = VehicleCrew.exit_transform(v, st, progress)
			_last_pos = global_position
			_lose_seat(v, st, progress)
			anim.update(delta)
			return
	global_transform = v.parts.root.global_transform * Transform3D(Basis(Vector3.UP, float(st.get("yaw", 0.0))), st["p"])
	_last_pos = global_position
	if st.has("ceiling"):
		anim.wheel_turn = v.steering_angle() if v.parts.steering else 0.0
		if st.get("capacete", false):
			RiderHelmet.put_on(body, p.id, false, String(p.get_meta("capacete", "")))
		anim.sit_in_car(st)
		anim.update(delta)
		return
	if st.has("moto"):
		RiderHelmet.put_on(body, p.id, st["moto"]["estilo"] == "scooter", "#e9eaea" if v.is_police else "")
		anim.ride_moto(st, v.speed, v.front_angle())
		anim.update(delta)
		return
	var h := float(st.get("h", 0.0))
	if h > 0.0:
		anim.seat_h = h
	anim.speed = 0.0
	anim.set_pose(String(st.get("pose", "sentado")), 0.3)
	anim.update(delta)


## Derruba o corpo: liga o ragdoll e segura a pessoa no chão enquanto ele cai e rola.
func knock_down(impulse: Vector3) -> void:
	if ragdoll == null:
		if _active_ragdolls >= MAX_RAGDOLLS:
			anim.set_pose("caido", 0.15)
			_down_pose = "caido"
			if person.alive() and person.goal.get("act", "") != "nocaute":
				sim.fall_down(person, 4.0)
			return
		var kg := Anatomy.kg(person.looks)
		ragdoll = Ragdoll.build(body.get_node("esqueleto"), kg)
		_ragdoll_skip_severed()
	if not ragdoll.active:
		_active_ragdolls += 1
	ragdoll.start(impulse)
	_rag_t = 0.0
	_cap.disabled = true
	if person.alive() and not person.goal.get("act", "") in ["nocaute", "ferido_grave"]:
		sim.fall_down(person, 4.0)


func _ragdoll_tick(delta: float) -> void:
	_rag_t += delta
	var pel := ragdoll.pelvis_position()
	# a pessoa da simulação acompanha onde o corpo foi parar
	person.pos = Vector3(pel.x, person.pos.y, pel.z)
	if not person.alive():
		if _rag_t > 6.0 and ragdoll.speed() < 0.15:
			_end_ragdoll(true)
		return
	var lying: bool = person.goal.get("act", "") in ["nocaute", "caido_chao"]
	if _rag_t > 2.2 and ragdoll.speed() < 0.4 or _rag_t > 6.0:
		if lying and person.goal.get("act", "") == "nocaute":
			_end_ragdoll(true)
		elif _rag_t > 2.2:
			_end_ragdoll(true)


## Desliga o ragdoll e devolve o corpo à animação, deitado onde caiu.
func _end_ragdoll(settle: bool) -> void:
	if ragdoll == null or not ragdoll.active:
		return
	var pel := ragdoll.pelvis_position()
	_active_ragdolls = maxi(_active_ragdolls - 1, 0)
	_cap.disabled = false
	if settle:
		# o corpo animado assume o lugar e a pose em que o ragdoll parou e, dali, acomoda
		# devagar na pose de caído (de costas ou de bruços), sem pular
		var up := ragdoll.face_up()
		var hd := ragdoll.head_dir()
		var fwd := -hd if up else hd
		person.pos = Vector3(pel.x, person.pos.y, pel.z)
		global_position = person.pos
		rotation.y = atan2(fwd.x, fwd.z)
		person.yaw = rotation.y
		_last_pos = person.pos
		var sk: Skeleton3D = body.get_node("esqueleto")
		var sk_world := global_transform * (body.transform * sk.transform)
		var cap := ragdoll.capture_pose(sk_world)
		ragdoll.stop()
		_down_pose = "caido" if up else "caido_brucos"
		var lying := _down_pose
		if not person.alive():
			lying = "morto" if up else "morto_brucos"
		anim.set_pose_from(lying, cap[0], cap[1], 0.45)
		anim.update(0.016)
		return
	ragdoll.stop()


## A pessoa estava no chão e a simulação já a liberou: hora de levantar de verdade.
func _should_get_up() -> bool:
	if _down_pose == "" or not person.alive():
		return false
	var act: String = person.goal.get("act", "")
	return not (person.state == Person.ACT and act in ["caido_chao", "nocaute", "ferido_grave"])


## Levantar animado (de costas: senta, ajoelha, fica de pé; de bruços: flexão, de quatro,
## ajoelha). A pessoa fica parada no lugar enquanto isso; no fim o corpo anda o tanto que a
## animação levou o quadril para a frente, e a simulação segue dali.
func _getup_tick(delta: float) -> void:
	var gp := "levantar_costas" if _down_pose == "caido" else "levantar_brucos"
	if _getup_t <= 0.0:
		_getup_t = HumanAnimator.pose_length(gp)
		_getup_pos = global_position
		anim.set_pose(gp, 0.2)
		anim.speed = 0.0
	_getup_t -= delta
	person.pos = _getup_pos
	global_position = _getup_pos
	if _getup_t <= 0.0:
		_getup_t = 0.0
		_down_pose = ""
		var off := global_transform.basis.z * HumanAnimator.getup_offset(gp, anim.H)
		off.y = 0.0
		person.pos = _getup_pos + off
		global_position = person.pos
		_last_pos = person.pos
		anim.set_pose("em_pe", 0.25)
		anim.shift_root(Vector3(0, 0, HumanAnimator.getup_offset(gp, anim.H)))
	anim.update(delta)


var _seat_exit: SeatExit             # levantando do assento e saindo dele
var _seat_pos := Vector3.INF         # onde estava sentada no último quadro
var _seat_yaw := 0.0
var _push_next := 0                  # ms: próximo empurrão de carro que conta (reclamar, cair)


## Um carro encostou devagar (abaixo de ~11 km/h): a pessoa é empurrada à frente dele, perde o
## equilíbrio e reclama; acima de ~6 km/h ou se a pessoa já estava cambaleando, vai ao chão.
## Criança e adolescente não são empurrados (ActionGate): saem da frente e o carro para.
func pushed_by_vehicle(v: Vehicle, dir: Vector3, spd: float) -> void:
	var p := person
	if not p.alive() or (ragdoll and ragdoll.active) or _getup_t > 0.0:
		return
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else v.global_transform.basis.z
	var driver: Variant = {"age": 30, "player": v.driver_id == -2}
	if not ActionGate.allows("empurrao_carro", driver, p):
		# sai da frente para o lado e o carro fica parado
		var side := dir.cross(Vector3.UP).normalized()
		if side.dot(global_position - v.global_position) < 0.0:
			side = -side
		var now0 := Time.get_ticks_msec()
		if now0 >= _push_next or spd > 3.0:
			# rápido: pula de lado na hora, longe o bastante para o carro passar
			_push_next = now0 + 700
			p.pos += side * (0.6 + minf(spd * 0.12, 1.6))
			global_position = p.pos
			p.fear = maxf(p.fear, 0.6)
			if p.line == "":
				p.say(sim._line("empurrado_carro"), 2.5)
		return
	# vai junto com o para-choque, um pouco à frente (o carro não para nela como num muro)
	p.pos += dir * (spd / 60.0 + 0.01)
	global_position = p.pos
	var now := Time.get_ticks_msec()
	if now < _push_next:
		return
	_push_next = now + 700
	p.fear = maxf(p.fear, 0.5)
	if p.line == "":
		p.say(sim._line("empurrado_carro"), 2.5)
	if spd > 1.7 or anim.action == "cambalear":
		hit(clampf(spd * 2.0, 1.0, 6.0), v.global_position, "empurrao_carro", (dir * 1.6 + Vector3.UP * 0.4) * spd * 45.0)
		v.pushed_person.emit(self, true)
	else:
		anim.play_action("cambalear")


func getting_up() -> bool:
	return _getup_t > 0.0


func _exit_tree() -> void:
	if _job:
		_job.drop()      # não deixa tarefa solta na fila
		_job = null
	if ragdoll and ragdoll.active:
		_active_ragdolls = maxi(_active_ragdolls - 1, 0)


## A areia e o mato freiam a pessoa. Usa o avanço horizontal observado para
## a passada, sem transformar uma correção de posição em corrida.
static func step_speed(p: Person, moved: float, delta: float) -> float:
	if p.state != Person.WALK and p.state != Person.FLEE:
		return 0.0
	var intended := (SimWorld.RUN if p.running else SimWorld.WALK) * p.pace
	return minf(intended, moved / maxf(delta, 0.001))


func hit(dmg: float, from: Vector3, action := "soco", impulse := Vector3.ZERO) -> void:
	var was_alive := person.alive()
	var applied := sim.hurt(person, dmg, from, true, action)
	if applied <= 0.0:
		return
	# cai de verdade (ragdoll): carro, objeto arremessado, golpe forte, nocaute ou morte
	var strong := applied >= 18.0 or action in ["atropelamento", "arremesso", "tiro", "empurrao_carro"]
	var down: bool = not person.alive() or person.goal.get("act", "") == "nocaute"
	if strong or down or (was_alive and not person.alive()):
		var dir := global_position - from
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else -global_transform.basis.z
		if impulse == Vector3.ZERO:
			impulse = (dir * 2.2 + Vector3.UP * 0.6) * minf(applied, 60.0) * 1.2
		knock_down(impulse)
	else:
		anim.play_action("cambalear")


# ------------------------------------------------------------------ armas e ferimentos

## O corpo reage a um acerto já aplicado por `Wounds` (tiro, golpe, explosão, objeto): cambaleia
## ou cai de verdade (ragdoll), com o impulso no osso atingido.
func on_hit_physics(dmg: float, from: Vector3, action: String, dir: Vector3, hit: Dictionary) -> void:
	var down: bool = not person.alive() or person.goal.get("act", "") in ["nocaute", "ferido_grave"]
	var strong := dmg >= 26.0 or action in ["explosao", "atropelamento", "arremesso"] and dmg >= 10.0
	if ragdoll and ragdoll.active:
		var bi := int(hit.get("osso", 0))
		var pb: PhysicalBone3D = ragdoll.bones.get(bi, ragdoll.bones.get(Bn.RAIZ))
		if pb:
			pb.apply_central_impulse(dir.normalized() * minf(dmg, 120.0) * 0.12)
		return
	if strong or down:
		var d := dir
		d.y = 0.0
		d = d.normalized() if d.length() > 0.01 else (global_position - from).normalized()
		var impulse := (d * 1.6 + Vector3.UP * 0.35) * minf(dmg, 90.0) * (1.6 if action == "explosao" else 1.0)
		knock_down(impulse)
		if ragdoll and ragdoll.active:
			var bi2 := int(hit.get("osso", 0))
			if ragdoll.bones.has(bi2):
				(ragdoll.bones[bi2] as PhysicalBone3D).apply_central_impulse(d * minf(dmg, 90.0) * 0.08)


## Perdeu um membro: larga a arma se foi a mão que a segurava; perna perdida derruba.
func on_severed(cut: int, impulse: Vector3) -> void:
	if cut in [Bn.BRACO_D, Bn.ANTEBRACO_D, Bn.MAO_D] and held:
		held.queue_free()
		held = null
		weapon_def = {}
	if cut in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D, Bn.PE_E, Bn.PE_D] and not (ragdoll and ragdoll.active):
		knock_down(impulse * 0.5)


func _ragdoll_skip_severed() -> void:
	if not person.has_meta("membros_perdidos"):
		return
	for c: int in person.get_meta("membros_perdidos"):
		for bi: int in Wounds.subtree(c):
			if ragdoll.bones.has(bi):
				var pb: PhysicalBone3D = ragdoll.bones[bi]
				pb.collision_layer = 0
				pb.collision_mask = 0


## Põe (ou tira) uma arma na mão do morador.
func arm_with(weapon_id: String) -> void:
	weapon_def = DB.weapons.get(weapon_id, {})
	if anim:
		anim.hold = String(weapon_def.get("empunhadura", "")) if weapon_def.size() > 0 else ""
	if body:
		held = HeldWeapon.equip(body, weapon_def)


var _gun: Weapon
var _gun_rng := RandomNumberGenerator.new()


## Só quem participa de uma briga recebe um lutador. O restante da multidão
## continua usando a simulação de rotina e a animação por distância.
func can_fight(pl: Player) -> bool:
	return not hidden_by_cut and not is_queued_for_deletion() and person.alive() \
		and _getup_t <= 0.0 and not (ragdoll and ragdoll.active) and person.ride.is_empty() \
		and person.state != Person.AWAY and person.health > 1.0 \
		and person.goal.get("act", "") not in ["nocaute", "ferido_grave", "caido_chao"] \
		and ActionGate.allows("soco", pl, person)


func exchange(pl: Player, region: String) -> void:
	if not can_fight(pl):
		return
	if not _duelist:
		_duelist = Fighter.new()
		_duelist.set_profile(person)
	var dir := (global_position - pl.global_position).normalized()
	var result := pl.fighter.resolve(_duelist, region, global_basis.z.dot(-dir) > 0.24)
	if result.dano <= 0.0:
		_reply_time = 0.04
		return
	var dmg := minf(result.dano, person.health - 1.0)
	if sim.hurt(person, dmg, pl.global_position, true, "soco") <= 0.0:
		return
	var down := person.health <= 1.0
	if down and person.goal.get("act", "") != "nocaute":
		sim.knock_out(person)
	if down or result.queda:
		_duelist.cancel()
		_duelist.pose(anim)
		knock_down((dir + Vector3.UP * 0.19) * 39.0)
		return
	if not result.defendido:
		_duelist.displace(pl.fighter.move, global_position - pl.global_position, pl.fighter.weight)
		anim.play_action(_duelist.reaction(region), 1.0, 0.22)
	# A agressão já passou por testemunhas, memória, medo e fuga em SimWorld.
	# Só quem decide se defender interrompe essa fuga para enfrentar o jogador.
	if not _duelist.will_reply(person):
		_duelist.cancel()
		_duelist.pose(anim)
		return
	sim.fight_back(person, pl.global_position)
	person.goal.act = "duelo"
	person.label = "Em guarda · " + _duelist.style_name()
	person.act_until = Clock.minutes + 6.0
	_reply_time = 0.28 + (person.id % 13) * 0.024
	if held:
		arm_with("")


func _duel_step(delta: float, pl: Player) -> String:
	if pl == null or hidden_by_cut or pl.mode != Player.FOOT or pl._thrown_t > 0.0 \
			or pl.swim.state >= Swimmer.SWIM or not ActionGate.allows("soco", person, pl):
		_leave_duel()
		return "em_pe"
	var to := pl.global_position - global_position
	if to.length_squared() > 3.7 * 3.7 or absf(to.y) > 0.67:
		_leave_duel()
		return "em_pe"
	to.y = 0.0
	var dist := to.length()
	if dist > 0.05:
		person.yaw = atan2(to.x, to.z)
	var front := global_basis.z.dot(to.normalized()) > 0.72
	_reply_time -= delta
	var guard := ""
	var correction := _duelist.take_step(delta)
	if correction != Vector3.ZERO:
		_duel_move(correction)
	elif front and _duelist.move == "" and _duelist.stagger <= 0.0:
		var danger := pl.fighter.move != "" and pl.fighter.elapsed < pl.fighter.length * 0.55
		if dist > 0.82:
			_duel_move(to.normalized() * minf(delta * 1.25, dist - 0.77))
		elif _reply_time <= 0.0 and _duelist.stamina > 0.23 and not danger:
			_exchange_count += 1
			_duelist.request((_exchange_count + person.id) % 3 == 0)
			_reply_time = _duelist.length + 0.27 + (person.id % 5) * 0.09
		elif danger and pl.fighter.elapsed > 0.10 + (person.id % 4) * 0.03:
			guard = "baixa" if (person.id + _exchange_count) % 3 == 0 else "alta"
	_duelist.tick(delta, guard)
	_duelist.active = 1.0
	_duelist.pose(anim)
	return "andar" if person.pos.distance_squared_to(global_position) > 0.00001 else "em_pe"


## Só o passo curto da disputa. Confere chão, paredes e presença de outro
## morador antes de avançar ou receber um empurrão.
func _duel_move(step: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var pos := global_position + step
	var floor_ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.28, pos - Vector3.UP * 0.35, 1)
	var floor_hit := space.intersect_ray(floor_ray)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.72:
		return
	var mask := 1 | 2 | 4 | 8 | 32 | PhysProp.LAYER_PROP
	var wall_ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, pos + Vector3.UP + step.normalized() * 0.28, mask)
	wall_ray.exclude = [get_rid()]
	if space.intersect_ray(wall_ray).is_empty():
		person.pos = Vector3(pos.x, floor_hit.position.y, pos.z)


func _leave_duel() -> void:
	_duelist.cancel()
	_duelist.pose(anim)
	person.state = Person.IDLE
	person.pose = "em_pe"
	person.goal = {}


func _duel_contact(pl: Player) -> void:
	if not pl or _duelist.move == "" or _duelist.struck or pl._thrown_t > 0.0:
		return
	var impact := _duelist.sweep(self, [pl])
	if impact.is_empty():
		return
	var front := pl.global_basis.z.dot((global_position - pl.global_position).normalized()) > 0.24
	var result := _duelist.resolve(pl.fighter, impact.regiao, front)
	if result.dano > 0.0:
		if not result.defendido:
			pl.fighter.displace(_duelist.move, pl.global_position - global_position, _duelist.weight)
		pl.receive_blow(result.dano, global_position, result.queda, impact.regiao)
	else:
		anim.play_action("cambalear", 1.0, 0.26)


## Revidando: saca a arma do morador, vira para o jogador e atira (a mesma balística de todos).
func _fight_tick(delta: float) -> void:
	if person.weapon == "" or not person.is_adult():
		return
	if weapon_def.get("id", "") != person.weapon:
		arm_with(person.weapon)
		_gun = Weapon.make(person.weapon, _gun_rng)
		_gun_rng.seed = person.id * 7 + 3
	var pl: Node3D = get_tree().get_first_node_in_group("jogador") if is_inside_tree() else null
	var target: Vector3 = person.goal.get("pos", global_position)
	if pl:
		target = pl.global_position
	var to := target - global_position
	to.y = 0.0
	if to.length() > 0.1:
		person.yaw = atan2(to.x, to.z)
	anim.aiming = true
	var from := held.muzzle() if held else global_position + Vector3(0, 1.4, 0)
	var aim_at := target + Vector3(0, 1.2, 0)
	anim.aim_pitch = rad_to_deg(atan2(aim_at.y - from.y, Vector2(aim_at.x - from.x, aim_at.z - from.z).length()))
	if held:
		held.place(aim_at - from, true, global_transform.basis.z)
	if _gun == null:
		return
	_gun.tick(delta)
	if _gun.is_melee():
		return
	if _gun.reload_len > 0.0 and not _gun.reloading():
		_gun.finish_reload(99)
		_gun.reload_len = 0.0
	elif _gun.mag <= 0 and not _gun.reloading():
		anim.play_action("recarregar", 1.0, _gun.start_reload(99))
		return
	if _gun.pull(true, _gun_rng) == 1:
		_gun.pull(false, _gun_rng)
		_gun.cool = maxf(_gun.cool, _gun_rng.randf_range(0.5, 1.2))
		var spread := 3.5 + to.length() * 0.15 + _gun.bloom
		var r := Ballistics.fire(_gun, self, {"age": person.age}, from, (aim_at - from).normalized(), spread, _gun_rng, [get_rid()])
		if held:
			held.flash_now()
		anim.play_action("disparo")
		if GoreFx.current:
			GoreFx.current.add_child(_tracer(from, r["fim"]))
		sim.scare(global_position, 30.0, "disparo", false)
		Bus.noise.emit(global_position, 30.0, "disparo", self)


static func _tracer(a: Vector3, b: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.5)
	im.surface_begin(Mesh.PRIMITIVE_LINES, m)
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)
	im.surface_end()
	mi.mesh = im
	mi.ready.connect(func() -> void: mi.get_tree().create_timer(0.06).timeout.connect(mi.queue_free))
	return mi
