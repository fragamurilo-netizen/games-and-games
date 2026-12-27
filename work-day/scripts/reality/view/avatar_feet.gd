extends RefCounted
## Pés que pisam. Roda depois da pose e decide onde cada pé encosta no chão de verdade: o pé apoiado fica preso ao
## ponto do mundo em que pisou, rola do calcanhar para a ponta e só sai dali num passo. Andando, quem manda no passo é
## o clipe, com o comprimento ajustado à velocidade; parado, virando ou sentando, o corpo dá um passo curto quando o pé
## ficou longe ou torto demais. Só no chão: dança, pulo, cama, água e exercício com pé no ar passam direto.
##
## Contas no referencial do esqueleto; `world` (nó do corpo) leva e traz do mundo. Pé: 0 esquerda, 1 direita.

const Bn = preload("res://scripts/actors/body/bones.gd")
## Poses em que o pé é da própria pose: aqui ninguém prende nada.
const FREE := ["dancar", "celebrar", "pular", "polichinelo", "correr_lugar", "esteira", "saco", "bicicleta", "treinar", "sentado_borda", "chutar", "galinha", "guitarra", "nadar", "boiar",
	"vomitar", "banana", "pedalar", "supino", "abdominal", "dormir", "deitado", "sol", "deitado_junto", "chao", "desmaio", "meditar", "ajoelhar", "flexao", "bananeira", "agachado", "consertar"]
const HIP := [Bn.COXA_E, Bn.COXA_D]
const TOE := [Bn.DEDOS_PE_E, Bn.DEDOS_PE_D]

enum { AIR, DOWN, STEP }

var state := [AIR, AIR]
var world := Transform3D.IDENTITY
var vel := Vector3.ZERO            # velocidade do nó no mundo (m/s)
var spin := 0.0                    # giro do nó (rad/s)
var step_len := 1.0                # quanto a passada do clipe estica ou encurta
var along := Vector3(0, 0, 1)      # para onde se anda, visto do corpo
var steps := 0                     # passos de ajuste dados (para teste)
var lifted := [0.0, 0.0]           # altura de cada pé agora (o som de passo pode usar)
var _on := false
var _pt := [Vector3.ZERO, Vector3.ZERO]          # onde o ponto de contato está preso (mundo)
var _ball := [false, false]        # preso pela ponta (true) ou pelo calcanhar
var _yaw := [0.0, 0.0]             # para onde o pé preso aponta (mundo)
var _off := [Vector3.ZERO, Vector3.ZERO]         # o que sobrou do lugar preso, some enquanto o pé está no ar (mundo)
var _offy := [0.0, 0.0]
var _from := [Vector3.ZERO, Vector3.ZERO]        # passo de ajuste: saída (mundo), giro, relógio e duração
var _from_yaw := [0.0, 0.0]
var _t := [0.0, 0.0]
var _dur := [0.3, 0.3]
var _lift := [0.05, 0.05]
var _sink := [0.0, 0.0]            # altura que falta para o pé assentar de vez
var _push := [0.0, 0.0]            # calcanhar que subiu a mais para a perna alcançar; volta ao soltar
var _loose := [false, false]       # acabou de sair do chão: não gruda de novo antes de subir
var _air := [1.0, 1.0]
var _still := 0.0
var _drop := 0.0
var _last := [Vector3.ZERO, Vector3.ZERO]        # tornozelo entregue no quadro passado (mundo)
var _last_yaw := [0.0, 0.0]
var _turn_side := 0
var _r_thigh := [Vector3.ZERO, Vector3.ZERO]
var _r_shin := [Vector3.ZERO, Vector3.ZERO]
var _r_ank := [Vector3.ZERO, Vector3.ZERO]
var _r_toe := [Vector3.ZERO, Vector3.ZERO]
var _fx := [-1.0, -1.0]            # dobra do joelho entregue, velocidade dela e a dobra pedida
var _fv := [0.0, 0.0]
var _ft := [0.0, 0.0]
var _loc := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _had := [false, false]
var _ankle := 0.07
var _toe_h := 0.02
var _H := 1.7


func setup(sk: Skeleton3D, j: Dictionary) -> void:
	for i in 2:
		_r_thigh[i] = sk.get_bone_rest(HIP[i]).origin
		_r_shin[i] = sk.get_bone_rest(HIP[i] + 1).origin
		_r_ank[i] = sk.get_bone_rest(HIP[i] + 2).origin
		_r_toe[i] = sk.get_bone_rest(TOE[i]).origin
	_ankle = float(j.get("ankle", 0.07))
	_toe_h = _ankle + (_r_toe[0] as Vector3).y
	_H = float(j.get("H", 1.72))


func reset() -> void:
	_on = false
	_drop = 0.0
	_fx = [-1.0, -1.0]
	_had = [false, false]


## Trocou de roupa: o corpo é outro, mas os pés continuam onde estavam.
func take(o: RefCounted) -> void:
	for k: String in ["state", "world", "vel", "spin", "step_len", "along", "_on", "_pt", "_ball", "_yaw", "_off", "_offy", "_from", "_from_yaw", "_t", "_dur", "_lift", "_sink", "_push", "_loose", "_still", "_drop", "_last", "_last_yaw", "_fx", "_fv", "_ft", "_loc", "_had"]:
		set(k, o.get(k))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Mexe nas pernas de `r` e devolve o quadril. `walk`: o clipe manda no passo (0..1). `base` é o descanso da raiz.
func apply(r: Array, root: Vector3, base: Vector3, pose: String, walk: float, dt: float) -> Vector3:
	if pose in FREE:
		if not _on:
			return root
		# saindo do chão firme: o que estava preso solta aos poucos
		if state[0] == AIR and state[1] == AIR and (_off[0] as Vector3).length() + (_off[1] as Vector3).length() < 0.004:
			reset()
			return root
	var inv := world.affine_inverse()
	var wyaw := atan2(world.basis.z.x, world.basis.z.z)
	var qr: Quaternion = r[Bn.RAIZ]
	var p0 := base + root
	var hip := [Vector3.ZERO, Vector3.ZERO]
	var knee := [Vector3.ZERO, Vector3.ZERO]
	var ank := [Vector3.ZERO, Vector3.ZERO]
	var q1 := [qr, qr]
	var q2 := [qr, qr]
	var q3 := [qr, qr]
	var want := [Vector3.ZERO, Vector3.ZERO]          # tornozelo pedido pela pose
	var high := [0.0, 0.0]                            # altura do ponto mais baixo do pé
	var ball := [false, false]
	var fy := [0.0, 0.0]                              # para onde o pé da pose aponta (mundo)
	var walking := walk > 0.5
	for i in 2:
		hip[i] = p0 + qr * (_r_thigh[i] as Vector3)
		q1[i] = qr * (r[HIP[i]] as Quaternion)
		knee[i] = hip[i] + (q1[i] as Quaternion) * (_r_shin[i] as Vector3)
		q2[i] = (q1[i] as Quaternion) * (r[HIP[i] + 1] as Quaternion)
		ank[i] = knee[i] + (q2[i] as Quaternion) * (_r_ank[i] as Vector3)
		q3[i] = (q2[i] as Quaternion) * (r[HIP[i] + 2] as Quaternion)
		var w: Vector3 = ank[i]
		if walk > 0.01:
			# a passada do clipe estica ou encurta e aponta para onde o corpo anda, mesmo de lado
			var z := w.z
			var go := along * (z * step_len)
			w = Vector3(lerpf(w.x, w.x + go.x, walk), w.y, lerpf(z, go.z, walk))
		want[i] = w
		var ty := w.y + ((q3[i] as Quaternion) * (_r_toe[i] as Vector3)).y - _toe_h
		var hy := w.y - _ankle
		ball[i] = ty <= hy + (0.002 if _ball[i] else 0.006)
		high[i] = minf(ty, hy)
		if high[i] < 0.0:
			w.y -= high[i]              # nada atravessa o piso
			want[i] = w
			high[i] = 0.0
		if walk > 0.01 and high[i] > 0.03:
			# o clipe levanta o pé feito marcha; passo curto levanta menos ainda
			want[i].y = w.y - (high[i] - 0.03) * (1.0 - lerpf(0.45, 0.72, clampf(step_len, 0.0, 1.25) / 1.25)) * walk
		# com a ponta quase a prumo quem diz o rumo é o peito do pé: só a ponta giraria feito bússola solta
		var f := (q3[i] as Quaternion) * Vector3(0, 0, 1)
		f += (q3[i] as Quaternion) * Vector3(0, maxf(0.0, -f.y), 0)
		fy[i] = wyaw + atan2(f.x, f.z)
	if not _on:
		_on = true
		_drop = 0.0
		for i in 2:
			state[i] = AIR
			_off[i] = Vector3.ZERO
			_offy[i] = 0.0
			_last[i] = world * (want[i] as Vector3)
			_last_yaw[i] = fy[i]
	_still = _still + dt if vel.length() < 0.06 and absf(spin) < 0.15 else 0.0
	var free := pose in FREE
	var out := [Vector3.ZERO, Vector3.ZERO]
	var ease_ := exp(-22.0 * dt)
	var foot := [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var gone := [0.0, 0.0]
	var twist := [0.0, 0.0]
	# longe do lugar: quanto cada pé apoiado se afastou do que a pose pede
	for i in 2:
		if state[i] == DOWN:
			var here := _ankle_of(i, q3[i], fy[i], inv)
			gone[i] = _flat(here - (want[i] as Vector3)).length()
			twist[i] = absf(angle_difference(_yaw[i], fy[i]))
			if gone[i] > 0.9:           # teletransporte ou pose que mudou de lugar sozinha
				state[i] = AIR
				_off[i] = Vector3.ZERO
				_offy[i] = 0.0
	for i in 2:
		var o := 1 - i
		var w: Vector3 = want[i]
		var ww := world * w
		if free and state[i] != AIR:
			state[i] = AIR
			_off[i] = _last[i] - ww
			_offy[i] = angle_difference(fy[i], _last_yaw[i])
		match int(state[i]):
			AIR:
				var k := exp(-(13.0 if walking else 9.0) * dt)
				_off[i] = Vector3(_off[i].x * k, _off[i].y * exp(-19.0 * dt), _off[i].z * k)
				_offy[i] *= k
				if high[i] > 0.035 or not walking:
					_loose[i] = false
				if not free and not _loose[i] and high[i] < 0.012 and dt > 0.0:
					if walking or (_off[i] as Vector3).length() < 0.03:
						_pin(i, ww + _off[i], _turned(q3[i], _offy[i]), fy[i] + _offy[i], ball[i])
						_sink[i] = maxf(0.0, _last[i].y - (world * _ankle_of(i, q3[i], fy[i], inv)).y)
					else:
						_begin(i, 0.22)
			DOWN:
				var limit := 0.17 if walking else 0.10
				var lone: bool = state[o] != STEP and (state[o] == DOWN or walking)
				if high[i] > (0.022 if walking else 0.028) or walking and _ball[i] and (_push[i] > 0.42 or gone[i] > 0.062 and (want[i] as Vector3).dot(along) < -0.2 and high[o] < 0.02):
					_loose[i] = true
					_free(i, ww, fy[i], q3[i])
				elif lone and (gone[i] > limit or twist[i] > (0.75 if walking else 0.42) or not walking and _still > 0.30 and (gone[i] > 0.035 or twist[i] > 0.16)) and not (i == 0 and _worse(1, gone, twist, limit)):
					_begin(i, clampf((0.24 if walking else 0.33) + 0.5 * gone[i] - 0.03 * absf(spin), 0.22, 0.48))
				elif gone[i] > 0.34:
					_begin(i, 0.20)
		var q: Quaternion = q3[i]
		match int(state[i]):
			DOWN:
				if ball[i] != _ball[i]:
					# rolou do calcanhar para a ponta (ou voltou): o ponto preso passa a ser o outro, sem o pé sair do lugar
					var a0 := world * _ankle_of(i, q, fy[i], inv)
					_pin(i, a0, _turned(q, _yaw[i] - fy[i]), _yaw[i], ball[i])
				_sink[i] *= ease_
				out[i] = _ankle_of(i, q, fy[i], inv) + Vector3(0, _sink[i], 0)
				foot[i] = _turned(q, angle_difference(fy[i], _yaw[i]))
				_off[i] = Vector3.ZERO
			STEP:
				_t[i] += dt / maxf(_dur[i], 0.05)
				var u: float = minf(_t[i], 1.0)
				# o pé vai para onde o corpo vai estar quando ele chegar
				var left: float = (1.0 - u) * _dur[i]
				var ahead := _flat(ww - world.origin).rotated(Vector3.UP, spin * left * 0.75) + _flat(world.origin) + _flat(vel) * left * 0.8
				var k := smoothstep(0.10, 0.94, u)
				var at := _flat(_from[i]).lerp(ahead, k)
				foot[i] = _turned(q, angle_difference(fy[i], _from_yaw[i] + angle_difference(_from_yaw[i], fy[i] + spin * left * 0.75) * k)) * Quaternion(Vector3.RIGHT, 0.30 * sin(TAU * smoothstep(0.0, 1.0, u)) * (1.0 - 0.45 * u))
				# altura contada da parte mais baixa do pé: a ponta não varre o chão
				var drag := maxf(0.0, _toe_h - _ankle - ((foot[i] as Quaternion) * (_r_toe[i] as Vector3)).y)
				var rise: float = maxf(_from[i].y - world.origin.y - _ankle - drag, 0.0) * (1.0 - smoothstep(0.0, 0.5, u)) + _lift[i] * pow(sin(PI * u), 1.4)
				at.y = world.origin.y + maxf(w.y, _ankle + drag + rise)
				var y: float = _from_yaw[i] + angle_difference(_from_yaw[i], fy[i] + spin * left * 0.75) * k
				out[i] = inv * at
				if u >= 1.0:
					_pin(i, at, foot[i], y, ball[i])
					_sink[i] = 0.0
				_off[i] = Vector3.ZERO
			_:
				_air[i] += dt
				# descolou: a ponta sobe logo em vez de varrer o piso
				var pop: float = 0.020 * smoothstep(0.0, 0.05, _air[i]) * (1.0 - smoothstep(0.12, 0.30, _air[i])) if walking else 0.0
				out[i] = inv * (ww + _off[i]) + Vector3(0, pop, 0)
				foot[i] = _turned(q, _offy[i])
		if state[i] != DOWN:
			var toe_y: float = ((foot[i] as Quaternion) * (_r_toe[i] as Vector3)).y
			out[i].y = maxf(out[i].y, maxf(_ankle, _toe_h - toe_y))
	# perna curta demais para o lugar preso: primeiro o calcanhar sobe e empurra; o que faltar, o quadril desce
	var need := 0.0
	for i in 2:
		var span := ((_r_shin[i] as Vector3).length() + (_r_ank[i] as Vector3).length()) * 0.9965
		if state[i] == DOWN and _ball[i] or _push[i] > 0.01:
			var toe := (foot[i] as Quaternion) * (_r_toe[i] as Vector3)
			var c: Vector3 = out[i] + toe
			var side := _flat((foot[i] as Quaternion) * Vector3.RIGHT).normalized()
			var p := 0.0
			if state[i] == DOWN:
				for n in 3:
					var more: float = (c - Quaternion(side, p) * toe - hip[i]).length() - span
					if absf(more) < 0.0008 or more < 0.0 and p <= 0.0:
						break
					p = clampf(p + more / (toe.length() * 0.85), 0.0, 0.70)
				if walking and (want[i] as Vector3).dot(along) < -0.12:
					p = maxf(p, minf(clampf((gone[i] - 0.015) * 6.5, 0.0, 0.40), float(_push[i]) + 4.5 * dt))      # o corpo já passou: o calcanhar descola e o joelho solta
				p = maxf(p, _push[i] * exp(-16.0 * dt))
			else:
				p = _push[i] * exp(-7.0 * dt)
			_push[i] = p
			if p > 0.0:
				foot[i] = Quaternion(side, p) * (foot[i] as Quaternion)
				out[i] = c - Quaternion(side, p) * toe
		var d: Vector3 = out[i] - hip[i]
		var over := d.length() - span
		if over > 0.0 and d.y < -0.2:
			need = maxf(need, over * d.length() / -d.y)
	need = minf(need, 0.06)
	_drop = need if need > _drop else lerpf(_drop, need, 1.0 - exp(-7.0 * dt))
	for i in 2:
		_leg(r, i, hip[i] - Vector3(0, _drop, 0), knee[i] - Vector3(0, _drop, 0), ank[i] - Vector3(0, _drop, 0), out[i], foot[i], qr, q1[i], q2[i], dt)
		_last[i] = world * (out[i] as Vector3)
		_last_yaw[i] = fy[i] + angle_difference(fy[i], _yaw[i]) if state[i] == DOWN else fy[i] + _offy[i]
		lifted[i] = (out[i] as Vector3).y - _ankle
	return root - Vector3(0, _drop, 0)


static func _turned(q: Quaternion, y: float) -> Quaternion:
	return Quaternion(Vector3.UP, y) * q


## O outro pé está pior: ele sai primeiro.
func _worse(o: int, gone: Array, twist: Array, limit: float) -> bool:
	return state[o] == DOWN and float(gone[o]) / limit + float(twist[o]) / 0.42 > float(gone[1 - o]) / limit + float(twist[1 - o]) / 0.42 + 0.05


func _pin(i: int, ankle_w: Vector3, q: Quaternion, yaw: float, ball: bool) -> void:
	state[i] = DOWN
	_ball[i] = ball
	_yaw[i] = yaw
	_pt[i] = ankle_w + (world.basis * (q * (_r_toe[i] as Vector3)) if ball else Vector3.ZERO)


## Tornozelo (no corpo) de um pé preso, com a inclinação que a pose pede agora e a ponta para onde pisou.
func _ankle_of(i: int, q: Quaternion, fy: float, inv: Transform3D) -> Vector3:
	var f := _turned(q, angle_difference(fy, _yaw[i]))
	var c := inv * (_pt[i] as Vector3)
	var toe := f * (_r_toe[i] as Vector3)
	var at := c - (toe if _ball[i] else Vector3.ZERO)
	at.y = _toe_h - toe.y if _ball[i] else _ankle
	return at


func _begin(i: int, dur: float) -> void:
	_from[i] = _last[i]
	_from_yaw[i] = _last_yaw[i]
	state[i] = STEP
	_t[i] = 0.0
	_dur[i] = dur
	_lift[i] = _H * (0.024 + 0.02 * minf(dur / 0.4, 1.0))
	steps += 1


func _free(i: int, ww: Vector3, fy: float, q: Quaternion) -> void:
	state[i] = AIR
	_air[i] = 0.0
	_offy[i] = angle_difference(fy, _yaw[i])
	var f := _turned(q, _offy[i])
	var toe := f * (_r_toe[i] as Vector3)
	var roll := toe - Quaternion(_flat(f * Vector3.RIGHT).normalized(), _push[i]) * toe
	_off[i] = _last[i] - world.basis * roll - ww


const KNEE_A := 400.0              # rad/s²: o mais depressa que um joelho muda de velocidade

## Joelho tem inércia: perto de esticar, um centímetro no pé vale vinte graus de joelho. Aqui a dobra acelera e freia
## em poucos quadros em vez de estalar num só. Devolve a distância quadril-tornozelo que o joelho permite agora.
func _hinge(i: int, d: float, a: float, b: float, dt: float) -> float:
	var want := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	if _fx[i] < 0.0 or dt <= 0.0 or dt > 0.05:
		_fx[i] = want
		_fv[i] = 0.0
		_ft[i] = want
		return d
	var tv: float = (want - _ft[i]) / dt
	var e: float = _ft[i] - _fx[i]
	var v: float = tv + signf(e) * minf(absf(e) / dt, sqrt(1.2 * KNEE_A * absf(e)))
	_ft[i] = want
	_fv[i] = move_toward(_fv[i], v, KNEE_A * dt)
	_fx[i] = clampf(_fx[i] + _fv[i] * dt, 0.0, 2.75)
	return sqrt(maxf(0.0, a * a + b * b + 2.0 * a * b * cos(_fx[i])))


## Leva o tornozelo ao alvo mexendo o mínimo: o joelho continua dobrando no plano em que a pose o deixou.
func _leg(r: Array, i: int, hip: Vector3, knee: Vector3, ank: Vector3, to: Vector3, foot: Quaternion, qr: Quaternion, q1: Quaternion, q2: Quaternion, dt: float) -> void:
	var a := (_r_shin[i] as Vector3).length()
	var b := (_r_ank[i] as Vector3).length()
	var ax := hip.direction_to(ank)
	# para onde o joelho dobra: o da pose; com a perna quase reta, a frente da coxa decide
	var front := (q1 * Vector3(0, 0, 1)).slide(ax)
	var bend := (knee - hip).slide(ax) + front * 0.05
	if bend.dot(front) < 0.0:
		bend = bend.slide(front.normalized()) + front * 0.05
	var nx := hip.direction_to(to)
	# perto de esticar, o joelho resiste: sem isto ele estala nos últimos milímetros
	var d := maxf(hip.distance_to(to), absf(a - b) + 0.05)
	var soft := (a + b) * 0.009
	var near := a + b - 0.0015 - soft
	if d > near:
		d = near + soft * (1.0 - exp(-(d - near) / soft))
	d = _hinge(i, d, a, b, dt)
	# a inércia do joelho não enterra o pé no piso
	var sole := maxf(_ankle, _toe_h - (foot * (_r_toe[i] as Vector3)).y) - 0.004
	if nx.y < -0.3 and hip.y + nx.y * d < minf(sole, to.y):
		d = clampf((hip.y - minf(sole, to.y)) / -nx.y, absf(a - b) + 0.05, d)
		_fx[i] = PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	bend = (Quaternion(ax, nx) * bend).slide(nx)
	bend = bend.normalized() if bend.length() > 0.0001 else Vector3(0, 0, 1).slide(nx).normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var kn := nx * x + bend * sqrt(maxf(0.0, a * a - x * x))
	var n1 := Quaternion((knee - hip).normalized(), kn.normalized()) * q1
	# joelho é dobradiça: a coxa gira no próprio eixo até a canela cair para trás, nunca de lado
	var ls := n1.inverse() * (nx * d - kn)
	var flat := Vector2(ls.x, ls.z).length() / maxf(b, 0.01)
	n1 = n1 * Quaternion(Vector3.UP, clampf(atan2(-ls.x, -ls.z), -1.1, 1.1) * smoothstep(0.12, 0.40, flat))
	var low := n1 * (r[HIP[i] + 1] as Quaternion)
	var n2 := Quaternion((low * (_r_ank[i] as Vector3)).normalized(), (nx * d - kn).normalized()) * low
	r[HIP[i]] = (qr.inverse() * n1).normalized()
	r[HIP[i] + 1] = (n1.inverse() * n2).normalized()
	# tornozelo: nada além de uns 600 graus por segundo
	var q := (n2.inverse() * foot).normalized()
	if dt > 0.0 and dt < 0.05 and _on and _had[i]:
		var turn := (_loc[i] as Quaternion).angle_to(q)
		if turn > 10.5 * dt:
			q = (_loc[i] as Quaternion).slerp(q, maxf(10.5 * dt / turn, 0.25)).normalized()
	_loc[i] = q
	_had[i] = true
	r[HIP[i] + 2] = q
