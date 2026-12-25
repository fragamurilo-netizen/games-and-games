class_name NetCloth
extends MeshInstance3D
## Rede com física: malha de pontos com peso, presa nas bordas, que estica quando a bola bate e segura a bola.
## Só gasta tempo enquanto se mexe. As provas chamam NetCloth.ball() a cada passo com a posição da bola.

static var nets: Array = []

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
var give := 1.0                    # 1 solta (gol), 0.3 esticada (vôlei, tênis)
var box := AABB()


## Quatro cantos: a, b em cima; c, d embaixo (c abaixo de b). pins: letras "c" cima, "b" baixo, "e" esquerda, "d" direita.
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
	NU = clampi(int(w / float(o.get("malha", 0.4))) + 1, 6, 26)
	NV = clampi(int(h / float(o.get("malha", 0.4))) + 1, 4, 10)
	var down := float(o.get("barriga", 0.05)) * give
	for j in NV:
		for i in NU:
			var u := float(i) / (NU - 1)
			var v := float(j) / (NV - 1)
			var p := a.lerp(b, u).lerp(d.lerp(c, u), v)
			var pinned := (j == 0 and "c" in pins) or (j == NV - 1 and "b" in pins) or (i == 0 and "e" in pins) or (i == NU - 1 and "d" in pins)
			if not pinned:
				p.y -= down * sin(PI * u) * sin(PI * minf(v + 0.1, 1.0))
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
	_draw_mesh()


func _enter_tree() -> void:
	nets.append(self)


func _exit_tree() -> void:
	nets.erase(self)


func _draw_mesh() -> void:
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


## Um passo de todas as redes com a bola em p (mundo). Devolve [posição, velocidade] da bola depois do contato.
static func ball(p: Vector3, v: Vector3, r: float, dt: float) -> Array:
	var out := [p, v]
	for n: NetCloth in nets:
		if n.is_inside_tree():
			n._step(out, r, dt)
	return out


func _step(st: Array, r: float, dt: float) -> void:
	var inv := global_transform.affine_inverse()
	var p: Vector3 = inv * (st[0] as Vector3)
	var v: Vector3 = inv.basis * (st[1] as Vector3)
	var near := box.grow(r + 0.25 + 0.6 * give).has_point(p)
	if near and v.length() > 0.4:
		awake = 1.6
	if awake <= 0.0:
		return
	awake -= dt
	var n := P.size()
	var damp := exp(-dt * (2.2 if give > 0.6 else 4.0))
	for k in n:
		if pin[k]:
			continue
		var c := P[k]
		P[k] = c + (c - Q[k]) * damp + (Vector3(0, -9.8 * 0.35 * give, 0) + (H[k] - c) * lerpf(90.0, 14.0, give)) * dt * dt
		Q[k] = c
	# contato: a bola empurra os nós perto dela e perde velocidade na mesma medida
	if near:
		var push := Vector3.ZERO
		var R := r + 0.10 + 0.12 * give
		for k in n:
			var d := P[k] - p
			var l := d.length()
			if l < R and l > 1e-5 and v.length() > 0.3:
				var dir := (d / l * 0.35 + v.normalized()).normalized()
				var amt := (R - l) * 0.8
				if not pin[k]:
					P[k] += dir * amt
				push -= dir * amt
		if push != Vector3.ZERO:
			var f := v.normalized()
			var hold := minf(push.length() * lerpf(26.0, 9.0, give), 0.45)
			v = v * (1.0 - hold)
			if give < 0.6:
				v -= f * f.dot(v) * hold
			st[1] = global_transform.basis * v
	for it in 3:
		for j in NV:
			for i in NU:
				var k := j * NU + i
				if i < NU - 1:
					_link(k, k + 1, LU[k])
				if j < NV - 1:
					_link(k, k + NU, LV[k])
	if Sport.draw_anim:
		_draw_mesh()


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
