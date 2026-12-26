extends RefCounted
## Torção do nó e duas pontas do obi no mesmo desenho e na mesma
## simulação do casaco. Não cria outro material nem depende de TIME.

const ROWS := 15
const WIDTH := 7
const COUNT := 5
const TAG := "cima_gi"


## Só a posição das fitas depende do corpo. A vizinhança da simulação,
## os índices e os pesos do osso são compartilhados por todos os quimonos.
static func topology(coat: Dictionary) -> Dictionary:
	var start: int = coat.n
	var n := start + COUNT * ROWS * WIDTH
	var idx: PackedInt32Array = coat.idx.duplicate()
	var bones: PackedInt32Array = coat.bones.duplicate()
	var weights: PackedFloat32Array = coat.weights.duplicate()
	var skin: PackedByteArray = coat.skin.duplicate()
	var adj: PackedInt32Array = coat.adj.to_int32_array()
	var old := idx.size()
	skin.resize(n * 8)
	for strip in COUNT:
		for row in ROWS:
			for col in WIDTH:
				var i := start + strip * ROWS * WIDTH + row * WIDTH + col
				# A raiz da faixa acompanha o baixo ventre, entre o
				# quadril e a lombar. As pontas cedem ao próprio peso.
				var leg := 16 if strip == 0 else 13
				var follow := 0.54 * smoothstep(0.16, 0.91, float(row) / (ROWS - 1)) if strip < 2 else 0.0
				bones.append_array([0, 1, leg, 0])
				weights.append_array([0.75 - follow, 0.25, follow, 0.0])
				skin[i * 8 + 1] = 1
				skin[i * 8 + 2] = leg
				skin[i * 8 + 4] = 191 - roundi(follow * 255.0)
				skin[i * 8 + 5] = 64
				skin[i * 8 + 6] = roundi(follow * 255.0)
				if row < ROWS - 1 and col < WIDTH - 1:
					idx.append_array([i, i+1, i+WIDTH, i+1, i+WIDTH+1, i+WIDTH])
	var extra := PackedInt32Array()
	extra.resize((n - start) * 16)
	extra.fill(-1)
	var count := PackedInt32Array()
	count.resize(n - start)
	for k in range(old, idx.size(), 3):
		for j in 3:
			var at := idx[k + j] - start
			var dest := at * 16 + count[at] * 2
			extra[dest] = idx[k + (j + 1) % 3]
			extra[dest + 1] = idx[k + (j + 2) % 3]
			count[at] += 1
	adj.append_array(extra)
	return {"idx":idx, "bones":bones, "weights":weights, "skin":skin, "adj":adj.to_byte_array(), "n":n}


static func sew(pos: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		a0: PackedVector4Array, a1: PackedVector4Array, sim: PackedVector4Array, measurements: Dictionary) -> void:
	var u := float(measurements["H"]) / 1.75
	var torso := float(measurements["torso"])
	var crotch := float(measurements["crotch"])
	var center_y := crotch + 0.24 * torso
	# Medida sobre o próprio casaco, depois da subdivisão. As pontas
	# partem do nó e contornam o quadril por fora da aba do quimono.
	var front := PackedFloat32Array()
	front.resize(ROWS)
	var depth := 0.0
	for i in pos.size():
		var p := pos[i]
		if absf(p.x) > 0.117 * u or p.z < 0.0:
			continue
		if absf(center_y - p.y) < 0.022 * u and absf(p.x) < 0.037 * u:
			depth = maxf(depth, p.z)
		var k := roundi((center_y - p.y) / (0.236 * u) * (ROWS - 1))
		if k >= 0 and k < ROWS:
			front[k] = maxf(front[k], p.z)
	for i in range(1, ROWS):
		front[i] = maxf(front[i], front[i - 1] - 0.006 * u)
	for i in range(ROWS - 2, -1, -1):
		front[i] = maxf(front[i], front[i + 1] - 0.006 * u)
	# O nó nasce na própria volta da faixa. A parte mais saliente
	# da aba serve só de apoio às pontas, nunca ao centro do nó.
	if depth <= 0.0:
		depth = front[0]
	for strip in COUNT:
		var knot := strip >= 2
		var side := -1.0 if strip % 2 == 0 else 1.0
		for row in ROWS:
			var t := float(row) / (ROWS - 1)
			var path: Vector3
			var wide: Vector3
			if strip == 4:
				# A volta horizontal entra na cintura dos dois lados,
				# por baixo do nó. O perfil mostra a dobra da amarração
				# mesmo se a lombar girar em relação ao quadril.
				var x := (0.5 - t) * 0.108
				path = Vector3(x, -0.002, -0.018 + 0.039 * sin(t * PI))
				wide = Vector3(0.0, -0.019, 0.0)
			elif knot:
				var d := (t - 0.5) * 0.045
				var loop := sin(t * PI)
				path = Vector3(-side * d * 0.78, -d, -0.010 + (0.036 + 0.005 * side) * loop)
				wide = Vector3(1.0, -side * 0.78, 0.0).normalized() * (0.015 + 0.006 * loop)
			else:
				var drop := 0.218 + side * 0.011
				var reach := 0.079 + side * 0.015
				var x := 0.009 + reach * (1.0 - exp(-3.2 * t))
				var y := 0.008 - drop * (0.48 * t + 0.52 * t * t)
				var h := maxf(front[row] - depth, -0.010 * u) / u
				# A raiz entra por dentro da dobra central. A ponta
				# cai junto da aba solta, sem uma segunda curva no ar.
				var root := smoothstep(0.0, 0.36, t)
				var z := lerpf(0.006, 0.013, root) + 0.007 * sin(t * PI)
				path = Vector3(side * x, y, z + h * root + 0.002 * side)
				wide = Vector3(drop * (0.48 + 1.04 * t), side * reach * 3.2 * exp(-3.2 * t), -0.046 * side * sin(PI * t)).normalized() * 0.022
			for col in WIDTH:
				var s := float(col) / (WIDTH - 1)
				var across := s * 2.0 - 1.0
				var p := path + wide * across
				p.z += (0.007 if knot else 0.0028) * (1.0 - pow(across, 4.0))
				p = Vector3(0, center_y, depth) + p * u
				pos.append(p)
				uv.append(Vector2(s, t))
				uv2.append(Vector2(-2.0 if knot else -1.0, 0.0))
				a0.append(Vector4(p.x / float(measurements["sh_x"]), p.z - float(measurements["neck_z"]), 0.0, 0.0))
				a1.append(Vector4(0, 0, (p.y - crotch) / torso, 0))
				var free := 0.0 if knot else 0.048 * u * smoothstep(0.13, 1.0, t)
				var contact := 0.0 if knot else floorf(76.0 * smoothstep(0.29, 0.73, t))
				sim.append(Vector4(p.x, p.y, p.z, free))
				sim.append(Vector4(0, 0, 0, contact + 0.021))
