extends RefCounted
## Modelo imóvel para examinar a ficha no estúdio, com o mesmo corpo da luta 3D na pose de pesagem.
## A única transformação necessária para trocar de vista é a da câmera ou do nó externo.
## A referência importada é lida na cópia local, sem alterar o lutador, o gerador aleatório da
## carreira ou os modelos usados durante a luta.


static func build(w: GameWorld, f: Fighter, parent: Node, side: int = -1) -> Node3D:
	var root := Node3D.new()
	root.name = "Pesagem"
	parent.add_child(root)
	var rig := _studio_rig(w, f)
	if side in [0, 1]:
		rig.corner = UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
		if rig.boxing:
			rig.equip_boxer(f, side == 1)
	var body := Human3D.make(rig, root)
	var locks := HumanLocks.make(rig, root)
	if side in [0, 1]:
		preload("res://scripts/ui/fight2d/faceoff_pose_3d.gd").pose(body, rig, locks, side)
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


## Pesagem: pés afastados na largura do quadril, braços soltos e olhar na câmera.
static func _stand(b: Human3D, r: Rig2D, locks: HumanLocks = null) -> void:
	var hip := Vector3(0.0, (r.thigh_length + r.shin_length) * 0.988 + 0.12, 0.0)
	var up := Vector3(0.035, 1.0, 0.0).normalized()
	var front := (Vector3.RIGHT - up * up.x).normalized()
	var base := Basis(front, up, front.cross(up))
	b.pose_block(Body3D.B_PELVIS, hip, base)
	var neck := hip + up * r.torso_length
	b.pose_block(Body3D.B_CHEST, neck, base)
	var crown := Vector3(0.10, 1.0, 0.0).normalized()
	var ahead := (Vector3.RIGHT - crown * crown.x).normalized()
	var head := neck + crown * (r.neck_length + 0.5)
	b.pose_block(Body3D.B_HEAD, head, Basis(ahead, crown, ahead.cross(crown)))
	if locks != null:
		locks.pose(r, head, ahead, crown, 1.0, neck, hip)
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var joint := hip + base * Vector3(0, 0, side * b.hw)
		var toe := Vector3(1.0, 0.0, side * 0.30).normalized()
		var knee := joint + Vector3(0.05, -1.0, side * 0.07).normalized() * r.thigh_length
		var ankle := knee + Vector3(-0.06, -1.0, side * 0.07).normalized() * r.shin_length
		ankle.y = 0.12
		b.pose_limb(Body3D.side_bone(s, 2), joint, knee, toe)
		b.pose_limb(Body3D.side_bone(s, 3), knee, ankle, toe)
		b.pose_limb(Body3D.side_bone(s, 4), ankle, ankle + toe * 0.55 + Vector3.DOWN * 0.12, Vector3.UP)
		var shoulder := neck + base * b.shoulder_offset(s, 1.0)
		var elbow := shoulder + Vector3(-0.10, -1.0, side * 0.30).normalized() * r.upper_arm
		var wrist := elbow + Vector3(0.26, -1.0, side * 0.04).normalized() * r.forearm
		b.pose_limb(Body3D.side_bone(s, 0), shoulder, elbow, Vector3(1.0, 0.0, side * 0.35))
		b.pose_limb(Body3D.side_bone(s, 1), elbow, wrist, Vector3(1.0, 0.0, side * 0.35))
		b.pose_hand(s, Vector3(0.35, 0.0, side), 0.0 if r.boxing else 0.55)
	b.settle(Vector3.INF, Vector3(40.0, hip.y + r.torso_length + 0.9, 0.0))
	b.mood(0.0, 0.0, 0.0, 0.12, 0.0, 0.0)


static func _studio_rig(w: GameWorld, f: Fighter) -> Rig2D:
	var world := w if w != null else GameWorld.new()
	# Em pose estática, RealPhotos.model_look já mescla os controles
	# editados, as referências locais e o genoma do corpo da ficha.
	var r := Rig2D.from_fighter(world, f, 1.0, true)
	r.height_k = 1.0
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
