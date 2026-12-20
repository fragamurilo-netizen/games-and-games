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
	var material := preload("res://scripts/ui/fight2d/arena_effects_3d.gd").dress(body,rig)
	# Um só quadro imóvel. Os poros e fios não dependem do nível da arena.
	material.set_shader_parameter("spare",false)
	var detail := Details.new()
	detail.studio = true
	var head: Vector3 = body.rest_pos[Body3D.B_HEAD]
	var foot: Vector3 = body.rest_pos[Body3D.side_bone(0,Body3D.P_FOOT)]
	# A mandíbula mantém a distância à clavícula do desenho frontal.
	# Rostos mais compridos reservam um pouco mais de altura ao crânio.
	var size := AthleteAnatomy.cranial_scale(rig.face)*1.037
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
	_part(mask,detail.mouth(rig),face,Vector3(0.44,-mouth,0))
	var spread := clampf(float(rig.face.get("eye_dx",0.434))*0.355,0.137,0.176)*body.skull
	for side: float in [-1.0,1.0]:
		var look := Vector3(1,0,side*0.415).normalized()
		var axis := Basis(look,Vector3.UP,look.cross(Vector3.UP))
		var eye := Vector3(0.352,body.eyes-0.005,side*spread)
		_part(mask,detail.eye(rig,side),face,eye,axis)
		_part(mask,detail.brow(rig,side),face,eye+Vector3.UP*0.049+look*0.041,axis)
		_arm(root,rig,body,detail,mitts,side)
		_plant(body,side)
	_hair(mask,rig,detail,face,body.skull)
	# A altura normalizada permite manter uma só câmera para todas as divisões.
	root.scale = Vector3.ONE*(7.65/(head.y+0.51*size-foot.y))
	root.position.y = -3.79-foot.y*root.scale.y
	root.set_meta("eye_height",root.position.y+(head.y+body.eyes*size)*root.scale.y)
	var crown := .51
	for child: MeshInstance3D in mask.get_children():
		var bounds := child.transform * child.get_aabb()
		crown = maxf(crown,bounds.end.y)
	root.set_meta("hair_height",root.position.y+(head.y+crown*size)*root.scale.y)
	return root


## Apoio de pesagem com as duas plantas separadas. Mantém os joelhos
## na direção dos pés e conserva o comprimento original dos dois ossos.
static func _plant(b: Body3D, side: float) -> void:
	var s := 0 if side>0. else 1
	var thigh := Body3D.side_bone(s,Body3D.P_THIGH)
	var shin := Body3D.side_bone(s,Body3D.P_SHIN)
	var foot := Body3D.side_bone(s,Body3D.P_FOOT)
	var hip: Vector3 = b.rest_pos[thigh]
	var axis := Vector3(1.,0.,side*.241).normalized()
	var knee := hip+Vector3(.052,-1.,side*.083).normalized()*float(b.rest_len[thigh])
	var ankle := knee+Vector3(-.062,-1.,side*.139).normalized()*float(b.rest_len[shin])
	b.pose_limb(thigh,hip,knee,axis,1.052)
	b.pose_limb(shin,knee,ankle,axis,1.038)
	b.pose_limb(foot,ankle,ankle+axis*float(b.rest_len[foot]),Vector3.UP)


static func _studio_rig(w: GameWorld, f: Fighter) -> Rig2D:
	var world := w if w != null else GameWorld.new()
	# Em pose estática, RealPhotos.model_look já mescla os controles
	# editados, as referências locais e o genoma do corpo da ficha.
	var r := Rig2D.from_fighter(world,f,1.0,true)
	r.height_k = 1.0
	# A largura da ficha inclui o volume lateral do deltoide, pouco
	# projetado na pose de guarda em que a malha de luta foi calibrada.
	r.chest_k *= 1.027 if r.fem else 1.049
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
	var elbow := shoulder+Vector3(-0.057,-1,0.259*side).normalized()*r.upper_arm
	var wrist := elbow+Vector3(0.153,-1,0.049*side).normalized()*r.forearm
	var tone := b.build_shape.cut
	b.pose_limb(upper,shoulder,elbow,Vector3.RIGHT,1.041+tone*.069)
	b.pose_limb(fore,elbow,wrist,Vector3.RIGHT,1.026+tone*.041)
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


static func _hair(mask: Node3D,r: Rig2D,detail: Details,mat: Material,skull: float) -> void:
	if r.bald or r.hair_shape.is_empty():
		return
	var hs := r.hair_shape
	var bun := int(hs.bun)
	var back := float(hs.back)
	var rows := int(hs.get("rows",0))
	var plaits: bool = rows>0 or (bool(hs.strands) and not bool(hs.curly) and r._hair_style.get("bk","")!="dreads")
	if plaits:
		_part(mask,_braids(r,detail,skull,rows),mat,Vector3.ZERO)
	# As mesmas mechas da luta, já na posição de descanso. Na ficha
	# a cabeça pode girar com a câmera sem precisar recalcular a física.
	match bun:
		HairShape.BUN_TAIL:
			var tail := _part(mask,detail.tail(r),mat,Vector3(-0.404,0.166,0))
			tail.scale.y = clampf(0.727+0.571*back,0.786,1.268)
		HairShape.BUN_TOP:
			_part(mask,detail.knot(r),mat,Vector3(-.18,.62 if hs.curly else .562,0)).scale = Vector3.ONE*(.301 if hs.curly else .19)
		HairShape.BUN_LOW:
			_part(mask,detail.knot(r),mat,Vector3(-.489,-.105,0)).scale = Vector3.ONE*.192
		HairShape.BUN_PUFFS:
			var puff := detail.knot(r)
			for side: float in [-1.0,1.0]:
				_part(mask,puff,mat,Vector3(-.061,.467,side*.31)).scale = Vector3.ONE*.254
		_:
			if back > .24 and not plaits:
				_part(mask,detail.nape(r),mat,Vector3.ZERO)


## A trança começa rente à testa e acompanha o arco do crânio. Na nuca
## os comprimentos do catálogo separam as pontas por cima do trapézio.
static func _braids(r: Rig2D,detail: Details,skull: float,rows: int) -> ArrayMesh:
	var hs := r.hair_shape
	var seed_ := int(r.face.get("hair_seed",0))
	var count := rows if rows>0 else int(hs.get("locks",0))
	count = clampi(count if count>0 else 9+posmod(seed_,3),1,14)
	var pair := count<=2
	var thread := r.hair
	var twine := int(hs.get("twine",0))
	if twine>0:
		thread = thread.lerp(Color(String(r._hair_style.get("tone","#D6A86A"))),.23 if twine==1 else .38)
	var radius := minf(.055,.352/count)
	var tied := int(hs.bun)!=HairShape.BUN_NONE
	var high := int(hs.bun)==HairShape.BUN_TOP
	var length := clampf(float(hs.back),0.,1.45)
	var down := length>.2 and not tied
	var end_angle := 1.91 if high else (2.79 if int(hs.bun)==HairShape.BUN_TAIL else 3.39)
	var arc_steps := 47 if pair else 64
	var fall_steps := (34 if pair else 49) if down else 0
	var top := .518 + minf(.1,float(hs.top)*.63)
	for lane in count:
		var u := 2.*lane/(count-1)-1. if count>1 else 0.
		var phase := float(posmod(seed_,91))*.3+lane*2.4
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i in arc_steps+1:
			var v := float(i)/arc_steps
			var a := lerpf(.527-.065*absf(u),end_angle,v)
			var lat := u*(.417 if pair else .857)
			if pair:
				lat += .207*u*smoothstep(.21,1.,v)
			lat += sin(PI*v)*(.022*sin(phase+4.*v)+float(hs.get("sweep",0.))*.21)
			if bool(hs.get("weave",false)):
				lat += .05*sin(21.*v)
			if tied:
				lat *= 1.-smoothstep(.31,1.,v)
			var h := sqrt(1.-lat*lat)
			var x := cos(a)*h
			var y := sin(a)*h
			var pos := Vector3(-.035+.479*signf(x)*pow(absf(x),.89),top*signf(y)*pow(absf(y),.90),.399*skull*lat)
			var root := smoothstep(.0,.182,v)
			pos *= .831+.169*root
			path.append(pos)
			var width := radius*(.13+.87*smoothstep(.0,.204,v))
			widths.append(width if down else width*(1.-.95*smoothstep(.81,1.,v)))
		var base := path[-1]
		for j in range(1,fall_steps+1):
			var v := float(j)/fall_steps
			var fall := (.092+.724*length)*(.977+.094*sin(phase)-.087*u*u)
			var z := lerpf(base.z,u*(.373 if pair else .451),smoothstep(0.,.93,v))
			z += .029*v*sin(phase+7.*v)+.037*u*sin(PI*v)
			var x := lerpf(base.x,-.472+.102*u*u,smoothstep(.0,.78,v))+.043*v*cos(phase+5.*v)
			path.append(Vector3(x,base.y-fall*v,z))
			widths.append(radius*(1.-.189*v)*(1.-.949*smoothstep(.85,1.,v)))
		_weave(detail,path,widths,r.hair,thread,phase,radius)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,detail._surface(Vector3.UP))
	return mesh


## Três mechas passam alternadamente por cima e por baixo. A fase usa
## comprimento de arco para manter o passo também nas curvas fechadas.
static func _weave(detail: Details,path: PackedVector3Array,widths: PackedFloat32Array,hair: Color,thread: Color,phase: float,radius: float) -> void:
	for strand in 3:
		var tint := thread if strand==1 else hair
		var cord := PackedVector3Array()
		var sizes := []
		var shades := []
		var a := phase+TAU*strand/3.
		for j in path.size():
			var tangent := (path[mini(path.size()-1,j+1)]-path[maxi(0,j-1)]).normalized()
			var out := tangent.cross(Vector3.BACK).normalized()
			var across := out.cross(tangent).normalized()
			if j>0:
				a += path[j].distance_to(path[j-1])*minf(50.,1.65/radius)
			var over := cos(2.*a)
			cord.append(path[j]+widths[j]*(across*.595*sin(a)+out*.365*over))
			sizes.append(Vector2.ONE*widths[j]*.572)
			var glint := smoothstep(-.22,.92,absf(over))*(.77+.23*sin(.416*a+phase))
			shades.append(tint.darkened(.19-.14*over).lightened(.014+(.092+.022*over)*glint))
		detail._tube(cord,sizes,shades,5)


## Ângulo horizontal em radianos. A câmera pode visitar frente, 3/4 e
## perfil sem reconstruir o modelo. Em retrato, preserve a largura mínima.
static func frame(cam: Camera3D, model: Node3D, angle: float = 0.0, close: bool = false) -> void:
	var view := cam.get_viewport().get_visible_rect().size
	var aspect := view.x/maxf(view.y,1.0)
	var target := Vector3.UP*(float(model.get_meta("eye_height"))-0.14) if close else Vector3.UP*0.139
	var height := maxf(1.816,1.56/aspect) if close else maxf(8.245,3.02/aspect)
	# Abre o plano somente quando o coque ou os cachos alcançam o limite
	# superior. Mantém o enquadramento inferior das clavículas ou pés.
	var margin := .058 if close else .093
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
