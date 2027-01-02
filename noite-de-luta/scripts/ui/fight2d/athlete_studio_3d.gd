extends RefCounted
## Modelo imóvel para examinar a ficha no estúdio, com o mesmo corpo da luta 3D na pose de pesagem.
## A única transformação necessária para trocar de vista é a da câmera ou do nó externo.
## A referência importada é lida na cópia local, sem alterar o lutador, o gerador aleatório da
## carreira ou os modelos usados durante a luta.


## `seen`: o boneco que já está em cena na luta. O busto da tela de confronto sai dele, com o mesmo cabelo e a mesma pele.
static func build(w: GameWorld, f: Fighter, parent: Node, side: int = -1, gaze := 0., seen: Rig2D = null) -> Node3D:
	var root := Node3D.new()
	root.name = "Pesagem"
	parent.add_child(root)
	var rig := _studio_rig(w, f, side) if seen == null else _twin(seen)
	var body := Human3D.make(rig, root)
	var locks := HumanLocks.make(rig, root)
	if side in [0, 1]:
		preload("res://scripts/ui/fight2d/faceoff_pose_3d.gd").pose(body, rig, locks, side, gaze)
	else:
		_stand(body, rig, locks)
	var head: Vector3 = body.at(Body3D.B_HEAD, body.rest_pos[Body3D.B_HEAD])
	var eye: Vector3 = body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE])
	# Guias do editor na pose final. O enquadramento, a altura e o giro
	# podem mudar sem impor coordenadas fixas a atletas de outro porte.
	root.set_meta("face_pins",_surface_pins(body))
	var joints := []
	for bone in 13:
		joints.append(body.at(bone,body.rest_pos[bone]))
	var hip: Vector3 = joints[Body3D.B_PELVIS]
	var neck: Vector3 = joints[Body3D.B_CHEST]
	root.set_meta("body_pins",[joints[3],neck.lerp(hip,0.26)+Vector3(0.39,0,-0.235),
		joints[3].lerp(joints[4],0.66),neck.lerp(hip,0.74)+Vector3(0.27,0,-0.27),
		joints[5].lerp(joints[6],0.59),joints[11].lerp(joints[12],0.4)])
	# A altura normalizada permite manter uma só câmera para todas as divisões.
	var top := head.y + 1.02
	root.scale = Vector3.ONE * (7.65 / maxf(1.0, top))
	root.position.y = -3.79
	root.set_meta("eye_height", root.position.y + eye.y * root.scale.y)
	root.set_meta("body", body)
	var hair := 0.0 if rig.bald or rig.hair_shape.is_empty() else float(rig.hair_shape.get("top", 0.1))
	# A junta da cabeça fica na linha dos olhos. O coque ocupa mais
	# espaço acima dela que o corte normal, inclusive de perfil.
	var crown := 0.53 + 0.45 * hair
	if not rig.bald:
		match int(rig.hair_shape.get("bun", HairShape.BUN_NONE)):
			HairShape.BUN_TOP: crown = maxf(crown, 0.92 if rig.hair_shape.curly else 0.78)
			HairShape.BUN_PUFFS: crown = maxf(crown, 0.76)
	root.set_meta("hair_height", root.position.y + (head.y + crown) * root.scale.y)
	return root


## Procurar cada guia uma vez no molde neutro, em decímetros. Na
## comparação, usar o mesmo vértice já deformado pela ficha em edição.
static var _vertices := PackedInt32Array()


static func _surface_pins(b: Human3D) -> Array:
	if _vertices.is_empty():
		var d := HumanData.get_one()
		for landmark: Vector3 in [Vector3(0.77,7.73,0.51),Vector3(1.29,7.27,-0.316),
				Vector3(1.01,7.02,0.48), Vector3(1.58,6.94,0.0),
				Vector3(1.28,6.605,0.055),Vector3(0.83,6.41,-0.40)]:
			var nearest := 0
			var dist := INF
			for k in d.pos.size():
				var delta := d.pos[k].distance_squared_to(landmark)
				if delta < dist:
					dist = delta
					nearest = k
			_vertices.append(nearest)
	var pins := []
	for id in _vertices:
		pins.append(b.at(Body3D.B_HEAD,b.shape_pos[id]))
	return pins


## Quanto o ombro desce em relação ao molde na pose em pé, em raios da cabeça. O molde está com os braços
## abertos, e abrir o braço levanta a clavícula: de braço solto o deltoide fica abaixo da linha do trapézio.
const SHRUG := -.05


## Pesagem. Uma perna suporta mais peso e a outra relaxa. Resolver a
## altura da pelve depois dos pés evita esticar a canela no lado alto.
static func _stand(b: Human3D, r: Rig2D, locks: HumanLocks = null) -> float:
	var phase := float(r.manner.phase)
	var lead := -1.0 if r.southpaw else 1.0
	# Alguns descansam sobre a perna de trás. A perna livre avança e o
	# ombro do lado carregado desce para equilibrar a crista do quadril.
	var support := lead * (-1.0 if cos(phase) < -.22 else 1.0) * (.78 + .22 * sin(phase))
	var stance := .135 + .070 * cos(phase * 1.37) + .058 * r.belly + .05 * (r.leg_k - 1.)
	var pelvis := Basis(Vector3.RIGHT, -.052 * support)
	var hip := Vector3(.016, INF, .165 * support)
	var feet: Array[Vector3] = []
	var axes: Array[Vector3] = []
	var shank := b.shank(0)
	var length := r.thigh_length + shank
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var foot := Body3D.side_bone(s, Body3D.P_FOOT)
		var step := .22 + .09 * sin(phase * 1.89)
		var heel := Vector3(-.045 - step * side * support, 0., side * (b.hw + stance))
		var toe := Vector3(1.,0.,side * (.23 + .11 * cos(phase + s) - .086 * side * support)).normalized()
		b.pose_limb(foot,heel,heel + toe * float(b.rest_len[foot]),Vector3.UP)
		var joint: Vector3 = b.joint_pos[("l-" if s == 0 else "r-") + "ankle"]
		var ankle := b.at(foot,joint)
		var socket := pelvis.z * side * b.hw
		var offset := Vector2(hip.x + socket.x - ankle.x, hip.z + socket.z - ankle.z)
		hip.y = minf(hip.y, ankle.y - socket.y + sqrt(maxf(.01,length*length - offset.length_squared())) - .007)
		feet.append(ankle)
		axes.append(toe)
	b.pose_block(Body3D.B_PELVIS, hip, pelvis)
	var turn := -.096 * support + .047 * sin(phase * 2.13)
	var chest := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, .064*support) * Basis(Vector3.BACK, -.017)
	var neck := hip + Vector3(.011,1.,-.050*support).normalized() * r.torso_length
	b.pose_block(Body3D.B_CHEST, neck, chest)
	# Eles posam de queixo baixo. Elas, de cabeça reta: olhando por baixo da testa todo rosto parecia bravo.
	var crown := Vector3((.062 + .033 * cos(phase)) * (.0 if r.outfit == "ring" else .30 if r.fem else 1.), 1., -.031*support).normalized()
	var ahead := (Vector3.RIGHT - crown * crown.x).normalized()
	var rest: Vector3 = b.rest_pos[Body3D.B_HEAD] - b.rest_pos[Body3D.B_CHEST]
	var head := neck + Human3D.Cervical.studio_offset(rest,r.neck_length,chest,Basis(ahead, crown, ahead.cross(crown)))
	b.pose_block(Body3D.B_HEAD, head, Basis(ahead, crown, ahead.cross(crown)))
	if locks != null:
		locks.pose(r, head, ahead, crown, 1.0, neck, hip)
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var origin := hip + pelvis.z * side * b.hw
		var span := feet[s] - origin
		var axis := span.normalized()
		var normal := (axes[s] - axis * axis.dot(axes[s])).normalized()
		var k := (span.length_squared() + r.thigh_length*r.thigh_length - shank*shank) / (2. * span.length())
		var knee := origin + axis*k + normal*sqrt(maxf(0.,r.thigh_length*r.thigh_length-k*k))
		b.pose_limb(Body3D.side_bone(s,2),origin,knee,axes[s])
		b.pose_limb(Body3D.side_bone(s,3),knee,feet[s],axes[s])
		var shoulder := neck + chest * (b.shoulder_offset(s,1.) + Vector3.UP * SHRUG)
		var ease := .5 + .5 * sin(phase + side * 1.6)
		# A luva precisa passar pelo quadril, inclusive do lado em que o
		# peso deslocou a bacia. Resolver o ângulo sem esticar os ossos.
		var room := .096 * r.hips if r.fem else .0
		var clearance := clampf(.125 + .088 * r.belly + .070 * ease + .09 * (r.leg_k - 1.) + room,.12,.34)
		var elbow := shoulder + Vector3(-.065 - .103*ease,-1.,side*clearance).normalized() * r.upper_arm
		var edge := b.hw + .42 * r.leg_k + .235 + room + .066 * r.belly + side * hip.z
		var outward := clampf((edge - side * elbow.z) / r.forearm, .036 - .025 * ease, .33)
		var arm := Vector3(.207 + .24 * ease, -1., 0.).normalized() * sqrt(1. - outward * outward)
		arm.z = side * outward
		var wrist := elbow + arm * r.forearm
		var bend := Vector3(1.,0.,side*.15)
		b.pose_limb(Body3D.side_bone(s,0),shoulder,elbow,bend)
		b.pose_limb(Body3D.side_bone(s,1),elbow,wrist,bend)
		b.pose_hand(s, Vector3(.35 + .52*ease,0.,side),0.0 if r.boxing else .19 + .12*ease, .064 * ease)
	b.settle(Vector3.INF, Vector3(40.0, hip.y + r.torso_length + 0.9, 0.0))
	# A sombra do queixo desenhada na pele é a do refletor do teto. No estúdio a luz já faz a dela.
	b.surface.set_shader_parameter("ceiling_lit", .22)
	# Posando, a atleta olha para a lente de rosto solto; neles a testa pesa um pouco.
	var set_face := .45 if r.fem else 1.
	if r.outfit == "ring":
		b.mood(0., 0., 0., 0., 0., .34)
		return head.y
	b.mood(0.0, 0.0, 0.0, (.14 + .10 * sin(phase)) * set_face, (.08 + .04 * cos(phase)) * set_face, .07 * maxf(cos(phase),0.0) + (.05 if r.fem else 0.))
	return head.y


static func _twin(seen: Rig2D) -> Rig2D:
	var r: Rig2D = dict_to_inst(inst_to_dict(seen))
	r.height_k = 1.0
	return r


static func _studio_rig(w: GameWorld, f: Fighter, side: int = -1) -> Rig2D:
	var world := w if w != null else GameWorld.new()
	# Em pose estática, RealPhotos.model_look já mescla os controles
	# editados, as referências locais e o genoma do corpo da ficha.
	var r := Rig2D.from_fighter(world, f, 1.0, true)
	r.height_k = 1.0
	# Na pesagem, guarda e encarada, a fita segue o mesmo canto da luta.
	if side in [0, 1]:
		r.corner = UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
		if r.boxing:
			r.equip_boxer(f, side == 1)
	return r


static func frame(cam: Camera3D, model: Node3D, angle: float = 0.0, close: bool = false, card := false) -> void:
	var view := cam.get_viewport().get_visible_rect().size
	var aspect := view.x/maxf(view.y,1.0)
	var target := Vector3.UP*(float(model.get_meta("eye_height"))-0.22) if close else Vector3.UP*0.139
	var height := maxf(1.72,1.56/aspect) if close else maxf(8.245,3.02/aspect)
	if card:
		height = maxf(4.76, 3.15 / aspect)
		target.y = float(model.get_meta("hair_height")) + 0.22 - height * 0.5
	# Abre o plano somente quando o coque ou os cachos alcançam o limite
	# superior. Mantém o enquadramento inferior das clavículas ou pés.
	var margin := .115 if close else .093
	var extra := maxf(0.,float(model.get_meta("hair_height",0.))+margin-target.y-height*.5)
	target.y += extra*.5
	height += extra
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	# Lente mais longa em corpo inteiro para não mostrar o rosto de baixo.
	cam.fov = 16.0 if close else 9.5
	cam.current = true
	var axis := Vector3(cos(angle),0,sin(angle))
	cam.look_at_from_position(target+axis*(height*0.5/tan(deg_to_rad(cam.fov)*0.5)),target)


## Sombra da luz principal no próprio atleta. A câmera de retrato usa
## lente longa, por isso a distância de corte acompanha a lente e o alvo.
static func key_light(light: DirectionalLight3D, level: int, distance: float) -> void:
	light.light_angular_distance = 3.8
	if level < preload("res://scripts/ui/fight2d/fight_quality.gd").HIGH:
		return
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = distance + 3.
	light.shadow_normal_bias = .84
	light.shadow_bias = .026
	light.shadow_opacity = .44
	light.shadow_blur = 1.55


## A câmera carrega os painéis do estúdio ao girar. A luz de recorte
## contorna o ombro distante e a segunda fonte mantém luz nos olhos.
## Guarda e seleção de lutadores mantêm as cores próprias de cada canto.
static func lighting(view: SubViewport, cam: Camera3D) -> Node3D:
	const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
	var level := Quality.current()
	view.msaa_3d = Quality.MSAA[maxi(level, Quality.BALANCED)]
	var env := ArenaLight.environment(level, Color("#8FB4E8"), Color("#C8CCD2"))
	env.background_color = Color("#1B202A")
	env.adjustment_contrast = 1.06
	# A pele do retrato ao lado tem um sexto a menos de cor: no estúdio o refletor é branco, não o dourado da arena.
	env.adjustment_saturation = .87
	env.ambient_light_energy = .30
	env.tonemap_exposure = 1.13
	ArenaRender.environment(env,level,false)
	env.glow_enabled = false
	if env.ssao_enabled:
		# Alcance curto para o queixo e as axilas. Na prévia não há
		# chão nem o segundo lutador a projetar sombras no primeiro.
		env.ssao_radius = .64
		env.ssao_intensity = 1.42
		env.ssil_enabled = false
	cam.environment = env
	var lamps := Node3D.new()
	view.add_child(lamps)
	for panel: Array in [[Vector3(2.95,2.62,2.45),"FFF1E7",1.46,.95],
			[Vector3(3.6,.18,-2.8),"E2E6F2",.62,.19],
			[Vector3(-2.85,1.05,-2.5),"A8CEFF",1.44,1.16]]:
		var light := DirectionalLight3D.new()
		lamps.add_child(light)
		light.light_energy = panel[2]
		light.light_color = Color(panel[1])
		light.light_specular = panel[3]
		light.look_at_from_position(panel[0],Vector3.ZERO)
		if lamps.get_child_count() == 1:
			key_light(light,level,54.)
	return lamps
