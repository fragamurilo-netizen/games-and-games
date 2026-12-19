extends RefCounted
## Modelo imóvel para examinar a ficha no estúdio. A única transformação
## necessária para trocar de vista é a da câmera ou do nó externo.
## A referência importada é lida na cópia local, sem alterar o lutador,
## o gerador aleatório da carreira ou os modelos usados durante a luta.
const Details := preload("res://scripts/ui/fight2d/athlete_detail_3d.gd")


static func build(w: GameWorld, f: Fighter, parent: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "Pesagem"
	parent.add_child(root)
	var rig := _studio_rig(w,f)
	var body := Body3D.build(rig,root,true)
	preload("res://scripts/ui/fight2d/arena_effects_3d.gd").dress(body,rig)
	var detail := Details.new()
	var head: Vector3 = body.rest_pos[Body3D.B_HEAD]
	var foot: Vector3 = body.rest_pos[Body3D.side_bone(0,Body3D.P_FOOT)]
	var size := AthleteAnatomy.cranial_scale(rig.face)
	body.pose_block(Body3D.B_HEAD,head,Basis.IDENTITY,Vector3.ONE*size)
	var face := StandardMaterial3D.new()
	face.vertex_color_use_as_albedo = true
	face.cull_mode = BaseMaterial3D.CULL_DISABLED
	face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mitts := ShaderMaterial.new()
	mitts.shader = preload("res://scripts/ui/fight2d/knuckles.gdshader")
	var mask := Node3D.new()
	root.add_child(mask)
	mask.position = head
	mask.scale = Vector3.ONE*size
	var mouth := clampf(float(rig.face.get("mouth_y",0.575))*0.494,0.266,0.314)
	_part(mask,detail.mouth(rig),face,Vector3(0.433,-mouth,0))
	var spread := clampf(float(rig.face.get("eye_dx",0.434))*0.355,0.137,0.176)*body.skull
	for side: float in [-1.0,1.0]:
		var look := Vector3(1,0,side*0.34).normalized()
		var axis := Basis(look,Vector3.UP,look.cross(Vector3.UP))
		var eye := Vector3(0.36,body.eyes-0.005,side*spread)
		_part(mask,detail.eye(rig,side),face,eye,axis)
		_part(mask,detail.brow(rig,side),face,eye+Vector3.UP*0.047+look*0.043,axis)
		_arm(root,rig,body,detail,mitts,side)
	_hair(mask,rig,detail,face)
	# A altura normalizada permite manter uma só câmera para todas as divisões.
	root.scale = Vector3.ONE*(7.65/(head.y+0.51*size-foot.y))
	root.position.y = -3.79-foot.y*root.scale.y
	root.set_meta("eye_height",root.position.y+(head.y+body.eyes*size)*root.scale.y)
	return root


static func _studio_rig(w: GameWorld, f: Fighter) -> Rig2D:
	var world := w if w != null else GameWorld.new()
	# Em pose estática, RealPhotos.model_look já mescla os controles
	# editados, as referências locais e o genoma do corpo da ficha.
	var r := Rig2D.from_fighter(world,f,1.0,true)
	r.height_k = 1.0
	return r


static func _part(parent: Node, mesh: Mesh, material: Material, offset: Vector3, axes: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = Transform3D(axes,offset)
	parent.add_child(node)
	return node


static func _arm(root: Node3D,r: Rig2D,b: Body3D,detail: Details,mat: Material,side: float) -> void:
	var s := 0 if side > 0 else 1
	var upper := Body3D.side_bone(s,Body3D.P_UARM)
	var fore := Body3D.side_bone(s,Body3D.P_FARM)
	var shoulder: Vector3 = b.rest_pos[upper]
	var elbow := shoulder+Vector3(-0.057,-1,0.228*side).normalized()*r.upper_arm
	var wrist := elbow+Vector3(0.137,-1,0.017*side).normalized()*r.forearm
	b.pose_limb(upper,shoulder,elbow,Vector3.RIGHT)
	b.pose_limb(fore,elbow,wrist,Vector3.RIGHT)
	var forward := Vector3(0.544,0.0,side).normalized()
	var hand := Basis(forward,Vector3.DOWN,forward.cross(Vector3.DOWN))
	var glove := _part(root,detail.mitt(r,side),mat,wrist,hand)
	glove.scale = Vector3.ONE*r.hand_size
	var wrap := CylinderMesh.new()
	wrap.top_radius = 0.157
	wrap.bottom_radius = 0.161
	wrap.height = 0.161
	var band := StandardMaterial3D.new()
	band.albedo_color = r.trim
	_part(root,wrap,band,wrist+Vector3.UP*0.049,hand)


static func _hair(mask: Node3D,r: Rig2D,detail: Details,mat: Material) -> void:
	if r.bald or r.hair_shape.is_empty():
		return
	var bun := int(r.hair_shape.bun)
	var back := float(r.hair_shape.back)
	if bun == HairShape.BUN_TAIL:
		var tail := _part(mask,detail.tail(r),mat,Vector3(-0.404,0.166,0))
		tail.scale.y = clampf(0.727+0.571*back,0.786,1.268)
		return
	var hair := StandardMaterial3D.new()
	hair.albedo_color = r.hair
	hair.roughness = 0.8
	match bun:
		HairShape.BUN_TOP:
			_part(mask,SphereMesh.new(),hair,Vector3(-0.205,0.549,0)).scale = Vector3.ONE*(0.54 if r.hair_shape.curly else 0.343)
		HairShape.BUN_LOW:
			_part(mask,SphereMesh.new(),hair,Vector3(-0.517,-0.108,0)).scale = Vector3.ONE*0.34
		HairShape.BUN_PUFFS:
			for side: float in [-1.0,1.0]:
				_part(mask,SphereMesh.new(),hair,Vector3(-0.05,0.486,side*0.34)).scale = Vector3.ONE*0.46
		_:
			if back > 0.24:
				var radius := float(r.hair_shape.side)
				_part(mask,SphereMesh.new(),hair,Vector3(-0.29-radius*0.5,-0.18-back*0.29,0)).scale = Vector3(0.37+radius,0.778+back*0.78,0.696+1.07*radius)


## Ângulo horizontal em radianos. A câmera pode visitar frente, 3/4 e
## perfil sem reconstruir o modelo. Em retrato, preserve a largura mínima.
static func frame(cam: Camera3D, model: Node3D, angle: float = 0.0, close: bool = false) -> void:
	var view := cam.get_viewport().get_visible_rect().size
	var aspect := view.x/maxf(view.y,1.0)
	var target := Vector3.UP*(float(model.get_meta("eye_height"))-0.14) if close else Vector3.UP*0.139
	var height := maxf(2.058,1.68/aspect) if close else maxf(8.63,3.02/aspect)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 21.0
	cam.current = true
	var axis := Vector3(cos(angle),0,sin(angle))
	cam.look_at_from_position(target+axis*(height*0.5/tan(deg_to_rad(cam.fov)*0.5)),target)
