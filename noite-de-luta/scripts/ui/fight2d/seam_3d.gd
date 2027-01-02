extends RefCounted
## A emenda entre duas camadas que mandam no mesmo corpo: base em pé, golpe desenhado, clinch, queda, chão e levantar.
##
## Cada uma começa onde quer. Sem isto o corpo pulava de uma pose para a outra num quadro: era o "teleporte" da queda e o corte
## seco do clinch. Aqui a diferença entre a tela e a pose nova nasce inteira, com a velocidade que o corpo tinha, e some em
## alguns décimos. Os ossos giram em vez de encolher, e o pé que tem de mudar de lugar sai da lona, um de cada vez.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const Punches := preload("res://scripts/ui/fight2d/punch_flow_3d.gd")
const Stand := preload("res://scripts/ui/fight2d/stand_3d.gd")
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

## Velocidade (U/s) a que um corpo inteiro ainda é levado sem parecer arremessado (4 m/s): uma emenda maior dura mais.
const HAUL := 15.0


class Join extends RefCounted:
	## A sobra de cada ponto e a velocidade dela, como em `punch_flow_3d.gd`; as duas últimas são a bacia e o peito.
	var off := PackedVector3Array()
	var vel := PackedVector3Array()
	var age := 0.0
	var span := 0.3
	## Onde cada pé estava na tela menos onde a pose nova o quer, a sola dele, e quando ele sai e pisa (frações da emenda).
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var sole: Array[Vector3] = [Vector3.UP, Vector3.UP]
	var turn: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.0, 1.0)]


var _now: Array[Join] = [null, null]


func clear() -> void:
	_now = [null, null]


func drop(i: int) -> void:
	_now[i] = null


func busy(i: int) -> bool:
	return _now[i] != null


func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for b: Join in _now:
		if b == null:
			continue
		for list: PackedVector3Array in [b.off, b.vel]:
			for n in list.size():
				list[n] = list[n].rotated(Vector3.UP, spin)
		for s in 2:
			b.feet[s] = b.feet[s].rotated(Vector3.UP, spin)
			b.sole[s] = b.sole[s].rotated(Vector3.UP, spin)


## A pose da tela era `now` (e `was` um quadro antes), com a bacia e o peito subindo por `ups`; a nova é `goal`, com `line`.
func start(i: int, now: PackedVector3Array, was: PackedVector3Array, ups: Array, goal: PackedVector3Array, line: Array, u: float, dt: float, span: float) -> void:
	var b := Join.new()
	b.off.resize(LooseBody.COUNT + 2)
	b.vel.resize(LooseBody.COUNT + 2)
	var per := 1.0 / dt if dt > 0.0001 else 0.0
	for n in LooseBody.COUNT:
		b.off[n] = Punches._far(n, goal, now)
		b.vel[n] = (Punches._far(n, was, now) * per).limit_length(16.0 if Punches._turns(n) else 14.0 * u)
	b.off[LooseBody.COUNT] = (ups[0] as Vector3).normalized() - (line[0] as Vector3).normalized()
	b.off[LooseBody.COUNT + 1] = (ups[1] as Vector3).normalized() - (line[1] as Vector3).normalized()
	# Quem está longe da pose nova demora mais: o corpo é levado, não arremessado.
	b.span = clampf(maxf(span, b.off[HIP].length() / (HAUL * u) * 1.9), 0.12, 0.62)
	var far: Array[float] = [0.0, 0.0]
	for s in 2:
		b.feet[s] = now[TO + s] - goal[TO + s]
		b.sole[s] = (now[AN + s] - now[TO + s]).normalized()
		far[s] = Stand.flat(b.feet[s]).length() / u
	if maxf(far[0], far[1]) > 0.18 and minf(now[HIP].y, goal[HIP].y) > 2.0 * u:
		# De pé: o que está mais fora do lugar pisa primeiro, o outro quando este chega.
		var first := 0 if far[0] > far[1] else 1
		b.turn[first] = Vector2(0.0, 0.58)
		b.turn[1 - first] = Vector2(0.42, 1.0)
	_now[i] = b


## A pose `goal` com o que ainda sobra da anterior: {points, spine, w}, ou vazio quando não sobra nada. `w` vai de 1 a 0.
func over(i: int, goal: PackedVector3Array, line: Array, m: Flow.Build, dt: float) -> Dictionary:
	var b := _now[i]
	if b == null:
		return {}
	var rest := b.span - b.age
	b.age += dt
	if rest <= 0.0:
		_now[i] = null
		return {}
	var k := clampf(b.age / b.span, 0.0, 1.0)
	for n in b.off.size():
		Punches._fade(b.off, b.vel, n, rest, dt)
	var out := Punches._with(goal, b.off)
	Punches._bones(out, m)
	for s in 2:
		var turn := b.turn[s]
		var e := smoothstep(0.0, 1.0, clampf((k - turn.x) / maxf(0.05, turn.y - turn.x), 0.0, 1.0))
		var toe := goal[TO + s] + b.feet[s] * (1.0 - e)
		var far := Stand.flat(b.feet[s]).length()
		var high := maxf(goal[TO + s].y, 0.0)
		if far > 0.10 * m.u and high < 0.35 * m.u:
			toe.y = maxf(toe.y, high + sin(PI * e) * minf(0.24 * far, 0.30 * m.u))
		var sole := b.sole[s].slerp(goal[TO + s].direction_to(goal[AN + s]), e).normalized()
		var ankle := toe + sole * m.foot
		var bend := out[KN + s] - (out[HP + s] + out[AN + s]) * 0.5
		var leg := Stand.limb(out[HP + s], ankle, bend, m.thigh, m.shin)
		out[KN + s] = leg[0]
		out[AN + s] = leg[1]
		out[TO + s] = toe + (leg[1] - ankle)
	var w := 1.0 - smoothstep(0.0, 1.0, k)
	return {"points": out, "w": w,
		"spine": [((line[0] as Vector3).normalized() + b.off[LooseBody.COUNT]).normalized(), ((line[1] as Vector3).normalized() + b.off[LooseBody.COUNT + 1]).normalized()]}
