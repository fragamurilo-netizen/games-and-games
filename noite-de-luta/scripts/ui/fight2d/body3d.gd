class_name Body3D
extends RefCounted
## Base do corpo 3D: os treze ossos que a vista posa, as medidas do tronco usadas também pelo desenho
## de lado e a pintura das tatuagens. A malha e o resto do esqueleto ficam em `Human3D`.
##
## Pose de descanso: de pé, olhando para +X, braços e pernas para baixo, +Z é o lado direito
## do corpo. Os ossos não têm pai: a vista 3D dá a cada um a posição e a orientação no mundo.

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

## Faixas da textura de tatuagem: tronco, braço e perna.
const V_TORSO := [0.02, 0.50]
const V_ARM := [0.51, 0.77]
const V_LEG := [0.79, 0.955]


static func side_bone(side: int, part: int) -> int:
	return B_SIDE + side * 5 + part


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


## Origem na altura do corpo, meia altura, posição angular e meia largura.
const TALL_INK := ["wings", "eagle", "pine_wings", "mural", "muralc", "polinesio", "tribal"]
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
		var art := RigInk.bake(prep, maxf(absf(size.y)*1.75,13.0),zone,RigInk.BUDGET*8)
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
