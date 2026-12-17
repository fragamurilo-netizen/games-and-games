class_name HorseAnimator
extends RefCounted
## Animação procedural do cavalo (HorseBuilder). Cada andamento tem a ordem das patas de verdade:
## passo em quatro tempos (pé de trás, mão do mesmo lado), marcha picada (passo acelerado, sempre
## com apoio), trote em diagonais, galope em três tempos e corrida (galope rápido, quatro tempos,
## com tempo no ar). A fase anda com a velocidade (a pata não escorrega no chão), o corpo sobe e
## desce, a cabeça balança no ritmo. Fora do andar: parado (troca o peso, balança a cauda, mexe
## a orelha), pastando, empinando (sobre as patas de trás), saltando e caído de lado.

const HB = preload("res://scripts/actors/horse_builder.gd")

## [fase de cada pata (ED, DD, ET, DT), tempo de apoio, passada (m no molde), ângulo da passada]
const GAITS := {
	"passo": {"off": [0.25, 0.75, 0.0, 0.5], "duty": 0.64, "stride": 1.65, "amp": 20.0, "knee": 55.0, "bob": 0.012, "nod": 5.0, "pitch": 0.0},
	"marcha": {"off": [0.22, 0.72, 0.0, 0.5], "duty": 0.55, "stride": 2.3, "amp": 24.0, "knee": 70.0, "bob": 0.006, "nod": 3.0, "pitch": 0.0},
	"trote": {"off": [0.0, 0.5, 0.5, 0.0], "duty": 0.42, "stride": 2.6, "amp": 26.0, "knee": 85.0, "bob": 0.035, "nod": 2.0, "pitch": 0.0},
	"galope": {"off": [0.36, 0.58, 0.0, 0.36], "duty": 0.38, "stride": 3.4, "amp": 32.0, "knee": 95.0, "bob": 0.05, "nod": 9.0, "pitch": 4.0},
	"corrida": {"off": [0.52, 0.62, 0.0, 0.10], "duty": 0.28, "stride": 6.2, "amp": 42.0, "knee": 110.0, "bob": 0.06, "nod": 11.0, "pitch": 6.0},
}

var sk: Skeleton3D
var s := 1.0
var state := "parado"          # parado, andar, pastar, empinar, salto, caido
var gait := "passo"
var speed := 0.0               # m/s
var turn := 0.0                # rad/s (inclina o corpo e vira a cabeça na curva)
var t := 0.0
var state_t := 0.0
var _phase := 0.0
var _rest_root := Vector3.ZERO
var _cur: Array = []
var _cur_root := Vector3.ZERO
var _var := 0.0
var _ear_t := 0.0
var _ear := 0.0
var _shift := 0.0              # troca de peso parado (-1..1)
var _shift_t := 0.0
var ride_bob := 0.0            # quanto o lombo subiu neste quadro (para o cavaleiro acompanhar)
var ride_pitch := 0.0


func setup(skeleton: Skeleton3D, scale: float, seed_v: int) -> void:
	sk = skeleton
	s = scale
	_rest_root = sk.get_bone_rest(HB.RAIZ).origin
	_var = float(seed_v % 1000) / 1000.0
	t = _var * 13.0
	_cur.resize(HB.NAMES.size())
	for i in _cur.size():
		_cur[i] = Quaternion.IDENTITY


func set_state(st: String) -> void:
	if st != state:
		state = st
		state_t = 0.0


static func qx(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))


static func qy(deg: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(deg))


static func qz(deg: float) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(deg))


func _leg(r: Array, leg: int, swing: float, knee: float, fet: float) -> void:
	## swing > 0 leva a pata para a frente; knee > 0 dobra o joelho (mão) ou o jarrete (pé).
	var front := leg < 2
	r[HB.leg_bone(leg, 0)] = qx(-swing)
	r[HB.leg_bone(leg, 1)] = qx(knee if front else -knee * 0.8)
	r[HB.leg_bone(leg, 2)] = qx(fet)


func update(delta: float) -> void:
	t += delta
	state_t += delta
	var r: Array = []
	r.resize(HB.NAMES.size())
	for i in r.size():
		r[i] = Quaternion.IDENTITY
	var root := Vector3.ZERO
	var root_rot := Quaternion.IDENTITY
	var tail := sin(t * 1.3 + _var * 7.0) * 6.0
	var moving := state == "andar" and speed > 0.15
	ride_bob = 0.0
	ride_pitch = 0.0
	match state:
		"andar":
			if moving:
				var g: Dictionary = GAITS.get(gait, GAITS["passo"])
				_phase = fposmod(_phase + delta * speed / (float(g["stride"]) * s), 1.0)
				var duty := float(g["duty"])
				var amp := float(g["amp"]) * clampf(speed / (float(g["stride"]) * 1.1), 0.55, 1.1)
				var kn := float(g["knee"])
				for leg in 4:
					var ph := fposmod(_phase + float(g["off"][leg]), 1.0)
					var swing := 0.0
					var knee := 4.0
					var fet := -8.0
					if ph < duty:
						var u := ph / duty
						swing = lerpf(amp * 0.85, -amp, u)
						fet = lerpf(-8.0, -22.0, sin(u * PI))   # boleto cede no apoio
					else:
						var u := (ph - duty) / (1.0 - duty)
						swing = lerpf(-amp, amp * 0.85, smoothstep(0.0, 1.0, u))
						knee = kn * sin(u * PI) * (1.0 if leg < 2 else 0.85)
						fet = 50.0 * sin(u * PI * 0.9)
					_leg(r, leg, swing, knee, fet)
				var a := _phase * TAU
				var bob: float = float(g["bob"]) * s
				if gait == "passo" or gait == "marcha" or gait == "trote":
					root.y = -bob * absf(cos(a))
				else:
					root.y = bob * sin(a)
				ride_bob = root.y
				var pitch: float = float(g["pitch"]) * sin(a + 0.6)
				ride_pitch = pitch
				root_rot = qx(pitch) * qz(clampf(-turn * speed * 2.2, -9.0, 9.0))
				var nod := float(g["nod"]) * sin(a * (2.0 if gait == "passo" or gait == "marcha" else 1.0))
				var neck_up := 0.0
				if gait == "corrida":
					neck_up = 16.0     # estica o pescoço na corrida
				elif gait == "galope":
					neck_up = 6.0
				r[HB.PESCOCO] = qx(nod + neck_up) * qy(clampf(turn * 18.0, -20.0, 20.0))
				r[HB.CABECA] = qx(-nod * 0.4 - neck_up * 0.4)
				tail = sin(a) * 6.0 + (-30.0 if gait == "corrida" or gait == "galope" else 0.0)
			else:
				_stand(r, delta)
		"pastar":
			_stand(r, delta)
			var chew := sin(t * 5.5) * 2.0
			r[HB.PESCOCO] = qx(84.0 + 4.0 * sin(t * 0.3 + _var)) * qy(8.0 * sin(t * 0.23))
			r[HB.CABECA] = qx(38.0 + chew)
			_leg(r, LF, 12.0, 6.0, -10.0)
			_leg(r, RF, -6.0, 4.0, -8.0)
		"empinar":
			# sobe sobre os pés de trás, mãos dobradas, e desce
			var k := sin(clampf(state_t / 1.4, 0.0, 1.0) * PI)
			var ang := 48.0 * k
			root_rot = qx(-ang)
			var hoof := Vector3(0, -1.12, -0.70) * s
			root = hoof - root_rot * hoof
			for leg in [LH, RH]:
				_leg(r, leg, -ang + 8.0 * k, 25.0 * k, -10.0)
			for leg in [LF, RF]:
				_leg(r, leg, 50.0 * k, 110.0 * k + sin(t * 9.0 + float(leg)) * 15.0 * k, 40.0 * k)
			r[HB.PESCOCO] = qx(-18.0 * k)
			r[HB.CABECA] = qx(10.0 * k)
			tail = -25.0 * k
		"salto":
			var u := clampf(state_t / 0.85, 0.0, 1.0)
			var k := sin(u * PI)
			root_rot = qx(lerpf(-14.0, 12.0, u) * k)
			for leg in [LF, RF]:
				_leg(r, leg, 35.0 * k, 120.0 * k, 50.0 * k)
			for leg in [LH, RH]:
				_leg(r, leg, -25.0 * k, 90.0 * k, 30.0 * k)
			r[HB.PESCOCO] = qx(-10.0 * k)
			tail = -35.0 * k
		"caido":
			for leg in 4:
				_leg(r, leg, 18.0 if leg < 2 else -12.0, 25.0, 10.0)
			r[HB.PESCOCO] = qx(30.0)
			r[HB.CABECA] = qx(10.0)
			tail = 0.0
		_:
			_stand(r, delta)
	r[HB.CAUDA] = qx(-18.0 + tail * 0.4) * qz(sin(t * 0.9 + _var * 3.0) * 7.0 if not moving else 0.0)
	r[HB.CAUDA2] = qx(tail * 0.4 + 8.0) * qz(sin(t * 1.4 + 1.0) * 10.0 if not moving else 0.0)
	# orelhas e cabeça: de vez em quando vira a cabeça para olhar algo
	if state == "parado" or state == "andar" and not moving:
		_ear_t -= delta
		if _ear_t <= 0.0:
			_ear_t = 2.5 + fposmod(t * 3.7, 4.0)
			_ear = sin(t * 11.0) * 18.0
		r[HB.PESCOCO] = (r[HB.PESCOCO] as Quaternion) * qy(_ear * 0.6)
		r[HB.CABECA] = (r[HB.CABECA] as Quaternion) * qy(_ear * 0.4)
	# suaviza a troca entre andamentos e estados
	var k_blend := clampf(delta * (14.0 if moving else 6.0), 0.0, 1.0)
	for i in r.size():
		_cur[i] = (_cur[i] as Quaternion).slerp(r[i], k_blend)
		sk.set_bone_pose_rotation(i, _cur[i])
	_cur_root = _cur_root.lerp(root, k_blend)
	_root_rot = _root_rot.slerp(root_rot, k_blend)
	sk.set_bone_pose_rotation(HB.RAIZ, _root_rot * (_cur[HB.RAIZ] as Quaternion))
	sk.set_bone_pose_position(HB.RAIZ, _rest_root + _cur_root)


const LF := HB.LF
const RF := HB.RF
const LH := HB.LH
const RH := HB.RH
var _root_rot := Quaternion.IDENTITY


func _stand(r: Array, delta: float) -> void:
	## Parado: apoia num pé de trás e descansa o outro (pinça), troca de vez em quando.
	_shift_t -= delta
	if _shift_t <= 0.0:
		_shift_t = 6.0 + fposmod(t * 2.3 + _var * 9.0, 8.0)
		_shift = -_shift if _shift != 0.0 else 1.0
	var rest_leg := LH if _shift > 0.0 else RH
	for leg in 4:
		_leg(r, leg, 0.0, 2.0, -6.0)
	_leg(r, rest_leg, 4.0, 22.0, 30.0)
	var br := sin(t * 1.1 + _var * 5.0)
	r[HB.PESCOCO] = qx(12.0 + br * 1.5)
	r[HB.CABECA] = qx(6.0)
