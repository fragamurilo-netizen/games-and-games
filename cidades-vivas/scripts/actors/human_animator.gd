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
var pose_t := 0.0              # tempo desde que a pose atual começou (levantar usa isso)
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
	_from_rot = _cur_rot.duplicate()
	_from_root = _cur_root
	pose = p
	pose_t = 0.0
	_fade = maxf(fade, 0.01)
	_blend = 0.0


## Começa a transição a partir de uma pose dada de fora (o corpo do ragdoll): rotações locais
## de cada osso e deslocamento do quadril. Assim o corpo não "pula" da física para a animação.
func blend_from(rots: Array, root: Vector3, p: String, fade := 0.5) -> void:
	_from_rot = rots.duplicate()
	_from_root = root
	_cur_rot = rots.duplicate()
	_cur_root = root
	pose = p
	pose_t = 0.0
	_fade = maxf(fade, 0.01)
	_blend = 0.0


func current_rotations() -> Array:
	return _cur_rot


const GETUP_TIME := 2.0        # segundos para levantar do chão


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
			root = _get_up(r, p, hip)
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


## Deitado de bruços (caiu de frente): rosto de lado, braços dobrados perto da cabeça.
func _prone(r: Array, hip: float) -> Vector3:
	r[B.RAIZ] = qx(90)
	_arm(r, 1, 150, 25, 70)
	_arm(r, -1, 60, 30, 40)
	_leg(r, 1, -4, 15, -20, 8)
	_leg(r, -1, 4, 5, -20, 4)
	r[B.CABECA] = qy(-60) * qx(-15)
	return Vector3(0, 0.12 - hip, 0)


## Levantar do chão em quadros-chave: de costas senta, apoia, agacha e fica em pé; de bruços
## faz flexão, fica de quatro, agacha e fica em pé. O quadril não sai do lugar no chão.
func _get_up(r: Array, p: String, hip: float) -> Vector3:
	var k := clampf(pose_t / GETUP_TIME, 0.0, 1.0)
	var keys: Array = ["costas_0", "costas_1", "agachar", "em_pe"] if p == "levantar_costas" \
			else ["brucos_0", "brucos_1", "quatro", "agachar", "em_pe"]
	var seg := k * float(keys.size() - 1)
	var i := mini(int(seg), keys.size() - 2)
	var f := smoothstep(0.0, 1.0, seg - float(i))
	var a := _getup_key(keys[i], hip)
	var b := _getup_key(keys[i + 1], hip)
	var ra: Array = a[0]
	var rb: Array = b[0]
	for n in r.size():
		r[n] = (ra[n] as Quaternion).slerp(rb[n], f)
	return (a[1] as Vector3).lerp(b[1], f)


func _getup_key(name: String, hip: float) -> Array:
	var r := _base()
	var root := Vector3(0, 0.12 - hip, 0)
	var knee_h := float(j.get("knee", 0.5))
	match name:
		"costas_0":       # deitado de costas, simétrico
			r[B.RAIZ] = qx(-90)
			_arm(r, 1, 10, 35, 20)
			_arm(r, -1, 10, 35, 20)
			_leg(r, 1, 0, 8, 15, 6)
			_leg(r, -1, 0, 8, 15, 6)
		"costas_1":       # sentado no chão, mãos apoiadas atrás
			r[B.RAIZ] = qx(-25)
			r[B.COLUNA] = qx(15)
			_arm(r, 1, -40, 20, 5)
			_arm(r, -1, -40, 20, 5)
			_leg(r, 1, 110, 110, 10, 8)
			_leg(r, -1, 70, 10, 10, 6)
			_head(r, 10)
		"brucos_0":       # de bruços, mãos embaixo dos ombros
			r[B.RAIZ] = qx(90)
			_arm(r, 1, 80, 25, 110)
			_arm(r, -1, 80, 25, 110)
			_leg(r, 1, 0, 5, -20, 6)
			_leg(r, -1, 0, 5, -20, 6)
			r[B.CABECA] = qx(-30)
		"brucos_1":       # flexão: braços esticados, joelhos no chão
			r[B.RAIZ] = qx(70)
			_arm(r, 1, 75, 10, 10)
			_arm(r, -1, 75, 10, 10)
			_leg(r, 1, 20, 50, -20, 6)
			_leg(r, -1, 20, 50, -20, 6)
			r[B.CABECA] = qx(-35)
			root = Vector3(0, 0.2 * hip + 0.12 - hip, 0)
		"quatro":         # de quatro
			r[B.RAIZ] = qx(80)
			_arm(r, 1, 85, 8, 5)
			_arm(r, -1, 85, 8, 5)
			_leg(r, 1, 80, 95, -10, 6)
			_leg(r, -1, 80, 95, -10, 6)
			r[B.CABECA] = qx(-40)
			root = Vector3(0, (hip - knee_h) * 0.95 - hip, 0)
		"agachar":        # agachado, tronco para frente, braços para equilibrar
			r[B.COLUNA] = qx(30)
			r[B.PEITO] = qx(10)
			_arm(r, 1, 45, 12, 40)
			_arm(r, -1, 45, 12, 40)
			_leg(r, 1, 105, 130, -30, 8)
			_leg(r, -1, 105, 130, -30, 8)
			_head(r, -25)
			root = Vector3(0, -0.6 * hip, 0)
		_:
			_stand(r)
			root = Vector3.ZERO
	return [r, root]
