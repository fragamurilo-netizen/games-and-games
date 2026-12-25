extends Node
## Gera o público (assets/publico): pessoas de verdade a partir do mesmo corpo dos atletas, com roupa
## comum, simplificadas em três níveis de detalhe, e as poses sentada, aplaudindo e comemorando numa
## textura (posição e normal por vértice). Rodar: bash tools/run.sh gen_crowd

const Bn := preload("res://scripts/athlete/bones.gd")
const OUT := "res://assets/publico/"
## Partes na cor do vértice (R * 10): 0 pele, 1 camisa, 2 calça, 3 cabelo, 4 tênis, 5 boca, 6 acessório, 7 olho
const V := [
	{"sexo": "m", "altura": 1.78, "musculo": 0.45, "gordura": 0.42, "manga": 0.42, "folga": 1.1, "cab": "curto"},
	{"sexo": "f", "altura": 1.65, "musculo": 0.35, "gordura": 0.40, "manga": 0.36, "folga": 0.8, "cab": "longo"},
	{"sexo": "m", "altura": 1.74, "musculo": 0.40, "gordura": 0.85, "manga": 0.46, "folga": 1.3, "cab": "bone", "idade": 48},
	{"sexo": "f", "altura": 1.68, "musculo": 0.35, "gordura": 0.35, "manga": 0.98, "folga": 1.2, "cab": "rabo"},
	{"sexo": "m", "altura": 1.82, "musculo": 0.55, "gordura": 0.35, "manga": 0.98, "folga": 1.5, "cab": "cheio"},
	{"sexo": "f", "altura": 1.60, "musculo": 0.30, "gordura": 0.75, "manga": 0.42, "folga": 1.0, "cab": "chanel", "idade": 45},
	{"sexo": "m", "altura": 1.72, "musculo": 0.40, "gordura": 0.55, "manga": 0.40, "folga": 1.2, "cab": "careca", "idade": 55},
	{"sexo": "f", "altura": 1.70, "musculo": 0.40, "gordura": 0.38, "manga": 0.20, "folga": 0.7, "cab": "coque"},
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	AthleteBody.warm_up()
	Clips.load_all()
	for i in V.size():
		_make(i, V[i])
	get_tree().quit()


func _make(vi: int, d: Dictionary) -> void:
	var spec := {"sexo": d["sexo"], "idade": d.get("idade", 28), "altura": d["altura"], "musculo": d["musculo"], "gordura": d["gordura"], "pele": "#c98f64", "cabelo": "",
		"folga_cima": d["folga"], "folga_baixo": 1.0, "tenis": true, "busto": -0.1}
	var built := AthleteBody.build(spec)
	var L: Dictionary = built["L"]
	var kit: Dictionary = Kits.make("futebol", {"pais": "BRA", "sexo": d["sexo"], "num": 1})[1]
	var S: Array = built["surfaces"]
	var img := (load("res://assets/humanos/makehuman/pele_%s_%s.png" % ["meia" if int(spec["idade"]) > 34 else "jovem", d["sexo"]]) as Texture2D).get_image()
	# grupos: nome -> {v: [[pos, nrm, bones, weights, cor]], idx, alvo de triângulos por nível}
	var G: Array = []
	var skin: Array = S[0]["arrays"]
	var c0: PackedFloat32Array = skin[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = skin[Mesh.ARRAY_CUSTOM1]
	var sc: PackedColorArray = skin[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = skin[Mesh.ARRAY_TEX_UV]
	var pos: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var manga := float(d["manga"])
	var eye_y := float(L["eye_y"])
	var hc: Vector3 = L["head"]
	var bald: bool = d["cab"] == "careca"
	var tone := func(r: int) -> Color:
		var u := uv[r]
		var px := img.get_pixel(clampi(int(u.x * img.get_width()), 0, img.get_width() - 1), clampi(int((1.0 - u.y) * img.get_height()), 0, img.get_height() - 1))
		var lum := clampf(pow(px.get_luminance() * 2.0, 1.6), 0.3, 1.3) * 0.75
		var part := 0.0
		if sc[r].r > 0.5:
			part = 0.5
		var p := pos[r]
		if c0[r * 4 + 3] > 0.5 and p.z > hc.z + 0.04:
			var ex := absf(absf(p.x) - 0.031)
			if absf(p.y - (eye_y + 0.019)) < 0.006 and ex < 0.021:
				part = 0.3
				lum = 0.5
			elif absf(p.y - eye_y) < 0.008 and ex < 0.013:
				lum *= 0.45
		if not bald and sc[r].b > 0.55:
			part = 0.3
		return Color(part, lum, 0, 1)
	G.append(_group(skin, func(r: int) -> bool: return c0[r * 4 + 3] > 0.35 or (c1[r * 4 + 2] > 0.93 and c0[r * 4 + 2] < 0.5), tone, [1300, 420, 110]))
	G.append(_group(skin, func(r: int) -> bool: return c0[r * 4 + 2] > 0.5 and c1[r * 4] > manga - 0.06, tone, [900, 260, 60]))
	var top: Array = S[1]["arrays"]
	var t0: PackedFloat32Array = top[Mesh.ARRAY_CUSTOM0]
	var t1: PackedFloat32Array = top[Mesh.ARRAY_CUSTOM1]
	G.append(_group(top, func(r: int) -> bool:
		if t0[r * 4 + 3] > 0.5:
			return false
		if t0[r * 4 + 2] > 0.5:
			return t1[r * 4] < manga
		var neck := 0.985 - (0.09 if t0[r * 4 + 1] > 0.0 else 0.02) * (1.0 - pow(clampf(absf(t0[r * 4]) / 0.42, 0, 1), 2.0))
		return t1[r * 4 + 2] > 0.02 and t1[r * 4 + 2] < neck,
		func(r: int) -> Color: return Color(0.1, 1.0, clampf(t1[r * 4 + 2], 0, 1), clampf(absf(t0[r * 4]) * 0.8, 0, 1) if t0[r * 4 + 2] < 0.5 else 1.0), [900, 320, 110]))
	var bot: Array = S[2]["arrays"]
	var b0: PackedFloat32Array = bot[Mesh.ARRAY_CUSTOM0]
	var b1: PackedFloat32Array = bot[Mesh.ARRAY_CUSTOM1]
	G.append(_group(bot, func(r: int) -> bool: return b0[r * 4 + 2] < 0.5 and b0[r * 4 + 3] < 0.5 and b1[r * 4 + 2] < 0.34 and b1[r * 4 + 1] < 0.99 and b1[r * 4 + 3] > -0.6,
		func(r: int) -> Color: return Color(0.2, 1.0, clampf(b1[r * 4 + 1], 0, 1), 1), [700, 240, 90]))
	for q in range(3, S.size()):
		if str(S[q]["mat"]) == "tenis":
			var sh: Array = S[q]["arrays"]
			var sp: PackedVector3Array = sh[Mesh.ARRAY_VERTEX]
			G.append(_group(sh, func(_r: int) -> bool: return true, func(r: int) -> Color: return Color(0.4, 0.55 if sp[r].y < 0.018 else 1.0, 0, 1), [260, 90, 30]))
	var hr := _hair(str(d["cab"]), skin, L)
	if not hr.is_empty():
		G.append(hr)
	# junta tudo
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var idx := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for g: Dictionary in G:
		var map := {}
		for l in 3:
			for i: int in (g["lod"] as Array)[l]:
				if not map.has(i):
					map[i] = P.size()
					P.append(g["p"][i])
					N.append(g["n"][i])
					C.append(g["c"][i])
					for k in 4:
						B.append(g["b"][i * 4 + k])
						W.append(g["w"][i * 4 + k])
				idx[l].append(map[i])
	# poses
	var a := Athlete.create(spec, kit, built)
	add_child(a)
	a._blend_len = 0.0
	var s := a.hip_h / 0.95
	var F := -0.30                       # piso do degrau; o assento fica em 0.06
	var sit := {"hip": Vector3(0, 0.16, -0.02), "rot": Vector3(-10, 0, 0), "fl": Vector3(0.13, F + 0.085, 0.36), "fr": Vector3(-0.13, F + 0.085, 0.34), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1),
		"flp": Vector3(0.2, 1, 0.5), "frp": Vector3(-0.2, 1, 0.5)}
	var st := {"hip": Vector3(0, F + 0.94 * s, 0.14), "fl": Vector3(0.12, F + 0.085, 0.20), "fr": Vector3(-0.12, F + 0.085, 0.16), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}
	var mk := func(base: Dictionary, o: Dictionary) -> Dictionary:
		var r := base.duplicate()
		r.merge(o, true)
		return r
	var y0 := 0.16
	var poses := [
		mk.call(sit, {"spine": Vector3(12, 0, 0), "head": Vector3(2, 0, 0), "hl": Vector3(0.13, y0 + 0.14, 0.34), "hr": Vector3(-0.13, y0 + 0.14, 0.34), "hlf": Vector3(-0.2, -0.2, 1), "hrf": Vector3(0.2, -0.2, 1), "hln": Vector3(0, -1, 0), "hrn": Vector3(0, -1, 0)}),
		mk.call(sit, {"rot": Vector3(18, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.05, y0 + 0.16, 0.56), "hr": Vector3(-0.05, y0 + 0.17, 0.56), "hlf": Vector3(-0.6, 0.1, 1), "hrf": Vector3(0.6, 0.1, 1), "hln": Vector3(-1, 0, -0.3), "hrn": Vector3(1, 0, -0.3)}),
		mk.call(sit, {"rot": Vector3(-2, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-2, 0, 0), "hl": Vector3(0.03, y0 + 0.42, 0.36), "hr": Vector3(-0.03, y0 + 0.42, 0.36), "hlf": Vector3(-0.15, 0.7, 0.8), "hrf": Vector3(0.15, 0.7, 0.8), "hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0)}),
		mk.call(sit, {"rot": Vector3(-2, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-2, 0, 0), "hl": Vector3(0.20, y0 + 0.44, 0.32), "hr": Vector3(-0.20, y0 + 0.44, 0.32), "hlf": Vector3(-0.1, 0.7, 0.8), "hrf": Vector3(0.1, 0.7, 0.8), "hln": Vector3(-1, 0, 0.2), "hrn": Vector3(1, 0, 0.2)}),
		mk.call(st, {"spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.38, F + 2.02 * s, 0.22), "hr": Vector3(-0.38, F + 2.02 * s, 0.22), "hlf": Vector3(0.2, 1, 0), "hrf": Vector3(-0.2, 1, 0), "hln": Vector3(-0.3, 0, 1), "hrn": Vector3(0.3, 0, 1)}),
		mk.call(st, {"spine": Vector3(4, 6, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.26, F + 1.72 * s, 0.34), "hr": Vector3(-0.34, F + 1.92 * s, 0.24), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.1), "hln": Vector3(-0.6, 0, 0.8), "hrn": Vector3(0.6, 0, 0.8)}),
		mk.call(st, {"spine": Vector3(3, 0, 0), "head": Vector3(-2, 0, 0), "hl": Vector3(0.27, F + 0.80 * s, 0.24), "hr": Vector3(-0.27, F + 0.80 * s, 0.24), "hlf": Vector3(0, -1, 0.3), "hrf": Vector3(0, -1, 0.3), "hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0)}),
		mk.call(st, {"spine": Vector3(5, 0, 0), "head": Vector3(-3, 0, 0), "hl": Vector3(0.03, F + 1.30 * s, 0.50), "hr": Vector3(-0.03, F + 1.30 * s, 0.50), "hlf": Vector3(-0.15, 0.7, 0.8), "hrf": Vector3(0.15, 0.7, 0.8), "hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0)}),
	]
	var nv := P.size()
	# última linha: posição em repouso, com a origem entre os olhos (o shader pinta rosto, dobras e roupa por ela)
	var im := Image.create(nv, poses.size() * 2 + 1, false, Image.FORMAT_RGBAH)
	for i in nv:
		im.set_pixel(i, poses.size() * 2, Color(P[i].x, P[i].y - eye_y, P[i].z - hc.z, 1))
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for pi in poses.size():
		a.grip = [0.85, 0.85] if pi == 5 else [0.15, 0.15]
		a.set_rig(poses[pi], 0.0)
		a._blend_len = 0.0
		a.advance(0.0)
		var X: Array[Transform3D] = []
		for b in a.sk.get_bone_count():
			X.append(a.sk.get_bone_global_pose(b) * a.sk.get_bone_global_rest(b).affine_inverse())
		for i in nv:
			var q := Vector3.ZERO
			var n := Vector3.ZERO
			for k in 4:
				var w := W[i * 4 + k]
				if w > 0.0:
					var t: Transform3D = X[B[i * 4 + k]]
					q += (t * P[i]) * w
					n += (t.basis * N[i]) * w
			n = n.normalized()
			im.set_pixel(i, pi * 2, Color(q.x, q.y, q.z, 1))
			im.set_pixel(i, pi * 2 + 1, Color(n.x, n.y, n.z, 1))
			box = box.expand(q)
	a.queue_free()
	var p0 := PackedVector3Array()
	var n0 := PackedVector3Array()
	var id := PackedVector2Array()
	for i in nv:
		var c := im.get_pixel(i, 0)
		var c2 := im.get_pixel(i, 1)
		p0.append(Vector3(c.r, c.g, c.b))
		n0.append(Vector3(c2.r, c2.g, c2.b))
		id.append(Vector2(i, 0))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p0
	arr[Mesh.ARRAY_NORMAL] = n0
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_TEX_UV] = id
	arr[Mesh.ARRAY_INDEX] = idx[0]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {0.012: idx[1], 0.040: idx[2]})
	mesh.custom_aabb = box.grow(0.25)
	ResourceSaver.save(mesh, OUT + "pessoa%d.res" % vi, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(im), OUT + "poses%d.res" % vi, ResourceSaver.FLAG_COMPRESS)
	print("pessoa %d: %d vértices, triângulos %d / %d / %d" % [vi, nv, idx[0].size() / 3, idx[1].size() / 3, idx[2].size() / 3])


## Recorta os triângulos de uma malha, une vértices iguais e gera os três níveis de detalhe.
func _group(arr: Array, keep: Callable, col: Callable, goal: Array) -> Dictionary:
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var tri: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var out := {"p": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "lod": []}
	var key := {}
	var map := {}
	var ix := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if not (keep.call(tri[t]) and keep.call(tri[t + 1]) and keep.call(tri[t + 2])):
			continue
		var e: Array = []
		for k in 3:
			var r := tri[t + k]
			if not map.has(r):
				var kk := Vector3i((pos[r] * 20000.0).round())
				if not key.has(kk):
					key[kk] = out["p"].size()
					out["p"].append(pos[r])
					out["n"].append(nrm[r])
					out["c"].append(col.call(r))
					for q in 4:
						out["b"].append(bo[r * 4 + q])
						out["w"].append(we[r * 4 + q])
				map[r] = key[kk]
			e.append(map[r])
		if e[0] != e[1] and e[1] != e[2] and e[0] != e[2]:
			ix.append_array(e)
	_lods(out, ix, goal)
	return out


func _lods(out: Dictionary, ix: PackedInt32Array, goal: Array) -> void:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out["p"]
	a[Mesh.ARRAY_NORMAL] = out["n"]
	a[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(180.0, 60.0, [])
	var L: Array = [ix]
	for l in im.get_surface_lod_count(0):
		L.append(im.get_surface_lod_indices(0, l))
	for g: int in goal:
		var best: PackedInt32Array = L[0]
		for l: PackedInt32Array in L:
			if absf(log(l.size() / 3.0 / g)) < absf(log(best.size() / 3.0 / g)):
				best = l
		out["lod"].append(best)


## Volume de cabelo preso à cabeça.
func _hair(kind: String, skin: Array, L: Dictionary) -> Dictionary:
	if kind == "careca":
		return {}
	var pos: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = skin[Mesh.ARRAY_NORMAL]
	var sc: PackedColorArray = skin[Mesh.ARRAY_COLOR]
	var hc: Vector3 = L["head"]
	var th := {"curto": 0.012, "cheio": 0.030, "bone": 0.010, "longo": 0.024, "rabo": 0.014, "chanel": 0.026, "coque": 0.014}[kind] as float
	var arr := skin.duplicate()
	var p2 := pos.duplicate()
	for i in pos.size():
		if sc[i].b > 0.02:
			var nz := sin(pos[i].x * 90.0) * sin(pos[i].y * 70.0 + 1.0) * sin(pos[i].z * 80.0) * 0.25
			p2[i] = pos[i] + nrm[i] * th * smoothstep(0.02, 0.9, sc[i].b) * (1.0 + nz)
	arr[Mesh.ARRAY_VERTEX] = p2
	var g := _group(arr, func(r: int) -> bool: return sc[r].b > 0.05, func(r: int) -> Color:
		return Color(0.3, 0.75 + 0.25 * sin(pos[r].x * 260.0 + pos[r].y * 90.0), 0, 1), [420, 140, 50])
	var top := -INF
	for p in pos:
		top = maxf(top, p.y)
	var R := (top - hc.y)
	var ctr := Vector3(0, hc.y + R * 0.55, hc.z + 0.005)
	var bd := {"p": PackedVector3Array(), "i": PackedInt32Array(), "c": []}
	if kind in ["longo", "chanel"]:
		# cortina que cai da nuca e dos lados
		var low := hc.y - (0.16 if kind == "longo" else 0.03)
		_grid(bd, 13, 8, func(u: float, v: float) -> Vector3:
			var an := lerpf(-2.35, 2.35, u)
			var y := lerpf(ctr.y + R * 0.40, low, v)
			var rr := R * (0.60 + 0.10 * sin(v * PI) + 0.10 * v) * (1.0 + 0.03 * sin(u * 40.0))
			return Vector3(sin(an) * rr * 0.92, y, ctr.z - cos(an) * rr * 0.98 - 0.02 * v), 0.3)
	elif kind == "rabo":
		_grid(bd, 9, 7, func(u: float, v: float) -> Vector3:
			var an := u * TAU
			var rr := 0.032 * sin(clampf(v * 0.9 + 0.12, 0, 1) * PI) + 0.004
			return Vector3(sin(an) * rr, ctr.y + R * 0.22 - v * 0.24, ctr.z - R * 0.72 - 0.05 * sin(v * PI) + cos(an) * rr), 0.3)
	elif kind == "coque":
		_grid(bd, 9, 7, func(u: float, v: float) -> Vector3:
			var an := u * TAU
			return Vector3(sin(an) * sin(v * PI) * 0.045, ctr.y + R * 0.42 + cos(v * PI) * 0.045, ctr.z - R * 0.72 + cos(an) * sin(v * PI) * 0.045), 0.3)
	elif kind == "bone":
		_grid(bd, 15, 5, func(u: float, v: float) -> Vector3:
			var an := u * TAU
			var e := v * PI * 0.52
			return Vector3(sin(an) * sin(e) * R * 0.70, ctr.y + R * 0.12 + cos(e) * R * 0.52, ctr.z + 0.006 + cos(an) * sin(e) * R * 0.80), 0.6)
		_grid(bd, 9, 3, func(u: float, v: float) -> Vector3:
			var an := lerpf(-0.95, 0.95, u)
			var rr := R * 0.78 + v * 0.075
			return Vector3(sin(an) * rr * 0.86, ctr.y + R * 0.13 - 0.02 * v - 0.012 * pow(absf(an), 2.0), ctr.z + 0.006 + cos(an) * rr), 0.6)
	if not bd["p"].is_empty():
		var bp: PackedVector3Array = bd["p"]
		var bi: PackedInt32Array = bd["i"]
		var bn := PackedVector3Array()
		bn.resize(bp.size())
		for t in range(0, bi.size(), 3):
			var f := (bp[bi[t + 2]] - bp[bi[t]]).cross(bp[bi[t + 1]] - bp[bi[t]])
			for k in 3:
				bn[bi[t + k]] += f
		var base: int = g["p"].size()
		for i in bp.size():
			g["p"].append(bp[i])
			g["n"].append(bn[i].normalized())
			g["c"].append(bd["c"][i])
			g["b"].append_array([Bn.CABECA, 0, 0, 0])
			g["w"].append_array([1.0, 0.0, 0.0, 0.0])
		for l in 3:
			var q := PackedInt32Array(g["lod"][l])
			for i in bi:
				q.append(base + i)
			g["lod"][l] = q
	return g


func _grid(bd: Dictionary, nu: int, nv: int, f: Callable, part: float) -> void:
	var base: int = bd["p"].size()
	for j in nv:
		for i in nu:
			bd["p"].append(f.call(i / float(nu - 1), j / float(nv - 1)))
			bd["c"].append(Color(part, 0.72 + 0.28 * sin(i * 2.4), 0, 1))
	for j in nv - 1:
		for i in nu - 1:
			var a := base + j * nu + i
			bd["i"].append_array([a, a + 1, a + nu, a + 1, a + nu + 1, a + nu])
