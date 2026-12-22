extends RefCounted
## Poses das ações livres (zoeira): pular, dançar, gritar, arremessar, dar tapa e as reações de
## quem levou ou assistiu. Só lê o relógio da simulação: pausar congela a pose no meio do ar.
## Medidas das mãos em fração da altura; +X é a esquerda da pessoa e +Z a frente.
const B = preload("res://scripts/actors/body/bones.gd")
## Usam o corpo todo: precisam de alguém de pé e parado.
const FULL := ["jump", "dance", "pee", "stagger", "scare", "punch", "hurt", "hold", "held", "fall", "squat"]
## Ações com as pernas livres: dá para fazer andando ou sentado.
const LEGS := ["jump"]

var kind := ""
var time := 0.0
var dur := 1.0
var style := 0
var weight := 0.0
var yaw := 0.0
var seated := false
var walking := false
var grip := Vector2(0.2, 0.2)


static func _pulse(t: float, start: float, peak: float, hold: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(hold, end, t))


func read(w: Worker, info: Dictionary, pose_name: String) -> void:
	kind = ""
	weight = 0.0
	if info.is_empty():
		return
	kind = info.kind
	time = info.time
	dur = info.dur
	style = info.style
	seated = HumanAnimator.is_seated_pose(pose_name)
	walking = pose_name in ["andar", "correr"]
	if walking and kind in FULL and kind not in LEGS:
		kind = ""
		return
	yaw = 0.0
	var at: Vector3 = info.at
	if at.is_finite():
		var d := at - w.global_position
		if Vector2(d.x, d.z).length() > 0.1:
			yaw = clampf(rad_to_deg(angle_difference(w._yaw, atan2(d.x, d.z))), -70.0, 70.0)
	weight = smoothstep(0.0, 0.14, time) * smoothstep(0.0, 0.32, dur - time)
	# De longe também dá para ler o gesto.
	w.anim.lod = mini(w.anim.lod, 1)
	_face(w.anim)


func _face(a: HumanAnimator) -> void:
	var smile := 0.0
	var brow := 0.2
	var furrow := 0.0
	var lid := 0.0
	var mouth := 0.0
	match kind:
		"dance", "jump", "clap", "highfive", "hug":
			smile = 0.95
			mouth = 2.0
		"laugh":
			smile = 1.0
			lid = 9.0
			mouth = 5.0 + 6.0 * absf(sin(time * 11.0))
		"shout", "scare":
			var open := _pulse(time, 0.12, 0.3, dur - 0.5, dur - 0.15)
			mouth = 19.0 * open
			brow = -0.55 if kind == "shout" else 0.9
			furrow = 0.9 if kind == "shout" else 0.0
			lid = -8.0
		"throw", "slap", "shove", "tap":
			smile = 0.45
			brow = -0.1
			furrow = 0.35
		"fart", "pee":
			smile = 0.25
			lid = 7.0
			brow = 0.7
		"annoyed", "facepalm", "shield":
			smile = -0.75
			furrow = 0.95
			brow = -0.5
		"startle", "stagger", "flinch", "duck":
			smile = -0.2
			brow = 1.0
			lid = -11.0
			mouth = 10.0 * _pulse(time, 0.0, 0.1, 0.5, 1.1)
		"argue", "held":
			# A boca acompanha a fala; aqui só o rosto fechado e os dentes no pico do gesto.
			var bark := maxf(0.0, sin(time * (7.3 if kind == "argue" else 11.0)))
			smile = -0.55
			brow = -0.75
			furrow = 1.0
			lid = -4.0
			mouth = 4.0 + 9.0 * bark
		"punch", "hold":
			smile = -0.35
			brow = -0.65
			furrow = 1.0
			lid = 6.0
			mouth = 3.0
		"hurt", "fall":
			smile = -0.9
			brow = 0.35
			furrow = 0.85
			lid = 24.0 * _pulse(time, 0.0, 0.09, 0.45, 1.2)
			mouth = 13.0 * _pulse(time, 0.0, 0.12, 0.5, dur * 0.7)
		"cry":
			smile = -1.0
			brow = 0.9
			lid = 10.0
			mouth = 3.0
		"film", "gossip":
			smile = 0.6
			brow = 0.5
	a.emo = a.emo.duplicate()
	for pair: Array in [["sorriso", smile], ["sobrancelha", brow], ["franze", furrow], ["palpebra", lid], ["boca_abre", mouth]]:
		a.emo[pair[0]] = lerpf(a._e(pair[0]), pair[1], weight)


func _hand(a: HumanAnimator, r: Array, root: Vector3, side: int, point: Vector3, bend: float, roll := 0.0, amt := 1.0) -> void:
	a._reach_handle(r, root, side, root + point * a.H, amt, a.qx(-bend) * a.qy(roll * side), smoothstep(0.71, 0.95, point.y) * 0.78)


func _torso(a: HumanAnimator, r: Array, lean: float, twist := 0.0, roll := 0.0, head := 0.0, face := 0.0) -> void:
	r[B.COLUNA] = a.qx(lean * 0.52) * a.qy(twist * 0.45)
	r[B.PEITO] = a.qx(lean * 0.48) * a.qy(twist * 0.55) * a.qz(roll)
	r[B.PESCOCO] = a.qy((face - twist) * 0.28) * a.qx(-0.35 * lean)
	r[B.CABECA] = a.qy((face - twist) * 0.68) * a.qx(head - 0.62 * lean) * a.qz(-0.4 * roll)


## Agacha com o pé reto no chão: coxa e canela dobram o mesmo tanto.
func _bend(a: HumanAnimator, r: Array, left: float, right: float) -> float:
	a._leg(r, 1, left, 2.0 * left, -left, 5.0)
	a._leg(r, -1, right, 2.0 * right, -right, 5.0)
	var leg: float = float(a.j.get("hip", a.H * 0.527)) * 0.93
	return -leg * (1.0 - cos(deg_to_rad(minf(left, right))))


func pose(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var base := r.duplicate()
	var off := root
	var t := time
	grip = Vector2(0.2, 0.2)
	match kind:
		"jump":
			off += _jump(a, r, root)
		"dance":
			off += _dance(a, r, root)
		"shout":
			var up := _pulse(t, 0.0, 0.24, dur - 0.5, dur)
			var shake := sin(t * 47.0) * up
			_torso(a, r, -7.0 + 17.0 * up, 0.0, shake, -11.0 * up + 1.4 * shake, yaw)
			if style == 1:
				# concha com as mãos
				for s: int in [1, -1]:
					_hand(a, r, off, s, Vector3(0.045 * s, 0.905, 0.088), 168, 42)
			else:
				for s: int in [1, -1]:
					_hand(a, r, off, s, Vector3((0.15 + 0.07 * up) * s, 0.66 + 0.012 * shake, 0.10), 118)
				grip = Vector2(0.95, 0.95)
			if not seated and not walking:
				off.y += _bend(a, r, 11.0 * up, 11.0 * up)
		"laugh":
			var ha := sin(t * 12.5)
			var fold := _pulse(t, 0.3, 0.9, dur - 0.9, dur)
			_torso(a, r, -8.0 + 27.0 * fold + 2.6 * ha, 0.0, 2.0 * ha, -12.0 + 9.0 * fold, yaw * 0.5)
			r[B.OMBRO_E] = a.qz(5.0 + 4.0 * ha)
			r[B.OMBRO_D] = a.qz(-5.0 - 4.0 * ha)
			_hand(a, r, off, 1, Vector3(0.04, 0.60, 0.115), 78, -72)
			if style == 1:
				_hand(a, r, off, -1, Vector3(-0.23, 0.80, 0.27), 96)      # aponta para quem aprontou
			else:
				_hand(a, r, off, -1, Vector3(-0.05, 0.63 - 0.05 * absf(ha) * fold, 0.12), 80, -60)
		"clap":
			var gap := 0.018 + 0.085 * absf(sin(t * 9.4))
			_torso(a, r, 2.0, 0.0, sin(t * 4.0) * 2.0, -4.0, yaw)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3(gap * s, 0.75, 0.175), 124)
		"throw":
			_throw(a, r, off)
		"slap", "tap", "shove", "highfive":
			off += _contact(a, r, off)
		"scare":
			var lunge := _pulse(t, 0.1, 0.24, 0.8, dur)
			_torso(a, r, 15.0 * lunge, 0.0, 0.0, -12.0 * lunge, yaw)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3(0.20 * s, 0.70 + 0.27 * lunge, 0.09 + 0.15 * lunge), 150, 0.0)
			off.y += _bend(a, r, 27.0 * lunge, 9.0 * lunge)
			off.z += 0.10 * lunge
		"fart":
			var push := _pulse(t, 0.1, 0.42, 1.15, dur)
			_torso(a, r, 21.0 * push, -14.0 * push, 5.0 * push + sin(t * 40.0) * 1.1 * push, -10.0 * push, 42.0 * push)
			_hand(a, r, off, 1, Vector3(0.12, 0.47, 0.07), 38, 0.0, push)
			if not seated:
				off.y += _bend(a, r, 24.0 * push, 20.0 * push)
				off.z -= 0.09 * push
		"pee":
			var held := _pulse(t, 0.0, 0.5, dur - 0.5, dur)
			var shiver := sin(t * 31.0) * smoothstep(dur - 1.0, dur - 0.7, t) * held
			_torso(a, r, -6.0 * held + shiver, 0.0, shiver, 24.0 * held - 26.0 * _pulse(t, 0.9, 1.4, 2.2, 2.8), 0.0)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3(0.032 * s, 0.50, 0.098), 62, -25)
			off.z += 0.03 * held
		"argue":
			_argue(a, r, off)
		"punch":
			off += _punch(a, r, off)
		"hurt":
			off += _hurt(a, r, off)
		"hold", "held":
			off += _grapple(a, r, off)
		"fall":
			off += _fall(a, r, off)
		"stagger":
			var k := _pulse(t, 0.0, 0.16, 0.34, 1.25)
			var step := sin(clampf(t / 0.9, 0.0, 1.0) * PI)
			_torso(a, r, -21.0 * k, 17.0 * k, 8.0 * k, 10.0 * k, yaw)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3((0.19 + 0.12 * k) * s, 0.63 + 0.16 * k + 0.05 * sin(t * 17.0 + s) * k, 0.12), 104)
			if not seated:
				a._leg(r, 1, -20.0 * step, 23.0 * step, 0.0, 3.0)
				a._leg(r, -1, 24.0 * step, 21.0 * step, 0.0, 3.0)
				off += Vector3(0.0, -0.035 * step, -0.17 * step)
		"flinch":
			var k := _pulse(t, 0.0, 0.07, 0.15, 0.75)
			var wipe := _pulse(t, 0.7, 1.1, dur - 0.6, dur)
			_torso(a, r, -13.0 * k + 5.0 * wipe, 11.0 * k, 9.0 * k, -19.0 * k + 13.0 * wipe, yaw * 0.6)
			_hand(a, r, off, -1, Vector3(-0.045 + 0.055 * sin(t * 9.0) * wipe, 0.90, 0.115), 160, -48, maxf(wipe, 0.6 * k))
			_hand(a, r, off, 1, Vector3(0.14, 0.74, 0.18), 128, 0.0, k)
		"duck", "shield":
			var k := _pulse(t, 0.0, 0.13, dur - 0.7, dur)
			_torso(a, r, 31.0 * k, -13.0 * k, 13.0 * k, 12.0 * k, 0.0)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3(0.075 * s, 0.93, 0.115), 164, -20, k)
			if not seated and not walking:
				off.y += _bend(a, r, 40.0 * k, 34.0 * k)
		"startle":
			var k := _pulse(t, 0.0, 0.08, 0.22, 0.9)
			var heart := _pulse(t, 0.45, 0.8, dur - 0.5, dur)
			var pant := sin(t * 8.5) * heart
			_torso(a, r, -15.0 * k + 6.0 * heart + 2.0 * pant, 0.0, 0.0, -9.0 * k + 4.0 * heart, yaw * (1.0 - 0.5 * heart))
			r[B.OMBRO_E] = a.qz(11.0 * k)
			r[B.OMBRO_D] = a.qz(-11.0 * k)
			_hand(a, r, off, 1, Vector3(0.22, 0.81, 0.16).lerp(Vector3(0.012, 0.745, 0.105), heart), 134 - 40 * heart, -60 * heart)
			_hand(a, r, off, -1, Vector3(-0.22, 0.81, 0.16).lerp(Vector3(-0.10, 0.62, 0.13), heart), 134 - 42 * heart)
			if not seated and not walking:
				off.y += maxf(0.0, sin(clampf(t / 0.32, 0.0, 1.0) * PI)) * 0.07
		"annoyed":
			var point := _pulse(t, 0.2, 0.5, dur - 0.7, dur)
			var shake := sin(t * 10.0) * 13.0 * _pulse(t, 0.8, 1.1, 1.9, 2.4)
			_torso(a, r, 8.0 * point, -8.0 * point, 0.0, -2.0, yaw + shake)
			_hand(a, r, off, -1, Vector3(-0.10, 0.80 + 0.03 * sin(t * 13.0), 0.25), 132, 0.0, point)
			_hand(a, r, off, 1, Vector3(0.16, 0.57, 0.02), 64, -90, point)
			grip = Vector2(0.4, 0.75)
		"facepalm":
			var k := _pulse(t, 0.1, 0.5, dur - 0.5, dur)
			_torso(a, r, 8.0 * k, 0.0, 3.0 * k, 21.0 * k + 3.0 * sin(t * 5.0) * k, 9.0 * sin(t * 3.2) * k)
			_hand(a, r, off, -1, Vector3(-0.018, 0.905, 0.108), 166, -42, k)
		"cry":
			var sob := absf(sin(t * 6.3))
			_torso(a, r, 21.0 + 4.0 * sob, 0.0, 0.0, 20.0, 0.0)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3(0.034 * s, 0.885, 0.115), 164, -30)
			r[B.OMBRO_E] = a.qz(6.0 * sob)
			r[B.OMBRO_D] = a.qz(-6.0 * sob)
		"film":
			var k := _pulse(t, 0.1, 0.55, dur - 0.5, dur)
			_torso(a, r, -3.0 * k, 0.0, 3.0 * sin(t * 1.7), 1.0, yaw)
			_hand(a, r, off, -1, Vector3(-0.055, 0.86, 0.21), 142, -24, k)
			_hand(a, r, off, 1, Vector3(0.05, 0.835, 0.20), 138, -46, k * 0.9)
			grip = Vector2(0.4, 0.6)
		"gossip":
			var k := _pulse(t, 0.1, 0.45, dur - 0.5, dur)
			_torso(a, r, 9.0 * k, yaw * 0.25, 6.0 * k, 0.0, yaw)
			_hand(a, r, off, 1, Vector3(0.075, 0.885, 0.125), 160, 32, k)
		"hug":
			var k := _pulse(t, 0.05, 0.5, dur - 0.6, dur)
			_torso(a, r, 9.0 * k, 0.0, 5.0 * k, 0.0, 14.0 * k)
			for s: int in [1, -1]:
				_hand(a, r, off, s, Vector3((0.16 - 0.10 * k) * s, 0.76 + 0.04 * s, 0.23), 98, -70, k)
			off.z += 0.12 * k
	# Mistura com o que o corpo já fazia, para entrar e sair sem estalo.
	if walking and kind != "jump":
		for i: int in [B.RAIZ, B.COXA_E, B.COXA_D, B.CANELA_E, B.CANELA_D, B.PE_E, B.PE_D]:
			r[i] = base[i]
		off = root
	if weight < 1.0:
		for i in B.MAIN:
			r[i] = (base[i] as Quaternion).slerp(r[i], weight)
	return root.lerp(off, weight)


## Bate-boca: o dedo que aponta, as palmas para cima, o peito aberto ou o punho na palma.
func _argue(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var beat := sin(time * 7.3)
	var jab := maxf(0.0, beat)
	var sway := sin(time * 2.1 + a._var * 5.0)
	match style:
		0:
			_torso(a, r, 9.0 + 5.0 * jab, -9.0 + 7.0 * jab, 0.0, -4.0 - 4.0 * jab, yaw + 3.0 * sway)
			_hand(a, r, root, -1, Vector3(-0.075, 0.795 + 0.02 * jab, 0.205 + 0.085 * jab), 118 + 8 * jab, -8)
			_hand(a, r, root, 1, Vector3(0.155, 0.575, 0.02), 62, -90)
			grip = Vector2(0.35, 0.8)
		1:
			_torso(a, r, 5.0 + 4.0 * jab, 5.0 * sway, 0.0, -7.0 * jab, yaw + 5.0 * sin(time * 9.0) * (1.0 - jab))
			for s: int in [1, -1]:
				_hand(a, r, root, s, Vector3((0.155 + 0.05 * jab) * s, 0.655 + 0.075 * jab, 0.205), 82, 112)
			r[B.OMBRO_E] = a.qz(7.0 * jab)
			r[B.OMBRO_D] = a.qz(-7.0 * jab)
			grip = Vector2(0.12, 0.12)
		2:
			# Cresce para cima do outro: peito aberto, braços para baixo e para fora.
			_torso(a, r, -5.0 + 9.0 * jab, 4.0 * sway, 2.0 * sway, -5.0 + 5.0 * jab, yaw)
			for s: int in [1, -1]:
				_hand(a, r, root, s, Vector3((0.235 + 0.03 * jab) * s, 0.545 + 0.055 * jab, 0.10 + 0.05 * jab), 46, 66)
			grip = Vector2(0.3 + 0.4 * jab, 0.3 + 0.4 * jab)
		_:
			var slam := pow(jab, 3.0)
			_torso(a, r, 8.0 + 3.0 * slam, 3.0 * sway, 0.0, -3.0 - 3.0 * slam, yaw)
			_hand(a, r, root, 1, Vector3(0.028, 0.655, 0.20), 78, 118)
			_hand(a, r, root, -1, Vector3(-0.03, 0.80 - 0.115 * slam, 0.205), 98 - 14 * slam, -30)
			grip = Vector2(0.1, 0.95)


## O punho sai de trás do ombro e chega em t = 0,42 s, com o quadril e o pé acompanhando.
func _punch(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var s := -1 if style == 0 else 1
	var wind := _pulse(time, 0.0, 0.22, 0.29, 0.42)
	var hit := _pulse(time, 0.29, 0.42, 0.47, 0.86)
	var off := Vector3.ZERO
	_torso(a, r, 4.0 - 5.0 * wind + 14.0 * hit, (-29.0 * wind + 31.0 * hit) * -s, 4.0 * hit * s, -3.0, yaw)
	var guard := Vector3(0.10 * s, 0.80, 0.13)
	_hand(a, r, root, s, guard.lerp(Vector3(0.20 * s, 0.815, -0.02), wind).lerp(Vector3(-0.015 * s, 0.895, 0.365), hit), 136 - 34 * hit, -20 + 60 * hit)
	_hand(a, r, root, -s, Vector3(-0.085 * s, 0.815, 0.15), 146, -12)
	if not seated:
		off.y = _bend(a, r, 13.0 + 9.0 * hit, 15.0 + 5.0 * wind)
		off.z = 0.10 * hit - 0.035 * wind
	grip = Vector2(0.98, 0.98)
	return off


## Levou no rosto: a cabeça gira antes do tronco, o pé de trás segura e a mão vai conferir o nariz.
func _hurt(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var s := 1.0 if style == 0 else -1.0
	var snap := _pulse(time, 0.0, 0.07, 0.13, 0.55)
	var body := _pulse(time, 0.03, 0.17, 0.27, 0.95)
	var check := _pulse(time, 0.4, 0.72, dur - 0.35, dur)
	var off := Vector3.ZERO
	_torso(a, r, -11.0 * body + 17.0 * check, 25.0 * body * s, 9.0 * body * s, 9.0 * check - 8.0 * snap, 46.0 * snap * s + yaw * (1.0 - snap) * 0.5)
	_hand(a, r, root, -1, Vector3(-0.21, 0.70 + 0.10 * body, 0.13).lerp(Vector3(-0.02, 0.872, 0.105), check), 112 + 48 * check, -44 * check)
	_hand(a, r, root, 1, Vector3(0.22, 0.69 + 0.07 * body, 0.12).lerp(Vector3(0.12, 0.70, 0.17), check), 104)
	if not seated:
		off.y = _bend(a, r, 11.0 + 14.0 * body, 15.0 + 10.0 * body)
		off.z = -0.13 * body
	grip = Vector2(0.45, 0.4)
	return off


## Quem segura passa os braços pela frente do outro; quem é segurado se debate e se inclina à frente.
func _grapple(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var k := _pulse(time, 0.0, 0.3, dur - 0.35, dur)
	var tug := sin(time * 8.7 + a._var * 3.0) * k
	var off := Vector3.ZERO
	if kind == "hold":
		_torso(a, r, -9.0 * k + 3.0 * tug, 6.0 * tug, 0.0, 9.0 * k, 17.0 * k)
		for s: int in [1, -1]:
			_hand(a, r, root, s, Vector3((0.07 + 0.02 * s) * s, 0.72 + 0.035 * s, 0.335 + 0.012 * tug), 88, -78, k)
		if not seated:
			off.y = _bend(a, r, 17.0 * k, 23.0 * k)
			off.z = -0.045 * k + 0.02 * tug
		grip = Vector2(0.6, 0.6)
		return off
	_torso(a, r, 17.0 * k + 5.0 * tug, 15.0 * tug, 4.0 * tug, -15.0 * k, yaw + 9.0 * tug)
	for s: int in [1, -1]:
		var flail := sin(time * 10.4 + s * 1.7)
		_hand(a, r, root, s, Vector3((0.17 + 0.035 * flail) * s, 0.62 + 0.11 * maxf(0.0, flail), 0.17 + 0.09 * flail), 86 + 26 * flail, 0.0, k)
	if not seated:
		var kick := maxf(0.0, sin(time * 5.1)) * k
		off.y = _bend(a, r, 12.0 * k, 16.0 * k)
		a._leg(r, 1, 12.0 + 21.0 * kick, 26.0 + 9.0 * kick, -7.0, 6.0)
		off.z = 0.06 * k
	grip = Vector2(0.85, 0.85)
	return off


## Perde o apoio, cai sentado, fica zonzo e se levanta com a mão no chão.
func _fall(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var t := time
	var up := smoothstep(dur - 1.55, dur - 0.35, t)
	var drop := smoothstep(0.20, 0.62, t) * (1.0 - up)
	var reel := _pulse(t, 0.0, 0.13, 0.25, 0.7)
	var bump := _pulse(t, 0.58, 0.66, 0.70, 0.95)
	var daze := _pulse(t, 0.9, 1.5, dur - 2.0, dur - 1.3)
	var hip := float(a.j.get("hip", a.H * 0.527))
	var off := Vector3(0.0, -(hip - 0.115) * drop + 0.02 * bump, -0.36 * smoothstep(0.1, 0.62, t) * (1.0 - up))
	_torso(a, r, -19.0 * reel - 21.0 * drop + 9.0 * bump + 27.0 * _pulse(t, dur - 1.6, dur - 1.1, dur - 0.7, dur), 7.0 * sin(t * 1.9) * daze, 6.0 * sin(t * 2.3) * daze, 19.0 * reel + 15.0 * daze, 12.0 * sin(t * 2.7) * daze)
	# Sentado no chão: um joelho dobrado, a outra perna quase esticada.
	a._leg(r, 1, lerpf(15.0 * reel, 121.0, drop), lerpf(24.0 * reel, 68.0, drop), lerpf(0.0, -14.0, drop), 11.0 * drop + 3.0)
	a._leg(r, -1, lerpf(26.0 * reel, 99.0, drop), lerpf(30.0 * reel, 22.0, drop), lerpf(0.0, -12.0, drop), 13.0 * drop + 3.0)
	var ground := (0.055 - off.y) / a.H
	for s: int in [1, -1]:
		var flail := Vector3(0.25 * s, 0.80, 0.14)
		var prop := Vector3(0.155 * s, ground, -0.13)
		var at := Vector3(0.14 * s, 0.56, 0.06).lerp(flail, reel).lerp(prop, drop)
		if s == -1:
			at = at.lerp(Vector3(-0.035, 0.90, 0.09), daze)          # esfrega a testa
		_hand(a, r, root + off, s, at, 70 + 60 * reel - 60 * drop * (1.0 - (daze if s == -1 else 0.0)) + (80.0 * daze if s == -1 else 0.0), 0.0, maxf(maxf(reel, drop), daze))
	grip = Vector2(0.15, 0.2)
	return off


func _jump(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	# Agacha, estica, voa com os joelhos recolhidos e amortece. style 1 = salto com giro de braços.
	var t := time
	var crouch := _pulse(t, 0.0, 0.17, 0.2, 0.3) + 0.75 * _pulse(t, 0.72, 0.80, 0.84, 1.08)
	var fly := clampf((t - 0.27) / 0.47, 0.0, 1.0)
	var air := 4.0 * fly * (1.0 - fly)
	var off := Vector3.ZERO
	if seated:
		off.y = 0.09 * air
	else:
		var tuck := 33.0 * air
		off.y = _bend(a, r, 40.0 * crouch + tuck, 40.0 * crouch + tuck * 0.6) * (1.0 if fly <= 0.0 or fly >= 1.0 else 0.0) + 0.52 * air
	_torso(a, r, 21.0 * crouch - 6.0 * air, 0.0, 0.0, -10.0 * air, 0.0)
	for s: int in [1, -1]:
		var p := Vector3(0.15 * s, 0.56, -0.06).lerp(Vector3(0.17 * s, 1.09, 0.05), maxf(air, smoothstep(0.2, 0.4, t) - smoothstep(0.62, 0.9, t)))
		_hand(a, r, root + off, s, p, 60.0 + 110.0 * air)
	grip = Vector2(0.9, 0.9) * air
	return off


func _dance(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var beat := time * TAU * (1.0 + 0.12 * style)
	var s1 := sin(beat)
	var c1 := cos(beat)
	var bounce := absf(s1)
	var off := Vector3.ZERO
	if not seated:
		var l := 13.0 + 13.0 * maxf(0.0, s1)
		var rr := 13.0 + 13.0 * maxf(0.0, -s1)
		match style:
			1:
				# disco: quadril para o lado e o dedo no alto
				off.y = _bend(a, r, l, rr)
				off.x = 0.055 * s1
				r[B.RAIZ] = (r[B.RAIZ] as Quaternion) * a.qz(-6.0 * s1)
			2:
				# passinho: joelhos cruzando no contratempo
				off.y = _bend(a, r, 19.0, 19.0)
				a._leg(r, 1, 19.0 + 23.0 * maxf(0.0, s1), 38.0 + 34.0 * maxf(0.0, s1), -19.0, 7.0 - 15.0 * maxf(0.0, s1))
				a._leg(r, -1, 19.0 + 23.0 * maxf(0.0, -s1), 38.0 + 34.0 * maxf(0.0, -s1), -19.0, 7.0 - 15.0 * maxf(0.0, -s1))
				off.y += 0.02 * bounce
			3:
				off.y = _bend(a, r, 9.0, 9.0)
			_:
				off.y = _bend(a, r, l, rr) + 0.012 * bounce
				off.x = 0.032 * s1
	match style:
		1:
			var up := 0.5 + 0.5 * signf(s1) * smoothstep(0.0, 0.35, absf(s1))
			_torso(a, r, 0.0, 20.0 * s1, 8.0 * s1, -8.0 * up, 18.0 * s1)
			_hand(a, r, root + off, -1, Vector3(-0.27, 1.10, 0.08).lerp(Vector3(0.13, 0.52, 0.19), 1.0 - up), 160 - 95 * (1.0 - up))
			_hand(a, r, root + off, 1, Vector3(0.155, 0.585, 0.02), 62, -90)
		2:
			_torso(a, r, 11.0, 15.0 * s1, 0.0, -7.0 + 6.0 * absf(c1), 0.0)
			for s: int in [1, -1]:
				_hand(a, r, root + off, s, Vector3((0.13 + 0.05 * c1) * s, 0.66 + 0.10 * s * s1, 0.18), 98)
		3:
			# robô: para em cada batida
			var q := floorf(beat / (PI * 0.5)) * PI * 0.5
			var k := smoothstep(0.0, 0.35, fposmod(beat, PI * 0.5) / (PI * 0.5))
			var now := lerpf(sin(q - PI * 0.5), sin(q), k)
			_torso(a, r, 0.0, 27.0 * now, 0.0, 0.0, -25.0 * now)
			_hand(a, r, root + off, 1, Vector3(0.17, 0.66 + 0.15 * now, 0.21), 90 + 45 * now)
			_hand(a, r, root + off, -1, Vector3(-0.17, 0.66 - 0.15 * now, 0.21), 90 - 45 * now)
		_:
			_torso(a, r, 6.0 * bounce, 20.0 * s1, 7.0 * s1, 6.0 * sin(2.0 * beat), 8.0 * s1)
			for s: int in [1, -1]:
				var up := 0.5 + 0.5 * s * s1
				_hand(a, r, root + off, s, Vector3((0.13 + 0.06 * absf(c1)) * s, 0.66 + 0.30 * up, 0.15), 88 + 68 * up)
	grip = Vector2(0.55, 0.55)
	return off


## O objeto sai da mão em t = 0,42 s (o mesmo número está em data/zoeira.json).
func _throw(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var wind := _pulse(time, 0.0, 0.26, 0.31, 0.44)
	var toss := _pulse(time, 0.30, 0.44, 0.56, 0.98)
	_torso(a, r, -11.0 * wind + 15.0 * toss, -31.0 * wind + 21.0 * toss, 0.0, -5.0 * toss, yaw)
	var palm := Vector3(-0.15, 0.66, 0.13).lerp(Vector3(-0.19, 0.955, -0.075), wind).lerp(Vector3(-0.055, 0.93, 0.30), toss)
	_hand(a, r, root, -1, palm, 92 + 66 * wind - 6 * toss, -14)
	_hand(a, r, root, 1, Vector3(0.13, 0.62 + 0.18 * wind, 0.12 + 0.11 * wind), 98 + 20 * wind)
	grip = Vector2(0.3, 0.55 if time < 0.42 else 0.05)
	if style == 1 and not seated and not walking:
		# por baixo, para a torta
		pass


func _contact(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var wind := _pulse(time, 0.0, 0.24, 0.29, 0.42)
	var hit := _pulse(time, 0.27, 0.42, 0.50, 0.95)
	var off := Vector3.ZERO
	match kind:
		"slap":
			_torso(a, r, 9.0 * hit, -27.0 * wind + 24.0 * hit, 0.0, 0.0, yaw)
			_hand(a, r, root, -1, Vector3(-0.15, 0.68, 0.13).lerp(Vector3(-0.29, 0.87, 0.06), wind).lerp(Vector3(0.045, 0.89, 0.33), hit), 120 + 18 * wind, -40)
			_hand(a, r, root, 1, Vector3(0.14, 0.62, 0.12), 92)
		"tap":
			var pats := absf(sin(clampf((time - 0.3) / 0.7, 0.0, 1.0) * PI * 2.0))
			_torso(a, r, 5.0, 11.0 * hit, 0.0, 0.0, yaw)
			_hand(a, r, root, -1, Vector3(-0.10, 0.80 + 0.045 * pats, 0.27), 112, -10, maxf(wind, _pulse(time, 0.1, 0.3, 1.1, 1.5)))
		"shove":
			_torso(a, r, -7.0 * wind + 19.0 * hit, 0.0, 0.0, -4.0, yaw)
			for s: int in [1, -1]:
				_hand(a, r, root, s, Vector3(0.085 * s, 0.75, 0.13 - 0.03 * wind + 0.22 * hit), 148)
			if not seated:
				off.y = _bend(a, r, 21.0 * hit, 9.0 * hit)
				off.z = 0.10 * hit
		"highfive":
			_torso(a, r, -4.0 * wind + 6.0 * hit, -12.0 * wind + 14.0 * hit, 0.0, -9.0, yaw)
			_hand(a, r, root, -1, Vector3(-0.16, 0.99, 0.05).lerp(Vector3(-0.07, 1.02, 0.23), hit), 164, 0.0, _pulse(time, 0.0, 0.2, 0.7, 1.15))
	return off
