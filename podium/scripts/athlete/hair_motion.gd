class_name HairMotion
extends RefCounted
## Física do cabelo solto e preso: uma corrente de nós pendurada na cabeça, com peso, ar e inércia, que não entra na
## nuca nem nas costas. Rabo e trança dobram junto com a corrente; cabelo solto se desloca com ela, mais na ponta que
## na raiz. O resultado vai para fios.gdshader. O nó 0 é o elástico (ou a nuca) e fica preso.

const Bn = preload("res://scripts/athlete/bones.gd")
const N := 7
const FAR := 30.0
static var on := true               # desligue para comparar com o cabelo parado
const STEP := 1.0 / 120.0
## Por penteado: volta para o corte (1/s²), arrasto do ar (1/s), perda por passo.
const FEEL := {
	"rabo": [26.0, 2.3, 0.017], "rabo_alto": [22.0, 2.3, 0.017], "tranca": [20.0, 1.0, 0.012],
	"longo": [55.0, 2.4, 0.018], "chanel": [130.0, 2.2, 0.028], "medio": [170.0, 2.2, 0.030],
	"cacheado": [240.0, 1.8, 0.022], "afro": [420.0, 1.4, 0.020],
}
# corpo que o cabelo não atravessa: [osso, ponto, osso, ponto, raio], em metros num atleta de 1,75 m
const BODY := [
	[Bn.CABECA, Vector3(0, 0.085, 0.012), Bn.CABECA, Vector3(0, 0.05, 0.0), 0.088],
	[Bn.PESCOCO, Vector3.ZERO, Bn.CABECA, Vector3.ZERO, 0.060],
	[Bn.BRACO_E, Vector3(-0.02, 0, -0.01), Bn.BRACO_D, Vector3(0.02, 0, -0.01), 0.072],
	[Bn.PEITO, Vector3(0, 0.02, -0.005), Bn.PESCOCO, Vector3(0, -0.02, 0), 0.115],
]


## nos: pontos de repouso da corrente, em espaço do atleta. Devolve o estado que Athlete guarda.
static func make(style: String, nos: PackedVector3Array, mat: ShaderMaterial, gp: Array, u: float) -> Dictionary:
	if nos.size() != N or not FEEL.has(style):
		return {}
	var h := {"rest": nos, "mat": mat, "k": FEEL[style], "u": u, "x": PackedVector3Array(), "v": PackedVector3Array(), "live": false, "acc": 0.0}
	# cada nó pode chegar tão perto do corpo quanto no penteado parado
	var lim := PackedFloat32Array()
	for i in N:
		for c: Array in BODY:
			var a: Vector3 = (gp[c[0]] as Vector3) + (c[1] as Vector3) * u
			var b: Vector3 = (gp[c[2]] as Vector3) + (c[3] as Vector3) * u
			lim.append(minf(float(c[4]) * u, nos[i].distance_to(Geometry3D.get_closest_point_to_segment(nos[i], a, b))))
	h["lim"] = lim
	return h


static func _pose(sk: Skeleton3D, b: int) -> Transform3D:
	var t := sk.get_bone_pose(b)
	var p: int = Bn.PARENTS[b]
	while p >= 0:
		t = sk.get_bone_pose(p) * t
		p = Bn.PARENTS[p]
	return t


## Um quadro. dt é o tempo que o atleta andou, então o cabelo acompanha a câmera lenta e para na pausa.
static func step(h: Dictionary, sk: Skeleton3D, gp: Array, dt: float) -> void:
	if not on or not sk.is_inside_tree():
		return
	var cam := sk.get_viewport().get_camera_3d()
	var x := sk.global_transform
	var near := cam != null and cam.global_position.distance_to(x.origin) * cam.fov / 50.0 < FAR
	var mat: ShaderMaterial = h["mat"]
	if not near:
		if h["live"]:
			h["live"] = false
			mat.set_shader_parameter("solta", 0.0)
		return
	if dt <= 0.0 and h["live"]:
		return
	var u: float = h["u"]
	var hd := _pose(sk, Bn.CABECA)
	var skin := hd.translated_local(-(gp[Bn.CABECA] as Vector3))
	var rest: PackedVector3Array = h["rest"]
	var tgt := PackedVector3Array()
	for q in rest:
		tgt.append(x * (skin * q))
	var pos: PackedVector3Array = h["x"]
	var vel: PackedVector3Array = h["v"]
	if not h["live"] or pos.size() != N or pos[0].distance_to(tgt[0]) > 0.8:
		# entrou em cena ou a câmera cortou: começa no lugar
		pos = tgt.duplicate()
		vel = PackedVector3Array()
		vel.resize(N)
		h["acc"] = STEP
		if not h["live"]:
			mat.set_shader_parameter("solta", 1.0)
		h["live"] = true
	var from := pos[0]
	var acc := minf(float(h["acc"]) + dt, STEP * 8.0)
	var n := int(acc / STEP)
	h["acc"] = acc - n * STEP
	if n > 0:
		var ca := PackedVector3Array()
		var cb := PackedVector3Array()
		var last := -1
		var bt := Transform3D()
		for c: Array in BODY:
			for e in 2:
				if c[e * 2] != last:
					last = c[e * 2]
					bt = _pose(sk, last)
				(ca if e == 0 else cb).append(x * (bt * ((c[e * 2 + 1] as Vector3) * u)))
		var lim: PackedFloat32Array = h["lim"]
		var k: Array = h["k"]
		var back: float = k[0]
		var drag: float = k[1]
		var keep := 1.0 - float(k[2])
		for s in n:
			var root := from.lerp(tgt[0], float(s + 1) / n)
			var shift := root - tgt[0]
			var old := pos.duplicate()
			pos[0] = root
			for i in range(1, N):
				# a mola aponta para onde o corte levaria este nó a partir do nó de cima
				var want := (pos[i - 1] + tgt[i] - tgt[i - 1]).lerp(tgt[i] + shift, 0.35)
				var a := Vector3(0, -9.8, 0) + (Cloth.wind - vel[i]) * drag + (want - pos[i]) * back + (want - pos[i]).normalized() * minf(9.8, (want - pos[i]).length() * 60.0)
				vel[i] = (vel[i] + a * STEP) * keep
				pos[i] += vel[i] * STEP
			for it in 2:
				for i in range(1, N):
					var d := (pos[i] - pos[i - 1]).normalized()
					if i > 1:
						# o feixe de fios não dobra em quina: de um nó para o outro a curva é no máximo de uns 15 graus
						var e0 := (pos[i - 1] - pos[i - 2]).normalized()
						var r0 := (tgt[i - 1] - tgt[i - 2]).angle_to(tgt[i] - tgt[i - 1])
						var an := e0.angle_to(d)
						var mx := 0.24 + r0
						if an > mx and an < 3.1:
							d = e0.slerp(d, mx / an)
					pos[i] = pos[i - 1] + d * tgt[i].distance_to(tgt[i - 1])
					for c in BODY.size():
						var o := Geometry3D.get_closest_point_to_segment(pos[i], ca[c], cb[c])
						var r := lim[i * BODY.size() + c]
						var e := pos[i] - o
						if e.length_squared() < r * r:
							pos[i] = o + e.normalized() * r
			for i in N:
				vel[i] = ((pos[i] - old[i]) / STEP).limit_length(25.0)
	else:
		# menos que um passo: a corrente anda junto com a cabeça
		for i in N:
			pos[i] += tgt[0] - from
	h["x"] = pos
	h["v"] = vel
	var inv := x.affine_inverse()
	var no_p := PackedVector3Array()
	var no_r := PackedVector3Array()
	for i in N:
		no_p.append(inv * pos[i])
		no_r.append(skin * rest[i])
	var no_q := PackedVector4Array()
	for i in N:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, N - 1)
		var a := (no_r[i1] - no_r[i0]).normalized()
		var b := (no_p[i1] - no_p[i0]).normalized()
		var q := Quaternion(a, b) if i > 0 and a.dot(b) > -0.999 else Quaternion.IDENTITY
		no_q.append(Vector4(q.x, q.y, q.z, q.w))
	mat.set_shader_parameter("no_p", no_p)
	mat.set_shader_parameter("no_r", no_r)
	mat.set_shader_parameter("no_q", no_q)
	mat.set_shader_parameter("agito", clampf((vel[N / 2] - Cloth.wind).length() / 8.0, 0.0, 1.0))
