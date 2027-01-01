extends RefCounted
## As poses de clinch são escritas em relação à dupla. O apoio precisa ficar na
## lona, mesmo quando a dupla roda, cede ao contato ou troca de pegada.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const SOLE := 0.55
const STRIDE := 0.36

var _anchors := PackedVector3Array()
var _step := -1
var _age := 0.0
var _duration := 0.0
var _origin := Vector3.ZERO


func clear() -> void:
	_anchors.clear()
	_step = -1


## A transmissão muda de eixo enquanto a dupla gira. O pé fixo
## continua sobre a mesma fibra da lona, inclusive na origem do passo.
func follow_mat(before: Vector2, after: Vector2) -> void:
	for s in _anchors.size():
		_anchors[s] = FightStage2D.on_mat(_anchors[s], before, after)
	if _step >= 0:
		_origin = FightStage2D.on_mat(_origin, before, after)


## Solta só o lado que precisa alcançar mais longe. O outro pé permite
## girar o calcanhar sem que a bola do pé deslize junto com o quadril.
func plant(p: PackedVector3Array, leg: PackedFloat32Array, u: float, dt: float, free: int) -> void:
	var want: Array[Vector3] = [p[J.TO].slide(Vector3.UP), p[J.TO+1].slide(Vector3.UP)]
	if _anchors.is_empty():
		_anchors = PackedVector3Array(want)
	if free >= 0:
		_anchors[free] = want[free]
		_anchors[1-free].y = 0.0
		_step = -1
	elif _step < 0:
		var reach := STRIDE * u
		for s in 2:
			var gap := _anchors[s].distance_to(want[s])
			if gap > reach:
				reach = gap
				_step = s
		if _step >= 0:
			_age = 0.0
			_origin = _anchors[_step]
			_duration = clampf(0.13 + 0.048 * reach / u, 0.16, 0.22)
	if _step >= 0:
		_age += dt
		var f := minf(1.0, _age / _duration)
		_anchors[_step] = _origin.lerp(want[_step], smoothstep(0.06, 0.94, f))
		_anchors[_step].y = u * 0.19 * sin(PI * f)
		if f >= 1.0:
			_step = -1
	for s in 2:
		if s == free:
			continue
		# Não obrigar a perna a cruzar o corpo numa inversão.
		var delta := (_anchors[s] - want[s]).slide(Vector3.UP)
		_anchors[s] += delta.limit_length(0.90 * u) - delta
		_fit(p, s, leg, u, _anchors[s])


## Interseção entre o arco do calcanhar e o alcance da perna. Ajusta o
## tornozelo continuamente antes de resolver o joelho com o polo da pose.
func _fit(p: PackedVector3Array, s: int, leg: PackedFloat32Array, u: float, toe: Vector3) -> void:
	var hip := p[J.HP+s]
	var ankle := p[J.AN+s]
	var way := p[J.TO+s] - ankle
	var back := -way.slide(Vector3.UP).normalized()
	if back.is_zero_approx():
		return
	var foot := SOLE * u
	var span := (leg[0] + leg[1]) * 0.997
	var q := hip - toe
	var x := q.dot(back)
	var r := sqrt(x * x + q.y * q.y)
	var angle := asin(clampf(-way.y / foot, 0.07 / SOLE, 0.90))
	if r > 0.001:
		var c := (q.length_squared() + foot * foot - span * span) / (2.0 * foot * r)
		angle = clampf(atan2(q.y, x) - acos(clampf(c, -1.0, 1.0)), angle, 1.24)
	var offset := (back * cos(angle) + Vector3.UP * sin(angle)) * foot
	var point := toe + offset
	# Com o calcanhar no limite, o apoio recua só o que falta para
	# alcançar o quadril. A pancada não pode esticar a canela.
	var flat := (point - hip).slide(Vector3.UP)
	var radius := sqrt(maxf(0.0, span * span - (hip.y - point.y) ** 2))
	var adjust := flat.limit_length(radius) - flat
	toe += adjust
	_anchors[s] += adjust
	var pole := p[J.KN+s] - hip.lerp(ankle, 0.5)
	var got := Motion.solve(hip, p[J.KN+s], toe + offset, pole, leg[0], leg[1], 0.12, 1.0)
	p[J.KN+s] = got[0]
	p[J.AN+s] = got[1]
	p[J.TO+s] = got[1] - offset
