class_name HumanBuilder
extends RefCounted
## Gera o corpo de uma pessoa: malha lisa com esqueleto (19 ossos), a partir de parâmetros —
## altura, peso, músculo, sexo, idade, pele, cabelo, barba e roupa. O corpo é feito de "anéis"
## (seções em superelipse) ligados ao longo de cada osso, com pesos de pele suaves nas juntas; o
## rosto tem olhos, sobrancelhas, nariz, boca e orelhas; cabelo e chapéu são cascas por cima da
## cabeça. Roupas são regiões do próprio corpo com outro material (como no The Sims original),
## com bainhas de verdade nas pontas das mangas e das pernas.
## Convenção: pés em y = 0, de frente para +Z, esquerda da pessoa = +X.

enum { RAIZ, COLUNA, PEITO, PESCOCO, CABECA, OMBRO_E, BRACO_E, ANTEBRACO_E, MAO_E, OMBRO_D, BRACO_D, ANTEBRACO_D, MAO_D, COXA_E, CANELA_E, PE_E, COXA_D, CANELA_D, PE_D }

const BONE_NAMES := ["raiz", "coluna", "peito", "pescoco", "cabeca", "ombro_e", "braco_e", "antebraco_e", "mao_e",
		"ombro_d", "braco_d", "antebraco_d", "mao_d", "coxa_e", "canela_e", "pe_e", "coxa_d", "canela_d", "pe_d"]
const BONE_PARENT := [-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 0, 16, 17]

# materiais (UV.x no shader de personagem)
const M_SKIN := 0
const M_KNIT := 1
const M_DENIM := 2
const M_LEATHER := 3
const M_HAIR := 4
const M_EYE := 5
const M_METAL := 6
const M_CLOTH := 7

const RING := 16

static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/character.gdshader")
	return _mat


class Out:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()

	func add(p: Vector3, n: Vector3, c: Color, mat: int, puv: Vector2, bw: Array) -> int:
		var i := verts.size()
		verts.append(p)
		norms.append(n.normalized())
		cols.append(c)
		uvs.append(Vector2(mat, 0))
		uv2s.append(puv)
		var tot := 0.0
		for e in bw:
			tot += float(e[1])
		for k in 4:
			if k < bw.size():
				bones.append(int(bw[k][0]))
				weights.append(float(bw[k][1]) / maxf(tot, 0.0001))
			else:
				bones.append(0)
				weights.append(0.0)
		return i

	func tri(a: int, b: int, c: int) -> void:
		# acerta o sentido pela normal média (frente do Godot = horário)
		var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		var an := norms[a] + norms[b] + norms[c]
		if fn.dot(an) > 0.0:
			idx.append_array([a, c, b])
		else:
			idx.append_array([a, b, c])


# ------------------------------------------------------------------ proporções

static func proportions(p: Dictionary) -> Dictionary:
	var H := float(p.get("altura", 1.72))
	var age := float(p.get("idade", 30))
	var fem := 1.0 if p.get("sexo", "m") == "f" else 0.0
	var wt := float(p.get("peso", 0.4))
	var mu := float(p.get("musculo", 0.3))
	var mat := clampf((age - 4.0) / 14.0, 0.0, 1.0)  # 0 criança pequena, 1 adulto
	var old := clampf((age - 60.0) / 25.0, 0.0, 1.0)
	var L := func(child: float, adult: float) -> float:
		return lerpf(child, adult, mat) * H
	var j := {}
	j["H"] = H
	j["fem"] = fem
	j["wt"] = wt
	j["mu"] = mu * mat
	j["mat"] = mat
	j["old"] = old
	j["crotch"] = L.call(0.44, 0.47)
	j["hip"] = L.call(0.495, 0.525)
	j["waist"] = L.call(0.575, 0.61)
	j["chest"] = L.call(0.655, 0.72)
	j["armpit"] = L.call(0.7, 0.765)
	j["shoulder"] = L.call(0.745, 0.808) - old * 0.012 * H
	j["neck"] = L.call(0.77, 0.835) - old * 0.012 * H
	j["chin"] = L.call(0.805, 0.868) - old * 0.01 * H
	j["head_h"] = H - float(j["chin"])
	j["knee"] = L.call(0.265, 0.285)
	j["ankle"] = L.call(0.042, 0.045)
	j["elbow"] = L.call(0.595, 0.625) - old * 0.01 * H
	j["wrist"] = L.call(0.455, 0.485) - old * 0.01 * H
	var bw := 1.0 + (wt - 0.4) * 0.9
	var bm: float = 1.0 + (j["mu"] - 0.3) * 0.8
	var child_w := lerpf(0.88, 1.0, mat)
	j["sh_x"] = H * (lerpf(0.105, 0.098, fem) + (j["mu"] - 0.3) * 0.02) * child_w
	j["hip_x"] = H * lerpf(0.05, 0.056, fem) * child_w * (1.0 + (wt - 0.4) * 0.25)
	j["bw"] = bw
	j["bm"] = bm
	j["child_w"] = child_w
	return j


# ------------------------------------------------------------------ esqueleto

static func make_skeleton(j: Dictionary) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "esqueleto"
	var gp := joint_positions(j)
	for i in BONE_NAMES.size():
		sk.add_bone(BONE_NAMES[i])
		if BONE_PARENT[i] >= 0:
			sk.set_bone_parent(i, BONE_PARENT[i])
		var par: Vector3 = gp[BONE_PARENT[i]] if BONE_PARENT[i] >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, gp[i] - par)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	return sk


static func joint_positions(j: Dictionary) -> Array:
	var H: float = j["H"]
	var sx: float = j["sh_x"]
	var hx: float = j["hip_x"]
	var g: Array = []
	g.resize(BONE_NAMES.size())
	g[RAIZ] = Vector3(0, j["hip"] + 0.02 * H, 0)
	g[COLUNA] = Vector3(0, j["waist"], -0.008 * H)
	g[PEITO] = Vector3(0, j["chest"], -0.004 * H)
	g[PESCOCO] = Vector3(0, j["neck"], -0.01 * H)
	g[CABECA] = Vector3(0, j["chin"] + 0.01 * H, -0.004 * H)
	for s: int in [1, -1]:
		var o := OMBRO_E if s == 1 else OMBRO_D
		g[o] = Vector3(0.025 * H * s, float(j["shoulder"]) - 0.005 * H, -0.006 * H)
		g[o + 1] = Vector3(sx * s, float(j["shoulder"]) - 0.012 * H, -0.006 * H)
		g[o + 2] = Vector3((sx + 0.018 * H) * s, j["elbow"], -0.012 * H)
		g[o + 3] = Vector3((sx + 0.026 * H) * s, j["wrist"], 0.0)
		var c := COXA_E if s == 1 else COXA_D
		g[c] = Vector3(hx * s, j["hip"], 0.0)
		g[c + 1] = Vector3(hx * 0.92 * s, j["knee"], 0.004 * H)
		g[c + 2] = Vector3(hx * 0.9 * s, j["ankle"], -0.004 * H)
	return g


# ------------------------------------------------------------------ superelipse

static func _se(theta: float, w: float, d: float, n: float) -> Vector2:
	var c := cos(theta)
	var s := sin(theta)
	return Vector2(w * signf(c) * pow(absf(c), 2.0 / n), d * signf(s) * pow(absf(s), 2.0 / n))


static func _se_normal(v: Vector2, w: float, d: float, n: float) -> Vector2:
	var gx := signf(v.x) * pow(absf(v.x) / maxf(w, 0.0001), n - 1.0) / maxf(w, 0.0001)
	var gy := signf(v.y) * pow(absf(v.y) / maxf(d, 0.0001), n - 1.0) / maxf(d, 0.0001)
	var g := Vector2(gx, gy)
	return g.normalized() if g.length() > 0.0 else Vector2(1, 0)


# ------------------------------------------------------------------ montagem

static func build(p: Dictionary) -> Dictionary:
	## {mesh: ArrayMesh, skeleton: Skeleton3D, j: proporções}
	var j := proportions(p)
	var sk := make_skeleton(j)
	var o := Out.new()
	var look := _look(p, j)
	_torso(o, j, look)
	_neck(o, j, look)
	_head(o, j, look)
	for s: int in [1, -1]:
		_arm(o, j, look, s)
		_hand(o, j, look, s)
		_leg(o, j, look, s)
		_foot(o, j, look, s)
	_face(o, j, look)
	_hair(o, j, look)
	_hat(o, j, look)
	if look["saia"]:
		_skirt(o, j, look)
	if look["cinto"]:
		_belt(o, j, look)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = o.verts
	arrays[Mesh.ARRAY_NORMAL] = o.norms
	arrays[Mesh.ARRAY_COLOR] = o.cols
	arrays[Mesh.ARRAY_TEX_UV] = o.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = o.uv2s
	arrays[Mesh.ARRAY_BONES] = o.bones
	arrays[Mesh.ARRAY_WEIGHTS] = o.weights
	arrays[Mesh.ARRAY_INDEX] = o.idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	return {"mesh": mesh, "skeleton": sk, "j": j}


static func instantiate(p: Dictionary) -> Node3D:
	## Nó pronto: Node3D > esqueleto > malha com pele (skin) ligada.
	var r := build(p)
	var root := Node3D.new()
	root.name = "corpo"
	var sk: Skeleton3D = r["skeleton"]
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "malha"
	mi.mesh = r["mesh"]
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	root.set_meta("j", r["j"])
	return root


# ------------------------------------------------------------------ roupa e cores

static func _look(p: Dictionary, j: Dictionary) -> Dictionary:
	var skin := _c(p.get("pele", "#d9a582"))
	var hair := _c(p.get("cabelo_cor", "#2b1d15"))
	var top: String = p.get("blusa", "camiseta")
	var bottom: String = p.get("calca", "calca_jeans")
	var lk := {
		"skin": skin, "hair": hair, "hair_style": p.get("cabelo", "curto"), "beard": p.get("barba", "nenhuma"),
		"top": top, "top_col": _c(p.get("cor_blusa", "#2980b9")), "bottom": bottom, "bottom_col": _c(p.get("cor_calca", "#34495e")),
		"shoe_col": _c(p.get("cor_calcado", "#1c1c1c")), "hat": p.get("chapeu", ""), "cinto": p.get("cinto", false),
		"chinelo": p.get("chinelo", false), "saia": bottom == "saia_social", "fem": j["fem"] > 0.5,
		"lips": skin.darkened(0.25).lerp(Color(0.55, 0.2, 0.2), 0.3 + 0.25 * j["fem"]),
	}
	var H: float = j["H"]
	# alturas onde as peças terminam
	match top:
		"camiseta", "camisa_polo":
			lk["sleeve_end"] = float(j["shoulder"]) - 0.085 * H
		"camisa", "blusa_social", "farda":
			lk["sleeve_end"] = float(j["wrist"]) + 0.012 * H
		_:
			lk["sleeve_end"] = 99.0
	lk["top_mat"] = M_CLOTH if top in ["camisa", "blusa_social", "farda"] else M_KNIT
	lk["top_bottom"] = float(j["hip"]) - 0.005 * H
	match bottom:
		"calca_jeans", "calca_social":
			lk["leg_end"] = float(j["ankle"]) + 0.018 * H
		"bermuda":
			lk["leg_end"] = float(j["knee"]) + 0.035 * H
		"short":
			lk["leg_end"] = float(j["crotch"]) - 0.05 * H
		"saia_social":
			lk["leg_end"] = float(j["crotch"]) + 0.01 * H
		_:
			lk["leg_end"] = float(j["crotch"]) - 0.03 * H
	lk["bottom_mat"] = M_DENIM if bottom == "calca_jeans" else M_CLOTH
	lk["pants_top"] = float(j["hip"]) + 0.018 * H
	return lk


static func _c(v: Variant) -> Color:
	if v is Color:
		return v
	return Color.html(str(v))


static func _torso_paint(lk: Dictionary, j: Dictionary, y: float, lx: float, lz: float) -> Array:
	## [cor, material] de um ponto do tronco.
	var H: float = j["H"]
	var top: String = lk["top"]
	if y <= float(lk["pants_top"]):
		return [lk["bottom_col"], lk["bottom_mat"]]
	if top == "nenhuma":
		if lk["fem"] and absf(y - float(j["chest"])) < 0.032 * H:
			return [lk["top_col"], M_CLOTH]
		return [lk["skin"], M_SKIN]
	if top == "regata" and y > float(j["armpit"]) - 0.01 * H and absf(lx) > 0.05 * H and absf(lx) < 0.5 * H:
		# alcinha da regata
		if absf(absf(lx) - 0.065 * H) > 0.016 * H:
			return [lk["skin"], M_SKIN]
	if y > float(j["neck"]) - 0.012 * H:
		if top in ["camisa", "camisa_polo", "farda", "blusa_social"]:
			return [lk["top_col"], lk["top_mat"]]
		if lz > 0.0:
			return [lk["skin"], M_SKIN]
	# decote em V/redondo na frente
	if lz > 0.0 and top in ["camiseta", "regata"] and y > float(j["neck"]) - 0.03 * H and absf(lx) < 0.03 * H:
		return [lk["skin"], M_SKIN]
	var col: Color = lk["top_col"]
	if top == "farda" and absf(y - float(j["chest"]) - 0.01 * H) < 0.012 * H and lz > 0.0 and lx > 0.02 * H and lx < 0.06 * H:
		col = Color(0.85, 0.75, 0.35)   # distintivo
	return [col, lk["top_mat"]]


# ------------------------------------------------------------------ anéis

static func _ring(o: Out, center: Vector3, ax: Vector3, az: Vector3, w: float, d: float, n: float, t: float,
		bw: Array, paint: Callable, extra: Callable = Callable()) -> PackedInt32Array:
	var ids := PackedInt32Array()
	var circ := PI * (w + d)
	for k in RING + 1:
		var th := TAU * float(k) / RING
		var v := _se(th, w, d, n)
		var nn := _se_normal(v, w, d, n)
		var pos := center + ax * v.x + az * v.y
		if extra.is_valid():
			pos += extra.call(v, center)
		var nrm := (ax * nn.x + az * nn.y).normalized()
		var pc: Array = paint.call(pos, v)
		ids.append(o.add(pos, nrm, pc[0], pc[1], Vector2(float(k) / RING * circ, t), bw))
	return ids


static func _stitch(o: Out, a: PackedInt32Array, b: PackedInt32Array) -> void:
	for k in RING:
		o.tri(a[k], b[k], a[k + 1])
		o.tri(a[k + 1], b[k], b[k + 1])


static func _cap(o: Out, ring: PackedInt32Array, tip: Vector3, nrm: Vector3, bw: Array, col: Color, mat: int) -> void:
	var c := o.add(tip, nrm, col, mat, Vector2.ZERO, bw)
	for k in RING:
		o.tri(ring[k], c, ring[k + 1])


static func _blend(a: int, b: int, t: float) -> Array:
	t = clampf(t, 0.0, 1.0)
	if t <= 0.001:
		return [[a, 1.0]]
	if t >= 0.999:
		return [[b, 1.0]]
	return [[a, 1.0 - t], [b, t]]


# ------------------------------------------------------------------ tronco

static func _torso(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var H: float = j["H"]
	var fem: float = j["fem"]
	var wt: float = j["wt"]
	var mu: float = j["mu"]
	var bw: float = j["bw"]
	var cw: float = j["child_w"]
	var fat := maxf(wt - 0.4, 0.0)
	# [y, meia largura, meia profundidade, deslocamento z, expoente]
	var spec := [
		[j["crotch"] - 0.004 * H, 0.06, 0.045, 0.0, 2.2],
		[j["crotch"] + 0.012 * H, lerpf(0.094, 0.1, fem), lerpf(0.06, 0.066, fem), -0.003, 2.4],
		[j["hip"], lerpf(0.1, 0.11, fem), lerpf(0.066, 0.072, fem), -0.002, 2.6],
		[(float(j["hip"]) + float(j["waist"])) * 0.5, lerpf(0.094, 0.094, fem), 0.062, 0.0, 2.6],
		[j["waist"], lerpf(0.087, 0.076, fem), 0.06, 0.002, 2.5],
		[(float(j["waist"]) + float(j["chest"])) * 0.5, lerpf(0.09, 0.08, fem), 0.062, 0.003, 2.5],
		[j["chest"], lerpf(0.095, 0.085, fem), lerpf(0.066, 0.062, fem), 0.004, 2.6],
		[j["armpit"], lerpf(0.104, 0.092, fem), 0.06, 0.0, 2.8],
		[float(j["shoulder"]) - 0.012 * H, lerpf(0.104, 0.093, fem), 0.054, -0.004, 2.6],
		[float(j["shoulder"]) + 0.004 * H, lerpf(0.088, 0.078, fem), 0.046, -0.006, 2.4],
		[float(j["shoulder"]) + 0.014 * H, lerpf(0.068, 0.06, fem), 0.042, -0.007, 2.2],
		[float(j["neck"]) - 0.006 * H, 0.06, 0.04, -0.008, 2.2],
		[float(j["neck"]) + 0.004 * H, 0.036, 0.034, -0.01, 2.0],
	]
	var prev := PackedInt32Array()
	var first := PackedInt32Array()
	for i in spec.size():
		var sp: Array = spec[i]
		var y: float = sp[0]
		var w: float = float(sp[1]) * H * cw
		var d: float = float(sp[2]) * H * cw
		var yf := y / H
		# peso e músculo
		var belly_zone: float = 1.0 - clampf(absf(y - float(j["waist"])) / (0.08 * H), 0.0, 1.0)
		w *= 1.0 + fat * (0.6 + 0.6 * belly_zone)
		d *= 1.0 + fat * (0.5 + 1.4 * belly_zone)
		if y > float(j["waist"]):
			var up: float = clampf((y - float(j["waist"])) / (float(j["shoulder"]) - float(j["waist"])), 0.0, 1.0)
			w += (mu - 0.3) * 0.03 * H * up
			d += (mu - 0.3) * 0.016 * H * up
		var zc: float = float(sp[3]) * H + fat * belly_zone * 0.03 * H
		var bones := [[RAIZ, 1.0]]
		if y > float(j["hip"]):
			var t1: float = (y - float(j["hip"])) / (float(j["waist"]) + 0.03 * H - float(j["hip"]))
			bones = _blend(RAIZ, COLUNA, t1)
		if y > float(j["waist"]) + 0.03 * H:
			var t2: float = (y - float(j["waist"]) - 0.03 * H) / (float(j["chest"]) - float(j["waist"]))
			bones = _blend(COLUNA, PEITO, t2)
		if y > float(j["neck"]) - 0.002 * H:
			bones = [[PEITO, 0.5], [PESCOCO, 0.5]]
		var center := Vector3(0, y, zc)
		var bust := 0.0
		if fem > 0.5:
			bust = (0.018 + fat * 0.03) * H * j["mat"] * maxf(0.0, 1.0 - absf(y - float(j["chest"])) / (0.045 * H))
		var butt: float = (0.012 + fem * 0.008 + fat * 0.02) * H * maxf(0.0, 1.0 - absf(y - float(j["hip"]) + 0.01 * H) / (0.045 * H))
		var shoulder_y: float = float(j["shoulder"])
		# o lado do tronco no ombro fica por dentro da junta do braço: se seguir o braço, sobe quando
		# o braço desce e vira uma aba em cima do ombro; segue só o peito e a clavícula
		var sh_bones_e := [[PEITO, 0.7], [OMBRO_E, 0.3]]
		var sh_bones_d := [[PEITO, 0.7], [OMBRO_D, 0.3]]
		var extra := func(v: Vector2, _c: Vector3) -> Vector3:
			var off := Vector3.ZERO
			if v.y > 0.0 and bust > 0.0:
				var bx := 0.046 * H
				var g := exp(-pow((absf(v.x) - bx) / (0.032 * H), 2.0))
				off.z += bust * g * clampf(v.y / maxf(d, 0.001), 0.0, 1.0)
			if v.y < 0.0 and butt > 0.0:
				var g2 := exp(-pow((absf(v.x) - 0.045 * H) / (0.05 * H), 2.0))
				off.z -= butt * g2 * clampf(-v.y / maxf(d, 0.001), 0.0, 1.0)
			return off
		var paint := func(pos: Vector3, v: Vector2) -> Array:
			return _torso_paint(lk, j, pos.y, v.x, v.y)
		var ring: PackedInt32Array
		if y > shoulder_y - 0.05 * H and y < float(j["neck"]) - 0.01 * H:
			# perto dos ombros, os lados seguem o braço
			ring = PackedInt32Array()
			var circ := PI * (w + d)
			for k in RING + 1:
				var th := TAU * float(k) / RING
				var v: Vector2 = _se(th, w, d, float(sp[4]))
				var nn: Vector2 = _se_normal(v, w, d, float(sp[4]))
				var pos: Vector3 = center + Vector3(v.x, 0, v.y) + extra.call(v, center)
				var side := clampf((absf(v.x) / w - 0.55) / 0.45, 0.0, 1.0)
				var bwv: Array = bones
				if side > 0.0:
					var sb: Array = sh_bones_e if v.x > 0.0 else sh_bones_d
					bwv = []
					for e in bones:
						bwv.append([e[0], float(e[1]) * (1.0 - side)])
					for e in sb:
						bwv.append([e[0], float(e[1]) * side])
					bwv = _merge(bwv)
				var pc: Array = paint.call(pos, v)
				ring.append(o.add(pos, Vector3(nn.x, 0, nn.y), pc[0], pc[1], Vector2(float(k) / RING * circ, y), bwv))
		else:
			ring = _ring(o, center, Vector3.RIGHT, Vector3.BACK, w, d, sp[4], y, bones, paint, extra)
		if prev.size() > 0:
			_stitch(o, prev, ring)
		else:
			first = ring
		prev = ring
		if yf < 0.0:
			pass
	var pc0: Array = _torso_paint(lk, j, float(j["crotch"]) - 0.02 * H, 0.0, 0.0)
	_cap(o, first, Vector3(0, float(j["crotch"]) - 0.02 * H, -0.004 * H), Vector3.DOWN, [[RAIZ, 1.0]], pc0[0], pc0[1])


static func _merge(bw: Array) -> Array:
	var acc := {}
	for e in bw:
		acc[e[0]] = float(acc.get(e[0], 0.0)) + float(e[1])
	var out: Array = []
	for k in acc:
		if acc[k] > 0.001:
			out.append([k, acc[k]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out.slice(0, 4)


static func _neck(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var H: float = j["H"]
	var r: float = 0.034 * H * (1.0 + (j["mu"] - 0.3) * 0.5) * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.5) * lerpf(0.9, 0.86, j["fem"])
	var y0: float = float(j["neck"]) - 0.02 * H
	var y1: float = float(j["chin"]) + 0.03 * H
	var polo: bool = lk["top"] in ["camisa_polo", "camisa", "farda", "blusa_social"]
	var prev := PackedInt32Array()
	for i in 4:
		var t := float(i) / 3.0
		var y := lerpf(y0, y1, t)
		var center := Vector3(0, y, lerpf(-0.012, -0.004, t) * H)
		var bones := _blend(PESCOCO, CABECA, (t - 0.5) * 2.0)
		var paint := func(pos: Vector3, _v: Vector2) -> Array:
			if polo and pos.y < float(j["neck"]) + 0.012 * H:
				return [lk["top_col"], lk["top_mat"]]
			return [lk["skin"], M_SKIN]
		var rr := r * (1.0 + (1.0 - t) * 0.15)
		var ring := _ring(o, center, Vector3.RIGHT, Vector3.BACK, rr, rr * 0.95, 2.0, y, bones, paint)
		if prev.size() > 0:
			_stitch(o, prev, ring)
		prev = ring
	if polo:
		# gola
		var cy: float = float(j["neck"]) + 0.006 * H
		var g0: PackedInt32Array = _ring(o, Vector3(0, cy - 0.01 * H, -0.01 * H), Vector3.RIGHT, Vector3.BACK, r * 1.25, r * 1.2, 2.0, 0.0, [[PESCOCO, 0.6], [PEITO, 0.4]], func(_p: Vector3, _v: Vector2) -> Array: return [lk["top_col"], lk["top_mat"]])
		var g1: PackedInt32Array = _ring(o, Vector3(0, cy + 0.012 * H, -0.01 * H), Vector3.RIGHT, Vector3.BACK, r * 1.18, r * 1.14, 2.0, 0.02, [[PESCOCO, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [lk["top_col"], lk["top_mat"]])
		_stitch(o, g0, g1)


# ------------------------------------------------------------------ cabeça e rosto

static func head_center(j: Dictionary) -> Vector3:
	var H: float = j["H"]
	return Vector3(0, float(j["chin"]) + float(j["head_h"]) * 0.5, 0.004 * H)


static func head_radii(j: Dictionary) -> Vector3:
	var hh: float = j["head_h"]
	var fem: float = j["fem"]
	return Vector3(hh * lerpf(0.34, 0.325, fem), hh * 0.5, hh * 0.4) * Vector3(1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.25, 1, 1)


static func _head(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var c := head_center(j)
	var rr := head_radii(j)
	var rows := 12
	var prev := PackedInt32Array()
	var beard: String = lk["beard"]
	var hh: float = j["head_h"]
	for i in rows + 1:
		var t := float(i) / rows      # 0 = queixo, 1 = topo
		var phi := lerpf(-PI * 0.5, PI * 0.5, t)
		var y := c.y + sin(phi) * rr.y
		var k := cos(phi)
		# mandíbula mais estreita embaixo, crânio mais largo atrás em cima
		var jaw := lerpf(0.72, 1.0, smoothstep(0.0, 0.42, t))
		var w := rr.x * k * jaw
		var d := rr.z * k * lerpf(0.86, 1.0, smoothstep(0.0, 0.4, t))
		var zc := c.z + lerpf(0.12, -0.04, t) * rr.z
		var center := Vector3(0, y, zc)
		var bones := [[CABECA, 1.0]] if t > 0.08 else [[CABECA, 0.8], [PESCOCO, 0.2]]
		var paint := func(pos: Vector3, v: Vector2) -> Array:
			var col: Color = lk["skin"]
			# barba: frente e lados de baixo
			var front := v.y > -0.2 * d
			var by: float = (pos.y - float(j["chin"])) / hh
			if beard != "nenhuma" and front and j["mat"] > 0.9:
				var amt := 0.0
				match beard:
					"cheia":
						amt = 0.75 if by < 0.36 else 0.0
					"rala":
						amt = 0.35 if by < 0.34 else 0.0
					"cavanhaque":
						amt = 0.8 if by < 0.28 and absf(v.x) < 0.25 * rr.x else 0.0
				if amt > 0.0:
					col = col.lerp(lk["hair"], amt)
			return [col, M_SKIN]
		var ring: PackedInt32Array
		if i == rows:
			ring = PackedInt32Array()
			for kk in RING + 1:
				ring.append(o.add(c + Vector3(0, rr.y, -0.04 * rr.z), Vector3.UP, lk["skin"], M_SKIN, Vector2(kk, 1), bones))
		else:
			ring = _ring(o, center, Vector3.RIGHT, Vector3.BACK, maxf(w, 0.001), maxf(d, 0.001), 2.15, t * 0.3, bones, paint)
		if prev.size() > 0:
			_stitch(o, prev, ring)
		prev = ring
	# fecha o queixo por baixo
	pass


static func _blob(o: Out, center: Vector3, radii: Vector3, col: Color, mat: int, bw: Array, rows := 5, segs := 10, basis := Basis.IDENTITY) -> void:
	## Elipsoide pequeno (olho, nariz, orelha, coque...).
	var grid: Array = []
	for i in rows + 1:
		var phi := lerpf(-PI * 0.5, PI * 0.5, float(i) / rows)
		var row := PackedInt32Array()
		for k in segs + 1:
			var th := TAU * float(k) / segs
			var n := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			var p := center + basis * (n * radii)
			var nn := basis * Vector3(n.x / maxf(radii.x, 0.0001), n.y / maxf(radii.y, 0.0001), n.z / maxf(radii.z, 0.0001))
			row.append(o.add(p, nn, col, mat, Vector2(float(k) / segs * 0.1, float(i) / rows * 0.1), bw))
		grid.append(row)
	for i in rows:
		var a: PackedInt32Array = grid[i]
		var b: PackedInt32Array = grid[i + 1]
		for k in segs:
			o.tri(a[k], b[k], a[k + 1])
			o.tri(a[k + 1], b[k], b[k + 1])


static func _face(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var c := head_center(j)
	var rr := head_radii(j)
	var hb := [[CABECA, 1.0]]
	var hh: float = j["head_h"]
	var eye_y := c.y + 0.02 * hh
	var eye_x := rr.x * 0.4
	var eye_z := c.z + rr.z * 0.86
	var kid: float = 1.0 + (1.0 - float(j["mat"])) * 0.35
	for s: float in [1.0, -1.0]:
		var ec := Vector3(eye_x * s, eye_y, eye_z)
		_blob(o, ec, Vector3(0.105, 0.07, 0.05) * hh * kid, Color(0.95, 0.94, 0.92), M_EYE, hb, 4, 8)
		_blob(o, ec + Vector3(0, 0, 0.035 * hh), Vector3(0.05, 0.05, 0.025) * hh * kid, Color(0.16, 0.1, 0.07).lerp(Color(0.2, 0.35, 0.45), 0.15), M_EYE, hb, 3, 8)
		# pálpebra/sombra de cima
		_blob(o, ec + Vector3(0, 0.035 * hh, 0.004 * hh), Vector3(0.11, 0.03, 0.05) * hh * kid, (lk["skin"] as Color).darkened(0.12), M_SKIN, hb, 3, 8)
		# sobrancelha
		_blob(o, Vector3(eye_x * s * 1.02, eye_y + 0.1 * hh, eye_z + 0.004 * hh), Vector3(0.12, 0.022, 0.03) * hh, (lk["hair"] as Color).darkened(0.15), M_HAIR, hb, 3, 8, Basis(Vector3.BACK, -0.12 * s))
		# orelha
		_blob(o, Vector3(rr.x * 0.98 * s, c.y - 0.02 * hh, c.z - 0.02 * hh), Vector3(0.03, 0.12, 0.07) * hh, (lk["skin"] as Color).darkened(0.05), M_SKIN, hb, 4, 8)
	# nariz
	_blob(o, Vector3(0, c.y - 0.12 * hh, c.z + rr.z * 0.95), Vector3(0.06, 0.12, 0.07) * hh, (lk["skin"] as Color).darkened(0.04), M_SKIN, hb, 4, 8, Basis(Vector3.RIGHT, -0.35))
	# boca
	_blob(o, Vector3(0, c.y - 0.27 * hh, c.z + rr.z * 0.8), Vector3(0.13, 0.03, 0.04) * hh, lk["lips"], M_SKIN, hb, 3, 8)
	if lk["beard"] == "bigode" or lk["beard"] == "cheia":
		_blob(o, Vector3(0, c.y - 0.215 * hh, c.z + rr.z * 0.86), Vector3(0.15, 0.03, 0.04) * hh, lk["hair"], M_HAIR, hb, 3, 8)


static func _hair(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var style: String = lk["hair_style"]
	if style == "careca":
		return
	var c := head_center(j)
	var rr := head_radii(j)
	var hh: float = j["head_h"]
	var col: Color = lk["hair"]
	var hb := [[CABECA, 1.0]]
	var thick := 0.03 * hh
	var back_low := 0.55     # até onde desce atrás (fração do raio para baixo do centro)
	var side_low := 0.05
	var front_high := 0.42
	var bumpy := 0.0
	var volume := 1.0
	match style:
		"raspado":
			thick = 0.006 * hh
			col = col.lerp(lk["skin"], 0.45)
			front_high = 0.5
		"militar":
			thick = 0.012 * hh
			front_high = 0.48
			back_low = 0.3
		"curto", "medio", "topete", "chanel":
			thick = 0.045 * hh if style != "chanel" else 0.06 * hh
		"cacheado_curto":
			thick = 0.07 * hh
			bumpy = 0.03 * hh
		"black":
			thick = 0.16 * hh
			bumpy = 0.025 * hh
			volume = 1.25
			back_low = 0.2
		"cacheado":
			thick = 0.1 * hh
			bumpy = 0.04 * hh
		_:
			thick = 0.05 * hh
	if style in ["longo", "rabo", "coque", "trancas", "cacheado", "chanel", "medio"]:
		side_low = -0.35 if style != "chanel" else -0.55
		back_low = 0.75
	# casca de cabelo: latitude por azimute
	var segs := 20
	var rows := 9
	var grid: Array = []
	for i in rows + 1:
		var row := PackedInt32Array()
		var u := float(i) / rows
		for k in segs + 1:
			var az := TAU * float(k) / segs        # 0 = frente (+z)
			var fz := cos(az)                      # 1 frente, -1 atrás
			# limite de baixo (em sen da latitude)
			var low := lerpf(lerpf(side_low, front_high, maxf(fz, 0.0)), -back_low, maxf(-fz, 0.0))
			var lat := lerpf(asin(clampf(low, -1.0, 1.0)), PI * 0.5, u)
			var n := Vector3(cos(lat) * sin(az), sin(lat), cos(lat) * cos(az))
			var t2 := thick * (0.55 + 0.45 * u) * volume
			if bumpy > 0.0:
				t2 += bumpy * (sin(az * 9.0 + lat * 7.0) * 0.5 + 0.5)
			var rad := Vector3(rr.x + t2, rr.y + t2 * 0.8, rr.z + t2)
			var p := c + Vector3(0, 0, -0.04 * rr.z) + n * rad
			row.append(o.add(p, n, col, M_HAIR, Vector2(float(k) / segs * 0.6, u * 0.2), hb))
		grid.append(row)
	for i in rows:
		var a: PackedInt32Array = grid[i]
		var b: PackedInt32Array = grid[i + 1]
		for k in segs:
			o.tri(a[k], b[k], a[k + 1])
			o.tri(a[k + 1], b[k], b[k + 1])
	var nb := [[CABECA, 0.7], [PESCOCO, 0.3]]
	match style:
		"longo", "cacheado", "trancas":
			# cortina de cabelo atrás até os ombros
			var len := hh * (0.85 if style != "cacheado" else 0.6)
			var top_y := c.y - 0.1 * hh
			var prev := PackedInt32Array()
			for i in 5:
				var t := float(i) / 4.0
				var y := top_y - len * t
				var w := rr.x * lerpf(1.08, 1.15, t) + (bumpy * 1.5)
				var d := rr.z * lerpf(0.55, 0.3, t)
				var center := Vector3(0, y, c.z - rr.z * lerpf(0.35, 0.75, t))
				var bones := [[CABECA, 1.0 - t * 0.6], [PESCOCO, t * 0.6]]
				var ring := _ring(o, center, Vector3.RIGHT, Vector3.BACK, w, d, 2.4, t * 0.3, bones, func(_p: Vector3, _v: Vector2) -> Array: return [col, M_HAIR])
				if prev.size() > 0:
					_stitch(o, prev, ring)
				prev = ring
			if style == "trancas":
				for s: float in [1.0, -1.0]:
					for q in 5:
						_blob(o, c + Vector3(rr.x * 0.45 * s, -0.3 * hh - q * 0.12 * hh, -rr.z * 0.9), Vector3(0.05, 0.07, 0.05) * hh, col, M_HAIR, nb, 3, 6)
		"rabo":
			for q in 6:
				var t := float(q) / 5.0
				_blob(o, c + Vector3(0, 0.12 * hh - t * 0.55 * hh, -rr.z * (1.18 + t * 0.15)), Vector3(0.12, 0.14, 0.12) * hh * lerpf(1.0, 0.55, t), col, M_HAIR, nb, 4, 8)
		"coque":
			_blob(o, c + Vector3(0, 0.3 * hh, -rr.z * 0.95), Vector3(0.22, 0.2, 0.2) * hh, col, M_HAIR, hb, 5, 10)
		"topete":
			_blob(o, c + Vector3(0, 0.42 * hh, rr.z * 0.45), Vector3(0.3, 0.12, 0.22) * hh, col, M_HAIR, hb, 4, 10)


static func _hat(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var hat: String = lk["hat"]
	if hat == "":
		return
	var c := head_center(j)
	var rr := head_radii(j)
	var hh: float = j["head_h"]
	var hb := [[CABECA, 1.0]]
	match hat:
		"bone":
			var col: Color = (lk["top_col"] as Color).darkened(0.1)
			_blob(o, c + Vector3(0, 0.16 * hh, -0.02 * hh), Vector3(rr.x * 1.1, rr.y * 0.75, rr.z * 1.1), col, M_CLOTH, hb, 5, 14)
			_blob(o, c + Vector3(0, 0.2 * hh, rr.z * 1.15), Vector3(rr.x * 0.85, 0.02 * hh, rr.z * 0.6), col.darkened(0.1), M_CLOTH, hb, 3, 12)
		"boina":
			_blob(o, c + Vector3(0, 0.3 * hh, 0), Vector3(rr.x * 1.15, rr.y * 0.4, rr.z * 1.12), Color(0.1, 0.12, 0.16), M_CLOTH, hb, 5, 14, Basis(Vector3.BACK, 0.15))
			_blob(o, c + Vector3(rr.x * 0.3, 0.32 * hh, rr.z * 0.85), Vector3(0.06, 0.07, 0.02) * hh, Color(0.85, 0.72, 0.3), M_METAL, hb, 3, 6)
		"touca_branca":
			_blob(o, c + Vector3(0, 0.18 * hh, -0.03 * hh), Vector3(rr.x * 1.12, rr.y * 0.78, rr.z * 1.12), Color(0.96, 0.96, 0.95), M_CLOTH, hb, 5, 14)


# ------------------------------------------------------------------ braços e mãos

static func _limb(o: Out, pts: Array, radii: Array, bones: Array, paint: Callable, front := Vector3.BACK, n := 2.0, flat := 1.0) -> Array:
	## Tubo por anéis ao longo de pontos; devolve [primeiro anel, último anel].
	var rings: Array = []
	var t_acc := 0.0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var dir: Vector3
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			dir = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			t_acc += (pts[i] - pts[i - 1]).length()
		var az := (front - dir * front.dot(dir)).normalized()
		var ax := az.cross(dir).normalized()
		if ax.x < 0.0 and absf(ax.x) > 0.3:
			ax = -ax
		var r: float = radii[i]
		var ring := _ring(o, p, ax, az, r, r * flat, n, t_acc, bones[i], paint)
		if rings.size() > 0:
			_stitch(o, rings[rings.size() - 1], ring)
		rings.append(ring)
	return [rings[0], rings[rings.size() - 1]]


static func _arm(o: Out, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var b0 := BRACO_E if s == 1 else BRACO_D
	var sh: Vector3 = g[b0]
	var el: Vector3 = g[b0 + 1]
	var wr: Vector3 = g[b0 + 2]
	var arm_k: float = (1.0 + (j["mu"] - 0.3) * 0.9) * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.9) * lerpf(1.0, 0.85, j["fem"]) * j["child_w"]
	# O braço começa num domo pequeno (o deltoide) que fica rente ao alto do tronco. Antes o primeiro
	# anel era largo e inclinado para fora, e a borda dele passava acima do ombro como uma aba.
	var top := sh + Vector3(-0.006 * H * s, 0.016 * H, 0)
	var pts := [top, sh + Vector3(0.002 * H * s, 0.004 * H, 0), sh + Vector3(0.004 * H * s, -0.01 * H, 0), sh.lerp(el, 0.35), sh.lerp(el, 0.7), el, el.lerp(wr, 0.3), el.lerp(wr, 0.7), wr]
	var radii := [0.018, 0.032, 0.034, 0.03, 0.026, 0.022, 0.024, 0.019, 0.015]
	for i in radii.size():
		radii[i] = float(radii[i]) * H * arm_k
	var ob := OMBRO_E if s == 1 else OMBRO_D
	var bones := [[[ob, 0.6], [PEITO, 0.25], [b0, 0.15]], [[ob, 0.35], [b0, 0.65]], [[b0, 1.0]], [[b0, 1.0]], [[b0, 1.0]], [[b0, 0.5], [b0 + 1, 0.5]], [[b0 + 1, 1.0]], [[b0 + 1, 1.0]], [[b0 + 1, 0.6], [b0 + 2, 0.4]]]
	var sleeve_end: float = lk["sleeve_end"]
	var paint := func(pos: Vector3, _v: Vector2) -> Array:
		if pos.y > sleeve_end and lk["top"] not in ["regata", "nenhuma"]:
			return [lk["top_col"], lk["top_mat"]]
		return [lk["skin"], M_SKIN]
	var ends: Array = _limb(o, pts, radii, bones, paint, Vector3.BACK, 2.0, 0.95)
	var top_pc: Array = paint.call(top, Vector2.ZERO)
	_cap(o, ends[0], top + Vector3(0.002 * H * s, 0.008 * H * arm_k, 0), Vector3.UP, bones[0], top_pc[0], top_pc[1])
	# bainha da manga
	if sleeve_end < 90.0 and lk["top"] not in ["regata", "nenhuma"]:
		var t := 0.0
		var a := sh
		var b := el
		var bb := b0
		if sleeve_end < el.y:
			a = el
			b = wr
			bb = b0 + 1
		t = clampf((a.y - sleeve_end) / maxf(a.y - b.y, 0.001), 0.0, 1.0)
		var cpos := a.lerp(b, t)
		var dir := (b - a).normalized()
		var rr := lerpf(0.03, 0.02, t) * H * arm_k * 1.25 if bb == b0 else 0.02 * H * arm_k * 1.25
		# o anel da bainha fica de frente para o braço (o braço desce aberto; um anel deitado
		# cortava o braço na diagonal e virava uma aba saindo do ombro)
		var hz := (Vector3.BACK - dir * Vector3.BACK.dot(dir)).normalized()
		var hx := hz.cross(dir).normalized()
		var r0: PackedInt32Array = _ring(o, cpos + dir * 0.012 * H, hx, hz, rr, rr, 2.0, 0.0, [[bb, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [lk["top_col"], lk["top_mat"]])
		var r1: PackedInt32Array = _ring(o, cpos - dir * 0.012 * H, hx, hz, rr * 0.96, rr * 0.96, 2.0, 0.03, [[bb, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [lk["top_col"], lk["top_mat"]])
		_stitch(o, r1, r0)


static func _hand(o: Out, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var mb := MAO_E if s == 1 else MAO_D
	var wr: Vector3 = g[mb]
	var k: float = j["child_w"] * lerpf(1.0, 0.9, j["fem"]) * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.4)
	var hb := [[mb, 1.0]]
	var down := Vector3(0.12 * s, -1, 0.05).normalized()
	var skin: Color = lk["skin"]
	# palma (achatada no eixo x: a mão pende de lado, palma para dentro)
	var pts := [wr + down * 0.004 * H, wr + down * 0.03 * H, wr + down * 0.058 * H]
	var rad := [0.016 * H * k, 0.024 * H * k, 0.022 * H * k]
	var bws := [hb, hb, hb]
	var paint := func(_p: Vector3, _v: Vector2) -> Array: return [skin, M_SKIN]
	var ends := _limb(o, pts, rad, bws, paint, Vector3.BACK, 2.6, 0.42)
	# dedos juntos (um bloco arredondado) e polegar
	_blob(o, wr + down * 0.085 * H, Vector3(0.008, 0.03, 0.02) * H * k * Vector3(1.0, 1.0, 1.0), skin, M_SKIN, hb, 4, 8, Basis(Vector3.BACK, -0.12 * s))
	_blob(o, wr + down * 0.035 * H + Vector3(-0.006 * H * s, 0, 0.018 * H * k), Vector3(0.008, 0.024, 0.008) * H * k, skin, M_SKIN, hb, 3, 6, Basis(Vector3.RIGHT, -0.4))
	_cap(o, ends[1], wr + down * 0.064 * H, down, hb, skin, M_SKIN)


# ------------------------------------------------------------------ pernas e pés

static func _leg(o: Out, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var cb := COXA_E if s == 1 else COXA_D
	var hp: Vector3 = g[cb]
	var kn: Vector3 = g[cb + 1]
	var an: Vector3 = g[cb + 2]
	var wt: float = j["wt"]
	var fat := maxf(wt - 0.4, 0.0)
	var leg_k: float = (1.0 + fat * 0.9) * (1.0 + (j["mu"] - 0.3) * 0.35) * j["child_w"]
	var fem_thigh: float = 1.0 + j["fem"] * 0.08
	var top := hp + Vector3(-0.004 * H * s, 0.035 * H, 0)
	var pts := [top, hp, hp.lerp(kn, 0.3), hp.lerp(kn, 0.65), kn, kn.lerp(an, 0.25), kn.lerp(an, 0.55), kn.lerp(an, 0.82), an]
	var radii := [0.05 * fem_thigh, 0.052 * fem_thigh, 0.047 * fem_thigh, 0.038, 0.03, 0.033, 0.03, 0.022, 0.02]
	for i in radii.size():
		radii[i] = float(radii[i]) * H * leg_k
	radii[radii.size() - 1] = 0.02 * H * j["child_w"]
	var bones := [[[RAIZ, 0.5], [cb, 0.5]], [[cb, 0.85], [RAIZ, 0.15]], [[cb, 1.0]], [[cb, 1.0]], [[cb, 0.5], [cb + 1, 0.5]], [[cb + 1, 1.0]], [[cb + 1, 1.0]], [[cb + 1, 1.0]], [[cb + 1, 0.7], [cb + 2, 0.3]]]
	var leg_end: float = lk["leg_end"]
	var paint := func(pos: Vector3, _v: Vector2) -> Array:
		if pos.y >= leg_end:
			return [lk["bottom_col"], lk["bottom_mat"]]
		if lk["bottom"] == "saia_social" and pos.y > float(j["crotch"]) - 0.02 * H:
			return [lk["bottom_col"], lk["bottom_mat"]]
		return [lk["skin"], M_SKIN]
	# panturrilha um pouco para trás
	pts[6] = (pts[6] as Vector3) + Vector3(0, 0, -0.008 * H)
	_limb(o, pts, radii, bones, paint, Vector3.BACK, 2.0, 1.0)
	# barra da calça / bermuda
	if lk["bottom"] not in ["saia_social"] and leg_end > float(j["ankle"]):
		var a := hp if leg_end > kn.y else kn
		var b := kn if leg_end > kn.y else an
		var t := clampf((a.y - leg_end) / maxf(a.y - b.y, 0.001), 0.0, 1.0)
		var cpos := a.lerp(b, t)
		var rr := 0.0
		if leg_end > kn.y:
			rr = lerpf(0.05, 0.03, t) * H * leg_k * 1.18
		else:
			rr = lerpf(0.033, 0.021, t) * H * leg_k * 1.45
		var bb := cb if leg_end > kn.y else cb + 1
		var col: Color = lk["bottom_col"]
		var m: int = lk["bottom_mat"]
		var r0 := _ring(o, cpos + Vector3(0, 0.014 * H, 0), Vector3.RIGHT, Vector3.BACK, rr, rr, 2.0, 0.0, [[bb, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [col, m])
		var r1 := _ring(o, cpos - Vector3(0, 0.004 * H, 0), Vector3.RIGHT, Vector3.BACK, rr * 1.02, rr * 1.02, 2.0, 0.03, [[bb, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [col, m])
		_stitch(o, r1, r0)


static func _foot(o: Out, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var pb := PE_E if s == 1 else PE_D
	var an: Vector3 = g[pb]
	var k: float = j["child_w"] * lerpf(1.0, 0.9, j["fem"])
	var L := 0.15 * H * k
	var shoe: Color = lk["shoe_col"]
	var skin: Color = lk["skin"]
	var fb := [[pb, 1.0]]
	var chinelo: bool = lk["chinelo"]
	var col := skin if chinelo else shoe
	var mat := M_SKIN if chinelo else M_LEATHER
	var heel := Vector3(an.x, 0.035 * H * k, an.z - 0.03 * H * k)
	var pts := [heel + Vector3(0, 0, -0.005 * H), heel + Vector3(0, 0.006 * H, 0.03 * H * k), heel + Vector3(0, 0.0, L * 0.6), heel + Vector3(0, -0.008 * H, L * 0.92)]
	var rad := [0.022 * H * k, 0.026 * H * k, 0.024 * H * k, 0.016 * H * k]
	var paint := func(_p: Vector3, _v: Vector2) -> Array: return [col, mat]
	var ends := _limb(o, pts, rad, [fb, fb, fb, fb], paint, Vector3.UP, 2.4, 0.62)
	_cap(o, ends[0], heel + Vector3(0, 0, -0.022 * H), Vector3.BACK * -1.0, fb, col, mat)
	_cap(o, ends[1], heel + Vector3(0, -0.01 * H, L * 1.02), Vector3.BACK, fb, col, mat)
	# solado
	var sole_col := Color(0.92, 0.9, 0.86) if not chinelo else shoe
	_blob(o, Vector3(an.x, 0.008 * H, an.z - 0.03 * H * k + L * 0.45), Vector3(0.024 * H * k * 1.1, 0.008 * H, L * 0.58), sole_col, M_LEATHER, fb, 3, 12)
	if not chinelo:
		# cano do sapato/tênis
		var r0 := _ring(o, an + Vector3(0, 0.0, -0.002 * H), Vector3.RIGHT, Vector3.BACK, 0.025 * H * k, 0.028 * H * k, 2.2, 0.0, [[pb, 0.7], [pb - 1, 0.3]], func(_p: Vector3, _v: Vector2) -> Array: return [col, mat])
		var r1 := _ring(o, heel + Vector3(0, 0.0, 0.02 * H), Vector3.RIGHT, Vector3.BACK, 0.027 * H * k, 0.03 * H * k, 2.2, 0.03, fb, func(_p: Vector3, _v: Vector2) -> Array: return [col, mat])
		_stitch(o, r1, r0)


static func _skirt(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var H: float = j["H"]
	var col: Color = lk["bottom_col"]
	var top_y: float = float(j["hip"]) + 0.01 * H
	var bot_y: float = float(j["knee"]) + 0.04 * H
	var prev := PackedInt32Array()
	for i in 4:
		var t := float(i) / 3.0
		var y := lerpf(top_y, bot_y, t)
		var w: float = lerpf(0.108, 0.14, t) * H * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.8)
		var d: float = lerpf(0.074, 0.1, t) * H * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.8)
		var bones := [[RAIZ, 1.0]] if t < 0.3 else [[RAIZ, 0.5], [COXA_E, 0.25], [COXA_D, 0.25]]
		var ring := _ring(o, Vector3(0, y, -0.004 * H), Vector3.RIGHT, Vector3.BACK, w, d, 2.4, t * 0.4, bones, func(_p: Vector3, _v: Vector2) -> Array: return [col, M_CLOTH])
		if prev.size() > 0:
			_stitch(o, prev, ring)
		prev = ring


static func _belt(o: Out, j: Dictionary, lk: Dictionary) -> void:
	var H: float = j["H"]
	var y: float = float(lk["pants_top"]) - 0.004 * H
	var w: float = 0.104 * H * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.9)
	var d: float = 0.07 * H * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 1.0)
	var blk := Color(0.06, 0.06, 0.06)
	var r0 := _ring(o, Vector3(0, y - 0.012 * H, -0.002 * H), Vector3.RIGHT, Vector3.BACK, w, d, 2.6, 0.0, [[RAIZ, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [blk, M_LEATHER])
	var r1 := _ring(o, Vector3(0, y + 0.012 * H, -0.002 * H), Vector3.RIGHT, Vector3.BACK, w, d, 2.6, 0.03, [[RAIZ, 1.0]], func(_p: Vector3, _v: Vector2) -> Array: return [blk, M_LEATHER])
	_stitch(o, r0, r1)
	# coldre no lado direito
	_blob(o, Vector3(-w * 1.02, y - 0.04 * H, 0.0), Vector3(0.018, 0.05, 0.03) * H, blk, M_LEATHER, [[RAIZ, 1.0]], 3, 8)
