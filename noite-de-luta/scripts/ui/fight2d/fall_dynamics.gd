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
	var lean := (joints[1].x - joints[0].x) / maxf(0.1, length[1])
	var carry := moving + lean * 2.6 - 0.6 * energy
	forward = kind == 1 or (kind in [0, 2] and carry > 2.12 and loose > 0.34)
	rigid = kind == 3 and loose < 0.62
	var sign_x := 1.0 if forward else -1.0
	var drive := clampf((2.45 + 2.05 * energy + maxf(0.0, sign_x * moving) * 0.71) / inertia, 1.8, 8.6)
	var fold := (0.68 + 0.54 * loose + (0.38 if kind == 2 else 0.0)) / (1.0 + 0.27 * support)
	var pull := sign_x * drive * (0.67 if kind == 2 else 1.0)
	_pelvis = joints[0]
	_spin = (joints[0] - joints[1]).angle_to(Vector2.DOWN)
	_omega = -sign_x * (1.06 + drive * 0.222 + loose * 0.44) / height
	_pivot = clampf(0.43 + 0.58 * support - 0.51 * loose + (0.6 if rigid else 0.0), 0.12, 1.6)
	_reach = length[1] + length[2]
	_pace = Vector2(moving * 0.53 + pull * (0.38 if rigid else 0.25), 0.36 * fold)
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
				speed += Vector2(pull * (0.53 if k == 7 else 0.41), 1.14)
			8, 10:
				speed += Vector2(pull * 0.13, 1.38 if k == 8 else 0.85)
		previous.append(joints[k] - speed * STEP)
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
	var lock := (1.0 - smoothstep(0.08, 0.34, t)) if rigid else 0.0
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
				lo = maxf(lo, -0.78)
		if b == 3 or b == 5:
			hi = lerpf(hi, 0.52, lock)
			# Um joelho sob o abdome sustenta peso. De bruços a
			# coxa tende a ficar alinhada, sem dobrar sobre o peito.
			if forward:
				hi *= 1.0 - 0.98 * smoothstep(0.29, 1.46, absf(_spin))
			elif rigid:
				hi = minf(hi, 0.53)
			else:
				hi = minf(hi, (1.13 if b == leg else 0.79) + 0.34 * loose)
		if b == 7 or b == 9:
			var reserve := clampf(float(_start.get("na_s" if b == 7 else "fa_s", 30.0)) * 0.008, 0.02, 0.91)
			var delay := 0.26 if b == 7 else 0.19
			var relax := smoothstep(delay, delay + 0.74 * inertia, t)
			hi = lerpf(hi, 0.02 if forward else (0.055 + 0.26 * reserve), relax)
			if not forward and not (rigid and b == 7):
				hi = minf(hi, 1.34 + reserve)
		if b == 8 or b == 10:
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
	_pelvis.x = clampf(_pelvis.x, low + radius[0], high - radius[0])
	if _pelvis.y >= -radius[0]:
		_touch_speed = _pace.y
		_pelvis.y = -radius[0]
		_pace.y = -_pace.y * 0.088 if _pace.y > 1.1 else 0.0
		_pace.x = move_toward(_pace.x, 0.0, friction * gravity * STEP)
	var lever := _reach * (1.0 + support_load)
	_omega += sign_rot * STEP * (0.64 + 0.93 * gravity * absf(sin(_spin)) / lever)
	_spin += _omega * STEP
	var gap := high - _pelvis.x if forward else _pelvis.x - low
	var stop := asin(clampf((gap - radius[2]) / _reach, 0.0, 1.0))
	if sign_rot * _spin >= stop:
		if not wall and stop < 1.52:
			wall = true
			hits.append({"time":t, "speed":absf(_omega) * _reach, "fence":true})
		_spin = sign_rot * stop
		_omega *= -0.089 if absf(_omega) > 0.8 else 0.0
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
	for iteration in 4:
		_links()
		_hinges(t)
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
	frames.append(_pose(t))


func _pose(t: float) -> Dictionary:
	var down := joints[0] - joints[1]
	var rot := rad_to_deg(down.angle_to(Vector2.DOWN))
	var ease := smoothstep(0.0, 0.22, t)
	var p := {"x":joints[0].x, "y":0.0, "rot":clampf(rot, -98.0, 98.0), "torso":0.0, "crouch":0.0,
		"spine":0.0, "tw":float(_start.get("tw", 0.0)) * exp(-t * 3.6), "az":0.0, "lz":0.0,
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
	# Com o quadril apoiado, a tíbia encontra a lona antes de
	# continuar dobrando. A grade pode manter o tronco sentado.
	if not forward:
		var seated := smoothstep(1.11, 0.35, -_pelvis.y / height)
		for which: String in ["nl", "fl"]:
			var hip := which + "_h"
			var knee := which + "_k"
			var flex := maxf(float(p[hip]), 85.0 - rot)
			p[hip] = lerpf(float(p[hip]), flex, seated)
			var floor_stop := clampf(2.0 * (flex + rot - 90.0) + 8.0, 3.0, 132.0)
			p[knee] = lerpf(float(p[knee]), minf(float(p[knee]), floor_stop), seated)
	# A projeção pode trocar o lado mais curto perto da extensão total.
	# Limita a velocidade angular observável sem inverter o cotovelo.
	var last: Dictionary = frames.back()
	for key: String in ["head", "na_s", "na_e", "fa_s", "fa_e", "nl_h", "nl_k", "fl_h", "fl_k"]:
		var cap := 6.6 if key == "head" else 9.6
		p[key] = move_toward(float(last.get(key, 0.0)), float(p[key]), cap)
	if contact >= 0.0:
		var tau := t - contact
		var speed := minf(14.0, _max_fall)
		var bounce := minf(0.081, 0.006 * speed / inertia)
		p.y = bounce * sin(PI * clampf(tau / 0.133, 0.0, 1.0))
	return p


func sample(t: float) -> Dictionary:
	var phase := clampf(t, 0.0, 1.6) * HZ
	var frame := floori(phase)
	while frames.size() <= frame + 1:
		_step()
	var a: Dictionary = frames[frame]
	var b: Dictionary = frames[frame + 1]
	var out := {}
	for key: String in BODY:
		out[key] = lerpf(float(a.get(key, 0.0)), float(b.get(key, 0.0)), phase - frame)
	return out
