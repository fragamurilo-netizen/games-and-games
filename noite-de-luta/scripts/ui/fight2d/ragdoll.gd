extends RefCounted
## Corpo solto de verdade. Doze massas ligadas por ossos de comprimento fixo, com limite em cada
## articulação, atrito na lona e na grade, e tônus muscular que some em tempos diferentes. Quem
## apaga perde primeiro o pescoço, depois os joelhos, e o resto é gravidade: não há pose final
## escolhida. Tudo no eixo local do atleta (x para a frente, lona em y = 0), em unidades da arena.
## O cálculo anda em passo fixo e é consultado pelo tempo, então câmera lenta e quadro pulado dão
## a mesma queda.
const HZ := 100.0
const STEP := 1.0 / HZ
const SUB := 4
const H := STEP / SUB
const LAST := 2.6
const GRAVITY := 39.24

enum { HIP, WAIST, NECK, HEAD, NK, NA, FK, FA, NE, NW, FE, FW }
const KEYS := ["hip", "waist", "neck", "head", "nl_kn", "nl_an", "fl_kn", "fl_an", "na_el", "na_wr", "fa_el", "fa_wr"]
const PARENT := [0, 0, 1, 2, 0, 4, 0, 6, 2, 8, 2, 10]
## Parte da massa do corpo em cada ponto (de Leva, somando metade de cada osso vizinho).
const MASS := [0.215, 0.175, 0.215, 0.085, 0.105, 0.042, 0.105, 0.042, 0.032, 0.021, 0.032, 0.021]
const RADIUS := [0.35, 0.33, 0.35, 0.42, 0.2, 0.09, 0.2, 0.09, 0.15, 0.14, 0.15, 0.14]
## Articulações: [osso anterior, pivô, ponta, mínimo, máximo] em radianos. A ordem é a de `_goal`.
enum { LUMBAR, CERVICAL, N_HIP, F_HIP, N_KNEE, F_KNEE, N_SHOULDER, F_SHOULDER, N_ELBOW, F_ELBOW }
const JOINT := [
	[HIP, WAIST, NECK, -0.60, 0.50], [WAIST, NECK, HEAD, -0.52, 0.46],
	[WAIST, HIP, NK, -0.42, 2.18], [WAIST, HIP, FK, -0.42, 2.18],
	[HIP, NK, NA, -2.46, -0.04], [HIP, FK, FA, -2.46, -0.04],
	[WAIST, NECK, NE, -0.85, 3.02], [WAIST, NECK, FE, -0.85, 3.02],
	[NECK, NE, NW, 0.04, 2.46], [NECK, FE, FW, 0.04, 2.46]]
const BODY := ["rot", "torso", "spine", "head", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k", "x", "y", "sit", "tw", "crouch", "az", "lz"]

var joints := PackedVector2Array()
var radius := PackedFloat32Array()
var frames: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var low := -20.0
var high := 20.0
var height := 1.0
var inertia := 1.0
var friction := 0.55
var support := 0.0
var energy := 0.0
var loose := 0.0
var forward := false
var rigid := false
var buckled := false
var conscious := false
## Instantes em que a bacia ou o tronco tocou a lona e em que os ombros chegaram.
var contact := -1.0
var landed := -1.0
var wall := false
var start_pose := {}
## Extensão do corpo no chão, do ponto mais atrás ao mais à frente, em cada passo.
var spans := PackedVector2Array()

var _vel := PackedVector2Array()
var _length := PackedFloat32Array()
var _w := PackedFloat32Array()
var _goal := PackedFloat32Array()
var _from := PackedFloat32Array()
var _rest := PackedFloat32Array()
var _tone := PackedFloat32Array()
var _until := PackedFloat32Array()
var _roll := 0.0
var _roll_v := 0.0
var _roll_rest := 0.0
var _back := NA
var _side := -1.0
var _touch := PackedFloat32Array()
## Lado da grade em que ele se escorou (-1 atrás, 1 na frente).
var _fence := 0.0
## Ia de cara e o tronco voltou: cai de costas sobre os joelhos já dobrados.
var _turned := false
## A diferença entre os dois apoios determina qual joelho cede
## primeiro. Em queda consciente a mão oposta continua em guarda.
var _trailing := F_KNEE
var _break_at := 0.0


## `kind`: -1 derrubado mas acordado, 0 de costas, 1 de cara, 2 desaba nos joelhos, 3 apagou duro.
## Parte da pose que está na tela no contato, com os pés onde pisaram.
func start(r: Rig2D, info: Dictionary, kind: int, momentum: float, balance: float, drift: float, perimeter: float, cloth: float) -> void:
	start_pose = r.pose.duplicate()
	height = r.height_k
	inertia = clampf(r.inertia, 0.7, 1.6)
	low = -perimeter - r.px * r.dir
	high = perimeter - r.px * r.dir
	support = clampf(balance, 0.0, 1.4)
	energy = clampf(momentum + 0.15 * float(info.get("shock", 0.0)), 0.0, 2.35)
	friction = clampf(cloth, 0.25, 0.92)
	loose = clampf(float(info.get("base_loss", 0.19)) + 0.32 * float(info.get("imbalance", 0.0)) + 0.21 * r.leg_dmg, 0.0, 1.0)
	var moving := clampf(drift * r.dir, -4.1, 4.1)
	var pose := r.joints(0.0, 0.0, 1.0)
	for k in KEYS.size():
		var p: Vector2 = pose[KEYS[k]]
		var q := Vector2((p.x - r.px) * r.dir, p.y)
		radius.append(float(RADIUS[k]) * height)
		joints.append(q)
		_w.append(1.0 / float(MASS[k]))
		_length.append(q.distance_to(joints[PARENT[k]]))
		_touch.append(0.0)
	var arm := r.reach_k * height
	for pair: Array in [[NK, r.thigh_length * height], [NA, r.shin_length * height], [NE, r.upper_arm * arm], [NW, r.forearm * arm]]:
		_length[pair[0]] = pair[1]
		_length[pair[0] + 2] = pair[1]
	_measure_start(r)
	var lean := (joints[NECK].x - joints[HIP].x) / maxf(0.1, r.torso_length * height)
	conscious = kind == -1
	forward = kind == 1 or (kind in [0, 2] and moving + lean * 2.6 - 0.6 * energy > 2.12 and loose > 0.34)
	rigid = kind == 3 and loose < 0.62
	buckled = kind == 2 and not forward
	_side = 1.0 if forward else -1.0
	_muscles(r, info)
	_impulse(info, moving)
	frames.append(_pose(0.0))


## Ao soltar o pé, a perna precisa sair dos ângulos desenhados, não dos da guarda: o apoio já a
## tinha dobrado para alcançar a lona.
func _measure_start(r: Rig2D) -> void:
	start_pose.crouch = 0.0
	for side: String in ["nl", "fl"]:
		var knee := NK if side == "nl" else FK
		var thigh := joints[knee] - joints[HIP]
		start_pose[side + "_h"] = rad_to_deg(_angle(thigh)) - float(start_pose.get("rot", 0.0))
		start_pose[side + "_k"] = clampf(rad_to_deg(_angle(thigh) - _angle(joints[knee + 1] - joints[knee])), 0.0, 142.0)
	start_pose.fall_height = -joints[HIP].y
	start_pose.fall_mix = 1.0
	_roll = float(start_pose.get("tw", 0.0))
	for n in JOINT.size():
		_goal.append(clampf(_bend(n), float(JOINT[n][3]), float(JOINT[n][4])))


## Quanto cada músculo segura, até quando, e para onde a parte tende depois de solta.
func _muscles(r: Rig2D, info: Dictionary) -> void:
	var lead_near := (float(r.feet.nl) - float(r.feet.fl)) * r.dir > 0.0
	var turn := clampf(float(info.get("turn", 0.0)), -1.0, 1.0)
	# Sorteio fixo do lance: a mesma pancada derruba sempre do mesmo jeito.
	var salt := absf(sin(energy * 91.7 + loose * 47.3 + turn * 23.9 + joints[HIP].x * 7.1)) * 7.0
	var chance := func(n: int) -> float: return fposmod(salt * (1.37 + 0.71 * n) + 0.37 * n, 1.0)
	_from = _goal.duplicate()
	_tone.resize(JOINT.size())
	_until.resize(JOINT.size())
	_rest = _goal.duplicate()
	var hold := 0.02 + 0.09 * support * (1.0 - loose)
	if buckled or conscious:
		hold *= 0.35
	elif rigid:
		hold = 0.40 + 0.12 * support
	for n in JOINT.size():
		_tone[n] = 26.0
		_until[n] = hold
	if buckled and chance.call(6) < 0.45 and -low > 2.4 * height:
		# Metade de quem desaba nos joelhos tomba para a frente. Com a grade nas costas, senta nela.
		_side = 1.0
		forward = true
	_tone[CERVICAL] = 7.0
	_until[CERVICAL] = 0.0
	_tone[LUMBAR] = 18.0
	_until[LUMBAR] = hold + 0.12
	var front := N_KNEE if lead_near else F_KNEE
	_back = FA if lead_near else NA
	var behind := F_KNEE if lead_near else N_KNEE
	_trailing = behind
	_break_at = 0.063 + 0.043*support - 0.029*loose
	if not forward and not rigid:
		_until[behind] = 0.0
		_until[behind - 2] = 0.0
	_until[front] = hold * 0.6
	_until[front - 2] = hold * 0.8
	for n in [N_SHOULDER, F_SHOULDER, N_ELBOW, F_ELBOW]:
		_tone[n] = 9.0
		_until[n] = 0.05 + 0.12 * chance.call(n)
	# Pernas soltas não ficam em pé dobradas: caem para o lado e escorregam até quase esticar. De
	# perfil isso é o joelho abrindo devagar, um lado mais que o outro.
	_rest[N_KNEE] = -lerpf(0.10, 1.15, pow(chance.call(1), 2.0))
	_rest[F_KNEE] = -lerpf(0.10, 1.15, pow(1.0 - chance.call(1), 2.0))
	_rest[N_HIP] = -0.45 * _rest[N_KNEE]
	_rest[F_HIP] = -0.45 * _rest[F_KNEE]
	# O braço também cai para o lado, ao longo do corpo (ou acima da cabeça, ver `_landing`).
	for n in [N_SHOULDER, F_SHOULDER]:
		_rest[n] = lerpf(-0.05, 0.55, chance.call(n + 4))
		_rest[n + 2] = lerpf(0.12, 1.05, chance.call(n + 9))
	_rest[LUMBAR] = 0.0
	_rest[CERVICAL] = 0.0
	_roll_rest = lerpf(-34.0, 58.0, chance.call(3))
	if forward:
		for n in [N_HIP, F_HIP]:
			_rest[n] = 0.02
		_rest[front] = -0.12
		_roll_rest = lerpf(4.0, 62.0, chance.call(3))
	if rigid:
		# Resposta de esgrima: o corpo estica inteiro e um braço fica no ar até bater na lona.
		_goal[LUMBAR] = 0.0
		for n in [N_KNEE, F_KNEE]:
			_goal[n] *= 0.55
		_goal[front - 2] = 0.42
		_goal[N_HIP + F_HIP - front + 2] = 0.08
		var fence := N_SHOULDER if turn >= 0.0 else F_SHOULDER
		var other := F_SHOULDER if fence == N_SHOULDER else N_SHOULDER
		_goal[fence] = 1.42
		_goal[fence + 2] = 0.22
		_goal[other] = 0.35
		_goal[other + 2] = 1.75
		for n in [fence, fence + 2, other, other + 2]:
			_tone[n] = 16.0
			_until[n] = 1.25 + 0.5 * chance.call(5)
	elif conscious:
		# Acordado: a mão de trás procura a lona e a outra segue no rosto.
		var post := F_SHOULDER if lead_near else N_SHOULDER
		_goal[post] = -0.62
		_goal[post + 2] = 0.30
		_until[post] = 1.4
		_until[post + 2] = 1.4
		_until[CERVICAL] = 0.9
		_until[LUMBAR] = 0.9
		_goal[LUMBAR] = -0.30
		_goal[CERVICAL] = -0.25
		var guard := N_SHOULDER if lead_near else F_SHOULDER
		_goal[guard] = 0.69
		_goal[guard+2] = 2.19
		_until[guard] = 0.78
		_until[guard+2] = 0.78
		_tone[post] = 14.0
		_tone[post+2] = 14.0


## A pancada entrega velocidade ao corpo de cima para baixo, com o pé ainda preso na lona.
func _impulse(info: Dictionary, moving: float) -> void:
	var sign_x := _side
	var lift := clampf(float(info.get("lift", 0.0)), -1.0, 1.0)
	var turn := clampf(float(info.get("turn", 0.0)), -1.0, 1.0)
	var drive := (2.7 + 2.3 * energy + 0.9 * clampf(float(info.get("drive", 0.7)), 0.0, 1.0)) / inertia
	if buckled:
		drive *= 0.42
	elif conscious:
		drive *= 1.5
	elif forward:
		drive *= 1.15
	elif rigid:
		drive *= 1.25
	for k in KEYS.size():
		var share := clampf(-joints[k].y / maxf(0.1, -joints[NECK].y), 0.0, 1.1)
		var speed := Vector2(moving * (0.35 + 0.5 * share) + sign_x * drive * pow(share, 1.4), 0.0)
		match k:
			HEAD:
				speed += Vector2(-drive * (0.55 if _side < 0.0 else 0.2), -1.6 * maxf(0.0, lift) * energy)
			NE, NW, FE, FW:
				speed.x -= sign_x * drive * 0.25
			NA, FA:
				speed = Vector2.ZERO
			_:
				# Golpe que sobe tira o peso das pernas por um instante, o que desce antecipa o chão.
				speed.y -= 1.9 * lift * energy * share
		_vel.append(speed)
	_roll_v = turn * (70.0 + 60.0 * energy)


static func _angle(v: Vector2) -> float:
	return atan2(v.x, v.y)


## Ângulo da articulação `n`. Quadril e ombro são medidos a partir do tronco para baixo.
func _bend(n: int) -> float:
	var spec: Array = JOINT[n]
	var a := joints[spec[1]] - joints[spec[0]]
	if n == N_SHOULDER or n == F_SHOULDER:
		a = -a
	var turn := wrapf(_angle(joints[spec[2]] - joints[spec[1]]) - _angle(a), -PI, PI)
	# O braço pode passar por cima da cabeça sem dar a volta por trás.
	return turn + TAU if n in [N_SHOULDER, F_SHOULDER] and turn < -1.9 else turn


## Gira a articulação em `amount` conservando o momento: a ponta vai, o resto do corpo responde.
func _turn(n: int, amount: float) -> void:
	var spec: Array = JOINT[n]
	var a: int = spec[0]
	var p: int = spec[1]
	var c: int = spec[2]
	var v1 := joints[p] - joints[a]
	var v2 := joints[c] - joints[p]
	var g1 := Vector2(v1.y, -v1.x) / maxf(0.01, v1.length_squared())
	var g2 := Vector2(v2.y, -v2.x) / maxf(0.01, v2.length_squared())
	var mid := -g1 - g2
	var limp := c >= NE and not conscious
	var wa := 0.0 if limp and a <= HEAD else _w[a]
	var wp := 0.0 if limp and p <= HEAD else _w[p]
	var total := wa * g1.length_squared() + wp * mid.length_squared() + _w[c] * g2.length_squared()
	var s := amount / maxf(0.0001, total)
	joints[a] += g1 * (s * wa)
	joints[p] += mid * (s * wp)
	joints[c] += g2 * (s * _w[c])


func _substep(t: float) -> void:
	var before := joints.duplicate()
	for k in KEYS.size():
		_vel[k].y += GRAVITY * H
	_topple(t)
	for k in KEYS.size():
		joints[k] += _vel[k] * H
	# A perna de quem cai de costas já vai abrindo no ar, com o calcanhar escorregando. De cara, o
	# joelho só solta depois de receber o tronco.
	var down := smoothstep(0.0, 0.5, t - contact) if contact >= 0.0 else 0.0
	if not forward:
		down = maxf(down, smoothstep(1.7, 0.9, -joints[HIP].y / height))
	for n in JOINT.size():
		var now := _bend(n)
		var hold := 1.0 - smoothstep(_until[n], _until[n] + 0.08, t)
		var settle := smoothstep(0.3,0.7,t) if conscious else smoothstep(0.0,0.34,t)
		if conscious and n>=N_SHOULDER:
			# A palma vai atrás da cintura antes da bacia encostar.
			# A aproximação do chão conduz o gesto, mesmo com recuo.
			var reach := smoothstep(2.61,0.83,-joints[HIP].y/height)
			settle = maxf(reach,smoothstep(0.153,0.552,t))
		var pull := (lerpf(_from[n], _goal[n], settle) - now) * (1.0 - exp(-_tone[n] * hold * H * 4.0))
		if buckled and not wall and n>=N_KNEE and n<=F_KNEE and contact<0.0 and loose>0.24:
			# O primeiro joelho fica sem apoio. O segundo ainda freia
			# a descida até a carga passar para o lado oposto.
			var lag := _break_at if n==_trailing else _break_at+0.069
			var fold := smoothstep(lag,lag+0.094,t)*(1.0-smoothstep(0.284,0.422,t))
			var foot := NA if n==N_KNEE else FA
			var sole := 1.0-smoothstep(0.088,0.174,-joints[foot].y/height)
			pull -= maxf(0.0,1.85+now)*fold*sole*smoothstep(0.24,0.58,loose)*(1.0-exp(-4.1*H))
		# Depois do choque só resta o peso da perna caindo para o lado.
		if forward and contact < 0.0 and n >= N_HIP and n <= F_KNEE and joints[HIP].y > -2.2 * height:
			# De cara: os dois joelhos dobram até a lona e o tronco passa por cima deles.
			var knelt := maxf(joints[NK].y, joints[FK].y) > -0.32 * height
			if n >= N_KNEE:
				pull += (-2.2 - now) * (1.0 - exp(-22.0 * H))
			elif not knelt:
				pull += (0.75 - now) * (1.0 - exp(-14.0 * H))
		elif wall and _fence < 0.0 and not forward and contact < 0.0 and n >= N_HIP and n <= F_KNEE and hold < 0.01:
			# Escorado na grade ele escorrega até sentar: as coxas vão para a frente, os calcanhares
			# correm e os joelhos abrem.
			var goal := 1.3
			if n >= N_KNEE:
				goal = -1.15 if _bend(n - 2) < 0.6 else -0.42
			pull += (goal - now) * (1.0 - exp(-13.0 * H))
		elif contact < 0.0 and not forward and _side < 0.0 and (n == N_HIP or n == F_HIP) and hold < 0.01 and joints[HIP].y > -3.0 * height:
			# De costas: a bacia senta entre os calcanhares e as coxas vão para a frente. Sem isso o
			# joelho de trás finca na lona e o corpo apagado fica ajoelhado, como quem se segura.
			pull += (0.85 - now) * (1.0 - exp(-6.0 * smoothstep(3.0, 2.2, -joints[HIP].y / height) * H))
		elif down > 0.0 and n <= F_KNEE and hold < 0.01 and (contact >= 0.0 or n >= N_KNEE):
			pull += (_rest[n] - now) * (1.0 - exp(-(8.0 if forward else 3.4) * down * H))
		elif wall and _fence < 0.0 and not forward and landed < 0.0 and n >= N_SHOULDER:
			# Sentado contra a grade os braços caem no colo, não para trás da tela.
			pull += ((0.62 if n <= F_SHOULDER else 0.95) - now) * (1.0 - exp(-9.0 * smoothstep(0.15, 0.5, t) * H))
		elif landed >= 0.0 and n >= N_SHOULDER and hold < 0.01 and not conscious:
			pull += (_rest[n] - now) * (1.0 - exp(-5.0 * smoothstep(0.0, 0.4, t - landed) * H))
		_turn(n, clampf(pull, -0.09, 0.09))
	for pass_id in 3:
		for k in range(1, KEYS.size()):
			var a: int = PARENT[k]
			var v := joints[k] - joints[a]
			var d := maxf(0.0001, v.length())
			# Braço mole não escora ninguém: quem carrega é só a mão de quem ainda está acordado.
			var yields := 0.0 if k >= NE and not conscious else _w[a]
			var fix := v * ((d - _length[k]) / d / (yields + _w[k]))
			joints[a] += fix * yields
			joints[k] -= fix * _w[k]
		for n in JOINT.size():
			var now := _bend(n)
			var least := float(JOINT[n][3])
			if n == N_HIP or n == F_HIP:
				# A coxa de trás acompanha o tronco no começo da queda; a bacia só trava depois.
				least = lerpf(-0.95, least, smoothstep(0.2, 0.7, t))
			var keep := clampf(now, least, float(JOINT[n][4]))
			if keep != now:
				_turn(n, (keep - now) * 0.7)
		_contacts(before, t)
	for k in KEYS.size():
		var v := (joints[k] - before[k]) / H
		# O ar e os tecidos seguram pouco; a mão e o pé soltos seguram um tanto mais.
		_vel[k] = (v * (0.9992 if k <= HEAD else 0.9975)).limit_length(21.5)
		if _touch[k] > 0.0:
			_vel[k].y = maxf(_vel[k].y, -_touch[k])


## Ninguém apagado se equilibra sentado ou de joelhos. O plano da câmera seguraria o tronco em pé
## sobre a base; de verdade ele tomba para o lado em que já ia.
func _topple(t: float) -> void:
	if t < 0.05 or landed >= 0.0:
		return
	var behind := (joints[HIP].x - joints[NECK].x) / height
	var knelt := maxf(joints[NK].y, joints[FK].y) > -0.5 * height
	if forward and t > 0.2 and (wall or buckled) and behind > (0.12 if wall else (0.35 if knelt else 1.2)):
		# Bateu de peito na grade e voltou, ou o tronco já passou para trás dos joelhos: dali em
		# diante cai de costas.
		forward = false
		_turned = true
		_side = -1.0
	if wall and signf(_fence) == _side:
		# As costas (ou o peito) seguem apoiadas na tela enquanto ele escorrega.
		_vel[NECK].x += _side * 64.0 * H
		_vel[HEAD].x += _side * 24.0 * H
		return
	var trunk := joints[NECK] - joints[HIP]
	var lean := trunk.x / maxf(0.1, trunk.length())
	var side := _side
	if lean * side < -0.62 and not forward:
		side = -side
	elif conscious and lean < -0.86:
		return
	var upright := clampf(-trunk.y / maxf(0.1, trunk.length()), 0.0, 1.0)
	var push := side * upright * 14.0 * smoothstep(0.05, 0.3, t) * H * (0.7 if rigid else (1.5 if forward else 1.0))
	if _turned:
		# Ajoelhado e sem ninguém no comando, ele tomba de vez para trás.
		push *= 2.6
	elif buckled and knelt and not conscious:
		# Com as canelas já na lona não há torque ativo para manter
		# o peito vertical. Deixar passar o ombro e soltar a bacia.
		var over := smoothstep(0.57,0.81,t)*upright
		push += side*over*31.0*H
		_vel[HIP].x += side*over*8.7*H
		if not forward:
			_vel[_back].x += height*over*24.0*H
	_vel[NECK].x += push
	_vel[HEAD].x += push
	_vel[WAIST].x += push * 0.5


func _contacts(before: PackedVector2Array, t: float) -> void:
	for k in KEYS.size():
		var p := joints[k]
		var floor_y := -radius[k]
		if p.y > floor_y:
			var depth := p.y - floor_y
			var fall := maxf(0.0, _vel[k].y)
			p.y = floor_y
			var mu := friction if k <= HEAD else (0.12 if k >= NE and not conscious else 0.7)
			if wall and _fence < 0.0 and not forward and k >= NK and k <= FA and t > 0.2:
				mu = 0.05
			elif forward and (k == NA or k == FA) and joints[HIP].y > -2.0 * height:
				mu = 0.08
			elif contact >= 0.0 and k >= NK and k <= FA:
				# O joelho abre para fora: no plano da câmera o pé escorrega quase livre.
				mu = lerpf(0.5, 0.10, smoothstep(0.0, 0.25, t - contact))
			elif (k == NA or k == FA) and t < 0.5:
				# A sola ainda agarra enquanto recebe o peso.
				mu = lerpf(3.2, 0.7, smoothstep(0.08, 0.4, t)) if forward else (0.22 if k == _back else lerpf(2.4, 0.5, smoothstep(0.1, 0.4, t)))
			var slide := p.x - before[k].x
			p.x -= clampf(slide, -mu * depth - 0.0004, mu * depth + 0.0004)
			_touch[k] = fall * (0.17 if k == HEAD else (0.10 if k <= NECK else 0.06)) / inertia
			_landing(k, fall, t)
		elif p.y < floor_y - 0.05:
			_touch[k] = 0.0
		# O ombro desenhado sai da linha do pescoço quando o tronco gira: a mão guarda essa folga.
		var margin := radius[k] + (0.54 * height if k >= NE else 0.0)
		if p.x < low + margin or p.x > high - margin:
			var speed := absf(_vel[k].x)
			p.x = clampf(p.x, low + margin, high - margin)
			# O alambrado raspa: segura parte da descida.
			p.y = lerpf(p.y, before[k].y, 0.012)
			if (k <= HEAD or (forward and k >= NE)) and not wall and speed > 0.9:
				wall = true
				_fence = signf(_vel[k].x)
				hits.append({"time": t, "speed": speed, "fence": true})
		joints[k] = p
	if conscious and contact < 0.0 and joints[HIP].y > -0.62 * height:
		# Quem ainda está acordado amortece com a mão: sentar já é o contato.
		_landing(HIP, maxf(0.0, _vel[HIP].y), t)


func _landing(k: int, speed: float, t: float) -> void:
	if k > HEAD:
		return
	if contact < 0.0:
		contact = t
		hits.append({"time": t, "speed": speed, "fence": false})
	if k >= NECK and landed < 0.0:
		landed = t
		for n in [N_SHOULDER, F_SHOULDER]:
			# Quem chegou à lona com o braço jogado para cima fica com ele para cima.
			if _bend(n) > 1.55:
				_rest[n] = 2.98
		if t - contact > 0.115 and speed > 2.45:
			hits.append({"time": t, "speed": speed, "fence": false})


func _step() -> void:
	var t := frames.size() * STEP
	for n in SUB:
		_substep(t + (n - SUB) * H)
	# O tronco também rola no próprio eixo. No ar segue solto, na lona o ombro freia e o corpo
	# procura o lado em que as costelas assentam.
	if landed >= 0.0:
		var pull := (_roll_rest - _roll) * 26.0 * smoothstep(0.0, 0.25, t - landed)
		_roll_v += (pull - _roll_v * 7.5) * STEP
	else:
		_roll_v *= exp(-1.6 * STEP)
	_roll = clampf(_roll + _roll_v * STEP, -52.0, 84.0)
	frames.append(_pose(t))


## Do corpo solto para os ângulos do boneco, sem perder a direção de nenhum osso.
func _pose(t: float) -> Dictionary:
	var loin := _angle(joints[WAIST] - joints[HIP])
	var bend := clampf(rad_to_deg(-_bend(LUMBAR)) / 1.08, -28.0, 34.0)
	var trunk := wrapf(rad_to_deg(loin) - 0.48 * bend - 180.0, -180.0, 180.0)
	var chest := trunk + 180.0 - 0.60 * bend
	var skull := rad_to_deg(_angle(joints[HEAD] - joints[NECK]))
	var span := Vector2(INF, -INF)
	for q in joints:
		span = Vector2(minf(span.x, q.x), maxf(span.y, q.x))
	spans.append(span)
	var p := {"x": joints[HIP].x, "y": 0.0, "rot": trunk, "torso": 0.0, "crouch": 0.0, "spine": bend, "tw": _roll, "az": 0.0, "lz": 0.0,
		"sit": smoothstep(-1.08, -0.36, joints[HIP].y / height),
		"head": clampf(-2.0 * wrapf(skull - trunk - 180.0, -180.0, 180.0), -58.0, 60.0),
		"fall_height": -joints[HIP].y, "fall_mix": 1.0}
	for side: String in ["nl", "fl"]:
		var knee := NK if side == "nl" else FK
		p[side + "_h"] = wrapf(rad_to_deg(_angle(joints[knee] - joints[HIP])) - trunk, -140.0, 220.0)
		p[side + "_k"] = clampf(-rad_to_deg(_bend(N_KNEE if side == "nl" else F_KNEE)), 2.0, 142.0)
	for side: String in ["na", "fa"]:
		var elbow := NE if side == "na" else FE
		p[side + "_s"] = wrapf(rad_to_deg(_angle(joints[elbow] - joints[NECK])) - trunk, -110.0, 250.0)
		p[side + "_e"] = clampf(rad_to_deg(_bend(N_ELBOW if side == "na" else F_ELBOW)), 2.0, 142.0)
	return p


func sample(t: float) -> Dictionary:
	var phase := clampf(t, 0.0, LAST) * HZ
	var frame := floori(phase)
	while frames.size() <= frame + 1:
		_step()
	var a: Dictionary = frames[frame]
	var b: Dictionary = frames[frame + 1]
	var out := {"fall_height": lerpf(a.fall_height, b.fall_height, phase - frame), "fall_mix": 1.0}
	for key: String in BODY:
		out[key] = lerpf(float(a.get(key, 0.0)), float(b.get(key, 0.0)), phase - frame)
	return out


## Onde o corpo vai estar em `t`. A câmera de quem filma a luta já sabe para onde ele cai.
func span(t: float) -> Vector2:
	var frame := roundi(clampf(t, 0.0, LAST) * HZ)
	while spans.size() <= frame:
		_step()
	return spans[frame]
