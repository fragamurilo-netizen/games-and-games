extends RefCounted
## Luta de chão em volume. A transmissão diz a posição, quem está por cima e o lance; daqui saem os dois
## corpos encaixados (`mat_positions.gd`), que trocam de postura e de pegada o tempo todo, se empurram,
## respiram e batem com o peso do tronco. Finalização, queda e levantada seguem os caminhos delas:
## a passagem entre um e outro é misturada em `over`.
## Só mexe na malha mostrada. Devolve os pontos do corpo solto, que a gravação guarda e a reprise repete.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Positions := preload("res://scripts/ui/fight2d/mat_positions.gd")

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
## Nestes lances quem manda é a cena da finalização, a queda ou a levantada.
const YIELD: Array[String] = ["fin", "escapa", "aperta", "pega_pescoco", "levanta", "kd", "fim", "solta"]
const LANDING: Array[String] = ["queda", "puxa_guarda", "mat_return"]
const SHIFTS: Array[String] = ["passa", "raspa", "repoe"]


## Um corpo no espaço: tronco, cabeça e o que cada mão e cada pé procura.
class Stance extends RefCounted:
	var hip := Vector3.ZERO
	var pel := Quaternion.IDENTITY
	var che := Quaternion.IDENTITY
	var head := Quaternion.IDENTITY
	var hand := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var elbow := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var foot := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var knee := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var toe := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var open := PackedFloat32Array([0.4, 0.4])

	## A bacia sai primeiro, o peito vem junto, e mãos e pés trocam um de cada vez.
	func toward(to: Stance, u: float, unit: float) -> Stance:
		var out := Stance.new()
		var w := smoothstep(0.0, 1.0, u)
		out.hip = hip.lerp(to.hip, w)
		out.pel = pel.slerp(to.pel, w)
		out.che = che.slerp(to.che, smoothstep(0.04, 1.0, u))
		out.head = head.slerp(to.head, smoothstep(0.0, 0.8, u))
		for s in 2:
			var late := 0.16 * float(s)
			var h := smoothstep(0.04 + late, 0.76 + late, u)
			var gap := hand[s].distance_to(to.hand[s])
			out.hand[s] = hand[s].lerp(to.hand[s], h) + Vector3.UP * sin(PI * h) * minf(0.30 * unit, gap * 0.22)
			out.elbow[s] = elbow[s].lerp(to.elbow[s], h)
			out.open[s] = lerpf(open[s], to.open[s], h) + 0.35 * sin(PI * h) * clampf(gap / unit, 0.0, 1.0)
			late = 0.18 * float(1 - s)
			var f := smoothstep(0.02 + late, 0.74 + late, u)
			var stride := foot[s].distance_to(to.foot[s])
			out.foot[s] = foot[s].lerp(to.foot[s], f) + Vector3.UP * sin(PI * f) * minf(0.35 * unit, stride * 0.16)
			out.knee[s] = knee[s].lerp(to.knee[s], f)
			out.toe[s] = toe[s].lerp(to.toe[s], f)
		return out


## Medidas de cada um: tronco, pescoço, braço, antebraço, coxa, canela, meia bacia e ombro.
class Build extends RefCounted:
	var u := 1.0
	var trunk := 2.35
	var stalk := 0.64
	var arm := PackedFloat32Array([1.45, 1.30])
	var leg := PackedFloat32Array([1.73, 1.77])
	var hips := 0.48
	var shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## Quanto a pose em volume vale agora (0 a 1) e os pontos de cada um.
var weight := 0.0
var live := false
var shown: Array = [PackedVector3Array(), PackedVector3Array()]
var gaze: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
var spine: Array = [[Vector3.UP, Vector3.UP], [Vector3.UP, Vector3.UP]]
var open: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## Só para conferir uma postura de cada vez (`tools/mat_sheet.gd`).
var pinned := -1

var _build: Array[Build] = [Build.new(), Build.new()]
var _now: Array = [null, null]
var _from: Array = [null, null]
var _g := ""
var _top := 0
var _pick := 0
var _u := 1.0
var _span := 0.7
var _hold := 1.0
var _clock := -1.0
var _beat := 0
var _act_n := -1
var _yaw := 0.0
var _at := Vector3.ZERO
var _flat := Vector3.ZERO
var _flat_yaw := 0.0
var _flip := false
var _salt := 0


func clear() -> void:
	weight = 0.0
	live = false
	_g = ""
	_now = [null, null]
	_from = [null, null]


## Acerta os dois corpos deste quadro. `figs` são os atletas da vista.
func step(brain: FightStage2D, figs: Array) -> void:
	var state := brain.st
	var act := brain._act
	var type := String(act.get("type", ""))
	var p := float(act.get("p", 0.0))
	var t := brain._time
	var dt := clampf(t - _clock, 0.0, 0.1) if _clock >= 0.0 else 0.0
	_clock = t
	var ground := String(state.get("pos", "solto")) == "chao" and int(state.get("top", -1)) in [0, 1]
	var want := ground and not brain._ended and not brain._between and type not in YIELD and not brain.boxing
	if type in LANDING and p < 0.74:
		want = false
	if AppSettings.reduce_motion or brain.boxing or (not ground and weight <= 0.0):
		clear()
		return
	if ground:
		_flat = Vector3(brain._ground_x0(state), 0.0, 0.0)
		_flat_yaw = PI if brain._ground_e(state) > 0.0 else 0.0
	for i in 2:
		_measure(i, figs[i])
	if want and (_g == "" or weight <= 0.0 and not live):
		_begin(brain, state)
	if want or weight > 0.0:
		_change(brain, state, type, act)
		_drift(dt, type)
		_solve(brain, act, type, p, t, dt)
	live = want
	weight = move_toward(weight, 1.0 if want else 0.0, dt / (0.42 if want else 0.36 + 0.2 * absf(_twist())))
	if weight <= 0.0 and not ground:
		clear()


## A pose da transmissão já no lugar e na direção em que os dois estão na lona, misturada com a do chão.
func over(i: int, goal: PackedVector3Array) -> PackedVector3Array:
	if _g == "":
		return goal
	var body := goal
	var turn := _twist()
	if absf(turn) > 0.001 or _flat.distance_squared_to(_at) > 0.0001:
		# Fora do chão o desvio some junto com a pose.
		var k := 1.0 if live or _keeps else smoothstep(0.0, 1.0, weight)
		var spin := Basis(Vector3.UP, turn * k)
		var shift := (_at - _flat) * k
		body = goal.duplicate()
		for n in body.size():
			body[n] = _flat + shift + spin * (goal[n] - _flat)
	if weight <= 0.0 or (shown[i] as PackedVector3Array).is_empty():
		return body
	return LooseBody.blend(body, shown[i], smoothstep(0.0, 1.0, weight))


var _keeps := false


func _twist() -> float:
	return wrapf(_yaw - _flat_yaw, -PI, PI)


func _measure(i: int, fig: Dictionary) -> void:
	var r: Rig2D = fig.rig
	var body: Human3D = fig.body
	var b := _build[i]
	b.u = float(r.joints(0.0, 0.0, 1.0).U)
	b.trunk = r.torso_length * b.u
	b.stalk = 0.65 * b.u
	b.arm = PackedFloat32Array([r.upper_arm * r.reach_k * b.u, r.forearm * r.reach_k * b.u])
	b.leg = PackedFloat32Array([r.thigh_length * b.u, r.shin_length * b.u])
	b.hips = body.hw
	b.shoulder = [body.shoulder_offset(0, b.u), body.shoulder_offset(1, b.u)]


func _begin(brain: FightStage2D, state: Dictionary) -> void:
	_g = String(state.g)
	_top = clampi(int(state.top), 0, 1)
	_yaw = _flat_yaw
	_at = _flat
	_salt = brain._act_n
	# Quem está de lado fica quase sempre do outro lado do corpo, com o rosto para a câmera.
	_flip = (cos(_yaw) < 0.0) != (brain._hash01(_salt, 5) < 0.2)
	_pick = _choose(brain, 0)
	_u = 1.0
	_hold = 0.9
	_now = [null, null]
	_act_n = brain._act_n


## Troca de posição, de postura ou de quem manda.
func _change(brain: FightStage2D, state: Dictionary, type: String, act: Dictionary) -> void:
	var g := String(state.get("g", ""))
	var fresh := brain._act_n != _act_n
	if String(state.get("pos", "")) == "chao" and (g != _g or int(state.top) != _top) and Positions.V.has(g):
		var swapped := int(state.top) != _top
		_g = g
		_top = clampi(int(state.top), 0, 1)
		if swapped and _now[1 - _top] != null:
			# Quem estava por cima agora está deitado: o quadro do par passa para o quadril dele.
			_at = (_now[1 - _top] as Stance).hip * Vector3(1, 0, 1)
		var wait := float(act.get("dur", 0.75)) / maxf(brain.time_scale, 0.2) * 0.96 if type in SHIFTS else 0.7
		_go(0 if type in SHIFTS else _choose(brain, 0), clampf(wait, 0.45, 1.5), brain)
	elif fresh and type == "gnp" and int(act.get("side", -1)) == _top:
		var ready := _striking()
		if ready != _pick:
			_go(ready, 0.42, brain)
		_hold = maxf(_hold, 0.9)
	elif fresh and type == "disputa":
		var who := 1 if int(act.get("side", -1)) == _top else -1
		_go(_choose(brain, who), 0.55, brain)
	elif _u >= 1.0 and _hold <= 0.0 and type in ["", "pausa", "estudo", "move"]:
		var edge := brain._pin_edge
		var who := 1 if brain._hash01(_beat, 71) < 0.5 + 0.32 * edge else -1
		var tired := _tired(brain, _top if who == 1 else 1 - _top)
		_go(_choose(brain, who), lerpf(0.62, 1.0, brain._hash01(_beat, 23)) * (1.0 + 0.5 * tired), brain)
	_act_n = brain._act_n


func _tired(brain: FightStage2D, i: int) -> float:
	return clampf(1.0 - float(brain.stamina[i]), 0.0, 1.0)


func _go(pick: int, span: float, brain: FightStage2D) -> void:
	_beat += 1
	_pick = pick
	if _now[0] != null:
		_from = _now.duplicate()
		_u = 0.0
	_span = span
	_hold = lerpf(0.5, 1.9, brain._hash01(_beat + _salt, 37)) * (1.0 + 0.6 * _tired(brain, _top))


func _striking() -> int:
	var list: Array = Positions.V[_g]
	if pinned >= 0:
		return pinned % list.size()
	for n in list.size():
		if bool((list[n] as Dictionary).get("hit", false)):
			return n
	return 0


## Uma postura diferente da atual. `who` é quem toma a iniciativa: 1 por cima, -1 por baixo.
func _choose(brain: FightStage2D, who: int) -> int:
	var list: Array = Positions.V[_g]
	if pinned >= 0:
		return pinned % list.size()
	var able: Array[int] = []
	for n in list.size():
		var by := int((list[n] as Dictionary).get("by", 0))
		if n != _pick and (who == 0 or by == 0 or by == who):
			able.append(n)
	if able.is_empty():
		for n in list.size():
			if n != _pick:
				able.append(n)
	return able[int(brain._hash01(_beat + _salt, 13) * able.size()) % able.size()] if not able.is_empty() else 0


## O par gira e desliza devagar na lona e volta, sem pressa, para onde a transmissão o espera.
func _drift(dt: float, type: String) -> void:
	_u = minf(1.0, _u + dt / _span)
	if _u >= 1.0:
		_hold -= dt
	var rate := 0.9 if type in SHIFTS else (0.45 if _u < 1.0 else 0.10)
	_yaw = _yaw - clampf(_twist(), -rate * dt, rate * dt)
	_at = _at.move_toward(_flat, dt * (1.6 if _u < 1.0 else 0.5))


static func _wave(t: float, seed_v: float) -> float:
	return 0.55 * sin(t * 1.9 + seed_v) + 0.30 * sin(t * 3.37 + seed_v * 2.3) + 0.15 * sin(t * 6.1 + seed_v * 4.1)


## Empurrão curto de quem tenta sair ou segurar: sobe depressa e cede.
static func _shove(t: float, period: float, seed_v: float) -> float:
	var c := t / period + seed_v
	var k := floorf(c)
	var u := (c - k) * period
	var luck := fposmod(sin(k * 12.99 + seed_v * 78.2) * 43758.5453, 1.0)
	return smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.22, 0.75, u)) * (0.45 + 0.55 * luck) if luck > 0.25 else 0.0


func _solve(brain: FightStage2D, act: Dictionary, type: String, p: float, t: float, _dt: float) -> void:
	var list: Array = Positions.V[_g]
	var sheet: Dictionary = list[_pick % list.size()]
	var nudge := _struggle(brain, t)
	var blow := _blow(brain, act, type, p)
	var aim := _place(sheet, nudge)
	var bodies: Array = [aim[0], aim[1]]
	if _u < 1.0 and _from[0] != null:
		for i in 2:
			bodies[i] = (_from[i] as Stance).toward(aim[i], _u, _build[i].u)
	_now = [bodies[0], bodies[1]]
	if not blow.is_empty():
		bodies = _strike(blow, bodies)
	for i in 2:
		var pts := _bones(i, bodies[i], blow if int(blow.get("side", -1)) == i else {})
		shown[i] = pts
		var b: Stance = bodies[i]
		gaze[i] = Basis(b.head).x
		spine[i] = [Basis(b.pel).y, Basis(b.che).y]
		open[i] = Vector2(b.open[0], b.open[1])


## O que nunca para: respiração, peso que muda de lado e empurrões. [deslocamento do quadril, giro do peito, giro da cabeça].
func _struggle(brain: FightStage2D, t: float) -> Array:
	var out := [[Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]]
	var bot := 1 - _top
	var edge := brain._pin_edge
	for i in 2:
		var u := _build[i].u
		var s := 2.1 * float(i) + 0.7
		var fresh := 1.0 - 0.45 * _tired(brain, i)
		var winded := float((brain.rigs[i] as Rig2D).winded)
		var heave := (0.014 + 0.028 * winded) * sin(float(brain._rhythm_phase[i]) * (2.6 + winded * 1.3))
		var hip := Vector3(_wave(t, s), 0.35 * _wave(t * 0.8, s + 5.0), _wave(t * 0.9, s + 9.0)) * 0.055 * u * fresh
		var chest := Vector3(_wave(t * 0.9, s + 3.0), _wave(t * 0.7, s + 6.0), _wave(t, s + 8.0)) * 0.055 * fresh
		chest.z += heave * 1.6
		var head := Vector3(_wave(t * 1.1, s + 1.0), _wave(t * 0.8, s + 2.0), _wave(t * 1.2, s + 4.0)) * 0.10
		out[i] = [hip, chest, head]
	# Por baixo ele empurra o quadril; por cima o outro acompanha e devolve o peso.
	var push := _shove(t, 2.3, 0.37 + 0.11 * float(_salt % 7)) * (1.0 - 0.5 * _tired(brain, bot)) * (1.0 - 0.4 * maxf(0.0, edge))
	var press := _shove(t, 2.9, 0.81) * (1.0 - 0.5 * _tired(brain, _top)) * (1.0 + 0.4 * maxf(0.0, edge))
	var side := 1.0 if fposmod(floorf(t / 2.3), 2.0) < 1.0 else -1.0
	var u := _build[bot].u
	out[bot][0] += Vector3(-0.05, 0.16, 0.12 * side) * push * u
	out[bot][1] += Vector3(0.14 * side, 0.0, 0.06) * push
	out[_top][0] += Vector3(0.02, 0.13, 0.07 * side) * push * u + Vector3(0.07, -0.05, 0.0) * press * u
	out[_top][1] += Vector3(0.05 * side, 0.03 * side, -0.05) * push + Vector3(0.0, 0.0, -0.07) * press
	out[_top][2] += Vector3(0.0, 0.0, -0.10) * press
	return out


## Põe os dois corpos da ficha no mundo, com as pegadas resolvidas no corpo do outro.
func _place(sheet: Dictionary, nudge: Array) -> Array:
	var turn := Basis(Vector3.UP, _yaw)
	var z := -1.0 if _flip else 1.0
	var k := (_build[0].u + _build[1].u) * 0.5
	var out: Array = [Stance.new(), Stance.new()]
	var pts: Array = [PackedVector3Array(), PackedVector3Array()]
	var specs: Array = [{}, {}]
	specs[_top] = sheet.T
	specs[1 - _top] = sheet.B
	var way := func(v: Vector3) -> Vector3: return turn * Vector3(v.x, v.y, v.z * z)
	for i in 2:
		var spec: Dictionary = specs[i]
		var b: Stance = out[i]
		var n: Array = nudge[i]
		b.hip = _at + way.call((spec.hip as Vector3) * k) + turn * (n[0] as Vector3)
		b.hip.y = maxf(b.hip.y, LooseBody.RADIUS[HIP] * k)
		var pel := _frame(way.call(spec.pel[0]), way.call(spec.pel[1]))
		var che := _frame(way.call(spec.che[0]), way.call(spec.che[1]))
		var sway := n[1] as Vector3
		che = Basis(che.y, sway.x) * Basis(che.x, sway.y) * Basis(che.z, sway.z) * che
		pel = Basis(pel.y, sway.x * 0.5) * Basis(pel.z, sway.z * 0.4) * pel
		b.pel = pel.get_rotation_quaternion()
		b.che = che.get_rotation_quaternion()
		b.head = _frame(che.x, way.call(spec.head)).get_rotation_quaternion()
		pts[i] = PackedVector3Array()
		(pts[i] as PackedVector3Array).resize(LooseBody.COUNT)
		pts[i] = _trunk(i, b)
	for i in 2:
		# O olhar procura o rosto do outro, menos quando a cabeça está colada no corpo dele.
		var spec: Dictionary = specs[i]
		var b: Stance = out[i]
		var sway := nudge[i][2] as Vector3
		var crown := Basis(b.head).y
		var look: Vector3 = way.call(spec.look) if spec.has("look") else (pts[1 - i][HEAD] - pts[i][HEAD]).normalized()
		look = (look + way.call(spec.che[0]) * 0.35).normalized()
		var set_to := _frame(look, crown)
		b.head = (Basis(set_to.y, sway.x) * Basis(set_to.z, sway.z) * set_to).get_rotation_quaternion()
		pts[i] = _trunk(i, b)
	for pass_n in 2:
		for i in 2:
			for s in 2:
				var n := (1 - s) if z < 0.0 else s
				var ask: Array = specs[i].leg[n]
				var late := ask[0] is Array and String(ask[0][0]).substr(2, 2) in ["kn", "an"]
				if late != (pass_n == 1):
					continue
				var b: Stance = out[i]
				b.foot[s] = _anchor(ask[0], i, pts, out, way, k)
				b.knee[s] = way.call(ask[1])
				b.toe[s] = way.call(ask[2])
				pts[i] = _leg(i, s, b, pts[i])
	for pass_n in 2:
		for i in 2:
			for s in 2:
				var n := (1 - s) if z < 0.0 else s
				var ask: Array = specs[i].arm[n]
				var late := ask[0] is Array and String(ask[0][0]).begins_with("F.") and String(ask[0][0]).substr(2, 2) in ["wr", "el"]
				if late != (pass_n == 1):
					continue
				var b: Stance = out[i]
				b.hand[s] = _anchor(ask[0], i, pts, out, way, k)
				b.elbow[s] = way.call(ask[1])
				b.open[s] = float(ask[2])
				pts[i] = _arm(i, s, b, pts[i])
	return out


func _anchor(at: Variant, i: int, pts: Array, bodies: Array, way: Callable, k: float) -> Vector3:
	if at is Vector3:
		return _at + way.call((at as Vector3) * k)
	var name := String(at[0])
	var who := 1 - i if name.begins_with("F") else i
	var part := name.substr(2)
	var off: Vector3 = at[1]
	var u := _build[who].u
	var b: Stance = bodies[who]
	var p: PackedVector3Array = pts[who]
	var side := -1.0 if _flip else 1.0
	match part:
		"che":
			return p[NECK] + Basis(b.che) * (off * Vector3(1, 1, side)) * u
		"pel":
			return p[HIP] + Basis(b.pel) * (off * Vector3(1, 1, side)) * u
		"head":
			return p[HEAD] + Basis(b.head) * (off * Vector3(1, 1, side)) * u
	var s := int(part.substr(2))
	if _flip:
		s = 1 - s
	return p[int({"sh": SH, "el": EL, "wr": WR, "kn": KN, "an": AN}[part.left(2)]) + s] + way.call(off) * u


static func _frame(f: Vector3, up: Vector3) -> Basis:
	var y := up.normalized()
	var x := (f - y * y.dot(f)).normalized()
	return Basis(x, y, x.cross(y))


func _trunk(i: int, b: Stance) -> PackedVector3Array:
	var m := _build[i]
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	var pel := Basis(b.pel)
	var che := Basis(b.che)
	out[HIP] = b.hip
	out[NECK] = b.hip + (pel.y + che.y).normalized() * m.trunk
	out[NECK].y = maxf(out[NECK].y, LooseBody.RADIUS[NECK] * m.u)
	out[HEAD] = out[NECK] + Basis(b.head).y * m.stalk
	out[HEAD].y = maxf(out[HEAD].y, LooseBody.RADIUS[HEAD] * m.u)
	for s in 2:
		out[SH + s] = out[NECK] + che * m.shoulder[s]
		out[HP + s] = b.hip + pel.z * m.hips * (1.0 if s == 0 else -1.0)
	return out


## Dobra de dois ossos com a articulação do meio fora da lona.
static func _bend(o: Vector3, tip: Vector3, hint: Vector3, a: float, b: float, least: float) -> Array:
	var pole := hint.normalized()
	var got := Motion.solve(o, o, tip, pole, a, b, 0.18, 1.0)
	for n in 5:
		if (got[0] as Vector3).y >= least:
			break
		pole = (pole + Vector3.UP * 0.45).normalized()
		got = Motion.solve(o, o, tip, pole, a, b, 0.18, 1.0)
	got[0].y = maxf(got[0].y, least)
	return got


func _leg(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	var m := _build[i]
	var tip := b.foot[s]
	tip.y = maxf(tip.y, LooseBody.RADIUS[AN] * m.u)
	var got := _bend(p[HP + s], tip, b.knee[s], m.leg[0], m.leg[1], LooseBody.RADIUS[KN] * m.u)
	p[KN + s] = got[0]
	p[AN + s] = got[1]
	p[TO + s] = got[1] + b.toe[s].normalized() * 0.55 * m.u
	p[TO + s].y = maxf(p[TO + s].y, LooseBody.RADIUS[TO] * m.u)
	return p


func _arm(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	var m := _build[i]
	var tip := b.hand[s]
	tip.y = maxf(tip.y, LooseBody.RADIUS[WR] * m.u)
	var got := _bend(p[SH + s], tip, b.elbow[s], m.arm[0], m.arm[1], LooseBody.RADIUS[EL] * m.u)
	p[EL + s] = got[0]
	p[WR + s] = got[1]
	return p


func _bones(i: int, b: Stance, blow: Dictionary) -> PackedVector3Array:
	var p := _trunk(i, b)
	for s in 2:
		p = _leg(i, s, b, p)
		p = _arm(i, s, b, p)
	if blow.has("bend"):
		# Cotovelo e joelho batem com a ponta: é a articulação que chega no alvo.
		var w := float(blow.bend_w)
		var s := int(blow.limb)
		var m := _build[i]
		var leg := bool(blow.leg)
		var o := p[(HP if leg else SH) + s]
		var size := m.leg if leg else m.arm
		var mid := (KN if leg else EL) + s
		var tip := (AN if leg else WR) + s
		var joint: Vector3 = o + ((blow.bend as Vector3) - o).normalized() * size[0]
		p[mid] = o + (p[mid].lerp(joint, w) - o).normalized() * size[0]
		var trail: Vector3 = p[mid] + (blow.trail as Vector3).normalized() * size[1]
		p[tip] = p[mid] + (p[tip].lerp(trail, w) - p[mid]).normalized() * size[1]
		if leg:
			p[TO + s] = p[tip] + (p[tip] - p[mid]).normalized() * 0.55 * m.u
	return p


## O golpe do chão: arma, desce com o tronco e volta. Vazio fora do golpe.
func _blow(brain: FightStage2D, act: Dictionary, type: String, p: float) -> Dictionary:
	if type != "gnp" or not int(act.get("side", -1)) in [0, 1]:
		return {}
	var b: Dictionary = act.b
	var side := int(act.side)
	var limb := 0 if String(act.get("arm", "na")) == "na" else 1
	var kind := String(act.get("gk", b.get("gk", "soco")))
	var out := {"side": side, "p": p, "at": FightStage2D._contact_time(String(b.get("k", ""))), "kind": kind, "leg": kind == "joelhada",
		"hit": bool(b.get("hit", true)), "body": String(b.get("z", "head")) == "body", "dmg": clampf(float(b.get("dmg", 0.5)), 0.0, 1.2), "limb": limb}
	if out.leg:
		# O joelho que bate é o do lado do quadril de quem está embaixo.
		out.limb = 1 if _flip else 0
	return out


func _strike(blow: Dictionary, bodies: Array) -> Array:
	var a := int(blow.side)
	var d := 1 - a
	var me := (bodies[a] as Stance)
	var foe := (bodies[d] as Stance)
	var ma := _build[a]
	var md := _build[d]
	var p := float(blow.p)
	var at := float(blow.at)
	var s := int(blow.limb)
	var zl := 1.0 if s == 0 else -1.0
	var load := smoothstep(0.0, 0.20, p) * (1.0 - smoothstep(0.20, at, p))
	var drop := pow(clampf((p - 0.20) / (at - 0.20), 0.0, 1.0), 2.2) * (1.0 - smoothstep(at + 0.05, 0.86, p))
	var back := smoothstep(at + 0.05, 0.90, p)
	me = me.toward(me, 1.0, ma.u)
	foe = foe.toward(foe, 1.0, md.u)
	# O peito abre para armar e gira junto com o golpe.
	var che := Basis(me.che)
	var heavy: bool = blow.kind in ["martelo", "cotovelada"]
	var swing := zl * (-0.42 * load + 0.46 * drop)
	che = Basis(che.y, swing) * Basis(che.z, (0.22 if heavy else 0.15) * load - 0.20 * drop) * che
	me.che = che.get_rotation_quaternion()
	me.pel = (Basis(Basis(me.pel).y, swing * 0.35) * Basis(me.pel)).get_rotation_quaternion()
	var mine := _trunk(a, me)
	var theirs := _trunk(d, foe)
	# O alvo: a cabeça ou as costelas. O golpe que não entra passa ao lado e morre na lona.
	var spot: Vector3 = theirs[HEAD] if not blow.body else theirs[NECK].lerp(theirs[HIP], 0.46)
	var girth := (0.40 if not blow.body else 0.52) * md.u
	var o := mine[(HP if blow.leg else SH) + s]
	var line := (spot - o).normalized()
	if not blow.hit:
		var miss := line.cross(Vector3.UP).normalized() * zl
		spot += miss * 0.62 * md.u - Vector3.UP * 0.12 * md.u
		line = (spot - o).normalized()
	var bent: bool = blow.kind in ["cotovelada", "joelhada"]
	var tool := (0.12 if bent else 0.36) * ma.u
	var goal := spot - line * (girth + tool)
	# Falta braço: o tronco desce até o golpe chegar.
	var span := (ma.leg[0] if blow.leg else ma.arm[0]) if bent else ma.arm[0] + ma.arm[1]
	var short := maxf(0.0, o.distance_to(goal) - span * 0.96)
	if short > 0.0 and drop > 0.0 and not blow.leg:
		var from := mine[NECK] - mine[HIP]
		var to := (from + line * short * 1.15).normalized() * from.length()
		var tip := Quaternion(from.normalized(), to.normalized())
		tip = Quaternion.IDENTITY.slerp(tip, drop)
		me.che = tip * me.che
		me.pel = tip * me.pel
		me.head = Quaternion.IDENTITY.slerp(tip, 0.4) * me.head
		me.hip += (line * Vector3(1, 0.2, 1)) * short * 0.35 * drop
		mine = _trunk(a, me)
		o = mine[(HP if blow.leg else SH) + s]
	che = Basis(me.che)
	if bent:
		var cock: Vector3
		if blow.leg:
			cock = o - line * 0.55 * ma.u + Vector3.UP * 0.25 * ma.u
			blow.trail = -line + Vector3.UP * 0.35
		else:
			cock = o + che * Vector3(-0.15, 0.75, 0.55 * zl) * ma.u + Vector3.UP * 0.35 * ma.u
			blow.trail = (che * Vector3(0.25, 0.30, -0.85 * zl)) + Vector3.UP * 0.35
		blow.bend = cock.lerp(goal, drop) if p < at else goal
		blow.bend_w = maxf(load, maxf(drop, smoothstep(0.0, 0.20, p) * (1.0 - back)))
	else:
		var cock: Vector3 = o + che * (Vector3(-0.30, 0.65, 0.35 * zl) if blow.kind == "martelo" else Vector3(-0.60, 0.15, 0.75 * zl)) * ma.u + Vector3.UP * (1.45 if blow.kind == "martelo" else 0.35) * ma.u
		var home := me.hand[s]
		var way: Vector3
		if p < 0.20:
			way = home.lerp(cock, smoothstep(0.0, 0.20, p))
		elif p < at:
			# Desce em arco por fora, não em linha reta.
			var e := pow((p - 0.20) / (at - 0.20), 2.2)
			var bow := cock.lerp(goal, 0.5) + che * Vector3(0.0, 0.25, 0.45 * zl) * ma.u
			way = cock.lerp(bow, e).lerp(bow.lerp(goal, e), e)
		else:
			way = goal.lerp(home, back) + Vector3.UP * sin(PI * back) * 0.35 * ma.u
		me.hand[s] = way
		var loose := smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.8, 1.0, p))
		me.elbow[s] = me.elbow[s].normalized().lerp(che * Vector3(-0.55, -0.15, 0.85 * zl), loose)
		me.open[s] = lerpf(me.open[s], 0.02, loose)
	# Quem apanha cobre o rosto; o golpe que entra passa antes da mão chegar.
	var cover := smoothstep(0.02, 0.26, p) * (1.0 - smoothstep(0.66, 1.0, p)) * (0.42 if blow.hit else 0.9)
	var skull := Basis(foe.head)
	var knock := smoothstep(at - 0.012, at + 0.045, p) * (1.0 - smoothstep(at + 0.06, 0.92, p)) * (0.35 + 0.65 * float(blow.dmg))
	if not blow.hit:
		knock *= 0.12
	if blow.body:
		# Costela: o corpo encolhe para o lado do golpe.
		foe.che = (Basis((line.cross(Vector3.UP)).normalized(), 0.0) * Basis(Basis(foe.che).z, -0.30 * knock) * Basis(foe.che)).get_rotation_quaternion()
		cover *= 0.4
	else:
		var axis := skull.y.cross(line)
		if axis.length() > 0.05:
			skull = Basis(axis.normalized(), 0.42 * knock) * Basis(skull.y, -zl * 0.65 * knock) * skull
			foe.head = skull.get_rotation_quaternion()
	for k in 2:
		var kz := 1.0 if k == 0 else -1.0
		var guard := theirs[HEAD] + skull * Vector3(0.52, 0.05, 0.38 * kz) * md.u
		foe.hand[k] = foe.hand[k].lerp(guard, cover)
		foe.elbow[k] = foe.elbow[k].normalized().lerp(Basis(foe.che) * Vector3(0.5, -0.8, 0.45 * kz), cover)
		foe.open[k] = lerpf(foe.open[k], 0.25, cover)
	var out: Array = [null, null]
	out[a] = me
	out[d] = foe
	return out
