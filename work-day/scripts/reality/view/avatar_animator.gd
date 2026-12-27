extends HumanAnimator
## Animador do reality: aproveita as poses, o andar por captura e o rosto do HumanAnimator e soma
## as poses da casa (avatar_poses.gd), as danças (dance.gd), as interações a dois (pair_motion.gd),
## o olhar para um ponto, mão relaxada, choro, riso, embriaguez e o jeito próprio de cada um.

const Poses = preload("res://scripts/reality/view/avatar_poses.gd")
const Pair = preload("res://scripts/reality/view/pair_motion.gd")
const React = preload("res://scripts/reality/view/avatar_react.gd")
const SEATED := ["sentado_triste", "sentado_borda", "jogar_cartas", "sentado_rindo", "sentado_falando"]
const LYING := ["dormir", "deitado", "sol", "deitado_junto", "abdominal"]
var mouth_height := 0.0
var voice := -1.0                  # abertura da boca pela voz (0..1); -1 = sem som por perto
var _voice_x := 0.0
var _eyebrow_cue := 0.0
var _mouth_press := 0.0
var lip_contact := 0.0
var _seal := 0.0
var _tongue := 0.0
var _muscle := Vector2.ZERO
var _release := 0.0
var _speech_peak := 0.0
var _fitness := 0.5
var _restriction := 0.0
var drink := "copo"                # o que está no copo agora
var gait := Vector3.ZERO
var wash := -1.0
var dressing := 0.0
var quick := false
var foam := 0.0                   # espuma de sabão no corpo
var lie_side := 1.0                # para que lado fica o par na cama
const WATER := ["nadar", "boiar"]

var subtext := preload("res://scripts/reality/view/avatar_subtext.gd").new()
var portrait := false
var react := React.new()           # reações curtas por cima da pose
var style := {}                    # jeito da pessoa: ver _personal
var look_target := Vector2.ZERO    # giro e inclinação (rad) até o alvo do olhar, no corpo
var _look_now := Vector2.ZERO
var _eye_focus := Vector2.ZERO
var _eye_in := 0.0
var _last_talk := false
const Manner = preload("res://scripts/reality/view/avatar_manner.gd")
var look_w := 0.0
var drunk := 0.0
var cry := 0.0
var laugh := 0.0
var beat := 0.0                    # batidas da música (dança, DJ)
var dance_style := ""
var lips := preload("res://scripts/reality/view/articulation.gd").new()
var pair := {}                     # preenchido pelo Avatar (ver pair_motion.gd)
var curl := Vector2(0.24, 0.24)    # dedos: x esquerda, y direita. Negativo = apontando
var eyes_shut := 0.0
var jaw_open := 0.0
var items: Array = []              # objetos na mão: [id, lado] ou [id, Transform3D no esqueleto]
var contacts: Array = []           # alvos de mão deste quadro: {side, at, w}
var tread := 0.0                   # velocidade da esteira
var step_turn := 0.0               # giro parado: 0..1, os pés acompanham
var chair_slide := 0.0             # quanto o corpo ainda está à frente da cadeira (m)
var _curl_now := Vector2(0.24, 0.24)
var _shut := 0.0
var _jaw_x := 0.0
var _turn_clock := 0.0
var _last_speed := 0.0
var _push := 0.0
var _load := 0.0
var _recovery_phase := 0.0


func setup(skeleton: Skeleton3D, proportions: Dictionary, seed_v: int) -> void:
	super.setup(skeleton, proportions, seed_v)
	mouth_height = mouth_at(_cur_rot, Vector3.ZERO).y
	_fitness = float(j.get("condicionamento", 0.5))
	_restriction = smoothstep(42.0, 84.0, float(j.get("age", 30))) * (1.0 - _fitness * 0.81)
	manner(seed_v, {}, proportions.get("jeito", {}))


func manner(seed_v: int, traits: Dictionary, values_now: Dictionary) -> void:
	_personal(seed_v)
	Manner.apply(style, Manner.values(traits, values_now, seed_v), str(values_now.get("mao", "")))
	style.braco *= 1.0 - 0.13 * _restriction
	style.coluna += 3.7 * _restriction + 0.64 * (float(j.get("wt", 0.4)) - 0.4)
	style.peito -= 1.2 * _restriction


## Jeito próprio: braço, passada, quadril, postura e mão preferida saem da semente.
func _personal(seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("jeito%d" % seed_v)
	var fem := float(j.get("fem", 0.0))
	var fat := float(j.get("wt", 0.4))
	style = {
		"braco": rng.randf_range(0.65, 1.35), "quadril": rng.randf_range(0.2, 1.0) * lerpf(0.55, 1.35, fem),
		"passo": rng.randf_range(0.93, 1.07), "coluna": rng.randf_range(-2.5, 3.5), "peito": rng.randf_range(-3.5, 2.0),
		"cabeca": rng.randf_range(-3.0, 3.0), "tomba": rng.randf_range(-2.5, 2.5), "pe": rng.randf_range(0.0, 7.0),
		"mao": 1 if rng.randf() < 0.16 else -1, "aduz": lerpf(10.0, 2.5, clampf((fat - 0.3) / 0.55, 0.0, 1.0)),
		"gesto": rng.randf_range(0.5, 1.25), "var": rng.randi_range(0, 9999),
	}


static func seated(p: String) -> bool:
	return p in SEATED or HumanAnimator.is_seated_pose(p)


# ------------------------------------------------------------------ cinemática

## Transformação de um osso no esqueleto para as rotações r e o quadril root.
func fk(r: Array, root: Vector3, bone: int) -> Transform3D:
	var chain: Array = []
	var b := bone
	while b > 0:
		chain.push_front(b)
		b = B.BONE_PARENT[b]
	var q: Quaternion = r[0]
	var p := _rest_root + root
	for c: int in chain:
		p += q * sk.get_bone_rest(c).origin
		q *= r[c]
	return Transform3D(Basis(q.normalized()), p)


## Giro da mão que leva os dedos para `fingers` e a palma para `palm` (no esqueleto).
func hand_q(side: int, fingers: Vector3, palm: Vector3) -> Quaternion:
	var f0 := sk.get_bone_rest(B.Bn.finger(side, 2, 0)).origin.normalized()
	var p0 := Vector3(-side, 0, 0)
	if j.has("mh_hand"):
		p0 = -((j["mh_hand"] as Dictionary)[side]["N"] as Vector3)
	return (_frame(fingers, palm) * _frame(f0, p0).inverse()).get_rotation_quaternion()


static func _frame(f: Vector3, n: Vector3) -> Basis:
	f = f.normalized()
	n = n.slide(f)
	n = n.normalized() if n.length() > 0.01 else f.cross(Vector3(0.31, 0.7, 0.64)).normalized()
	return Basis(f, n, f.cross(n))


## Braço por dois ossos: a palma encosta em `point`, dedos e palma orientados, cotovelo para `pole`.
func reach(r: Array, root: Vector3, side: int, point: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, w := 1.0, touch := true) -> void:
	if w <= 0.001:
		return
	var hq := hand_q(side, fingers, palm)
	var wrist := point - hq * _pad(side)
	if touch and not pair.is_empty():
		var arm := B.BRACO_E if side == 1 else B.BRACO_D
		var joint := fk(r, root, arm - 1)
		var clav := joint.basis * sk.get_bone_rest(arm).origin
		var span := sk.get_bone_rest(arm + 1).origin.length() + sk.get_bone_rest(arm + 2).origin.length()
		var shoulder := joint.origin + clav
		var lack := shoulder.distance_to(wrist) - span + 0.014
		if lack > 0.0:
			var pole_dir := clav.normalized()
			var aim := joint.origin.direction_to(wrist)
			var arc := minf(0.48, pole_dir.angle_to(aim))
			var turn := minf(arc, lack / maxf(0.04, clav.slide(aim).length())) * w
			var axis := pole_dir.cross(aim)
			if axis.length_squared() > 0.000001:
				var delta := Quaternion(axis.normalized(), turn)
				r[arm - 1] *= joint.basis.get_rotation_quaternion().inverse() * delta * joint.basis.get_rotation_quaternion()
				shoulder = joint.origin + delta * clav
			var pad := hq * _pad(side)
			var goal := point - shoulder
			if goal.length() > 0.001 and shoulder.distance_to(wrist) > span - 0.012:
				var c := (goal.length_squared() + pad.length_squared() - pow(span - 0.012, 2.0)) / (2.0 * goal.length() * pad.length())
				var tilt := clampf(pad.angle_to(goal) - acos(clampf(c, -1.0, 1.0)), 0.0, 0.96)
				axis = pad.cross(goal)
				if axis.length_squared() > 0.00000001:
					hq = Quaternion(axis.normalized(), tilt) * hq
					wrist = point - hq * _pad(side)
	_ik_arm(r, root, side, wrist, pole, w, hq)
	if touch and w > 0.95:
		contacts.append({"side": side, "at": point, "w": w})


func _ik_arm(r: Array, root: Vector3, side: int, wrist: Vector3, pole: Vector3, w: float, hq: Variant = null) -> void:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	# o ombro sobe e avança um pouco quando o alvo está alto ou longe
	var sh := fk(r, root, arm - 1)
	var base := sh.origin + sh.basis * sk.get_bone_rest(arm).origin
	var want := wrist - base
	var up := sk.get_bone_rest(arm + 1).origin
	var lo := sk.get_bone_rest(arm + 2).origin
	var a := up.length()
	var b := lo.length()
	var raise := clampf(want.y / (a + b), 0.0, 1.0) * 14.0 + maxf(0.0, want.length() - (a + b) * 0.96) * 60.0
	r[arm - 1] = (r[arm - 1] as Quaternion) * Quaternion.IDENTITY.slerp(qz(side * minf(raise, 18.0)), w)
	sh = fk(r, root, arm - 1)
	base = sh.origin + sh.basis * sk.get_bone_rest(arm).origin
	var parent := sh.basis.get_rotation_quaternion()
	var axis := base.direction_to(wrist)
	if axis.is_zero_approx():
		return
	var d := clampf(base.distance_to(wrist), absf(a - b) + 0.03, a + b - 0.003)
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var pv := pole.slide(axis)
	pv = pv.normalized() if pv.length() > 0.001 else Vector3(side, -0.3, 0).slide(axis).normalized()
	var elbow := axis * along + pv * sqrt(maxf(0.0, a * a - along * along))
	var rot := Quaternion(up.normalized(), parent.inverse() * elbow.normalized())
	var fore := Quaternion(lo.normalized(), (parent * rot).inverse() * (axis * d - elbow).normalized())
	if hq is Quaternion:
		# a torção do antebraço reparte o giro da mão: punho torcido 90 graus fica de borracha
		var local := (parent * rot * fore).inverse() * (hq as Quaternion)
		var tw := _twist(local, lo.normalized())
		fore = fore * Quaternion.IDENTITY.slerp(tw, 0.6)
		var hand: Quaternion = (parent * rot * fore).inverse() * (hq as Quaternion)
		r[arm + 2] = (r[arm + 2] as Quaternion).slerp(hand.normalized(), w)
	r[arm] = (r[arm] as Quaternion).slerp(rot, w)
	r[arm + 1] = (r[arm + 1] as Quaternion).slerp(fore.normalized(), w)


static func _twist(q: Quaternion, axis: Vector3) -> Quaternion:
	var v := axis * Vector3(q.x, q.y, q.z).dot(axis)
	var t2 := Quaternion(v.x, v.y, v.z, q.w)
	if t2.length_squared() < 1e-6:
		return Quaternion.IDENTITY
	t2 = t2.normalized()
	return -t2 if t2.w < 0.0 else t2


## Pé plantado: tornozelo em (x, chão + lift, z), ponta do pé `pitch` graus para baixo.
func foot(r: Array, root: Vector3, side: int, x: float, z: float, lift := 0.0, pitch := 0.0, out := 5.0) -> void:
	var q := qy((out + float(style.get("pe", 0.0)) * 0.5) * side) * qx(pitch)
	support_motion.plant(self, r, root, side, Vector3(x, float(j.get("ankle", 0.07)) + lift + 0.10 * sin(deg_to_rad(maxf(pitch, 0.0))), z), q, minf(pitch, 28.0) if lift < 0.01 else 0.0)


func mouth_at(r: Array, root: Vector3) -> Vector3:
	var hd := fk(r, root, B.CABECA)
	return hd * (j.get("mouth_anchor", Vector3(0, -0.022, 0.055) * H) as Vector3)


func _pad(side: int) -> Vector3:
	return Vector3(-side * 0.022, -0.052 * H, 0.012)


func palm_at(r: Array, root: Vector3, side: int) -> Transform3D:
	var hd := fk(r, root, B.MAO_E if side == 1 else B.MAO_D)
	return Transform3D(hd.basis, hd * _pad(side))


# ------------------------------------------------------------------ cabelo solto e músculo

var _hb: Array = []                # índices dos ossos soltos do cabelo
var _ha: Array = []                # ângulo e velocidade de cada um: [x, z, vx, vz]
var _hp := Vector3.INF
var _hv := Vector3.ZERO
var flex := Vector2.ZERO           # quanto cada bíceps está contraído (0..1)
var effort := 0.0


var _hair_yaw := 0.0
var _hair_yaw_set := false


func hair_step(dt: float, wet := 0.0) -> void:
	## Pêndulo com mola: a ponta sente a aceleração da cabeça e a gravidade, sem entrar no pescoço.
	if _hb.is_empty() and _hp == Vector3.INF:
		for n: String in ["mecha_t", "mecha_e", "mecha_d", "ponta_t", "ponta_e", "ponta_d", "franja_e", "franja_d"]:
			var b := sk.find_bone(n)
			if b >= 0:
				_hb.append(b)
				_ha.append([0.0, 0.0, 0.0, 0.0])
		_hp = Vector3.ZERO
	if _hb.is_empty() or dt <= 0.0: return
	if lod > 1:
		if _hair_yaw_set: _hair_rest()
		return
	var gl := sk.global_transform * sk.get_bone_global_pose(B.CABECA)
	var angle := atan2(gl.basis.z.x, gl.basis.z.z)
	var v := (gl.origin - _hp) / dt
	if not _hair_yaw_set or dt > 0.19 or v.length_squared() > 81.0:
		_hair_rest()
		_hp = gl.origin
		_hair_yaw = angle
		_hair_yaw_set = true
		return
	dt = minf(dt, 0.12)
	var acc := ((v - _hv) / dt).limit_length(30.0)
	_hp = gl.origin
	_hv = _hv.lerp(v, 1.0 - exp(-22.0 * dt))
	var angular := angle_difference(_hair_yaw, angle) / dt
	_hair_yaw = angle
	var fx: Dictionary = j.get("cabelo_fx", {})
	var strength := float(fx.get("balanco", 0.58))
	var weight := clampf(wet, 0.0, 1.0)
	var bend := strength * (1.0 - 0.43 * weight)
	var pull := gl.basis.orthonormalized().inverse() * (Vector3.DOWN * 9.81 - acc * 0.38 - v * 1.14)
	var twist := clampf(angular, -4.0, 4.0) * 0.075 * bend
	var down := maxf(-pull.y + weight * 3.0, 2.5)
	var tx := clampf(atan2(-pull.z, down), -0.67, 0.67) * bend
	var tz := clampf(atan2(pull.x, down), -0.61, 0.61) * bend
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	for i in _hb.size():
		var a: Array = _ha[i]
		var distal := i >= 3 and i <= 5
		var fringe := i >= 6
		var zone := i % 3
		var goal_x := tx + (twist if zone == 1 else -twist if zone == 2 else 0.0)
		var goal_z := tz + (twist if zone == 0 else 0.0)
		var k := (98.0 if zone == 0 else 81.0) / (1.0 + 0.48 * weight)
		var damping := 10.1 + weight * 5.7
		if distal:
			var proximal: Array = _ha[zone]
			goal_x = 0.39 * goal_x - 0.062 * float(proximal[2])
			goal_z = 0.39 * goal_z - 0.062 * float(proximal[3])
			k *= 0.72
			damping *= 0.78
		elif fringe:
			goal_x = tx * 0.23 + twist * (0.17 if i == 6 else -0.17)
			goal_z = tz * 0.22 - twist * 0.38
			k *= 2.64
			damping *= 1.41
		for step in steps:
			a[2] += (k * (goal_x - a[0]) - damping * a[2]) * h
			a[3] += (k * (goal_z - a[1]) - damping * a[3]) * h
			a[0] += a[2] * h
			a[1] += a[3] * h
		if not fringe:
			if zone == 0: a[0] = clampf(a[0], -0.035, 0.62)
			elif zone == 1: a[1] = clampf(a[1], -0.04, 0.57)
			else: a[1] = clampf(a[1], -0.57, 0.04)
		var rot := Quaternion(Vector3.RIGHT, a[0]) * Quaternion(Vector3.BACK, a[1])
		if distal:
			var hinge := sk.get_bone_pose_rotation(_hb[zone])
			var origin := sk.get_bone_rest(_hb[zone]).origin
			var tip := sk.get_bone_rest(_hb[i]).origin
			sk.set_bone_pose_position(_hb[i], origin + hinge * (tip - origin))
			rot = hinge * rot
		sk.set_bone_pose_rotation(_hb[i], rot)


func _hair_rest() -> void:
	for i in _hb.size():
		sk.reset_bone_pose(_hb[i])
		_ha[i] = [0.0, 0.0, 0.0, 0.0]
	_hv = Vector3.ZERO
	_hair_yaw_set = false


func muscle_step(dt: float) -> void:
	effort = move_toward(effort, 1.0 if pose in ["treinar", "saco", "prova_segurar", "abdominal"] or str(pair.get("kind", "")) in ["empurrao", "cara_a_cara"] else 0.45, dt * 1.5)
	for s in 2:
		var hinge := sk.get_bone_pose_rotation(B.ANTEBRACO_E if s == 0 else B.ANTEBRACO_D)
		var ang := Vector3.DOWN.angle_to(hinge * Vector3.DOWN)
		var tension := smoothstep(0.32, 1.97, ang) * effort
		flex[s] = lerpf(flex[s], tension, 1.0 - exp(-(14.0 if tension > flex[s] else 6.3) * dt))


# ------------------------------------------------------------------ quadro

func update(delta: float) -> void:
	var every: int = LOD_EVERY[clampi(lod, 0, LOD_EVERY.size() - 1)]
	if every > 2 and (_blend < 1.0 or not pair.is_empty()):
		every = 2
	_lod_acc += delta
	_lod_n += 1
	if _lod_n < every:
		return
	delta = maxf(_lod_acc, 0.0)
	_lod_acc = 0.0
	_lod_n = 0
	t += delta
	pose_t += delta
	support_motion.advance(self, delta)
	if delta > 0.0:
		var accel := clampf((speed - _last_speed) / delta, -5.0, 6.0)
		_push = lerpf(_push, accel, 1.0 - exp(-7.5 * delta))
		_last_speed = speed
		var work := 1.0 if pose in ["nadar", "esteira", "saco", "abdominal", "treinar", "bicicleta"] else clampf(speed * 0.25, 0.0, 0.85)
		var effort := minf(1.0, work * lerpf(1.22, 0.76, _fitness))
		_load = lerpf(_load, effort, 1.0 - exp(-delta * (0.64 if effort > _load else lerpf(0.089, 0.22, _fitness))))
		_recovery_phase = fposmod(_recovery_phase + delta * (1.46 + 0.26 * _var + 1.7 * _load + 0.6 * stress), TAU)
	_turn_lean = lerpf(_turn_lean, clampf(-yaw_rate * speed * 4.0, -7.0, 7.0), 1.0 - exp(-6.0 * delta))
	_turn_clock += delta * 1.7
	var hip_h := float(j.get("hip", 0.9))
	var v := tread if pose == "esteira" else speed
	var stride := hip_h * 2.7
	if v <= 2.6:
		stride = hip_h * lerpf(1.1, 1.65, clampf(v / 1.6, 0.0, 1.0))
		if _mocap_ok() and pose == "andar":
			stride = MocapClips.cycle("andar") * hip_h / 0.9015 * lerpf(0.72, 1.05, clampf(v / 1.4, 0.0, 1.0))
	var mass := float(j.get("wt", 0.4)) - 0.4
	stride *= _e("andar_vel", 1.0) * float(style["passo"])
	stride *= 1.0 - 0.113 * _restriction - 0.06 * mass - 0.033 * _load + 0.084 * gait.x
	_phase = fposmod(_phase + delta * v / maxf(stride, 0.1), 1.0)
	_walk_k = move_toward(_walk_k, smoothstep(0.03, 0.45, speed) if pose == "andar" else 0.0, delta * 2.5)
	if action != "":
		action_t += delta
		if action_t > action_len:
			action = ""
	_focus_step(delta)
	var tgt := _compute(pose)
	var rots: Array = tgt[0]
	var root: Vector3 = tgt[1]
	if _blend < 1.0:
		_blend = minf(_blend + delta / _fade, 1.0)
		var sat := seated(_from_pose)
		var sit := seated(pose)
		if (pose in LYING) != (_from_pose in LYING) and pose not in WATER and _from_pose not in WATER:
			root = _bed_transition(rots, root, _blend, pose in LYING)
		else:
			var k := smoothstep(0.0, 1.0, _blend)
			for i in rots.size():
				rots[i] = (_from_rot[i] as Quaternion).slerp(rots[i], k)
			var end := root
			root = _from_root.lerp(root, k)
			if sat != sit and pose != "sentado_borda" and _from_pose != "sentado_borda":
				root = _chair_transition(rots, _from_root, end, _blend, sit)
	_cur_rot = rots
	_cur_root = root
	for i in rots.size():
		sk.set_bone_pose_rotation(i, rots[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)
	if face_on:
		_face_layer(minf(delta, 0.25))
		_face_rested = false
	elif not _face_rested:
		_face_rest_pose()
		_fingers(1.0)


## Deitar passa por sentar na cama; levantar faz o caminho de volta.
func _bed_transition(rots: Array, root: Vector3, k: float, lying: bool) -> Vector3:
	var mid := _base()
	var keep := seat_h
	seat_h = lie_h
	var mroot := _sit(mid, "sentado", float(j.get("hip", 0.9)))
	seat_h = keep
	mid[B.COLUNA] = qx(16.0 if lying else 24.0)
	_arm(mid, 1, -18, 14, 22)
	_arm(mid, -1, -18, 14, 22)
	var u := smoothstep(0.0, 0.48, k)
	var w := smoothstep(0.46, 1.0, k)
	var out := _from_root.lerp(mroot, u).lerp(root, w)
	for i in rots.size():
		rots[i] = (_from_rot[i] as Quaternion).slerp(mid[i], u).slerp(rots[i], w)
	return out


func snap_pose(p: String) -> void:
	super.snap_pose(p)
	_look_now = look_target * look_w
	_eye_focus = _look_now
	_eye_in = look_w
	_curl_now = curl
	_fingers(1.0)


func _compute(p: String) -> Array:
	items.clear()
	contacts.clear()
	curl = Vector2(0.24, 0.24)
	eyes_shut = 0.0
	lip_contact = 0.0
	jaw_open = 0.0
	look = 0.0
	_eye_lead = Vector2.ZERO
	var out: Array = Poses.compute(self, p)
	if out.is_empty():
		out = super._compute(p)
		if p in ["conversar", "em_pe_falando", "andar"]:
			_loosen(out[0], p)
	var r: Array = out[0]
	var root: Vector3 = out[1]
	var asleep := p in ["dormir"]
	if not asleep:
		_mannerism(r, p)
		if (_eye_in > 0.001 or _look_now.length_squared() > 0.000001) and p not in ["nadar"]:
			_look_layer(r, p)
	root = _feelings(r, root, p)
	subtext.apply(self, r, root, p)
	if step_turn > 0.01 and p in ["em_pe", "conversar", "ouvir", "discutir", "chorar", "rir"]:
		# girando no lugar: levanta um pé de cada vez em vez de rodar feito pião
		for s: int in [1, -1]:
			var up := maxf(0.0, sin(_turn_clock * TAU + (0.0 if s == 1 else PI))) * step_turn
			_leg(r, s, 14.0 * up, 4.0 + 30.0 * up, 6.0 * up, 3.0)
	if react.id != "":
		var free: bool = pair.is_empty() and items.is_empty() and p in ["em_pe", "conversar", "ouvir", "discutir", "sentado", "sentado_falando", "sentado_triste", "relaxar", "sentado_borda", "espelho", "apontar"]
		root = react.apply(self, r, root, p, free)
	if chair_slide > 0.0:
		root.z += chair_slide
	if portrait:
		for s: int in [1, -1]:
			_arm(r, s, 3, 7, 14)
		curl = Vector2(0.24, 0.24)
	if not pair.is_empty():
		root = Pair.apply(self, r, root, p)
	elif dressing > 0.0 and p == "em_pe" and items.is_empty():
		var grip := smoothstep(0.0, 0.39, dressing)
		var lift := smoothstep(0.22, 0.94, dressing)
		var extent: Vector2 = j.get("envelope", Vector2(0.161, 0.105))
		r[B.COLUNA] *= qx(6.0 * grip - 4.0 * lift)
		r[B.CABECA] *= qx(14.0 * grip - 9.0 * lift)
		for side: int in [1, -1]:
			var x := maxf(0.08 * H, extent.x * 0.82)
			var z := maxf(0.062 * H, extent.y * 0.9)
			var target := root + _rest_root + Vector3(x * side, (0.014 + 0.087 * lift) * H, z + 0.031 * lift)
			reach(r, root, side, target, Vector3(-0.44 * side, -0.15, 0.65), Vector3(-0.75 * side, 0, -0.47), Vector3(side, -0.46, -0.58), grip)
		curl = curl.lerp(Vector2(0.63, 0.63), grip)
	elif not portrait and items.is_empty() and contacts.is_empty() and p in ["andar", "ouvir", "em_pe", "conversar"] and lod < 2:
		_free_swing(r, root, p == "andar")
	return [r, root]


func _free_swing(r: Array, root: Vector3, walking: bool) -> void:
	var extent: Vector2 = j.get("envelope", Vector2.ZERO)
	if extent.x <= 0.0: return
	var origin := _rest_root + root
	var inverse: Quaternion = (r[B.RAIZ] as Quaternion).inverse()
	for side: int in [1, -1]:
		var hand := B.MAO_E if side == 1 else B.MAO_D
		var arm := B.BRACO_E if side == 1 else B.BRACO_D
		var wrist := fk(r, root, hand)
		var near := inverse * (wrist * (_pad(side) * 0.63) - origin)
		if near.y > 0.16 * H or side * near.x < 0.02 * H: continue
		var radius := extent.x + 0.015 * H
		var depth := absf(near.z) / (extent.y + 0.048 * H)
		var weight := (1.0 - smoothstep(0.04, 0.16, near.y / H)) * (1.0 - smoothstep(0.62, 1.1, depth))
		var target := radius * (1.0 - 0.34 * minf(depth * depth, 1.0))
		var gap := clampf((target - side * near.x) / H, 0.0, 0.071)
		var open := rad_to_deg(atan2(gap, 0.33)) * weight
		r[arm] = qz(side * open) * (r[arm] as Quaternion)
		if walking:
			var contact := _phase * TAU + (PI if side < 0 else 0.0)
			var fore := B.ANTEBRACO_E if side == 1 else B.ANTEBRACO_D
			var clav := B.OMBRO_E if side == 1 else B.OMBRO_D
			var load := _walk_k * clampf(speed / 1.35, 0.0, 1.2)
			r[clav] *= qz(side * load * (0.88 * cos(contact * 2.0) - 0.54 * _load))
			r[fore] *= qx(load * (2.4 * sin(contact - 0.25) - 1.35 * _load))
			var phase := _phase * TAU - 0.46 + (PI if side < 0 else 0.0)
			var ease := _walk_k * (0.58 + 0.42 * energy)
			r[hand] *= qx(sin(phase) * ease * 4.0) * qy(side * cos(phase) * ease * 2.7)
			var grip := 0.23 + ease * (0.05 + 0.045 * sin(phase - 0.33))
			curl[0 if side > 0 else 1] = grip


## Pose original do HumanAnimator (para avatar_poses.gd completar).
func super_pose(p: String) -> Array:
	return super._compute(p)


## Braço solto do clipe fica aberto demais: aproxima do corpo conforme a largura de cada um.
func _loosen(r: Array, p: String) -> void:
	var a := float(style["aduz"])
	for s: int in [1, -1]:
		var b := B.BRACO_E if s == 1 else B.BRACO_D
		var dir := (r[b] as Quaternion) * Vector3.DOWN
		# só quando o braço está mais ou menos caído
		var k := smoothstep(0.55, 0.9, -dir.y)
		r[b] = qz(-s * a * k) * (r[b] as Quaternion)
	if p == "andar":
		for s: int in [1, -1]:
			var b := B.BRACO_E if s == 1 else B.BRACO_D
			r[b] = Quaternion.IDENTITY.slerp(r[b], clampf(float(style["braco"]) * (1.0 + 0.23 * gait.z), 0.5, 1.35))
		var hip := sin(_phase * TAU) * float(style["quadril"]) * 4.0 * clampf(speed, 0.0, 1.0)
		r[B.RAIZ] *= qz(hip)
		r[B.COLUNA] *= qz(-hip * 0.9)


func _mannerism(r: Array, p: String) -> void:
	if p in LYING or p in WATER or p in ["comer", "beber", "fumar", "vomitar", "banho"]:
		return
	r[B.COLUNA] *= qx(float(style["coluna"]) * 0.7)
	r[B.PEITO] *= qx(float(style["peito"]) * 0.7)
	r[B.CABECA] *= qx(float(style["cabeca"])) * qz(float(style["tomba"]))
	if pair.is_empty() and p in ["em_pe", "andar", "ouvir", "conversar", "em_pe_falando"]:
		for s: int in [1, -1]:
			var arm := B.BRACO_E if s == 1 else B.BRACO_D
			var clav := B.OMBRO_E if s == 1 else B.OMBRO_D
			var free := smoothstep(0.5, 0.91, -((r[arm] as Quaternion) * Vector3.DOWN).y)
			var relax := free * (9.2 + 2.2 * (1.0 - energy) - 3.3 * stress - 1.1 * _load)
			r[clav] *= qz(-s * relax)
			r[arm] = qz(s * relax) * (r[arm] as Quaternion)
	if portrait or not pair.is_empty() or p not in ["em_pe", "andar", "ouvir", "conversar", "em_pe_falando"]:
		return
	var breath := sin(_recovery_phase + _var * TAU) * (0.08 + _load * 1.45 + (1.0 - energy) * 0.32)
	var sway := sin(t * 0.74 + _var * TAU) * (1.0 - _walk_k) * float(style["quadril"])
	var lean := 0.84 * _push + _load * 2.5 + gait.y * 4.7
	var counter := sin(_phase * TAU + 0.48) * _walk_k * (1.6 + 1.4 * gait.z)
	r[B.PEITO] *= qy(counter) * qx(gait.y * 1.55)
	r[B.COLUNA] *= qy(-0.46 * counter)
	r[B.CABECA] *= qy(-0.44 * counter)
	r[B.COLUNA] *= qx(lean) * qz(sway * 1.9)
	r[B.PEITO] *= qx(-breath - 0.22 * lean) * qz(-sway)
	r[B.OMBRO_E] *= qz(breath)
	r[B.OMBRO_D] *= qz(-breath)
	var nod := 0.0
	if p in ["ouvir", "conversar", "em_pe_falando"]:
		var phase := fposmod(t * (1.0 + _var * 0.17) + 3.4 * _var, 4.6)
		nod = sin(phase * 10.0) * sin(clampf(phase, 0.0, 1.0) * PI) * (1.4 if talking else 3.4)
	r[B.CABECA] *= qx(nod + 0.6 * (breath - lean)) * qz(-sway)


func _focus_step(dt: float) -> void:
	var target := look_target * look_w
	var change := target.distance_to(_eye_focus)
	if dt > 0.0 and _blink_t < 0.0 and (change > 0.62 or (_last_talk and not talking and _blink_in < 1.65)):
		_blink_in = minf(_blink_in, 0.05)
	_last_talk = talking
	_eye_in = lerpf(_eye_in, look_w, 1.0 - exp(-14.0 * dt))
	_eye_focus = _eye_focus.lerp(target, 1.0 - exp(-27.0 * dt))
	_look_now = _look_now.lerp(target, 1.0 - exp(-(4.25 + 2.15 * float(style.contato)) * dt))


func _look_layer(r: Array, p: String) -> void:
	var lying := p in LYING or p == "boiar"
	var y := clampf(rad_to_deg(_look_now.x), -74.0, 74.0) * (0.4 if lying else 1.0)
	var x := clampf(rad_to_deg(_look_now.y), -30.0, 34.0) * (0.3 if lying else 1.0)
	# olhos primeiro, depois cabeça, pescoço e um pouco do peito
	r[B.PEITO] *= qy(y * 0.14)
	r[B.PESCOCO] *= qy(y * 0.26) * qx(x * 0.25)
	r[B.CABECA] *= qy(y * 0.44) * qx(x * 0.5)
	var ahead := (_eye_focus - _look_now) * (180.0 / PI) * (0.3 if lying else 1.0)
	_eye_lead = Vector2(clampf(y * 0.16 + ahead.x, -16.0, 16.0), clampf(-x * 0.2 - ahead.y, -9.0, 9.0))


func _feelings(r: Array, root: Vector3, p: String) -> Vector3:
	if cry > 0.01:
		var sob := maxf(sin(t * 7.5), 0.0) * maxf(sin(t * 0.85 + _var * 5.0), 0.0) * cry
		r[B.PEITO] *= qx(3.5 * sob + 3.0 * cry)
		r[B.CABECA] *= qx(7.0 * cry - 3.0 * sob)
		r[B.OMBRO_E] *= qz(4.0 * sob)
		r[B.OMBRO_D] *= qz(-4.0 * sob)
		eyes_shut = maxf(eyes_shut, 0.45 * cry + 0.4 * sob)
	if laugh > 0.01:
		var ha := sin(t * 15.0) * (0.55 + 0.45 * sin(t * 1.4 + _var * 3.0)) * laugh
		r[B.PEITO] *= qx(2.2 * ha)
		r[B.OMBRO_E] *= qz(2.5 * ha)
		r[B.OMBRO_D] *= qz(-2.5 * ha)
		eyes_shut = maxf(eyes_shut, 0.5 * laugh)
		jaw_open = maxf(jaw_open, (7.0 + 4.0 * ha) * laugh)
	if drunk > 0.02 and p not in LYING and p not in WATER:
		var a := sin(t * 0.83 + _var * 6.0) + 0.5 * sin(t * 1.37 + 1.0)
		var b := sin(t * 0.67 + 2.0 + _var * 4.0)
		var k := drunk * (0.5 if seated(p) else 1.0)
		r[B.COLUNA] *= qz(4.2 * a * k) * qx(3.0 * b * k)
		r[B.PEITO] *= qz(-1.5 * a * k)
		r[B.CABECA] *= qz(-5.0 * sin(t * 0.83 - 0.7 + _var * 6.0) * k) * qx(5.0 * k)
	var tr := float(emo.get("tremor", 0.0)) if not emo.is_empty() else 0.0
	if tr > 0.02:
		r[B.PEITO] *= qz(0.5 * sin(t * 37.0) * tr)
		r[B.CABECA] *= qy(0.8 * sin(t * 33.0) * tr)
	return root


func _micro_cues(delta: float, hh: float, articulation: Vector4) -> void:
	if portrait or pose in ["dormir", "boiar"] or _shut > 0.8: return
	var pulse := maxf(0.0, articulation.x - _speech_peak)
	_speech_peak = lerpf(_speech_peak, articulation.x, 1.0 - exp(-12.0 * delta))
	var listen := 0.0
	if not talking and pose in ["ouvir", "sentado", "em_pe"]:
		var phase := fposmod(t + _var * 2.7, 3.47)
		listen = sin(smoothstep(0.0, 0.46, phase) * PI) * (0.15 + 0.65 * subtext.doubt + 0.55 * subtext.warmth)
	var cue := clampf(1.17 * pulse + listen, 0.0, 1.0) * float(style.expressao)
	_eyebrow_cue = lerpf(_eyebrow_cue, cue, 1.0 - exp(-delta * (22.0 if cue > _eyebrow_cue else 6.5)))
	_mouth_press = lerpf(_mouth_press, articulation.w if talking else subtext.guard * 0.24, 1.0 - exp(-delta * 21.0))
	for side: int in [1, -1]:
		var brow: int = B.Bn.SOBRANCELHA_E if side == 1 else B.Bn.SOBRANCELHA_D
		var lift := _eyebrow_cue * (1.0 if (_var < 0.5) == (side == 1) else 0.48)
		if _face_rest.has(brow):
			sk.set_bone_pose_position(brow, sk.get_bone_pose_position(brow) + Vector3.UP * hh * 0.02 * lift)
		var lid: int = B.Bn.PALPEBRA_E if side == 1 else B.Bn.PALPEBRA_D
		if _blink_t < 0.0:
			var narrow := 2.2 * subtext.doubt + 1.6 * subtext.warmth + 2.0 * maxf(_e("sorriso"), 0.0)
			sk.set_bone_pose_rotation(lid, sk.get_bone_pose_rotation(lid) * qx(narrow - 1.48 * lift))


func expressive_skin(signals: Vector4) -> Vector4:
	if face_on:
		signals.z += 2.0 * roundf(_muscle.x * 31.0) + 64.0 * roundf(_muscle.y * 31.0)
	return signals


func _ocular_response() -> void:
	if portrait or _shut > 0.9 or pose in ["dormir", "boiar", "desmaiado"]: return
	var near := minf(1.0, _eye_in * 0.57 + encounter.weight * 0.91 + float(pair.get("w", 0.0)) * 0.78)
	var phase := t * 1.77 + 9.47 * _var
	var scan := (0.17 * sin(phase * 3.19) + 0.11 * sin(phase * 6.51)) * (1.0 - _shut)
	var blink := 0.0
	if _blink_t >= 0:
		blink = smoothstep(0.0, 0.057, _blink_t) * (1.0 - smoothstep(0.077, 0.16, _blink_t))
	for side: int in [1, -1]:
		var eye: int = B.Bn.OLHO_E if side == 1 else B.Bn.OLHO_D
		var lid: int = B.Bn.PALPEBRA_E if side == 1 else B.Bn.PALPEBRA_D
		var angle := scan - side * (0.21 + 1.88 * near)
		sk.set_bone_pose_rotation(eye, sk.get_bone_pose_rotation(eye) * qy(angle) * qx(0.1 * sin(phase * 4.65)))
		if _blink_t >= 0.0:
			var rest := lerpf(clampf(_e("palpebra"), -7.0, 26.0), 34.0, _shut)
			sk.set_bone_pose_rotation(lid, qx(lerpf(rest, 34.0, blink)))
		else:
			var offset := clampf(-_gaze.y * 0.3, -3.0, 4.4) + _muscle.x * 1.28
			offset += side * 0.57 * subtext.doubt * subtext.glance - 1.45
			sk.set_bone_pose_rotation(lid, sk.get_bone_pose_rotation(lid) * qx(offset * (1.0 - _shut)))


# ------------------------------------------------------------------ rosto e mãos

func _face_layer(delta: float) -> void:
	var eye := _gaze_to
	var lock := _eye_in * (0.45 + 0.5 * float(style.contato))
	if _gaze_in > delta * _e("olhar_vaga", 1.0) and lock > 0.001:
		var mouth := 1.0 - smoothstep(0.04, 0.17, absf(fposmod(t * 0.34 + _var, 1.0) - 0.5))
		var triangle := Vector2(clampf(eye.x, -1.9, 1.9), 0.26 * eye.y - mouth * (1.2 if talking else 3.6))
		_gaze_to = eye.lerp(triangle, lock)
		super._face_layer(delta)
		_gaze_to = eye
	else:
		super._face_layer(delta)
	_fingers(1.0 - exp(-9.0 * delta) if delta > 0.0 else 1.0)
	var Bn = B.Bn
	_shut = lerpf(_shut, eyes_shut, 1.0 - exp(-10.0 * delta))
	if _shut > 0.02 and _blink_t < 0.0:
		var lid := qx(lerpf(clampf(_e("palpebra"), -8.0, 30.0), 34.0, _shut))
		sk.set_bone_pose_rotation(Bn.PALPEBRA_E, lid)
		sk.set_bone_pose_rotation(Bn.PALPEBRA_D, lid)
	# canto da boca: sobe e abre no sorriso, desce na tristeza, aperta na raiva
	var hh := float(j.get("head_h", 0.23))
	var sm := clampf(_e("sorriso") * lerpf(0.72, 1.28, style.expressao) + 0.75 * laugh - 0.5 * cry + 0.13, -1.0, 1.25)
	lips.step(delta, voice)
	var wide := _e("boca_larga")
	var articulation: Vector4 = lips.value
	_micro_cues(delta, hh, articulation)
	_seal = lerpf(_seal, lip_contact, 1.0 - exp(-delta * 19.0))
	var tip := clampf(articulation.x * 0.75 + maxf(articulation.y, 0.0) * 0.46, 0, 1)
	_tongue = lerpf(_tongue, tip * (1.0 - articulation.w) if talking else 0.0, 1.0 - exp(-delta * 25.0))
	sm *= 1.0 - 0.7 * _seal
	var lift := clampf(sm * (1.0 - 0.43 * _mouth_press), 0.0, 1.0)
	var frown := clampf(_e("franze") + subtext.guard * 0.22 + subtext.doubt * 0.18, 0.0, 1.0)
	var muscles := Vector2(lift, frown)
	for k in 2:
		var speed := 12.7 if muscles[k] > _muscle[k] else 6.8
		_muscle[k] = muscles[k] if portrait or delta <= 0.0 else lerpf(_muscle[k], muscles[k], 1.0 - exp(-delta * speed))
	_ocular_response()
	for side: int in [1, -1]:
		var bb: int = Bn.BOCA_E if side == 1 else Bn.BOCA_D
		if _face_rest.has(bb):
			var up := maxf(sm, 0.0) * 0.55 + 0.45 * _muscle.x
			var corners := Vector3(side * (0.026 * up + 0.026 * wide), 0.042 * sm - 0.006 * absf(sm), -0.023 * up)
			var slope := (1.0 if _var < 0.5 else -1.0) * side * float(style.sorriso)
			corners.y += 0.014 * slope * up * (1.0 - laugh) * (1.0 - 0.5 * articulation.x)
			corners.y -= 0.006 * _mouth_press
			corners.x -= side * (0.011 * _mouth_press + 0.012 * _seal)
			corners.z += 0.011 * _seal
			corners += Vector3(side * 0.019 * articulation.y, -0.007 * articulation.x, 0.022 * articulation.z)
			sk.set_bone_pose_position(bb, (_face_rest[bb] as Vector3) + corners * hh)
	if not talking and encounter.weight < 0.01:
		jaw_open = maxf(jaw_open, maxf(_e("boca_abre"), 0.0) * 1.7 + 7.0 * maxf(sm - 0.62, 0.0))
		if not portrait and _seal < 0.02 and pose not in ["dormir", "boiar", "desmaiado"]:
			var inhale := smoothstep(0.32, 1.0, sin(_recovery_phase + _var * TAU))
			jaw_open = maxf(jaw_open, inhale * (0.76 + _load * 2.55 + 0.52 * _var))
	_jaw_x = jaw_open if portrait else lerpf(_jaw_x, jaw_open, 1.0 - exp(-16.0 * delta))
	_release = lerpf(_release, articulation.x if talking else 0.0, 1.0 - exp(-delta * 26.0))
	if talking and not lips.text.is_empty():
		var openness := lerpf(_release, articulation.x, 0.74)
		var mandible := qx((0.31 + 9.85 * openness) * (1.0 - 0.93 * articulation.w))
		var sway := (sin(t * 7.5 + _var * TAU) + 0.38 * sin(t * 12.4)) * openness * 0.71
		sk.set_bone_pose_rotation(Bn.MANDIBULA, qy(sway) * mandible)
	elif talking and voice >= 0.0:
		# a mandíbula segue o volume da voz que está tocando, não um vaivém qualquer
		_voice_x = lerpf(_voice_x, voice, 1.0 - exp(-28.0 * delta))
		sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(0.6 + 10.5 * pow(_voice_x, 0.8)))
	elif not talking and (_jaw_x > 0.3 or _release > 0.045):
		sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(maxf(_jaw_x, 7.6 * _release)))
	if portrait:
		sk.set_bone_pose_rotation(Bn.OLHO_E, Quaternion.IDENTITY)
		sk.set_bone_pose_rotation(Bn.OLHO_D, Quaternion.IDENTITY)
		var lid := clampf(_e("palpebra") - 2.75 + _muscle.x * 1.6, -6.0, 13.0)
		sk.set_bone_pose_rotation(Bn.PALPEBRA_E, qx(lid))
		sk.set_bone_pose_rotation(Bn.PALPEBRA_D, qx(lid))


## Dedos: nunca esticados em leque. O mindinho fecha mais que o indicador; negativo aponta.
func _fingers(k: float) -> void:
	_curl_now = _curl_now.lerp(curl, k)
	if pose in ["comer", "beber"]:
		_curl_now.y = 0.0
	for side: int in [1, -1]:
		if side == -1 and pose in ["comer", "beber"]:
			continue        # quem cuida é o MealMotion
		var c := _curl_now.x if side == 1 else _curl_now.y
		var point := c < 0.0
		var g := absf(c)
		var ax: Vector3 = _hand_a[0 if side == 1 else 1]
		for f in range(1, 5):
			var flex := g * (0.78 + 0.13 * f) + 0.02 * sin(t * 0.9 + f + _var * 9.0)
			if point and f == 1:
				flex = 0.03
			var spread := (2.5 - f) * (3.0 - 4.5 * minf(g * 2.0, 1.0))
			for sg in 3:
				var q := Quaternion(ax, -float(side) * deg_to_rad([66.0, 80.0, 50.0][sg]) * flex)
				if sg == 0:
					q = qx(-spread) * q
				sk.set_bone_pose_rotation(B.Bn.finger(side, f, sg), q)
		var tax: Vector3 = _thumb_a[0 if side == 1 else 1]
		for sg in 3:
			var th := Quaternion(tax, (0.55 + 0.35 * smoothstep(0.6, 1.0, g)) * clampf(g, 0.12, 1.0))
			if sg == 0:
				th = Quaternion(ax, -float(side) * 0.75 * smoothstep(0.35, 1.0, g)) * th
			sk.set_bone_pose_rotation(B.Bn.finger(side, 0, sg), th)
