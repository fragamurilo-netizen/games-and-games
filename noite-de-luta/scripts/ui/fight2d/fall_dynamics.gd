extends RefCounted
## Queda no plano da câmera. Partículas em unidades da arena, no eixo
## local do atleta, com a lona em y = 0. A animação consulta o resultado
## pelo relógio da luta, inclusive quando a transmissão pula um quadro.
const HZ := 100.0
const STEP := 1.0 / HZ
const KEYS := ["hip", "neck", "head", "nl_kn", "nl_an", "fl_kn", "fl_an", "na_el", "na_wr", "fa_el", "fa_wr"]
const PARENT := [0, 0, 1, 0, 3, 0, 5, 1, 7, 1, 9]
const MOBILITY := [0.33, 0.39, 0.84, 0.68, 1.41, 0.68, 1.41, 1.68, 2.02, 1.68, 2.02]
const RADIUS := [0.35, 0.35, 0.42, 0.2, 0.09, 0.2, 0.09, 0.15, 0.14, 0.15, 0.14]
const LOW := [0.0, 0.0, -0.4, -0.45, -2.43, -0.45, -2.43, -0.82, 0.045, -0.82, 0.045]
const HIGH := [0.0, 0.0, 0.36, 2.13, -0.035, 2.13, -0.035, 2.86, 2.46, 2.86, 2.46]
const BODY := ["rot", "torso", "spine", "head", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k", "x", "y", "sit", "tw", "crouch", "az", "lz"]

var joints := PackedVector2Array()
var previous := PackedVector2Array()
var radius := PackedFloat32Array()
var length := PackedFloat32Array()
var frames: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var support := 0.0
var energy := 0.0
var low := -20.0
var high := 20.0
var inertia := 1.0
var friction := 0.55
var gravity := 39.24
var height := 1.0
var moving := 0.0
var loose := 0.0
var forward := false
var rigid := false
var buckled := false
var conscious := false
var leg := 3
var contact := -1.0
var landed := -1.0
var wall := false
var _start := {}
var _pelvis := Vector2.ZERO
var _pace := Vector2.ZERO
var _spin := 0.0
var _omega := 0.0
var _reach := 0.0
var _pivot := 0.0
var _max_fall := 0.0
var _touch_speed := 0.0
var _vel := PackedVector2Array()
var _twist := 0.0
var _lift := 0.0
var _axial := 0.0
var _plant_time := 0.0
var _foot := 4
var _anchor := 0.0
var _initial_feet := Vector2.ZERO
var _hip_speed := 0.0
var _release := Vector2.ZERO
var _rest := Vector2.ZERO
var _contact_roll := 0.0
var _shoulder_speed := 0.0
var _fence_time := -1.0


## A pose usada é a que foi mostrada no contato, com os pés já plantados.
## A abertura da base e o lado de apoio modulam o colapso dos joelhos.
func start(r: Rig2D, info: Dictionary, kind: int, momentum: float, balance: float, drift: float, perimeter: float, cloth: float) -> void:
	_start = r.pose.duplicate()
	height = r.height_k
	inertia = clampf(r.inertia, 0.7, 1.6)
	low = -perimeter - r.px * r.dir
	high = perimeter - r.px * r.dir
	support = clampf(balance, 0.0, 1.4)
	energy = clampf(momentum + 0.15 * float(info.get("shock", 0.0)), 0.0, 2.35)
	friction = clampf(cloth, 0.25, 0.92)
	loose = clampf(float(info.get("base_loss", 0.19)) + 0.32 * float(info.get("imbalance", 0.0)) + 0.21 * r.leg_dmg, 0.0, 1.0)
	moving = clampf(drift * r.dir, -4.1, 4.1)
	var pose := r.joints(0.0, 0.0, 1.0)
	var near := (float(r.feet.nl) - float(r.feet.fl)) * r.dir
	leg = 3 if near > 0.0 else 5
	for k in KEYS.size():
		var p: Vector2 = pose[KEYS[k]]
		var q := Vector2((p.x - r.px) * r.dir, p.y)
		radius.append(float(RADIUS[k]) * height)
		joints.append(q)
		length.append(q.distance_to(joints[PARENT[k]]))
	length[3] = r.thigh_length * height
	length[5] = length[3]
	length[4] = r.shin_length * height
	length[6] = length[4]
	length[7] = r.upper_arm * r.reach_k * height
	length[9] = length[7]
	length[8] = r.forearm * r.reach_k * height
	length[10] = length[8]
	# Ao desligar o plantio não se pode copiar os ângulos crus da
	# guarda. A IK já alterou cada perna para alcançar a sola.
	_start.crouch = 0.0
	for b in [3, 5]:
		var side := "nl" if b == 3 else "fl"
		var thigh := joints[b] - joints[0]
		_start[side + "_h"] = rad_to_deg(thigh.angle_to(Vector2.DOWN)) - float(_start.get("rot", 0.0))
		_start[side + "_k"] = clampf(rad_to_deg(thigh.angle_to(joints[b + 1] - joints[b])), 0.0, 142.0)
	var lean := (joints[1].x - joints[0].x) / maxf(0.1, length[1])
	var carry := moving + lean * 2.6 - 0.6 * energy
	forward = kind == 1 or (kind in [0, 2] and carry > 2.12 and loose > 0.34)
	rigid = kind == 3 and loose < 0.62
	buckled = kind == 2 and not forward
	conscious = kind == -1
	# A projeção vem do movimento relativo do último contato. Em uma
	# fita antiga sem vetor, conserva o sentido da queda gravada.
	_lift = clampf(float(info.get("lift", 0.0)), -1.0, 1.0)
	_twist = clampf(float(info.get("turn", 0.0)), -1.0, 1.0)
	_axial = clampf(float(info.get("drive", 0.7)), 0.0, 1.0)
	# A última sola a perder a carga é a mais próxima da lona. Na
	# mesma altura prevalece a perna que recebe o peso do movimento.
	_foot = leg + 1 if forward else 9 - leg
	if absf(joints[4].y - joints[6].y) > 0.14 * height:
		_foot = 4 if joints[4].y > joints[6].y else 6
	_anchor = joints[_foot].x
	_initial_feet = Vector2(joints[4].x, joints[6].x)
	_plant_time = clampf(0.12 + support * 0.16 - 0.1 * loose + (0.07 if rigid else 0.0), 0.06, 0.39)
	var sign_x := 1.0 if forward else -1.0
	var drive := clampf((2.45 + (1.35 + _axial) * energy + maxf(0.0, sign_x * moving) * 0.71) / inertia, 1.8, 8.6)
	var fold := (0.68 + 0.54 * loose + (0.38 if kind == 2 else 0.0)) / (1.0 + 0.27 * support)
	var pull := sign_x * drive * (0.67 if kind == 2 else 1.0)
	_pelvis = joints[0]
	_spin = (joints[0] - joints[1]).angle_to(Vector2.DOWN)
	_omega = -sign_x * (1.06 + drive * 0.222 + loose * 0.44) / height
	_pivot = clampf(0.43 + 0.58 * support - 0.51 * loose + (0.6 if rigid else 0.0), 0.12, 1.6)
	# Ao ceder pelos joelhos o quadril desce primeiro. Na queda para
	# a frente o joelho ainda amortece a rotação antes do ombro.
	if buckled or conscious:
		_omega *= 0.41 if buckled else 0.63
		_pivot *= 0.45 if buckled else 0.87
	elif forward:
		_omega *= 0.62
	_reach = length[1] + length[2]
	_pace = Vector2(moving * 0.53 + pull * (0.48 if rigid else 0.34), 0.36 * fold - 0.65 * _lift)
	_vel.resize(joints.size())
	for k in joints.size():
		var speed := Vector2(0.34 * moving, 0.29)
		match k:
			0:
				speed += Vector2(pull * (0.16 if forward else 0.48), fold * 1.3)
			1, 2:
				speed += Vector2(pull * (1.13 if k == 2 else 1.0), fold * 0.97)
			3, 5:
				speed.x += (1.26 if k == leg else 0.43) * fold
			4, 6:
				speed.x = (0.05 if k - 1 == leg else 0.24) * moving
			7, 9:
				speed += Vector2(pull * (0.47 + (0.22 if k == 7 else -0.22) * _twist), 1.14)
			8, 10:
				speed += Vector2(pull * 0.13, (1.38 if k == 8 else 0.85) - 1.3 * _lift)
		previous.append(joints[k] - speed * STEP)
	# Cada tornozelo perde a carga em seu próprio instante. O pé que
	# já estava fora da lona não pode voltar a servir de pivô.
	for j in 2:
		var ankle := 4 + 2 * j
		var loaded := ankle == _foot
		var air := smoothstep(0.12, 0.63, -joints[ankle].y / height)
		_release[j] = _plant_time * (1.0 if loaded else 0.48) * (1.0 - air)
		var turn := _twist if j == 0 else -_twist
		var lead := ankle - 1 == leg
		var bend := (0.62 if lead else 0.14) + 0.35 * turn + 0.14 * loose
		if buckled or conscious:
			bend += 0.47 if lead else 0.14
		if rigid:
			bend *= 0.36
		_rest[j] = clampf(bend * (0.36 + 0.74 * friction) - 0.16 * energy / inertia, 0.0, 1.0)
	_start.fall_height = -_pelvis.y
	_start.fall_mix = 1.0
	frames.append(_start.duplicate())


## Projeção de comprimento com repartição pela massa inversa.
## Os segmentos distais cedem mais, sem esticar o fêmur ou o braço.
func _links() -> void:
	for b in range(2, 11):
		var a: int = PARENT[b]
		var v := joints[b] - joints[a]
		var d := maxf(v.length(), 0.0001)
		var dif := v * ((d - length[b]) / d)
		var w := float(MOBILITY[a]) / (float(MOBILITY[a]) + float(MOBILITY[b])) if a > 1 else 0.0
		joints[a] += dif * w
		joints[b] -= dif * (1.0 - w)


## Joelhos e cotovelos têm sentidos opostos. Restringe a abertura no
## referencial do osso anterior e absorve energia no fim da amplitude.
func _hinges(t: float) -> void:
	var down := joints[0] - joints[1]
	var lock := smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.16, 0.38, t)) if rigid else 0.0
	for b in range(2, 11):
		var a: int = PARENT[b]
		var axis := down
		if b == 2:
			axis = -down
		elif b % 2 == 0:
			axis = joints[a] - joints[PARENT[a]]
		var v := joints[b] - joints[a]
		var angle := v.angle_to(axis)
		var lo: float = LOW[b]
		var hi: float = HIGH[b]
		if b == 4 or b == 6:
			lo = lerpf(lo, -0.35, lock)
			if forward:
				lo = lerpf(lo, -0.17 if b - 1 == leg else -0.34, smoothstep(0.51, 1.26, t))
			elif rigid:
				lo = maxf(lo, lerpf(-2.43, -0.78, smoothstep(0.04, 0.29, t)))
		if b == 3 or b == 5:
			hi = lerpf(hi, 0.52, lock)
			# Um joelho sob o abdome sustenta peso. De bruços a
			# coxa tende a ficar alinhada, sem dobrar sobre o peito.
			if forward:
				hi *= 1.0 - 0.98 * smoothstep(0.29, 1.46, absf(_spin))
			elif rigid:
				hi = minf(hi, lerpf(2.13, 0.53, smoothstep(0.04, 0.29, t)))
			elif buckled or conscious:
				hi = (1.99 if b == leg else 1.74) - smoothstep(0.33, 0.92, t) * 0.87
			else:
				hi = minf(hi, (1.13 if b == leg else 0.79) + 0.34 * loose)
		if b == 7 or b == 9:
			var reserve := clampf(float(_start.get("na_s" if b == 7 else "fa_s", 30.0)) * 0.008, 0.02, 0.91)
			var delay := 0.26 if b == 7 else 0.19
			var relax := smoothstep(delay, delay + 0.74 * inertia, t)
			if not forward or b != _guard_arm():
				hi = lerpf(hi, 0.02 if forward else (0.055 + 0.26 * reserve), relax)
			if not forward and not (rigid and b == _guard_arm()):
				hi = minf(hi, 1.34 + reserve)
		if (b == 8 or b == 10) and not (forward and b == _guard_arm() + 1):
			hi = lerpf(hi, 0.28 + loose * 0.14 + (0.31 if b == 8 else 0.0), smoothstep(0.26, 1.16, t))
		var desired := clampf(angle, lo, hi)
		if desired != angle:
			var delta := v.rotated(angle - desired) - v
			if a > 1:
				joints[b] += delta * 0.9
				joints[a] -= delta * 0.1
			else:
				joints[b] += delta


## O tronco é o elo pesado. Resolve sua rotação em coordenadas
## angulares para que um pulso preso não consiga inverter a coluna.
## Enquanto há base, o apoio reduz a aceleração vertical da pelve.
func _trunk(t: float) -> void:
	var sign_rot := -1.0 if forward else 1.0
	var support_load := _pivot * exp(-t * (2.8 if rigid else 6.0))
	var fall_g := gravity / (1.0 + support_load * 1.72)
	_pace.y += fall_g * STEP
	_pace.x *= exp(-STEP * (1.12 + support_load))
	_pelvis += _pace * STEP
	# A grade devolve parte do impulso do tronco. Sem essa reação a
	# bacia continuava avançando e endireitava a coluna em um quadro.
	var hip_limit := maxf(radius[0], radius[2])
	_pelvis.x = clampf(_pelvis.x, low + hip_limit, high - hip_limit)
	if _pelvis.y >= -radius[0]:
		_touch_speed = _pace.y
		if _hip_speed == 0.0:
			_hip_speed = maxf(0.1, _touch_speed)
			# A bacia parou. A parte superior continua pelo momento
			# residual. O braço de apoio desacelera um knockdown.
			_omega += sign_rot * _hip_speed * absf(sin(_spin)) * (0.06 if conscious else 0.135) / _reach
		_pelvis.y = -radius[0]
		_pace.y = -_pace.y * 0.088 if _pace.y > 1.1 else 0.0
		_pace.x = move_toward(_pace.x, 0.0, friction * gravity * STEP)
	var lever := _reach * (1.0 + support_load)
	var load := absf(sin(_spin))
	_omega += sign_rot * STEP * (0.64 + 0.93 * gravity * load / lever)
	if _hip_speed > 0.0 and (buckled or conscious) and not wall:
		# A lombar desenrola depois que o peso deixa os pés.
		_omega += STEP * (1.3 if conscious else 2.15) / inertia
	if conscious:
		_omega *= exp(-STEP * 2.3 * smoothstep(0.33, 0.67, t))
	_spin += _omega * STEP
	var gap := high - _pelvis.x if forward else _pelvis.x - low
	var stop := asin(clampf((gap - radius[2]) / _reach, 0.0, 1.0))
	if sign_rot * _spin >= stop:
		if not wall and stop < 1.52:
			wall = true
			hits.append({"time":t, "speed":absf(_omega) * _reach, "fence":true})
		if stop < 1.52 and _fence_time < 0.0:
			_fence_time = t
			var incoming := maxf(0.0, -sign_rot * _pace.x)
			var recoil := clampf(absf(_omega) * _reach * 0.115 + incoming * 0.32, 0.0, 1.75)
			_pace.x = sign_rot * recoil / inertia
			_pace.y *= 1.0 - 0.21 * friction
		_spin = sign_rot * stop
		# O ombro bate depois do quadril. Permite um único retorno
		# amortecido sem deixar a cabeça girar por baixo da lona.
		if not wall and _shoulder_speed == 0.0:
			_shoulder_speed = absf(_omega) * length[1]
			_contact_roll = clampf(_twist * _shoulder_speed * 1.6 / inertia, -16.0, 16.0)
		var restitution := 0.09 if wall else clampf((0.19 - friction * 0.09) / inertia, 0.07, 0.21)
		_omega *= -restitution if absf(_omega) > 0.8 else 0.0
	joints[0] = _pelvis
	joints[1] = _pelvis + Vector2.UP.rotated(-_spin) * length[1]
	for n in 2:
		_vel[n] = joints[n] - previous[n]


func _step() -> void:
	var t := frames.size() * STEP
	for k in 11:
		var v := (joints[k] - previous[k]) * (0.987 if k >= 7 else 0.996)
		previous[k] = joints[k]
		# A perda de tônus deixa os joelhos cederem. Um pé que estava
		# atrás abandona a base antes do outro.
		if t < 0.27 and (k == 3 or k == 5):
			v.x += STEP * STEP * (2.8 + 9.1 * loose) * (1.0 if k == leg else 0.6)
		v.y += gravity * STEP * STEP
		_vel[k] = v.limit_length(0.223)
		joints[k] += _vel[k]
	_trunk(t)
	var grip_load := 1.0 - smoothstep(_plant_time * 0.48, _plant_time, t)
	for iteration in 4:
		_links()
		_hinges(t)
		if grip_load > 0.0:
			var ankle := joints[_foot]
			ankle.x = lerpf(ankle.x, _anchor, 0.53 * grip_load)
			joints[_foot] = ankle
		for k in 11:
			var p := joints[k]
			p.y = minf(-radius[k], p.y)
			p.x = clampf(p.x, low + radius[k], high - radius[k])
			joints[k] = p
	for k in 11:
		var p := joints[k]
		var v := p - previous[k]
		if p.x <= low + radius[k] + 0.001 or p.x >= high - radius[k] - 0.001:
			if not wall and k < 3 and absf(_vel[k].x) > 0.009:
				wall = true
				hits.append({"time":t, "speed":absf(_vel[k].x) * HZ, "fence":true})
			v.x = -_vel[k].x * 0.085
		if p.y >= -radius[k] - 0.001:
			var speed := maxf(0.0, _vel[k].y * HZ)
			if k == 0:
				speed = maxf(speed, _touch_speed)
			if k <= 2 and contact < 0.0:
				contact = t
				_max_fall = speed
				hits.append({"time":t, "speed":speed, "fence":false})
			if k in [1, 2] and landed < 0.0:
				landed = t
				if t - contact > 0.115 and speed > 2.45:
					hits.append({"time":t, "speed":speed, "fence":false})
			var grip := friction if k <= 2 else (0.89 if k == 4 or k == 6 else 0.56)
			v.x = move_toward(v.x, 0.0, grip * (gravity * STEP + speed * 0.47) * STEP)
			v.y = -speed * STEP * (0.12 / inertia if speed > 1.32 else 0.0)
		previous[k] = p - v.limit_length(0.219)
	var frame := _pose(t)
	frame.fall_height = -_pelvis.y
	frame.fall_mix = 1.0
	frames.append(frame)


## O braço que estava à frente pode ficar preso entre o rosto e a lona.
## A torção do contato pode trocar o ombro que chega primeiro.
func _guard_arm() -> int:
	if absf(_twist) > 0.34:
		return 7 if _twist > 0.0 else 9
	return 7 if leg == 3 else 9


func _pose(t: float) -> Dictionary:
	var down := joints[0] - joints[1]
	var rot := rad_to_deg(down.angle_to(Vector2.DOWN))
	var ease := smoothstep(0.0, 0.22, t)
	var turn := _twist * (19.0 + 12.0 * energy) * smoothstep(0.0, 0.29, t)
	var p := {"x":joints[0].x, "y":0.0, "rot":clampf(rot, -98.0, 98.0), "torso":0.0, "crouch":0.0,
		"spine":float(_start.get("spine", 0.0)) * (1.0 - ease),
		"tw":float(_start.get("tw", 0.0)) * exp(-t * 3.6) + turn * (1.0 - 0.81 * smoothstep(0.31, 0.92, t)), "az":0.0, "lz":0.0,
		"sit":smoothstep(-1.08, -0.36, joints[0].y / height),
		"head":clampf(-2.0 * rad_to_deg((joints[2] - joints[1]).angle_to(-down)), -42.0, 46.0)}
	for b in [3, 5, 7, 9]:
		var v := joints[b] - joints[PARENT[b]]
		var joint := rad_to_deg(v.angle_to(down))
		var bend := rad_to_deg((joints[b + 1] - joints[b]).angle_to(v))
		var key: String = ["nl", "fl", "na", "fa"][(b - 3) / 2]
		if b <= 5:
			p[key + "_h"] = clampf(joint, -26.0, 122.0)
			p[key + "_k"] = clampf(-bend, 2.0, 140.0)
		else:
			p[key + "_s"] = clampf(joint, -47.0, 164.0)
			p[key + "_e"] = clampf(bend, 2.0, 141.0)
	# A caixa torácica e a pelve não giram juntas. Conserva a inclinação
	# do golpe antes de soltar a lombar, com atraso proporcional à massa.
	var torso := float(_start.get("torso", 0.0)) * (1.0 - ease)
	p.torso = torso
	p.rot += torso
	for key in ["nl_h", "fl_h", "na_s", "fa_s"]:
		p[key] -= torso
	if landed >= 0.0 and _shoulder_speed > 0.0:
		var tau := t - landed
		# A torção se dissipa no contato do ombro e o pescoço
		# acompanha o retorno com atraso, sem superar sua amplitude.
		p.tw += _contact_roll * exp(-6.8 * tau) * sin(15.0 * tau)
		var nod := minf(12.0, 0.91 * _shoulder_speed) * exp(-10.0 * tau) * sin(26.0 * tau)
		p.head = clampf(float(p.head) + (-nod if forward else nod), -42.0, 46.0)
	_settle_arms(p, t)
	# Com o quadril apoiado, a tíbia encontra a lona antes de
	# continuar dobrando. A grade pode manter o tronco sentado.
	if forward:
		# O joelho mantém contato enquanto o quadril cai. Largar a
		# perna inteira no instante da rotação fazia os pés dispararem.
		var knee_pitch := acos(clampf((-radius[3] - _pelvis.y) / length[3], 0.0, 1.0))
		var brace := smoothstep(0.0, 0.32, t)
		var settle := smoothstep(0.43, 1.14, t)
		for which: String in ["nl", "fl"]:
			var near := (which == "nl") == (leg == 3)
			var h := which + "_h"
			var k := which + "_k"
			var target := -rad_to_deg(knee_pitch) - float(p.rot) - (1.0 if near else 4.0)
			p[h] = lerpf(float(p[h]), clampf(target, -32.0, 58.0), brace)
			var thigh := deg_to_rad(float(p[h]) + float(p.rot))
			var reach := -radius[4] - _pelvis.y - length[3] * cos(thigh)
			var flat := rad_to_deg(acos(clampf(reach / length[4], -1.0, 1.0)) + thigh)
			var lift := (18.0 if near else 35.0) * smoothstep(0.38, 0.57, t) * (1.0 - settle)
			p[k] = lerpf(float(p[k]), clampf(flat + lift, 2.0, 132.0), brace)
	else:
		for j in 2:
			_back_leg(p, t, j)
	# A projeção pode trocar o lado mais curto perto da extensão total.
	# Limita a velocidade angular observável sem inverter o cotovelo.
	var last: Dictionary = frames.back()
	for key: String in ["head", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k"]:
		var cap := 5.6 if key == "head" else (6.1 if key in ["na_e", "fa_e", "na_s", "fa_s"] else 8.1)
		p[key] = move_toward(float(last.get(key, 0.0)), float(p[key]), cap)
	if contact >= 0.0:
		var tau := t - contact
		var speed := minf(14.0, _max_fall)
		var bounce := minf(0.081, 0.006 * speed / inertia)
		p.y = bounce * sin(PI * clampf(tau / 0.133, 0.0, 1.0))
	return p


## O calcanhar parte da posição exata do último apoio. Na queda de
## costas o pé de trás precisa escorregar para a frente antes de o
## joelho fechar. A sola apoiada sai por último. A extensão de repouso
## depende de atrito e torção, sem sortear uma pose pronta.
func _back_leg(p: Dictionary, t: float, j: int) -> void:
	var which := "nl" if j == 0 else "fl"
	var ankle := 4 + j * 2
	var lead := ankle - 1 == leg
	var a := length[3]
	var b := length[4]
	var up := maxf(0.02, -_pelvis.y - radius[4])
	var total := a + b
	var span := sqrt(maxf(0.0, total * total * 0.998 - up * up))
	var tuck := (0.36 if lead else 0.22) + loose * 0.11
	if rigid:
		tuck *= 0.29
	elif buckled or conscious:
		tuck += 0.11
	var release := _release[j]
	var height_load := smoothstep(0.99, 0.23, up / total)
	var slip := smoothstep(release, release + 0.31 + 0.06 * inertia, t)
	var glide := maxf(height_load, slip)
	var start := _initial_feet[j] - _pelvis.x
	var touch := contact if contact >= 0.0 else t
	var settle := smoothstep(0.04 + 0.08 * float(lead), 0.44 + 0.23 * inertia + 0.18 * friction, t - touch)
	var slack := lerpf(tuck, 0.008 + 0.245 * _rest[j], settle)
	var x := clampf(lerpf(start, span * (1.0 - slack), glide), -span, span)
	# Um calcanhar preso junto ao pé da grade desliza pela borda.
	x = clampf(x, low + radius[4] - _pelvis.x, high - radius[4] - _pelvis.x)
	# Restaura o arco do calcanhar solto no repique da pelve.
	var kick := minf(0.39, 0.016 * _hip_speed * energy / inertia)
	if ankle != _foot:
		up -= kick * sin(PI * smoothstep(0.0, 0.26, t - touch))
	var reach := clampf(Vector2(x, up).length(), absf(a - b) + 0.01, total)
	var knee := acos(clampf((reach * reach - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))
	var hip := atan2(x, up) + atan2(b * sin(knee), a + b * cos(knee))
	var unweight := smoothstep(0.0, 0.12, t)
	p[which + "_h"] = lerpf(float(p[which + "_h"]), rad_to_deg(hip) - float(p.rot), unweight)
	p[which + "_k"] = lerpf(float(p[which + "_k"]), clampf(rad_to_deg(knee), 2.0, 140.0), unweight)


## Uma das mãos perde a guarda primeiro. Os cotovelos conservam a
## flexão inicial e só abrem quando o ombro deixa de sustentar o braço.
func _settle_arms(p: Dictionary, t: float) -> void:
	var guard := _guard_arm()
	for index in [7, 9]:
		var arm := "na" if index == 7 else "fa"
		var s := arm + "_s"
		var e := arm + "_e"
		var high: bool = index == guard
		var leverage := (1.0 if index == 7 else -1.0) * _twist
		var delay := (0.08 if high else 0.0) + (0.12 if rigid and high else 0.0) + 0.062 * leverage
		var release := smoothstep(delay, 0.42 * inertia + delay, t)
		var settle := smoothstep(0.37 + delay, 0.83 * inertia + delay, t)
		if forward and high:
			# Mantém o antebraço no campo da visão. A articulação da mão
			# resolve o espaço que sobra assim que o cotovelo toca a lona.
			var guard_up := smoothstep(0.09, 0.48, t)
			p[s] = lerpf(float(p[s]), 126.0 + 13.0 * settle, guard_up)
			p[e] = lerpf(float(p[e]), 87.0 - 14.0 * settle + 9.0 * _twist, guard_up)
		elif conscious and high:
			p[s] = lerpf(float(p[s]), 42.0, release)
			p[e] = lerpf(float(p[e]), 113.0, release)
		elif rigid and high:
			var unlock := smoothstep(0.72, 1.42, t)
			p[s] = lerpf(float(p[s]), 73.0 - 89.0 * unlock, release)
			p[e] = lerpf(float(p[e]), 22.0 + 5.0 * unlock, release)
		else:
			var hang := (-9.0 if high else -22.0) + 12.0 * leverage
			if _fence_time >= 0.0:
				# A mão não atravessa a grade quando o corpo termina sentado.
				var away := -35.0 if forward else 17.0
				hang = lerpf(hang, away, smoothstep(0.0, 0.19, t - _fence_time))
			var reach := hang - 0.46 * float(p.rot) * (1.0 - settle)
			p[s] = lerpf(float(p[s]), reach, release * 0.85)
			p[e] = lerpf(float(p[e]), 37.0 - 21.0 * settle, release * 0.79)
		# Na grade, abrir o braço em busca da lona faz a luva atravessar
		# o alambrado. O cotovelo cede e o punho desce ao lado do corpo.
		if forward and self.high - joints[1].x < length[index] + length[index + 1] + 0.65 * height:
			var gap := self.high - joints[1].x - radius[index]
			# O punho chega antes do ombro. Inicia o recuo quando o
			# espaço entre o pescoço e a grade se torna menor que o braço.
			var press := smoothstep(2.85 * height, 0.76 * height, gap) * smoothstep(0.0, 0.11, t)
			var space := clampf((gap - 0.33 * height) / length[index], -0.7, 1.0)
			var pitch := rad_to_deg(asin(space)) - 8.0
			var target := minf(float(p[s]) + float(p.rot), pitch)
			p[s] = lerpf(float(p[s]), target - float(p.rot), press)
			p[e] = lerpf(float(p[e]), clampf(-target + 4.0, 4.0, 38.0), press)


func sample(t: float) -> Dictionary:
	var phase := clampf(t, 0.0, 1.6) * HZ
	var frame := floori(phase)
	while frames.size() <= frame + 1:
		_step()
	var a: Dictionary = frames[frame]
	var b: Dictionary = frames[frame + 1]
	var out := {"fall_height":lerpf(a.fall_height, b.fall_height, phase - frame), "fall_mix":1.0}
	for key: String in BODY:
		out[key] = lerpf(float(a.get(key, 0.0)), float(b.get(key, 0.0)), phase - frame)
	return out
