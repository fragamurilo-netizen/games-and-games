class_name NetCloth
extends MeshInstance3D
## Rede de fios tensionados com pontos de fixação e amortecimento.
## Só gasta tempo enquanto se mexe. As provas chamam NetCloth.ball() a cada passo com a posição da bola.

static var nets: Array = []
static var grupos: Array = []         # redes de vários panos costurados (GoalNet)

const Rope := preload("res://scripts/venue/net_rope.gd")
var ropes: Rope
var NU := 14
var NV := 8
var P := PackedVector3Array()      # agora (espaço da rede)
var Q := PackedVector3Array()      # passo anterior
var H := PackedVector3Array()      # forma de descanso, já com a barriga
var pin := PackedByteArray()
var LU := PackedFloat32Array()     # comprimento dos fios em u e em v
var LV := PackedFloat32Array()
var idx := PackedInt32Array()
var uvs := PackedVector2Array()
var awake := 0.0
var _last_dt := 1.0 / 60.0
var _diagonal := PackedFloat32Array()
var _cross := PackedFloat32Array()
var _spacing := 0.0
var give := 1.0                    # 1 solta (gol), 0.3 esticada (vôlei, tênis)
var box := AABB()


## Quatro cantos: a, b em cima; c, d embaixo (c abaixo de b). pins: letras "c" cima, "b" baixo, "e" esquerda, "d" direita, "k" só os cantos de cima.
static func make(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, o := {}) -> NetCloth:
	var n := NetCloth.new()
	n._build(a, b, c, d, o)
	parent.add_child(n)
	return n


func _build(a: Vector3, b: Vector3, c: Vector3, d: Vector3, o: Dictionary) -> void:
	var w := (a.distance_to(b) + d.distance_to(c)) * 0.5
	var h := (a.distance_to(d) + b.distance_to(c)) * 0.5
	give = float(o.get("folga", 1.0))
	var pins := str(o.get("presa", "cbed"))
	NU = int(o.get("nu", clampi(int(w / float(o.get("malha", 0.4))) + 1, 6, 26)))
	NV = int(o.get("nv", clampi(int(h / float(o.get("malha", 0.4))) + 1, 4, 10)))
	_spacing = maxf(w / (NU - 1), h / (NV - 1))
	var down := float(o.get("barriga", 0.05))
	var cord := give < 0.6 and o.has("barriga")
	for j in NV:
		for i in NU:
			var u := float(i) / (NU - 1)
			var v := float(j) / (NV - 1)
			var p := a.lerp(b, u).lerp(d.lerp(c, u), v)
			var pinned := (j == 0 and "c" in pins) or (j == NV - 1 and "b" in pins) or (i == 0 and "e" in pins) or (i == NU - 1 and "d" in pins)
			pinned = pinned or ("k" in pins and j == 0 and (i == 0 or i == NU - 1))
			if cord:
				p.y -= down * 4.0 * u * (1.0 - u) * (1.0 - v)
			elif not pinned:
				p.y -= down * give * sin(PI * u) * sin(PI * minf(v + 0.1, 1.0))
			P.append(p)
			pin.append(1 if pinned else 0)
			uvs.append(Vector2(u, v))
	H = P.duplicate()
	Q = P.duplicate()
	for j in NV:
		for i in NU:
			var k := j * NU + i
			LU.append(P[k].distance_to(P[k + 1]) * (1.0 + 0.02 * give) if i < NU - 1 else 0.0)
			LV.append(P[k].distance_to(P[k + NU]) * (1.0 + 0.02 * give) if j < NV - 1 else 0.0)
			_cross.append(P[k + 1].distance_to(P[k + NU]) * 1.04 if i < NU - 1 and j < NV - 1 else 0.0)
			_diagonal.append(P[k].distance_to(P[k + NU + 1]) * 1.04 if i < NU - 1 and j < NV - 1 else 0.0)
			if i < NU - 1 and j < NV - 1:
				idx.append_array([k, k + 1, k + NU, k + 1, k + NU + 1, k + NU])
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/net.gdshader")
	m.set_shader_parameter("size", Vector2(w, h))
	m.set_shader_parameter("cell", o.get("cell", 0.12))
	m.set_shader_parameter("band", o.get("faixa", 0.0))
	m.set_shader_parameter("col", o.get("cor", Color(0.95, 0.96, 1.0)))
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = ArrayMesh.new()
	box = AABB(P[0], Vector3.ZERO)
	for p in P:
		box = box.expand(p)
	custom_aabb = box.grow(1.5)
	if Stage.quality >= 2 and DisplayServer.get_name() != "headless":
		ropes = Rope.new()
		ropes.setup(self,w,h,o)
		add_child(ropes)
	_draw_mesh()


func _enter_tree() -> void:
	nets.append(self)


func _exit_tree() -> void:
	nets.erase(self)


func _draw_mesh() -> void:
	if ropes != null:
		ropes.sync(P)
	var nr := PackedVector3Array()
	nr.resize(P.size())
	for j in NV:
		for i in NU:
			var k := j * NU + i
			var du := P[mini(i + 1, NU - 1) + j * NU] - P[maxi(i - 1, 0) + j * NU]
			var dv := P[i + mini(j + 1, NV - 1) * NU] - P[i + maxi(j - 1, 0) * NU]
			nr[k] = dv.cross(du).normalized()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = P
	a[Mesh.ARRAY_NORMAL] = nr
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = idx
	var am := mesh as ArrayMesh
	am.clear_surfaces()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## A posição já foi resolvida no modelo da prova, inclusive no teste sem tela.
## O segmento percorrido pela bola puxa os fios mesmo se atravessar a malha
## inteira entre dois quadros. O pano não altera a súmula.
static func ball(p: Vector3, v: Vector3, r: float, dt: float) -> void:
	if dt <= 0.0 or not Sport.draw_anim:
		return
	for n: NetCloth in nets:
		if n.is_inside_tree():
			n.step_ball(p, v, r, dt)
	for g: Node3D in grupos:
		if g.is_inside_tree():
			g.call("step_ball", p, v, r, dt)


## O centro da bola cruza o plano do painel. Testa também o limite da fita
## na coluna atingida para a rede não reagir a uma bola que passou limpa.
func _contact(p: Vector3, motion: Vector3, radius: float) -> Vector3:
	var a := H[0]
	var du := H[NU - 1] - a
	var dv := (H[-1] + H[-NU] - H[NU - 1] - a) * 0.5
	var normal := du.cross(dv).normalized()
	var depth := normal.dot(p - a)
	var speed := normal.dot(motion)
	var t := clampf(depth / speed, 0.0, 1.0) if absf(speed) > 0.00001 else 0.0
	var c := p - motion * t
	if absf((c - a).dot(normal)) > radius:
		return Vector3.INF
	var v := clampf((c - a).dot(dv) / maxf(0.00001, dv.length_squared()), 0.0, 1.0)
	var l := a.lerp(H[-NU], v)
	var r := H[NU - 1].lerp(H[-1], v)
	var u := clampf((c - l).dot(r - l) / maxf(0.00001, r.distance_squared_to(l)), 0.0, 1.0)
	var x := u * (NU - 1)
	var i := mini(int(x), NU - 2)
	var top := H[i].lerp(H[i + 1], x - i)
	var foot := H[i - NU].lerp(H[i + 1 - NU], x - i)
	var q := Geometry3D.get_closest_point_to_segment(c, top, foot)
	return q if q.distance_squared_to(c) <= radius * radius else Vector3.INF


func step_ball(p: Vector3, v: Vector3, r: float, dt: float, upload := true) -> void:
	var inv := global_transform.affine_inverse()
	var local := inv * p
	var velocity := inv.basis * v
	var motion := velocity * dt
	var hit := Vector3.INF
	if velocity.length_squared() > 0.16 and motion.length_squared() < 4.0 and box.grow(r + motion.length()).has_point(local):
		hit = _contact(local, motion, r + 0.003)
	if hit.is_finite():
		awake = 1.7
	if awake <= 0.0 or dt <= 0.0:
		return
	awake -= dt
	var steps := clampi(ceili(dt * 90.0), 1, 8)
	var h := minf(dt / steps, 1.0 / 60.0)
	for sub in steps:
		_simulate(h, hit, velocity, r)
	if awake <= 0.0:
		P = H.duplicate()
		Q = H.duplicate()
	elif awake < 0.18:
		# A tensão volta aos poucos sem saltar ao entrar em repouso.
		var settle := 1.0 - pow(awake / (awake + dt), 2.0)
		for k in P.size():
			P[k] = P[k].lerp(H[k], settle)
			Q[k] = Q[k].lerp(H[k], settle)
	if upload and Sport.draw_anim:
		_draw_mesh()


func _simulate(dt: float, hit: Vector3, velocity: Vector3, radius: float) -> void:
	var damp := exp(-dt * lerpf(6.2, 3.5, give)) * dt / _last_dt
	_last_dt = dt
	var spring := lerpf(190.0, 38.0, give)
	var contact := hit.is_finite()
	var reach := radius + maxf(0.065, 1.45 * _spacing)
	var push := Vector3.ZERO
	if contact:
		# A bola desliza sobre as fibras num toque de raspão. Só a
		# componente perpendicular deforma a rede em profundidade.
		var axis := (H[NU-1]-H[0]).cross(H[(NV-1)*NU]-H[0]).normalized()
		var normal := axis*velocity.dot(axis)
		var speed := normal.length()
		var drag := lerpf(0.18,0.52,give)*smoothstep(0.0,3.5,speed)
		push = (normal+(velocity-normal)*drag).limit_length(25.0)*dt*(0.32+0.46*give)
	for k in P.size():
		if pin[k]:
			continue
		var c := P[k]
		var delta := (c - Q[k]) * damp + (H[k] - c) * (spring * dt * dt)
		if contact:
			var weight := 1.0 - smoothstep(radius * 0.45, reach, H[k].distance_to(hit))
			if weight > 0.0:
				delta = delta.lerp(push, weight)
		P[k] = c + delta
		Q[k] = c
	for it in 3:
		for j in NV:
			for i in NU:
				var k := j * NU + i
				if i < NU - 1:
					_link(k, k + 1, LU[k])
				if j < NV - 1:
					_link(k, k + NU, LV[k])
				if it == 0 and j < NV - 1 and i < NU - 1:
					_link(k, k + NU + 1, _diagonal[k])
					_link(k + 1, k + NU, _cross[k])


func _link(a: int, b: int, L: float) -> void:
	var d := P[b] - P[a]
	var l := d.length()
	if l <= L or l < 1e-6:
		return
	var e := d * ((l - L) / l)
	if pin[a]:
		if not pin[b]:
			P[b] -= e
	elif pin[b]:
		P[a] += e
	else:
		P[a] += e * 0.5
		P[b] -= e * 0.5
