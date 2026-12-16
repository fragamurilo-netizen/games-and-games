class_name HumanBuilder
extends RefCounted
## Gera o corpo de uma pessoa: malha lisa com esqueleto de 60 ossos, a partir da aparência
## (altura, idade, sexo, corpo e rosto da `Anatomy`, pele, cabelo, barba e roupa).
## O corpo (tronco, pescoço, braços e pernas) é uma superfície só, subdividida de uma gaiola
## anatômica (`body/body_cage.gd`); cabeça, mãos, pés, cabelo e roupa se encaixam nela.
## Roupas são regiões do próprio corpo com outro material e folga (a camiseta cai reta do
## peito, a calça desce reta do joelho), com bainhas, golas e saias de verdade.
## Convenção: pés em y = 0, de frente para +Z, esquerda da pessoa = +X.

const Bn = preload("res://scripts/actors/body/bones.gd")
const Rig = preload("res://scripts/actors/body/rig.gd")
const Cage = preload("res://scripts/actors/body/body_cage.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const Hair = preload("res://scripts/actors/body/hair_mesh.gd")

const RAIZ := Bn.RAIZ
const COLUNA := Bn.COLUNA
const PEITO := Bn.PEITO
const PESCOCO := Bn.PESCOCO
const CABECA := Bn.CABECA
const OMBRO_E := Bn.OMBRO_E
const BRACO_E := Bn.BRACO_E
const ANTEBRACO_E := Bn.ANTEBRACO_E
const MAO_E := Bn.MAO_E
const OMBRO_D := Bn.OMBRO_D
const BRACO_D := Bn.BRACO_D
const ANTEBRACO_D := Bn.ANTEBRACO_D
const MAO_D := Bn.MAO_D
const COXA_E := Bn.COXA_E
const CANELA_E := Bn.CANELA_E
const PE_E := Bn.PE_E
const COXA_D := Bn.COXA_D
const CANELA_D := Bn.CANELA_D
const PE_D := Bn.PE_D
const BONE_NAMES := Bn.NAMES
const BONE_PARENT := Bn.PARENTS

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


## Prepara o que é igual para todo mundo (topologia do corpo, material). Chame na thread principal
## antes de montar corpos em outras threads.
static func warm_up() -> void:
	material()
	Cage.topo()


# ------------------------------------------------------------------ proporções e esqueleto

static func proportions(p: Dictionary) -> Dictionary:
	return Rig.proportions(p)


static func joint_positions(j: Dictionary) -> Array:
	return Rig.joint_positions(j)


## Posição de descanso (no corpo) de todos os 60 ossos.
static func all_joints(j: Dictionary) -> Array:
	var g := Rig.joint_positions(j)
	g.resize(Bn.TOTAL)
	var H: float = j["H"]
	for i in range(Bn.MAIN, Bn.TOTAL):
		var par: int = Bn.PARENTS[i]
		g[i] = g[par] if g[par] != null else Vector3.ZERO
	var lm := Head.landmarks(j)
	g[Bn.MANDIBULA] = lm["mandibula"]
	for s: int in [1, -1]:
		var e: Vector3 = lm["olho_%d" % s]
		g[Bn.OLHO_E if s == 1 else Bn.OLHO_D] = e
		g[Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D] = e
		g[Bn.SOBRANCELHA_E if s == 1 else Bn.SOBRANCELHA_D] = lm["sobrancelha_%d" % s]
		g[Bn.BOCA_E if s == 1 else Bn.BOCA_D] = lm["boca_%d" % s]
		var pe: Vector3 = g[Bn.PE_E if s == 1 else Bn.PE_D]
		g[Bn.DEDOS_PE_E if s == 1 else Bn.DEDOS_PE_D] = pe + Vector3(0, -pe.y * 0.7, 0.11 * H)
		var wr: Vector3 = g[Bn.MAO_E if s == 1 else Bn.MAO_D]
		for f in 5:
			for sg in 3:
				g[Bn.finger(s, f, sg)] = wr + Vector3(0, -0.05 * H - sg * 0.012 * H, 0.01 * H * (2 - f))
	return g


static func make_skeleton(j: Dictionary) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "esqueleto"
	var gp := all_joints(j)
	for i in Bn.TOTAL:
		sk.add_bone(Bn.NAMES[i])
		var par: int = Bn.PARENTS[i]
		if par >= 0:
			sk.set_bone_parent(i, par)
		var base: Vector3 = gp[par] if par >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, gp[i] - base)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	return sk


# ------------------------------------------------------------------ montagem

static func build(p: Dictionary) -> Dictionary:
	## {mesh: ArrayMesh, skeleton: Skeleton3D, j: proporções}
	var r := build_arrays(p)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r["arrays"], [], r["lods"], MO.FORMAT)
	mesh.surface_set_material(0, material())
	return {"mesh": mesh, "skeleton": make_skeleton(r["j"]), "j": r["j"]}


## Só os vetores (pode rodar fora da thread principal).
static func build_arrays(p: Dictionary) -> Dictionary:
	var j := proportions(p)
	var g := Rig.joint_positions(j)
	var o := MO.new()
	var look := _look(p, j)
	var gar := _garment(look, j)
	var body := Cage.build(o, j, g, gar["fit"], _body_paint(look, j, gar))
	var head := Head.build(o, j, look, Cage.row(Cage.FAM_T, 0, 12.0), body["pos"])
	Hair.build(o, head, j, look, body["pos"])
	_hat(o, j, look)
	for s: int in [1, -1]:
		_hand(o, j, look, s)
		_foot(o, j, look, s)
	if look["saia"]:
		_skirt(o, j, look)
	if look["cinto"]:
		_belt(o, j, look)
	o.normals_from_tris()
	var H: float = j["H"]
	var lods := {0.012 * H: o.lod1, 0.03 * H: o.lod2}
	return {"arrays": o.to_arrays(), "lods": lods, "j": j, "body": body}


static func instantiate(p: Dictionary) -> Node3D:
	## Nó pronto: Node3D > esqueleto > malha com pele (skin) ligada.
	return assemble(build(p))


static func assemble(r: Dictionary) -> Node3D:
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
		"eye_col": _c((j["f"] as Dictionary).get("olhos_cor", "#5a3a22")), "textura": j["textura"],
	}
	lk["top_mat"] = M_CLOTH if top in ["camisa", "blusa_social", "farda"] else M_KNIT
	lk["bottom_mat"] = M_DENIM if bottom == "calca_jeans" else M_CLOTH
	# compatibilidade com as peças antigas (saia, cinto)
	var H: float = j["H"]
	lk["pants_top"] = float(j["hip"]) + 0.018 * H
	return lk


static func _c(v: Variant) -> Color:
	if v is Color:
		return v
	return Color.html(str(v))


## Como cada peça veste: folga, caimento, até onde vai (em "s" das fileiras do corpo).
static func _garment(lk: Dictionary, j: Dictionary) -> Dictionary:
	var top: String = lk["top"]
	var bottom: String = lk["bottom"]
	var fit := {}
	var g := {"neck": "redondo", "tucked": false, "has_top": top != "nenhuma", "sleeve": -1.0, "top_lo": 99.0,
		"waist": 1.85, "leg": 8.0}
	match bottom:
		"calca_jeans":
			g["waist"] = 1.85
			g["leg"] = 8.0
			fit["ease_leg"] = 0.004
			fit["straight"] = 0.55
		"calca_social":
			g["waist"] = 2.35
			g["leg"] = 8.0
			fit["ease_leg"] = 0.007
			fit["straight"] = 0.85
		"bermuda":
			g["waist"] = 1.8
			g["leg"] = 3.55
			fit["ease_leg"] = 0.009
		"short":
			g["waist"] = 1.9
			g["leg"] = 1.6
			fit["ease_leg"] = 0.005
		"saia_social":
			g["waist"] = 2.35
			g["leg"] = -1.0
		_:
			g["leg"] = 1.4
	fit["leg"] = g["leg"]
	match top:
		"camiseta":
			g["top_lo"] = 1.25
			g["sleeve"] = 2.6
			fit["ease_top"] = 0.007
			fit["drape"] = 0.55
			fit["ease_arm"] = 0.006
		"camisa_polo":
			g["top_lo"] = 1.15
			g["sleeve"] = 2.4
			g["neck"] = "gola"
			fit["ease_top"] = 0.008
			fit["drape"] = 0.5
			fit["ease_arm"] = 0.006
		"regata":
			g["top_lo"] = 1.3
			g["neck"] = "regata"
			fit["ease_top"] = 0.004
			fit["drape"] = 0.3
		"camisa", "blusa_social", "farda":
			g["tucked"] = true
			g["top_lo"] = float(g["waist"]) - 0.1
			g["sleeve"] = 7.75
			g["neck"] = "gola" if top != "blusa_social" else "v"
			fit["ease_top"] = 0.009
			fit["drape"] = 0.35
			fit["ease_arm"] = 0.007
	if g["has_top"]:
		fit["top_lo"] = ceilf(float(g["top_lo"]))
		fit["top_hi"] = 10.0
	fit["sleeve"] = g["sleeve"]
	fit["sutia"] = true
	g["fit"] = fit
	return g


## Pintura do corpo em camadas: cada vértice leva a cor da pele e, para a peça de cima e a de baixo,
## a distância com sinal (em metros) até a borda da peça. A distância é contínua no corpo (mistura
## das famílias tronco/braço/perna pelo peso de cada uma), então o shader corta gola, cava, manga
## e barra por pixel.
static func _body_paint(lk: Dictionary, j: Dictionary, g: Dictionary) -> Callable:
	var skin: Color = lk["skin"]
	var top_c: Color = lk["top_col"]
	var top_m: int = lk["top_mat"]
	var bot_c: Color = lk["bottom_col"]
	var bot_m: int = lk["bottom_mat"]
	var H: float = j["H"]
	var has_top: bool = g["has_top"]
	var sleeve: float = g["sleeve"]
	var top_lo: float = g["top_lo"]
	var waist: float = g["waist"]
	var leg_end: float = g["leg"]
	if lk["saia"]:
		leg_end = 2.6
	var neck: String = g["neck"]
	var bikini: bool = not has_top and lk["fem"] and float(j["fdev"]) > 0.3
	if bikini:
		top_m = M_CLOTH
	var code: int = top_m + 16 * bot_m + (256 if g["tucked"] else 0)
	var navel := skin.darkened(0.25)
	var ut := 0.03 * H     # metros por fileira do tronco
	var ua := 0.04 * H     # por fileira do braço
	var ul := 0.058 * H    # por fileira da perna
	var kr := 0.085 * H    # metros por radiano em volta do tronco
	return func(_i: int, p: Vector3, fv: PackedFloat32Array) -> Array:
		var wsum := 0.0
		var st := 0.0
		var sb := 0.0
		var col := skin
		var m := fv[0]
		if m > 0.001:
			var s := fv[1]
			var a := absf(fv[2])
			var t := -0.2
			if has_top:
				var lo := (s - top_lo) * ut
				match neck:
					"redondo":
						t = minf(lo, (9.6 + 0.225 * (1.0 - cos(a)) - s) * ut)
					"v":
						t = minf(lo, (lerpf(8.6, 9.9, clampf(a / 0.9, 0.0, 1.0)) - s) * ut)
					"gola":
						t = minf(minf(lo, (10.6 - s) * ut), maxf((9.3 - s) * ut, (a - 0.22) * kr))
					"regata":
						var body := minf(lo, (lerpf(6.6, 7.15, smoothstep(0.4, 0.9, a)) - s) * ut)
						var ax := absf(p.x)
						var strap := minf(minf(ax - 0.042 * H, 0.072 * H - ax), minf((10.2 - s) * ut, (s - 6.0) * ut))
						t = maxf(body, strap)
			elif bikini:
				var band := minf((s - 5.45) * ut, (6.75 - s) * ut)
				t = minf(band, maxf((2.2 - a) * kr, minf((s - 6.2) * ut, (6.55 - s) * ut)))
			st += m * t
			sb += m * (waist - s) * ut
			wsum += m
			var nv := exp(-pow((s - 2.96) / 0.09, 2.0) - pow(a / 0.07, 2.0))
			if nv > 0.01:
				col = skin.lerp(navel, nv * m)
		m = fv[3]
		if m > 0.001:
			var s := fv[4]
			st += m * ((sleeve - s) * ua if has_top and sleeve > 0.0 else -(s + 0.5) * ua)
			sb -= m * 0.1
			wsum += m
		m = fv[6]
		if m > 0.001:
			var s := fv[7]
			st += m * (-s - top_lo) * ut
			sb += m * (leg_end - s) * ul
			wsum += m
		if wsum > 0.0:
			st /= wsum
			sb /= wsum
		return [col, MO.M_LAYERED, code, Color(top_c.r, top_c.g, top_c.b, st), Color(bot_c.r, bot_c.g, bot_c.b, sb)]


# ------------------------------------------------------------------ peças antigas (cabeça, mãos, pés, cabelo)

static func _se(theta: float, w: float, d: float, n: float) -> Vector2:
	var c := cos(theta)
	var s := sin(theta)
	return Vector2(w * signf(c) * pow(absf(c), 2.0 / n), d * signf(s) * pow(absf(s), 2.0 / n))


static func _se_normal(v: Vector2, w: float, d: float, n: float) -> Vector2:
	var gx := signf(v.x) * pow(absf(v.x) / maxf(w, 0.0001), n - 1.0) / maxf(w, 0.0001)
	var gy := signf(v.y) * pow(absf(v.y) / maxf(d, 0.0001), n - 1.0) / maxf(d, 0.0001)
	var g := Vector2(gx, gy)
	return g.normalized() if g.length() > 0.0 else Vector2(1, 0)




static func _ring(o: MO, center: Vector3, ax: Vector3, az: Vector3, w: float, d: float, n: float, t: float,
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


static func _stitch(o: MO, a: PackedInt32Array, b: PackedInt32Array) -> void:
	for k in RING:
		o.tri(a[k], b[k], a[k + 1])
		o.tri(a[k + 1], b[k], b[k + 1])


static func _cap(o: MO, ring: PackedInt32Array, tip: Vector3, nrm: Vector3, bw: Array, col: Color, mat: int) -> void:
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

static func head_center(j: Dictionary) -> Vector3:
	return Head.landmarks(j)["centro"]


static func head_radii(j: Dictionary) -> Vector3:
	return Head.landmarks(j)["raios"]


static func _blob(o: MO, center: Vector3, radii: Vector3, col: Color, mat: int, bw: Array, rows := 5, segs := 10, basis := Basis.IDENTITY) -> void:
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


static func _hat(o: MO, j: Dictionary, lk: Dictionary) -> void:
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


static func _limb(o: MO, pts: Array, radii: Array, bones: Array, paint: Callable, front := Vector3.BACK, n := 2.0, flat := 1.0) -> Array:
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



static func _hand(o: MO, j: Dictionary, lk: Dictionary, s: int) -> void:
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


static func _foot(o: MO, j: Dictionary, lk: Dictionary, s: int) -> void:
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


static func _skirt(o: MO, j: Dictionary, lk: Dictionary) -> void:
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


static func _belt(o: MO, j: Dictionary, lk: Dictionary) -> void:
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