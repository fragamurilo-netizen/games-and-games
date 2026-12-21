class_name Body3D
extends RefCounted
## Corpo 3D de malha contínua com esqueleto (pele presa aos ossos), montado por código a partir
## do físico do Rig2D: tronco com peitoral, costelas, cintura, glúteo e pescoço; braços com
## deltoide, bíceps e antebraço; pernas com quadríceps, joelho e panturrilha; pés, calção e cabeça
## com mandíbula. Cada parte é uma sequência de anéis (perfil anatômico) ligados em malha lisa.
##
## Pose de descanso: de pé, olhando para +X, braços e pernas para baixo, +Z é o lado direito
## do corpo. Os ossos não têm pai: a vista 3D dá a cada um a posição e a orientação no mundo
## (`pose_bone`), e a dobra do cotovelo, do joelho, da cintura e do pescoço sai da mistura de
## pesos entre dois ossos.

const Build3D := preload("res://scripts/ui/fight2d/athlete_build_3d.gd")
var build_shape: Build3D
var studio := false

const SEG := 24
const SEG_T := 36
const B_PELVIS := 0
const B_CHEST := 1
const B_HEAD := 2
## Por lado (0 = esquerdo, +Z; 1 = direito, -Z): osso = B_SIDE + lado * 5 + parte.
const B_SIDE := 3
const P_UARM := 0
const P_FARM := 1
const P_THIGH := 2
const P_SHIN := 3
const P_FOOT := 4
const NAMES := ["pelvis", "chest", "head", "uarm_l", "farm_l", "thigh_l", "shin_l", "foot_l", "uarm_r", "farm_r", "thigh_r", "shin_r", "foot_r"]
## Base de descanso dos membros (eixo Y do osso aponta para baixo, X para a frente) e do pé (Y
## para a frente, X para cima).
const LIMB := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
const FOOT := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))

## Perfis anatômicos (em U = tamanho da cabeça), usados também pelo boneco 2D de lado.
## Tronco: [altura a partir do quadril, meia largura, frente, trás]
const TORSO_TAB := [
	[-0.36, 0.30, 0.20, 0.22],
	[-0.22, 0.55, 0.30, 0.36],
	[-0.05, 0.68, 0.36, 0.44],
	[0.15, 0.70, 0.38, 0.44],
	[0.38, 0.66, 0.38, 0.38],
	[0.48, 0.63, 0.375, 0.36],
	[0.70, 0.575, 0.37, 0.34],
	[0.90, 0.57, 0.375, 0.34],
	[1.10, 0.60, 0.385, 0.355],
	[1.30, 0.65, 0.40, 0.38],
	[1.50, 0.72, 0.42, 0.42],
	[1.64, 0.76, 0.43, 0.44],
	[1.80, 0.80, 0.53, 0.46],
	[2.00, 0.82, 0.54, 0.48],
	[2.18, 0.82, 0.48, 0.48],
	[2.32, 0.78, 0.38, 0.46],
	[2.44, 0.56, 0.29, 0.40],
	[2.56, 0.33, 0.25, 0.32],
	[2.75, 0.27, 0.245, 0.28],
	[2.98, 0.26, 0.24, 0.27],
]
## Braço: [distância do ombro, frente (bíceps), trás (tríceps), fora, dentro]
const ARM_TAB := [
	[-0.1, 0.2, 0.2, 0.22, 0.18],
	[0.0, 0.29, 0.28, 0.32, 0.24],
	[0.14, 0.32, 0.31, 0.36, 0.25],
	[0.3, 0.3, 0.29, 0.33, 0.24],
	[0.46, 0.265, 0.27, 0.27, 0.23],
	[0.62, 0.29, 0.28, 0.24, 0.23],
	[0.85, 0.27, 0.26, 0.23, 0.22],
	[1.08, 0.22, 0.22, 0.21, 0.20],
	[1.25, 0.20, 0.21, 0.20, 0.19],
	[1.35, 0.19, 0.21, 0.20, 0.19],
	[1.46, 0.21, 0.20, 0.22, 0.20],
	[1.62, 0.22, 0.20, 0.23, 0.20],
	[1.90, 0.19, 0.18, 0.19, 0.18],
	[2.20, 0.15, 0.14, 0.155, 0.15],
	[2.45, 0.125, 0.115, 0.135, 0.13],
	[2.60, 0.115, 0.105, 0.13, 0.125],
]
## Perna: [distância do quadril, frente (quadríceps, canela), trás (posterior, panturrilha), fora, dentro]
const LEG_TAB := [
	[-0.08, 0.30, 0.32, 0.31, 0.28],
	[0.12, 0.37, 0.39, 0.38, 0.34],
	[0.45, 0.39, 0.375, 0.365, 0.34],
	[0.80, 0.365, 0.345, 0.335, 0.325],
	[1.15, 0.32, 0.30, 0.29, 0.29],
	[1.45, 0.26, 0.25, 0.24, 0.255],
	[1.68, 0.225, 0.22, 0.215, 0.225],
	[1.85, 0.215, 0.20, 0.21, 0.21],
	[2.02, 0.20, 0.205, 0.20, 0.20],
	[2.25, 0.19, 0.26, 0.225, 0.215],
	[2.50, 0.185, 0.285, 0.235, 0.22],
	[2.85, 0.165, 0.22, 0.18, 0.175],
	[3.20, 0.14, 0.155, 0.14, 0.14],
	[3.48, 0.12, 0.125, 0.125, 0.12],
	[3.62, 0.115, 0.12, 0.13, 0.125],
	[3.70, 0.11, 0.12, 0.12, 0.115],
]

var skel: Skeleton3D
var mesh_i: MeshInstance3D
var mat: StandardMaterial3D
## Posição de descanso de cada osso e comprimento de descanso (para esticar no eixo).
var rest_pos: Array = []
var rest_len: Array = []
## Meia largura dos ombros e do quadril (onde nascem braços e pernas), já na escala do lutador.
var sw := 0.66
var hw := 0.36
var H := 1.0

var _vs := PackedVector3Array()
# Canal alfa reservado à separação dos meios na pele opaca.
# 0.0 indica cabelo, 0.5 tecido e 1.0 pele.
var _cs := PackedColorArray()
var _bs := PackedInt32Array()
var _ws := PackedFloat32Array()
var _idx := PackedInt32Array()
var _uv := PackedVector2Array()
var _centers := {}
var _seams: Array = []

## Faixas da textura de músculos (ver `muscle_texture`): tronco, braço, perna e o branco.
const V_TORSO := [0.02, 0.50]
const V_ARM := [0.54, 0.72]
const V_LEG := [0.76, 0.94]
const V_WHITE := 0.98
static var _tex_cache := {}
## Retém a base na CPU para pintar a tinta sem ler a textura da GPU.
static var _muscle_sources := {}


## Pele na luz do ginásio: o tom claro perde um pouco de brilho e ganha cor, senão estoura e o
## lutador fica com cara de manequim; o tom escuro quase não muda.
static func skin_tone(c: Color) -> Color:
	var t := smoothstep(0.36,0.95,c.v)
	return Color.from_hsv(c.h, minf(0.82, c.s * 1.012 + 0.019), c.v * lerpf(1.05, 0.75, t), c.a)


static func side_bone(side: int, part: int) -> int:
	return B_SIDE + side * 5 + part


## Monta o corpo do lutador (ou do árbitro) e põe na cena `parent`.
static func build(r: Rig2D, parent: Node, detailed := false) -> Body3D:
	var b := Body3D.new()
	b.studio = detailed
	b._make(r, parent)
	return b


func _make(r: Rig2D, parent: Node) -> void:
	H = r.height_k
	build_shape = Build3D.new(r)
	var is_ref := r.outfit in ["ref", "polo", "suit", "ring"]
	sw = 0.66 * r.chest_k * H
	hw = 0.36 * H * clampf(0.93 + r.leg_k * 0.07,0.96,1.08)
	if build_shape.active:
		sw = (sw + 0.066*H)*(0.51 + 0.49*build_shape.shoulders)
		hw *= 0.66+0.34*build_shape.contour.pelvis
	var y_sh := (r.torso_length - 0.299) * H
	var y_neck := r.torso_length * H
	var y_head := (r.torso_length + r.neck_length + Rig2D.R_HEAD) * H
	rest_pos.resize(NAMES.size())
	rest_len.resize(NAMES.size())
	rest_pos[B_PELVIS] = Vector3.ZERO
	rest_pos[B_CHEST] = Vector3(0, y_neck, 0)
	rest_pos[B_HEAD] = Vector3(0, y_head, 0)
	rest_len[B_PELVIS] = 1.0
	rest_len[B_CHEST] = 1.0
	rest_len[B_HEAD] = 1.0
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var sh := Vector3(0, y_sh, z * sw)
		var hip := Vector3(0, 0, z * hw)
		rest_pos[side_bone(s, P_UARM)] = sh
		rest_pos[side_bone(s, P_FARM)] = sh + Vector3(0, -r.upper_arm * H * r.reach_k, 0)
		rest_pos[side_bone(s, P_THIGH)] = hip
		rest_pos[side_bone(s, P_SHIN)] = hip + Vector3(0, -r.thigh_length * H, 0)
		rest_pos[side_bone(s, P_FOOT)] = hip + Vector3(0, -(r.thigh_length + r.shin_length) * H, 0)
		rest_len[side_bone(s, P_UARM)] = r.upper_arm * H * r.reach_k
		rest_len[side_bone(s, P_FARM)] = r.forearm * H * r.reach_k
		rest_len[side_bone(s, P_THIGH)] = r.thigh_length * H
		rest_len[side_bone(s, P_SHIN)] = r.shin_length * H
		rest_len[side_bone(s, P_FOOT)] = 0.55 * H
	_torso(r, is_ref or r.outfit == "walk")
	_head(r)
	var left_end := 0
	for s in 2:
		_arm(r, s, is_ref or r.outfit == "walk")
		_leg(r, s, is_ref)
		_foot(r, s, is_ref)
		if s == 0:
			left_end = _uv.size()
	var texture := _skin_map(r, left_end)
	# Esqueleto
	skel = Skeleton3D.new()
	for i in NAMES.size():
		skel.add_bone(NAMES[i])
		var basis := Basis.IDENTITY
		if i >= B_SIDE:
			basis = FOOT if (i - B_SIDE) % 5 == P_FOOT else LIMB
		skel.set_bone_rest(i, Transform3D(basis, rest_pos[i]))
	skel.reset_bone_poses()
	parent.add_child(skel)
	# Malha
	var ns := _normals()
	if not is_ref and r.outfit != "walk":
		_blend_shoulders(ns,r)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _vs
	# O material usa a posição original, antes da dobra dos ossos,
	# para manter suor e marcas do combate nos mesmos pontos da pele.
	arr[Mesh.ARRAY_CUSTOM0] = _vs.to_byte_array().to_float32_array()
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = _cs
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_BONES] = _bs
	arr[Mesh.ARRAY_WEIGHTS] = _ws
	arr[Mesh.ARRAY_INDEX] = _idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness = 0.55
	mat.metallic_specular = 0.4
	mat.rim_enabled = true
	mat.rim = 0.16
	mat.rim_tint = 0.6
	mesh_i = MeshInstance3D.new()
	mesh_i.mesh = m
	mesh_i.material_override = mat
	mesh_i.extra_cull_margin = 40.0
	skel.add_child(mesh_i)
	mesh_i.skin = skel.create_skin_from_rest_transforms()
	mesh_i.skeleton = mesh_i.get_path_to(skel)
	_vs = PackedVector3Array()
	_cs = PackedColorArray()
	_bs = PackedInt32Array()
	_ws = PackedFloat32Array()
	_idx = PackedInt32Array()
	_uv = PackedVector2Array()
	_centers = {}
	_seams = []


## Põe o osso no mundo: origem, eixo do osso (`y`, de `a` para `b`), e para onde aponta a frente.
## `thick` engrossa (músculo contraído, respiração).
func pose_limb(bone: int, a: Vector3, b: Vector3, front: Vector3, thick: float = 1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.0001:
		return
	var y := d / l
	var x := front - y * front.dot(y)
	if x.length() < 0.001:
		x = y.cross(Vector3.BACK)
		if x.length() < 0.001:
			x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	skel.set_bone_pose_position(bone, a)
	skel.set_bone_pose_rotation(bone, Basis(x, y, z).get_rotation_quaternion())
	skel.set_bone_pose_scale(bone, Vector3(thick, l / float(rest_len[bone]), thick))


## Osso do tronco ou da cabeça: origem e base (frente, cima, lado) já ortonormal.
func pose_block(bone: int, origin: Vector3, basis: Basis, scale: Vector3 = Vector3.ONE) -> void:
	skel.set_bone_pose_position(bone, origin)
	skel.set_bone_pose_rotation(bone, basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(bone, scale)


func set_visible(v: bool) -> void:
	skel.visible = v


# --- Construção da malha -----------------------------------------------------------------

## Anel de `n` + 1 vértices em volta de `c` (o último repete o primeiro, para a textura fechar): o
## ângulo 0 aponta para `ax` (frente) e 90° para `az`. rad = [frente, trás, +az, -az]; `e` < 1
## deixa o corte mais quadrado. mods = [[ângulo, largura, ganho de raio, escurecimento], ...]
## (sulcos e volumes). `v` é a linha da textura de músculos.
func _ring(n: int, c: Vector3, ax: Vector3, az: Vector3, rad: Array, e: float, col: Color, b0: int, b1: int, w1: float, mods: Array = [], v: float = V_WHITE) -> int:
	var start := _vs.size()
	for k in n + 1:
		var th := TAU * float(k % n) / float(n)
		var cx := cos(th)
		var sz := sin(th)
		var rx := float(rad[0] if cx >= 0.0 else rad[1]) * signf(cx) * pow(absf(cx), e)
		var rz := float(rad[2] if sz >= 0.0 else rad[3]) * signf(sz) * pow(absf(sz), e)
		var gain := 1.0
		var dark := 0.0
		for m: Array in mods:
			var d := angle_difference(th, float(m[0]))
			var g := exp(-(d * d) / (float(m[1]) * float(m[1])))
			gain += float(m[2]) * g
			dark += float(m[3]) * g
		_vs.append(c + (ax * rx + az * rz) * gain)
		_cs.append(col.darkened(clampf(dark, 0.0, 0.6)) if dark >= 0.0 else col.lightened(clampf(-dark, 0.0, 0.5)))
		_uv.append(Vector2(0.5 + float(k) / float(n), v))
		_bs.append_array(PackedInt32Array([b0, b1, 0, 0]))
		_ws.append_array(PackedFloat32Array([1.0 - w1, w1, 0.0, 0.0]))
	_centers[start] = c
	_seams.append([start, start + n])
	return start


func _tri(a: int, b: int, c: int, out: Vector3) -> void:
	var n := (_vs[a] - _vs[c]).cross(_vs[a] - _vs[b])
	if n.dot(out) >= 0.0:
		_idx.append_array(PackedInt32Array([a, b, c]))
	else:
		_idx.append_array(PackedInt32Array([a, c, b]))


func _bridge(a: int, b: int, n: int) -> void:
	var ca: Vector3 = _centers[a]
	var cb: Vector3 = _centers[b]
	var mid := (ca + cb) * 0.5
	for k in n:
		var i0 := a + k
		var i1 := a + k + 1
		var j0 := b + k
		var j1 := b + k + 1
		var out := (_vs[i0] + _vs[i1] + _vs[j0] + _vs[j1]) * 0.25 - mid
		_tri(i0, i1, j1, out)
		_tri(i0, j1, j0, out)


## Fecha a ponta de um tubo num vértice.
func _cap(a: int, n: int, tip: Vector3, col: Color, b0: int, b1: int = 0, w1: float = 0.0) -> void:
	var t := _vs.size()
	_vs.append(tip)
	_cs.append(col)
	_uv.append(Vector2(0.5, _uv[a].y))
	_bs.append_array(PackedInt32Array([b0, b1, 0, 0]))
	_ws.append_array(PackedFloat32Array([1.0 - w1, w1, 0.0, 0.0]))
	var c: Vector3 = _centers[a]
	var out := tip - c
	if out.length() < 0.0001:
		out = Vector3.UP
	for k in n:
		_tri(t, a + k, a + k + 1, out)


## Esfera presa a um osso (enche a dobra do cotovelo e do joelho).
func _ball(c: Vector3, rad: float, col: Color, bone: int) -> void:
	var prev := -1
	var rings := 5
	for i in range(1, rings):
		var a := PI * float(i) / float(rings)
		var st := _ring(10, c + Vector3(0, cos(a) * rad, 0), Vector3.RIGHT, Vector3.BACK, [sin(a) * rad, sin(a) * rad, sin(a) * rad, sin(a) * rad], 1.0, col, bone, bone, 0.0)
		_centers[st] = c
		if prev < 0:
			_cap(st, 10, c + Vector3(0, rad, 0), col, bone)
		else:
			_bridge(prev, st, 10)
		prev = st
	_cap(prev, 10, c - Vector3(0, rad, 0), col, bone)


## Liga uma sequência de anéis numa pele só. Cada anel é {k, c, ax, az, rad, e, b0, b1, w1, mods, v};
## `look_at` recebe o meio entre dois anéis e devolve [cor] daquele trecho (quando a cor muda de
## um trecho para o outro o anel é repetido, e a divisa da roupa fica nítida).
## Devolve [primeiro anel, último anel].
func _loft(rings: Array, n: int, look_at: Callable) -> Array:
	var prev := -1
	var first := -1
	for i in rings.size():
		var g: Dictionary = rings[i]
		var below: Array = look_at.call((float(rings[i - 1]["k"]) + float(g["k"])) * 0.5) if i > 0 else []
		var above: Array = look_at.call((float(g["k"]) + float(rings[i + 1]["k"])) * 0.5) if i < rings.size() - 1 else below
		if i > 0:
			var st := _ring(n, g["c"], g["ax"], g["az"], g["rad"], float(g["e"]), below[0], int(g["b0"]), int(g["b1"]), float(g["w1"]), g["mods"], float(g.get("v", V_WHITE)))
			_bridge(prev, st, n)
			prev = st
		if i < rings.size() - 1 and (i == 0 or not (above[0] as Color).is_equal_approx(below[0])):
			prev = _ring(n, g["c"], g["ax"], g["az"], g["rad"], float(g["e"]), above[0], int(g["b0"]), int(g["b1"]), float(g["w1"]), g["mods"], float(g.get("v", V_WHITE)))
		if first < 0:
			first = prev
	return [first, prev]


func _normals() -> PackedVector3Array:
	var ns := PackedVector3Array()
	ns.resize(_vs.size())
	for i in range(0, _idx.size(), 3):
		var a := _idx[i]
		var b := _idx[i + 1]
		var c := _idx[i + 2]
		var n := (_vs[a] - _vs[c]).cross(_vs[a] - _vs[b])
		ns[a] += n
		ns[b] += n
		ns[c] += n
	for sm: Array in _seams:
		var sum := ns[int(sm[0])] + ns[int(sm[1])]
		ns[int(sm[0])] = sum
		ns[int(sm[1])] = sum
	for i in ns.size():
		ns[i] = ns[i].normalized() if ns[i].length() > 0.000001 else Vector3.UP
	return ns


## O plano da pele continua da clavícula até o deltoide. Perto da
## inserção, as duas seções compartilham normal, peso e luz de recorte.
func _blend_shoulders(normals: PackedVector3Array, r: Rig2D) -> void:
	for i in normals.size():
		var bone := _bs[4*i]
		var arm := bone == side_bone(0,P_UARM) or bone == side_bone(1,P_UARM)
		if bone != B_PELVIS and not arm:
			continue
		var q := _vs[i]/H
		var y := r.torso_length-q.y
		var width := absf(q.z)-sw/H
		if y < 0.016 or y > 0.836 or width < -0.38 or width > 0.23:
			continue
		var weight := (1.0-smoothstep(0.32,0.823,y))*smoothstep(-0.38,-0.19,width)*(1.0-smoothstep(0.067,0.23,width))
		var normal := Vector3(q.x*2.49,0.74-y*1.31,q.z*0.663).normalized()
		normals[i] = normals[i].lerp(normal,weight*0.94).normalized()
		if arm and weight > 0.0:
			var root := maxf(_ws[4*i+1],weight*0.221)
			_bs[4*i+1] = B_CHEST
			_ws[4*i+1] = root
			_ws[4*i] = 1.0-root


static func _lerp_row(a: Array, b: Array, t: float) -> Array:
	var o: Array = []
	for i in a.size():
		o.append(lerpf(float(a[i]), float(b[i]), t))
	return o


## Linha da tabela na altura `y` (interpola entre as duas vizinhas).
static func _row_at(tab: Array, y: float) -> Array:
	for i in range(tab.size() - 1):
		if y <= float(tab[i + 1][0]):
			var t := clampf((y - float(tab[i][0])) / maxf(0.0001, float(tab[i + 1][0]) - float(tab[i][0])), 0.0, 1.0)
			return _lerp_row(tab[i], tab[i + 1], t)
	return tab[tab.size() - 1]


func _surface_type(start: int, kind: float) -> void:
	for i in range(start,_cs.size()):
		_cs[i].a = kind


func _torso(r: Rig2D, is_ref: bool) -> void:
	var form: Dictionary = r.face.get("anatomy", {})
	var bel := clampf(r.belly, 0.0, 1.2)
	var mus := build_shape.cut
	var trap := clampf(float(r.face.get("trap",0.3)),0.0,1.0)
	var tab := TORSO_TAB
	# Alturas dos anéis: as da tabela, mais os sulcos do abdômen e a gola do árbitro.
	var ys: Array = []
	for row: Array in tab:
		ys.append(float(row[0]))
	var lean := bel < 0.25 and not is_ref
	if lean:
		ys.append_array([0.80, 1.00, 1.20, 1.40])
	ys.append_array([0.01,0.25,0.327,0.43,0.53,0.61,0.748,0.84,0.96,1.035,1.146,1.235,1.36,1.472,1.56,1.603,1.668,1.71,1.91,2.10,2.25,2.38,2.485,2.522,2.62,2.67,2.85,2.935])
	if is_ref:
		ys.append_array([2.46,2.5,2.53])
	ys.sort()
	var skin := skin_tone(r.skin)
	var rings: Array = []
	for y: float in ys:
		var row := torso_row(r, y)
		var w := float(row[0])
		var f := float(row[1])
		var bk := float(row[2])
		var rib := smoothstep(0.85,1.63,y) * (1.0 - smoothstep(2.25,2.58,y))
		var neck := smoothstep(2.4,2.74,y)
		var waist := smoothstep(0.0,0.7,y) * (1.0-smoothstep(0.88,1.51,y))
		var tone := (float(form.get("waist",1.0))-1.0) * waist
		var pec := (float(form.get("pecs",1.0))-1.0) * rib
		var lats := (float(form.get("lats",1.0))-1.0) * rib
		w *= (1.0 + 0.047 * rib + 0.48*tone + 0.44*lats + neck * (r.neck_k - 0.89))
		f *= (1.0 + 0.57 * tone + 0.62 * pec + neck * (r.neck_k - 0.88))
		bk *= (1.0 + 0.53 * tone + 0.67 * lats + neck * (r.neck_k - 0.88))
		# O trapézio ganha altura na parte posterior. A garganta mantém
		# uma curva contínua até a abertura entre as duas clavículas.
		var transition := smoothstep(2.15,2.55,y)
		var column := smoothstep(2.46,2.89,y)
		var neck_width := clampf(0.251*r.neck_k + 0.018*trap,0.209,0.282)*(0.91 if r.fem else 1.0)
		if build_shape.active:
			neck_width *= 1.0 + 0.073*build_shape.grip + 0.045*build_shape.mass - 0.038*build_shape.youth
			var core := build_shape.contour
			var middle := core.hip_profile(y,f,bk)
			w *= 1.0 + waist*(0.116*build_shape.mass+0.058*build_shape.age+0.048*core.soft-0.039*mus)
			w *= 1.0 + rib*(0.042*build_shape.mass+0.036*build_shape.grip+0.018*build_shape.boxing)
			w *= 1.0 + (1.0-smoothstep(0.1,0.715,y))*(core.pelvis-1.0)*0.57
			f = lerpf(f,middle.x,0.72) + waist*(0.045*build_shape.age+0.037*core.soft)
			bk = lerpf(bk,middle.y,0.66) + rib*(0.026*build_shape.grip+0.026*mus)
			# O forro fica dentro do calção, inclusive nos chutes.
			var lining := lerpf(0.794,1.0,smoothstep(0.112,0.385,y))
			f *= lining
			bk *= lining
			w *= lining
			var sternum := exp(-pow((y-1.935)/0.295,2.0))
			f -= sternum*(0.049-0.019*mus+0.024*build_shape.youth)
			var slope := float(form.get("slope",0.0))
			w += exp(-pow((y-2.372)/0.167,2.0))*(0.56*slope+0.028*build_shape.grip)
		var shoulder := smoothstep(2.16,2.34,y) * (1.0 - smoothstep(2.34,2.545,y))
		w = lerpf(w,neck_width,column)
		w -= shoulder*(0.056 - 0.029*trap)
		w *= 1.0 - 0.045*transition*(1.0-column)
		f = lerpf(f,neck_width*0.876,column)
		bk = lerpf(bk,neck_width*1.063,column)
		if y > 2.4:
			# O trapézio se afunila progressivamente em direção à nuca.
			var t := clampf((y-2.4)/0.58,0.0,1.0)
			var neck_back := neck_width * (1.097 + 0.093 * t)
			bk = lerpf(neck_back,bk, pow(1.0-t, 1.37))
			w = lerpf(w,neck_width + 0.241 * pow(1.0-t,3.4),smoothstep(2.4,2.59,y))
			f = lerpf(f,neck_width*0.84 + 0.075*pow(1.0-t,2.0),smoothstep(2.4,2.69,y))
		var mods: Array = []
		if y >= 2.18:
			for side: float in [-1.0,1.0]:
				var tendon := transition * (1.0-smoothstep(2.71,2.97,y))
				var medial := 0.205+0.883*smoothstep(2.365,2.95,y)
				mods.append([side*medial,0.212,0.086*tendon,-0.033*tendon])
				mods.append([side*(medial+0.246),0.247,-0.063*tendon,0.131*tendon])
				mods.append([side*2.23,0.39,0.14*shoulder,-0.014])
				var collar := exp(-pow((y-2.299)/0.073,2.0))
				mods.append([side*0.607,0.436,0.052*collar,-0.059*collar])
			mods.append([0.0,0.327,-0.093*shoulder,0.154*shoulder])
		if y >= 0.55 and y <= 2.25 and bel < 0.5:
			mods.append([0.0, 0.15, -0.035 if y < 1.55 else -0.05, 0.09]) # linha do meio
		if y >= 0.4 and y <= 2.3:
			mods.append([PI, 0.2, -0.05, 0.09]) # espinha
		if y >= -0.3 and y <= 0.2:
			mods.append([PI, 0.16, -0.07, 0.1]) # entre os glúteos
		if not is_ref and 1.4 < y and y < 2.35:
			var chest := exp(-pow((y-1.858)/0.244,2.0))
			var fold := exp(-pow((y-1.623)/0.052,2.0))
			for side: float in [-1.0,1.0]:
				mods.append([side*0.543,0.367,chest*(0.067+mus*0.066),-chest*0.023])
				mods.append([side*0.493,0.476,-fold*0.052,fold*0.098])
				mods.append([side*1.066,0.19,-chest*0.046,0.119*chest])
		if not is_ref and y > 0.5 and y < 1.65:
			var flank := exp(-pow((y-1.038)/0.541,2.0))
			var tone_k := flank*mus*(1.0-bel*0.8)
			for side: float in [-1.0,1.0]:
				var node := cos((y-1.05+side*0.012)*TAU/0.225)
				mods.append([side*0.223,0.169,tone_k*(0.039+0.027*node),-0.009*tone_k*node])
				mods.append([side*0.529,0.109,-0.055*tone_k,0.088*tone_k])
				mods.append([side*(0.814+(y-1.0)*0.506),0.21,0.043*tone_k,0.022*flank])
				mods.append([side*2.832,0.178,0.089*tone_k,-0.013*tone_k])
		if is_equal_approx(y, 1.64):
			mods.append([0.0, 1.05, -0.009, 0.041]) # dobra debaixo do peitoral
		if lean and (is_equal_approx(y, 0.80) or is_equal_approx(y, 1.00) or is_equal_approx(y, 1.20) or is_equal_approx(y, 1.40)):
			mods.append([0.0, 0.39, -0.009*mus, 0.027*mus]) # gomos
		if y >= 1.3 and y <= 2.0:
			mods.append([PI * 0.5 + 0.5, 0.35, 0.03 * mus, 0.0]) # dorsal aparecendo de frente
			mods.append([-PI * 0.5 - 0.5, 0.35, 0.03 * mus, 0.0])
		if not is_ref and y > 1.5 and y <= 2.44:
			var span := 2.75 - (2.44-y) * 0.47
			for side: float in [-1.0,1.0]:
				mods.append([side * span, 0.25, 0.057, -0.012])
				mods.append([side * (span - 0.25),0.21,-0.033,0.12])
		if y > 2.44:
			mods.append([0.0,0.66,-0.024,0.082 + 0.21 * column])
		var b0 := B_PELVIS
		var b1 := B_CHEST
		var w1 := smoothstep(0.35, 1.45, y)
		if y > 2.5:
			b0 = B_CHEST
			b1 = B_HEAD
			w1 = smoothstep(2.531, 2.953, y)
		rings.append({"k": y, "c": Vector3(0, (y * r.torso_length / Rig2D.L_TORSO if y <= Rig2D.L_TORSO else r.torso_length + (y - Rig2D.L_TORSO) * r.neck_length / Rig2D.L_NECK) * H, 0), "ax": Vector3.RIGHT, "az": Vector3.BACK, "rad": [f * H, bk * H, w * H, w * H],
			"e": 0.882 + 0.105*transition, "b0": b0, "b1": b1, "w1": w1, "mods": mods,
			"v": V_WHITE if is_ref else lerpf(V_TORSO[0], V_TORSO[1], (y + 0.47) / 3.47)})
	# A nuca sobe por dentro do occipital. Encerrar a seção logo
	# acima da gola formava um cone exposto entre barba e trapézio.
	var top: Dictionary = rings[-1]
	var head: Vector3 = rest_pos[B_HEAD]
	for row: Array in [[0.399,1.005,0.009],[0.331,0.987,0.024],[0.253,0.957,0.047],[0.193,0.891,0.048],[0.127,0.662,0.033]]:
		var neck := top.duplicate()
		neck.c = head+Vector3(-float(row[2]),-float(row[0]),0)*H
		neck.k = 3.43-float(row[0])
		neck.rad = [top.rad[0]*row[1],top.rad[1]*row[1]*(1.0-0.143*smoothstep(0.0,0.17,0.399-float(row[0]))),top.rad[2]*row[1],top.rad[3]*row[1]]
		rings.append(neck)
	# Roupa por faixa de altura: calção, cós, camisa do árbitro, top das mulheres.
	var cos_col := r.shirt.lightened(0.1) if is_ref else (r.trim if r.kit_band else r.shorts.lightened(0.09))
	var top_col := r.shorts.darkened(0.15)
	var look := func(y: float) -> Array:
		if y <= 0.339:
			return [r.shorts]
		if y <= 0.48:
			return [cos_col]
		if is_ref and y <= 2.53:
			return [r.shirt if y < 2.47 else r.trim.darkened(0.25)]
		if r.fem and not is_ref and y >= 1.5 and y <= 2.18:
			return [r.trim if y < 1.56 else top_col]
		return [skin]
	var first_vertex := _vs.size()
	var ends := _loft(rings, SEG_T, look)
	# Alças do top, gola do agasalho, lapelas e gravata do locutor.
	for i in range(first_vertex, _vs.size()):
		var q := _vs[i] / H
		var y := q.y * Rig2D.L_TORSO / r.torso_length
		var z := absf(q.z)
		if y <= 0.485 or (is_ref and y <= 2.53) or (r.fem and y>1.492 and y<2.189):
			_cs[i].a = 0.5
		if r.outfit == "suit" and q.x > 0.11 and y > 0.96 and y <= 2.52:
			var lapel := 0.035 + smoothstep(1.04,2.52,y) * 0.32
			if z < lapel:
				_cs[i] = r.trim.darkened(0.47) if z < 0.067 else Color("#D2D0CD")
			elif z < lapel + 0.14:
				_cs[i] = r.shirt.lightened(0.07)
		elif is_ref and y < 2.48 and y > 0.52:
			if r.outfit == "walk" and z < 0.04 and q.x > 0.0:
				_cs[i] = r.shirt.lerp(r.trim,0.29)
		elif y < 0.4 and z > 0.51:
			_cs[i] = r.shorts.lerp(r.trim, 0.09)
	_cap(ends[0], SEG_T, Vector3(0, -0.47 * H, 0), r.shorts, B_PELVIS)
	_cap(ends[1], SEG_T, (rest_pos[B_HEAD] as Vector3) + Vector3.DOWN*0.108*H, skin, B_HEAD)
	if r.fem and not is_ref:
		var straps := _cs.size()
		_straps(first_vertex,ends[1],top_col,r)
		_surface_type(straps,0.5)


## A alça acompanha o volume real do tórax, passa pelo ombro e afunila
## nas costas. Os dois debruns têm vértices próprios, sem borrar na pele.
func _straps(start: int, last: int, color: Color, r: Rig2D) -> void:
	for side in [-1,1]:
		for sign_x in [-1,1]:
			var prev := -1
			var last_y := 0.0
			for row in range(start,last+1,SEG_T+1):
				var y := _vs[row].y * Rig2D.L_TORSO/(r.torso_length*H)
				if y < 2.171 or y < last_y + 0.001 or y > 2.527:
					continue
				last_y = y
				var t := smoothstep(2.18,2.522,y)
				var i0 := _vs.size()
				var base := 0 if sign_x > 0 else SEG_T/2
				var turn := int(side) * int(sign_x)
				var full := absf(_vs[posmod(base + SEG_T/4 * turn,SEG_T)+row].z)
				var z_mid := lerpf((0.451 if sign_x > 0 else 0.296) * r.chest_k * H,full*0.828,t)
				var width := minf((0.163-0.073*t)*H,full-z_mid)
				for offset in [-1.0,-0.84,-0.71,-0.36,0.0,0.38,0.74,0.86,1.0]:
					var target := z_mid + width * float(offset)
					var a := _vs[row+base]
					for m in range(1, SEG_T/4+1):
						var b := _vs[row+posmod(base+m*turn,SEG_T)]
						if absf(b.z) >= target:
							var k := clampf(inverse_lerp(absf(a.z),absf(b.z),target),0.0,1.0)
							a = a.lerp(b,k)
							break
						a = b
					var pad := Vector3(sign_x,0.56*t,0.35*float(side)).normalized()*H*0.017
					var accent := absf(float(offset)) > 0.83
					_vs.append(a + pad)
					_cs.append(r.trim if accent else color.lightened(0.014))
					_uv.append(Vector2(0.5,V_WHITE))
					_bs.append_array([B_CHEST,0,0,0])
					_ws.append_array([1.0,0.0,0.0,0.0])
				if prev >= 0:
					for k in 8:
						_tri(prev+k,prev+k+1,i0+k,Vector3.RIGHT*sign_x)
						_tri(prev+k+1,i0+k+1,i0+k,Vector3.RIGHT*sign_x)
				prev = i0


## Meia largura, frente e trás do tronco na altura `y` (em U), já com o físico do lutador:
## peito e ombros pelo tórax, cintura pela barriga, quadril pelas pernas.
static func torso_row(r: Rig2D, y: float) -> Array:
	var row := _row_at(TORSO_TAB, y)
	var ck := r.chest_k
	var dk := 0.88 + 0.12 * ck
	var bel := clampf(r.belly, 0.0, 1.2)
	var hipk := (0.94 + 0.06 * r.leg_k) * (1.05 if r.fem else 1.0)
	var w := float(row[1])
	var f := float(row[2])
	var bk := float(row[3])
	var chest_t := smoothstep(0.9, 1.6, y) * (1.0 - smoothstep(2.4, 2.6, y))
	var waist_t := smoothstep(0.2, 0.7, y) * (1.0 - smoothstep(1.0, 1.6, y))
	var hip_t := 1.0 - smoothstep(0.3, 0.7, y)
	w *= lerpf(1.0, ck, chest_t) * lerpf(1.0, hipk, hip_t) * (1.0 + 0.16 * bel * waist_t)
	f *= lerpf(1.0, dk, chest_t) * (1.0 + 0.55 * bel * waist_t) * (1.0 + 0.2 * bel * smoothstep(1.0, 1.4, y) * (1.0 - smoothstep(1.4, 1.8, y)))
	bk *= lerpf(1.0, dk, chest_t) * (1.0 + 0.1 * bel * waist_t)
	if not r._clothed() and not r.boxing:
		# Dorsal e peitoral em perfil. O ajuste termina antes do pescoço
		# e do cós, mantendo as junções da roupa e os pontos de impacto.
		var depth := chest_t * (0.045 if r.fem else 0.079)
		f *= 1.0 + depth
		bk *= 1.0 + depth * 0.72
	if y > 2.5:
		w *= 0.86 + 0.14 * ck
		bk *= 0.86 + 0.14 * ck
	if r.fem:
		# Corpo de mulher: busto à frente, costela estreita, cintura fina, quadril e glúteo cheios
		var bust_t := exp(-pow((y - 1.87) / 0.21, 2.0))
		var waist_g := exp(-pow((y - 1.0) / 0.4, 2.0))
		var hip_g := exp(-pow((y - 0.05) / 0.33, 2.0))
		var rib := smoothstep(1.3, 1.7, y) * (1.0 - smoothstep(2.3, 2.5, y))
		f += (0.02 + 0.12 * r.bust) * bust_t
		f *= 1.0 - (0.1 - 0.05 * r.waist) * waist_g
		# Costas e dorsal mais finas que as do homem (sem o "V" largo) e quadril e glúteo mais cheios.
		w *= (1.0 - (0.15 - 0.09 * r.waist) * waist_g) * (1.0 - 0.08 * rib) * (1.0 + (0.04 + 0.11 * r.hips) * hip_g)
		bk *= (1.0 - 0.07 * waist_g) * (1.0 - 0.11 * rib)
		bk += (0.05 + 0.1 * r.hips) * hip_g
	return [w, f, bk]


## Escala de grossura do braço e da perna pelo físico (a mesma no 2D e no 3D).
static func arm_scale(r: Rig2D) -> float:
	var volume := 1.0 if r._clothed() or r.boxing else 1.05
	return (1.1 + 0.5 * (r.arm_k - 0.85)) * (0.83 if r.fem else 1.0) * volume


static func leg_scale(r: Rig2D) -> float:
	var volume := 1.0 if r._clothed() or r.boxing else 1.075
	return (0.97 + 0.5 * (r.leg_k - 0.9)) * volume


## Largura da face e do queixo vêm das medidas da ficha. O osso da cabeça
## continua na mesma altura para a guarda e os pontos de contato.
var skull := 1.0
var eyes := 0.0
var nose := Vector3.ZERO
var chin := 0.0


## Quatro medidas na altura do anel, do queixo ao alto da cabeça.
## Interpolação cúbica da pele até a implantação do cabelo. A mesma curva
## dá a posição da raiz de cada mecha, inclusive nos cortes bem baixos.
static func _cranial_row(tab: Array, y: float) -> Vector3:
	var j := 1
	while j < tab.size()-1 and y > float(tab[j][0]):
		j += 1
	var a: Vector4 = tab[j-1]
	var b: Vector4 = tab[j]
	var left: Vector4 = tab[maxi(0,j-2)]
	var right: Vector4 = tab[mini(j+1,tab.size()-1)]
	var dy := b.x - a.x
	var t := clampf((y-a.x)/dy,0.0,1.0)
	var slope0 := (b-left)*(dy/(b.x-left.x))
	var slope1 := (right-a)*(dy/(right.x-a.x))
	var row := a.lerp(b, t*t*(3.0-2.0*t)) + (slope0*(1.0-t)-slope1*t)*t*(1.0-t)
	return Vector3(row.y,row.z,row.w)


static func _cranial_point(row: Vector3, y: float, a: float, width: float) -> Vector3:
	var depth := 0.5 * (row.y+row.z)
	var x := cos(a)
	var z := sin(a)
	return Vector3(row.y - depth + depth * x, y, row.x * width * z)


func _head(r: Rig2D) -> void:
	var c: Vector3 = rest_pos[B_HEAD]
	var skin := skin_tone(r.skin)
	var face := r.face
	skull = clampf(float(face.get("fw",0.22)) / maxf(0.1,float(face.get("fh",0.29))) / 0.822,0.873,1.065)
	eyes = clampf(-float(face.get("eye_y",0.0)) * 0.53,-0.019,0.026)
	var separation := clampf(float(face.get("eye_dx",0.434))*0.355,0.137,0.176)*skull
	var bridge := clampf(float(face.get("bridge",1.0)),0.61,1.33)
	# O FaceGen expressa a largura nasal em fração da largura
	# do rosto. As demais projeções são fatores da forma de base.
	var nose_w := clampf(float(face.get("nose_w",0.194))*0.43,0.052,0.127)
	var root_w := clampf(float(face.get("bridge_w",0.072))*0.528,0.024,0.061)
	var tip_w := clampf(float(face.get("nose_tip_width",1.0))*float(face.get("nose_tip",1.0)),0.68,1.28)
	var deviation := clampf(float(face.get("nose_dx_t",0.0)),-0.051,0.051)
	var arch := clampf(float(face.get("nose_bump",0.0))+float(face.get("aquiline",false))*0.35,0.0,1.0)
	var hook := float(face.get("nose_hook",0.0))-float(face.get("nose_up",0.0))
	var projection := clampf(float(face.get("nose_tip_projection",1.0)),0.76,1.27)
	nose = Vector3(0.421+0.089*projection, 0.076 - clampf(float(face.get("nose_len",0.305))*0.745+hook*0.026,0.191,0.281),nose_w)
	var mouth_y := clampf(float(face.get("mouth_y",0.575))*0.494,0.266,0.314)
	chin = clampf(float(face.get("chin_len",0.0)) * 0.42,-0.026,0.032)
	var jaw := (0.305 if not r.fem else 0.27) * clampf(float(face.get("masseter",0.92)) * 0.55 + 0.5,0.9,1.09)
	jaw *= clampf(0.68+0.41*float(face.get("jaw",0.79)),0.916,1.084)
	var mandible := clampf(-0.273-(float(face.get("jaw_v",0.55))-0.55)*0.423,-0.314,-0.227)
	var chin_w := clampf(float(face.get("chin_width",1.0)),0.79,1.21)
	var square := clampf((float(face.get("chin_sq",1.7))-1.7)*0.038,-0.021,0.027)
	var chin_tip := 0.408 + 0.045*(chin_w-1.0) + 0.34*chin
	var cheek_w := clampf(1.0+0.529*(float(face.get("cheek_w",1.0))-1.0),0.91,1.087)
	var cheekbone := clampf(float(face.get("cheekbone",0.79)),0.266,1.15)
	var temple := clampf(float(face.get("temple_width",1.0)),0.9,1.106)
	var front := clampf((float(face.get("forehead",0.94))-0.94)*0.28,-0.031,0.022)
	var depth := clampf(float(face.get("deep",0.75)),0.26,1.14)
	var old := clampf(float(face.get("wrinkles",0.0)),0.0,1.0)
	var uneven := clampf(float(face.get("asym",0.0)),-1.0,1.0)
	var recede := float(face.get("aging",0.0))
	var flecks := bool(face.get("freckles",false))
	var shadow: Color = face.get("shadow_col",Color.BLACK)
	var shadow_k := float(face.get("shadow_k",0.0))
	var flush := float(face.get("blush",0.0))
	var beard_k := clampf(float(face.get("beard_density",0.82)),0.35,1.0)
	var groom := r.beard_recipe
	var whiskers := clampf(float(groom.get("ch",0.238)),0.0,0.56)
	var rough := float(groom.get("pt",0.0))
	var opacity := clampf(float(groom.get("op",0.85)),0.0,1.0)
	var edge_width := lerpf(.057,.021,float(groom.get("sh",0.3)))
	var sides := float(groom.get("sd",0.0))
	var jaw_hair := float(groom.get("jw",0.0))
	var chin_hair := float(groom.get("cn",0.0))
	var lip_hair := float(groom.get("so",0.0))
	var chin_extent := clampf(float(groom.get("cnw",1.0))*.119,.086,.241)
	var stubble := r.beard_kind == HairShape.BD_STUBBLE
	var fat := clampf(float(face.get("fat",0.2)),0.0,0.8)
	var tab := [
		Vector4(-0.495-chin,0.079*chin_w,0.343,-0.212),
		Vector4(-0.469-chin,(0.152+square)*chin_w,chin_tip-0.009,-0.094),
		Vector4(-0.413-chin*0.56,0.603*jaw+0.047*chin_w+square,chin_tip+0.013,0.042),
		Vector4(-0.36,0.862*jaw+square*0.62,0.409,0.115),
		Vector4(-0.307,jaw*0.948,0.425,0.222),
		Vector4(-0.251,0.645*jaw+0.112,0.429,0.313),
		Vector4(-0.194,0.321+fat*0.052,0.411,0.358),
		Vector4(-0.11,0.353*cheek_w+fat*0.021,0.409,0.422),
		Vector4(-0.057,0.362*cheek_w,0.402,0.453),
		Vector4(0.005,0.363,0.396,0.466),
		Vector4(0.076,0.359,0.418,0.474),
		Vector4(0.15,0.362*temple,0.407,0.464),
		Vector4(0.25,0.345*temple,0.381+front,0.453),Vector4(0.336,0.309,0.327+front,0.399),
		Vector4(0.429,0.225,0.235,0.286),Vector4(0.493,0.106,0.071,0.146),
		Vector4(0.51,0.0,-0.044,0.044)]
	var prev := -1
	var seed := float(int(face.get("hair_seed",1)) % 127)
	var stache := r.has_stache()
	var length := minf(r.beard_length*0.504,0.244)
	var beard := r.beard_kind == HairShape.BD_STUBBLE or r.has_beard
	var n := 112 if studio else (68 if build_shape.active else 40)
	# Mais amostras no nariz, no lábio e no sulco da órbita.
	var levels := PackedFloat32Array()
	var layers := 69 if studio else (34 if build_shape.active else 24)
	for i in layers:
		levels.append(lerpf(float(tab[0].x),0.507,float(i)/float(layers-1)))
	if studio:
		for y: float in [eyes+0.032,eyes-0.051,eyes-0.063,nose.y+0.033,-mouth_y+0.023,-mouth_y+0.065,0.192,0.233]:
			levels.append(y)
	elif build_shape.active:
		# Arestas de apoio evitam um nariz pontudo e o degrau entre a
		# pálpebra inferior e a bolsa malar no plano fechado da luta.
		for y: float in [eyes-.061,nose.y-.021,nose.y+.012,nose.y+.025,nose.y+.049,-mouth_y-.028,-mouth_y+.035]:
			levels.append(y)
	for extra in [nose.y-0.044,nose.y-0.027,nose.y-0.013,nose.y+0.004,nose.y+0.022,-mouth_y,eyes,eyes+0.04,eyes-0.035]:
		levels.append(extra)
	levels.sort()
	var last := -1.0
	for y in levels:
		if y-last < 0.005:
			continue
		last = y
		var row := _cranial_row(tab,y)
		var st := _ring(n,c,Vector3.RIGHT,Vector3.BACK,[1,1,1,1],1.0,skin,B_HEAD,B_HEAD,0.0)
		_centers[st] = c + Vector3((row.y-row.z)*0.5,y,0)*H
		for k in n+1:
			var a := TAU * float(k%n) / n
			a -= 0.514 * sin(a)
			var horizon := cos(a)
			var v := _cranial_point(row,y,a,skull)
			var jaw_corner := exp(-pow((y-mandible)/0.104,2.0))
			var angle := smoothstep(0.109,0.278,absf(v.z))
			v.z *= 1.0+jaw_corner*angle*(0.34*(jaw-0.297)+square*1.09)
			v.y += angle*jaw_corner*(0.55*(mandible+0.271)+0.011*uneven*signf(v.z))
			v.z += (0.012*uneven+0.001)*smoothstep(0.157,0.471,-y)*smoothstep(-0.06,0.877,horizon)
			var z := absf(v.z)
			var pigment := skin
			var local_eye := y-eyes
			var shade := 0.086*smoothstep(0.037,0.49,-y)
			if horizon > 0.0 and y < 0.29:
				var orbit := exp(-pow((z-separation)/0.104,2.0)-pow(local_eye/0.056,2.0))
				var ridge := exp(-pow((z-separation)/0.142,2.0)-pow((local_eye-0.073)/0.045,2.0))
				var cheek := exp(-pow((z-0.186)/0.108,2.0)-pow((y+0.091)/0.09,2.0))
				var hollow := exp(-pow((z-0.234)/0.079,2.0)-pow((y+0.204)/0.073,2.0))
				v.x += ((0.008+depth*0.015)*ridge - (0.019+depth*0.012)*orbit + (0.007+0.019*cheekbone)*cheek - (0.007+0.009*recede-0.007*fat)*hollow) * smoothstep(0.0,0.46,horizon)
				var bag := exp(-pow((z-separation)/0.106,2.0)-pow((local_eye+0.051-0.06*z)/0.018,2.0))
				v.x += 0.008*bag*depth
				var brow_fold := exp(-pow((z-0.047)/0.013,2.0)-pow((y-0.114)/0.034,2.0))
				shade += 0.111*bag*(0.58+old)+0.113*old*brow_fold
				if old>0.025 and y>0.09:
					var fold := absf(sin(y*67.0+0.121*sin(27.0*v.z)-8.18*z*z))
					shade += old*0.091*(1.0-smoothstep(0.02,0.419,fold))*(1.0-smoothstep(0.112,0.261,z))
				pigment = pigment.lerp(shadow,shadow_k*orbit*0.51*smoothstep(-0.021,0.027,local_eye))
				shade += 0.207*orbit + 0.126*hollow - 0.048*ridge
				# A curva da maçã afina até o sulco que vem da narina.
				var cheek_edge := smoothstep(0.0,0.24,z) * (1.0-smoothstep(0.25,0.352,z))
				var turn := exp(-pow((y+0.171-0.21*z)/0.087,2.0))*cheek_edge
				v.x += (0.013*turn-0.012*hollow)*(1.0-0.87*fat)
				shade -= 0.059*turn
				var yn := y-nose.y
				var dorsum := smoothstep(-.069,.018,yn)*(1.-smoothstep(-.122,.099,y))
				var axis := absf(v.z-deviation*0.58*exp(-pow((yn-0.012)/0.11,2.0)))
				var hump := exp(-pow((yn-0.097)/0.034,2.0))
				var tip := exp(-pow((yn-.012)/.059,2.0))
				var wing := exp(-pow((yn+.008)/.029,2.0)-pow((axis-.736*nose_w)/(.329*nose_w),2.0))
				var span := lerpf(root_w*1.193,0.067*tip_w,tip)
				var crest := exp(-pow(axis/span,2.0))
				var bridge_lift := dorsum*(0.027+0.037*bridge+0.015*arch*hump)
				var lobule := tip*(.025*projection+.007)
				var nostril := exp(-pow((yn+0.029)/0.0097,2.0)-pow((axis-0.566*nose_w)/0.0145,2.0))
				if studio:
					v.x += horizon*(crest*(bridge_lift+lobule)+.032*wing-.008*nostril)
				else:
					var dome := exp(-pow(axis/(span*1.219),2.0))
					var round_tip := exp(-pow((yn-.011)/.036,2.))
					v.x += horizon*(dome*(bridge_lift*.869+lobule*.642+.011*round_tip)+.036*wing-.009*nostril)
					var masseter := exp(-pow((z-.239)/.081,2.)-pow((y+.238)/.148,2.))
					v.x += .009*masseter
					shade += .063*masseter
				v.x += .009*exp(-pow((y+mouth_y)/.057,2.)-pow(z/.154,2.))
				shade += 0.247*exp(-pow((yn+0.038)/0.016,2.0)-pow(axis/nose_w,2.0))+0.483*nostril
				var philtrum := exp(-pow((y+mouth_y-0.059)/0.031,2.0))
				var column := exp(-pow((z-0.019)/0.014,2.0))
				v.x += 0.012*column*philtrum
				shade += 0.135*philtrum*exp(-pow(z/0.011,2.0))
				if flecks:
					shade += maxf(0.0,sin(v.y*2041.0+v.z*721.1+seed)-0.793)*cheek
				shade += 0.101 * exp(-pow((z-0.069+0.52*(yn+0.028))/0.022,2.0)-pow((y+0.233)/0.073,2.0))
				shade += 0.086 * exp(-pow((y+mouth_y+0.05)/0.022,2.0)-pow(z/0.095,2.0))
				pigment = AthleteAnatomy.perfusion(pigment,(0.59+0.63*flush)*cheek + 0.34*tip*crest)
			shade += 0.12 * smoothstep(0.4,0.95,-horizon) * (1.0-smoothstep(-0.10,0.22,y))
			var strand := sin((87.0 if studio else 41.0)*a+seed+sin(y*87.0+a*6.0))
			pigment = pigment.darkened(clampf(shade + 0.006 * strand,0.0,0.52))
			var growth := 0.0
			if beard and y < 0.0:
				# O fio termina na costeleta. A mandíbula e a nuca
				# compartilham um anel, a barba cobre apenas a frente.
				# ch é a distância da linha da barba às maçãs. Uma linha
				# baixa deixa a bochecha livre, mesmo com barba comprida.
				var side_arc := absf(sin(a))
				var outer := smoothstep(.44,.97,side_arc)
				var edge := lerpf(-.394,-.091-.405*whiskers,outer)
				var guide := edge + .016*strand + .009*sin(4.0*a + seed)
				var chin_fill := chin_hair*(1.0-smoothstep(chin_extent*.66,chin_extent*1.2,z))
				var line := jaw_hair*smoothstep(.195,.513,side_arc)
				var cheeks := line if whiskers>.0 else line*smoothstep(.252,.407,-y)
				var fuzz := smoothstep(-edge_width,edge_width,guide-y)
				growth = maxf(chin_fill*smoothstep(.325,.396,-y),cheeks*fuzz)
				var sideburn := sides*smoothstep(.902,.989,side_arc)*smoothstep(.022,.129,-y)
				var tuft := lip_hair*(1.0-smoothstep(.015,.062,z))*smoothstep(.031,.085,-mouth_y-y)
				growth = maxf(growth,maxf(sideburn,tuft))
				growth *= smoothstep(-.218,.136,horizon)
				growth *= clampf(opacity*(.82+.194*beard_k)-rough*(.17+.134*strand),0.,1.)
				if stubble:
					growth *= .52+.16*strand
				v.x += length * horizon * growth * 0.115
				v.y -= smoothstep(0.228,0.475,-y)*growth*length*(1.0+0.064*strand-0.26*angle)
				v.z += length * sin(a) * growth * 0.127
			if stache and horizon > 0.56:
				var arc := y + mouth_y - 0.063 + 0.049 * pow(z/0.148,1.85)
				var feather := smoothstep(0.001,0.021,z) * (1.0-smoothstep(0.132,0.161,z))
				var thickness := (.57 if int(groom.get("mu",1))==2 else 1.0)*float(groom.get("mh",1.0))
				var hairs := feather*(1.0-smoothstep(.007*thickness,.031*thickness,absf(arc+strand*.007)))
				hairs *= (.43 if stubble else .971)*opacity*minf(1.0,.5+.6*beard_k)
				growth = maxf(growth,hairs)
				v.x += hairs * 0.013
			if growth > 0.0:
				var comb := smoothstep(0.14,0.88,sin(a*32.0+y*6.0+seed))
				var dye := r.beard.lightened(.02*(1.0+strand)+.027*comb).darkened(.23*smoothstep(.22,.5,-y))
				pigment = pigment.lerp(dye, growth)
			_vs[st+k] = c + v * H
			pigment.a = 1.0-0.988*growth
			_cs[st+k] = pigment
		if prev < 0:
			var base := c + Vector3(0.28,-0.502-chin-length,0)*H
			_cap(st,n,base,r.beard if r.has_beard else skin.darkened(0.14),B_HEAD)
		else:
			_bridge(prev,st,n)
		prev = st
	_cap(prev,n,c+Vector3(-0.044,0.51,0)*H,skin,B_HEAD)
	var ear_start := _cs.size()
	for side in [-1.0,1.0]:
		_ear(c,skin,float(side),r)
	_surface_type(ear_start,0.827)
	if not r.bald and not r.hair_shape.is_empty():
		var root := _cs.size()
		_hair(r,c,skin,tab)
		_surface_type(root,0.0)


## Hélix, concha e lóbulo. A orelha fica presa à cabeça por um anel
## interno, sem espaço entre a têmpora e o relevo externo.
func _ear(c: Vector3, skin: Color, side: float, r: Rig2D) -> void:
	var flare := clampf(float(r.face.get("ear_out",0.22)),0.0,1.0)
	var size := clampf(float(r.face.get("ear",1.0)),0.81,1.192)
	var center := c + Vector3(-0.056,-0.065,side*0.345*skull)*H
	var cauliflower := clampf(float(r.face.get("cauli",0.0)),0.0,1.0)
	var prev := -1
	var axis := Vector3.BACK*side
	var divisions := 18 if studio else 24
	for row in [[0.69,-0.029,0.16],[1.0,0.017,0.081],[0.919,0.04,0.017],[0.739,0.046,0.08],[0.611,0.036,0.216],[0.419,0.039,0.071],[0.184,0.031,0.351]]:
		var scale := float(row[0])
		var k := H*scale*size
		var tint := AthleteAnatomy.perfusion(skin,0.491).darkened(row[2])
		var depth := float(row[1])+0.011*cauliflower+0.018*flare
		var st := _ring(divisions,center+axis*depth*H,Vector3.RIGHT,Vector3.UP,[0.069*k,0.078*k,0.114*k,0.097*k],0.957,tint,B_HEAD,B_HEAD,0.0)
		for j in divisions+1:
			var u := TAU*float(j%divisions)/divisions
			var top := sin(u)
			var width := cos(u)
			var bowl := 1.0-scale
			# Concha descentralizada, trago à frente e lóbulo mais estreito.
			var hollow := smoothstep(0.05,0.812,width)*(1.0-smoothstep(-0.49,0.05,top))
			var lobe := 1.0-smoothstep(-0.85,-0.32,top)
			var lift := 0.014*top*(1.0+flare)+0.033*flare*scale+0.013*hollow
			if studio:
				_vs[st+j].x += H*(-0.018*top*scale+0.021*bowl-0.017*hollow*scale-0.013*lobe*width)
				_vs[st+j].y += H*(-0.022*bowl-0.013*hollow*scale)
				_vs[st+j].z += side*H*(lift*scale+cauliflower*0.014*bowl)
				_cs[st+j] = tint.lerp(skin,clampf(lobe*0.741+0.2*cauliflower,0.0,1.0))
			else:
				# Hélix arredondado sobre a anti-hélix. O trago desloca o
				# canal para a frente. O lóbulo é independente da concha.
				var tragus := smoothstep(.43,.92,width)*exp(-pow((top+.278)/.318,2.))
				var concha := exp(-pow((scale-.49)/.229,2.))
				var roll := exp(-pow((scale-.855)/.166,2.))
				var fork := exp(-pow((scale-.479)/.176,2.))*smoothstep(-.479,.51,top)
				var inner := exp(-pow((scale-.611)/.14,2.))
				var volume := (.011*roll+.012*fork+.015*tragus*concha-.008*inner)*(1.-.73*lobe)
				var fold := .012*top+.011*scale*flare+.004*cauliflower
				_vs[st+j].x += H*(-.021*top*scale+.017*bowl-.009*tragus*scale-.003*lobe*width-.011*concha*width*top)
				_vs[st+j].y += H*(-.026*bowl-.011*tragus*scale-.005*lobe*scale)
				_vs[st+j].z += side*H*(volume+fold*scale+cauliflower*.016*bowl-.007*width)
				var shadow := .168*inner+.129*concha*(1.-tragus)-.15*roll-.191*fork
				var rim := tint.lerp(skin,(.72*lobe+.16*cauliflower)*scale)
				_cs[st+j] = rim.darkened(maxf(0.,shadow)).lightened(maxf(0.,-shadow)*.47)
		if prev >= 0:
			if scale == 1.0:
				_bridge(prev,st,divisions)
			else:
				# O fundo da orelha continua visível mesmo nas dobras
				# côncavas, sem inverter as normais para dentro do hélix.
				for i in divisions:
					_tri(prev+i,prev+i+1,st+i+1,axis)
					_tri(prev+i,st+i+1,st+i,axis)
		prev = st
	var middle := center+H*Vector3(0.019,-0.021,side*(0.029+0.018*flare+0.024*cauliflower))
	_centers[prev] = center
	_cap(prev,divisions,middle,skin.darkened(0.477),B_HEAD)


func _hair(r: Rig2D, c: Vector3, skin: Color, tab: Array) -> void:
	var shape := r.hair_shape
	var buzz := bool(shape.get("buzz",false))
	var volume := clampf(float(r.face.get("hair_volume",1.0)),0.65,1.35)
	var top := minf(0.349,float(shape.top)*0.62*volume) * (0.29 if buzz else 1.0)
	var side := minf(0.118,float(shape.side)*0.59) * (0.39 if buzz else 1.0)
	var curls := bool(shape.curly)
	var crest := bool(shape.ridge)
	var rows := int(shape.get("rows",0))
	var taper := clampf(0.14 + float(r.face.get("hair_taper",0))*0.16 + (0.4 if side < 0.041 else 0.0),0.0,0.78)
	var part := HairShape.growth(int(r.face.get("hair_seed",0)))
	var n := 112 if studio else 64
	var hairline := clampf(float(r.face.get("hairline",-0.55)),-0.699,-0.44)
	var thinning := 1.0-clampf(float(r.face.get("hair_density",0.86)),0.35,1.0)
	var prev := -1
	for i in 15:
		var v := float(i)/15.0
		var st := _ring(n,c,Vector3.RIGHT,Vector3.BACK,[H,H,H,H],1.0,r.hair,B_HEAD,B_HEAD,0.0)
		_centers[st] = c
		for k in n+1:
			var a := TAU * float(k%n) / n
			var x := cos(a)
			var z := sin(a)
			var line := 0.086 + 0.188*smoothstep(0.38,0.77,x) - 0.252*smoothstep(0.0,0.78,-x)
			line += 0.022*exp(-pow((x-0.693)/0.119,2.0)) - 0.019*exp(-pow((x-0.905)/0.107,2.0))
			line -= 0.111 * exp(-pow((x-0.091)/0.151,2.0))
			line += 0.016*sin(4.0*a+part.x) - 0.047*float(shape.get("front",0.0))*maxf(x,0.0)
			line += 0.006*sin(31.0*a + part.z*8.0)
			line += (-0.55-hairline)*0.438*smoothstep(0.4,0.9,x)
			line += thinning*0.14*exp(-pow((x-0.681)/0.137,2.0))
			var y := lerpf(line,0.51,1.0-pow(1.0-v,1.51))
			var p := _cranial_point(_cranial_row(tab,y),y,a,skull)
			var scalp := p
			var normal := (p+Vector3(0.04,0,0)).normalized()
			var irregular := sin(9.*a+3.47*v+part.z)*sin(5.*a-8.4*v+part.x)
			var sweep := a*(14.0 if curls else 11.0)+v*(3.21+part.x*2.4)+sin(a*4.)+1.4*irregular
			var lock := sin(sweep*2.0)
			var clump := cos(sweep+part.x)
			var curl := sin(15.0*a + part.y*12.0) * cos(v*39.0 + a*8.0)
			var weight := smoothstep(0.0,0.31,v)
			var ridge := 1.0 - smoothstep(0.072,0.27,absf(p.z)) if crest else 1.0
			var short_cut := 1.0-smoothstep(.044,.149,top)
			var lift := top*ridge*(1.0+.079*lock*(1.-v))
			var strand := (.003*lock+.008*clump+.006*irregular)*(.38 if buzz else 1.-.57*short_cut)
			if curls:
				strand += 0.026*curl
			elif rows > 0:
				strand += 0.016*sin(float(rows)*a)
			var height := smoothstep(0.16,0.5,y)
			var width := side*(1.0-height*0.74)*ridge
			p += normal * (0.009 + maxf(0.0, width + strand*(1.0-v)) * weight)
			p.y += (lift * height + strand * 0.25) * weight
			p.z += 0.22 * part.x * top * v + 0.094*top*part.y*sin(v*PI)*weight*height
			p.x += 0.14 * part.y * top * v
			# O penteado pode inclinar-se. Uma mecha jamais atravessa
			# o crânio ao ser penteada para o lado.
			p += normal*maxf(0.0,0.009-(p-scalp).dot(normal))
			var fade := (0.953*taper+0.106*thinning)*(1.0-smoothstep(0.0,0.44,v))*(1.0-smoothstep(0.52,0.78,x))
			# Alguns fios curtos suavizam a implantação frontal.
			fade += (1.0-fade)*(0.59+0.22*curl)*(1.0-smoothstep(0.0,0.123,v))
			if i == 0:
				p -= 0.013 * normal
			_vs[st+k] = c+p*H
			var strand_value := smoothstep(0.04,0.83,clump)*weight
			var sheen := smoothstep(0.717,0.86,lock)*smoothstep(0.14,0.43,v)*(1.0-smoothstep(0.665,0.97,v))
			var tint := r.hair.lightened((.055*strand_value+.059*sheen)*(1.-.57*short_cut)).darkened(.182*(1.-.51*curl))
			tint = tint.lerp(Color("#100D1C"),0.446*(1.0-smoothstep(0.011,0.143,v)))
			if clump < -0.52:
				tint = tint.darkened(.145*weight)
			_cs[st+k] = tint.lerp(skin,fade)
		if prev >= 0:
			_bridge(prev,st,n)
		prev = st
	_cap(prev,n,c+Vector3(-0.044+0.14*part.y*top,0.52+top,0.22*part.x*top)*H,r.hair,B_HEAD)


## Intercala seções suaves mantendo intactos os pontos articulares.
## As referências angulares do rig 2D continuam nas tabelas de origem.
static func _round_profile(tab: Array) -> Array:
	var out := []
	for i in tab.size()-1:
		var left: Array = tab[maxi(i-1,0)]
		var a: Array = tab[i]
		var b: Array = tab[i+1]
		var right: Array = tab[mini(i+2,tab.size()-1)]
		var mid := _lerp_row(a,b,0.5)
		for j in range(1,5):
			var offset := (float(b[j])-float(left[j]))/(float(b[0])-float(left[0]))
			offset -= (float(right[j])-float(a[j]))/(float(right[0])-float(a[0]))
			mid[j] += (float(b[0])-float(a[0]))*offset*0.125
		out.append(a)
		out.append(mid)
	out.append(tab[-1])
	return out


func _arm(r: Rig2D, s: int, is_ref: bool) -> void:
	var z := 1.0 if s == 0 else -1.0
	var sh: Vector3 = rest_pos[side_bone(s, P_UARM)]
	var ak := arm_scale(r) * H * (0.93 if is_ref else 1.0)
	var form: Dictionary = r.face.get("anatomy", {})
	var mus := clampf((r.arm_k - 0.85) / 0.5, 0.0, 1.0)
	var bu := side_bone(s, P_UARM)
	var bf := side_bone(s, P_FARM)
	var le := Rig2D.L_UARM
	var tab: Array = ARM_TAB.duplicate(true)
	tab[5][1] = float(tab[5][1]) + 0.02 * mus
	tab[5][2] = float(tab[5][2]) + 0.02 * mus
	var staff := is_ref and r.outfit != "walk"
	if staff:
		tab.append_array([[2.68,0.106,0.113,0.138,0.125],[2.79,0.118,0.104,0.159,0.14],[2.9,0.10,0.09,0.144,0.128]])
	# O deltoide converge para a clavícula e se espalha sobre o úmero.
	# O perfil é arredondado antes da mistura dos ossos.
	tab[0] = [-0.145,0.156,0.161,0.127,0.139]
	tab[1] = [0.0,0.264,0.249,0.291,0.218]
	tab[2] = [0.148,0.289,0.302,0.314,0.244]
	tab[3] = [0.335,0.295,0.302,0.303,0.242]
	tab[4] = [0.458,0.266,0.271,0.258,0.231]
	tab.insert(1,[-0.082,0.22,0.208,0.229,0.176])
	tab.insert(4,[0.228,0.297,0.301,0.318,0.249])
	tab = _round_profile(tab)
	var latex := skin_tone(r.skin) if r.hand == r.skin else r.hand
	var sleeve := 2.39 if r.outfit == "suit" else 0.72
	var rings: Array = []
	for row: Array in tab:
		var t := float(row[0])
		var mods: Array = []
		if not is_ref:
			if t < 0.47:
				var dome := exp(-pow((t-0.177)/0.231,2.0))
				mods.append([1.57,0.82,0.024*dome,0.0])
			elif t < 1.15:
				mods.append([0.1,0.72,clampf(float(form.get("biceps",1.0))-1.0,-0.12,0.18),-0.014])
				var extending := float(form.get("triceps",1.0))-1.0
				var mid := exp(-pow((t-0.794)/0.331,2.0))
				mods.append([2.96,0.73,(0.063+0.816*extending)*mid,0.045])
				mods.append([2.46,0.321,0.07*mid,-0.021*mid])
			elif t > 1.4:
				mods.append([1.18 - (t-1.4)*0.72,0.32,0.066,-0.02])
				mods.append([1.66 - (t-1.4)*0.72,0.3,-0.022,0.115])
		if t > 0.3 and t < 1.1 and not is_ref:
			mods.append([PI * 0.5, 0.22, -0.03, 0.07]) # divisa bíceps/tríceps por fora
		var y := (t * r.upper_arm / le if t <= le else r.upper_arm + (t - le) * r.forearm / Rig2D.L_FARM) * H * r.reach_k
		var size := ak if is_ref else ak*build_shape.arm(t)
		var root := 1.0-smoothstep(-0.165,0.267,t)
		var center := sh + Vector3(0,-y,-z*0.068*root*H)
		rings.append({"k": t, "c": center, "ax": Vector3.RIGHT, "az": Vector3(0, 0, z),
			"rad": [float(row[1]) * size, float(row[2]) * size, float(row[3]) * size, float(row[4]) * size], "e": 1.0,
			"b0": bu, "b1": B_CHEST if t < 0.32 else bf, "w1": 0.496*root if t < 0.32 else smoothstep(le - 0.242, le + 0.226, t), "mods": mods,
			"v": V_WHITE if is_ref else lerpf(V_ARM[0], V_ARM[1], (t + 0.1) / 2.76)})
	var skin := skin_tone(r.skin)
	var shirt := r.shirt
	var look := func(t: float) -> Array:
		if is_ref and t <= sleeve:
			return [shirt if t < sleeve - 0.08 else shirt.lerp(r.trim,0.48)]
		if is_ref and t > 2.6:
			return [latex]
		return [skin]
	var ends := _loft(rings, SEG, look)
	_cap(ends[0], SEG, sh + Vector3(0,0.187,-0.103*z)*H, shirt if is_ref else skin, bu,B_CHEST,0.67)
	var wrist := sh - Vector3.UP * (r.upper_arm + r.forearm) * H * r.reach_k
	_cap(ends[1], SEG, wrist + Vector3.DOWN * (0.34 if staff else 0.025) * H, latex if staff else skin, bf)
	if staff:
		# Dedos e polegar seguem o eixo da mão do árbitro, técnico ou locutor.
		for t in 5:
			var thumb := t == 4
			var root := wrist + (Vector3(0.046,-0.14,-0.12*z) if thumb else Vector3(0.018,-0.26,z*(t*0.065-0.097))) * H
			var tip := root + (Vector3(0.086,-0.13,-0.044*z) if thumb else Vector3(0.061,-0.22+absf(t-1.0)*0.027,0)) * H
			var rad := (0.05 if thumb else 0.036) * H
			var size := [rad,rad,rad,rad]
			var a := _ring(7,root,Vector3.RIGHT,Vector3.BACK,size,1.0,latex,bf,bf,0.0)
			var b := _ring(7,tip,Vector3.RIGHT,Vector3.BACK,size,1.0,latex,bf,bf,0.0)
			_bridge(a,b,7)
			_cap(b,7,tip+Vector3.DOWN*rad,latex,bf)
	_ball(sh + Vector3(0, -r.upper_arm * H * r.reach_k, 0), 0.166 * ak, shirt if sleeve > 1.35 else skin, bf)


func _leg(r: Rig2D, s: int, is_ref: bool) -> void:
	var z := 1.0 if s == 0 else -1.0
	var hip: Vector3 = rest_pos[side_bone(s, P_THIGH)]
	var lk := leg_scale(r) * H * (1.02 if r.fem else 1.065)
	var bt := side_bone(s, P_THIGH)
	var bs := side_bone(s, P_SHIN)
	var lt := Rig2D.L_THIGH
	var cloth := 1.07 if is_ref else 1.0
	var length := float(Rig2D.DrapeMotion.PANEL_LENGTH.get(r.kit_cut,1.04))
	var tab := _round_profile(LEG_TAB)
	var col := r.shorts if is_ref else skin_tone(r.skin)
	var prev := -1
	for row: Array in tab:
		var t := float(row[0])
		var w1 := smoothstep(lt - 0.25, lt + 0.2, t)
		var c := hip + Vector3(0, -(t * r.thigh_length / lt if t <= lt else r.thigh_length + (t - lt) * r.shin_length / Rig2D.L_SHIN) * H, 0)
		var shape := Vector3.ONE if is_ref else build_shape.leg(t)
		if not is_ref:
			# A parte coberta não atravessa o cós na flexão do quadril.
			# Em calções com fenda, a coxa volta ao diâmetro completo
			# um pouco antes da abertura lateral.
			var end := length*(0.70 if r.kit_cut in ["fenda","thai"] else 0.864)
			shape *= lerpf(0.444,1.0,smoothstep(0.04,minf(end,0.749),t))
			col = r.shorts if t < minf(end*0.81,0.488) else skin_tone(r.skin)
		var rad := [float(row[1])*lk*cloth*shape.x,float(row[2])*lk*cloth*shape.y,float(row[3])*lk*cloth*shape.z,float(row[4])*lk*cloth*shape.z]
		var mods: Array = []
		if not is_ref:
			# Vasto lateral, tendão patelar e relevo dos côndilos.
			# A sombra se concentra sob o joelho quando a perna dobra.
			if 1.32 < t and t < 2.248:
				var patella := exp(-pow((t-1.808)/0.14,2.0))
				var groove := exp(-pow((t-1.975)/0.087,2.0))
				mods.append([0.0,0.56,0.084*patella-0.029*groove,0.104*groove-0.047*patella])
				mods.append([1.391,0.441,0.086*patella,0.07*patella])
				mods.append([-1.431,0.481,0.067*patella,0.047*patella])
			if 1.979 < t and t < 3.484:
				var lower := smoothstep(1.979,2.363,t)*(1.0-smoothstep(2.691,3.484,t))
				var peak := lower*build_shape.cut
				mods.append([0.29,0.253,0.087*peak,-0.028*lower])
				mods.append([1.231,0.488,-0.103*peak,0.145*lower])
				mods.append([-2.994,0.296,-0.095*peak,0.083*lower])
			if t > 2.818:
				var tendon := smoothstep(2.818,3.589,t)
				mods.append([PI,0.43,0.086*tendon,0.025*tendon])
				var ankle := exp(-pow((t-3.486)/0.091,2.0))
				mods.append([1.84,0.473,0.127*ankle,-0.045*ankle])
				mods.append([-1.629,0.475,0.109*ankle,-0.041*ankle])
		if t > 0.3 and t < 1.5 and not is_ref:
			mods.append([1.2 - t * 0.45, 0.17, -0.03, 0.135])
			var quad := exp(-pow((t-1.111)/0.283,2.0))
			mods.append([1.48,0.61,0.064+0.059*quad,-0.019*quad])
			mods.append([1.836,0.242,-0.038*quad,0.122*quad])
		if t > 1.2 and t <= 1.68:
			mods.append([-0.48,0.45,0.109,-0.01])
		elif t > 2.0 and t < 3.34:
			mods.append([0.42,0.23,-0.037,0.12])
			mods.append([2.25,0.47,0.083,0.0]) # divisa do quadríceps
		# A origem do pé coincide com a lona. Sobrepor a canela ao
		# calcanhar por dentro impede que apareça uma ponta por baixo
		# da sola durante a transferência de peso.
		var root_bone := bt
		if t > 3.378:
			var heel := smoothstep(3.378,3.695,t)
			var tuck := smoothstep(3.475,3.7,t)
			c.y += H*0.109*tuck
			for j in 4:
				rad[j] *= 1.0-0.548*tuck
			root_bone = side_bone(s,P_FOOT)
			w1 = 1.0-heel
		var st := _ring(SEG, c, Vector3.RIGHT, Vector3(0, 0, z), rad, 1.0, col, root_bone, bs, w1, mods, V_WHITE if is_ref else lerpf(V_LEG[0], V_LEG[1], (t + 0.1) / 3.84))
		if prev < 0:
			_cap(st, SEG, hip + Vector3(0, 0.2 * H, 0), col, bt)
		else:
			_bridge(prev, st, SEG)
		prev = st
	_cap(prev, SEG, hip + Vector3(0, -(r.thigh_length + r.shin_length - 0.078) * H, 0), col, side_bone(s,P_FOOT))
	_ball(hip + Vector3(0, -r.thigh_length * H, 0), 0.2 * lk * cloth, col, bs)
	if is_ref:
		return
	var cloth_start := _cs.size()
	# Perna do calção: mais larga que a coxa, com barra e faixa lateral.
	var wide := clampf(r.kit_width,0.93,1.1) * (0.9 if r.kit_cut in ["sunga","vale"] else 1.0)
	var sh_tab := [[-0.32,1.02],[-0.22,1.04],[-0.12,1.06],[-0.05,1.08],[0.02,1.10],[0.09,1.11],[0.17,1.11],[0.35,1.135],[0.46,1.15],[0.61,1.155],[0.72,1.18],[0.88,1.19],[0.95,1.21],[1.0,1.22]]
	prev = -1
	var last := Vector3.ZERO
	for row2: Array in sh_tab:
		var t2 := float(row2[0])
		var y_shell := t2*length if t2 > 0.0 else t2*r.torso_length/Rig2D.L_TORSO
		var base := _row_at(tab, y_shell)
		var k := maxf(float(row2[1]) * lerpf(1.0,wide,smoothstep(0.1,0.8,t2)),1.14) * lk
		var hem := t2 >= 0.95
		var c2 := hip + Vector3(0, -y_shell * H, 0)
		var rad2 := [float(base[1]) * k + 0.02 * H, float(base[2]) * k + 0.034 * H, float(base[3]) * k + 0.042 * H, float(base[4]) * k]
		var seat := 1.0-smoothstep(-0.293,minf(0.478,length*0.558),y_shell)
		var st2 := _ring(SEG_T, c2, Vector3.RIGHT, Vector3(0, 0, z), rad2, 1.0, r.trim if hem else r.shorts, bt, B_PELVIS, seat)
		var waist := torso_row(r,0.38)
		var breadth := (float(waist[0])*lerpf(1.0,build_shape.contour.pelvis,0.457) + 0.022)*H
		var belt := Vector3((float(waist[1])+0.037)*H,(float(waist[2])+0.062)*H,breadth)
		# Costura e recorte são presos à coxa. A largura e o corte vêm do uniforme.
		for i in SEG_T+1:
			var angle := TAU * (i % SEG_T) / SEG_T
			var panel := absf(angle_difference(angle,PI*0.5))
			var seam := smoothstep(0.35,0.94,t2) * (1.0-smoothstep(0.04,0.61,absf(angle-1.57)))
			var v := _vs[st2+i]
			# A costura acompanha uma coluna inteira do tecido. A rotação
			# progressiva na coxa evita o zigue-zague entre vértices.
			var skew := -0.059 - t2*0.382
			var xy := Vector2(v.x-c2.x,(v.z-c2.z)*z).rotated(skew)
			v.x = c2.x + xy.x
			v.z = c2.z + xy.y*z
			if r.kit_cut in ["fenda","thai"]:
				v.y += seam * 0.21 * H
			var pleat := sin(angle*7.0+t2*1.2) + 0.49*sin(angle*13.0-t2*4.0)
			var front_fold := sin(angle*2.0+5.3*t2)*sin(9.11*t2+angle*3.1)
			v.x += 0.017 * H * cos(angle) * front_fold * smoothstep(0.08,0.396,t2)
			var drift := smoothstep(0.17,0.94,t2)
			v.z += z * 0.016 * H * pleat * drift
			v.y += 0.014 * H * sin(5.0*angle)*drift
			v.x += 0.009 * H * cos(angle*11.0 + t2)*drift
			# As duas pernas partem do mesmo cós, com peso da pelve
			# no alto e da coxa na barra. O corte só se abre no gancho.
			if seat > 0.0:
				var lateral := sin(angle)
				var front := cos(angle)
				var anchor := Vector3(front*(belt.x if front>0.0 else belt.y),c2.y,z*maxf(0.0,lateral)*belt.z)
				var fold := 1.0-smoothstep(0.0,0.68,absf(lateral))
				anchor.x *= 1.0+0.241*fold*smoothstep(-0.286,0.208,y_shell)
				anchor.z *= 1.0+0.109*smoothstep(-0.307,0.078,y_shell)
				if lateral < 0.0:
					anchor.z = z*H*0.024*lateral
				v = v.lerp(anchor,seat)
				# O cós cobre o topo do pano ao longo de toda a curva.
				var tuck := 1.0-smoothstep(-0.32,-0.197,t2)
				v.x *= 1.0-0.218*tuck
				v.z *= 1.0-0.142*tuck
				v.x += H*0.009*seat*sin(17*angle+2.3*t2)
				v.x += H*0.049*fold*seat*front*smoothstep(-0.29,0.19,y_shell)
				if studio:
					# Na foto em repouso, o tecido cai entre as duas
					# coxas sem a tensão lateral do chute.
					var crease := exp(-pow(v.z/(0.236*H),2.0))
					var drape := smoothstep(-0.295,0.05,y_shell)*(1.0-smoothstep(0.08,0.45,y_shell))
					v.x += H*0.022*crease*drape*maxf(front,0.0)
				if lateral > -0.12:
					v.z += z*H*0.01*seat*cos(11*angle+3.7*t2)
			_vs[st2+i] = v
			# A região acima de V=2 é reservada ao tecido. Medidas
			# locais garantem o tamanho do bordado em calções curtos.
			_uv[st2+i] = Vector2((TAU * float(i) / SEG_T - 0.965)*0.447,3.0+(t2-0.682)*length)
			if hem:
				continue
			if panel < 0.071 and r.kit_stripe:
				_cs[st2+i] = r.trim
			elif panel < 0.43 or (panel < 0.61 and t2 < 0.23):
				_cs[st2+i] = r.shorts.lerp(r.trim,0.22 if r.kit_stripe else 0.125)
			elif r.kit_pattern > 0:
				var fabric := 0.5+0.5*sin(angle*(4.0+r.kit_pattern)-9.0*t2)
				_cs[st2+i] = r.shorts.lerp(r.trim, fabric * 0.082)
			else:
				_cs[st2+i] = r.shorts.darkened(0.12 * absf(sin(angle*4.0+t2)))
		if prev < 0:
			_cap(st2, SEG_T, hip + Vector3(0, 0.236 * H, 0), r.shorts, B_PELVIS)
		else:
			_bridge(prev, st2, SEG_T)
		prev = st2
		last = c2
	# Fecha a barra por dentro (sombra da boca do calção).
	_cap(prev, SEG_T, last + Vector3(0, 0.12 * H, 0), r.shorts.darkened(0.55), bt)
	_surface_type(cloth_start,0.5)


func _foot(r: Rig2D, s: int, is_ref: bool) -> void:
	var z := 1.0 if s == 0 else -1.0
	var an: Vector3 = rest_pos[side_bone(s, P_FOOT)]
	var b := side_bone(s, P_FOOT)
	var col := Color(0.07, 0.07, 0.08) if is_ref else (r.boxing_boot if r.boxing else skin_tone(r.skin))
	var k := (1.12 if is_ref else 1.0) * H * r.foot_size * (0.95 + 0.1 * r.leg_k)
	# [para a frente, altura do centro, cima, baixo, fora, dentro]
	var tab := [
		[-0.151, 0.104, 0.085, 0.081, 0.084, 0.091],
		[-0.099, 0.117, 0.132, 0.116, 0.109, 0.107],
		[-0.019, 0.128, 0.181, 0.127, 0.133, 0.128],
		[0.093, 0.129, 0.162, 0.126, 0.139, 0.119],
		[0.172, 0.112, 0.139, 0.095, 0.137, 0.113],
		[0.282, 0.104, 0.117, 0.077, 0.152, 0.119],
		[0.389, 0.093, 0.09, 0.075, 0.166, 0.138],
		[0.514, 0.076, 0.069, 0.071, 0.176, 0.148],
		[0.602, 0.07, 0.063, 0.066, 0.167, 0.149],
		[0.684, 0.056, 0.05, 0.049, 0.133, 0.123],
	]
	var prev := -1
	for row: Array in tab:
		var c := an + Vector3(float(row[0]) * k, float(row[1]) * k + 0.012, 0)
		var st := _ring(12, c, Vector3.UP, Vector3(0, 0, z), [float(row[2]) * k, float(row[3]) * k, float(row[4]) * k, float(row[5]) * k], 0.8, col, b, b, 0.0)
		if not is_ref and not r.boxing:
			for j in range(st,st+13):
				var local := (_vs[j]-an)/k
				var arch := smoothstep(0.145,0.282,local.x)*(1.0-smoothstep(0.338,0.498,local.x))
				var sole := 1.0-smoothstep(0.042,0.119,local.y)
				_vs[j].y += k * 0.046*arch*sole*smoothstep(-0.071,0.081,-local.z*z)
				_cs[j] = col.lerp(Color("#BD7354"),0.138*sole).darkened(0.17*sole)
				# O alto do tornozelo acompanha parte da canela no pivô.
				var joint := smoothstep(0.163,0.298,local.y)*(1.0-smoothstep(0.106,0.24,local.x))
				_bs[4*j+1] = side_bone(s,P_SHIN)
				_ws[4*j+1] = 0.587*joint
				_ws[4*j] = 1.0-_ws[4*j+1]
		if prev < 0:
			_cap(st, 12, an + Vector3(-0.174 * k, 0.098 * k, 0), col, b)
		else:
			_bridge(prev, st, 12)
		prev = st
	_cap(prev, 12, an + Vector3(0.736 * k, 0.045 * k, 0), col, b)
	if not is_ref and not r.boxing:
		for toe in 5:
			# A polpa de cada dedo nasce dentro do antepé. O dedo
			# maior não fica separado quando o pé aponta para a frente.
			var span := (0.047 if toe == 0 else 0.037-0.002*toe)*k
			var mid := 0.727-toe*toe*0.0055
			var offset := z*(-0.108+toe*0.068)
			var start := an + Vector3(mid-0.127,0.062,offset*0.912)*k
			var end := an + Vector3(mid+0.053,0.049,offset)*k
			var last := -1
			for q in 4:
				var t: float = [0.0,0.411,0.717,0.929][q]
				var radius := span * (1.0-0.27*smoothstep(0.72,0.963,t))
				var pos := start.lerp(end,t)
				var st := _ring(8,pos,Vector3.UP,Vector3(0,0,z),[radius,radius*0.866,radius,radius],0.859,col,b,b,0.0)
				if q > 1:
					_cs[st] = col.lightened(0.23)
					_cs[st+8] = _cs[st]
				if q > 0:
					_bridge(last,st,8)
				last = st
			_cap(last,8,end,col,b)


## Origem na altura do corpo, meia altura, posição angular e meia largura.
const TALL_INK := ["wings", "eagle", "pine_wings", "mural", "muralc", "tribal"]
const INK_ZONES := {
	"delt": Vector4(0.31,0.28,39,53),
	"sleeve": Vector4(0.68,0.6,36,64),
	"forearm": Vector4(1.96,0.48,37,56),
	"thigh": Vector4(1.29,0.31,35,48),
	"calf": Vector4(2.53,0.48,37,56),
	"clav": Vector4(2.24,0.064,25,19),
	"chest": Vector4(1.93,0.41,0,49),
	"pec": Vector4(1.94,0.31,24,21),
	"sternum": Vector4(1.95,0.38,0,18),
	"belly": Vector4(1.06,0.34,0,36),
	"flank": Vector4(1.03,0.48,55,19),
	"back": Vector4(1.82,0.60,128,48),
	"neck": Vector4(2.58,0.13,64,20)
}


## A mesma arte do vestiário, projetada na malha uma vez na montagem.
## As coordenadas da pele acompanham a flexão do braço e da coluna.
## A faixa esquerda guarda tronco e membros esquerdos, a direita os direitos.
func _skin_map(r: Rig2D, left_end: int) -> Texture2D:
	var soft := (r.belly >= 0.366 or build_shape.cut < 0.42 or r.fem)
	var base := muscle_texture(soft)
	if r.face.is_empty() or r.outfit != "":
		return base
	var pieces := RigInk.for_face(r.face)
	if pieces.is_empty():
		return base
	var image := Image.create(512,256,false,Image.FORMAT_L8)
	var src: Image = _muscle_sources[soft]
	for x in [0,256]:
		image.blit_rect(src,Rect2i(128,0,128,256),Vector2i(x,0))
		image.blit_rect(src,Rect2i(0,0,128,256),Vector2i(x+128,0))
	image.resize(1024,1024,Image.INTERPOLATE_BILINEAR)
	for i in _uv.size():
		var q := _uv[i]
		if q.y>1.5:
			continue
		q.x = (q.x - 0.5 + (1.0 if i >= left_end else 0.0)) * 0.5
		_uv[i] = q
	paint_ink(image,r,pieces)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Pinta as peças de tatuagem nas faixas de tronco, braço e perna. Devolve se pintou alguma.
static func paint_ink(image: Image, r: Rig2D, pieces: Array) -> bool:
	var painted := false
	var dark := clampf(float(r.face.get("skin_i",3.0))/9.0,0.0,1.0)
	for pc: Dictionary in pieces:
		var zone := String(pc.z)
		if r.fem and zone in ["pec","chest","sternum","back"]:
			continue
		var sx := float(pc.get("sx",1.0))
		# Quando o rosto está voltado para +X, o lado esquerdo
		# do atleta fica em -Z. O primeiro conjunto de membros usa +Z.
		var slot := 0 if sx < 0.0 else 256
		if not INK_ZONES.has(zone):
			continue
		var spec: Vector4 = INK_ZONES[zone]
		if zone == "chest" and String(pc.get("m", "")) in TALL_INK:
			# Asas, águia e murais cobrem o peito inteiro, até o esterno.
			spec = Vector4(1.80, 0.64, 0, 52)
		var row := spec.x
		var span := spec.y
		var anchor := Vector2(spec.z,0.0)
		var size := Vector2(spec.w,0.0)
		if zone in ["delt","sleeve","forearm"]:
			anchor.y = lerpf(V_ARM[0],V_ARM[1],(row+0.1)/2.76)*256.0
			size.y = span * 256.0 * (V_ARM[1]-V_ARM[0])/2.76
		elif zone in ["thigh","calf"]:
			anchor.y = lerpf(V_LEG[0],V_LEG[1],(row+0.1)/3.84)*256.0
			size.y = span * 256.0 * (V_LEG[1]-V_LEG[0])/3.84
		else:
			slot = 0
			anchor.x *= -sx
			anchor.y = lerpf(V_TORSO[0],V_TORSO[1],(row+0.47)/3.47)*256.0
			size.y = -span * 256.0 * (V_TORSO[1]-V_TORSO[0])/3.47
		var prep := RigInk.prepare(RigInk.motif(pc),float(pc.get("fade",0.2)),dark)
		if prep.is_empty():
			continue
		size.x /= maxf(0.1,float(prep.hw))
		size *= clampf(float(pc.get("scale",1.0)),0.6,1.2)
		size *= Vector2(2,4)
		anchor *= Vector2(2,4)
		var art := RigInk.bake(prep, maxf(absf(size.y)*1.75,13.0),zone)
		if art.is_empty():
			continue
		var points: PackedVector2Array = art.p
		var colors: PackedColorArray = art.m
		for i in points.size():
			points[i] = anchor + points[i]*size
		painted = true
		for i in range(2,points.size()):
			RigInk.paint_triangle(image,slot*2,points[i-2],points[i-1],points[i],colors[i-2],colors[i-1],colors[i])
	return painted


# --- Textura de músculos -----------------------------------------------------------------

## Mapa de sombras dos músculos (cinza: branco = pele lisa, escuro = sulco), pintado uma vez e
## dividido em faixas: tronco (peitoral, linha do meio, gomos, oblíquos, serrátil, umbigo; nas
## costas espinha, escápulas e dorsais), braço (deltoide, bíceps/tríceps, antebraço) e perna
## (quadríceps, rótula, panturrilha). `soft`: definição leve (mulheres e quem tem barriga).
static func muscle_texture(soft: bool) -> ImageTexture:
	if _tex_cache.has(soft):
		return _tex_cache[soft]
	var W := 256
	var Hh := 256
	var d := PackedFloat32Array()
	d.resize(W * Hh)
	var k := 0.31 if soft else 0.645
	# Tronco: (graus a partir da frente, altura em U)
	var tor := func(deg: float, y: float) -> Vector2:
		return Vector2((0.5 + deg / 360.0) * W, lerpf(V_TORSO[0], V_TORSO[1], (y + 0.47) / 3.47) * Hh)
	var T := [
		# frente
		[[[0, 0.6], [0, 1.6]], 2.0, 0.34, false], # linha alba
		[[[0, 1.62], [0, 2.2]], 2.4, 0.42, false], # esterno
		[[[3, 1.68], [16, 1.6], [34, 1.6], [50, 1.7], [64, 1.9]], 2.6, 0.5, true], # peitoral por baixo
		[[[8, 2.34], [30, 2.4], [52, 2.36]], 1.8, 0.22, true], # clavícula
		[[[-21, 1.42], [0, 1.4], [21, 1.42]], 1.7, 0.3, false], # gomos
		[[[-22, 1.18], [0, 1.16], [22, 1.18]], 1.7, 0.3, false],
		[[[-22, 0.94], [0, 0.92], [22, 0.94]], 1.7, 0.28, false],
		[[[24, 0.56], [25, 1.2], [22, 1.58]], 1.8, 0.24, true], # borda do reto
		[[[52, 0.8], [36, 0.6], [18, 0.44]], 2.2, 0.3, true], # oblíquo / linha do V
		[[[46, 1.5], [58, 1.42]], 1.5, 0.2, true], # serrátil
		[[[45, 1.36], [57, 1.28]], 1.5, 0.2, true],
		[[[44, 1.22], [55, 1.14]], 1.5, 0.18, true],
		[[[0, 0.72], [0, 0.74]], 1.6, 0.6, false], # umbigo
		[[[27, 1.75], [27, 1.76]], 1.5, 0.45, true], # mamilo
		[[[88, 1.75], [90, 2.2]], 5.0, 0.3, true], # axila
		# costas
		[[[180, 0.4], [180, 2.4]], 2.4, 0.36, false], # espinha
		[[[150, 1.7], [143, 1.95], [150, 2.15]], 2.2, 0.22, true], # escápula
		[[[118, 1.5], [150, 1.05], [166, 0.75]], 2.2, 0.22, true], # dorsal
		[[[168, 0.45], [167, 1.1]], 2.0, 0.2, true], # eretores
		[[[172, 2.5], [150, 2.36], [122, 2.3]], 1.8, 0.16, true], # trapézio
	]
	for st: Array in T:
		_polyline(d, W, Hh, st[0], tor, float(st[1]), float(st[2]) * k, bool(st[3]))
	# Braço: (graus a partir do bíceps, + = por fora; distância do ombro em U)
	var arm := func(deg: float, t: float) -> Vector2:
		return Vector2((0.5 + deg / 360.0) * W, lerpf(V_ARM[0], V_ARM[1], (t + 0.1) / 2.76) * Hh)
	var A := [
		[[[40, 0.2], [90, 0.52], [140, 0.2]], 1.24, 0.432], # ponta do deltoide
		[[[84, 0.52], [86, 1.15]], 1.27, 0.361], # bíceps/tríceps por fora
		[[[-82, 0.4], [-82, 1.15]], 1.8, 0.24], # por dentro
		[[[-30, 1.06], [0, 1.1], [30, 1.06]], 1.5, 0.16], # fim do bíceps
		[[[150, 0.45], [180, 0.92], [210, 0.45]], 1.6, 0.22], # ferradura do tríceps
		[[[-40, 1.35], [0, 1.37], [40, 1.35]], 1.4, 0.24], # dobra do cotovelo
		[[[48, 1.45], [22, 2.3]], 1.23, 0.271], # braquiorradial
		[[[180, 1.5], [180, 2.5]], 1.4, 0.16], # ulna
	]
	for st: Array in A:
		_polyline(d, W, Hh, st[0], arm, float(st[1]), float(st[2]) * k, false)
	# Perna: (graus a partir da frente, + = por fora; distância do quadril em U)
	var leg := func(deg: float, t: float) -> Vector2:
		return Vector2((0.5 + deg / 360.0) * W, lerpf(V_LEG[0], V_LEG[1], (t + 0.1) / 3.84) * Hh)
	var L := [
		[[[28, 0.35], [14, 1.5]], 1.38, 0.341], # reto femoral / vasto lateral
		[[[-38, 1.15], [-30, 1.5], [-16, 1.66]], 1.9, 0.3], # gota do vasto medial
		[[[20, 1.55], [26, 1.72]], 1.6, 0.2],
		[[[-20, 1.78], [-12, 1.95], [12, 1.95], [20, 1.78]], 1.5, 0.3], # rótula
		[[[180, 0.5], [180, 1.6]], 1.8, 0.2], # posterior da coxa
		[[[180, 2.15], [180, 2.9]], 1.7, 0.3], # divisão da panturrilha
		[[[140, 2.78], [165, 2.95], [180, 2.9], [195, 2.95], [220, 2.78]], 1.6, 0.22], # fim da panturrilha
		[[[-12, 2.1], [-8, 3.4]], 1.3, 0.12], # canela
		[[[120, 0.1], [180, 0.16], [240, 0.1]], 2.0, 0.3], # dobra do glúteo
	]
	for st: Array in L:
		_polyline(d, W, Hh, st[0], leg, float(st[1]), float(st[2]) * k, false)
	var bytes := PackedByteArray()
	bytes.resize(W * Hh)
	for i in W * Hh:
		bytes[i] = int(clampf(1.0 - d[i], 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(W, Hh, false, Image.FORMAT_L8, bytes)
	img.generate_mipmaps()
	_muscle_sources[soft] = img
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[soft] = tex
	return tex


## Traço macio (escurecimento gaussiano) por uma sequência de pontos; `mirror` repete do outro lado.
static func _polyline(d: PackedFloat32Array, W: int, Hh: int, pts: Array, conv: Callable, rad: float, k: float, mirror: bool) -> void:
	for side in (2 if mirror else 1):
		var sg := 1.0 if side == 0 else -1.0
		for i in range(pts.size() - 1):
			var a: Vector2 = conv.call(float(pts[i][0]) * sg, float(pts[i][1]))
			var b: Vector2 = conv.call(float(pts[i + 1][0]) * sg, float(pts[i + 1][1]))
			_stroke(d, W, Hh, a, b, rad * 1.5, k)


static func _stroke(d: PackedFloat32Array, W: int, Hh: int, a: Vector2, b: Vector2, rad: float, k: float) -> void:
	var m := rad * 2.2
	var x0 := int(floor(minf(a.x, b.x) - m))
	var x1 := int(ceil(maxf(a.x, b.x) + m))
	var y0 := clampi(int(floor(minf(a.y, b.y) - m)), 0, Hh - 1)
	var y1 := clampi(int(ceil(maxf(a.y, b.y) + m)), 0, Hh - 1)
	var ab := b - a
	var l2 := maxf(0.0001, ab.length_squared())
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
			var dist := p.distance_to(a + ab * t)
			var g := k * exp(-(dist * dist) / (rad * rad))
			var i := y * W + posmod(x, W)
			if g > d[i]:
				d[i] = g
