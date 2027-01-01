class_name MmaGlove
extends RefCounted
## Almofadas da luva de MMA: um painel no dorso e dois gomos por dedo, desenhados em volta do punho
## fechado e levados à mão aberta pelos próprios ossos. Cada gomo acompanha o seu dedo.
## Medidas em centímetros de uma mão de 12 cm do punho ao nó do dedo médio.

const HAND_CM := 11.98
## De lado a lado, em dedos: 0 no indicador, 3 no mínimo. Fora disso a almofada vira para a lateral.
const ACROSS := [-0.60, -0.55, -0.45, -0.32, -0.16, 0.0, 0.2, 0.36, 0.44, 0.5, 0.56, 0.64, 0.8,
	1.0, 1.2, 1.36, 1.44, 1.5, 1.56, 1.64, 1.8, 2.0, 2.2, 2.36, 2.44, 2.5, 2.56, 2.64, 2.8,
	3.0, 3.16, 3.32, 3.45, 3.55, 3.60]
## Do punho à ponta: 0 a 1 no dorso, 1 a 2 na volta do nó, 2 a 3 na primeira falange.
const ALONG := [0.0, 0.05, 0.13, 0.26, 0.45, 0.65, 0.85, 1.0, 1.05, 1.10, 1.18, 1.35, 1.55, 1.78, 2.0,
	2.14, 2.24, 2.30, 2.36, 2.48, 2.66, 2.80, 2.90, 2.96, 3.0]
const SIDE := 0.60 # quanto a almofada passa do centro do dedo de fora, em dedos

const DORSUM := 1.18 # do osso à pele do dorso
const KNUCKLE := 1.12
const FINGER := 0.86


static func _bump(d: float, w: float) -> float:
	return exp(-(d / w) * (d / w))


## Borda arredondada: sobe como um quarto de círculo e fica plana.
static func _round(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return sqrt(maxf(0.0, 1.0 - k * k))


## Espessura da espuma (cm) e o quanto o ponto está dentro de uma costura.
static func _foam(u: float, v: float) -> Vector2:
	var over := -u if u < 0.0 else maxf(0.0, u - 3.0)
	var gap := absf(fposmod(u + 0.5, 1.0) - 0.0)
	gap = minf(gap, 1.0 - gap)
	var seam := _bump(gap, 0.105) if over == 0.0 else 0.0
	seam *= 0.05 + 0.75 * smoothstep(0.95, 1.9, v)
	var fold := 0.34 * _bump(v - 1.10, 0.075) + 0.26 * _bump(v - 2.30, 0.055)
	var t := 1.05 + 0.50 * smoothstep(0.55, 1.5, v) - 0.10 * smoothstep(2.3, 3.0, v)
	t *= _round(v / 0.34) * _round((3.0 - v) / 0.20) * _round((1.0 - over / SIDE) / 0.75)
	return Vector2(t * (1.0 - seam) * (1.0 - fold), maxf(seam, fold * 2.2))


## O quadro da transmissão já grava a carga, o grau de abertura e a
## pegada de cada mão. A mesma curva serve no avanço e na reprise
## invertida, inclusive se o jogador saltar para o meio do impacto.
static func response(r: Rig2D) -> Vector4:
	var left := r.hand_near if r.dir > 0.0 else r.hand_far
	var right := r.hand_far if r.dir > 0.0 else r.hand_near
	return Vector4(_pressure(left), _pressure(right), _closed(left), _closed(right))


static func _closed(state: Vector3) -> float:
	return 1.0 - clampf(maxf(state.x, .65 * state.y) * (1.0 - state.z), 0., 1.)


static func _pressure(state: Vector3) -> float:
	# Espuma progressiva. Com pouca carga cede fácil, depois endurece.
	# No apoio de palma o forro absorve quase todo o peso.
	var force := clampf(state.z, 0., 1.)
	return (force * 1.58 / (1. + .58 * force)) * lerpf(.10, 1., _closed(state))


## Deslocamento em cm para a carga máxima. A espuma sobre o indicador
## e o médio recebe mais peso. A borda livre se expande junto à dobra,
## enquanto a linha de costura e o dorso do punho permanecem imóveis.
static func _deflection(u: float, row: float, foam: Vector2) -> float:
	var strip := smoothstep(-.57, .0, u) * (1. - smoothstep(2.75, 3.57, u))
	var load := strip * (1. - .43 * smoothstep(1.15, 3.25, u))
	var contact := smoothstep(1.18, 1.88, row) * (1. - smoothstep(2.14, 2.91, row))
	var edge := _bump(row - .86, .23) + .82 * _bump(row - 2.79, .135)
	# Nos canais entre os dedos a normal aponta para o gomo vizinho.
	# Limitar a flexão ali evita virar um gomo por dentro do outro.
	var gap := absf(fposmod(u, 1.) - .5) if u > 0. and u < 3. else .5
	var seam := lerpf(1., smoothstep(.05,.40,gap), smoothstep(1.,1.55,row))
	return foam.x * load * seam * (.074 * edge - .31 * contact)


static func _spline(a: Array[Vector3], u: float) -> Vector3:
	var f := clampf(u, 0.0, 3.0)
	var i := mini(int(f), 2)
	var before: Vector3 = a[0] * 2.0 - a[1] if i == 0 else a[i - 1]
	var after: Vector3 = a[3] * 2.0 - a[2] if i == 2 else a[i + 2]
	return a[i].cubic_interpolate(a[i + 1], before, after, f - i)


## Acrescenta as almofadas dos dois lados aos vetores da malha da luva.
static func pads(body: Human3D, arr: Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var cc: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var tri: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cols := ACROSS.size()
	for s in 2:
		var hand := Human3D.B_HAND + s
		var home := body.rests[hand]
		var back := home.affine_inverse()
		var k := float(body.rest_len[hand]) / HAND_CM
		# Ossos no punho fechado, vistos da mão.
		var skin: Array[Transform3D] = [Transform3D.IDENTITY]
		var root: Array[Vector3] = []
		var tip: Array[Vector3] = []
		for f in range(1, 5):
			var id := Human3D.B_FING + s * 15 + f * 3
			var pose := Transform3D(Basis(body._fist[s * 15 + f * 3]), body.skel.get_bone_rest(id).origin)
			root.append(pose.origin)
			tip.append(pose * body.skel.get_bone_rest(id + 1).origin)
			skin.append(home * pose * body._inv[id])
		var turn := signf(root[0].z - root[3].z)
		var first := v.size()
		var spots := PackedVector3Array()
		var face := PackedVector3Array()
		var dent := PackedFloat32Array()
		for row: float in ALONG:
			for u: float in ACROSS:
				var a := _spline(root, u)
				var b := _spline(tip, u)
				var out := Vector3.RIGHT
				var p: Vector3
				if row <= 1.0:
					p = Vector3(a.x * row + DORSUM * k, a.y * (0.40 + 0.60 * row), a.z * (0.80 + 0.20 * row))
				elif row <= 2.0:
					var t := row - 1.0
					out = Vector3(cos(t * PI * 0.5), sin(t * PI * 0.5), 0.0)
					var radius := lerpf(DORSUM, FINGER, t)
					p = a + out * (radius + (KNUCKLE - radius) * 4.0 * t * (1.0 - t)) * k
				else:
					var t := row - 2.0
					var drop := smoothstep(0.80, 1.0, t)
					p = a + (b - a) * (t * 0.97) + Vector3.UP * (FINGER - 0.55 * drop) * k
					out = Vector3(-0.55 * drop, 1.0 - 0.25 * drop, 0.0).normalized()
				var over := u if u < 0.0 else maxf(0.0, u - 3.0)
				if over != 0.0:
					var angle := absf(over) / SIDE * PI * 0.5
					var way := Vector3.BACK * turn * -signf(over)
					p += way * (sin(angle) * 0.74 * k) - out * ((1.0 - cos(angle)) * 1.30 * k)
					out = out * cos(angle) + way * sin(angle)
				var foam := _foam(u, row)
				spots.append(p + out * (foam.x * k))
				face.append(out)
				dent.append(_deflection(u, row, foam) * k / body.unit)
				c.append(Color(1.0 - clampf(foam.y, 0.0, 1.0), float(s), 0.0, 1.0))
				uv.append(Vector2((u + SIDE) / (3.0 + 2.0 * SIDE), row / 3.0))
		for row in ALONG.size():
			for col in cols:
				var i := row * cols + col
				var up := spots[i + (cols if row < ALONG.size() - 1 else 0)] - spots[i - (cols if row > 0 else 0)]
				var side := spots[i + (1 if col < cols - 1 else 0)] - spots[i - (1 if col > 0 else 0)]
				var normal := up.cross(side).normalized()
				if normal.dot(face[i]) < 0.0:
					normal = -normal
				# Peso: o painel é da mão, o gomo é do dedo e a volta do nó divide os dois.
				var bend := smoothstep(1.0, 2.0, ALONG[row])
				var at := clampf(ACROSS[col], 0.0, 3.0)
				var f := mini(int(at), 2)
				var next := smoothstep(0.40, 0.60, at - f)
				var share := [1.0 - bend, bend * (1.0 - next), bend * next]
				var which := [0, f + 1, f + 2]
				var mix := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
				for q in 3:
					if share[q] > 0.0:
						var m := skin[which[q]]
						mix.basis.x += m.basis.x * share[q]
						mix.basis.y += m.basis.y * share[q]
						mix.basis.z += m.basis.z * share[q]
						mix.origin += m.origin * share[q]
				v.append(mix.affine_inverse() * (home * spots[i]))
				n.append((mix.basis.transposed() * (home.basis * normal)).normalized())
				var q := spots[i] / body.unit
				# W livre nas almofadas. Guardar a folga em decímetros no
				# próprio ponto evita remontar a malha durante a luta.
				cc.append_array([q.z, q.y, q.x, dent[i]])
				var base := Human3D.B_FING + s * 15
				bones.append_array(PackedInt32Array([hand, base + f * 3 + 3, base + f * 3 + 6, 0]))
				weights.append_array(PackedFloat32Array([share[0], share[1], share[2], 0.0]))
				if row < ALONG.size() - 1 and col < cols - 1:
					var o := first + i
					# O lado espelhado inverte o sentido dos triângulos.
					if turn > 0.0:
						tri.append_array(PackedInt32Array([o, o + cols, o + 1, o + 1, o + cols, o + cols + 1]))
					else:
						tri.append_array(PackedInt32Array([o, o + 1, o + cols, o + 1, o + cols + 1, o + cols]))
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cc
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = tri
