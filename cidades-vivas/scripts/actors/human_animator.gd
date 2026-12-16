class_name HumanAnimator
extends RefCounted
## Animação procedural do corpo gerado pelo HumanBuilder. Cada pose é uma função do tempo que dá a
## rotação de cada osso (e o deslocamento/rotação do quadril); a troca de pose é uma transição
## suave. O andar e a corrida usam fase ligada à velocidade (o pé não escorrega), com balanço de
## quadril, contra-rotação do tronco e braços. Poses de cena (sentar, deitar, banho, comer, mirar,
## socar, binóculo, celular...) usam os mesmos ossos. Tudo parametrizado para crescer fácil:
## uma pose nova é só mais um "match".

const B = preload("res://scripts/actors/human_builder.gd")

var sk: Skeleton3D
var j: Dictionary
var H := 1.72
var pose := "em_pe"
var speed := 0.0               # m/s (para o ciclo de passos)
var seat_h := 0.46             # altura do assento quando sentado
var lie_h := 0.58              # altura do colchão quando deitado
var look := 0.0                # giro da cabeça (rad)
var action := ""               # ação curta por cima da pose (soco, aceno)
var action_t := 0.0
var t := 0.0
var pose_t := 0.0              # tempo desde que a pose atual começou (levantar, debruçar)
var lean_h := 1.0              # altura do apoio ao debruçar (parapeito, balcão)
var lean_off := 0.0            # quanto o quadril vai para a frente (+) ou para trás (-) até o apoio
## Bicicleta, skate e surf (ver BikeRide, SkateRide, SurfRide): quem anda põe aqui o estado.
var crank := 0.0               # ângulo do pedivela (rad); 0 = pedal esquerdo embaixo
var ride_bb := Vector3(0, 0.3, 0.15)   # movimento central no corpo (y, z) e raio do pedivela em x
var crank_r := 0.17
var bars := Vector3(0, 0.94, 0.58)     # pegada do guidão no corpo (y, z); x = meia largura
var ride_crouch := 0.0         # 0..1 o quanto dobra os joelhos (skate, surf, bike em pé)
var ride_lean := 0.0           # graus de inclinação do tronco para dentro da curva
var push_phase := 0.0          # 0..1 ciclo da remada do skate ou da braçada na prancha
var _phase := 0.0
var _blend := 1.0
var _fade := 0.25
var _from_rot: Array = []
var _from_root := Vector3.ZERO
var _cur_rot: Array = []
var _cur_root := Vector3.ZERO
var _rest_root := Vector3.ZERO
var _var := 0.0                # variação pessoal (cada um mexe um pouco diferente)


func setup(skeleton: Skeleton3D, proportions: Dictionary, seed_v: int) -> void:
	sk = skeleton
	j = proportions
	H = float(j.get("H", 1.72))
	_rest_root = sk.get_bone_rest(B.RAIZ).origin
	_var = float(seed_v % 1000) / 1000.0
	t = _var * 10.0
	_cur_rot.resize(B.BONE_NAMES.size())
	_from_rot.resize(B.BONE_NAMES.size())
	for i in _cur_rot.size():
		_cur_rot[i] = Quaternion.IDENTITY
		_from_rot[i] = Quaternion.IDENTITY


func set_pose(p: String, fade := 0.25) -> void:
	if p == pose:
		return
	if pose.begins_with("skate") or pose.begins_with("surf"):
		look = 0.0
	_from_rot = _cur_rot.duplicate()
	_from_root = _cur_root
	pose = p
	pose_t = 0.0
	_fade = maxf(fade, 0.01)
	_blend = 0.0


## Troca de pose partindo de uma pose dada de fora (a do ragdoll quando ele desliga), para o
## corpo sair da física e entrar na animação sem pular.
func set_pose_from(p: String, rots: Array, root: Vector3, fade := 0.4) -> void:
	pose = p
	pose_t = 0.0
	_from_rot = rots.duplicate()
	_from_root = root
	_cur_rot = rots.duplicate()
	_cur_root = root
	_fade = maxf(fade, 0.01)
	_blend = 0.0


## O corpo andou `off` no chão sem a pose mudar de lugar (fim do levantar): desconta do quadril.
func shift_root(off: Vector3) -> void:
	_from_root -= off
	_cur_root -= off


## Duração das poses que acabam sozinhas.
static func pose_length(p: String) -> float:
	return {"levantar_costas": 1.7, "levantar_brucos": 1.9}.get(p, 0.0)


## Onde o quadril termina no chão (frente do corpo) ao fim de uma pose de levantar.
static func getup_offset(p: String, H: float) -> float:
	return {"levantar_costas": 0.26 * H, "levantar_brucos": -0.06 * H}.get(p, 0.0)


func play_action(a: String) -> void:
	action = a
	action_t = 0.0


func update(delta: float) -> void:
	t += delta
	pose_t += delta
	var stride := 0.0
	var hip_h := float(j.get("hip", 0.9))
	if speed > 2.6:
		stride = hip_h * 2.7
	else:
		stride = hip_h * 1.55
	_phase = fposmod(_phase + delta * speed / maxf(stride, 0.1), 1.0)
	if action != "":
		action_t += delta
		if action_t > 0.6:
			action = ""
	var tgt := _compute(pose)
	var rots: Array = tgt[0]
	var root: Vector3 = tgt[1]
	if _blend < 1.0:
		_blend = minf(_blend + delta / _fade, 1.0)
		var k := smoothstep(0.0, 1.0, _blend)
		for i in rots.size():
			rots[i] = (_from_rot[i] as Quaternion).slerp(rots[i], k)
		root = _from_root.lerp(root, k)
	_cur_rot = rots
	_cur_root = root
	for i in rots.size():
		sk.set_bone_pose_rotation(i, rots[i])
	sk.set_bone_pose_position(B.RAIZ, _rest_root + root)


# ------------------------------------------------------------------ ajudas

static func qx(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))


static func qy(deg: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(deg))


static func qz(deg: float) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(deg))


func _base() -> Array:
	var r: Array = []
	r.resize(B.BONE_NAMES.size())
	for i in r.size():
		r[i] = Quaternion.IDENTITY
	return r


func _arm(r: Array, side: int, fwd: float, out: float, elbow: float, twist := 0.0, inward := 0.0) -> void:
	## side 1 = esquerda, -1 = direita. fwd: levanta para frente (graus); out: abre para o lado;
	## elbow: dobra o cotovelo; inward: com o braço levantado, traz a mão para o meio do corpo.
	var b := B.BRACO_E if side == 1 else B.BRACO_D
	r[b] = qy(-inward * side) * qz(out * side) * qx(-fwd) * qy(twist * side)
	r[b + 1] = qx(-elbow)


func _leg(r: Array, side: int, fwd: float, knee: float, foot := 0.0, out := 0.0) -> void:
	var b := B.COXA_E if side == 1 else B.COXA_D
	r[b] = qz(out * side) * qx(-fwd)
	r[b + 1] = qx(knee)
	r[b + 2] = qx(foot)


func _breath(r: Array, amp := 1.0) -> void:
	var br := sin(t * 1.6 + _var * 6.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.2 * br * amp)
	r[B.PESCOCO] = r[B.PESCOCO] * qx(0.8 * br * amp)


func _head(r: Array, pitch := 0.0) -> void:
	r[B.CABECA] = r[B.CABECA] * qy(rad_to_deg(look)) * qx(pitch)


# ------------------------------------------------------------------ poses

func _compute(p: String) -> Array:
	var r := _base()
	var root := Vector3.ZERO
	var hip := float(j.get("hip", 0.9))
	match p:
		"andar", "correr", "esgueirar":
			root = _locomotion(r, p)
		"sentado", "sentado_mesa", "sentado_alto", "dirigir", "comer", "balanco":
			root = _sit(r, p, hip)
		"deitado", "dormir", "intimidade", "morto", "caido":
			root = _lie(r, p, hip)
		"caido_brucos", "morto_brucos":
			root = _prone(r, hip)
		"levantar_costas", "levantar_brucos":
			return _getup(p, hip)
		"debrucado":
			root = _lean_over(r, hip)
		"encostado":
			root = _lean_back(r)
		"beirada":
			_stand(r)
			_arm(r, 1, 4, 8, 12)
			_arm(r, -1, 4, 8, 12)
			r[B.COLUNA] = r[B.COLUNA] * qx(10)
			_head(r, 32 + 4 * sin(t * 0.6))
		"empurrar":
			var pw := sin(t * 5.0) * 4.0
			_leg(r, 1, 26 + pw, 30, -10)
			_leg(r, -1, -18 - pw, 8, 18)
			r[B.COLUNA] = qx(22)
			_arm(r, 1, 80, 6, 35)
			_arm(r, -1, 80, 6, 35)
			root = Vector3(0, -0.03 * H, -0.05 * H)
			_head(r, -14)
		"reclinado":
			root = _lie(r, p, hip)
		"nadando":
			root = _swim(r)
		"agachado":
			_leg(r, 1, 75, 125, -45, 6)
			_leg(r, -1, 75, 125, -45, 6)
			r[B.COLUNA] = qx(28)
			r[B.PEITO] = qx(10)
			_arm(r, 1, 50, 10, 70)
			_arm(r, -1, 50, 10, 70)
			root = Vector3(0, -hip * 0.42, -0.06 * H)
			_head(r, -20)
		"em_pe_usando", "cozinhar", "trabalhar":
			_stand(r)
			var w := sin(t * 3.1 + _var * 5.0)
			var w2 := sin(t * 2.3 + 1.0)
			_arm(r, 1, 38 + 8 * w, 8, 70 + 10 * w2)
			_arm(r, -1, 40 - 8 * w2, 8, 68 + 12 * w)
			r[B.COLUNA] = r[B.COLUNA] * qx(6)
			_head(r, 18)
		"em_pe_falando", "conversar":
			_stand(r)
			var g1 := sin(t * 1.7 + _var * 9.0)
			var g2 := sin(t * 2.3 + 2.0 + _var * 3.0)
			_arm(r, 1, 18 + 22 * maxf(g1, 0.0), 10, 30 + 55 * maxf(g1, 0.0), -10)
			_arm(r, -1, 14 + 26 * maxf(g2, 0.0), 10, 25 + 60 * maxf(g2, 0.0), -10)
			_head(r, 4 * sin(t * 2.9))
		"em_pe_vigia", "vigiar":
			_stand(r)
			look = sin(t * 0.4 + _var * 4.0) * 0.9
			_arm(r, 1, -8, 12, 70, 40)
			_arm(r, -1, -8, 12, 70, 40)
			_head(r)
		"banho":
			_stand(r)
			var s1 := sin(t * 4.0)
			_arm(r, 1, 120 + 10 * s1, 30, 120)
			_arm(r, -1, 115 - 10 * s1, 30, 125)
			_head(r, -15)
		"celular":
			_stand(r)
			_arm(r, -1, 25, 25, 150, 20)
			_arm(r, 1, 0, 6, 10)
			look = sin(t * 0.5) * 0.3
			_head(r, 8)
		"binoculo":
			_stand(r)
			_arm(r, 1, 62, 4, 112, 0, 28)
			_arm(r, -1, 62, 4, 112, 0, 28)
			_head(r, -6)
		"mirar":
			_stand(r)
			r[B.PEITO] = r[B.PEITO] * qy(-12)
			_arm(r, -1, 88, 2, 0, 0, 6)
			_arm(r, 1, 80, 0, 28, 0, 40)
			_head(r)
		"rendido":
			_stand(r)
			_arm(r, 1, 0, 160, 25)
			_arm(r, -1, 0, 160, 25)
			_head(r, 10)
		"encolhido":
			_leg(r, 1, 80, 130, -40, 5)
			_leg(r, -1, 80, 130, -40, 5)
			r[B.COLUNA] = qx(40)
			_arm(r, 1, 140, -20, 140)
			_arm(r, -1, 140, -20, 140)
			root = Vector3(0, -hip * 0.45, -0.05 * H)
			_head(r, 30)
		"exercicio", "malhar":
			var pull := 0.5 + 0.5 * sin(t * 2.2)
			_arm(r, 1, 175, 8, 110 * pull)
			_arm(r, -1, 175, 8, 110 * pull)
			_leg(r, 1, 10, 30, 20)
			_leg(r, -1, 6, 35, 20)
			root = Vector3(0, 0.25 + 0.28 * pull, 0)
		"dancar", "brincar":
			var b2 := t * 4.2
			_leg(r, 1, 10 * sin(b2), 20 + 15 * maxf(sin(b2), 0.0))
			_leg(r, -1, -10 * sin(b2), 20 + 15 * maxf(-sin(b2), 0.0))
			_arm(r, 1, 60 + 40 * sin(b2 * 0.5), 30, 60 + 30 * sin(b2))
			_arm(r, -1, 60 - 40 * sin(b2 * 0.5), 30, 60 - 30 * sin(b2))
			r[B.COLUNA] = qz(8 * sin(b2 * 0.5))
			root = Vector3(0.03 * H * sin(b2 * 0.5), -0.02 * H * absf(sin(b2)), 0)
			_head(r, 6 * sin(b2))
		"pular", "jogar_volei":
			var jp := absf(sin(t * 3.0))
			_leg(r, 1, 20 * (1.0 - jp), 40 * (1.0 - jp))
			_leg(r, -1, 20 * (1.0 - jp), 40 * (1.0 - jp))
			_arm(r, 1, 150 * jp + 20, 15, 30)
			_arm(r, -1, 150 * jp + 20, 15, 30)
			root = Vector3(0, jp * 0.35 - (1.0 - jp) * 0.06, 0)
		"taco":
			_stand(r)
			r[B.COLUNA] = qx(30)
			_arm(r, 1, 70, -10, 40)
			_arm(r, -1, 55, -10, 70 + 15 * sin(t * 1.5))
			_head(r, -25)
		"fora":
			_stand(r)
		"pedalar", "pedalar_em_pe", "bike_parado", "bike_solto":
			root = _pedal(r, p)
		"skate", "skate_remar", "skate_freio", "skate_ar":
			root = _skate(r, p)
		"surf_remar", "surf_sentado", "surf_em_pe", "surf_furar":
			root = _surf(r, p)
		"caldo":
			r[B.RAIZ] = qx(fmod(pose_t * 260.0, 360.0)) * qz(30.0 * sin(pose_t * 3.1))
			_arm(r, 1, 120 + 50 * sin(pose_t * 5.0), 60, 40)
			_arm(r, -1, 90 + 60 * sin(pose_t * 4.3 + 1.0), 70, 60)
			_leg(r, 1, 40 + 30 * sin(pose_t * 3.7), 70)
			_leg(r, -1, 20 + 30 * sin(pose_t * 4.1 + 2.0), 50)
			root = Vector3(0, -float(j.get("hip", 0.9)) * 0.5, 0)
		_:
			_stand(r)
			_head(r)
	# ações curtas por cima
	if action == "soco":
		var k := sin(clampf(action_t / 0.35, 0.0, 1.0) * PI)
		_arm(r, -1, 20 + 70 * k, 6, 100 * (1.0 - k))
		r[B.PEITO] = r[B.PEITO] * qy(-20 * k)
	elif action == "cambalear":
		# esbarrão: tronco joga para o lado, braços abrem para se equilibrar
		var k3 := sin(clampf(action_t / 0.6, 0.0, 1.0) * PI)
		r[B.COLUNA] = r[B.COLUNA] * qz(14 * k3) * qx(-8 * k3)
		_arm(r, 1, 10 + 35 * k3, 40 * k3, 20)
		_arm(r, -1, 10 + 35 * k3, 40 * k3, 20)
		_head(r, 10 * k3)
	elif action == "aceno":
		var k2 := sin(clampf(action_t / 0.6, 0.0, 1.0) * PI)
		_arm(r, -1, 30 * k2, 130 * k2, 40 + 30 * sin(action_t * 20.0))
	return [r, root]


func _stand(r: Array) -> void:
	var sway := sin(t * 0.7 + _var * 3.0)
	_leg(r, 1, 0, 2, 0, 2.5 + sway * 0.8)
	_leg(r, -1, 0, 2, 0, 2.5 - sway * 0.8)
	_arm(r, 1, 2 + sin(t * 0.9) * 1.5, 5, 10)
	_arm(r, -1, 2 - sin(t * 0.9) * 1.5, 5, 10)
	r[B.RAIZ] = qz(sway * 1.2)
	r[B.COLUNA] = qz(-sway * 0.8)
	_breath(r)


func _locomotion(r: Array, p: String) -> Vector3:
	var run := p == "correr" or speed > 2.6
	var sneak := p == "esgueirar"
	var a := _phase * TAU
	var k := clampf(speed / (4.0 if run else 1.4), 0.2, 1.15)
	var th := (34.0 if run else 24.0) * k
	var kn_amp := (85.0 if run else 55.0) * k
	for side: int in [1, -1]:
		var ph := a + (0.0 if side == 1 else PI)
		var swing := sin(ph)
		var knee := 5.0 + kn_amp * pow(maxf(cos(ph + PI * 0.25), 0.0), 1.4)
		if run:
			knee += 20.0
		var foot := -knee * 0.25 + swing * 10.0
		_leg(r, side, th * swing + (10.0 if run else 0.0), knee + (30.0 if sneak else 0.0), foot, 1.5)
		# braço oposto à perna
		var arm_sw := -sin(ph) * (38.0 if run else 20.0) * k
		var elbow := (85.0 if run else 14.0) + maxf(arm_sw, 0.0) * 0.6
		_arm(r, side, arm_sw + (10.0 if run else 0.0), 7.0, elbow)
	var twist := sin(a) * (10.0 if run else 6.0) * k
	r[B.RAIZ] = qy(twist) * qz(sin(a) * 2.0)
	r[B.PEITO] = qy(-twist * 1.4)
	r[B.COLUNA] = qx((14.0 if run else 3.0) + (22.0 if sneak else 0.0))
	_head(r, -((10.0 if run else 2.0) + (15.0 if sneak else 0.0)))
	var bob := -(0.012 if not run else 0.03) * H * pow(sin(a), 2.0)
	if run:
		bob += 0.03 * H * maxf(cos(2.0 * a), 0.0)
	var drop := -0.12 * H if sneak else 0.0
	return Vector3(sin(a) * 0.006 * H, bob + drop - (0.02 * H if run else 0.0), 0)


func _sit(r: Array, p: String, hip: float) -> Vector3:
	var thigh := hip - float(j.get("knee", 0.5))
	_leg(r, 1, 88, 88, 0, 5)
	_leg(r, -1, 88, 88, 0, 5)
	var target_hip := seat_h + 0.055 * H
	if p == "sentado_alto":
		_leg(r, 1, 80, 60, 10, 4)
		_leg(r, -1, 80, 70, 10, 4)
	var root := Vector3(0, target_hip - hip, -thigh * 0.1)
	match p:
		"sentado_mesa":
			_arm(r, 1, 48, 8, 78 + 6 * sin(t * 1.3))
			_arm(r, -1, 48, 8, 80 + 6 * sin(t * 1.1 + 1.0))
			r[B.COLUNA] = qx(6)
			_head(r, 12)
		"comer":
			var c := 0.5 + 0.5 * sin(t * 1.9)
			_arm(r, -1, 35 + 30 * c, 12, 80 + 60 * c)
			_arm(r, 1, 40, 8, 80)
			r[B.COLUNA] = qx(8)
			_head(r, 8 - 8 * c)
		"dirigir":
			_arm(r, 1, 52, 10, 48)
			_arm(r, -1, 52, 10, 48)
			_head(r)
		"balanco":
			var s := sin(t * 2.2)
			_arm(r, 1, 150, 10, 20)
			_arm(r, -1, 150, 10, 20)
			_leg(r, 1, 88 - 30 * s, 88 - 40 * s)
			_leg(r, -1, 88 - 30 * s, 88 - 40 * s)
			r[B.RAIZ] = qx(-12 * s)
		_:
			_arm(r, 1, 24, 10, 52)
			_arm(r, -1, 24, 10, 52)
			r[B.COLUNA] = qx(-4)
			_head(r)
	_breath(r)
	return root


func _lie(r: Array, p: String, hip: float) -> Vector3:
	var tilt := -90.0
	if p == "reclinado":
		tilt = -58.0
	r[B.RAIZ] = qx(tilt)
	var body_r := 0.075 * H
	var root := Vector3(0, lie_h + body_r - hip, 0)
	match p:
		"morto", "caido":
			_arm(r, 1, 10, 55, 15)
			_arm(r, -1, 20, 40, 35)
			_leg(r, 1, 6, 10, 20, 8)
			_leg(r, -1, -4, 25, 20, 4)
			r[B.CABECA] = qy(35) * qz(10)
			root = Vector3(0, 0.12 - hip, 0)
			return root
		"reclinado":
			_leg(r, 1, 50, 35)
			_leg(r, -1, 50, 40)
			_arm(r, 1, 20, 25, 70)
			_arm(r, -1, 10, 140, 120)
			root = Vector3(0, lie_h + 0.2 - hip, -0.05)
		"intimidade":
			_arm(r, 1, 30, 40, 70 + 10 * sin(t * 1.4))
			_arm(r, -1, 25, 30, 60 - 10 * sin(t * 1.2))
			_leg(r, 1, 8, 15 + 6 * sin(t * 1.3))
			_leg(r, -1, 4, 10)
			r[B.CABECA] = qy(30 * sin(t * 0.4 + _var))
		_:
			_arm(r, 1, 8, 10, 30)
			_arm(r, -1, 30, 8, 85)
			_leg(r, 1, 4, 12, 15)
			_leg(r, -1, 2, 6, 15)
			r[B.CABECA] = qy(18)
	var br := sin(t * 1.2 + _var * 4.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.5 * br)
	return root


func _swim(r: Array) -> Vector3:
	r[B.RAIZ] = qx(84)
	var a := t * 2.6
	_arm(r, 1, 90 + 90 * sin(a), 14, 20)
	_arm(r, -1, 90 + 90 * sin(a + PI), 14, 20)
	_leg(r, 1, 10 * sin(a * 2.0), 10)
	_leg(r, -1, 10 * sin(a * 2.0 + PI), 10)
	r[B.CABECA] = qx(-40)
	return Vector3(0, -float(j.get("hip", 0.9)) + 0.05, 0)


func _prone(r: Array, hip: float) -> Vector3:
	## De bruços: barriga no chão, cabeça para a frente (+Z), rosto virado de lado.
	r[B.RAIZ] = qx(90)
	_arm(r, 1, 150, 30, 70)
	_arm(r, -1, 20, 30, 20)
	_leg(r, 1, -4, 18, -30, 6)
	_leg(r, -1, 2, 6, -30, 3)
	r[B.CABECA] = qy(55)
	var br := sin(t * 1.2 + _var * 4.0)
	r[B.PEITO] = r[B.PEITO] * qx(-1.2 * br)
	return Vector3(0, 0.12 - hip, 0)


## Uma pose-chave do levantar: [rotações, quadril].
func _key(name: String, hip: float) -> Array:
	var r := _base()
	var root := Vector3.ZERO
	var knee_h := float(j.get("knee", 0.5))
	match name:
		"costas":
			_lie(r, "caido", hip)
			r[B.RAIZ] = qx(-90)
			_arm(r, 1, 10, 40, 20)
			_arm(r, -1, 10, 40, 20)
			_leg(r, 1, 4, 10, 15)
			_leg(r, -1, 4, 12, 15)
			r[B.CABECA] = Quaternion.IDENTITY
			root = Vector3(0, 0.12 - hip, 0)
		"sentar_chao":
			# senta no chão, pernas para a frente, mãos apoiadas atrás
			r[B.RAIZ] = qx(-18)
			r[B.COLUNA] = qx(10)
			_leg(r, 1, 95, 45, 10, 6)
			_leg(r, -1, 88, 70, 5, 6)
			_arm(r, 1, -35, 14, 8)
			_arm(r, -1, -35, 14, 8)
			_head(r, 10)
			root = Vector3(0, 0.1 - hip, 0)
		"ajoelhar":
			# um joelho no chão, o outro pé plantado na frente, mão no joelho
			r[B.COLUNA] = qx(22)
			r[B.PEITO] = qx(6)
			_leg(r, 1, 4, 92, -40)
			_leg(r, -1, 88, 92, 0, 4)
			_arm(r, 1, 30, 10, 30)
			_arm(r, -1, 55, 6, 40)
			_head(r, -8)
			root = Vector3(0, 0.06 + (hip - knee_h) - hip, 0)
		"agachar":
			_leg(r, 1, 55, 85, -30, 5)
			_leg(r, -1, 62, 95, -30, 5)
			r[B.COLUNA] = qx(30)
			_arm(r, 1, 40, 10, 40)
			_arm(r, -1, 40, 10, 40)
			_head(r, -10)
			root = Vector3(0, -hip * 0.3, -0.05 * H)
		"brucos":
			_prone(r, hip)
			_arm(r, 1, 150, 20, 90)
			_arm(r, -1, 150, 20, 90)
			r[B.CABECA] = qy(30)
			root = Vector3(0, 0.12 - hip, 0)
		"flexao":
			# empurra o chão: braços esticados embaixo do peito, peito sobe, quadril baixo
			r[B.RAIZ] = qx(72)
			r[B.COLUNA] = qx(-14)
			r[B.PEITO] = qx(-12)
			_arm(r, 1, 78, 12, 6)
			_arm(r, -1, 78, 12, 6)
			_leg(r, 1, -8, 10, -40)
			_leg(r, -1, -8, 10, -40)
			_head(r, -25)
			root = Vector3(0, 0.22 - hip, 0)
		"quatro":
			# de quatro: quadril volta para cima dos joelhos
			r[B.RAIZ] = qx(70)
			r[B.COLUNA] = qx(8)
			_leg(r, 1, 80, 100, -30)
			_leg(r, -1, 80, 100, -30)
			_arm(r, 1, 62, 10, 4)
			_arm(r, -1, 62, 10, 4)
			_head(r, -40)
			root = Vector3(0, 0.08 + (hip - knee_h) - hip, -0.1 * H)
		_:
			_stand(r)
	return [r, root]


func _getup(p: String, hip: float) -> Array:
	## Levantar de costas: deitado -> senta -> um joelho -> agacha -> em pé, indo para a frente.
	## De bruços: deitado -> flexão -> de quatro -> um joelho -> em pé.
	var keys: Array
	var times: Array
	var fwd := getup_offset(p, H)
	if p == "levantar_costas":
		keys = ["costas", "sentar_chao", "ajoelhar", "agachar", "em_pe"]
		times = [0.0, 0.45, 0.95, 1.3, 1.7]
	else:
		keys = ["brucos", "flexao", "quatro", "ajoelhar", "em_pe"]
		times = [0.0, 0.45, 0.85, 1.35, 1.9]
	var shift: Array = [0.0, 0.0, fwd * 0.75, fwd, fwd] if p == "levantar_costas" else [0.0, 0.0, fwd * 0.6, fwd, fwd]
	var i := 0
	while i < times.size() - 2 and pose_t > float(times[i + 1]):
		i += 1
	var k := clampf((pose_t - float(times[i])) / maxf(float(times[i + 1]) - float(times[i]), 0.01), 0.0, 1.0)
	k = smoothstep(0.0, 1.0, k)
	var a := _key(keys[i], hip)
	var b := _key(keys[i + 1], hip)
	var ra: Array = a[0]
	var rb: Array = b[0]
	var out: Array = []
	out.resize(ra.size())
	for n in ra.size():
		out[n] = (ra[n] as Quaternion).slerp(rb[n], k)
	var root := (a[1] as Vector3).lerp(b[1], k)
	root.z += lerpf(float(shift[i]), float(shift[i + 1]), k)
	return [out, root]


func _lean_over(r: Array, hip: float) -> Vector3:
	## Debruçado num parapeito ou balcão à frente: antebraços em cima, tronco inclinado,
	## peso numa perna, cabeça olhando para longe e de vez em quando para baixo.
	var sway := sin(t * 0.5 + _var * 3.0)
	_leg(r, 1, -6, 4, 6, 3)
	_leg(r, -1, 8, 16, 0, 2)
	var chest_y := float(j.get("chest", 1.2))
	var lean := clampf(rad_to_deg(acos(clampf((lean_h - hip * 0.95) / maxf(chest_y - hip, 0.1), -1.0, 1.0))) * 0.55, 12.0, 48.0)
	r[B.RAIZ] = qx(8) * qy(sway * 3.0)
	r[B.COLUNA] = qx(lean * 0.55)
	r[B.PEITO] = qx(lean * 0.35)
	_arm(r, 1, 62 - lean * 0.3, 16, 105, 0, 22)
	_arm(r, -1, 60 - lean * 0.3, 16, 110, 0, 26)
	look = sin(t * 0.25 + _var * 7.0) * 0.5
	_head(r, -lean * 0.7 + 18.0 * maxf(sin(t * 0.18 + _var), 0.0))
	_breath(r, 0.8)
	return Vector3(0, -0.01 * H, -0.05 * H + lean_off)


func _lean_back(r: Array) -> Vector3:
	## Encostado na parede de costas: quadril para a frente, um pé apoiado na parede,
	## braços cruzados ou mão no bolso, olhando o movimento.
	var sway := sin(t * 0.6 + _var * 2.0)
	r[B.RAIZ] = qx(-7)
	r[B.COLUNA] = qx(-3)
	_leg(r, 1, 6, 4, 0, 4)
	_leg(r, -1, 32, 78, -10, 8)
	if int(_var * 10.0) % 2 == 0:
		_arm(r, 1, 30, 4, 118, 0, 45)
		_arm(r, -1, 32, 4, 115, 0, 45)
	else:
		_arm(r, 1, -6, 10, 35, 30)
		_arm(r, -1, 2, 8, 12)
	look = sin(t * 0.3 + _var * 5.0) * 0.7
	_head(r, -4 + sway * 2.0)
	_breath(r)
	return Vector3(0, 0, 0.04 * H + lean_off)


# ------------------------------------------------------------------ bicicleta, skate e surf

## Perna por cinemática inversa no plano do corpo (y, z): leva o tornozelo até `foot` (no corpo),
## com o quadril já deslocado por `root`. Devolve o quanto faltou para alcançar (m).
func _leg_ik(r: Array, side: int, root: Vector3, foot: Vector3, foot_pitch := 0.0, out := 3.0) -> float:
	var a := float(j.get("hip", 0.9)) - float(j.get("knee", 0.5))
	var bl := float(j.get("knee", 0.5)) - float(j.get("ankle", 0.07))
	var hip_p := Vector3(0, float(j.get("hip", 0.9)), 0) + root
	var dy := foot.y - hip_p.y
	var dz := foot.z - hip_p.z
	var d0 := sqrt(dy * dy + dz * dz)
	var d := clampf(d0, 0.08, a + bl - 0.002)
	var phi := atan2(dz, -dy)
	var th1 := phi + acos(clampf((a * a + d * d - bl * bl) / (2.0 * a * d), -1.0, 1.0))
	var knee := PI - acos(clampf((a * a + bl * bl - d * d) / (2.0 * a * bl), -1.0, 1.0))
	_leg(r, side, rad_to_deg(th1), rad_to_deg(knee), foot_pitch - rad_to_deg(th1 - knee) * 0.6, out)
	return maxf(d0 - (a + bl), 0.0)


func _pedal(r: Array, p: String) -> Vector3:
	## Sentado no selim com os pés nos pedais (a perna segue o pedal por IK), tronco inclinado até
	## o guidão. Em pé ("pedalar_em_pe") o quadril sobe e o corpo balança com a pedalada; parado
	## um pé vai ao chão.
	var leg := float(j.get("hip", 0.9)) - float(j.get("ankle", 0.07))
	var low := ride_bb.y - crank_r
	var reach := sqrt(maxf(pow(leg * 0.985, 2.0) - pow(ride_bb.z, 2.0), 0.0))
	var hip_y := minf(seat_h + 0.03 * H, low + reach)
	var standing := p == "pedalar_em_pe"
	if standing:
		hip_y = low + leg * 0.97
	var root := Vector3(0, hip_y - float(j.get("hip", 0.9)), -0.02 if not standing else 0.08)
	if standing:
		root.x = 0.03 * sin(crank)
	for side: int in [1, -1]:
		var ang := crank + (0.0 if side == 1 else PI)
		var foot := Vector3(0, ride_bb.y - crank_r * cos(ang), ride_bb.z - crank_r * sin(ang))
		if p == "bike_parado" and side == -1:
			foot = Vector3(0, 0.06, ride_bb.z + 0.1)
			root.x = -0.04
		_leg_ik(r, side, root, foot, 0.0, 6.0)
	var lean := 32.0 if not standing else 38.0
	r[B.COLUNA] = qx(lean * 0.6) * qz(ride_lean * 0.3 + (6.0 * sin(crank) if standing else 0.0))
	r[B.PEITO] = qx(lean * 0.4)
	var arm_f := 62.0 if not standing else 52.0
	if p == "bike_solto":
		_arm(r, 1, 8, 12, 20)
		_arm(r, -1, 8, 12, 20)
	else:
		_arm(r, 1, arm_f, 14, 24, 0, 6)
		_arm(r, -1, arm_f, 14, 24, 0, 6)
	_head(r, -(lean - 6.0))
	_breath(r, 1.6)
	return root


func _skate(r: Array, p: String) -> Vector3:
	## De lado em cima do shape (o corpo já vem girado 90° pelo lugar do skate): pés abertos ao
	## longo da prancha, joelhos dobrados, braços para equilibrar. Remando, o pé de trás desce e
	## empurra o chão; no ar encolhe as pernas.
	var c := ride_crouch
	match p:
		"skate_ar":
			c = 1.0
		"skate_freio":
			c = 0.35
	var hip := float(j.get("hip", 0.9))
	var knee := 18.0 + 70.0 * c
	var fwd := 8.0 + 40.0 * c
	var drop := hip * (0.03 + 0.2 * c)
	_leg(r, 1, fwd, knee, -fwd * 0.6, 13.0)
	if p == "skate_remar":
		# o pé de trás (direito) vai ao chão atrás do shape e empurra
		var ph := push_phase * TAU
		var push := 0.5 - 0.5 * cos(ph)
		_leg(r, -1, 10.0 - 25.0 * sin(ph), 8.0 + 30.0 * (1.0 - push), 5.0, 14.0 + 22.0 * push)
		r[B.RAIZ] = qy(38) * qz(-4.0 * push)
		drop = hip * 0.06
	elif p == "skate_freio":
		_leg(r, -1, -6, 4, 10, 30)
		r[B.RAIZ] = qy(25)
	else:
		_leg(r, -1, fwd, knee, -fwd * 0.6, 13.0)
		r[B.RAIZ] = qz(-ride_lean * 0.25)
	r[B.COLUNA] = r[B.COLUNA] * qx(10.0 + 18.0 * c) * qz(ride_lean * 0.5)
	_arm(r, 1, 18 + 10 * c, 55 + 6 * sin(t * 1.3), 20)
	_arm(r, -1, 14 + 10 * c, 45 - 6 * sin(t * 1.1), 26)
	look = deg_to_rad(65.0)
	_head(r, 8)
	_breath(r)
	return Vector3(0, -drop, 0)


func _surf(r: Array, p: String) -> Vector3:
	var hip := float(j.get("hip", 0.9))
	match p:
		"surf_remar", "surf_furar":
			# deitado na prancha, braçada alternada por baixo dela, cabeça levantada
			var dive := p == "surf_furar"
			r[B.RAIZ] = qx(90.0 + (22.0 if dive else 0.0))
			var ph := push_phase * TAU
			if dive:
				_arm(r, 1, 95, 18, 70)
				_arm(r, -1, 95, 18, 70)
			else:
				_arm(r, 1, 95 + 80 * sin(ph), 16, 18 + 25 * maxf(cos(ph), 0.0))
				_arm(r, -1, 95 + 80 * sin(ph + PI), 16, 18 + 25 * maxf(cos(ph + PI), 0.0))
			_leg(r, 1, -6, 12 + 8 * sin(ph * 2.0), 30)
			_leg(r, -1, -6, 12 - 8 * sin(ph * 2.0), 30)
			r[B.PEITO] = qx(-12)
			r[B.CABECA] = qx(-40)
			return Vector3(0, 0.12 - hip, 0)
		"surf_sentado":
			_leg(r, 1, 55, 70, 10, 24)
			_leg(r, -1, 55, 70, 10, 24)
			_arm(r, 1, 18, 14, 50)
			_arm(r, -1, 18, 14, 50)
			r[B.COLUNA] = qx(-4)
			look = sin(t * 0.3) * 0.6
			_head(r, -4)
			_breath(r)
			return Vector3(0, 0.04 - hip, -0.02)
		_:
			# em pé de lado: base larga, joelhos dobrados, braço da frente apontando a linha
			var c := 0.45 + 0.5 * ride_crouch
			var knee := 30.0 + 70.0 * c
			var fwd := 14.0 + 40.0 * c
			_leg(r, 1, fwd, knee, -fwd * 0.6, 17.0)
			_leg(r, -1, fwd * 0.9, knee * 0.95, -fwd * 0.5, 17.0)
			r[B.RAIZ] = qz(-ride_lean * 0.3)
			r[B.COLUNA] = qx(12.0 + 22.0 * c) * qz(ride_lean * 0.6)
			_arm(r, 1, 30, 70 + 8 * sin(t * 1.7), 18)
			_arm(r, -1, 26, 40 - 8 * sin(t * 1.5), 34)
			look = deg_to_rad(70.0)
			_head(r, 6)
			return Vector3(0, -hip * (0.05 + 0.22 * c), 0)
