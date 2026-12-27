class_name GoalNet
extends Node3D
## Rede do gol numa peça só: teto, fundo e lados dividem os nós das costuras. O fundo só está preso no chão e nos cantos
## dos mastros, então a bola estufa a rede inteira, a onda corre até o teto e o pano volta balançando.
## A conta corre numa lista única de nós; cada pano (NetCloth) recebe os seus só para desenhar e para o replay.

var panels: Array[NetCloth] = []
var awake := 0.0
var P := PackedVector3Array()
var Q := PackedVector3Array()
var H := PackedVector3Array()
var pin := PackedByteArray()
var links := PackedInt32Array()       # pares de nós
var rest := PackedFloat32Array()      # comprimento do fio, já com a folga da malha
var _map: Array[PackedInt32Array] = []
var _box := AABB()
var _last_dt := 1.0 / 60.0
var _by_place := {}


## `quad`: [a, b, c, d, presas, colunas, linhas]. a, b em cima; c abaixo de b. Panos que dividem uma borda usam a mesma
## quantidade de nós nela, e a costura nasce de estarem no mesmo lugar.
func build(quads: Array, o: Dictionary) -> void:
	for q: Array in quads:
		var opt := o.duplicate()
		opt["presa"] = q[4]
		opt["nu"] = q[5]
		opt["nv"] = q[6]
		opt["barriga"] = 0.0
		var n := NetCloth.make(self, q[0], q[1], q[2], q[3], opt)
		NetCloth.nets.erase(n)
		panels.append(n)
		var ids := PackedInt32Array()
		for k in n.P.size():
			ids.append(_node(n.H[k], n.pin[k]))
		_map.append(ids)
	var seen := {}
	for i in panels.size():
		var n := panels[i]
		var ids := _map[i]
		for j in n.NV:
			for u in n.NU:
				var k := j * n.NU + u
				if u < n.NU - 1:
					_tie(ids[k], ids[k + 1], seen)
				if j < n.NV - 1:
					_tie(ids[k], ids[k + n.NU], seen)
	# a folga do fio cai com o peso: a rede em repouso já tem a barriga que a gravidade dá
	for k in 220:
		_simulate(1.0 / 60.0, Vector3.INF, Vector3.ZERO, 0.11, false)
	Q = P.duplicate()
	H = P.duplicate()
	_box = AABB(H[0], Vector3.ZERO)
	for p in H:
		_box = _box.expand(p)
	for i in panels.size():
		var n := panels[i]
		for k in n.P.size():
			n.H[k] = H[_map[i][k]]
		n.P = n.H.duplicate()
		n.Q = n.H.duplicate()
		n.custom_aabb = _box.grow(1.5)
		if n.ropes != null:
			n.ropes.custom_aabb = n.custom_aabb
		n._draw_mesh()
	NetCloth.grupos.append(self)
	tree_exiting.connect(func() -> void: NetCloth.grupos.erase(self))


func _node(p: Vector3, held: int) -> int:
	var key := Vector3i((p * 500.0).round())
	if _by_place.has(key):
		var i: int = _by_place[key]
		pin[i] = maxi(pin[i], held)
		return i
	_by_place[key] = P.size()
	P.append(p)
	Q.append(p)
	H.append(p)
	pin.append(held)
	return P.size() - 1


func _tie(a: int, b: int, seen: Dictionary) -> void:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if a == b or seen.has(key):
		return
	seen[key] = true
	links.append(a)
	links.append(b)
	rest.append(P[a].distance_to(P[b]) * 1.020)


## `p` e `v` da bola no mundo. Só gasta tempo enquanto a rede se mexe.
func step_ball(p: Vector3, v: Vector3, r: float, dt: float) -> void:
	var inv := global_transform.affine_inverse()
	var local := inv * p
	var vel := inv.basis * v
	var near := _box.grow(r + 0.15 + vel.length() * dt).has_point(local) and vel.length_squared() < 3600.0
	if near:
		near = _close(local, r + 0.22 + vel.length() * dt)
	if near and vel.length_squared() > 0.16:
		awake = 2.6
	if awake <= 0.0 or dt <= 0.0:
		return
	awake -= dt
	var steps := clampi(ceili(dt * 90.0), 1, 4)
	var h := minf(dt / steps, 1.0 / 60.0)
	for k in steps:
		_simulate(h, local - vel * (dt * (1.0 - float(k + 1) / steps)) if near else Vector3.INF, vel, r, true)
	if awake <= 0.0:
		P = H.duplicate()
		Q = H.duplicate()
	elif awake < 0.4:
		var back := 1.0 - pow(awake / (awake + dt), 2.0)
		for k in P.size():
			P[k] = P[k].lerp(H[k], back)
			Q[k] = Q[k].lerp(H[k], back)
	for i in panels.size():
		var n := panels[i]
		var ids := _map[i]
		var o := n.P
		for k in o.size():
			o[k] = P[ids[k]]
		n.P = o
		n.awake = maxf(awake, 0.0)
		if Sport.draw_anim:
			n._draw_mesh()


## Algum fio perto da bola? Sem isso a rede inteira ficaria acordada com a bola parada no meio do gol.
func _close(ball: Vector3, reach: float) -> bool:
	var r2 := reach * reach
	for k in H.size():
		if not pin[k] and P[k].distance_squared_to(ball) < r2:
			return true
	return false


func _simulate(dt: float, ball: Vector3, vel: Vector3, r: float, settle: bool) -> void:
	var p := P
	var q := Q
	var fall := Vector3.DOWN * (9.8 * dt * dt)
	var damp := exp(-dt * (2.6 if settle else 9.0)) * dt / _last_dt
	_last_dt = dt
	var hit := ball.is_finite()
	var reach := r + 0.012
	var reach2 := reach * reach
	var pull := vel.limit_length(30.0) * dt
	var wide := r + 0.20
	for k in p.size():
		if pin[k]:
			continue
		var c := p[k]
		var n := c + (c - q[k]) * damp + fall
		if hit:
			# a malha em volta da bola vai junto, cada vez menos com a distância; a que encosta não deixa a bola passar
			var d := n - ball
			var l2 := d.length_squared()
			if l2 < wide * wide:
				var l := sqrt(l2)
				if pull.dot(d) > -0.02 * pull.length():
					n = n.lerp(c + pull, 0.55 * (1.0 - smoothstep(r * 0.6, wide, l)))
				d = n - ball
				l2 = d.length_squared()
				if l2 < reach2 and l2 > 1e-8:
					n = ball + d * (reach / sqrt(l2))
		q[k] = c
		p[k] = n
	for it in 4:
		var e := 0
		for k in rest.size():
			var a := links[e]
			var b := links[e + 1]
			e += 2
			var d := p[b] - p[a]
			var l := d.length()
			var L := rest[k]
			if l <= L:
				continue
			d *= (l - L) / l
			if pin[a]:
				if not pin[b]:
					p[b] -= d
			elif pin[b]:
				p[a] += d
			else:
				d *= 0.5
				p[a] += d
				p[b] -= d
	P = p
	Q = q
