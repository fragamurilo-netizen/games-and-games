class_name Human3D
extends Body3D
## Corpo humano da luta 3D: malha anatômica única (`HumanData`) com as formas da ficha
## (`HumanShape`), 58 ossos, seis juntas de apoio e expressão. Usa a mesma interface do `Body3D`: a vista posa os
## treze ossos principais e `settle` completa coluna, clavículas, torções, mãos e dedos.

const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
const EXTRA := 13
const B_WAIST := 13
const B_SPINE := 14
const B_NECK := 15
const B_CLAV := 16
const B_FTW := 18
const B_HAND := 20
const B_BALL := 22
const B_FING := 24
const B_EYE := 54
const B_UTW := 56
# A junta entre os dois ossos descreve o arco que o peso linear da pele perde.
# Três por lado, com os mesmos quatro pesos por vértice e sem mudar o arquivo.
const B_ELBOW := 58
const B_KNEE := 60
const B_ROTATION := 62
const HINGES := ["elbow_l", "elbow_r", "knee_l", "knee_r", "radius_l", "radius_r"]
## O alto do braço perde volume quando o peso linear da pele mistura tórax e úmero: o ombro fica quadrado
## com o braço baixo e afunda com ele no alto. O osso auxiliar desliza, engrossa e gira conforme a direção
## do braço no tórax. Valores tirados por mínimos quadrados de 1.400 poses de luta de oito atletas contra
## a mesma pele sem beliscão: o erro cai de 2,0 para 1,2 cm. Deslize, escala e giro: matriz e constante.
const SHOULDER := [
	Basis(Vector3(0.126, -0.021, 0.017), Vector3(0.005, 0.157, -0.045), Vector3(-0.019, 0.034, 0.137)), Vector3(-0.003, 0.105, -0.116),
	Basis(Vector3(-0.200, 0.003, -0.013), Vector3(-0.067, -0.305, -0.081), Vector3(0.218, 0.311, 0.249)), Vector3(-0.166, -0.415, -0.244),
	Basis(Vector3(-0.091, -0.175, 0.013), Vector3(0.264, -0.209, 0.002), Vector3(0.218, -0.141, -0.016)), Vector3(0.091, -0.080, 0.003),
]
static var _skin_bones := PackedInt32Array()
static var _skin_weights := PackedFloat32Array()
static var _hinge_lock := Mutex.new()
static var _gate := Mutex.new()
const Cervical := preload("res://scripts/ui/fight2d/cervical_3d.gd")
const Effects := preload("res://scripts/ui/fight2d/arena_effects_3d.gd")
const EXPR := ["blink", "open", "grit", "frown", "slit", "smile"]

## Decímetros do modelo para unidades da luta, já com a altura do atleta.
var unit := 1.0
var rig: Rig2D
var _padding := 0.0
var _wave := Vector4.ZERO
var _stroke := Vector4.ZERO
var _deep_wave := Vector4.ZERO
var _brace := Vector4.ZERO
var _teeth: StandardMaterial3D
var _teeth_tone: Color
var head_mesh: MeshInstance3D
## Altura do crânio e contorno do cabelo lidos no retrato (`HumanPortrait.crown`).
var crown := {}
## Expressão de repouso lida no retrato (x olho, y testa, z sorriso).
var calm := Vector3.ZERO
## A abertura do olho já é a do retrato da pessoa.
var eye_read := false
var body_mesh: MeshInstance3D
var rests: Array[Transform3D] = []
var sole := 0.0
var joint_pos := {}
## Vértices já com as formas e a escala do atleta (medidas em `HumanFit`).
var shape_pos := PackedVector3Array()
var shape_joints := PackedVector3Array()
var parts := {}
var surface: ShaderMaterial
var eye_mat: ShaderMaterial
var lash_mat: ShaderMaterial
## Quanto o olhar sobe em relação à cabeça, em radianos.
var _sight := 0.0
## Resposta de cada lado do rosto ao último contato, na ordem anatômica.
var _flinch := Vector2.ZERO
var cloth_mat: ShaderMaterial
var glove_mat: ShaderMaterial
var hair_mats: Array[ShaderMaterial] = []
var strands: HumanStrands
var cloth_mesh: MeshInstance3D
var _skin_res: Skin
var _limb := {}
var _world := {}
var _hand := [[Vector3.ZERO, 0.1, 0.0], [Vector3.ZERO, 0.1, 0.0]]
var _finger_rest: Array[Quaternion] = []
var _fist: Array[Quaternion] = []
var _inv: Array[Transform3D] = []
var _curl := [-1.0, -1.0]

const ARM_BONES := [3, 4, 8, 9, 18, 19, 20, 21, 56, 57]
const LEG_BONES := [5, 6, 7, 10, 11, 12, 22, 23]
static var _tag_cache := PackedColorArray()


static func make(r: Rig2D, parent: Node) -> Human3D:
	var b := Human3D.new()
	# A seleção e o criador montam corpos fora da linha principal, e as tabelas são as mesmas: um por vez. A linha
	# principal não pode só parar e esperar, porque a outra pede coisas ao servidor de vídeo.
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		while not _gate.try_lock():
			RenderingServer.force_sync()
			OS.delay_msec(1)
	else:
		_gate.lock()
	b._make(r, parent)
	_gate.unlock()
	return b


func _make(r: Rig2D, parent: Node) -> void:
	rig = r
	_padding = HumanShape.padding(r)
	H = r.height_k
	var d := HumanData.get_one()
	var p := d.pos.duplicate()
	var j := d.joints.duplicate()
	var shown := mould(r, d, p, j)
	_place(r, d, p, j)
	shape_pos = p
	if not shown.is_empty() and float(r.hair_shape.get("back", 0.0)) >= 0.2:
		HumanPortrait.cask(d, p, rest_pos[B_HEAD], unit, String(r.face.portrait_key))
	elif r.outfit == "ring":
		r.face["solto"] = HumanPortrait.styled(d, p, rest_pos[B_HEAD], unit, absi(int(r.face.get("hair_seed", 0))))
	else:
		var style := int(r.face.get("style", 1))
		var free := not r.bald and (r.tie == 0 or not r.outfit in ["", "walk"])
		var fall := HairShape.barber(style) if free else {}
		var cords := HairShape.cords(style) if free else {}
		r.face.erase("solto")
		if not fall.is_empty():
			r.face["solto"] = HumanPortrait.barbered(d, p, rest_pos[B_HEAD], unit, fall)
		elif not cords.is_empty():
			r.face["solto"] = {"casco": HumanPortrait.cask_of(d, p, rest_pos[B_HEAD], unit), "corda": cords}
	if r.face.has("corte"):
		# Penteado com as medidas do barbeiro (`ring_cast.gd`): a cor e a linha do cabelo são as do retrato.
		r.face["solto"] = HumanPortrait.barbered(d, p, rest_pos[B_HEAD], unit, r.face.corte)
	shape_joints = j
	_hinge_weights(d)
	_skeleton(parent, d)
	_meshes(r, d, p)
	calm = HumanPortrait.calm_of(String(r.face.get("portrait_key", "")))
	eye_read = shown.has("pontos")
	if calm != Vector3.ZERO:
		mood(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)


## A forma do atleta, sem nós de cena: leva `p` e `j` do molde neutro ao corpo dele, em dm. Devolve o retrato usado.
func mould(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> Dictionary:
	var mac := HumanShape.macros(r)
	for k: String in mac:
		d.apply(p, j, k, mac[k])
	var mor := HumanShape.morphs(r)
	var own := {}
	if not r.face.is_empty() and PhotoModel.ready():
		# O ajuste medido manda nas formas dele; as outras seguem a tradução da ficha.
		var extra: Dictionary = r.face.get("m3d", {})
		for k: String in HumanFit.FACE:
			mor.erase(k)
			own[k] = float(extra.get(k, 0.0))
	for k: String in mor:
		d.morph(p, j, k, mor[k])
	if not own.is_empty():
		var solved := HumanFit.face(r, d, p, j)
		for tag: String in solved:
			d.apply(p, j, tag, solved[tag])
		for k: String in own:
			d.morph(p, j, k, own[k])
		HumanFit.face_details(r, d, p, j)
	# O retrato realista traz a forma do próprio desenho; o atleta real, a medida nas fotos.
	var shown := HumanPortrait.pack(String(r.face.get("portrait_key", "")))
	var measured: PackedVector3Array = shown.get("forma", PackedVector3Array())
	if measured.is_empty():
		measured = HumanScan.offsets(String(r.face.get("real_key", "")))
	if not measured.is_empty():
		HumanScan.apply(d, p, j, measured)
		var span := HumanPortrait.spans(d, p)
		crown = HumanPortrait.crown(shown, 0.03 if r.bald or bool(r.hair_shape.get("buzz", false)) else float(r.hair_shape.get("top", 0.1)) * 1.15, span.y)
		if not crown.is_empty():
			shown["fio"] = (crown.contorno as Image).get_data().to_float32_array()
			crown.contorno = ImageTexture.create_from_image(crown.contorno)
			HumanPortrait.fit_crown(d, p, float(crown.alto) - span.z)
	preload("res://scripts/ui/fight2d/face_relief.gd").sculpt(r, d, p)
	if r.outfit in ["", "walk", "ring"]:
		HumanShape.sculpt(r, d, p)
		HumanFrame.fit(r, d, p, j)
		if shown.has("pescoco"):
			HumanPortrait.fit_neck(d, p, j, String(r.face.portrait_key), HumanPortrait.spans(d, p).y)
	else:
		# Árbitro, médico, técnico: o mesmo porte medido pela altura e pelo peso, sem a escultura de atleta.
		HumanFrame.fit(r, d, p, j)
	if shown.has("pontos"):
		HumanPortrait.align(d, p, j, shown, 0.0 if r.bald else (0.03 if bool(r.hair_shape.get("buzz", false)) else float(r.hair_shape.get("top", 0.1)) * (1.1 if bool(r.hair_shape.get("curly", false)) or float(r.hair_shape.get("lift", 0.0)) > 0.0 else 0.80)),
				# Os retratos delas são de cabeça reta (a orelha fica na altura da sobrancelha ao nariz). Lidos como queixo
				# erguido 5 graus, o rosto voltava com a sobrancelha e o olho subindo para fora: cara de brava em toda mulher.
				0.0 if r.fem and not shown.has("puro") else NAN)
	if measured.is_empty() and not shown.has("pontos"):
		HumanFrame.fit_head(r, d, p, j)
	HumanFrame.full_head(r, d, p, j)
	# O retrato só é visto de frente: o que avança ou recua na cabeça vem das réguas do criador, por cima dele.
	var turned: Dictionary = r.face.get("perfil", {})
	for k: String in turned:
		d.morph(p, j, k, turned[k])
	HumanFrame.resize_head(d, p, j, Sculpt.bone(r.face, "cabeca", 1.0))
	HumanFit.seat_eyes(d, p, j)
	return shown


static func _j(d: HumanData, j: PackedVector3Array, key: String) -> Vector3:
	return j[d.joint_id[key]]


## Centro no quadril, sola no chão e escala pela altura do esqueleto do lutador.
## A sola do corpo em repouso, na unidade da malha.
static func _lowest(d: HumanData, p: PackedVector3Array) -> float:
	var low := INF
	for i in d.tris["body"].size():
		if i % 7 == 0:
			low = minf(low, p[d.rpos[d.tris["body"][i]]].y)
	return low


## Unidades do palco por unidade da malha: a perna e o tronco do esqueleto da luta mandam no tamanho.
static func scale_of(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> float:
	return (r.thigh_length + r.shin_length + r.torso_length) * r.height_k / (_j(d, j, "neck").y - _lowest(d, p))


func _place(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var low := _lowest(d, p)
	var hip := (_j(d, j, "l-upper-leg") + _j(d, j, "r-upper-leg")) * 0.5
	unit = scale_of(r, d, p, j)
	for i in p.size():
		p[i] = (p[i] - hip) * unit
	for i in j.size():
		j[i] = (j[i] - hip) * unit
	sole = (low - hip.y) * unit
	joint_pos = {}
	for k: String in d.joint_id:
		joint_pos[k] = j[d.joint_id[k]]
	var n: int = d.info.bones.size() + HINGES.size()
	rests.resize(n)
	rest_pos.resize(n)
	rest_len.resize(n)
	rest_len.fill(1.0)
	rests[B_PELVIS] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	rests[B_CHEST] = Transform3D(Basis.IDENTITY, joint_pos.neck)
	var eye: Vector3 = (joint_pos["l-eye"] + joint_pos["r-eye"]) * 0.5
	rests[B_HEAD] = Transform3D(Basis.IDENTITY, Vector3(lerpf(joint_pos.head.x, eye.x, 0.36), eye.y, 0.0))
	rests[B_WAIST] = Transform3D(Basis.IDENTITY, joint_pos["spine-3"])
	rests[B_SPINE] = Transform3D(Basis.IDENTITY, joint_pos["spine-1"])
	rests[B_NECK] = Transform3D(Basis.IDENTITY, joint_pos.neck.lerp(joint_pos.head, 0.5))
	for s in 2:
		var k := "l-" if s == 0 else "r-"
		var sh: Vector3 = joint_pos[k + "shoulder"]
		var el: Vector3 = joint_pos[k + "elbow"]
		var wr: Vector3 = joint_pos[k + "hand"]
		var bend := ((sh + wr) * 0.5 - el) * 4.0 + Vector3(0.2, 0.1, 0) * H
		_rest_limb(side_bone(s, P_UARM), sh, el, bend)
		_rest_limb(side_bone(s, P_FARM), el, wr, bend)
		var h0: Vector3 = joint_pos[k + "upper-leg"]
		var kn: Vector3 = joint_pos[k + "knee"]
		var an: Vector3 = joint_pos[k + "ankle"]
		var floor_an := Vector3(an.x, sole, an.z)
		var hint := (kn - (h0 + floor_an) * 0.5) * 4.0 + Vector3(0.2, 0, 0) * H
		_rest_limb(side_bone(s, P_THIGH), h0, kn, hint)
		_rest_limb(side_bone(s, P_SHIN), kn, an, hint)
		var toe: Vector3 = joint_pos[k + "foot-1"]
		_rest_limb(side_bone(s, P_FOOT), floor_an, Vector3(toe.x, sole, toe.z), Vector3.UP)
		rest_len[side_bone(s, P_FOOT)] = Vector2(toe.x - an.x, toe.z - an.z).length()
		_rest_limb(B_CLAV + s, joint_pos[k + "clavicle"], sh, Vector3.UP)
		_rest_limb(B_FTW + s, el, wr, bend)
		_rest_limb(B_UTW + s, sh, el, bend)
		rests[B_ELBOW + s] = Transform3D(Basis.IDENTITY, el)
		rests[B_KNEE + s] = Transform3D(Basis.IDENTITY, kn)
		rests[B_ROTATION + s] = Transform3D(Basis.IDENTITY, el)
		# Mão: Y do punho ao dedo médio, X para fora do dorso.
		var mid: Vector3 = joint_pos[k + "finger-3-1"]
		var across: Vector3 = joint_pos[k + "finger-2-1"] - joint_pos[k + "finger-5-1"]
		var back := (mid - wr).cross(across) * (1.0 if s == 0 else -1.0)
		_rest_limb(B_HAND + s, wr, mid, back)
		_rest_limb(B_BALL + s, Vector3(toe.x, sole, toe.z), Vector3(joint_pos[k + "foot-2"].x, sole, joint_pos[k + "foot-2"].z), Vector3.UP)
		for f in 5:
			for q in 3:
				var a: Vector3 = joint_pos["%sfinger-%d-%d" % [k, f + 1, q + 1]]
				var b: Vector3 = joint_pos["%sfinger-%d-%d" % [k, f + 1, q + 2]]
				if f > 0 and q == 0:
					# O molde dobra o dedo na membrana. A junta de verdade fica 1,2 cm para dentro da mão:
					# com ela no lugar o punho fecha curto e o nó aparece.
					a = wr.lerp(a, 0.90)
				var bk := back
				if f == 0:
					# O polegar dobra atravessando a palma.
					bk = (back * 0.35 + across.normalized() * back.length() * 0.95)
				_rest_limb(B_FING + s * 15 + f * 3 + q, a, b, bk)
		rests[B_EYE + s] = Transform3D(Basis.IDENTITY, joint_pos[k + "eye"])
	for i in n:
		rest_pos[i] = rests[i].origin
		_inv.append(rests[i].affine_inverse())
	sw = absf(joint_pos["l-shoulder"].z)
	hw = absf(joint_pos["l-upper-leg"].z)


func _rest_limb(bone: int, a: Vector3, b: Vector3, front: Vector3) -> void:
	rests[bone] = Transform3D(limb_basis(b - a, front), a)
	rest_len[bone] = maxf(0.001, a.distance_to(b))


static func limb_basis(d: Vector3, front: Vector3) -> Basis:
	var y := d.normalized()
	var x := front - y * front.dot(y)
	if x.length_squared() < 0.000001:
		x = y.cross(Vector3.BACK)
		if x.length_squared() < 0.000001:
			x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Os pesos do molde são ordenados. Transferir a mesma parcela dos dois maiores
## para a rotação intermediária preserva a soma, o centro e a direção do movimento.
static func _hinge_weights(d: HumanData) -> void:
	_hinge_lock.lock()
	if _skin_bones.is_empty():
		var pairs := {}
		for s in 2:
			var arm := side_bone(s, P_UARM)
			var thigh := side_bone(s, P_THIGH)
			pairs[Vector2i(arm, arm + 1)] = B_ELBOW + s
			pairs[Vector2i(thigh, thigh + 1)] = B_KNEE + s
			pairs[Vector2i(arm + 1, B_FTW + s)] = B_ROTATION + s
		_skin_bones = d.bones.duplicate()
		_skin_weights = d.weights.duplicate()
		for i in range(0, d.bones.size(), 4):
			# O arquivo compacta os pesos em precisão reduzida. Devolver o arredondamento
			# ao maior peso elimina pequenas frestas na pele em movimento.
			_skin_weights[i] = 1.0 - d.weights[i + 1] - d.weights[i + 2] - d.weights[i + 3]
			if d.weights[i + 1] < 0.01 or d.weights[i + 3] > 0.0:
				continue
			var a := d.bones[i]
			var b := d.bones[i + 1]
			var pair := Vector2i(mini(a, b), maxi(a, b))
			if not pairs.has(pair):
				continue
			var joint: int = pairs[pair]
			var share := d.weights[i + 1] * (0.88 if joint >= B_ROTATION else 0.72)
			_skin_bones[i + 3] = joint
			_skin_weights[i] -= share
			_skin_weights[i + 1] -= share
			_skin_weights[i + 3] = 2.0 * share
	_hinge_lock.unlock()


func _skeleton(parent: Node, d: HumanData) -> void:
	skel = Skeleton3D.new()
	var names: Array = d.info.bones + HINGES
	for i in names.size():
		skel.add_bone(names[i])
	for i in names.size():
		var up := parent_of(i)
		if up >= 0:
			skel.set_bone_parent(i, up)
			skel.set_bone_rest(i, _inv[up] * rests[i])
		else:
			skel.set_bone_rest(i, rests[i])
	skel.reset_bone_poses()
	for side in 2:
		_fit_fist(side)
	for i in names.size():
		_world[i] = rests[i]
	parent.add_child(skel)


## Flexão de cada junta no punho fechado, em graus: nó, meio e ponta do indicador ao mínimo. A ponta
## encosta na palma e o meio do dedo fica de pé, como a mão que soca.
const CLENCH := [[84.0, 98.0, 44.0], [88.0, 98.0, 46.0], [90.0, 92.0, 38.0], [94.0, 90.0, 38.0]]
## O polegar atravessa por fora: a polpa encosta no indicador e no médio, abaixo da dobra do meio. As três direções
## saíram de um ajuste contra a pele dos dedos já fechados, nas mãos dele e dela.
const CLENCH_THUMB := [Vector3(-0.703, 0.592, 0.394), Vector3(-0.480, 0.779, -0.405), Vector3(0.036, -0.294, -0.955)]

func _fit_fist(s: int) -> void:
	var sign_z := 1.0 if s == 0 else -1.0
	for f in 5:
		var parent := Basis.IDENTITY
		var fan := ([0.0, -0.03, -0.01, 0.02, 0.03][f] as float) * sign_z
		var angle := 0.0
		for q in 3:
			var id := B_FING + s*15 + f*3 + q
			var native := skel.get_bone_rest(id).basis.orthonormalized()
			var v: Vector3
			if f == 0:
				v = CLENCH_THUMB[q] * Vector3(1.0, 1.0, sign_z)
			else:
				angle += deg_to_rad(CLENCH[f - 1][q])
				v = Vector3(-sin(angle), cos(angle), fan * (0.5 if q == 2 else 1.0))
			# Cada articulação dobra no seu eixo local. Manter o giro
			# herdado da anterior evita torcer a pele e a unha da ponta.
			var turn := Quaternion(native.y, parent.transposed()*v.normalized())
			var fist := Basis(turn) * native
			parent = parent * fist
			_fist.append(fist.get_rotation_quaternion())
			_finger_rest.append(native.get_rotation_quaternion())


## Mão que segura uma chapa pela borda (`tv_card_3d.gd`), por lado: a base dela no mundo, com Y da borda para dentro da
## chapa e -X para a chapa. Os quatro dedos ficam esticados numa face e o polegar passa pela borda e deita na outra.
## Nulo solta. Quem monta a cena diz a cada quadro.
var clasp: Array = [null, null]
## A mesma base, mas com a mão aberta e sem chapa: o aceno.
var waves: Array[bool] = [false, false]
const PINCHED := -2.0
## Flexão do nó, do meio e da ponta dos dedos, em graus: o nó afasta um pouco, o dedo arqueia e só a polpa aperta a chapa.
const PINCH := [[-10.0, 21.0, 14.0], [-13.0, 25.0, 14.0], [-13.0, 26.0, 15.0], [-11.0, 26.0, 16.0]]
const PINCH_FAN := [0.07, 0.01, -0.05, -0.12]
## Direção de cada osso do polegar: sai da palma, cruza a borda e sobe pela frente.
const PINCH_THUMB := [Vector3(-0.66, 0.62, 0.48), Vector3(-0.62, 0.78, 0.14), Vector3(0.10, 0.99, -0.06)]
## Onde a borda da chapa encosta, a partir do punho, em unidades da luta: X para as costas da mão, Y para os dedos.
const PINCH_AT := Vector3(-0.118, 0.315, 0.0)


func _pinch(s: int) -> void:
	var sign_z := 1.0 if s == 0 else -1.0
	for f in 5:
		var parent := Basis.IDENTITY
		var angle := 0.0
		for q in 3:
			var id := B_FING + s * 15 + f * 3 + q
			var native := skel.get_bone_rest(id).basis.orthonormalized()
			var to: Vector3
			if f == 0:
				to = PINCH_THUMB[q] * Vector3(1.0, 1.0, sign_z)
			else:
				angle += deg_to_rad(PINCH[f - 1][q])
				to = Vector3(-sin(angle), cos(angle), float(PINCH_FAN[f - 1]) * sign_z)
			var bent := Basis(Quaternion(native.y, parent.transposed() * to.normalized())) * native
			parent = parent * bent
			skel.set_bone_pose_rotation(id, bent.get_rotation_quaternion())


## Só dedos e olhos têm pai: o resto recebe a posição no mundo a cada quadro.
static func parent_of(i: int) -> int:
	if i >= B_FING and i < B_EYE:
		var k := (i - B_FING) % 15
		return B_HAND + (i - B_FING) / 15 if k % 3 == 0 else i - 1
	if i >= B_EYE and i < B_UTW:
		return B_HEAD
	return -1


func _normals_of(d: HumanData, p: PackedVector3Array, keys: Array) -> PackedVector3Array:
	var ns := PackedVector3Array()
	ns.resize(p.size())
	for key: String in keys:
		var skin := key == "body"
		var t: PackedInt32Array = d.tris[key]
		var rp := d.rpos
		for i in range(0, t.size(), 3):
			var a := rp[t[i]]
			var b := rp[t[i + 1]]
			var c := rp[t[i + 2]]
			var va := p[a]
			var n := (p[c] - va).cross(p[b] - va)
			# Na perna, os triângulos compridos da canela encontram os
			# curtos da articulação. Equilibrar a contribuição por área.
			if skin and d.pos[a].y + d.pos[b].y + d.pos[c].y < 3.0 * 5.7:
				n *= 1.0 / sqrt(maxf(n.length(), 0.0000001))
			ns[a] += n
			ns[b] += n
			ns[c] += n
	for i in ns.size():
		ns[i] = ns[i].normalized()
	return ns


## Fração do horizonte coberta pelas dobras da própria pele. Medir na
## superfície esculpida do atleta antes de separar as costuras da textura.
## A componente tangencial da aresta (plano ou convexo) não fecha o céu.
## As linhas UV de uma mesma dobra recebem sempre a mesma profundidade.
static func _folds(d: HumanData, p: PackedVector3Array, ns: PackedVector3Array, key: String) -> PackedFloat32Array:
	var corners: PackedInt32Array = d.tris[key]
	var index := d.rpos
	var shade := PackedFloat32Array()
	var count := PackedByteArray()
	shade.resize(p.size())
	count.resize(p.size())
	for i in range(0, corners.size(), 3):
		var a := index[corners[i+2]]
		for j in 3:
			var b := index[corners[i+j]]
			var slope := (ns[a] - ns[b]).dot(p[a].direction_to(p[b]))
			shade[a] += maxf(0.,slope - .025)
			count[a] += 1
			a = b
	for i in shade.size():
		if count[i] > 0:
			shade[i] = minf(1., shade[i] * 2.7 / count[i])
	return shade


## Marca de cada vértice de desenho: braço, perna e orelha. O quarto
## canal da pele depende do atleta e só é preenchido na montagem.
func _tags(d: HumanData) -> PackedColorArray:
	if not _tag_cache.is_empty():
		return _tag_cache
	var out := PackedColorArray()
	out.resize(d.pos.size())
	for i in out.size():
		var arm := 0.0
		var leg := 0.0
		for k in 4:
			var b := d.bones[i * 4 + k]
			var w := d.weights[i * 4 + k]
			if b in ARM_BONES or (b >= B_FING and b < B_EYE):
				arm += w
			elif b in LEG_BONES:
				leg += w
		out[i] = Color(arm, leg, 0.0, 0.0)
	# Orelha: a concha em volta de (0.47, 7.10), com folga curta para o cabelo encostar nela.
	for i in out.size():
		var q := d.pos[i]
		if absf(q.z) > 0.5 and q.y > 6.6 and q.y < 7.7:
			var e := Vector2((q.x - 0.47 + 0.10 * (q.y - 7.1)) / 0.25, (q.y - 7.10) / 0.37).length()
			out[i].b = 1.0 - smoothstep(0.92, 1.25, e)
	_tag_cache = out
	return out


func _surface(d: HumanData, key: String, p: PackedVector3Array, ns: PackedVector3Array) -> Array:
	var span: Array = d.info.parts[key]
	var a := int(span[0])
	var n := int(span[1]) - a
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c0 := PackedFloat32Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var cs := PackedColorArray()
	v.resize(n)
	nn.resize(n)
	c0.resize(n * 4)
	bs.resize(n * 4)
	ws.resize(n * 4)
	cs.resize(n)
	var coat := key == "cloth"
	var uv := d.uv.slice(a, a + n)
	var active := key == "body" and rig.outfit == ""
	var relief := HumanShape.flexion() if active else PackedFloat32Array()
	var tags := _tags(d)
	var shade := PackedFloat32Array()
	if (active or key == "head" and rig.outfit in ["", "walk"]) and HumanDress.Quality.of("corpo") >= HumanDress.Quality.BALANCED:
		shade = _folds(d, p, ns, key)
	for i in n:
		var q := d.rpos[a + i]
		v[i] = p[q]
		nn[i] = ns[q]
		cs[i] = tags[q]
		if not shade.is_empty():
			# No meio da coxa e do braço o raso entre dois músculos não fecha o céu: os triângulos grandes dali contavam
			# a curva suave como dobra, e aparecia uma mancha escura de sujeira no lado da coxa.
			var long_k := maxf(tags[q].r, tags[q].g) * (smoothstep(-3.35, -2.95, d.pos[q].y) if tags[q].g > tags[q].r else 1.0)
			cs[i].a = shade[q] * (1.0 - 0.80 * long_k)
		var t := i * 4
		var q4 := q * 4
		if coat:
			var c := d.cloth[q]
			c0[t] = c.x
			c0[t + 1] = c.y
			c0[t + 2] = c.z
			c0[t + 3] = c.w
			# Distância até o pescoço, vista de cima: desenha a gola sem depender dos triângulos.
			var g := d.pos[q]
			if rig.outfit == "":
				# Coordenadas do molde, independentes das rotações dos ossos.
				uv[i] = Vector2(g.x, g.z)
			var back := g.x < 0.12
			cs[i].a = clampf(absf(g.z) * 0.5, 0.0, 1.0)
			cs[i].b = 4.0
			if g.y > 4.3:
				cs[i].b = Vector2((g.x - 0.12) * (1.3 if back else 1.0), g.z).length() + (maxf(0.0, 5.45 - g.y) * 0.9 if back else 0.0)
		else:
			var g := d.pos[q]
			c0[t] = g.x
			c0[t + 1] = g.y
			c0[t + 2] = g.z
			if active:
				c0[t + 3] = relief[q]
		for k in 4:
			bs[t + k] = _skin_bones[q4 + k]
			ws[t + k] = _skin_weights[q4 + k]
	var idx: PackedInt32Array = d.tris[key].duplicate()
	for i in idx.size():
		idx[i] -= a
	if key == "body" and rig.duty in ["arbitro", "medico"] and rig.outfit == "ref":
		# O levantar do braço pode expor a pele na junção da manga
		# com a axila. Omitir só as faces sempre sob o tecido, usando
		# o molde neutro, longe da gola e da bainha do árbitro.
		var keep := PackedInt32Array()
		for t in range(0,idx.size(),3):
			for k in 3:
				var g := d.pos[d.rpos[a+idx[t+k]]]
				if absf(g.z) < 1.04 or absf(g.z) > 2.18 or g.y < 3.3 or g.y > 5.76:
					keep.append(idx[t])
					keep.append(idx[t+1])
					keep.append(idx[t+2])
					break
		idx = keep
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Camisa solta: o pano passa por cima dos vãos do peito e das costas e cai reto da parte mais
## larga até a barra (`hem`, na altura marcada na roupa), em vez de copiar cada músculo.
## `over`: a camisa também passa por cima do alto das coxas. Sem isso ela colava na virilha e a barriga
## ficava com um triângulo de cada lado, que é o recorte entre o tronco e a perna do molde.
func _hang(d: HumanData, p: PackedVector3Array, fall: float, hem: float, over := false) -> PackedVector3Array:
	const ROWS := 26
	const RAYS := 32
	const TOP := -1.0
	_tags(d)
	var out := p.duplicate()
	var used := {}
	for i in d.tris["cloth"]:
		used[d.rpos[i]] = true
	var ids := []
	var extra := []
	var sum := []
	var count := []
	sum.resize(ROWS)
	sum.fill(Vector2.ZERO)
	count.resize(ROWS)
	count.fill(0)
	var span := hem + 0.02 - TOP
	for q: int in used:
		var c := d.cloth[q]
		if over and c.x > 0.02 and c.x < 1.5:
			var y_top := trunk_row(d.pos[q])
			if y_top < hem + 0.12:
				extra.append(q)
			continue
		if c.x > 0.02 or c.y < TOP or c.y > hem + 0.16:
			continue
		ids.append(q)
		var h := clampi(int((c.y - TOP) / span * ROWS), 0, ROWS - 1)
		sum[h] += Vector2(p[q].x, p[q].z)
		count[h] += 1
	var mid := []
	for h in ROWS:
		mid.append(sum[h] / maxf(1.0, count[h]) if count[h] > 0 else (mid[h - 1] if h > 0 else Vector2.ZERO))
	for pass_ in 12:
		var was := mid.duplicate()
		for h in range(1, ROWS - 1):
			mid[h] = (was[h] as Vector2) * 0.5 + ((was[h - 1] as Vector2) + (was[h + 1] as Vector2)) * 0.25
	var ring := []
	for h in ROWS:
		var line := PackedFloat32Array()
		line.resize(RAYS)
		ring.append(line)
	for q: int in ids:
		var h := clampi(int((d.cloth[q].y - TOP) / span * ROWS), 0, ROWS - 1)
		var at := Vector2(p[q].x, p[q].z) - (mid[h] as Vector2)
		# Projeção em cada direção: o contorno convexo da fatia.
		for a in RAYS:
			ring[h][a] = maxf(ring[h][a], at.dot(Vector2.from_angle(TAU * a / RAYS)))
	var hull := []
	for h in ROWS:
		var line := PackedFloat32Array()
		line.resize(RAYS)
		for a in RAYS:
			var best := INF
			for k in range(-6, 7):
				best = minf(best, ring[h][posmod(a + k, RAYS)] / cos(TAU * k / RAYS))
			line[a] = best
		hull.append(line)
	for h in range(1, ROWS):
		var y := TOP + span * (h + 0.5) / ROWS
		var keep := (0.955 + 0.03 * smoothstep(-0.55, -0.2, y)) * fall
		for a in RAYS:
			var above: float = hull[h - 1][a]
			if y > -0.72:
				hull[h][a] = maxf(hull[h][a], above * keep)
	# O pano estica de uma saliência à outra: a barriga e as costas não aparecem gomo por gomo.
	for pass_ in 7:
		var before := hull.duplicate(true)
		for h in range(1, ROWS - 1):
			var y := TOP + span * (h + 0.5) / ROWS
			var free := smoothstep(-0.80, -0.62, y)
			for a in RAYS:
				var flat: float = before[h][a] * 0.4 + (before[h - 1][a] + before[h + 1][a]) * 0.22 + (before[h][(a + 1) % RAYS] + before[h][(a + RAYS - 1) % RAYS]) * 0.08
				hull[h][a] = lerpf(before[h][a], flat, free)
	for q: int in ids + extra:
		var y := d.cloth[q].y if d.cloth[q].x <= 0.02 else trunk_row(d.pos[q])
		var fh := clampf((y - TOP) / span * ROWS - 0.5, 0.0, ROWS - 1.001)
		var h := int(fh)
		var center: Vector2 = (mid[h] as Vector2).lerp(mid[h + 1], fh - h)
		var at := Vector2(p[q].x, p[q].z) - center
		var fa := fposmod(at.angle(), TAU) / TAU * RAYS
		var a0 := int(fa) % RAYS
		var a1 := (a0 + 1) % RAYS
		var w := fa - floorf(fa)
		var r0 := lerpf(hull[h][a0], hull[h][a1], w)
		var r1 := lerpf(hull[h + 1][a0], hull[h + 1][a1], w)
		var to := lerpf(r0, r1, fh - h)
		var k := (1.0 - smoothstep(0.05, 0.45, _tag_cache[q].r)) * smoothstep(-0.93, -0.70, y) * (1.0 - smoothstep(hem, hem + 0.12, y))
		var grown := at.normalized() * lerpf(at.length(), maxf(to, at.length() - 0.10 * unit), k)
		out[q] = Vector3(center.x + grown.x, p[q].y, center.y + grown.y)
	return out


## Altura no molde da camisa de um ponto que o molde deu à perna.
static func trunk_row(g: Vector3) -> float:
	return 0.10 - g.y * 0.1865


## Deslocamento das expressões para os vértices de uma parte.
func _shapes(d: HumanData, key: String, ns: PackedVector3Array) -> Array:
	var span: Array = d.info.parts[key]
	var a := int(span[0])
	var n := int(span[1]) - a
	var where := {}
	for i in n:
		var q := d.rpos[a + i]
		if not where.has(q):
			where[q] = []
		where[q].append(i)
	# A normal da expressão é a do próprio rosto. Um vetor nulo aqui volta da compactação apontando
	# sempre para o mesmo lado e o rosto inteiro perdia a luz ao fazer força.
	var same := PackedVector3Array()
	same.resize(n)
	for i in n:
		same[i] = ns[d.rpos[a + i]]
	var out := []
	var zero := PackedVector3Array()
	zero.resize(n)
	# Separar os dois lados do piscar já esculpido. Os cílios seguem a
	# pálpebra, inclusive nas cópias de um vértice criadas pela costura UV.
	var other := zero.duplicate()
	for name: String in EXPR:
		var dv := zero.duplicate()
		var e := d.delta("e:" + name)
		var ids: PackedInt32Array = e[0]
		var off: PackedVector3Array = e[1]
		for i in ids.size():
			if where.has(ids[i]):
				var opposite := name == "blink" and d.pos[ids[i]].z < 0.0
				for k: int in where[ids[i]]:
					if opposite:
						other[k] = off[i] * unit
					else:
						dv[k] = off[i] * unit
		out.append([dv, same, null])
	out.append([other, same, null])
	return out


## Dentes e língua ficam atrás dos lábios: a forma do rosto recua a boca e a arcada precisa ir junto,
## senão o dente fura o lábio fechado e vira uma mancha branca.
func _bite(d: HumanData, p: PackedVector3Array) -> PackedVector3Array:
	var lip := PackedFloat32Array([-1e6, -1e6, -1e6])
	var bite := lip.duplicate()
	var inner := {}
	for key: String in ["head", "teeth", "tongue"]:
		var span: Array = d.info.parts[key]
		for v in range(int(span[0]), int(span[1])):
			var q := d.rpos[v]
			if key != "head":
				inner[q] = true
			var at := d.pos[q]
			var bin := int(absf(at.z) / 0.10)
			if bin > 2 or key == "tongue":
				continue
			if key == "head" and absf(at.y - 6.605) < 0.14:
				lip[bin] = maxf(lip[bin], p[q].x)
			elif key == "teeth":
				bite[bin] = maxf(bite[bin], p[q].x)
	var push := 0.0
	for bin in 3:
		if lip[bin] > -1e5 and bite[bin] > -1e5:
			push = maxf(push, bite[bin] - lip[bin] + 0.17 * unit)
	push = minf(push, 0.35 * unit)
	if push <= 0.0:
		return p
	var out := p.duplicate()
	for q: int in inner:
		out[q].x -= push
	return out


const FMT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


func _instance(m: ArrayMesh, material: Material) -> MeshInstance3D:
	# Vale até a primeira chamada de `bound`, e nos retratos, que não a chamam.
	m.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.extra_cull_margin = 40.0
	mi.material_override = material
	mi.layers = 2
	skel.add_child(mi)
	if _skin_res == null:
		_skin_res = skel.create_skin_from_rest_transforms()
	mi.skin = _skin_res
	mi.skeleton = mi.get_path_to(skel)
	_skinned.append(mi)
	return mi


## O criador de personagem guarda o que cada malha recebeu, para o corpo passar de uma medida à outra sem salto
## (`StudioMorph`).
static var keep := false
var kept: Array = []

## Só a luta 3D pede versões mais leves de cada malha. Retratos e estúdio usam sempre a inteira.
static var reduce := false
const CARE_CLOTH := 4.0
const CARE_HEAD := 5.0
const CARE_HAIR := 2.5


## O motor escolhe a versão pelo tamanho na tela, com desvio de até um ponto. Os vértices são os mesmos:
## só a lista de triângulos encurta, então pesos, expressões e mapas continuam valendo. A conta do motor só
## olha a forma: gola, barra e linha do cabelo são pintadas nos vértices e quebravam antes da silhueta.
## `care` conta o desvio dessas malhas como maior, e a troca acontece mais longe.
func _layer(m: ArrayMesh, arrays: Array, shapes: Array, care := 1.0) -> void:
	if keep:
		kept.append([m, arrays, shapes])
	var lods := _lighter(arrays, care) if reduce and arrays[Mesh.ARRAY_INDEX] != null else {}
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, lods, FMT)


## Corpos com os mesmos triângulos reaproveitam a conta, que custa perto de 40 ms por malha grande.
static var _lighter_kept := {}


static func _lighter(arrays: Array, care: float) -> Dictionary:
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var total := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	# Olho, dente e língua já são pequenos.
	if index.size() < 3000:
		return {}
	var key := [hash(index), index.size(), total, care]
	if _lighter_kept.has(key):
		return _lighter_kept[key]
	var tool := ImporterMesh.new()
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		plain[k] = arrays[k]
	tool.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	tool.generate_lods(60.0, 25.0, [])
	var out := {}
	# Se o motor criou vértices, os índices não servem para a malha do jogo.
	if (tool.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == total:
		for i in tool.get_surface_lod_count(0):
			out[tool.get_surface_lod_size(0, i) * care] = tool.get_surface_lod_indices(0, i)
	if _lighter_kept.size() >= 24:
		_lighter_kept.erase(_lighter_kept.keys()[0])
	_lighter_kept[key] = out
	return out


const BoxingKit := preload("res://scripts/ui/fight2d/boxing_kit_3d.gd")
const StaffCollar := preload("res://scripts/ui/fight2d/staff_collar_3d.gd")
const Refine := preload("res://scripts/ui/fight2d/human_refine.gd")


func _meshes(r: Rig2D, d: HumanData, p: PackedVector3Array) -> void:
	# Com a camiseta de pano, por baixo vai o corpo da luta inteiro: calção, tatuagem e, no MMA, a luva.
	var asked := r.outfit
	var clad := asked == "walk"
	if clad:
		r.outfit = ""
	_pieces(r, d, p, clad)
	r.outfit = asked
	if clad and not r.boxing:
		cloth_mat.set_shader_parameter("shoes", true)
	if clad and (r.walk_top == 3 or r.walk_top == 2 and not r.boxing):
		preload("res://scripts/ui/fight2d/hood_3d.gd").wear(self, r, r.walk_top == 3)
	if clad or asked == "suit" or asked == "polo" and not r.tee_look.is_empty():
		wear_tee(r, true)


func _pieces(r: Rig2D, d: HumanData, p: PackedVector3Array, clad: bool) -> void:
	var staff := r.outfit in ["ref", "polo", "suit", "ring"]
	HumanFit.seat_lashes(d, p)
	var ns := _normals_of(d, p, ["head", "body", "eyes", "teeth", "tongue", "cloth", "lash"])
	if r.outfit in ["", "walk", "ring"]:
		HumanShape.skin_normals(ns, _padding)
	var dress := HumanDress.new(self, r)
	mat = StandardMaterial3D.new()
	surface = dress.skin()
	if r.duty in ["arbitro", "medico"]:
		# O punho é medido no molde, antes da deformação dos dedos.
		var wrist := d.joints[d.joint_id["l-hand"]]
		var fore := d.joints[d.joint_id["l-elbow"]].direction_to(wrist)
		surface.set_shader_parameter("ref_cuff",Vector4(fore.x,fore.y,fore.z,-wrist.dot(fore)+.23))
		surface.set_shader_parameter("ref_glove", r.hand.darkened(0.26))
	surface.set_shader_parameter("brow_drop", HumanFit.brow_drop(r, d, p))
	var m := ArrayMesh.new()
	var skin_arrays := _surface(d, "body", p, ns)
	if r.boxing and not staff:
		BoxingKit.lining(self, skin_arrays, true)
	# A malha do boxe perde faces sob as luvas e as botas. A tabela de
	# subdivisão só pode ser compartilhada entre corpos de topologia idêntica.
	elif r.outfit == "" and HumanDress.Quality.of("corpo") >= HumanDress.Quality.HIGH:
		Refine.refine(skin_arrays,unit)
	_layer(m, skin_arrays, [])
	mesh_i = _instance(m, surface)
	var face := ArrayMesh.new()
	face.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for name: String in EXPR:
		face.add_blend_shape(name)
	face.add_blend_shape("blink_negative_z")
	var mouth := _bite(d, p)
	var scalp := _surface(d, "head", mouth, ns)
	var moods := _shapes(d, "head", ns)
	if (not staff or r.outfit == "ring" or r.duty in ["arbitro", "medico"]) and HumanDress.Quality.of("corpo") >= HumanDress.Quality.HIGH:
		Refine.refine(scalp, unit, "head", moods)
	_layer(face, scalp, moods, CARE_HEAD)
	for key: String in ["teeth", "tongue"]:
		_layer(face, _surface(d, key, mouth, ns), _shapes(d, key, ns))
	face.surface_set_material(0, surface)
	_teeth = dress.teeth()
	_teeth_tone = _teeth.albedo_color
	face.surface_set_material(1, _teeth)
	face.surface_set_material(2, dress.tongue())
	if (not staff or r.outfit == "ring") and HumanDress.Quality.of("corpo") >= HumanDress.Quality.HIGH:
		# A faixa usa os mesmos pesos e expressões do olho. Manter os
		# índices da pele, da arcada e da língua nas superfícies anteriores.
		var lashes := ShaderMaterial.new()
		lash_mat = lashes
		lashes.shader = preload("res://scripts/ui/fight2d/human_lash.gdshader")
		# Ruiva e loira também têm o cílio escuro perto do olho; nelas ainda entra o rímel.
		lashes.set_shader_parameter("tint", r.hair.lerp(Color("#1C1311"), .92 if r.fem else .80))
		lashes.set_shader_parameter("fullness", float(r.fem))
		_layer(face, _surface(d, "lash", p, ns), _shapes(d, "lash", ns))
		face.surface_set_material(3, lashes)
	head_mesh = _instance(face, null)
	var globes := ArrayMesh.new()
	_layer(globes, _surface(d, "eyes", p, ns), [])
	eye_mat = dress.eyes()
	_instance(globes, eye_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var coat := ArrayMesh.new()
	var loose := p
	if r.outfit == "":
		loose = dress.bridge(d, p)
	elif r.outfit in ["walk", "polo", "ref", "suit"]:
		loose = _hang(d, p, 1.0 if r.outfit == "walk" else 0.6, 0.0 if r.outfit == "walk" else -0.20, r.outfit != "walk")
	var cloth := _surface(d, "cloth", loose, _normals_of(d, loose, ["cloth"]))
	_layer(coat, dress.panels(cloth), [], CARE_CLOTH)
	cloth_mat = dress.cloth()
	cloth_mesh = _instance(coat, cloth_mat)
	if r.outfit == "ref" and r.duty in ["arbitro", "medico"]:
		var collar := ArrayMesh.new()
		var fall := _normals_of(d, loose, ["cloth"])
		_layer(collar, StaffCollar.make(d, loose, fall, _skin_bones, _skin_weights, unit, r.shirt.darkened(0.12), r.trim), [])
		_instance(collar, StaffCollar.material())
		if r.duty == "medico":
			var tape := ArrayMesh.new()
			_layer(tape, MedicKit3D.lanyard(d, loose, fall, _skin_bones, _skin_weights, unit, r.trim.lightened(0.06)), [])
			_instance(tape, MedicKit3D.tape_material())
	if r.boxing and not staff:
		glove_mat = BoxingKit.new().fit(self, r)
	for beard: bool in [false, true]:
		var arr := dress.fibers(scalp, beard)
		if arr.is_empty():
			continue
		var hm := ArrayMesh.new()
		_layer(hm, arr, [], CARE_HAIR)
		var hmat := dress.hair(beard)
		hair_mats.append(hmat)
		_instance(hm, hmat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strands = HumanStrands.make(self, dress, d, scalp)
	if strands != null:
		for i in strands.materials.size():
			if strands._kinds[i] != HumanStrands.Kind.BROW:
				hair_mats.append(strands.materials[i])
			else:
				# O fio nasce em cima da sobrancelha pintada. Sem a altura medida ele saía um dedo acima, como outra sobrancelha.
				strands.materials[i].set_shader_parameter("brow_drop", surface.get_shader_parameter("brow_drop"))
	if r.headgear and not staff:
		preload("res://scripts/ui/fight2d/boxing_headgear_3d.gd").wear(self, r)
	if r.boxing and not staff:
		preload("res://scripts/ui/fight2d/boxing_guard_3d.gd").wear(self, r, r.guard_out)
	if not staff and r.outfit != "walk" and not r.boxing and (r.gloved or not clad):
		var arr := dress.mitts(_surface(d, "body", p, ns), d)
		var gm := ArrayMesh.new()
		_layer(gm, arr, [])
		glove_mat = dress.glove()
		_instance(gm, glove_mat)
	parts = {"body": mesh_i, "head": head_mesh}


const Shirt := preload("res://scripts/ui/fight2d/shirt_3d.gd")
## A camiseta de pano (shirt_3d.gd) e a malha dela. Nascem na primeira vez que ele veste.
var shirt: RefCounted
var tee: MeshInstance3D
var _bare := []


## Da cintura ao meio da coxa no molde neutro, em dm (o mesmo par de `lining_limits`).
const CREW_LEGS := Vector2(2.1, -2.4)


## Veste ou tira a camiseta por cima do calção.
func wear_tee(r: Rig2D, on: bool) -> void:
	if shirt == null:
		if not on:
			return
		shirt = Shirt.make(self, Shirt.look_of(r), r.tee_still or r.outfit == "suit", r.duty != "")
		tee = shirt.mesh_i
		_bare = [surface.get_shader_parameter("coat"), cloth_mat.get_shader_parameter("upper")]
	shirt.wear(on)
	# Embaixo do pano a pele recua dois dedos, até a boca da manga, e o top ou a polo somem.
	surface.set_shader_parameter("coat", 0.14 if on else _bare[0])
	# A manga da camiseta acaba no bíceps, a do roupão no meio do antebraço e a do moletom no punho.
	var arm: Vector2 = {"": Vector2(2.72, 2.98), "roupao": Vector2(4.2, 4.5), "moletom": Vector2(4.7, 4.95)}[shirt.kind]
	if r.outfit == "suit":
		# Sem luva a mão fica de fora: a pele volta inteira antes do pulso.
		arm = Vector2(4.0, 4.25)
	surface.set_shader_parameter("coat_arm", Vector4(arm.x, arm.y, 0.72, 0.98) if on else Vector4(2.15, 2.45, 1.0, 1.3))
	cloth_mat.set_shader_parameter("under_robe", on and shirt.kind == "roupao")
	cloth_mat.set_shader_parameter("upper", Vector4.ZERO if on else _bare[1])
	cloth_mat.set_shader_parameter("under_shirt", on)
	surface.set_shader_parameter("shirted", on)
	# Calça comprida da equipe: a pele do quadril e da coxa recua junto, senão aparece entre a barra da camiseta e a calça.
	if r.duty in WalkHat3D.CREW or r.outfit == "suit":
		surface.set_shader_parameter("trunks", CREW_LEGS if on else Vector2.ZERO)


# --- Pose --------------------------------------------------------------------------------------

## Caixa do corpo na pose atual. A malha é deformada longe da origem do esqueleto, e a folga fixa de 40
## unidades fazia quem estava fora do quadro ser desenhado inteiro, com cabelo e tudo. A caixa só serve
## para descartar: a sombra de quem está fora continua, porque a luz faz a própria conta.
func bound() -> void:
	var box := AABB(_world[B_PELVIS].origin, Vector3.ZERO).expand(_world[B_CHEST].origin).expand(_world[B_HEAD].origin)
	for limb: Array in _limb.values():
		box = box.expand(limb[0]).expand(limb[1])
	# Mão, cabeça, rabo de cavalo e a barra do calção passam das juntas.
	box = box.grow(BOUND * unit)
	for mi: MeshInstance3D in _skinned:
		mi.custom_aabb = box
		mi.extra_cull_margin = 0.0
	if shirt != null:
		shirt.follow(skel.get_process_delta_time())
		if tee.visible:
			tee.custom_aabb = box
			surface.set_shader_parameter("shirt_at", PackedVector3Array([block(B_CHEST) * (Vector3(0.1, 4.5, 0.0) * unit),
				_world[side_bone(0, P_UARM)].origin, _world[side_bone(1, P_UARM)].origin]))


const BOUND := 1.8
var _skinned: Array[MeshInstance3D] = []


func _bone(i: int, origin: Vector3, basis: Basis) -> void:
	skel.set_bone_pose(i, Transform3D(basis, origin))


## Da rótula à junta do tornozelo desta malha. `Rig2D.shin_length` vai até a sola. As poses paradas apoiam a perna no
## tornozelo; com a canela inteira a perna saía 7 cm comprida na pesagem, na encarada e na ficha.
func shank(side: int) -> float:
	return float(rest_len[side_bone(side, P_SHIN)])


func pose_limb(bone: int, a: Vector3, b: Vector3, front: Vector3, thick: float = 1.0) -> void:
	var l := a.distance_to(b)
	if l < 0.0001:
		return
	var basis := limb_basis(b - a, front)
	_limb[bone] = [a, b, front, thick]
	_world[bone] = Transform3D(basis.scaled_local(Vector3(thick, l / float(rest_len[bone]), thick)), a)
	_bone(bone, a, _world[bone].basis)


## O pé, depois da canela do mesmo lado. O peito do pé olha para a rótula: tirado da coxa ou de uma pose antiga, o pé
## rolava em volta dele mesmo e a sola aparecia de lado ou para cima.
func pose_foot(side: int, ankle: Vector3, toe: Vector3) -> void:
	var shin: Array = _limb[side_bone(side, P_SHIN)]
	var up := (shin[0] as Vector3) - (shin[1] as Vector3)
	var front := (_world[side_bone(side, P_SHIN)] as Transform3D).basis.x
	var thick: float = _limb[side_bone(side, P_FOOT)][3] if _limb.has(side_bone(side, P_FOOT)) else 1.0
	pose_limb(side_bone(side, P_FOOT), ankle, toe, up.normalized() + front.normalized() * 0.9, thick)


func pose_block(bone: int, origin: Vector3, basis: Basis, scale: Vector3 = Vector3.ONE) -> void:
	_world[bone] = Transform3D(basis.scaled_local(scale), origin)
	_bone(bone, origin, _world[bone].basis)


## Ponto do molde levado pelo osso `bone`.
func at(bone: int, point: Vector3) -> Vector3:
	return _world[bone] * (_inv[bone] * point)


func head_at() -> Vector3:
	return (_world[B_HEAD] as Transform3D).origin


## Leva um ponto da malha em repouso para a pose atual de um osso (peças rígidas presas nele).
func block(bone: int) -> Transform3D:
	return _world[bone] * _inv[bone]


## Quanto o atleta está armado na guarda (0 a 1): os ombros sobem e avançam para esconder o queixo.
var guard := 0.0
const SHRUG := Vector3(0.115, 0.125, -0.030)


## Ombro relativo à base do pescoço, no quadro do peito: o repouso do molde mais a guarda.
func shoulder_offset(side: int, _u: float) -> Vector3:
	var rise := SHRUG * guard
	rise.z *= 1.0 if side == 0 else -1.0
	return rests[side_bone(side, P_UARM)].origin - rests[B_CHEST].origin + rise


## Pivô da cabeça em repouso, relativo à base do pescoço e no quadro do peito.
func head_offset() -> Vector3:
	return rest_pos[B_HEAD] - rest_pos[B_CHEST]


## Direção do dorso da mão e o quanto ela está aberta. Chamado depois de `pose_limb` do antebraço.
func pose_hand(side: int, knuckle: Vector3, open: float, bend := 0.0) -> void:
	_hand[side] = [knuckle, clampf(open, 0.0, 1.0), bend]


## A cabeça assume o restante do giro perto do limite ocular. Preservar
## a mira no centro e fazer a velocidade cair gradualmente na periferia.
static func _eye_angle(rad: float, limit: float) -> float:
	var edge := .71 * limit
	if absf(rad) <= edge:
		return rad
	var k := (absf(rad) - edge) / (limit - edge)
	return signf(rad) * (edge + (limit - edge) * k / (1. + k))


## Completa coluna, clavícula, torções, mãos, antepé e olhos.
func settle(waist: Vector3, aim: Vector3) -> void:
	var tp: Transform3D = _world[B_PELVIS]
	var tc: Transform3D = _world[B_CHEST]
	var th: Transform3D = _world[B_HEAD]
	var qp := tp.basis.get_rotation_quaternion()
	var qc := tc.basis.get_rotation_quaternion()
	var qh := th.basis.get_rotation_quaternion()
	# A mistura linear dos ossos come a seção do abdome no giro. Recuperar
	# parte da perda radial da rotação relativa nos dois ossos intermediários.
	# Mesma transformação para pele, cós e tatuagens. A pelve, as pernas,
	# o pescoço e os alvos de combate não se deslocam.
	var twist := 1. - absf(qp.dot(qc))
	var chain := tc.origin - tp.origin
	var length := maxf(.001,chain.length())
	var arch := Vector3.ZERO
	if waist != Vector3.INF:
		# Medir a curvatura perpendicular ao tronco. A altura do ponto
		# de controle não deve puxar a lombar para dentro da bermuda.
		arch = (waist - tp.origin).slide(chain / length).limit_length(.115 * length)
	var braced := clampf(1. - length / maxf(.001,rest_pos[B_CHEST].length()),0.,.22)
	var reserve := minf(.112, .31*twist + .36*braced + .29*arch.length()/length)
	for w: Array in [[B_WAIST, 0.34], [B_SPINE, 0.80]]:
		var b: int = w[0]
		var k: float = w[1]
		var low := at(B_PELVIS, rest_pos[b])
		var high := at(B_CHEST, rest_pos[b])
		var pos := low.lerp(high, k)
		var belly := 4.*k*(1.-k)
		pos += arch * (.46 * belly)
		var section := Vector3.ONE.lerp(tc.basis.get_scale(), k)
		section += Vector3(.82,0.,1.) * reserve * belly
		_world[b] = Transform3D(Basis(qp.slerp(qc, k)).scaled_local(section), pos)
		_bone(b, pos, _world[b].basis)
	var link: float = rest_pos[B_HEAD].distance_to(rest_pos[B_CHEST])
	var pivot: Vector3 = rest_pos[B_NECK]
	var cervical := Cervical.settle(qc,qh,at(B_CHEST,pivot),at(B_HEAD,pivot),link)
	_world[B_NECK] = cervical
	_bone(B_NECK,cervical.origin,cervical.basis)
	if strands != null:
		strands.seat(block(B_HEAD), block(B_NECK))
	var looking := (qc.inverse() * qh) * Vector3.RIGHT
	surface.set_shader_parameter("neck_pose",Vector2(looking.z,-looking.y))
	var bend := Vector4.ZERO
	var press := Vector2.ZERO
	var chest := tc.basis.orthonormalized()
	var pelvis := tp.basis.orthonormalized()
	var turn := chest.z.dot(pelvis.x)
	var shortening := smoothstep(.005,.17,braced + .24*maxf(0.,chest.y.dot(pelvis.x)))
	var stamina := 0. if rig.ko else 1. - .31*clampf(rig.winded,0.,1.)
	var distal := Vector4.ZERO
	var shoulder_load := Vector2.ZERO
	# O alvo pode passar por dentro da cabeça no clinch, na transição
	# para o chão ou na reprise. Resolver os dois olhos a partir do mesmo
	# eixo e limitar a convergência à de um foco a cerca de 30 cm.
	var ocular := th.basis.orthonormalized().transposed()
	var eyes_mid := at(B_HEAD, (rest_pos[B_EYE] as Vector3).lerp(rest_pos[B_EYE + 1], .5))
	var focus := ocular * (aim - eyes_mid)
	focus.x = maxf(focus.x, 3.0 * unit)
	_sight = _eye_angle(atan2(focus.y, Vector2(focus.x, focus.z).length()), .28)
	for s in 2:
		_settle_arm(s, qc)
		_settle_foot(s)
		var arm := side_bone(s, P_UARM)
		var leg := side_bone(s, P_THIGH)
		# Adução e elevação do úmero recrutam o peitoral e o deltoide
		# sem mudar a trajetória da mão, o tronco nem os pontos de contato.
		var humerus := chest.transposed() * (_world[arm] as Transform3D).basis.y.normalized()
		press[s] = smoothstep(0.02, 0.98, humerus.x) * (0.69 + 0.31 * smoothstep(-0.87, 0.05, humerus.y))
		shoulder_load[s] = stamina * smoothstep(-.93, .26, humerus.y) * (.72 + .28 * press[s])
		bend[s] = _bend(arm)
		bend[s + 2] = _bend(leg)
		# Avaliar após a correção da planta e da mão. Uma perna
		# recolhida para chutar não sustenta o peso do tronco.
		var foot_points: Array = _limb.get(leg + 2, [])
		var heel: Vector3 = foot_points[0] if not foot_points.is_empty() else Vector3.UP * H
		var toe: Vector3 = foot_points[1] if not foot_points.is_empty() else heel
		var planted := 1. - smoothstep(.042,.245,minf(heel.y,toe.y)/H)
		var push := smoothstep(.01,.31,(heel.y-toe.y)/H)
		var thigh := (_world[leg] as Transform3D).basis.y.normalized()
		var lift := smoothstep(-.92,.21,thigh.dot(pelvis.y))
		var active := Tissue.recruitment(rig,s,bend[s],bend[s+2],press[s],planted,lift)
		surface.set_shader_parameter("muscle_l" if s == 0 else "muscle_r",active)
		var grip := 1. - float(_hand[s][1])
		distal[s] = stamina*grip*(.22 + .46*maxf(active.x, active.y)) + .30*active.x
		distal[s+2] = stamina*planted*(.29 + .47*push + .21*active.z) + .21*active.w
		_brace[s] = stamina*clampf(.43*rig.effort + .56*shortening
			+ .62*maxf(0.,turn if s == 0 else -turn) + .39*active.y,0.,1.)
		_brace[s+2] = maxf(active.z, maxf(active.w,distal[s+2]))
		_hinge(B_ELBOW + s, arm, arm + 1)
		_hinge(B_KNEE + s, leg, leg + 1)
		_hinge(B_ROTATION + s, arm + 1, B_FTW + s)
		var eb: int = B_EYE + s
		var eye: Vector3 = th * (_inv[B_HEAD] * rest_pos[eb])
		var look := focus - ocular * (eye - eyes_mid)
		var yaw := _eye_angle(atan2(-look.z, look.x), .42)
		skel.set_bone_pose_rotation(eb, Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.BACK, _sight))
	# Deslocamento das costelas em relação à cintura. A escala do peito
	# já anima o tronco. A pele recebe só o esforço de cada flanco.
	var air := clampf(float(rig.pose.get("rib", 0.)), -1., 1.) * stamina
	var side_bend := clampf(chest.y.dot(pelvis.z) * 2.4, -1., 1.)
	surface.set_shader_parameter("rib_motion", Vector2(air, side_bend * stamina))
	surface.set_shader_parameter("shoulder_load", shoulder_load)
	surface.set_shader_parameter("contraction", bend)
	surface.set_shader_parameter("press", press)
	surface.set_shader_parameter("distal_load",distal)
	surface.set_shader_parameter("core_load",Vector2(_brace.x,_brace.y))


## A pose já passou pela captura e pelo contato. Usa o ângulo final dos
## segmentos, inclusive na reprise, sem tomar como base uma ação anunciada.
func _bend(bone: int) -> float:
	var proximal: Transform3D = _world[bone]
	var distal: Transform3D = _world[bone + 1]
	return smoothstep(0.98, -0.63, proximal.basis.y.normalized().dot(distal.basis.y.normalized()))


## A normal externa do cotovelo e da patela descreve um arco durante a flexão.
## As duas rotações são relativas aos eixos da pose de montagem, que já é dobrada.
func _hinge(id: int, above: int, below: int) -> void:
	var a: Transform3D = _world[above]
	var b: Transform3D = _world[below]
	var qa := (a.basis.orthonormalized() * _inv[above].basis).get_rotation_quaternion()
	var qb := (b.basis.orthonormalized() * _inv[below].basis).get_rotation_quaternion()
	var mid := Basis(qa.slerp(qb, 0.5))
	if id >= B_ROTATION:
		# O rádio e a ulna compartilham o comprimento, mesmo com a palma virada.
		mid = mid * rests[above].basis
		mid = mid.scaled_local(a.basis.get_scale().lerp(b.basis.get_scale(), 0.5))
		mid = mid * _inv[above].basis
	_world[id] = Transform3D(mid, b.origin)
	_bone(id, b.origin, mid)


func _settle_arm(s: int, qc: Quaternion) -> void:
	var ub := side_bone(s, P_UARM)
	var fb := side_bone(s, P_FARM)
	if not _limb.has(ub):
		return
	var sh: Vector3 = _limb[ub][0]
	var el: Vector3 = _limb[ub][1]
	var wr: Vector3 = _limb[fb][1]
	# Clavícula: sai do esterno e acompanha o ombro que sobe na guarda ou avança no soco.
	var cb := B_CLAV + s
	var root := at(B_CHEST, rest_pos[cb])
	var rest_up := Basis(qc) * rests[cb].basis.x
	var cl := limb_basis(sh - root, rest_up)
	_bone(cb, root, cl.scaled_local(Vector3(1.0, clampf(root.distance_to(sh) / float(rest_len[cb]), 0.7, 1.35), 1.0)))
	# Alto do braço sem a torção do cotovelo, para o deltoide não enroscar.
	var from := (Basis(qc) * rests[ub].basis).orthonormalized()
	var dir := (el - sh).normalized()
	var arc := Quaternion(from.y, dir) if from.y.dot(dir) > -0.995 else Quaternion.IDENTITY
	var clean := Basis(arc) * from
	var full: Basis = limb_basis(el - sh, _limb[ub][2])
	var mid := clean.get_rotation_quaternion().slerp(full.get_rotation_quaternion(), 0.35)
	# O braço encurta na guarda. A contração projeta o bíceps para a frente
	# e deixa o deltoide arredondado, sem engrossar todo o braço por igual.
	var fd := (wr - el).normalized()
	var bent := smoothstep(0.88, -0.72, dir.dot(fd))
	var thick := float(_limb[ub][3])
	var gain := clampf(0.48 + 0.5 * float(rig.face.get("muscle", 0.5)), 0.3, 1.0)
	# A pele já projeta o ventre muscular em CUSTOM0. Só a pequena
	# redistribuição entre profundidade e largura cabe ao osso.
	var flex := 0.042 * gain * bent
	# Ao baixar o braço, a rotação do úmero comprime a largura do bíceps
	# na transição com o deltoide. O antebraço afina até a articulação.
	var low := smoothstep(0.22, -0.74, dir.dot(Basis(qc).y))
	var fullness := gain * (0.011 + 0.032 * low)
	var active := full.scaled_local(Vector3(thick + flex + fullness * 0.37, sh.distance_to(el) / float(rest_len[ub]), thick + fullness - 0.66 * flex))
	_world[ub] = Transform3D(active, sh)
	_bone(ub, sh, active)
	# Recobrir o acrômio ao estender a guarda. O osso auxiliar só veste
	# a raiz do braço. A mistura com a clavícula é maior na protração.
	var raised := smoothstep(-.83,.13,dir.dot(Basis(qc).y))
	var projected := smoothstep(.08,.92,dir.dot(Basis(qc).x))
	var cap := 1. + gain * raised * (.036 + .079 * projected)
	var side := 1. if s == 0 else -1.
	var aim := Basis(qc).inverse() * dir
	aim.z *= side
	var slide: Vector3 = SHOULDER[0] * aim + SHOULDER[1]
	var swell: Vector3 = SHOULDER[2] * aim + SHOULDER[3]
	var roll: Vector3 = (SHOULDER[4] * aim + SHOULDER[5]) * side
	slide.z *= side
	var turned := Basis(mid)
	roll = turned * roll
	if roll.length_squared() > .0000001:
		turned = Basis(roll.normalized(), roll.length()) * turned
	_bone(B_UTW + s, sh + Basis(qc) * slide, turned.scaled_local(Vector3(cap, sh.distance_to(el) / float(rest_len[ub]), cap) + swell))
	# Mão
	var info: Array = _hand[s]
	var back: Vector3 = info[0]
	if back == Vector3.ZERO:
		back = limb_basis(fd, _limb[fb][2]) * (rests[fb].basis.inverse() * rests[B_HAND + s].basis.x)
	var hb := limb_basis(fd, back)
	hb = Basis(hb.z, float(info[2])) * hb
	var clasped: bool = clasp[s] != null
	if clasped:
		hb = clasp[s]
	var fore := limb_basis(fd, _limb[fb][2])
	var rest_twist := rests[fb].basis.inverse() * rests[B_HAND + s].basis
	var follow := hb * rest_twist.inverse()
	var target := limb_basis(fd, follow.x)
	var tq := fore.get_rotation_quaternion().slerp(target.get_rotation_quaternion(), 0.72)
	var radius := float(_limb[fb][3]) - gain * (0.019 + 0.031 * low)
	var length := el.distance_to(wr) / float(rest_len[fb])
	var fore_basis := fore.scaled_local(Vector3(radius, length, radius))
	_world[fb] = Transform3D(fore_basis, el)
	_bone(fb, el, fore_basis)
	var twist := Basis(tq).scaled_local(Vector3(0.985, length, 0.985))
	_world[B_FTW + s] = Transform3D(twist, el)
	_bone(B_FTW + s, el, twist)
	_world[B_HAND + s] = Transform3D(hb, wr)
	_bone(B_HAND + s, wr, hb)
	var open: float = info[1]
	if clasped and waves[s]:
		open = 1.0
	if clasped and not waves[s]:
		if _curl[s] != PINCHED:
			_curl[s] = PINCHED
			_pinch(s)
	elif absf(open - _curl[s]) > 0.000001:
		_curl[s] = open
		# Na guarda a mão descansa quase fechada. Só a pega, o apoio e a palma que apara abrem os dedos.
		open *= smoothstep(0.08, 0.42, open)
		for f in 5:
			# O mindinho recolhe primeiro. O polegar cobre o indicador
			# por último e é o primeiro a liberar a pega.
			var release := open*(1.0+0.37*(1.0-open)) if f==0 else pow(open, 1.13+0.086*f)
			for q in 3:
				var i := s*15 + f*3 + q
				var turn := _fist[i].slerp(_finger_rest[i], release)
				skel.set_bone_pose_rotation(B_FING + i, turn)


func _settle_foot(s: int) -> void:
	var tb := side_bone(s, P_SHIN)
	var fb := side_bone(s, P_FOOT)
	if not _limb.has(fb):
		return
	# O joelho pode rodar para fora sem que a borda oposta da sola
	# atravesse a lona. Retirar o excesso de rotação conforme entra carga.
	var base: Vector3 = _limb[fb][0]
	var tip: Vector3 = _limb[fb][1]
	var dir := (tip-base).normalized()
	var support := 1.0-smoothstep(0.042,0.245,minf(base.y,tip.y)/H)
	support *= 1.0-smoothstep(0.865,0.998,absf(dir.y))
	var lateral := limb_basis(dir,_limb[fb][2]).x
	var normal := lateral.lerp(Vector3.UP,support*0.935)
	if support > 0.0:
		pose_limb(fb,base,tip,normal)
	# A articulação do tornozelo fica acima da sola, na vertical do próprio pé.
	var ft: Transform3D = _world[fb]
	var an: Vector3 = ft * (_inv[fb] * rest_pos[tb] + _inv[fb].basis * (rests[tb].basis.y * float(rest_len[tb])))
	var kn: Vector3 = _limb[tb][0]
	pose_limb(tb, kn, an, _limb[tb][2], float(_limb[tb][3]))
	var ball := B_BALL + s
	var pos := at(fb, rest_pos[ball])
	# A base dos dedos recebe o peso na subida do calcanhar. A ponta
	# permanece tangente à lona até o pé sair, inclusive no pivô do chute.
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat.is_zero_approx():
		# Pé na vertical na saída de uma queda. Usar o peito do pé
		# para recuperar o rumo dos dedos e manter a base ortogonal.
		flat = Vector3(ft.basis.x.x, 0.0, ft.basis.x.z).normalized()
	var press := (1.0-smoothstep(0.028,0.22,pos.y/H))*smoothstep(0.02,0.18,-dir.y)
	var toe := dir.lerp(flat,press).normalized()
	if toe.y < 0.0 and flat.length_squared() > 0.99 and pos.y < float(rest_len[ball]):
		var slope := clampf(-pos.y / float(rest_len[ball]), -1.0, 0.0)
		if toe.y < slope:
			toe = flat*sqrt(maxf(0.0,1.0-slope*slope)) + Vector3.UP*slope
	var toe_up := ft.basis.x.normalized().lerp(Vector3.UP,press)
	_bone(ball,pos,limb_basis(toe,toe_up))


## Abertura extra da pálpebra de quem está atento ao adversário.
const ALERT := 0.24


## Pesos: olho fechado, boca aberta, dentes cerrados, testa franzida, olhos apertados, sorriso.
func mood(blink: float, open: float, grit: float, frown: float, slit: float, smile: float) -> void:
	# O olho ferido fecha gradualmente. Piscar usa apenas a abertura
	# que ainda resta. Sem relógio próprio, a reprise recompõe o mesmo olhar.
	# Cada olho tem o seu inchaço: o que apanhou fecha, o outro continua lendo a luta.
	var hurt := Effects.lids(rig)
	var squint := 1.0 - .29 * clampf(slit, 0., 1.)
	var seals := [0.0, 0.0]
	for side in 2:
		var shut := hurt[side] * lerpf(squint, 1.0, smoothstep(.55, .92, hurt[side]))
		seals[side] = lerpf(shut, 1.0, clampf(blink, 0., 1.))
	# O jeito do rosto na foto aparece em repouso e some quando a luta pede outra expressão.
	var rest := 1.0 - clampf(maxf(maxf(open, grit), maxf(blink, smile)), 0.0, 1.0)
	# A inclinação do canto da boca já está na forma do retrato.
	# A contração de guarda desfaz só o sorriso residual da foto.
	# A provocação comandada pelo atleta continua com o peso original.
	var focus := smoothstep(.04, .59, maxf(frown, slit))
	if rig.fem:
		# A mesma testa franzida pesa o dobro num rosto de arcada lisa.
		frown *= .5
	slit = maxf(slit, calm.x * rest)
	frown = maxf(frown, calm.y * rest)
	if rig.outfit == "ring":
		# Mostrar os dentes puxa a testa para baixo no molde: em quem sorri ela sobe de volta.
		frown = -(1.0 if eye_read else 0.45) * grit
	smile = maxf(smile, calm.z * rest * .52 * (1. - focus))
	if rig.fem:
		# O olho delas nasce mais aberto no molde: em repouso a pálpebra cobre o alto da íris, senão é olhar de susto.
		# Com o retrato a abertura já é a da pessoa, e fechar de novo dava cara de sono.
		var lid := (0.02 if eye_read else 0.13) * (1.0 - clampf(maxf(maxf(open, grit), blink), 0.0, 1.0)) + 0.10 * smile
		blink = maxf(blink, lid)
		seals = [maxf(seals[0], lerpf(hurt.x, 1.0, lid)), maxf(seals[1], lerpf(hurt.y, 1.0, lid))]
	# Abertura e careta erguem o lábio no mesmo molde. Somar os dois
	# pesos inteiros deixa o maxilar escancarado quando o atleta trava
	# a mordida. A fala, a provocação e o relaxamento no nocaute ficam livres.
	var bite := 0. if rig.ko else smoothstep(.04, .76, grit) * (1. - clampf(rig.talk, 0., 1.))
	open *= 1. - .58 * bite
	grit *= 1. - .45 * open
	var tight := clampf(.56 * frown + .52 * grit, 0., 1.)
	surface.set_shader_parameter("mien", Vector4(_flinch.x, _flinch.y, bite, tight))
	if _teeth != null:
		# Com a boca quase fechada não chega luz ao protetor: sem isto ele é um risco claro entre os lábios.
		var gap := smoothstep(0.12, 0.55, maxf(open, grit))
		_teeth.albedo_color = Color(_teeth_tone * lerpf(0.10, 1.0, gap), 1.0)
		_teeth.metallic_specular = 0.14 * gap
	# O olho que fecha é o que apanhou, não o que está virado para a câmera.
	var v := [float(seals[0]), open, grit, frown, slit, smile, float(seals[1])]
	# A pálpebra de cima anda junto com o globo. Sem isso, de queixo baixo e olhando para cima, a íris sumia
	# atrás dela e só sobrava o branco.
	# Quem está lutando arregala um pouco: a pálpebra sobe e a íris aparece inteira sob a sobrancelha.
	var follow := _sight * 1.43 + (0.0 if rig.fem else ALERT * (1.0 - clampf(blink, 0.0, 1.0)))
	var lids := Vector2.ZERO
	for side in 2:
		var index := 0 if side == 0 else 6
		# A piscada dos dois olhos é consensual. No lado do golpe,
		# a contração local demora mais alguns quadros a soltar.
		var close := lerpf(float(v[index]), 1., .54 * _flinch[side])
		v[index] = close
		var seal := clampf(close + .41 * slit + .15 * grit, 0., 1.)
		lids[side] = seal
		# Quando as três expressões se encontram, a pálpebra de cima
		# atravessava a córnea. O globo acompanha o reflexo de retração.
		var eye := B_EYE + side
		var center := skel.get_bone_rest(eye).origin
		skel.set_bone_pose_position(eye, center - Vector3.RIGHT * unit * .028 * smoothstep(.32, .94, seal))
	# Não espremer uma pálpebra que já terminou de fechar.
	v[4] = slit * (1. - .86 * smoothstep(.49, .98, minf(lids.x, lids.y)))
	surface.set_shader_parameter("lids", lids)
	eye_mat.set_shader_parameter("lids", lids)
	if strands != null:
		strands.face(v)
	for i in v.size():
		var lid := i == 0 or i == 6
		head_mesh.set_blend_shape_value(i, clampf(float(v[i]) - (follow * (1.0 - float(v[i])) if lid else 0.0), -0.45 if lid else 0.0, 1.0))
	if lash_mat != null:
		lash_mat.set_shader_parameter("lift", Vector2(maxf(0.0, -head_mesh.get_blend_shape_value(0)), maxf(0.0, -head_mesh.get_blend_shape_value(6))))


## Cabelo e barba respondem à inércia da cabeça. `dt` é o tempo de luta deste quadro; negativo é corte de câmera.
func hair_move(fw: Vector3, up: Vector3, r: Rig2D, dt := 0.0) -> void:
	surface.set_shader_parameter("face_dir", fw)
	var damp := clampf(r.sheen, 0.0, 1.0) * 0.8
	if _hair_motion == null and _chin_motion == null and not hair_mats.is_empty():
		_start_motion(r)
	var pose := block(B_HEAD)
	for motion: HairMotion in [_hair_motion, _chin_motion]:
		if motion != null:
			motion.step(pose, 0.0 if AppSettings.reduce_motion or HumanDress.Quality.of("fios") == 0 else dt, damp)
	var turn := pose.basis.orthonormalized()
	for m in hair_mats:
		if m.shader == HumanStrands.SHADER:
			continue
		m.set_shader_parameter("up", up)
		m.set_shader_parameter("fwd", fw)
		m.set_shader_parameter("damp_k", damp)
		var motion := _chin_motion if m.get_shader_parameter("beard") == true else _hair_motion
		if motion != null:
			# A camada anda junto com a média dos pontos, em comprimentos de fio.
			var sum := Vector3.ZERO
			for v in motion.tip:
				sum += v
			m.set_shader_parameter("sway", turn * (sum / (motion.tip.size() * 0.55)).limit_length(0.8))
	if strands != null:
		strands.drift(damp, _hair_motion, _chin_motion)


var _hair_motion: HairMotion
var _chin_motion: HairMotion


func _start_motion(r: Rig2D) -> void:
	var hs := r.hair_shape
	var at := rest_pos[B_HEAD] as Vector3
	if not r.bald and not hs.is_empty() and not bool(hs.get("buzz", false)):
		_hair_motion = HairMotion.make(at + Vector3(-0.1, 0.55, 0.0) * unit, 1.0 * unit, 1.15 * float(hs.get("top", 0.1)), 11.0, unit)
	if r.beard_length > 0.09:
		_chin_motion = HairMotion.make(at + Vector3(0.8, -0.9, 0.0) * unit, 0.0, 1.5 * r.beard_length, 12.0, unit, [Vector3.ZERO])


# --- Marcas da luta ------------------------------------------------------------------------------

## Leva para a pele o estado do quadro: marcas, cortes, sangue, suor e a compressão do último golpe.
func damage(events: Array, index: int) -> void:
	Effects.skin(surface, rig)
	var sweat := clampf(rig.sheen, 0., 1.)
	if glove_mat != null and not rig.boxing:
		glove_mat.set_shader_parameter("sweat", sweat)
	if cloth_mat != null:
		cloth_mat.set_shader_parameter("sweat", sweat)
	eye_mat.set_shader_parameter("state", Vector4(rig.winded, 0.0, rig.flash * AppSettings.damage_scale(), 0.0))
	eye_mat.set_shader_parameter("hurt_eye", Effects.puffed(rig))
	eye_mat.set_shader_parameter("blood_eye", rig.harm.eyes if rig.harm != null and AppSettings.injuries == 0 else Vector2.ZERO)
	var press_at := _press_point(events, index)
	surface.set_shader_parameter("pressure_at", press_at)
	surface.set_shader_parameter("tissue_wave", _wave)
	surface.set_shader_parameter("tissue_stroke", _stroke)
	surface.set_shader_parameter("deep_wave",_deep_wave)
	_wear()


## Vergões do tamanho e no lugar de cada golpe, e o sangue que desceu do rosto para o peito e o calção.
## O registro é o mesmo da luta 2D (`BodyWear`); aqui cada marca ganha um ponto no molde.
func _wear() -> void:
	var level := AppSettings.damage_scale()
	var gore := AppSettings.injuries == 0
	var most: int = [4, 6, 10, 12][clampi(HumanDress.Quality.of("corpo"), 0, 3)]
	var order := range(rig.wear.welts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return rig.wear.welts[a].w > rig.wear.welts[b].w)
	var spots := PackedVector4Array()
	var ages := PackedFloat32Array()
	var lead := 1.0 if rig.lead() == "n" else -1.0
	lead *= rig.dir
	for i: int in order.slice(0, most):
		var w := rig.wear.welts[i]
		if w.w < 0.05:
			continue
		var side := 1.0 if fposmod(sin(w.y * 41.3 + w.z * 17.7) * 43758.5, 1.0) > 0.42 else -1.0
		var turn := clampf(0.95 - w.z * 1.5, 0.25, 1.75)
		var at := Vector3.ZERO
		match int(w.x):
			Rig2D.BodyWear.TRUNK:
				at = Vector3(0.15 + 1.05 * cos(turn), 3.4 + (w.y - 1.315) * 2.1, side * Effects.sides(rig).y * 1.25 * sin(turn))
			Rig2D.BodyWear.THIGH:
				at = Vector3(0.2 + 0.75 * cos(turn), 0.486 - 2.2 * w.y, lead * (1.25 + 0.75 * sin(turn)))
			Rig2D.BodyWear.CALF:
				at = Vector3(0.1 + 0.5 * cos(turn), 0.486 - 2.2 * w.y, lead * (1.85 + 0.5 * sin(turn)))
			_:
				continue
		spots.append(Vector4(at.x, at.y, at.z, minf(1.0, w.w * 1.25) * level))
		ages.append(rig.wear.settled(i))
	var count := spots.size()
	while spots.size() < 12:
		spots.append(Vector4.ZERO)
		ages.append(0.0)
	surface.set_shader_parameter("welts", spots)
	surface.set_shader_parameter("welt_age", ages)
	surface.set_shader_parameter("welt_count", count)
	var total := rig.wear.prints.size() if gore else 0
	surface.set_shader_parameter("deposit_count", total)
	if total > 0:
		var prints := rig.wear.prints.duplicate()
		var seconds := rig.wear.print_ages.duplicate()
		prints.resize(Rig2D.BodyWear.PRINT_LIMIT)
		seconds.resize(Rig2D.BodyWear.PRINT_LIMIT)
		surface.set_shader_parameter("deposits", prints)
		surface.set_shader_parameter("deposit_age", seconds)
		var runs := rig.wear.print_runs.duplicate()
		runs.resize(Rig2D.BodyWear.PRINT_LIMIT)
		surface.set_shader_parameter("deposit_run", runs)
	var run := rig.wear.blood if gore else Vector4.ZERO
	surface.set_shader_parameter("spill", run)
	surface.set_shader_parameter("spill_wet", clampf(rig.bleed * 1.8, 0.0, 1.0))
	if cloth_mat != null:
		cloth_mat.set_shader_parameter("soak", Vector4(maxf(run.z, rig.smear * 0.42 if gore else 0.0), maxf(run.w * 0.8, rig.smear * 0.7 if gore else 0.0), run.y, float(int(rig.face.get("texture_seed", 0)) % 43)))
		cloth_mat.set_shader_parameter("blood_side", Effects.sides(rig).x)


## O golpe chega medido no esqueleto da luta; aqui vira um ponto no molde.
func _press_point(events: Array, index: int) -> Vector4:
	_wave = Vector4.ZERO
	_stroke = Vector4.ZERO
	_deep_wave = Vector4.ZERO
	_flinch = Vector2.ZERO
	if index < 0 or AppSettings.reduce_motion:
		return Vector4.ZERO
	var d := HumanData.get_one()
	for k in range(events.size() - 1, -1, -1):
		var hit: Dictionary = events[k]
		if hit.kind != "hit" or int(hit.get("side", -1)) != index or not hit.has("local"):
			continue
		var pt: Vector2 = hit.local
		var zone := String(hit.get("z", ""))
		# A direção é local ao alvo. Limitar à superfície do molde
		# mantém o centro junto à pele nos golpes tangenciais.
		var direction := clampf(pt.x * 2.4,-1.,1.)
		var lead := rig.dir if rig.lead() == "n" else -rig.dir
		var leg := "l-" if lead > 0.0 else "r-"
		var spot := Vector3.ZERO
		var flank := float(hit.get("flank",rig.dir))
		var arc := float(hit.get("arc",0.))
		match zone:
			"head", "body":
				spot = Tissue.surface(zone,pt,flank,arc)
			"leg", "calf":
				var up := String(hit.z) == "leg"
				var a := _j(d, d.joints, leg + ("upper-leg" if up else "knee"))
				var b := _j(d, d.joints, leg + ("knee" if up else "ankle"))
				var along := clampf((.70 if up else .50) - pt.y*.55,.13,.92)
				spot = a.lerp(b, along) + Vector3(direction*(.60 if up else .32),0.,lead*(.51 if up else .35))
			_:
				continue
		var stamp := Tissue.contact(hit.t,hit.pw,hit.get("impact_kind",""),hit.get("tool",""),rig.boxing)
		var pulse := Tissue.pulse(zone,float(hit.t),hit.pw * stamp.x,_padding,float(rig.face.get("muscle",.5)))
		if pulse == Vector4.ZERO:
			continue
		# A componente tangente desliza pela pele. O braço da elipse
		# acompanha a trajetória, o lado se mantém mesmo no contracampo.
		var rise := float(hit.get("rise",-float(hit.get("slope",0.))))
		var tangent := Vector3(.46 * arc,rise,-flank * (.24 + .66*arc)).normalized()
		spot += tangent * stamp.y
		_stroke = Vector4(tangent.x,tangent.y,tangent.z,stamp.z)
		pulse.y /= stamp.w*stamp.w
		pulse.w *= stamp.w
		_wave = pulse
		if zone == "head" and not rig.ko:
			# O contato mecânico vem primeiro. A contração da bochecha
			# cresce depois e se desfaz na janela gravada pelo lance.
			var age := float(hit.t)
			var load := smoothstep(.09, .94, float(hit.pw) * stamp.x)
			var reflex := smoothstep(.012, .062, age) * (1. - smoothstep(.074, .18, age)) * load
			var lateral := clampf(spot.z * 1.76, -1., 1.) * .42
			_flinch = Vector2(.58 + lateral, .58 - lateral) * reflex
		var loaded := _brace[(0 if spot.z > 0. else 1) + (0 if zone == "body" else 2)]
		_deep_wave = Tissue.deep_pulse(zone,hit.t,hit.pw*stamp.x,_padding,
			float(rig.face.get("muscle",.5)),loaded)
		return Vector4(spot.x,spot.y,spot.z,pulse.x)
	return Vector4.ZERO
