class_name Climber
extends RefCounted
## Corpo de escalador: mãos e pés presos a pontos da parede, quadril em mola (balança com a inércia) e
## pés que procuram apoio sozinhos. A parede é uma função (x, s) -> Transform3D: s sobe pela superfície.

const TORNOZELO := 0.09            # altura do tornozelo com a sola no chão

var a: Athlete
var wall: Callable
var holds: Array = []              # Vector2 das agarras (os pés usam as que ficaram para baixo)
var h: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]     # mãos e, d
var f: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]     # pés e, d
var body := Vector2.ZERO
var vel := Vector2.ZERO
var _mv: Array = [{}, {}, {}, {}]  # movimento de cada extremidade {de, ate, u, dur}
var hang := 0.0                    # 0 na parede, 1 pendurado na corda
var free := {}                     # queda livre {p, v, t}
var stiff := 90.0
var reach_len := 0.0               # quanto o corpo se estica no alcance
var look := Vector2.ZERO
var k := 1.0
var shake := 0.0
var chao := -INF                   # altura do colchão: na partida o pé apoia nele em vez de atravessar


func _init(p_a: Athlete, p_wall: Callable) -> void:
	a = p_a
	wall = p_wall
	k = a.hip_h / 0.95


func start(hl: Vector2, hr: Vector2) -> void:
	h = [hl, hr]
	body = _rest()
	vel = Vector2.ZERO
	f = [body + Vector2(-0.24, -0.78) * k, body + Vector2(0.24, -0.72) * k]
	_mv = [{}, {}, {}, {}]
	hang = 0.0
	free = {}
	look = (hl + hr) * 0.5 + Vector2(0, 1)
	place()


func _rest() -> Vector2:
	var m := (h[0] + h[1]) * 0.5
	var low := minf(h[0].y, h[1].y)
	return Vector2(m.x, lerpf(low, m.y, 0.55) - 0.72 * k)


func busy(i: int) -> bool:
	return not (_mv[i] as Dictionary).is_empty()


## Leva a mão i (0 esquerda, 1 direita) até o ponto.
func grab(i: int, to: Vector2, dur := 0.35) -> void:
	_mv[i] = {"de": h[i], "ate": to, "u": 0.0, "dur": dur}
	look = to
	var d := to - h[i]
	vel += Vector2(d.x * 0.6, maxf(d.y, 0.0) * 1.6)


func step(dt: float) -> void:
	if not free.is_empty():
		free["t"] = float(free["t"]) + dt
		free["v"] = (free["v"] as Vector3) + Vector3.DOWN * 9.8 * dt
		free["p"] = (free["p"] as Vector3) + (free["v"] as Vector3) * dt
		return
	for i in 4:
		var m: Dictionary = _mv[i]
		if m.is_empty():
			continue
		m["u"] = minf(1.0, float(m["u"]) + dt / float(m["dur"]))
		var e := smoothstep(0.0, 1.0, float(m["u"]))
		var q := (m["de"] as Vector2).lerp(m["ate"], e)
		if i < 2:
			h[i] = q
		else:
			f[i - 2] = q
		if float(m["u"]) >= 1.0:
			_mv[i] = {}
	var tgt := _rest() + Vector2(0, reach_len * 0.22)
	vel += ((tgt - body) * stiff - vel * 2.0 * sqrt(stiff) * 0.62) * dt
	body += vel * dt
	# pés: um de cada vez, quando ficam longe do lugar natural
	if busy(2) or busy(3):
		return
	var worst := -1
	var wd := 0.30 * k
	for i in 2:
		var want := body + Vector2(-0.24 if i == 0 else 0.24, -0.74) * k
		var d := f[i].distance_to(want) + (0.25 if f[i].y > body.y - 0.38 else 0.0)
		if d > wd:
			wd = d
			worst = i
	if worst >= 0:
		var want := body + Vector2(-0.24 if worst == 0 else 0.24, -0.62) * k + vel * 0.08
		var best := want
		var bd := 0.34
		for q: Vector2 in holds:
			var d := q.distance_to(want)
			if d < bd and q.distance_to(f[1 - worst]) > 0.12:
				bd = d
				best = q
		_mv[2 + worst] = {"de": f[worst], "ate": best, "u": 0.0, "dur": 0.16 if stiff > 100.0 else 0.26}


func fall(v := Vector3.ZERO) -> void:
	free = {"p": a.position, "v": v, "t": 0.0}


func world(q: Vector2, out := 0.0) -> Vector3:
	var t: Transform3D = wall.call(q.x, q.y)
	return t.origin + t.basis.z * out


func place() -> void:
	if not free.is_empty():
		a.position = free["p"]
		return
	var t: Transform3D = wall.call(body.x, body.y)
	var B := Basis(-t.basis.x, t.basis.y, -t.basis.z)
	var sway := clampf(vel.x * 0.10 + (body.x - (f[0].x + f[1].x) * 0.5) * 0.35, -0.4, 0.4)
	B = B * Basis(Vector3.BACK, -sway)
	a.transform = Transform3D(B, t.origin + t.basis.z * (0.34 + 0.05 * reach_len) * k - B.y * a.hip_h)
	if not Sport.draw_anim:
		return
	var inv := a.transform.affine_inverse()
	var r := {"hip": Vector3(0, a.hip_h, 0), "rot": Vector3(4, 0, 0), "spine": Vector3(-4 + 8 * reach_len, 0, 0)}
	for i in 2:
		var lift := 0.0
		if busy(i):
			lift = sin(PI * float(_mv[i]["u"])) * 0.12
		var tag: String = ["hl", "hr"][i]
		r[tag] = inv * world(h[i], 0.055 + lift)
		r[tag + "f"] = Vector3(0, 1, 0.35)
		r[tag + "n"] = Vector3(0, -0.45, 1)
		r[tag + "p"] = Vector3(0.75 if i == 0 else -0.75, -0.7, -0.35)
		var ft: String = ["fl", "fr"][i]
		var fl := sin(PI * float(_mv[2 + i]["u"])) * 0.10 if busy(2 + i) else 0.0
		var fp := world(f[i] + Vector2(0, 0.07), 0.17 + fl)
		var piso := chao + TORNOZELO * k
		# perto do colchão a sola fica reta; na parede a ponta do pé desce até a agarra
		var solo := 1.0 - smoothstep(piso, piso + 0.10, fp.y)
		if solo > 0.0:
			fp += t.basis.z * 0.05 * solo
			fp.y = maxf(fp.y, piso)
		r[ft] = inv * fp
		r[ft + "f"] = Vector3(0.45 if i == 0 else -0.45, -0.15 * (1.0 - solo), 1)
		r[ft + "p"] = Vector3(0.75 if i == 0 else -0.75, 0.35, 0.55)
	if shake > 0.0:
		r["hip"] = (r["hip"] as Vector3) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.006 * shake
	var lk := inv * world(look, 0.0) - Vector3(0, a.hip_h + 0.6, 0)
	r["head"] = Vector3(clampf(-rad_to_deg(atan2(lk.y, 0.55)), -52, 25), clampf(rad_to_deg(atan2(lk.x, 0.8)), -45, 45), 0)
	a.grip = [0.45 if not busy(0) else 0.1, 0.45 if not busy(1) else 0.1]
	a.set_rig(r, 0.12)
