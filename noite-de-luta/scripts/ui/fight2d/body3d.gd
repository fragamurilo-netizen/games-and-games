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
## Faixas do mapa de tatuagem; as mesmas em `ink_uv` do `human_skin.gdshader`.
const V_TORSO := [0.01, 0.40]
const V_ARM := [0.41, 0.68]
const V_LEG := [0.69, 0.99]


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
	"pec": Vector4(1.96,0.31,30,21),
	"sternum": Vector4(1.95,0.38,0,18),
	"belly": Vector4(1.06,0.34,0,36),
	"flank": Vector4(1.03,0.48,55,19),
	"back": Vector4(1.74,0.60,180,48),
	"neck": Vector4(2.58,0.13,64,20)
}


## Volta do corpo em centímetros em cada lugar: quantos centímetros de pele cabem nos 360 graus da faixa.
const INK_GIRTH := {"delt": 36.0, "sleeve": 34.0, "forearm": 27.0, "thigh": 57.0, "calf": 38.0, "flank": 100.0, "back": 84.0, "clav": 84.0, "neck": 42.0}


## Pinta as peças de tatuagem no mapa do corpo: tronco na largura toda, os dois braços e as duas pernas lado
## a lado. A gravura (`InkPlate`) entra no tamanho real; o traço calculado cobre o que não tem gravura.
## `fit`: parte da altura da folha que é destas faixas; abaixo dela ficam cabeça, mãos e pés (`InkSkin`).
static func paint_ink(image: Image, r: Rig2D, pieces: Array, fit := 1.0) -> bool:
	var painted := false
	var dark := clampf(float(r.face.get("skin_i",3.0))/9.0,0.0,1.0)
	var w := image.get_width()
	var h := roundi(image.get_height() * fit)
	var strips := {}
	for pc: Dictionary in pieces:
		var zone := String(pc.z)
		# A peça do catálogo diz o lugar em centímetros; as antigas seguem o encaixe de cada zona.
		var free := pc.has("cm")
		if r.fem and zone in (["pec", "chest", "sternum"] if free else ["pec", "chest", "sternum", "back"]):
			continue
		if free and zone in InkSkin.ZONES:
			continue
		if not INK_ZONES.has(zone):
			continue
		var sx := float(pc.get("sx",1.0))
		var spec: Vector4 = INK_ZONES[zone]
		if zone == "chest" and String(pc.get("m", "")) in TALL_INK:
			# Asas, águia e murais cobrem o peito inteiro, até o esterno.
			spec = Vector4(1.80, 0.64, 0, 52)
		var limb := "tronco"
		var band: Array = V_TORSO
		var rows := Vector2(0.47, 3.47)
		var row_cm := 22.1
		if zone in ["delt","sleeve","forearm"]:
			limb = "braço"
			band = V_ARM
			rows = Vector2(0.1, 2.76)
			row_cm = 18.3
		elif zone in ["thigh","calf"]:
			limb = "perna"
			band = V_LEG
			rows = Vector2(0.1, 3.84)
			row_cm = 23.0
		var trunk := limb == "tronco"
		# O lado esquerdo do atleta fica em -Z.
		var key := limb if trunk else limb + ("_e" if sx > 0.0 else "_d")
		if not strips.has(key):
			var blank := Image.create(w if trunk else w / 2, h, false, Image.FORMAT_RGBA8)
			blank.fill(Color.WHITE)
			strips[key] = blank
		var strip: Image = strips[key]
		var turn := float(strip.get_width())
		var px := Vector2(turn / float(INK_GIRTH.get(zone, 86.0)), (float(band[1]) - float(band[0])) * h / (rows.y * row_cm))
		# A faixa corre da frente para fora do membro: vista de fora ela está espelhada no tronco e no lado
		# direito, e a do tronco também está de cabeça para baixo.
		var mirror := trunk or sx < 0.0
		var angle := spec.z * (-sx if trunk else 1.0)
		var at := Vector2(turn * (0.5 + angle / 360.0), lerpf(band[0], band[1], (spec.x + rows.x) / rows.y) * h)
		if InkPlate.plate_of(pc) != "":
			var loop := InkPlate.wraps(pc)
			var art := InkPlate.image(InkPlate.plate_of(pc), int(pc.get("sd", 1)))
			if art == null:
				continue
			var cm := InkPlate.size_cm(pc, art)
			if loop:
				var round_cm := float(INK_GIRTH[zone])
				cm = Vector2(round_cm, round_cm * art.get_height() / art.get_width())
				if free:
					# A faixa do catálogo fecha a volta; o tamanho pedido só muda a altura dela.
					cm.y *= float(pc.cm) / float(pc.get("own", pc.cm))
				else:
					# O desenho principal da manga fica no terço da frente da chapa; levá-lo para fora do braço.
					at.x = turn * (0.5 + 0.167 + (-0.16 if mirror else 0.16))
			var clear := strip.get_region(Rect2i(0, roundi(float(band[0]) * h), strip.get_width(), roundi((float(band[1]) - float(band[0])) * h)))
			at.y -= roundi(float(band[0]) * h)
			var step := Vector2(float(pc.get("x", 0.0)), float(pc.get("y", 0.0))) * px
			var vary := bool(pc.get("flip", false)) if free else sx < 0.0
			if trunk:
				clear.rotate_180()
				at = Vector2(clear.get_size()) - at + step
				InkPlate.press(clear, pc, at, cm * px, false, vary, dark)
				clear.rotate_180()
			else:
				at += step * Vector2(-1.0 if mirror else 1.0, 1.0)
				InkPlate.press(clear, pc, at, cm * px, mirror, vary, dark)
			strip.blit_rect(clear, Rect2i(Vector2i.ZERO, clear.get_size()), Vector2i(0, roundi(float(band[0]) * h)))
			painted = true
			continue
		var prep := RigInk.prepare(RigInk.motif(pc),float(pc.get("fade",0.2)),dark)
		if prep.is_empty():
			continue
		var size := Vector2(turn * spec.w / 360.0 / maxf(0.1, float(prep.hw)) * (-1.0 if mirror else 1.0), spec.y / rows.y * (float(band[1]) - float(band[0])) * h * (-1.0 if trunk else 1.0))
		size *= clampf(float(pc.get("scale",1.0)),0.6,1.2)
		var art := RigInk.bake(prep, maxf(absf(size.y)*0.9,13.0),zone,RigInk.BUDGET*8)
		if art.is_empty():
			continue
		var points: PackedVector2Array = art.p
		var colors: PackedColorArray = art.m
		for i in points.size():
			points[i] = at + points[i]*size
		painted = true
		for i in range(2,points.size()):
			RigInk.paint_triangle(strip,0,points[i-2],points[i-1],points[i],colors[i-2],colors[i-1],colors[i],false)
	for key: String in strips:
		var strip: Image = strips[key]
		var half := strip.get_width() / 2
		# Ângulo zero (a frente) na borda do mapa para o tronco e o braço direito; no meio para o esquerdo.
		var start := w / 4 if key.ends_with("_e") else 0
		var rect := Rect2i(half, 0, half, h)
		var tall: Array = V_TORSO if key == "tronco" else (V_ARM if key.begins_with("braço") else V_LEG)
		rect.position.y = floori(float(tall[0]) * h)
		rect.size.y = ceili((float(tall[1]) - float(tall[0])) * h)
		if key.ends_with("_e"):
			image.blit_rect(strip, Rect2i(0, rect.position.y, strip.get_width(), rect.size.y), Vector2i(start, rect.position.y))
		else:
			image.blit_rect(strip, rect, Vector2i(0, rect.position.y))
			image.blit_rect(strip, Rect2i(0, rect.position.y, half, rect.size.y), Vector2i(w - half, rect.position.y))
	# Cabeça, pescoço, mão e pé não abrem numa faixa: a peça é assentada na curva, por cima do que já está na folha.
	for pc: Dictionary in pieces:
		if not pc.has("cm") or String(pc.z) not in InkSkin.ZONES or (fit == 1.0 and String(pc.z) in InkSkin.EXTRA):
			continue
		var plate := InkPlate.image(InkPlate.plate_of(pc), 1)
		if plate != null:
			var spot := InkSkin.anchor(String(pc.z), float(pc.get("sx", 1.0)), float(pc.get("x", 0.0)), float(pc.get("y", 0.0)))
			InkSkin.press(image, plate, InkPlate.ink_of(pc, dark), spot, InkPlate.size_cm(pc, plate), float(pc.get("angle", 0.0)), bool(pc.get("flip", false)), fit)
			painted = true
	return painted
