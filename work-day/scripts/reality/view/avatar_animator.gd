extends HumanAnimator
## Animador do reality: aproveita as poses, o andar por captura e o rosto do HumanAnimator e soma
## as poses da casa (avatar_poses.gd), as danças (dance.gd), as interações a dois (pair_motion.gd),
## o olhar para um ponto, mão relaxada, choro, riso, embriaguez e o jeito próprio de cada um.

const Poses = preload("res://scripts/reality/view/avatar_poses.gd")
const Pair = preload("res://scripts/reality/view/pair_motion.gd")
const React = preload("res://scripts/reality/view/avatar_react.gd")
const Acts = preload("res://scripts/reality/view/avatar_acts.gd")
const Gaze = preload("res://scripts/reality/view/avatar_gaze.gd")
const Feet = preload("res://scripts/reality/view/avatar_feet.gd")
var bed_edge := {}                  # beirada da cama no referencial do corpo: {p, yaw}; vazio = deita onde está
const SEATED := ["sentado_triste", "sentado_borda", "jogar_cartas", "sentado_rindo", "sentado_falando"]
const MOUNT := ["bicicleta"]           # sobe e desce pelo lado, como na cama
const LYING := ["dormir", "deitado", "sol", "deitado_junto", "abdominal", "supino"]
var mouth_height := 0.0
var voice := -1.0                  # abertura da boca pela voz (0..1); -1 = sem som por perto
var _voice_x := 0.0
var _voice_slow := 0.0             # ênfase: volume da voz sem as sílabas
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
var gaze := Gaze.new()             # olho, cabeça e piscadas (ver avatar_gaze.gd)
var look_d := 6.0                  # distância do alvo do olhar
var look_face := false             # o alvo é um rosto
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
var curl := Vector2(0.29, 0.29)    # dedos: x esquerda, y direita. Negativo = apontando
var door := Vector3.ZERO           # folha da porta que a mão empurra, no meu corpo
var door_w := 0.0
var accel := 0.0                    # m/s²: inclina para arrancar e para parar
var lone := 0                      # dedo que fica sozinho em pé quando a mão "aponta": 0/1 indicador, 2 médio
var act_prop := ""                 # id da ação livre, para escolher o objeto na mão
var eyes_shut := 0.0
var jaw_open := 0.0
var items: Array = []              # objetos na mão: [id, lado] ou [id, Transform3D no esqueleto]
var contacts: Array = []           # alvos de mão deste quadro: {side, at, w}
var tread := 0.0                   # velocidade da esteira
var step_turn := 0.0               # giro parado: 0..1, os pés acompanham
var chair_slide := 0.0             # quanto o corpo ainda está à frente da cadeira (m)
var feet := Feet.new()              # pé preso no chão e passo de ajuste (ver avatar_feet.gd)
var last_dt := 0.0
var persona := {}                   # traços e idade que mudam o jeito de se mexer (ver set_persona)
var _traits := {}
var _ways := {}                    # o "jeito" ajustado no editor
var tempo := 1.0                    # relógio dos gestos: uns são elétricos, outros sem pressa
var _seed := 0
var _curl_now := Vector2(0.29, 0.29)
var _shut := 0.0
var _jaw_x := 0.0
var _turn_clock := 0.0
var _last_speed := 0.0
var _push := 0.0
var _load := 0.0
var _recovery_phase := 0.0


func setup(skeleton: Skeleton3D, proportions: Dictionary, seed_v: int) -> void:
	super.setup(skeleton, proportions, seed_v)
	_seed = seed_v
	gaze.setup(seed_v)
	feet.setup(skeleton, proportions)
	_ox.resize(BODY)
	_ov.resize(BODY)
	mouth_height = mouth_at(_cur_rot, Vector3.ZERO).y
	_fitness = float(j.get("condicionamento", 0.5))
	_restriction = smoothstep(42.0, 84.0, float(j.get("age", 30))) * (1.0 - _fitness * 0.81)
	manner(seed_v, {}, proportions.get("jeito", {}))


func manner(seed_v: int, traits: Dictionary, values_now: Dictionary) -> void:
	_seed = seed_v
	_traits = traits
	_ways = values_now
	set_persona(persona)


func _own_ways() -> void:
	# quem foi ajustado no editor (ou tem jeito próprio na ficha) segue o ajuste; os outros ficam com a persona
	var chosen := style.duplicate()
	Manner.apply(chosen, Manner.values(_traits, _ways, _seed), str(_ways.get("mao", "")))
	for k: String in ["contato", "expressao", "sorriso"]:
		style[k] = chosen[k]
	for k: String in {"postura": ["coluna", "peito", "cabeca"], "passo": ["passo"], "bracos": ["braco"], "quadril": ["quadril"], "gesto": ["gesto"], "mao": ["mao"]}:
		if _ways.has(k):
			for q: String in {"postura": ["coluna", "peito", "cabeca"], "passo": ["passo"], "bracos": ["braco"], "quadril": ["quadril"], "gesto": ["gesto"], "mao": ["mao"]}[k]:
				style[q] = chosen[q]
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
		"torto": rng.randf_range(-0.30, 0.30), "sobe": rng.randf_range(-1.0, 1.0),        # ninguém sorri nem ergue a sobrancelha igual dos dois lados
		"ritmo": rng.randf_range(0.90, 1.12), "troca": rng.randf_range(0.78, 1.35), "fundo": rng.randf_range(0.8, 1.0), "gosto": {},
	}
	var g: Dictionary = style["gosto"]
	for k: String in ["ombro_opp", "quadril", "junta", "costas", "queixo", "solta", "aberta", "aponta", "corta", "peito", "conta", "abre", "baixa"]:
		g[k] = rng.randf_range(-0.5, 0.5)


## Personalidade e idade no corpo. d: idade e, de 0 a 1, ext, conf, nervo, agr, sens, impulso. O que faltar vale 0,5.
func set_persona(d: Dictionary) -> void:
	persona = d
	_personal(_seed)
	var v := func(k: String) -> float: return clampf(float(d.get(k, 0.5)), 0.0, 1.0) - 0.5
	var ext: float = v.call("ext")
	var conf: float = v.call("conf")
	var nerve: float = v.call("nervo")
	var old := clampf((float(d.get("idade", 30)) - 42.0) / 26.0, 0.0, 1.0)
	style["ritmo"] = clampf(float(style["ritmo"]) * (1.0 + 0.24 * ext + 0.20 * nerve + 0.14 * float(v.call("impulso"))) * (1.0 - 0.17 * old), 0.74, 1.30)
	style["gesto"] = clampf(float(style["gesto"]) * (1.0 + 0.9 * ext), 0.4, 1.6)
	style["troca"] = float(style["troca"]) * (1.0 - 0.45 * nerve + 0.25 * old)
	style["passo"] = float(style["passo"]) * (1.0 - 0.07 * old + 0.05 * conf)
	style["braco"] = float(style["braco"]) * (1.0 - 0.2 * old + 0.3 * ext)
	style["coluna"] = float(style["coluna"]) + 5.0 * old - 4.0 * conf + 2.0 * nerve
	style["peito"] = float(style["peito"]) + 3.0 * old - 5.0 * conf
	style["cabeca"] = float(style["cabeca"]) - 4.0 * conf - 2.5 * old
	style["fundo"] = float(style["fundo"]) * (1.0 - 0.22 * old)
	var g: Dictionary = style["gosto"]
	for q: Array in [["ombro_opp", -0.8 * ext - 0.4 * conf + 0.5 * float(v.call("agr"))], ["junta", 1.0 * nerve - 0.7 * conf], ["quadril", 1.2 * conf + 0.4 * ext], ["costas", 0.6 * old - 0.5 * nerve],
			["queixo", 0.6 * nerve - 0.4 * ext], ["solta", -0.7 * nerve], ["aberta", 1.2 * ext], ["abre", 1.2 * ext], ["aponta", 1.5 * float(v.call("agr"))], ["corta", 1.1 * float(v.call("agr"))], ["peito", 1.3 * float(v.call("sens"))], ["baixa", -1.0 * ext]]:
		g[q[0]] = float(g[q[0]]) + float(q[1])
	gaze.temper(0.5 + nerve, 0.5 + conf)
	_own_ways()


## O nó mudou de lugar e de rumo sem o corpo sair de onde está: refaz a pose atual no referencial novo.
func rebase(turn: Quaternion, off: Vector3) -> void:
	_cur_root = turn * (_rest_root + _cur_root) + off - _rest_root
	_from_root = turn * (_rest_root + _from_root) + off - _rest_root
	_cur_rot = _cur_rot.duplicate()
	_cur_rot[B.RAIZ] = turn * (_cur_rot[B.RAIZ] as Quaternion)
	_spring = false
	_raw = []
	_out2 = []
	_from_rot[B.RAIZ] = turn * (_from_rot[B.RAIZ] as Quaternion)


static func seated(p: String) -> bool:
	return p in SEATED or p != "chorar" and HumanAnimator.is_seated_pose(p)      # aqui se chora em pé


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


## Saia: a folha da frente acompanha a perna mais adiantada e a de trás a mais atrasada; do joelho para baixo o
## pano cai a prumo, a menos que a canela o empurre. Volta devagar, como pano, e nenhuma perna atravessa.
var _skirt_b: Array = []
var _skirt_a := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _skirt_seen := false


func _skirt_step(rots: Array, dt: float) -> void:
	if not _skirt_seen:
		_skirt_seen = true
		for n: String in ["saia_f", "saia_t", "saia_fb", "saia_tb"]:
			var b := sk.find_bone(n)
			if b >= 0:
				_skirt_b.append(b)
	if _skirt_b.size() < 4:
		return
	var hip := sk.get_bone_rest(_skirt_b[0]).origin
	var knee := sk.get_bone_rest(_skirt_b[2]).origin
	var down := (rots[B.RAIZ] as Quaternion).inverse() * Vector3.DOWN
	var hang := clampf(atan2(down.z, -down.y), -1.2, 1.2) if down.y < -0.2 else 0.0
	var ankles: Array = []
	var fore := -INF
	var aft := INF
	for s: int in [1, -1]:
		var th: Quaternion = rots[B.COXA_E if s == 1 else B.COXA_D]
		var d := th * Vector3.DOWN
		var a := atan2(d.z, -d.y)
		if a < -2.2:
			a += TAU
		fore = maxf(fore, a)
		aft = minf(aft, a)
		var kn := th * (knee - hip)
		ankles.append(kn + th * ((rots[B.CANELA_E if s == 1 else B.CANELA_D] as Quaternion) * sk.get_bone_rest(B.PE_E if s == 1 else B.PE_D).origin))
	var want := PackedFloat32Array([fore, aft, hang, hang])
	for i in 2:
		var piv := Quaternion(Vector3.RIGHT, -want[i]) * (knee - hip)
		for q: Vector3 in ankles:
			var v := q - piv
			if v.y < -0.05:
				want[2 + i] = maxf(want[2 + i], atan2(v.z, -v.y)) if i == 0 else minf(want[2 + i], atan2(v.z, -v.y))
	var k := 1.0 - exp(-11.0 * dt)
	for i in 4:
		var out := want[i] > _skirt_a[i] if i % 2 == 0 else want[i] < _skirt_a[i]
		_skirt_a[i] = want[i] if out or dt <= 0.0 or absf(want[i] - _skirt_a[i]) > 1.0 else lerpf(_skirt_a[i], want[i], k)
		sk.set_bone_pose_rotation(_skirt_b[i], Quaternion(Vector3.RIGHT, -_skirt_a[i]))
		var up := Quaternion(Vector3.RIGHT, -_skirt_a[i % 2])
		# sentada, a coxa engrossa: a folha da frente deita por cima dela
		var lap := up * Vector3(0, 0, 0.008 * smoothstep(0.5, 1.4, _skirt_a[0])) if i % 2 == 0 else Vector3.ZERO
		sk.set_bone_pose_position(_skirt_b[i], hip + lap + (up * (knee - hip) if i >= 2 else Vector3.ZERO))


func muscle_step(dt: float) -> void:
	effort = move_toward(effort, 1.0 if pose in ["treinar", "saco", "prova_segurar", "abdominal", "supino"] or str(pair.get("kind", "")) in ["empurrao", "cara_a_cara"] else 0.45, dt * 1.5)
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
	# cada um no seu ritmo: a energia e o humor do momento puxam para cima ou para baixo; a dois, todos no mesmo relógio
	var pace := float(style["ritmo"]) * lerpf(1.0, _e("andar_vel", 1.0), 0.6) * lerpf(0.90, 1.04, clampf(energy, 0.0, 1.0)) if pair.is_empty() else 1.0
	tempo = lerpf(tempo, clampf(pace, 0.62, 1.4), 1.0 - exp(-1.5 * delta))
	t += delta * tempo
	pose_t += delta * tempo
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
	var len_k := 1.0
	if v > 2.35 and _mocap_ok():
		stride = MocapClips.cycle("trote") * hip_h / 0.9015
		len_k = clampf(v / 2.7, 0.8, 1.3)
	elif _mocap_ok():
		# devagar o passo encurta e a cadência cai junto; depressa, os dois crescem
		stride = MocapClips.cycle("andar") * 1.02 * hip_h / 0.9015
		len_k = clampf(sqrt(maxf(v, 0.0) / 1.2), 0.42, 1.28)
	else:
		stride = hip_h * lerpf(1.1, 1.65, clampf(v / 1.6, 0.0, 1.0))
	len_k *= lerpf(1.0, _e("andar_vel", 1.0), 0.6) * float(style["passo"])
	len_k *= 1.0 - 0.113 * _restriction - 0.06 * (float(j.get("wt", 0.4)) - 0.4) - 0.033 * _load + 0.084 * gait.x
	feet.step_len = lerpf(feet.step_len, len_k, 1.0 - exp(-8.0 * delta))
	_phase = fposmod(_phase + delta * v / maxf(stride * feet.step_len, 0.1), 1.0)
	_voice_slow = lerpf(_voice_slow, maxf(voice, 0.0) if talking else 0.0, 1.0 - exp(-4.5 * delta))
	_walk_k = move_toward(_walk_k, smoothstep(0.03, 0.30, speed) if pose == "andar" else 0.0, delta * 4.0)
	if action != "":
		action_t += delta
		if action_t > action_len:
			action = ""
	var tense := clampf(_e("tension") + stress * 0.5, 0.0, 1.0)
	gaze.step(look_target, look_w, look_d, look_face, delta, clampf(_e("olhar_vaga", 1.0), 0.4, 1.8), energy, talking, tense)
	_look_now = gaze.head
	last_dt = delta
	var tgt := _compute(pose)
	var rots: Array = tgt[0]
	var root: Vector3 = tgt[1]
	root = _settle(rots, root, delta)
	if _blend < 1.0:
		_blend = minf(_blend + delta / _fade, 1.0)
		var sat := seated(_from_pose)
		var sit := seated(pose)
		if _soft:
			pass                      # a mola de _settle já leva de uma pose à outra
		elif (pose in LYING) != (_from_pose in LYING) and pose not in WATER and _from_pose not in WATER:
			root = _bed_transition(rots, root, _blend, pose in LYING)
		else:
			var k := smoothstep(0.0, 1.0, _blend)
			for i in rots.size():
				rots[i] = (_from_rot[i] as Quaternion).slerp(rots[i], k)
			var end := root
			root = _from_root.lerp(root, k)
			if sat != sit and pose != "sentado_borda" and _from_pose != "sentado_borda":
				root = _chair_transition(rots, _from_root, end, _blend, sit)
	if _blend < 1.0 and (pose in Acts.CHAO or _from_pose in Acts.CHAO):
		# descendo ou levantando, o pé não atravessa o piso
		var low := INF
		for b: int in [B.PE_E, B.PE_D]:
			low = minf(low, fk(rots, root, b).origin.y)
		root.y += maxf(0.0, 0.055 - low)
	_out2 = _cur_rot
	if lod <= 1:
		root = feet.apply(rots, root, _rest_root, pose, _walk_k if pose == "andar" else 0.0, delta)
	else:
		feet.reset()
	_cur_rot = rots
	_cur_root = root
	for i in rots.size():
		sk.set_bone_pose_rotation(i, rots[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)
	_skirt_step(rots, delta)
	if face_on:
		_face_layer(minf(delta, 0.25))
		_face_rested = false
	elif not _face_rested:
		_face_rest_pose()
		_fingers(1.0)


# ------------------------------------------------------------------ inércia

const BODY := 19                   # ossos do corpo; rosto e dedos têm a própria suavização
## Quem chega primeiro: o tronco puxa, o braço vem atrás e a mão por último.
const PACE := [1.1, 1.15, 1.1, 1.0, 0.95, 1.0, 0.92, 0.84, 0.74, 1.0, 0.92, 0.84, 0.74, 1.05, 1.0, 1.0, 1.05, 1.0, 1.0]
var _soft := false                 # esta troca de pose é por inércia, não por mistura de duas poses paradas
var _spring := false
var _ox: Array[Vector3] = []       # quanto cada junta ainda está longe da pose (vetor de rotação) e a que velocidade
var _ov: Array[Vector3] = []
var _oroot := Vector3.ZERO
var _oroot_v := Vector3.ZERO
var _w := 9.0
var _raw: Array = []               # pose pedida no quadro passado e no anterior
var _raw2: Array = []
var _raw_root := Vector3.ZERO
var _out2: Array = []              # pose entregue dois quadros atrás
var _root2 := Vector3.ZERO
var _swap := false                 # acabou de trocar de pose


static func _rv(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var n := v.length()
	return v * (2.0 * atan2(n, q.w) / n) if n > 1e-6 else v * 2.0


static func _qv(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 1e-5 else Quaternion.IDENTITY


## Famílias com caminho próprio (cadeira, cama, chão, água): a mistura antiga conhece o percurso.
static func _routed(from: String, to: String) -> bool:
	return seated(from) != seated(to) or (from in LYING) != (to in LYING) or (from in Acts.CHAO) != (to in Acts.CHAO) or (from in MOUNT) != (to in MOUNT) or (from in WATER) != (to in WATER)


func set_pose(p: String, fade := 0.25) -> void:
	if p == pose:
		return
	var was := pose
	super.set_pose(p, fade)
	_soft = not _routed(was, p)
	_swap = true
	_w = 5.2 / maxf(fade, 0.2)
	if p == "andar" and was not in WATER:
		# sai com a perna que está livre do peso
		_phase = 0.10 if support_motion.side > 0.0 else 0.60
		feet.step_len = 0.55


## Nenhuma junta pula. A cada quadro compara a pose pedida com a anterior; se ela saltou (troca de pose, de gesto, de
## jeito de sentar), o salto vira uma distância que uma mola sem rebote consome, partindo da velocidade que o corpo tinha.
func _settle(rots: Array, root: Vector3, dt: float) -> Vector3:
	var now := rots.slice(0, BODY)
	var hit := false
	if _swap:
		hit = _soft
		if not _soft:
			_spring = false
	elif dt > 0.0 and _raw.size() == BODY and _raw2.size() == BODY:
		var slack := 1.0 + clampf(dt * 60.0 - 1.0, 0.0, 4.0)
		for i in BODY:
			var a0 := 1.0 - absf((now[i] as Quaternion).dot(_raw[i]))
			if a0 > 0.00093 * slack * slack:      # mais de 5 graus num sessenta avos de segundo
				var a1 := 1.0 - absf((_raw[i] as Quaternion).dot(_raw2[i]))
				if sqrt(a0) > sqrt(maxf(a1, 0.0)) * 1.5 + 0.030 * slack:
					hit = true
					if i == 0 and a0 > 0.12:
						_w = 2.6              # virar o corpo na cama leva tempo
						break
					_w = minf(_w if _spring else 8.0, 8.0) if i > 0 else 5.0
		if not hit and root.distance_to(_raw_root) > 0.03 * slack:
			hit = true
			_w = 6.0
	if hit and dt > 0.0:
		var calm := _swap or _raw2.size() != BODY or _raw.size() != BODY
		for i in BODY:
			_ox[i] = _rv((_cur_rot[i] as Quaternion) * (now[i] as Quaternion).inverse())
			var v := _rv((_cur_rot[i] as Quaternion) * (_out2[i] as Quaternion).inverse()) / dt if _out2.size() > i else Vector3.ZERO
			if not calm:
				v -= _rv((_raw[i] as Quaternion) * (_raw2[i] as Quaternion).inverse()) / dt
			_ov[i] = v.limit_length(7.0)
		_oroot = _cur_root - root
		_oroot_v = ((_cur_root - _root2) / dt).limit_length(1.2) if calm else Vector3.ZERO
		_spring = true
	_raw2 = _raw
	_raw = now
	_raw_root = root
	_root2 = _cur_root
	_swap = false
	if not _spring:
		return root
	var live := false
	for i in BODY:
		var w: float = _w * PACE[i]
		var e := exp(-w * dt)
		var x := _ox[i]
		var j1: Vector3 = (_ov[i] + x * w) * dt
		_ov[i] = (_ov[i] - j1 * w) * e
		x = (x + j1) * e
		_ox[i] = x
		if x.length_squared() > 0.00001:
			live = true
			rots[i] = (_qv(x) * (rots[i] as Quaternion)).normalized()
	var er := exp(-_w * dt)
	var jr := (_oroot_v + _oroot * _w) * dt
	_oroot_v = (_oroot_v - jr * _w) * er
	_oroot = (_oroot + jr) * er
	_spring = live or _oroot.length() > 0.001
	return root + _oroot


## Deitar passa por sentar na cama; levantar faz o caminho de volta.
## Com `bed_edge` a pessoa senta na beirada, virada para fora, e gira o corpo com as pernas no alto.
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
	if not bed_edge.is_empty():
		var turn := Quaternion(Vector3.UP, float(bed_edge["yaw"]))
		mroot = turn * mroot + (bed_edge["p"] as Vector3)
		mid[B.RAIZ] = turn * (mid[B.RAIZ] as Quaternion)
	var out := _from_root.lerp(mroot, u).lerp(root, w)
	var aim := rots.duplicate()
	for i in rots.size():
		rots[i] = (_from_rot[i] as Quaternion).slerp(mid[i], u).slerp(rots[i], w)
	if not bed_edge.is_empty():
		# as pernas passam por cima da beirada, não por dentro do colchão
		var up := sin(PI * (w if lying else 1.0 - u)) if (w > 0.0 if lying else u < 1.0) else 0.0
		# e os braços apoiam no colchão até o tronco chegar: a mão só vai para a nuca com a pessoa já deitada
		var hold := smoothstep(0.78, 1.0, k) if lying else smoothstep(0.0, 0.2, k)
		for i: int in [B.BRACO_E, B.ANTEBRACO_E, B.MAO_E, B.BRACO_D, B.ANTEBRACO_D, B.MAO_D]:
			if lying and w > 0.0:
				rots[i] = (mid[i] as Quaternion).slerp(aim[i], hold)
			elif not lying and w <= 0.0:
				rots[i] = (_from_rot[i] as Quaternion).slerp(mid[i], hold)
		rots[B.COXA_E] *= qx(-34.0 * up)
		rots[B.COXA_D] *= qx(-30.0 * up)
		out.y += 0.05 * up
	return out


func snap_pose(p: String) -> void:
	super.snap_pose(p)
	_spring = false
	_swap = false
	_soft = false
	_raw = []
	_raw2 = []
	_out2 = []
	feet.reset()
	if look_w > 0.25:
		gaze.fix = look_target
	gaze.head = gaze.fix * 0.7
	_look_now = gaze.head
	_curl_now = curl
	_fingers(1.0)


func _compute(p: String) -> Array:
	items.clear()
	contacts.clear()
	curl = Vector2(0.29, 0.29)
	lone = 0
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
	if _voice_slow > 0.02 and not asleep:
		# quem fala marca a frase com a cabeça
		var m := _voice_slow * float(style["gesto"])
		r[B.CABECA] *= qx(4.5 * (m - 0.25 * _voice_slow) * sin(t * 3.1 + _var * 5.0) + 2.0 * m) * qz(1.8 * m * sin(t * 1.9 + _var * 8.0))
	if absf(accel) > 0.05 and p in ["andar", "em_pe", "conversar", "ouvir"]:
		# o tronco puxa o passo na saída e fica para trás na freada
		r[B.RAIZ] *= qx(clampf(accel * 1.5, -3.0, 4.5))
		r[B.CABECA] *= qx(-clampf(accel * 0.9, -2.0, 3.0))
	if door_w > 0.01 and p in ["andar", "em_pe"]:
		var hs := 1 if door.x > 0.0 else -1
		reach(r, root, hs, door, Vector3(-0.15 * hs, 0.55, 0.8), Vector3(0, -0.1, 1), Vector3(hs, -0.8, -0.3), smoothstep(0.0, 1.0, door_w), false)
		r[B.PEITO] *= qy(-7.0 * hs * door_w)
	if step_turn > 0.01 and lod > 1 and p in ["em_pe", "conversar", "ouvir", "discutir", "chorar", "rir"]:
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
		curl = Vector2(0.29, 0.29)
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
	if p in LYING or p in WATER or p in Acts.CHAO or p in ["comer", "beber", "fumar", "vomitar", "banho"]:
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
	if p in Acts.SEM_OLHAR:
		return
	var lying := p in LYING or p == "boiar"
	var y := clampf(rad_to_deg(_look_now.x), -74.0, 74.0) * (0.4 if lying else 1.0)
	var x := clampf(rad_to_deg(_look_now.y), -30.0, 34.0) * (0.3 if lying else 1.0)
	# a cabeça se divide pela coluna: pouco no peito, o resto no pescoço e no crânio; ao virar ela tomba um tico
	r[B.PEITO] *= qy(y * 0.15)
	r[B.PESCOCO] *= qy(y * 0.31) * qx(x * 0.36)
	r[B.CABECA] *= qy(y * 0.54) * qx(x * 0.64) * qz(-y * 0.05)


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
	if drunk > 0.02 and p not in LYING and p not in WATER and p not in Acts.CHAO:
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


## Correr de verdade usa o trote captado; o de conta fica para quem não tem o clipe.
func _locomotion(r: Array, p: String) -> Vector3:
	if p == "esgueirar" or not _mocap_ok() or not MocapClips.has("trote"):
		return super._locomotion(r, p)
	var rt := mocap.sample("trote", _phase * MocapClips.length("trote"), r, 1.0)
	r[B.COLUNA] *= qx(3.0)
	var arm := _e("andar_braco", 1.0) * lerpf(0.8, 1.1, clampf(float(style["braco"]) - 0.5, 0.0, 1.0))
	for b: int in [B.BRACO_E, B.BRACO_D]:
		r[b] = Quaternion.IDENTITY.slerp(r[b], clampf(arm, 0.5, 1.2))
	return Vector3(rt.x * 0.6, rt.y * 0.8 + 0.01, 0.0)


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
	if pose not in ["dormir", "desmaio"]:
		_eyes(Bn)
	# canto da boca: sobe e abre no sorriso, desce na tristeza, aperta na raiva
	var hh := float(j.get("head_h", 0.23))
	var sm := clampf(_e("sorriso") * lerpf(0.72, 1.28, style.expressao) + 0.75 * laugh - 0.5 * cry + 0.13, -1.0, 1.25)
	lips.step(delta, voice)
	var wide := _e("boca_larga")
	var press := _e("aperta") * (0.25 if talking else 1.0)
	var one_side := _e("canto_lado")
	if wide < 0.0:
		wide *= 0.35                       # bico quase nunca é o que o rosto quer dizer
	_seal = lerpf(_seal, lip_contact, 1.0 - exp(-delta * 19.0))
	sm *= 1.0 - 0.7 * _seal
	var articulation: Vector4 = lips.value
	if talking and lips.text != "":
		# a boca acompanha as letras da frase: "o" e "u" fecham o bico, "e" e "i" abrem, "b", "m" e "p" juntam os lábios
		wide += articulation.y * 0.62
		press = maxf(press, articulation.w * 0.85)
	elif talking and voice >= 0.0:
		wide += (sin(t * 13.7 + _var * 9.0) * 0.6 + sin(t * 8.3 + 1.3) * 0.5) * 0.42 * clampf(_voice_x * 1.6, 0.0, 1.0)
	for side: int in [1, -1]:
		var bb: int = Bn.BOCA_E if side == 1 else Bn.BOCA_D
		if _face_rest.has(bb):
			# em repouso a boca é reta; o torto de cada um só aparece quando ela se mexe
			var one := 1.0 + side * float(style["torto"]) * smoothstep(0.25, 1.0, absf(sm))
			var smirk := one_side * (1.0 if side == (1 if float(style["sobe"]) > 0.0 else -1) else -0.22)
			var up := maxf(sm, 0.0) * one
			sk.set_bone_pose_position(bb, (_face_rest[bb] as Vector3) + Vector3(side * (0.040 * up + 0.034 * wide + 0.022 * smirk + 0.006 * press), 0.060 * sm * one - 0.012 * absf(sm) + 0.046 * smirk - 0.012 * press, -0.026 * up - 0.014 * maxf(smirk, 0.0) - 0.012 * press) * hh)
	if not talking and encounter.weight < 0.01:
		jaw_open = maxf(jaw_open, maxf(_e("boca_abre"), 0.0) * 1.7 + 7.0 * maxf(sm - 0.62, 0.0))
	if press > 0.05 and jaw_open < 1.0:
		jaw_open = -1.3 * clampf(press, 0.0, 1.0)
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
		sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(0.5 + 8.5 * clampf(0.75 + 0.27 * float(style["gesto"]), 0.8, 1.2) * pow(_voice_x, 0.8)))
	elif (_jaw_x > 0.3 or _jaw_x < -0.1) and not talking:
		sk.set_bone_pose_rotation(Bn.MANDIBULA, qx(_jaw_x * (0.75 if _jaw_x > 0.0 else 1.0)))
	if portrait:
		sk.set_bone_pose_rotation(Bn.OLHO_E, Quaternion.IDENTITY)
		sk.set_bone_pose_rotation(Bn.OLHO_D, Quaternion.IDENTITY)
		sk.set_bone_pose_rotation(Bn.PALPEBRA_E, qx(clampf(_e("palpebra") + 7.0 * _e("bochecha"), -9.0, 9.0)))
		sk.set_bone_pose_rotation(Bn.PALPEBRA_D, qx(clampf(_e("palpebra") + 7.0 * _e("bochecha"), -9.0, 9.0)))
	_channels(sm, wide, press, one_side)


const Fine = preload("res://scripts/reality/view/avatar_head.gd")
var _chan := PackedFloat32Array()
var _chan_side := 9.0


## Traduz o rosto do momento para os 16 canais da pele (Fine.CHANNELS). Pálpebra e mandíbula saem da pose dos ossos,
## que várias ações já mexem; boca e testa saem dos parâmetros da emoção.
func _channels(sm: float, wide: float, press: float, one_side: float) -> void:
	var mats: Array = sk.get_meta("rosto", [])
	if mats.is_empty():
		return
	var Bn = B.Bn
	var v := PackedFloat32Array()
	v.resize(16)
	var fav := 1 if float(style["sobe"]) > 0.0 else -1
	for side: int in [1, -1]:
		var q := sk.get_bone_pose_rotation(Bn.PALPEBRA_E if side == 1 else Bn.PALPEBRA_D)
		var lid := rad_to_deg(2.0 * atan2(q.x, q.w))
		v[0 if side == 1 else 1] = smoothstep(2.0, 34.0, lid)
		v[2] = maxf(v[2], clampf(-lid / 9.0, 0.0, 1.0))
		var one := 1.0 + side * float(style["torto"]) * smoothstep(0.25, 1.0, absf(sm))
		v[8 if side == 1 else 9] = clampf(0.92 * maxf(sm, 0.0) * one + 0.62 * one_side * (1.0 if side == fav else -0.15), 0.0, 1.0)
	var jaw := sk.get_bone_pose_rotation(Bn.MANDIBULA)
	var open := rad_to_deg(2.0 * atan2(jaw.x, jaw.w)) / 28.26
	var cheek := maxf(_e("bochecha"), 0.0)
	v[3] = clampf(0.55 * cheek + 0.35 * laugh + 0.25 * press + 0.30 * cry, 0.0, 1.0)
	var brow := _e("sobrancelha") - 0.10
	var tilt := (_e("inclina_sob") - 5.0) / 7.0
	var furrow := _e("franze")
	var beat := 0.30 * clampf(_voice_slow * 1.8 - 0.35, 0.0, 1.0) if talking else 0.0
	v[4] = clampf(0.75 * maxf(brow, 0.0) + 0.75 * maxf(tilt, 0.0) + 0.6 * cry + beat, 0.0, 1.0)
	v[5] = clampf(0.85 * maxf(brow, 0.0) - 0.25 * maxf(tilt, 0.0) + beat, 0.0, 1.0)
	v[6] = clampf(0.75 * furrow + 0.55 * maxf(-brow, 0.0) + 0.55 * maxf(-tilt, 0.0) + 0.35 * cry, 0.0, 1.0)
	v[7] = clampf(0.45 * maxf(-tilt, 0.0) + 0.2 * laugh + 0.25 * maxf(one_side, 0.0) * furrow, 0.0, 0.7)
	v[10] = clampf(maxf(-sm, 0.0) * 0.85 + 0.55 * cry, 0.0, 1.0)
	v[11] = clampf(open, 0.0, 1.0)
	v[12] = clampf(press, 0.0, 1.0) * 0.7 * (1.0 - smoothstep(0.02, 0.10, open))
	v[13] = clampf(maxf(wide, 0.0) * 0.55, 0.0, 0.7)
	v[14] = clampf(maxf(-wide, 0.0) * 0.9 + (0.5 * float(pair.get("w", 0.0)) if str(pair.get("kind", "")).begins_with("beijo") else 0.0), 0.0, 0.9)
	var solo := clampf(_e("sob_lado") * 0.85, -1.0, 1.0) * fav
	if _chan.size() == 16 and absf(solo - _chan_side) < 0.004:
		var d := 0.0
		for i in 16:
			d = maxf(d, absf(v[i] - _chan[i]))
		if d < 0.004:
			return
	_chan = v
	_chan_side = solo
	Fine.express(mats, v, solo)


## Olho no alvo, pálpebra que acompanha e piscada que fecha rápido e abre devagar.
func _eyes(Bn: Variant) -> void:
	gaze.aim(fk(_cur_rot, _cur_root, B.CABECA).basis)
	var e := gaze.eye + _eye_lead
	_eye_lead = Vector2.ZERO
	e.y -= _e("olhar_baixo") * (0.35 if look_w > 0.25 else 1.0)
	e = Vector2(clampf(e.x, -34.0, 34.0), clampf(e.y, -28.0, 22.0))
	var open := clampf(_e("palpebra") + gaze.lid + 8.5 * _e("bochecha"), -8.0, 26.0)
	var lid := lerpf(open, 34.0, maxf(_shut, gaze.shut()))
	var v := gaze.verge() if look_w > 0.25 else 0.4
	for side: int in [1, -1]:
		sk.set_bone_pose_rotation(Bn.OLHO_E if side == 1 else Bn.OLHO_D, qy(e.x - side * v) * qx(-e.y + (lid - open) * 0.10))
		sk.set_bone_pose_rotation(Bn.PALPEBRA_E if side == 1 else Bn.PALPEBRA_D, qx(lid))
	# a sobrancelha sobe com o olho e com a ênfase da voz, uma mais que a outra
	var hh := float(j.get("head_h", 0.23))
	var acc := clampf(e.y * 0.012, 0.0, 0.2) + (0.30 * clampf(_voice_slow * 1.8 - 0.35, 0.0, 1.0) if talking else 0.0)
	for side: int in [1, -1]:
		var sb: int = Bn.SOBRANCELHA_E if side == 1 else Bn.SOBRANCELHA_D
		if _face_rest.has(sb):
			var solo := _e("sob_lado") * (1.0 if side == (1 if float(style["sobe"]) > 0.0 else -1) else -0.45)
			var extra := (1.05 * solo + acc * (1.0 + 0.7 * side * float(style["sobe"])) + 0.10 * side * float(style["sobe"]) * clampf(_e("sobrancelha") + _e("franze"), 0.0, 1.0)) * 0.030
			sk.set_bone_pose_position(sb, sk.get_bone_pose_position(sb) + Vector3(0, extra * hh, 0))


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
			if point and f == maxi(lone, 1):
				flex = 0.03
			var spread := (2.5 - f) * (0.8 - 4.4 * minf(g * 2.0, 1.0))        # a malha em descanso já vem com a mão aberta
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
