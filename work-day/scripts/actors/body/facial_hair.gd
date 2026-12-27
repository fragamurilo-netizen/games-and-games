extends RefCounted
## Fios que quebram a silhueta da barba. Cada raiz pertence a um triângulo
## da pele já deformada e acompanha os ossos da face durante a fala.
const MO := preload("res://scripts/actors/body/mesh_out.gd")
const SHORT_HAIR := 9
const MAX_STRANDS := 620


static func grow(o: MO, triangles: PackedInt32Array, mouth: Vector3, color: Color, length: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Distribuição por área antes de gerar os fios. Ao atingir o limite,
	# o queixo e os dois lados do rosto ainda recebem a mesma densidade.
	var cumulative := PackedFloat32Array()
	var total := 0.0
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		var ab := o.verts[b] - o.verts[a]
		var ac := o.verts[c] - o.verts[a]
		var area := 0.5 * ab.cross(ac).length()
		var density := (o.lay_top[4 * a] + o.lay_top[4 * b] + o.lay_top[4 * c]) / 3.0
		total += minf(8.0, area * 81500.0 * density)
		cumulative.append(total)
	var count := mini(MAX_STRANDS, roundi(total))
	if count == 0:
		return
	var offset := rng.randf()
	var emitted := 0
	for patch in cumulative.size():
		var next := mini(count, floori(offset + cumulative[patch] * count / total))
		var n := next - emitted
		if n < 1:
			continue
		emitted = next
		var i := patch * 3
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		var ab := o.verts[b] - o.verts[a]
		var ac := o.verts[c] - o.verts[a]
		for j in n:
			var u := rng.randf()
			var v := rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var root := o.verts[a] + ab * u + ac * v
			var normal := (o.norms[a] * (1.0 - u - v) + o.norms[b] * u + o.norms[c] * v).normalized()
			var stache := root.y > mouth.y - 0.003 and absf(root.x) < 0.033
			var sweep := 0.61 if stache else -0.21
			var down := Vector3(sweep * signf(root.x) + rng.randf_range(-0.19, 0.19), -1, 0)
			var tangent := down.slide(normal).normalized()
			var side := normal.cross(tangent)
			if side.length_squared() < 0.1:
				continue
			var extent := minf(0.0044 if stache else 0.009, length * 0.55 + 0.002) * rng.randf_range(0.58, 1.28)
			var width := minf(extent * 0.15, rng.randf_range(0.00022, 0.00049))
			var tip := root + (tangent + normal * rng.randf_range(0.23, 0.55)) * extent
			var strand := color.darkened(rng.randf_range(0.04, 0.21))
			if rng.randf() < 0.21:
				strand = color.lightened(0.105)
			# Ossos da raiz dominante, sem interpolar o maxilar do outro lado da boca.
			var anchor := a if 1.0 - u - v >= maxf(u, v) else (b if u >= v else c)
			var weights := []
			for k in range(4 * anchor, 4 * anchor + 4):
				if o.weights[k] > 0:
					weights.append([o.bones[k], o.weights[k]])
			var p := root - normal * 0.00012
			var uv := Vector2(root.x, -root.y)
			var first := o.add(p - side * width, normal, strand, SHORT_HAIR, uv, weights)
			o.add(p + side * width, normal, strand, SHORT_HAIR, uv + Vector2(width * 2, 0), weights)
			o.add(tip, normal, strand.lightened(0.025), SHORT_HAIR, uv + Vector2(width, extent), weights)
			o.tri(first, first + 1, first + 2)
