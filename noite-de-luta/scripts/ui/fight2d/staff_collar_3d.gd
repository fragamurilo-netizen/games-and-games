extends RefCounted
## Gola da camisa polo do árbitro: pé de gola em volta do pescoço e a aba dobrada por fora, com duas pontas
## na frente e um vivo claro na borda. Nasce dos pontos da própria camisa, então sobe, torce e baixa com o ombro.

const STEPS := 34
## Meia abertura da frente, em radianos.
const OPEN := 0.17
## Perfil da peça: [afastamento do pescoço, altura, para dentro]. Do pé, por dentro, até a borda da aba.
const RIM := 0.86


static func make(d: HumanData, p: PackedVector3Array, ns: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, unit: float, cloth: Color, edge: Color) -> Array:
	var pool := PackedInt32Array()
	var seen := {}
	for i in d.tris["cloth"]:
		var q := d.rpos[i]
		if seen.has(q):
			continue
		seen[q] = true
		var g := d.pos[q]
		if g.y > 4.5 and absf(g.z) < 2.0 and absf(d.cloth[q].x) < 0.5:
			pool.append(q)
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var idx := PackedInt32Array()
	var rows := 8
	for s in STEPS + 1:
		var ang := lerpf(OPEN, TAU - OPEN, float(s) / STEPS)
		var front := smoothstep(0.55, 1.0, cos(ang))
		var tip := exp(-pow((absf(wrapf(ang, -PI, PI)) - 0.36) / 0.20, 2.0))
		var foot := _at(d, p, ns, pool, ang, RIM)
		var far := _at(d, p, ns, pool, ang, RIM + 0.31 + 0.24 * tip)
		var mid := _at(d, p, ns, pool, ang, RIM + 0.17 + 0.09 * tip)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var high := lerpf(0.40, 0.13, front)
		var a: Vector3 = foot[0] - out * 0.02 * unit
		var top: Vector3 = foot[0] + (Vector3.UP * high - out * 0.10 * (1.0 - front)) * unit
		var roll: Vector3 = top + (out * 0.09 - Vector3.UP * 0.02) * unit
		var over: Vector3 = (mid[0] as Vector3) + ((mid[1] as Vector3) * 0.25 + Vector3.UP * 0.03) * unit
		var low: Vector3 = (far[0] as Vector3) + (far[1] as Vector3) * 0.175 * unit
		var trim_at: Vector3 = over.lerp(low, 0.80)
		var under: Vector3 = (far[0] as Vector3) + (far[1] as Vector3) * 0.10 * unit
		var line := [a, top + out * 0.015 * unit, roll, over, trim_at, trim_at, low, under]
		var paint := [cloth.darkened(0.35), cloth.darkened(0.1), cloth, cloth, cloth, edge, edge, cloth.darkened(0.5)]
		# As duas pontas da frente também levam o vivo.
		if s == 0 or s == STEPS:
			paint = [cloth.darkened(0.35), cloth, cloth, cloth, cloth, edge, edge, edge]
		for k in rows:
			v.append(line[k])
			c.append(paint[k])
			var near: int = foot[2] if k < 3 else far[2]
			bs.append_array(bones.slice(near * 4, near * 4 + 4))
			ws.append_array(weights.slice(near * 4, near * 4 + 4))
		if s < STEPS:
			for k in rows - 1:
				var o := s * rows + k
				idx.append_array([o, o + rows, o + 1, o + 1, o + rows, o + rows + 1])
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, idx.size(), 3):
		var face := (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]])
		for k in 3:
			n[idx[i + k]] += face
	# A costura do vivo tem dois pontos no mesmo lugar: a luz passa por ela sem degrau.
	for s in STEPS + 1:
		var o := s * rows
		var both := n[o + 4] + n[o + 5]
		n[o + 4] = both
		n[o + 5] = both
	for i in n.size():
		n[i] = -n[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Ponto da camisa a esta distância do pescoço, na mesma medida que desenha a gola: [lugar, normal, ponto mais perto].
static func _at(d: HumanData, p: PackedVector3Array, ns: PackedVector3Array, pool: PackedInt32Array, ang: float, far: float) -> Array:
	var x := cos(ang) * far
	var goal := Vector2(0.12 + (x / 1.3 if x < 0.0 else x), sin(ang) * far)
	var best := -1
	var least := INF
	var spot := Vector3.ZERO
	var normal := Vector3.ZERO
	var total := 0.0
	for q in pool:
		var g := d.pos[q]
		# No peito a camisa desce quase na vertical: a altura também conta, para não pegar a barriga.
		var gap := Vector2(g.x, g.z).distance_squared_to(goal) + 0.10 * pow(maxf(0.0, 5.2 - g.y), 2.0)
		if gap < least:
			least = gap
			best = q
		if gap < 0.16:
			var w := 1.0 / pow(gap + 0.004, 2.0)
			spot += p[q] * w
			normal += ns[q] * w
			total += w
	if total <= 0.0:
		return [p[best], ns[best], best]
	return [spot / total, normal.normalized(), best]


static func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.86
	m.metallic_specular = 0.22
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
