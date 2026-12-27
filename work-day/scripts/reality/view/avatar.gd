extends Node3D


const Screen = preload("res://scripts/reality/view/avatar_screen.gd")
const Presentation = preload("res://scripts/reality/sim/presentation.gd")
## Corpo de um participante na tela. Só espelha o que a simulação manda (`st`): anda até o ponto com
## o passo ligado à velocidade, vira antes de andar, senta, levanta, deita, dança, chora, abraça.
## A montagem do corpo e a troca de roupa acontecem em outra thread; o corpo velho fica até o novo
## estar pronto. API e campos de `st` em docs/reality/CONTRATOS.md.
##
## Convenções: sentado, `pos` é o centro do assento e `seat` a altura dele; deitado, `pos` é onde fica
## o quadril (cabeça para trás do yaw) e `seat` a altura do colchão; na água, `pos.y` é a lâmina.

const Cover = preload("res://scripts/reality/view/avatar_cover.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const Emotion = preload("res://scripts/reality/view/avatar_emotion.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Props = preload("res://scripts/reality/view/avatar_props.gd")
const Pair = preload("res://scripts/reality/view/pair_motion.gd")
const Dance = preload("res://scripts/reality/view/dance.gd")
const SkinMat = preload("res://scripts/reality/view/avatar_skin.gd")

const CHAIR_STEP := 0.30           # para na frente da cadeira e recua ao sentar
const EDGE := 0.50                 # de quem está em pé ao lado da cama até onde o quadril senta
const DEFAULTS := {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "em_pe", "moving": false, "visible": true, "talking": false,
	"emotion": "neutro", "emo_w": 0.0, "energy": 0.8, "stress": 0.2, "seat": -1.0, "prop": "", "look_at": Vector3.INF, "sweat": 0.0,
	"drunk": 0.0, "warp": false, "pair": {}, "door": Vector3.INF, "gate": Vector3.INF, "out": 0.0, "lag": 0.0, "pace": 0.0}
const SEAT_H := {"sentado_borda": 0.0, "dormir": 0.5, "deitado": 0.5, "sol": 0.36, "deitado_junto": 0.56, "abdominal": 0.05, "supino": 0.495}

static var view_cam: Camera3D = null
## Distâncias (m) em que a animação passa a pular quadros e em que o rosto desliga.
static var lod_m: Array = [14.0, 24.0, 38.0, 55.0]
static var face_m := 14.0
static var party_beat := 0.0
static var plan: OfficeLayout       # a planta, para o desvio não empurrar ninguém para dentro da parede
static var crowd: Array = []       # todos os corpos em cena, para um desviar do outro
static var _beat_owner := 0
static var _beat_frame := -1

var _traits: Dictionary = {}
var looks: Dictionary = {}
var seed_v := 0
var anim: Anim
var _contact := preload("res://scripts/reality/view/foot_contact.gd").new()
var body: Node3D
var outfit_id := ""
var head_h := 1.7
var selected := false              # em destaque: sempre na qualidade máxima
var dance_style := ""
var sim_pos := Vector3.ZERO        # o que a simulação mandou (o par lê daqui)
var sim_yaw := 0.0
var _emo := Emotion.new()
var _persona := {}                  # traços que mudam o jeito de se mexer (st["persona"])
var _props: Node3D
var _mesh: MeshInstance3D
var _job: Job
var _uniforms := {}
var _priority := false
var _wanted := ""
var _screen: Screen
var _curtain := 0.0
var _transition := false
var _visual: Dictionary = {}
var _revision := 0
var _model_version := 0
var _clothes := false
var _pose := ""
var _yaw := 0.0
var _yaw_v := 0.0
var _speed := 0.0
var _vel := Vector3.ZERO
var _ground := Vector3.ZERO        # m/s de verdade neste quadro, no tempo da animação
var _shown := false
var _chair := 0.0                  # 0 em pé na frente da cadeira, 1 sentado nela
var _turning := 0.0
var _left_seat := Vector3.INF
var _round := {}                   # cadeira com encosto entre a pessoa e o assento: {p, f, s} para dar a volta
var _wet := 0.0
var _foam := 0.0
var _cover: Cover
var _gate := {}                    # beirada da cama para onde a simulação mandou, no mesmo formato
var _getting_up := false
var _pace := 0.0                   # m/s que a simulação (ou o jogador correndo) pede
var _lag := 0.0                    # metros de caminho que faltam até onde a simulação já está
var _bed := {}                     # cama onde está deitado: {g: onde fica em pé, y: para onde olha ali}
var _rise := 0.0                    # segundos que faltam para terminar de sair da água
var _alive := Vector4.ZERO         # rubor, lágrima, suor, cansaço (ver reality_body)
var _pair_w := 0.0
var _was := 0.0
var _ghost := false
var _pair_t := -1.0
var _pair_kind := ""


## Corpo montado fora da thread principal, já com as medidas de volume usadas nos abraços.
class Job extends RefCounted:
	var looks: Dictionary
	var id := ""
	var revision := 0
	var _out: Dictionary = {}
	var _task := -1

	func _run() -> void:
		_out = Body.build_arrays(looks) if Body.available() else HumanBuilder.build_arrays(looks)
		(_out["j"] as Dictionary)["vg"] = measure(_out)
	func start(priority := false) -> void:
		HumanBuilder.warm_up()
		Body.available()
		_task = WorkerThreadPool.add_task(_run, priority, "corpo do reality")
	func done() -> bool:
		return _task < 0 or WorkerThreadPool.is_task_completed(_task)

	func take() -> Dictionary:
		drop()
		return HumanBuilder.finish(_out)
	func drop() -> void:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1

	## Volume real do corpo vestido, em metros a partir da coluna: torax, ventre, costas, largura.
	static func measure(b: Dictionary) -> Dictionary:
		var j: Dictionary = b["j"]
		var H := float(j["H"])
		var g: Array = b["bones"] if b.has("bones") else HumanBuilder.joint_positions(j)
		var chest: Vector3 = g[HumanBuilder.PEITO]
		var waist: Vector3 = g[HumanBuilder.COLUNA]
		var sx := float(j.get("sh_x", 0.17)) * 0.62
		var hi := lerpf(chest.y, (g[HumanBuilder.PESCOCO] as Vector3).y, 0.45)
		var lo := float(j.get("crotch", 0.47 * H)) + 0.02
		var out := {"torax": 0.0, "costas": 0.0, "ventre": 0.0, "largura": 0.0}
		for sf: Dictionary in b["surfaces"]:
			if sf.has("card") and not str(sf["card"]).begins_with("roupa"):
				continue
			var vs: PackedVector3Array = (sf["arrays"] as Array)[Mesh.ARRAY_VERTEX]
			for i in range(0, vs.size(), 3):
				var v := vs[i]
				if v.y > hi or v.y < lo:
					continue
				var ax := absf(v.x)
				if ax < sx:
					if v.y > waist.y:
						out["torax"] = maxf(out["torax"], v.z - chest.z)
						out["costas"] = maxf(out["costas"], chest.z - v.z)
					else:
						out["ventre"] = maxf(out["ventre"], v.z - waist.z)
				if v.y < waist.y + 0.03 and v.y > lo + 0.04 and ax < 0.17 * H:
					out["largura"] = maxf(out["largura"], ax)
		out["torax"] = clampf(out["torax"], 0.05 * H, 0.17 * H)
		out["costas"] = clampf(out["costas"], 0.04 * H, 0.13 * H)
		out["ventre"] = clampf(out["ventre"], 0.045 * H, 0.21 * H)
		out["largura"] = clampf(out["largura"], 0.08 * H, 0.17 * H)
		return out


func setup(p_looks: Dictionary, p_seed: int, initial_outfit := "casual", source: Node3D = null, priority := false) -> void:
	add_child(_contact)
	looks = p_looks.duplicate(true)
	if not looks.get("jeito") is Dictionary: looks["jeito"] = {}
	seed_v = p_seed
	Wardrobe.data()
	dance_style = Dance.pick(seed_v)
	_priority = priority
	if source and source.seed_v == seed_v and source.looks == looks:
		source._poll_job()
		if source.ready_body() and source.outfit_id == initial_outfit:
			_wanted = initial_outfit
			_apply_body(source._copy_build(), initial_outfit)
			return
	set_outfit(initial_outfit)


func _copy_build() -> Dictionary:
	var src: Skeleton3D = body.get_node("esqueleto")
	var rig := Skeleton3D.new()
	rig.name = "esqueleto"
	for i in src.get_bone_count():
		rig.add_bone(src.get_bone_name(i))
	for i in src.get_bone_count():
		rig.set_bone_parent(i, src.get_bone_parent(i))
		rig.set_bone_rest(i, src.get_bone_rest(i))
	rig.reset_bone_poses()
	return {"mesh": _mesh.mesh, "skeleton": rig, "j": body.get_meta("j").duplicate(true), "face": _uniforms.duplicate()}


func set_personality(traits: Dictionary) -> void:
	_traits = traits.duplicate()
	if anim != null: anim.manner(seed_v, _traits, looks.get("jeito", {}))


func preview_manner(values: Dictionary) -> void:
	looks["jeito"] = values.duplicate()
	if anim != null: anim.manner(seed_v, _traits, values)


func ready_body() -> bool:
	return body != null


## Troca de roupa em segundo plano. Aceita variação: "festa:3", "prova:1" (equipe).
func set_outfit(id: String) -> void:
	if id == _wanted:
		return
	_wanted = id
	if _job == null:
		_start_job()


## Aparência nova (editor, corte de cabelo): remonta com a roupa atual.
func set_looks(p_looks: Dictionary) -> void:
	looks = p_looks.duplicate(true)
	if not looks.get("jeito") is Dictionary: looks["jeito"] = {}
	if _job == null:
		_start_job()
	else:
		outfit_id = ""


func wardrobe_start(state: Dictionary, version: int) -> void:
	_visual = state
	_model_version = version


func sync_wardrobe(p: RefCounted, st: Dictionary, dt: float, game: Node) -> void:
	var state: Dictionary = p.habits.get("visual", {})
	var body_change: bool = _model_version != p.look_rev and (p.act.get("id", "") in ["dormir", "banho"] or st.warp)
	var clothes: bool = p.outfit != _wanted or state.get("tecido", 0) != _visual.get("tecido", 0)
	if clothes or body_change or state.get("chave", 0) != _visual.get("chave", 0):
		if body_change:
			looks = p.looks.duplicate(true)
			_model_version = p.look_rev
		_revision += 1
		_visual = state
		_wanted = p.outfit
		_clothes = (_clothes or clothes) and body != null
		if _job == null: _start_job()
	if not _clothes and _curtain <= 0.0: return
	var safe: bool = not st.warp and st.visible and st.pose == "em_pe" and not st.moving and st.pair.is_empty() and _shown and _pose == "em_pe"
	if safe:
		safe = position.distance_squared_to(st.pos) < 0.01 and Screen.fits(game.house.layout, position, game._nearby(p.id, position))
	if safe and (_curtain > 0.0 or _clothes):
		if not _screen:
			_screen = Screen.new()
			add_child(_screen)
		_transition = _clothes
		_curtain = move_toward(_curtain, 1.0 if _clothes else 0.0, minf(dt, 0.08) * 1.88)
		_screen.open(smoothstep(0, 1, _curtain))
	else:
		_transition = false
		_curtain = 0.0
		if _screen: _screen.open(0)


func _start_job() -> void:
	_job = Job.new()
	_job.id = _wanted
	_job.revision = _revision
	_job.looks = Wardrobe.outfit(looks, seed_v, _wanted)
	Presentation.apply_style(_job.looks, _visual, _wanted)
	_job.start(_priority)


func _poll_job() -> void:
	if _job == null or not _job.done():
		return
	if _job.revision != _revision:
		_job.drop()
		_start_job()
		return
	if _transition and _curtain < 1.0: return
	_clothes = false
	_transition = false
	var built := _job.take()
	var id := _job.id
	_job = null
	_apply_body(built, id)


func _apply_body(built: Dictionary, id: String) -> void:
	_uniforms = built.get("face", {})
	var fresh := HumanBuilder.assemble(built)
	SkinMat.apply(fresh)
	add_child(fresh)
	var old := anim
	var next := Anim.new()
	next.setup(fresh.get_node("esqueleto"), fresh.get_meta("j"), seed_v)
	next.set_persona(_persona if not _persona.is_empty() else {"idade": looks.get("idade", 30)})
	next.manner(seed_v, _traits, looks.get("jeito", {}))
	if old != null:
		# continua no mesmo instante da animação: a roupa muda, o gesto não pula
		for k: String in ["t", "pose_t", "gait", "wash", "quick", "_phase", "beat", "dance_style", "pose", "_from_pose", "_blend", "_fade", "_cur_root", "_from_root",
				"seat_h", "lie_h", "speed", "_walk_k", "emo", "energy", "stress", "look_target", "_look_now", "look_w", "gaze", "_seal", "_last_speed", "_push", "_load", "_recovery_phase", "subtext", "lips", "drunk", "cry", "laugh",
				"react", "pair", "face_on", "lod", "talking", "chair_slide", "_curl_now", "tempo"]:
			next.set(k, old.get(k))
		next._cur_rot = old._cur_rot.duplicate()
		next._from_rot = old._from_rot.duplicate()
	anim = next
	anim.dance_style = dance_style
	anim.snap_pose(anim.pose if old != null else "em_pe")
	if old != null:
		anim.feet.take(old.feet)
	if body != null:
		body.queue_free()
		body.visible = false
	body = fresh
	_mesh = body.get_node("esqueleto/malha")
	_props = Props.new()
	_props.name = "objetos"
	body.get_node("esqueleto").add_child(_props)
	outfit_id = id
	head_h = float((body.get_meta("j") as Dictionary).get("H", 1.7))
	if _wanted != id:
		_start_job()


func _enter_tree() -> void:
	if not self in crowd:
		crowd.append(self)


func _exit_tree() -> void:
	crowd.erase(self)
	if _job != null and is_queued_for_deletion():
		_job.drop()
		_job = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _job != null:
		_job.drop()
		_job = null


# ------------------------------------------------------------------ quadro

func tick(state: Dictionary, dt_jogo: float, dt_real: float) -> void:
	_poll_job()
	var st := DEFAULTS.duplicate()
	st.merge(state, true)
	dt_real = clampf(dt_real, 0.0, 0.25)
	dt_jogo = maxf(dt_jogo, 0.0)
	_advance_beat(dt_jogo)
	sim_pos = st["pos"]
	sim_yaw = float(st["yaw"])
	visible = bool(st["visible"])
	if not visible or anim == null:
		if not visible:
			_shown = false
		position = sim_pos
		rotation.y = sim_yaw
		_yaw = sim_yaw
		return
	if st.has("persona") and not is_same(st["persona"], _persona):
		_persona = st["persona"]
		anim.set_persona(_persona)
	var warp := bool(st["warp"]) or not _shown
	_shown = true
	var pose := str(st["pose"])
	var moving := bool(st["moving"])
	if moving:
		pose = "nadar" if st.get("swim", false) else "andar"
	var pd: Dictionary = st["pair"] if st["pair"] is Dictionary else {}
	_sync_pair(pd, dt_jogo, warp)
	var target := sim_pos
	var face := sim_yaw
	var other: Node3D = anim.pair.get("node") if not anim.pair.is_empty() else null
	if other != null and is_instance_valid(other) and _pair_w > 0.0 and not _floor_pose(pose):
		var pl := _pair_place(other)
		target = sim_pos.lerp(pl["pos"], _pair_w)
		target.y = sim_pos.y
		face = lerp_angle(sim_yaw, float(pl["yaw"]), _pair_w)
	_gate = {"g": st["gate"], "y": float(st["out"])} if (st["gate"] as Vector3).is_finite() else {}
	_lag = float(st["lag"])
	_pace = float(st["pace"])
	pose = _move(target, face, pose, moving, warp, dt_jogo, dt_real)
	_drive(st, pose, warp and not st.get("provador", false), dt_jogo, dt_real, other)
	if not anim.pair.is_empty(): anim.pair.erase("other")


static func _floor_pose(p: String) -> bool:
	return Anim.seated(p) or p in Anim.LYING or p in Anim.WATER or p in Anim.Acts.CHAO


## Anda até o alvo e devolve a pose possível agora (não senta enquanto ainda está chegando).
func _move(target: Vector3, face: float, pose: String, moving: bool, warp: bool, dt_jogo: float, dt_real: float) -> String:
	var seat_pose := Anim.seated(pose) and pose != "sentado_borda"
	var bed := pose in Anim.LYING or pose in Anim.MOUNT
	var fwd := Vector3(sin(face), 0, cos(face))
	if warp:
		position = target
		_yaw = face
		_yaw_v = 0.0
		_vel = Vector3.ZERO
		_speed = 0.0
		_turning = 0.0
		_rise = 0.0
		_chair = 1.0 if seat_pose else 0.0
		rotation.y = _yaw
		_bed = _gate if bed else {}
		return pose
	# deitado: ajeita-se no colchão; para sair, senta na beirada e só anda depois de ficar de pé
	var down: bool = anim.pose in Anim.LYING or anim.pose in Anim.MOUNT
	if down and (bed or not _bed.is_empty()):
		var near := Vector2(target.x - position.x, target.z - position.z).length() < 1.0
		if bed and near:
			position = position.move_toward(target, 0.35 * dt_real)
			_yaw = lerp_angle(_yaw, face, 1.0 - exp(-2.0 * dt_real))
			rotation.y = _yaw
			_vel = Vector3.ZERO
			_speed = 0.0
			return pose
		if not _bed.is_empty():
			_rebase(_bed["g"], _bed["y"])
			anim.bed_edge = {"p": Vector3(0, 0, -EDGE), "yaw": 0.0} if anim.pose in Anim.LYING else {}
			_bed = {}
			_getting_up = true
			return "em_pe"
	if _getting_up:
		_getting_up = anim._blend < 0.93 and (anim._from_pose in Anim.LYING or anim._from_pose in Anim.MOUNT)
		_vel = Vector3.ZERO
		_speed = 0.0
		_turning = 0.0
		rotation.y = _yaw
		if _getting_up:
			return "em_pe"
	var into := bed and not _gate.is_empty()
	var there := target
	var lie := face
	if into:
		target = Vector3(_gate["g"].x, target.y, _gate["g"].z)
		face = float(_gate["y"])
	# saindo da água o corpo primeiro fica de pé, depois anda: senão o quadril sobe um metro num piscar
	if pose in Anim.WATER:
		_rise = 0.0
	elif anim.pose in Anim.WATER:
		_rise = _fade(anim.pose, "em_pe")
	if _rise > 0.0:
		_rise -= dt_real
		_vel = Vector3.ZERO
		_speed = 0.0
		_turning = 0.0
		position.y = lerpf(position.y, target.y, 1.0 - exp(-3.0 * dt_real))
		rotation.y = _yaw
		return "em_pe"
	# sentado o corpo está no assento; em pé, um passo à frente dele
	var goal := target
	var here := position
	if seat_pose and _chair <= 0.0:
		goal = _around(target, fwd, here, true)
	elif not moving and _left_seat.is_finite() and _left_seat.distance_to(target) < 0.25:
		goal = Vector3(here.x, target.y, here.z)      # levantou e a simulação ainda não mandou sair
	else:
		_left_seat = Vector3.INF
		if not _round.is_empty() and _chair <= 0.0:
			goal = _leave_chair(target, here)
	var gap := goal - here
	var flat := Vector2(gap.x, gap.z).length()
	var paired := _pair_w > 0.0 and not anim.pair.is_empty()
	var want_yaw := face
	var out := pose
	var arrived := flat < (0.05 if not moving else 0.02)
	if _chair > 0.0 and not seat_pose:
		# levantando: primeiro sai do assento, depois anda
		_chair = maxf(0.0, _chair - dt_real / 1.0)
		anim.chair_slide = CHAIR_STEP if _chair > 0.0 else 0.0
		if _chair <= 0.0:
			position = here + Vector3(sin(_yaw), 0, cos(_yaw)) * CHAIR_STEP
			_vel = Vector3.ZERO
			_shift_anim(CHAIR_STEP)
			_left_seat = target if target.distance_to(here) < 0.25 else Vector3.INF
		rotation.y = _yaw
		_speed = 0.0
		return "em_pe" if moving else pose
	if not arrived or moving:
		# quem vai andar longe olha para onde vai; ajuste curto anda de lado mesmo
		if flat > 0.18 and not paired:
			var heading := atan2(gap.x, gap.z)
			want_yaw = heading if not moving or absf(angle_difference(heading, face)) > 1.2 else lerp_angle(heading, face, 0.35)
	var turn := angle_difference(_yaw, want_yaw)
	# gira primeiro: com mais de 70 graus de diferença o corpo quase não sai do lugar
	var free := 1.0 - smoothstep(0.7, 1.5, absf(turn))
	var before := _yaw
	# o corpo tem massa: a virada começa devagar, passa rápido pelo meio e assenta sem chicote
	var gain := (8.6 if flat > 0.18 else 6.6) * clampf(sqrt(dt_jogo / maxf(dt_real, 0.0001)), 1.0, 2.0)
	var pull := (turn * gain - _yaw_v * 2.0) * gain
	_yaw_v = clampf(_yaw_v + clampf(pull, -26.0 * gain / 6.6, 26.0 * gain / 6.6) * dt_real, -4.6 * gain / 6.6, 4.6 * gain / 6.6)
	if absf(_yaw_v * dt_real) > absf(turn) and signf(_yaw_v) == signf(turn):
		_yaw_v = turn / maxf(dt_real, 0.0001)
	_yaw = wrapf(_yaw + _yaw_v * dt_real, -PI, PI)
	var spin := absf(angle_difference(before, _yaw)) / maxf(dt_real, 0.0001)
	# mola com teto: alcança a simulação sem escorregar nem disparar
	var ratio := dt_jogo / maxf(dt_real, 0.0001) if dt_real > 0.0 else 1.0
	# atrasado, o corpo aperta o passo; correr mesmo só se ficou muito para trás
	var late := maxf(flat, _lag)
	var brisk := maxf(1.75, _pace * 1.12)
	var top := minf(maxf(brisk, brisk * ratio) * (1.0 + maxf(0.0, late - 1.2) * 0.10), maxf(brisk, 2.15 if late < 9.0 else 3.3) * maxf(1.0, ratio))
	# freia como gente: o quanto ainda dá para correr é o que cabe parar até lá
	var vel := Vector3(gap.x, 0, gap.z) * 6.5
	if not moving and flat > 0.02:
		vel = vel.normalized() * minf(vel.length(), sqrt(2.0 * 2.4 * flat) * maxf(1.0, ratio) + 0.05)
	if vel.length() > top:
		vel = vel.normalized() * top
	vel *= lerpf(0.06, 1.0, free) if flat > 0.18 else 1.0
	if flat > 0.35 and not paired and ratio < 4.0:
		vel += _avoid(gap.normalized() if gap.length() > 0.01 else fwd, vel.length())
		if anim.drunk > 0.15:
			# bêbado não anda em linha reta
			vel += Vector3(cos(_yaw), 0, -sin(_yaw)) * sin(anim.t * 1.35 + anim._var * 7.0) * 0.45 * anim.drunk * minf(vel.length(), 1.2)
	# arranca com o peso do corpo e freia num passo só
	var speeding := vel.length() > _vel.length()
	var push := (vel - _vel) * (1.0 - exp(-(7.0 if speeding else 12.0) * maxf(1.0, ratio) * dt_real))
	_vel += push.limit_length((4.2 if speeding else 7.5) * maxf(1.0, ratio * ratio) * dt_real) if ratio < 4.0 else push
	var step := _vel * dt_real
	if step.length() > flat:
		step = step.normalized() * flat if flat > 0.0001 else Vector3.ZERO
	position += step
	position.y = lerpf(here.y, target.y, 1.0 - exp(-9.0 * dt_real))
	rotation.y = _yaw
	var v := step.length() / maxf(dt_jogo, 0.0001) if dt_jogo > 0.0 else 0.0
	_ground = step / dt_jogo if dt_jogo > 0.0 else Vector3.ZERO
	_speed = lerpf(_speed, v, 1.0 - exp(-16.0 * dt_real))
	_turning = lerpf(_turning, clampf((spin - 0.5) / 1.6, 0.0, 1.0) if _speed < 0.25 else 0.0, 1.0 - exp(-9.0 * dt_real))
	if moving:
		return pose
	var close := flat < 0.07 and absf(angle_difference(_yaw, face)) < 0.16
	if seat_pose:
		if _chair <= 0.0:
			if not close:
				return "andar" if _speed > 0.12 else "em_pe"
			_chair = 0.001
			# daqui em diante o nó fica no assento e o corpo recua até ele
			position = target
			_vel = Vector3.ZERO
			_shift_anim(-CHAIR_STEP)
		_chair = minf(1.0, _chair + dt_real / 1.0)
		anim.chair_slide = 0.0
		return pose
	if (bed or pose == "sentado_borda") and not close:
		return "andar" if _speed > 0.12 else "em_pe"
	if into:
		var edge: Vector3 = target - Vector3(sin(face), 0, cos(face)) * EDGE - there
		edge.y = 0.0
		_bed = _gate
		_rebase(there, lie)
		anim.bed_edge = {"p": edge.rotated(Vector3.UP, -lie), "yaw": angle_difference(lie, face)} if pose in Anim.LYING else {}
		return pose
	if bed:
		anim.bed_edge = {}
	if flat > 0.12 and _speed > 0.16 and out not in Anim.WATER and not paired:
		return "andar"
	return out


## Ninguém atravessa o encosto: quem chega por trás passa entre as cadeiras e só então entra na frente do assento.
func _around(seat: Vector3, fwd: Vector3, here: Vector3, coming: bool) -> Vector3:
	var side := Vector3(fwd.z, 0, -fwd.x)
	var rel := here - seat
	var f := rel.dot(fwd)
	var sd := rel.dot(side)
	if coming and f >= 0.14 or not coming and f <= -0.40:
		return Vector3.INF if not coming else seat + fwd * CHAIR_STEP
	if _round.is_empty() or (_round["p"] as Vector3).distance_to(seat) > 0.2:
		_round = {"p": seat, "f": fwd, "s": signf(sd) if absf(sd) > 0.02 else (1.0 if get_instance_id() % 2 == 0 else -1.0)}
	var gate := seat + side * 0.36 * float(_round["s"])
	if absf(sd) < 0.27:
		return gate + fwd * (minf(f, -0.42) if coming else maxf(f, CHAIR_STEP))
	return gate + fwd * (CHAIR_STEP if coming else -0.55)


## Saindo da mesa: pelo lado, até passar do encosto. Quem vai para a frente do assento sai direto.
func _leave_chair(target: Vector3, here: Vector3) -> Vector3:
	var seat: Vector3 = _round["p"]
	var fwd: Vector3 = _round["f"]
	if here.distance_to(seat) > 1.0 or (target - seat).dot(fwd) > 0.2:
		_round = {}
		return target
	var g := _around(seat, fwd, here, false)
	if not g.is_finite():
		_round = {}
		return target
	return g


## Desvio de quem está no caminho: sai para o lado mais livre e vira o ombro ao passar.
func _avoid(dir: Vector3, v: float) -> Vector3:
	var out := Vector3.ZERO
	var side_v := Vector3(dir.z, 0, -dir.x)
	var shoulder := 0.0
	if v < 0.2:
		return out
	for o: Node3D in crowd:
		if o == self or not is_instance_valid(o) or not o.visible or absf(o.position.y - position.y) > 0.8:
			continue
		var d := o.position - position
		d.y = 0.0
		var ahead := d.dot(dir)
		var side := d.dot(side_v)
		if ahead < -0.15 or ahead > 1.35 or absf(side) > 0.62:
			continue
		if plan != null and plan.nav.is_point_solid(plan.to_cell((o.position + position) * 0.5)):
			continue                      # do outro lado da parede ou do móvel não atrapalha
		var near := (1.0 - ahead / 1.35) if ahead > 0.0 else 1.0
		var away := -signf(side) if absf(side) > 0.04 else (1.0 if get_instance_id() < o.get_instance_id() else -1.0)
		out += side_v * away * (0.62 - absf(side)) * (0.5 + near) * 2.4
		shoulder = -away * near
	if plan != null and out != Vector3.ZERO and plan.nav.is_point_solid(plan.to_cell(position + out.normalized() * 0.34)):
		out = Vector3.ZERO                # sem espaço para o lado: só vira o ombro
	anim.dodge = lerpf(anim.dodge, shoulder, 0.12)
	return out.limit_length(0.75 * v)


## Leva o nó para outro ponto e outro rumo com o corpo parado no mesmo lugar da cena.
func _rebase(to: Vector3, yaw: float) -> void:
	var turn := Quaternion(Vector3.UP, _yaw - yaw)
	var off := (position - to).rotated(Vector3.UP, -yaw)
	anim.rebase(turn, Vector3(off.x, 0, off.z))
	position = Vector3(to.x, position.y, to.z)
	_yaw = yaw
	_yaw_v = 0.0
	rotation.y = yaw
	set_meta("yaw0", yaw)
	_vel = Vector3.ZERO
	_speed = 0.0
	_turning = 0.0


## O nó pulou `z` metros para a frente: desconta do quadril para ninguém ver.
func _shift_anim(z: float) -> void:
	anim._cur_root.z -= z
	anim._from_root.z -= z


func _drive(st: Dictionary, pose: String, warp: bool, dt_jogo: float, dt_real: float, other: Node3D) -> void:
	var seat := float(st["seat"])
	if pose in Anim.LYING:
		anim.lie_h = seat if seat > 0.05 else float(SEAT_H[pose])
	elif pose == "bicicleta":
		anim.seat_h = seat if seat > 0.7 else 0.97
	elif pose == "sentado_borda":
		anim.seat_h = seat if seat >= 0.0 and seat < 0.3 else 0.0
	else:
		anim.seat_h = seat if seat > 0.2 else 0.46
	anim.speed = float(st.get("passarela", _speed)) if pose == "andar" else 0.0
	anim.accel = lerpf(anim.accel, clampf((anim.speed - _was) / maxf(dt_jogo, 0.001), -4.0, 4.0) if dt_jogo > 0.0 else 0.0, 1.0 - exp(-7.0 * dt_real))
	_was = anim.speed
	anim.tread = 2.8 * (0.5 + 0.5 * clampf(float(st.get("ritmo", 1.0)), 0.0, 1.25)) if pose == "esteira" else 0.0
	var spin := angle_difference(float(get_meta("yaw0", _yaw)), _yaw) / maxf(dt_real, 0.0001) if dt_real > 0.0 else 0.0
	set_meta("yaw0", _yaw)
	anim.yaw_rate = lerpf(anim.yaw_rate, clampf(spin, -4.0, 4.0), 1.0 - exp(-8.0 * dt_real))
	anim.step_turn = _turning if pose != "andar" else 0.0
	var ft: RefCounted = anim.feet
	ft.world = global_transform
	ft.vel = _ground
	ft.spin = spin * dt_real / dt_jogo if dt_jogo > 0.0 else 0.0
	if _ground.length() > 0.12:
		var go := _ground.normalized().rotated(Vector3.UP, -_yaw)
		ft.along = (ft.along as Vector3).lerp(go, 1.0 - exp(-9.0 * dt_real))
	else:
		ft.along = (ft.along as Vector3).lerp(Vector3(0, 0, 1), 1.0 - exp(-3.0 * dt_real))
	_ground = Vector3.ZERO
	anim.gait = anim.gait.lerp(st.get("gait", Vector3.ZERO), 1.0 if warp else 1.0 - exp(-3.6 * dt_real))
	anim.dressing = _curtain if pose == "em_pe" and not warp else 0.0
	anim.wash = float(st.get("wash", -1.0))
	anim.quick = st.get("quick", false)
	anim.energy = float(st["energy"])
	anim.stress = float(st["stress"])
	anim.drunk = lerpf(anim.drunk, clampf(float(st["drunk"]), 0.0, 1.0), 1.0 - exp(-2.0 * dt_real))
	anim.talking = bool(st["talking"])
	anim.drink = str(st["prop"]) if str(st["prop"]) != "" else "copo"
	anim.act_prop = str(st.get("act", ""))
	anim.voice = float(st.get("mouth", -1.0))
	anim.lips.line(str(st.get("words", "")) if anim.talking else "", float(st.get("phrase_t", 0.0)))
	var emotion := str(st["emotion"])
	var ew := clampf(float(st["emo_w"]), 0.0, 1.0)
	anim.emo = _emo.update(emotion, ew, anim.energy, anim.drunk, dt_real, warp)
	anim.subtext.step(anim, pose, str(st.get("clima", "")), dt_jogo, warp)
	anim.emo = anim.subtext.facial(anim.emo)
	anim.react.update(dt_real if dt_jogo > 0.0 else 0.0)
	var extra: Dictionary = anim.react.face()
	if anim.face_on and anim.lod <= 1 and st.has("hidden"):
		var slip := _emo.leak(str(st["hidden"]), clampf(float(st.get("hidden_w", 0.0)), 0.0, 1.0), float(_persona.get("ctrl", 0.5)), dt_real if dt_jogo > 0.0 else 0.0)
		if not slip.is_empty():
			extra = extra.duplicate()
			for key: String in slip:
				extra[key] = float(extra.get(key, 0.0)) + float(slip[key])
	if not extra.is_empty():
		# a reação soma no rosto sem mexer na emoção de fundo
		anim.emo = anim.emo.duplicate()
		for key: String in extra:
			anim.emo[key] = float(anim.emo.get(key, 0.0)) + float(extra[key])
		anim.emo["sorriso"] = clampf(float(anim.emo["sorriso"]), -1.0, 1.0)
		anim.emo["franze"] = clampf(float(anim.emo["franze"]), 0.0, 1.3)
	anim.smile = 0.0
	anim.cry = move_toward(anim.cry, 1.0 if pose == "chorar" else (smoothstep(0.8, 1.0, ew) * 0.7 if emotion == "tristeza" else 0.0), dt_real * 1.5)
	anim.laugh = move_toward(anim.laugh, 1.0 if pose == "rir" else (smoothstep(0.75, 1.0, ew) * 0.5 if emotion == "euforia" else 0.0), dt_real * 2.5)
	_look(st["look_at"], other)
	var dw: Vector3 = st["door"]
	if dw.is_finite() and pose in ["andar", "em_pe"]:
		anim.door = global_transform.affine_inverse() * dw
		anim.door_w = move_toward(anim.door_w, 1.0, dt_real * 4.5)
	else:
		anim.door_w = move_toward(anim.door_w, 0.0, dt_real * 2.6)
	anim.dance_style = str(st.get("dance", dance_style))
	anim.beat = party_beat
	if pose == "comer":
		anim.meal.progress = fposmod(anim.pose_t / 180.0, 0.96)
		anim.meal.table_height = 0.755
		anim.meal.table_distance = 0.42
	_update_lod()
	if other != null and is_instance_valid(other) and other.get("anim") != null and body != null:
		anim.pair["xf"] = global_transform.affine_inverse() * other.global_transform
		anim.pair["other"] = other.anim
		anim.pair["w"] = _pair_w
		anim.pair["beat"] = party_beat
	elif not anim.pair.is_empty():
		anim.pair = {}
	if warp:
		anim.chair_slide = 0.0
		anim.snap_pose(pose)
	elif pose != anim.pose:
		anim.set_pose(pose, _fade(anim.pose, pose))
	_pose = pose
	anim.update(dt_jogo)
	if not st.has("passarela"): _contact.follow(anim, pose)
	var rain := clampf(float(st.get("rain", 0.0)) * 1.3, 0.0, 0.9)
	var water := 1.0 if pose in ["banho", "nadar", "boiar"] else rain
	var wet := maxf(water, clampf(float(st["sweat"]), 0.0, 1.0) * 0.32)
	if st.has("wet"):
		_wet = maxf(wet, clampf(float(st.wet), 0.0, 1.0))
	else:
		_wet = move_toward(_wet, wet, dt_real * (0.6 if wet > _wet else 0.03))
	var wet_hair := maxf(water, clampf(float(st.get("wet_hair", _wet)), 0.0, 1.0))
	if anim.lod <= 1 and dt_real > 0.0:
		anim.hair_step(dt_real, wet_hair)
		anim.muscle_step(dt_real)
		var mus := 0.25 + 0.75 * clampf(float(looks.get("musculo", 0.35)), 0.0, 1.0)
		_mesh.set_instance_shader_parameter("body_height", clampf(head_h, 1.0, 2.6) + 4.0 * floorf(clampf(anim.flex.x * mus, 0.0, 1.0) * 15.0) + 64.0 * floorf(clampf(anim.flex.y * mus, 0.0, 1.0) * 15.0))
	_props.sync(anim)
	if bool(st.get("cover", false)) or _cover != null and _cover.k > 0.0:
		if _cover == null:
			_cover = Cover.new()
			_cover.tint(hash(name) if looks.is_empty() else int(looks.get("semente", 7)))
			add_child(_cover)
		anim.lie_side = float(st.get("lie_side", 1.0))
		var tucked: bool = bool(st.get("cover", false)) and pose in Anim.LYING and (warp or anim.pose_t > 2.5)
		_cover.step(tucked, seat if seat > 0.05 else 0.56, dt_real, warp)
	if pose != "banho" or anim.quick:
		_foam = move_toward(_foam, 0.0, dt_real * 0.12)
	elif anim.wash >= 0.0:
		_foam = anim.foam
	else:
		_foam = move_toward(_foam, anim.foam, dt_real * 0.35)
	# soak leva a água (0..1) e, de 2 em 2, a espuma em décimos
	_mesh.set_instance_shader_parameter("soak", clampf(_wet, 0.0, 1.0) + 2.0 * floorf(_foam * 10.0))
	_mesh.set_instance_shader_parameter("soak_h", 3.0)
	if anim.sk.has_meta("pano"):
		anim.sk.get_meta("pano")["agua"] = clampf(_wet, 0.0, 1.0)
	# sangue, lágrima e suor seguem a cena com o tempo do corpo: o rubor sobe rápido e some devagar
	var red := 0.0
	match emotion:
		"raiva": red = 0.85 * ew
		"vergonha": red = 0.95 * ew
		"constrangimento": red = 0.75 * ew
		"ciume", "inveja": red = 0.3 * ew
		"euforia", "entusiasmo": red = 0.35 * ew
		"frustracao", "estresse": red = 0.4 * ew
	if anim.react.id == "cora":
		red = maxf(red, 0.9 * anim.react.env())
	if str(anim.pair.get("kind", "")) in ["beijo", "beijo_longo", "agarrado"]:
		red = maxf(red, 0.55 * _pair_w)
	red = maxf(red, maxf(0.5 * anim.drunk, clampf(float(st.get("flush", 0.0)), 0.0, 1.0)))
	var tears := clampf(anim.cry * 1.1, 0.0, 1.0)
	if anim.react.id == "olhos_molhados":
		tears = maxf(tears, 0.35 * anim.react.env())
	var tired := clampf((0.45 - anim.energy) * 1.8, 0.0, 1.0)
	var beads := clampf(float(st["sweat"]) * 0.9 + (0.3 * anim.stress if emotion in ["medo", "ansiedade"] else 0.0), 0.0, 1.0)
	var goal := Vector4(red, tears, beads, tired)
	for i in 4:
		var up: bool = goal[i] > _alive[i]
		_alive[i] = goal[i] if warp else move_toward(_alive[i], goal[i], dt_real * [0.55 if up else 0.10, 0.45 if up else 0.05, 0.25 if up else 0.04, 0.2][i])
	var sent := _alive
	sent.w = clampf(_alive.w, 0.0, 1.0) * 0.98 + floorf(clampf(float(st.get("tan", 0.0)), 0.0, 1.0) * 50.0) + (100.0 if str(looks.get("sexo", "f")) == "f" else 0.0)
	_mesh.set_instance_shader_parameter("alive", sent)


static func _fade(from: String, to: String) -> float:
	if (from in Anim.LYING) != (to in Anim.LYING):
		return 2.7 if to in Anim.LYING else 2.2
	if (from in Anim.MOUNT) != (to in Anim.MOUNT):
		return 1.3
	if Anim.seated(from) != Anim.seated(to):
		return 1.1 if Anim.seated(to) else 1.2
	if (from in Anim.WATER) != (to in Anim.WATER):
		return 1.5
	if (from in Anim.Acts.CHAO) != (to in Anim.Acts.CHAO):
		return 0.75 if to == "desmaio" else 1.35
	if to == "andar" or from == "andar":
		return 0.28
	if to in ["celebrar", "discutir"]:
		return 0.35
	return 0.55


func _look(at: Variant, other: Node3D) -> void:
	var p := Vector3.INF
	if at is Vector3 and (at as Vector3).is_finite():
		p = at
	elif other != null and is_instance_valid(other) and other.has_method("head_pos"):
		p = other.head_pos()
	if not p.is_finite():
		anim.look_w = 0.0
		return
	var eye := head_pos()
	var d := global_transform.basis.inverse() * (p - eye)
	if d.length() < 0.12:
		anim.look_w = 0.0
		return
	anim.look_d = d.length()
	anim.look_face = true
	anim.look_target = Vector2(atan2(d.x, d.z), -atan2(d.y, Vector2(d.x, d.z).length()))
	# atrás das costas ninguém olha
	anim.look_w = 1.0 - smoothstep(1.9, 2.5, absf(anim.look_target.x))
	if str(anim.pair.get("kind", "")) in ["abraco", "beijo", "sussurrar", "danca_junto", "consolar", "beijo_longo", "agarrado"]:
		anim.look_w *= 1.0 - 0.9 * _pair_w


# ------------------------------------------------------------------ par

func _sync_pair(pd: Dictionary, dt: float, warp: bool) -> void:
	var node: Variant = pd.get("partner") if not pd.is_empty() else null
	var ok: bool = node is Node3D and is_instance_valid(node) and str(pd.get("kind", "")) in Pair.KINDS and node != self
	if ok:
		if str(pd["kind"]) != _pair_kind or anim.pair.is_empty():
			anim.pair = {"kind": pd["kind"], "role": pd.get("role", "a"), "node": node, "xf": Transform3D.IDENTITY, "w": 0.0}
			_pair_kind = str(pd["kind"])
		anim.pair["role"] = pd.get("role", "a")
		anim.pair["node"] = node
		_pair_t = clampf(float(pd.get("t", 0.5)), 0.0, 1.0)
		anim.pair["t"] = _pair_t
		var want: float = Pair.weight(_pair_kind, _pair_t)
		_pair_w = want if warp else move_toward(_pair_w, want, dt * 2.6)
	elif not anim.pair.is_empty():
		# a simulação encerrou: solta devagar
		_pair_w = move_toward(_pair_w, 0.0, dt * 2.6)
		if _pair_w <= 0.0 or not is_instance_valid(anim.pair.get("node")):
			anim.pair = {}
			_pair_kind = ""
			_pair_w = 0.0


func _pair_place(other: Node3D) -> Dictionary:
	var oa: Object = other.get("anim")
	if oa == null:
		return {"pos": sim_pos, "yaw": sim_yaw}
	var op: Vector3 = other.sim_pos
	var oy: float = other.sim_yaw
	if str(anim.pair.get("role", "a")) == "a":
		return Pair.placement(_pair_kind, "a", sim_pos, sim_yaw, op, oy, anim, oa)
	return Pair.placement(_pair_kind, "b", op, oy, sim_pos, sim_yaw, oa, anim)


## Reação curta (ver avatar_react.gd): "susto", "riso", "revira_olhos"... O atraso é o tempo de perceber.
func react(kind: String, force := 1.0, delay := 0.0) -> void:
	if anim != null:
		anim.react.start(kind, force, delay)


var _stroke := -1


func stroke_impact() -> Vector3:
	if anim == null or anim.pose != "nadar":
		_stroke = -1
		return Vector3.INF
	var now := floori((anim.t * 0.62 + anim._var) * 2.0)
	if _stroke == now: return Vector3.INF
	_stroke = now
	var palm := anim.palm_at(anim._cur_rot, anim._cur_root, 1 if now % 2 == 0 else -1)
	return global_transform * palm.origin


# ------------------------------------------------------------------ medidas e detalhe

## De pé e livre para andar: já saiu da cadeira, da cama ou da água.
func settled() -> bool:
	return not _getting_up and _chair <= 0.0 and _rise <= 0.0


func head_pos() -> Vector3:
	if anim == null:
		return global_position + Vector3(0, head_h * 0.92, 0)
	var hd: Transform3D = anim.fk(anim._cur_rot, anim._cur_root, HumanBuilder.CABECA)
	return global_transform * (hd * Vector3(0, 0.05, 0.03))


## Lente encostada no próprio corpo: some da imagem e fica só a sombra.
func set_ghost(v: float) -> void:
	var on := v > 0.5
	if on == _ghost or body == null:
		return
	_ghost = on
	for m: Node in body.find_children("*", "GeometryInstance3D", true, false) + [body]:
		if m is GeometryInstance3D:
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _advance_beat(dt: float) -> void:
	var f := Engine.get_process_frames()
	if f != _beat_frame or _beat_owner == get_instance_id():
		_beat_frame = f
		_beat_owner = get_instance_id()
		party_beat += dt * Dance.bpm / 60.0


func _update_lod() -> void:
	if selected or view_cam == null or not is_instance_valid(view_cam) or not view_cam.is_inside_tree():
		anim.lod = 0
		anim.face_on = true
		return
	var c := global_position + Vector3(0, head_h * 0.6, 0)
	var d := view_cam.global_position.distance_to(c) * clampf(view_cam.fov / 60.0, 0.25, 1.3)      # lente fechada aproxima
	var l := 0
	for i in lod_m.size():
		if d > float(lod_m[i]):
			l = i + 1
	if not view_cam.is_position_in_frustum(c) and not view_cam.is_position_in_frustum(c + Vector3(0, head_h * 0.35, 0)) and d > 1.5:
		l = maxi(l, 3)
	anim.lod = l
	anim.face_on = d < face_m
