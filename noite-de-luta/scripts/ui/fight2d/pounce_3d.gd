extends RefCounted
## Quem nocauteou vai em cima de quem apagou: corre para o lado do peito dele, apoia o pé perto da cabeça, cai com um joelho ao lado
## das costelas, segura o corpo com uma mão e bate no rosto com a outra, com o tronco caindo atrás do punho, até o árbitro tirar.
## Devolve os mesmos pontos do corpo solto, que a fita da luta guarda e a reprise repete.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
## Onde a bacia fica: para o lado do peito, para a cabeça, e a altura dela com um joelho na lona (em U).
const SEAT := Vector3(1.95, 0.30, 1.92)
## Segundos que ele leva para levantar quando o árbitro o tira dali.
const RISE := 0.95
## Inclinação do tronco: entre os golpes, o quanto ergue para armar e o quanto cai atrás do punho.
const LEAN := Vector3(0.92, 0.30, 0.24)

var _on := false
var _from := PackedVector3Array()
var _begin := 0.0
var _side := 1.0
var _seat := Vector3.ZERO
var _look := Vector3.RIGHT
var _axis := Vector3.RIGHT
var _hits := 0
## O pé que planta perto da cabeça (0 direito, 1 esquerdo). O joelho do outro vai à lona.
var _post := 0
var _step := PackedVector3Array()
var _flat := [Vector3.ZERO, Vector3.ZERO]


func clear() -> void:
	_on = false
	_hits = 0


func busy() -> bool:
	return _on


## `plan`: {start, land, hits, end} no relógio do fim da luta; `t`: agora; `shown`: a última pose dele na tela; `goal`: a do palco;
## `foe`: quem está na lona. Vazio quando não é hora.
func over(plan: Dictionary, t: float, shown: PackedVector3Array, goal: PackedVector3Array, foe: PackedVector3Array, r: Rig2D, body: Human3D, u: float, dt: float, edge: float) -> Dictionary:
	if plan.is_empty() or foe.size() != LooseBody.COUNT or t < float(plan.start) or t > float(plan.end) + RISE:
		clear()
		return {}
	if not _on:
		if t > float(plan.end) or shown.size() != LooseBody.COUNT:
			return {}
		_on = true
		_hits = 0
		_from = shown.duplicate()
		_begin = t
		_place(foe, u, edge, 1.0)
		_post = 0 if Vector3.UP.cross(_look).dot(_axis) < 0.0 else 1
		_step = PackedVector3Array([_from[AN], _from[AN + 1]])
		for s in 2:
			var d := (_from[TO + s] - _from[AN + s]) * Vector3(1, 0, 1)
			_flat[s] = d.normalized() if d.length() > 0.01 else _look
	_place(foe, u, edge, 1.0 - exp(-dt * 5.0))
	var land := maxf(float(plan.land), _begin + 0.30)
	var span := land - _begin
	var s := clampf((t - _begin) / span, 0.0, 1.0)
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	var size := _sizes(goal)
	var was := LooseBody.pelvis_of(_from)
	var was_chest := LooseBody.chest_of(_from)
	# Os golpes: quanto arma, quanto cai e para que lado.
	var hits: PackedFloat32Array = plan.hits
	var load := 0.0
	var drop := 0.0
	var twist := 0.0
	for n in hits.size():
		var h := t - hits[n]
		var arm := 1.0 if n % 2 == 0 else -1.0
		var up := smoothstep(-0.34, -0.11, h) * (1.0 - smoothstep(-0.10, 0.0, h))
		var down := smoothstep(-0.09, 0.015, h) * (1.0 - smoothstep(0.05, 0.27, h))
		load = maxf(load, up)
		drop = maxf(drop, down)
		twist += _hand(arm) * (0.52 * down - 0.50 * up)
	# A bacia: corre por fora das pernas de quem caiu e só desce no fim.
	var go := s * s * (3.0 - 2.0 * s)
	var far := (_seat - _from[HIP]) * Vector3(1, 0, 1)
	var hip := _from[HIP].lerp(Vector3(_seat.x, 0.0, _seat.z), go)
	hip += _out() * sin(PI * go) * minf(0.9 * u, far.length() * 0.16)
	var tall := lerpf(_from[HIP].y, 3.35 * u, smoothstep(0.0, 0.5, s))
	hip.y = lerpf(tall, _seat.y, smoothstep(0.42, 1.0, s)) - 0.16 * u * sin(PI * clampf((s - 0.86) / 0.30, 0.0, 1.0))
	hip += _look * (0.24 * drop - 0.08 * load) * u + Vector3.UP * (0.10 * load - 0.20 * drop) * u
	# Para onde ele olha: corre de frente para o lugar e termina de frente para a cabeça.
	var run := far.normalized() if far.length() > 1.2 * u else _look
	var flat := was.x.slide(Vector3.UP).normalized() if was.x.slide(Vector3.UP).length() > 0.05 else run
	var face := _swing(_swing(flat, run, smoothstep(0.0, 0.34, s)), _look, smoothstep(0.34, 0.92, s))
	var right := face.cross(Vector3.UP)
	var first := asin(clampf((was_chest.y).dot(flat), -0.9, 0.9))
	var lean := lerpf(lerpf(first, 0.42, smoothstep(0.0, 0.4, s)), LEAN.x, smoothstep(0.55, 1.0, s)) - LEAN.y * load + LEAN.z * drop
	var up_p := Basis(right, -lean * 0.62) * Vector3.UP
	var up_c := Basis(right, -lean) * Vector3.UP
	var pelvis := Basis(up_p.cross(Basis(Vector3.UP, twist * 0.25) * right), up_p, Basis(Vector3.UP, twist * 0.25) * right).orthonormalized()
	var fore := Basis(up_c, twist) * up_c.cross(right)
	var chest := Basis(fore, up_c, fore.cross(up_c)).orthonormalized()
	_fill(out, hip, pelvis, chest, size, body, u)
	# Os pés: o de apoio pisa perto da cabeça, o outro passa e vira joelho na lona.
	var knees := [Vector3.ZERO, Vector3.ZERO]
	var long := far.length() > 3.6 * u
	var b := _post
	var a := 1 - _post
	var side_a := right if a == 0 else -right
	var spot := _seat * Vector3(1, 0, 1) + _axis * 1.55 * u + _out() * 0.10 * u
	_walk(out, b, _step[b], spot, smoothstep(0.36 if long else 0.08, 0.80 if long else 0.62, s), 0.55 * u, face, size, u)
	knees[b] = face * 1.0 + (right if b == 0 else -right) * 0.45 + Vector3.UP * 0.5
	var rest := _step[a]
	if long:
		var mid := rest.lerp(_seat * Vector3(1, 0, 1), 0.52) + _out() * 0.45 * u + side_a * 0.28 * u
		rest = rest.lerp(mid, smoothstep(0.02, 0.44, s)) + Vector3.UP * sin(PI * smoothstep(0.02, 0.44, s)) * 0.55 * u
	var knelt := smoothstep(0.60 if long else 0.48, 1.0, s)
	var thigh := size[2] as float
	var shin := size[3] as float
	# O joelho ao lado das costelas, a canela para trás, deitada na lona.
	var point := (_look * 0.55 - _axis * 0.62).normalized()
	var drop_k := maxf(0.0, out[HP + a].y - 0.27 * u)
	var ahead := sqrt(maxf(0.0, thigh * thigh - drop_k * drop_k)) * 0.96
	var knee := (out[HP + a] + point * ahead) * Vector3(1, 0, 1) + Vector3.UP * 0.27 * u
	var back := (-_look * 0.95 - _axis * 0.25).normalized()
	var ankle := knee + back * shin * 0.985 - Vector3.UP * 0.06 * u
	out[AN + a] = rest.lerp(ankle, knelt) + Vector3.UP * sin(PI * knelt) * 0.34 * u
	out[AN + a].y = maxf(out[AN + a].y, 0.17 * u)
	var toes := (face * (1.0 - knelt) + (back * 0.86 - Vector3.UP * 0.16) * knelt).normalized()
	toes = (toes - Vector3.UP * sin(PI * knelt) * 0.9).normalized()
	out[TO + a] = out[AN + a] + toes * float(size[4])
	out[TO + a].y = maxf(out[TO + a].y, 0.07 * u)
	knees[a] = (face + side_a * 0.25).lerp(point * 0.6 - Vector3.UP, knelt)
	# A cabeça procura o rosto de quem está embaixo.
	var eye := (foe[HEAD] - out[NECK]).normalized()
	eye = (was.x.lerp(eye, smoothstep(0.1, 0.5, s))).normalized()
	var neck_up := (up_c * 0.72 + Vector3.UP * 0.45 + eye * 0.30).normalized()
	out[HEAD] = out[NECK] + was_chest.y.lerp(neck_up, smoothstep(0.0, 0.4, s)).normalized() * float(size[5])
	var gaze := (foe[HEAD] - out[HEAD]).normalized()
	_arms(out, t, s, hits, foe, chest, face, right, size, u)
	var open := [0.0, 0.0]
	if hits.size() > 0:
		var next := _next(t, hits)
		open[_arm_of(next)] = 0.0
		open[1 - _arm_of(next)] = 0.55 * smoothstep(0.7, 1.0, s) * (1.0 - drop)
	# Sai da pose em que estava e, quando o árbitro o tira, volta para a do palco: primeiro o pé, depois o joelho.
	var enter := smoothstep(0.0, 0.26, t - _begin)
	if enter < 1.0:
		out = LooseBody.blend(_from, out, enter)
	_legs(out, size, knees, u)
	var gone := clampf((t - float(plan.end)) / RISE, 0.0, 1.0)
	if gone > 0.0:
		out = _leave(out, goal, gone, size, face, u)
		gaze = gaze.lerp(LooseBody.pelvis_of(goal).x, smoothstep(0.0, 0.6, gone)).normalized()
	var pel := LooseBody.pelvis_of(goal)
	var w := smoothstep(0.0, 1.0, gone)
	return {"points": out, "roll": 0.0, "gaze": gaze, "spine": [pelvis.y.lerp(pel.y, w).normalized(), chest.y.lerp(LooseBody.chest_of(goal).y, w).normalized()],
		"palms": Vector3(open[0], open[1], 1.0 - w), "touch": PackedVector3Array([Vector3.ZERO, Vector3.ZERO])}


## Quantos golpes chegaram desde a última conta: quem chama balança a cabeça de quem está embaixo.
func landed(plan: Dictionary, t: float) -> int:
	if not _on or plan.is_empty():
		return 0
	var n := 0
	for h: float in plan.hits:
		n += int(t >= h)
	var fresh := maxi(0, n - _hits)
	_hits = n
	return fresh


## Para onde o golpe empurra a cabeça de quem está embaixo.
func line() -> Vector3:
	return (_look * 0.8 - _out() * 0.5).normalized()


## Onde ele se ajoelha, para o palco, a câmera e o árbitro o acharem ali.
func seat() -> Vector3:
	return _seat


func _hand(arm: float) -> float:
	return arm if _post == 1 else -arm


## O braço do golpe `n`: o primeiro é o do joelho na lona, que tem o ombro livre.
func _arm_of(n: int) -> int:
	return 1 - _post if n % 2 == 0 else _post


static func _next(t: float, hits: PackedFloat32Array) -> int:
	for n in hits.size():
		if t < hits[n] + 0.10:
			return n
	return maxi(0, hits.size() - 1)


func _out() -> Vector3:
	return Vector3.UP.cross(_axis) * _side


## O lugar dele ao lado de quem caiu. Na primeira vez escolhe o lado; depois só acompanha o corpo que ainda assenta.
func _place(foe: PackedVector3Array, u: float, edge: float, w: float) -> void:
	var line := (foe[NECK] - foe[HIP]) * Vector3(1, 0, 1)
	if line.length() < 0.8 * u:
		line = (foe[HEAD] - foe[HIP]) * Vector3(1, 0, 1)
	if line.length() < 0.4 * u:
		line = (foe[HIP] - _from[HIP]) * Vector3(1, 0, 1)
	var axis := line.normalized()
	var mid := foe[NECK].lerp(foe[HIP], 0.34) * Vector3(1, 0, 1)
	if w >= 1.0:
		_axis = axis
		var out := Vector3.UP.cross(axis)
		var where := (_from[HIP] - mid).dot(out)
		# Quem vem dos pés prefere o lado de trás da cena: a câmera vê o rosto dos dois.
		_side = signf(where) if absf(where) > 1.8 * u else (1.0 if out.z < 0.0 else -1.0)
		if (mid + out * _side * 2.9 * u).length() > edge and (mid - out * _side * 2.9 * u).length() < edge:
			_side = -_side
	else:
		_axis = _swing(_axis, axis, w)
	var seat := mid + _out() * SEAT.x * u + _axis * SEAT.y * u + Vector3.UP * SEAT.z * u
	_seat = seat if w >= 1.0 else _seat.lerp(seat, w)
	var look := ((foe[HEAD] - _seat) * Vector3(1, 0, 1)).normalized()
	_look = look if w >= 1.0 else _swing(_look, look, w)


static func _swing(a: Vector3, b: Vector3, w: float) -> Vector3:
	return a.rotated(Vector3.UP, a.signed_angle_to(b, Vector3.UP) * w).normalized()


## [braço, antebraço, coxa, canela, pé, pescoço, tronco, meia bacia]
static func _sizes(g: PackedVector3Array) -> Array:
	return [g[SH].distance_to(g[EL]), g[EL].distance_to(g[WR]), g[HP].distance_to(g[KN]), g[KN].distance_to(g[AN]), g[AN].distance_to(g[TO]),
		g[NECK].distance_to(g[HEAD]), g[HIP].distance_to(g[NECK]), g[HP].distance_to(g[HP + 1]) * 0.5]


static func _fill(out: PackedVector3Array, hip: Vector3, pelvis: Basis, chest: Basis, size: Array, body: Human3D, u: float) -> void:
	out[HIP] = hip
	out[NECK] = hip + (pelvis.y * 0.42 + chest.y * 0.58).normalized() * float(size[6])
	for s in 2:
		out[HP + s] = hip + pelvis.z * float(size[7]) * (1.0 if s == 0 else -1.0)
		out[SH + s] = out[NECK] + chest * body.shoulder_offset(s, u)


## O pé `s` vai de onde estava até `to`, por cima da lona, e termina apontado para `face`.
func _walk(out: PackedVector3Array, s: int, from: Vector3, to: Vector3, w: float, high: float, face: Vector3, size: Array, u: float) -> void:
	var at := from.lerp(to, w)
	at.y = lerpf(from.y, 0.30 * u, w) + sin(PI * w) * high
	out[AN + s] = at
	var toe := _swing(_flat[s], face, w)
	var dip := asin(clampf(0.23 * u / float(size[4]), 0.0, 0.8)) + 0.55 * sin(PI * w) * (1.0 - w)
	out[TO + s] = at + (toe * cos(dip) - Vector3.UP * sin(dip)).normalized() * float(size[4])
	out[TO + s].y = maxf(out[TO + s].y, 0.07 * u)


## Os dois braços. O que bate sobe por fora com o cotovelo alto e desce no rosto; o outro segura o peito de quem está embaixo.
func _arms(out: PackedVector3Array, t: float, s: float, hits: PackedFloat32Array, foe: PackedVector3Array, chest: Basis, face: Vector3, right: Vector3, size: Array, u: float) -> void:
	var ready := smoothstep(0.55, 1.0, s)
	for k in 2:
		var away := right if k == 0 else -right
		var root := out[SH + k]
		# Correndo, as mãos vão na frente do peito.
		var carry := root + (chest.x * 1.05 - chest.y * 0.75 - away * 0.20) * u
		var hold := foe[NECK].lerp(foe[HIP], 0.26 if k == _post else 0.50) + Vector3.UP * 0.58 * u + _out() * 0.30 * u
		var spot := carry.lerp(hold, ready)
		var pole := away * 0.8 - Vector3.UP * 0.25 - face * 0.2
		for n in hits.size():
			if _arm_of(n) != k:
				continue
			var h := t - hits[n]
			if h < -0.36 or h > 0.34:
				continue
			var cock := root + (chest.y * 1.02 + away * 0.72 - chest.x * 0.30) * u
			var skin := foe[HEAD] + Vector3.UP * 0.50 * u + _out() * 0.16 * u
			var rise := smoothstep(-0.36, -0.12, h)
			var fall := clampf((h + 0.115) / 0.115, 0.0, 1.0)
			fall = fall * fall
			# A descida faz uma curva por fora, e a mão entra um dedo no alvo antes de soltar.
			var path := cock.lerp(skin, fall) + (away * 0.30 + chest.y * 0.20) * u * sin(PI * fall)
			path -= Vector3.UP * 0.10 * u * smoothstep(0.0, 0.03, h) * (1.0 - smoothstep(0.03, 0.10, h))
			var gone := smoothstep(0.045, 0.30, h)
			spot = spot.lerp(path, rise * (1.0 - gone))
			spot += (away * 0.35 - face * 0.25) * u * sin(PI * gone) * float(h > 0.0)
			pole = pole.lerp(away * 1.0 + Vector3.UP * 0.55 - face * 0.25, rise * (1.0 - gone))
		spot.y = maxf(spot.y, 0.20 * u)
		var arm := Motion.solve(root, root - Vector3.UP * u, spot, pole, float(size[0]), float(size[1]), 0.16, 1.0)
		out[EL + k] = arm[0]
		out[WR + k] = arm[1]


## Coxa e canela pelo quadril e pelo tornozelo. Se a perna não alcança, o calcanhar sobe e o quadril cede.
static func _legs(out: PackedVector3Array, size: Array, knees: Array, u: float) -> void:
	for s in 2:
		var reach := (float(size[2]) + float(size[3])) * 0.992
		var gap := out[HP + s].distance_to(out[AN + s]) - reach
		if gap > 0.0:
			var pull := out[HP + s].direction_to(out[AN + s]) * gap
			out[AN + s] -= pull * 0.5
			out[TO + s] -= pull * 0.5 * Vector3(1, 0, 1)
			for n: int in [HIP, NECK, HEAD, SH, SH + 1, EL, EL + 1, WR, WR + 1, HP, HP + 1]:
				out[n] += pull * 0.5
	for s in 2:
		var leg := Motion.solve(out[HP + s], out[HP + s] + (knees[s] as Vector3), out[AN + s], knees[s], float(size[2]), float(size[3]), 0.1, 1.0)
		out[KN + s] = leg[0]
		out[KN + s].y = maxf(out[KN + s].y, 0.22 * u)
		out[KN + s] = out[HP + s] + out[HP + s].direction_to(out[KN + s]) * float(size[2])
		var foot := out[TO + s] - out[AN + s]
		out[AN + s] = out[KN + s] + out[KN + s].direction_to(leg[1]) * float(size[3])
		out[TO + s] = out[AN + s] + foot.normalized() * float(size[4])
		out[TO + s].y = maxf(out[TO + s].y, 0.07 * u)


func _leave(out: PackedVector3Array, goal: PackedVector3Array, w: float, size: Array, face: Vector3, u: float) -> PackedVector3Array:
	var mix := LooseBody.blend(goal, out, 1.0 - smoothstep(0.0, 1.0, w))
	var a := 1 - _post
	var knees := [Vector3.ZERO, Vector3.ZERO]
	for s in 2:
		# O joelho da lona sobe primeiro e pisa; depois o outro pé acompanha.
		var k := smoothstep(0.05, 0.62, w) if s == a else smoothstep(0.26, 0.88, w)
		var far := out[AN + s].distance_to(goal[AN + s])
		mix[AN + s] = out[AN + s].lerp(goal[AN + s], k) + Vector3.UP * sin(PI * k) * minf(0.55 * u, far * 0.22)
		mix[TO + s] = mix[AN + s] + (out[TO + s] - out[AN + s]).lerp(goal[TO + s] - goal[AN + s], k).normalized() * float(size[4])
		mix[TO + s].y = maxf(mix[TO + s].y, 0.07 * u)
		var old := out[KN + s] - (out[HP + s] + out[AN + s]) * 0.5
		var new := goal[KN + s] - (goal[HP + s] + goal[AN + s]) * 0.5
		knees[s] = old.lerp(new, k) + face * 0.25 * u
	_legs(mix, size, knees, u)
	return mix
