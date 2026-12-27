extends RefCounted


const MO = preload("res://scripts/actors/body/mesh_out.gd")


static func _split(o: MO, seen: Dictionary, a: int, b: int, bottom: float) -> int:
	var v := o.verts[a]
	var u := o.verts[b]
	if minf(v.y, u.y) < bottom or v.distance_squared_to(u) < 0.000009:
		return -1
	var key := (mini(a, b) << 32) | maxi(a, b)
	if seen.has(key): return seen[key]
	var na := o.norms[a]
	var nb := o.norms[b]
	var diff := u - v
	var offset := (nb * diff.dot(nb) - na * diff.dot(na)) * (0.125 * smoothstep(0.0, 0.8, na.dot(nb)))
	var center := (v + u) * 0.5 + offset.limit_length(0.00185)
	var n := (na + nb).normalized()
	var weights := {}
	for i in [a * 4, b * 4]:
		for j in 4:
			var at: int = i + j
			if o.weights[at] <= 0: break
			var bone := o.bones[at]
			weights[bone] = weights.get(bone, 0.0) + o.weights[at]
	var bw := []
	for bone: int in weights: bw.append([bone, weights[bone]])
	if bw.size() > 4: bw.sort_custom(func(x, y): return x[1] > y[1])
	var id := o.add(center, n, o.cols[a].lerp(o.cols[b], 0.5), int(o.uvs[a].x), o.uv2s[a].lerp(o.uv2s[b], 0.5), bw)
	o.uvs[id] = o.uvs[a]
	for k in 4:
		o.lay_top[4 * id + k] = (o.lay_top[4 * a + k] + o.lay_top[4 * b + k]) * 0.5
		o.lay_bot[4 * id + k] = (o.lay_bot[4 * a + k] + o.lay_bot[4 * b + k]) * 0.5
	seen[key] = id
	return id


static func _fan(ids: PackedInt32Array, a: int, b: int, c: int, ab: int, ca: int) -> void:
	if ca < 0:
		ids.append_array(PackedInt32Array([a, ab, c, ab, b, c]))
	else:
		ids.append_array(PackedInt32Array([a, ab, ca, ab, b, c, ca, ab, c]))


static func refine(o: MO, count: int, bottom: float) -> int:
	var seen := {}
	var old := o.idx
	var ids := PackedInt32Array()
	for t in range(0, count, 3):
		var a := old[t]
		var b := old[t + 1]
		var c := old[t + 2]
		var ab := _split(o, seen, a, b, bottom)
		var bc := _split(o, seen, b, c, bottom)
		var ca := _split(o, seen, c, a, bottom)
		if ab < 0 and bc < 0 and ca < 0:
			ids.append(a)
			ids.append(b)
			ids.append(c)
		elif ab >= 0 and bc >= 0 and ca >= 0:
			ids.append_array(PackedInt32Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
		elif ab >= 0 and bc < 0:
			_fan(ids, a, b, c, ab, ca)
		elif bc >= 0 and ca < 0:
			_fan(ids, b, c, a, bc, ab)
		else:
			_fan(ids, c, a, b, ca, bc)
	ids.append_array(old.slice(count))
	o.idx = ids
	return seen.size()
