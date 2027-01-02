extends RefCounted
## O mesmo esqueleto do combate, com os pés fixos no cenário. A direção
## de repouso do rosto é +X. A raiz posiciona o ator perante a lente.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const TeamKit := preload("res://scripts/ui/fight2d/team_kit.gd")

var root := Node3D.new()
var rig: Rig2D
var body: Human3D
var locks: HumanLocks
var side := 0
var place := ""
var phase := 0.
var head := Vector3.ZERO
var pad_mark := Vector3.ZERO
var belt: BeltProp
var _pad: Node3D
var _height := 1.


func mount(parent: Node3D, room: String, card: Fighter, who: int, at: Vector3, facing: float) -> void:
	place = room
	side = who
	parent.add_child(root)
	if side == 1 and place in ["gym", "locker"]:
		rig = _coach()
		if place == "gym":
			_mitt()
		_height = .94
	else:
		rig = Studio._studio_rig(null, card, side)
		_height = clampf(card.height_cm / 179., .87, 1.11)
		if place in ["press", "locker"]:
			rig.outfit = "walk"
			rig.walk_top = 0
			rig.tee_look = TeamKit.walk(null, card, card.nation)
			rig.shirt = Color("#201F27") if side == 0 else Color("#243244")
			rig.trim = Color("#C92235") if side == 0 else Color("#619ACC")
			rig.walk_name = card.display_name().get_slice(" ", 0).to_upper()
	root.position = at
	root.rotation.y = facing
	root.scale = Vector3.ONE * _height
	phase = float(rig.manner.phase) + .87 * side
	body = Human3D.make(rig, root)
	locks = HumanLocks.make(rig, root)
	if place != "press":
		_foot_shade()
	# Na balança as mãos estão nuas, sem apagar a bandagem no treino.
	if room == "scale" and body.glove_mat:
		for piece in body.skel.get_children():
			if piece is MeshInstance3D and piece.material_override == body.glove_mat:
				piece.visible = false


## O campeão da campanha ergue o cinturão do UFC (o da casa do topo, na edição da loja) com o nome dele na placa.
func crown(card: Fighter, small: bool) -> void:
	belt = BeltProp.make(root, {"look": OrgLook.top(null), "info": {"name": card.last if not card.last.is_empty() else card.first,
		"nation": card.nation, "division": Matchmaker.division_name(card.division), "wins": card.title_defenses}}, BeltProp.MM * rig.height_k, small)


func _heel(s: int) -> Vector3:
	var flank := 1. if s == 0 else -1.
	if place == "press":
		return Vector3(1.95, 0., flank * .76)
	var guard := place == "scale" or (place == "gym" and side == 0)
	return Vector3(-.48 if s == side else .47, 0., flank * (.66 if guard else .55))


## A base fica fixa durante cada plano. A sombra de contato permanece
## visível no plano aberto do celular mesmo sem mapas de sombra.
func _foot_shade() -> void:
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1., .5)
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color.BLACK, Color(0.,0.,0.,0.)])
	for i in 3:
		var area := PlaneMesh.new()
		area.size = Vector2(1.86,.93) if i < 2 else Vector2(4.28,3.12)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = texture
		mat.albedo_color.a = .87 if i < 2 else .54
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var shade := MeshInstance3D.new()
		root.add_child(shade)
		shade.mesh = area
		shade.material_override = mat
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade.position = Vector3(.28, .014, 0.)
		if i < 2:
			shade.position += _heel(i)
			shade.rotation.y = -.19 if i == 0 else .19


func _mitt() -> void:
	_pad = Node3D.new()
	root.add_child(_pad)
	for i in 3:
		var leather := StandardMaterial3D.new()
		leather.albedo_color = [Color("#14171F"), Color("#A42425"), Color("#E6DFD3")][i]
		leather.roughness = .46
		var pad := MeshInstance3D.new()
		_pad.add_child(pad)
		pad.mesh = SphereMesh.new()
		pad.material_override = leather
		pad.scale = [Vector3(.63, 1.23, .96), Vector3(.38, 1.13, .89), Vector3(.05,.38,.38)][i]
		pad.position.x = [0., .19, .373][i]


func _coach() -> Rig2D:
	var r := Rig2D.new()
	r.face = FaceGen.features(4095, FaceGen.E_LAT, 44, {"fem": 1, "hs": FaceGen.H_BRAID_BUN})
	r.skin = r.face.skin
	r.hair = r.face.hair
	r._read_face()
	r.dress_staff("tecnico")
	r.shirt = Color("#202733")
	r.trim = Color("#F0BB54")
	r.shorts = Color("#16191E")
	r.height_k = 1.
	return r


## Os dois pés, o apoio da perna, a inclinação de tronco e os alvos dos
## punhos dependem do lugar. À mesa as coxas seguem para a frente.
func perform(t: float, age: float, talking: bool, aim: Vector3, cover: bool, target := Vector3.ZERO) -> void:
	var r := rig
	var b := body
	var sign_side := 1. if side == 0 else -1.
	var breath := sin(3.18 * t + phase) * (.062 if place in ["gym","cage","belt"] else .032)
	var shift := .092 * sin(1.57 * t + phase * 2.1)
	var emphasis := smoothstep(.04, .54, age) * (1. - smoothstep(.68, 1.41, age))
	var nod := sin(age * 8.1) * emphasis * (.075 if talking else .102)
	var seated := place == "press"
	var coach := side == 1 and place in ["gym", "locker"]
	var guard := place == "scale" or (place == "gym" and not coach)
	var speaks := smoothstep(0., .16, age) * (1. - smoothstep(4.7, 5.7, age)) if talking else 0.
	var jab := 0.
	var salute := 0.
	var lean := .065 + .12 * emphasis * speaks
	var eyes := 0.
	var turn := 0.
	match place:
		"gym":
			if not coach:
				var punch := fposmod(t, 4.28)
				jab = smoothstep(.31, .57, punch) * (1. - smoothstep(.6, 1.04, punch)) * (1. - speaks)
				lean += .086 + .123 * jab
				turn = -.33 + .42 * jab
			else:
				turn = -.43
		"scale":
			turn = -.49
			lean = .05 + .088 * smoothstep(.12, 1.38, age)
		"locker":
			turn = -.35 if not cover else -.11
			eyes = -.055 if coach else -.24 * (1. - smoothstep(.04, 1.46, age))
		"press":
			lean = .18 + .11 * speaks
			turn = -.06
		"belt":
			salute = smoothstep(.06, .98, t)
			lean = -.04
			eyes = .12 * salute
		"cage":
			eyes = -.07 + .089 * sin(1.84 * t)
			lean = .13
	turn = turn * sign_side + .036 * sin(phase + 1.5 * t)
	var pelvis := Basis(Vector3.UP, .47 * turn) * Basis(Vector3.RIGHT, -.25 * shift)
	var support := (r.thigh_length + r.shin_length) * (.91 if guard else .951) + .24
	if seated:
		support = 2.45 / _height
	var hip := Vector3(.073 * jab, support + breath * .43, shift)
	var upper := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -lean) * Basis(Vector3.RIGHT, shift * .45)
	var neck := hip + upper.y * r.torso_length + Vector3.UP * breath * .48
	var local := (root.transform.affine_inverse() * aim - neck - Vector3.UP * .96).normalized()
	var look := clampf(-atan2(local.z, local.x), turn - .86, turn + .86)
	var pitch := clampf(asin(clampf(local.y, -1., 1.)), -.28, .25) + nod + eyes
	var gaze := Basis(Vector3.UP, look) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, .035 * sin(t + phase))
	var collar: Vector3 = b.rest_pos[Body3D.B_HEAD] - b.rest_pos[Body3D.B_CHEST]
	var skull := neck + Human3D.Cervical.studio_offset(collar, r.neck_length, upper, gaze)
	b.pose_block(Body3D.B_PELVIS, hip, pelvis)
	b.pose_block(Body3D.B_CHEST, neck, upper)
	b.pose_block(Body3D.B_HEAD, skull, gaze)
	if locks:
		locks.pose(r, skull, gaze.x, gaze.y, 1., neck, hip)
	for s in 2:
		var flank := 1. if s == 0 else -1.
		var near := s == side
		var base := hip + pelvis.z * flank * b.hw
		var heel := _heel(s)
		var toe := Vector3(1., 0., flank * (.43 if near else .13)).normalized()
		var foot := Body3D.side_bone(s, Body3D.P_FOOT)
		var shin := Body3D.side_bone(s, Body3D.P_SHIN)
		b.pose_limb(foot, heel, heel + toe * float(b.rest_len[foot]), Vector3.UP)
		var ankle := b.at(foot, b.rests[shin].origin + b.rests[shin].basis.y * float(b.rest_len[shin]))
		var leg := Motion.solve(base, base, ankle, toe, r.thigh_length, r.shin_length, 0., 1.)
		b.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), base, leg[0], toe)
		b.pose_limb(shin, leg[0], leg[1], toe)
		var shoulder := neck + upper * (b.shoulder_offset(s, 1.) + Vector3.UP * .15 * salute)
		var wrist := shoulder + Vector3(.47, -2.56, .27 * flank)
		var pole := Vector3(-.44, -1., .53 * flank)
		var open := .24
		if guard:
			open = .025
			wrist = neck + Vector3(.78 if near else 1.29, -.32 if near else -.03, flank * (.76 if near else .46))
			if place == "gym":
				wrist.y += .04
				if not near:
					var strike := neck + Vector3(3.18, .36, flank * .52)
					wrist = wrist.lerp(strike, jab)
					var stretch := (strike - shoulder).limit_length(r.upper_arm + r.forearm)
					var stop := shoulder + stretch + Vector3(.83, .0, .0)
					pad_mark = root.transform * stop
		elif seated:
			var explain := speaks * (.35 + emphasis * .65) if near else 0.
			wrist = Vector3(2.17 + .07 * explain, 3.56 / _height + .81 * explain, flank * (.81 + .32 * explain))
			open = .68 + .31 * explain
			pole = Vector3(-.38, -.48, flank * .65)
		elif _pad and not near:
			wrist = root.transform.affine_inverse() * target - Vector3(.13, .27, .0)
			pole = Vector3(-.72, -.92, -.15)
			open = .58
		elif cover:
			wrist = shoulder + Vector3(.71, -2.38, .17 * flank)
			open = .34
		elif coach or place == "locker":
			var length := .91 + .43 * speaks + .29 * emphasis
			if near:
				wrist = neck + Vector3(length, -1.81 + .94 * speaks + .08 * cos(4.5 * t), flank * .68)
				open = .38 + .56 * speaks
			else:
				wrist = shoulder + Vector3(.68, -2.37 + .09 * sin(t + phase), .14 * flank)
		elif place == "belt":
			# As duas mãos abrem o cinturão: primeiro na altura do peito, depois acima da cabeça.
			wrist = neck + Vector3(1.28, -1.02, flank * .98)
			wrist = wrist.lerp(neck + Vector3(.52, 2.66, flank * 1.12), salute)
			pole = Vector3(-.3 + .7 * salute, -1. + .9 * salute, flank)
			open = .12
		elif place == "cage":
			wrist = shoulder + Vector3(.81 if near else .51, -2.29 + .42 * breath, .29 * flank)
			open = .12
		var arm := Motion.solve(shoulder, shoulder, wrist, pole, r.upper_arm, r.forearm, .16, 1.)
		var elbow: Vector3 = arm[0]
		if seated:
			elbow.y = maxf(3.48 / _height, elbow.y)
		wrist = arm[1]
		var bend := (shoulder + wrist) * .5 - elbow
		b.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), shoulder, elbow, bend)
		b.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), elbow, wrist, bend)
		b.pose_hand(s, Vector3(.72, .14, flank), open, .046)
		if _pad and not near:
			_pad.position = wrist + Vector3(.13,.27,.0)
	b.settle(Vector3.INF, root.transform.affine_inverse() * aim)
	var blink := 0. if AppSettings.reduce_motion else 1. - smoothstep(.01, .084, absf(fposmod(t + phase, 3.71) - 1.77))
	var syllable := .48 + .28 * sin(21.4 * age) + .16 * sin(33.1 * age + phase)
	var mouth := speaks * syllable * smoothstep(-.92, -.3, sin(age * 3.7)) + .045
	b.mood(blink, mouth, .14 if guard else 0., .33 if guard else .11, .08, .61 * salute)
	head = root.transform * skull
	if belt != null:
		belt.put(belt.hands(BeltProp.palm(b, 0), BeltProp.palm(b, 1), Vector3.UP, Vector3.RIGHT))
