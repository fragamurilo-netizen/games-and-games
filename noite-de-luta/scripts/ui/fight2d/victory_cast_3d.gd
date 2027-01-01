extends RefCounted
## A ação usa os pontos do corpo inteiro, inclusive na sombra e na lente.
const M := preload("res://scripts/ui/fight2d/victory_motion.gd")
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")


static func active(st) -> bool:
	return st._ended and st._winner in [0,1] and st._iv == null and st.replay.is_empty() \
		and not st.boxing and not AppSettings.reduce_motion and st._ann >= st.GESTURE_AT \
		and st._ann <= st._victory_end \
		and (st._signature != M.MESH or st._signature_t() < st._climb_start + 3.04) \
		and st._signature in [M.MESH,M.FLIP,M.CROWD,M.THANKS]


## O meio do painel mais próximo substitui o raio fixo da vista lateral.
## Na arena de seis lados a corrida é diagonal para evitar o poste.
static func wall(st, apothem: float) -> Vector3:
	var step := TAU / (24. if st._circle else float(st.cage_sides))
	var a := roundf(PI*.5/step-.001)*step
	return Vector3(sin(a)*float(st._cele_side),0,cos(a))*apothem


static func play(v) -> void:
	var st = v.brain
	if not active(st) or st._signature not in [M.MESH,M.FLIP]:
		return
	var f: Dictionary = v._figs[st._winner]
	var body: Human3D = f.body
	var r: Rig2D = f.rig
	var u := r.height_k
	var t: float = st._signature_t()
	var flip: bool = st._signature == M.FLIP
	var start := Vector3(st._cele_origin,0,0)
	var target := wall(st,v._bowl.apothem)
	var forward := Vector3(-st._cele_side,0,0) if flip else start.direction_to(target)
	var shoulder := body.shoulder_offset(0,u)
	var action := M.somersault(r,t,body.hw,shoulder) if flip else M.climb(r,t,st._climb_start,start.distance_to(target),v.FENCE_H+.47,body.hw,shoulder)
	var w: float = action.mix
	if w <= 0.0:
		return
	var raw := Steady.points(f)
	if raw.size() != P.COUNT:
		return
	var original: PackedVector3Array = action.points
	var p := original.duplicate()
	var pose := Basis(forward,Vector3.UP,forward.cross(Vector3.UP))
	for i in P.COUNT:
		p[i] = start + pose*p[i]
	# Não encurtar os membros ao sair da pose do árbitro.
	if w < 1.0:
		# Fazer a meia-volta pelo mesmo lado com a cintura, as luvas e
		# os ombros. Interpolar os braços em eixos opostos fazia o punho
		# atravessar a fivela no meio da virada.
		var turn := 0.
		if not flip:
			var facing := P.chest_of(raw).x.slide(Vector3.UP).normalized()
			turn = facing.signed_angle_to(forward,Vector3.UP)
			if absf(turn) > 2.4 and turn * st._cele_side < 0.:
				turn += TAU * st._cele_side
		var leaving := Basis(Vector3.UP,w*turn)
		var arriving := Basis(Vector3.UP,(w-1.)*turn) * pose
		p[P.HIP] = raw[P.HIP].lerp(p[P.HIP],w)
		for edge: Array in [[P.HIP,P.NECK],[P.NECK,P.HEAD],[P.NECK,P.SH],[P.NECK,P.SH+1],[P.HIP,P.HP],[P.HIP,P.HP+1],[P.SH,P.EL],[P.SH+1,P.EL+1],[P.EL,P.WR],[P.EL+1,P.WR+1],[P.HP,P.KN],[P.HP+1,P.KN+1],[P.KN,P.AN],[P.KN+1,P.AN+1]]:
			var a: int = edge[0]
			var b: int = edge[1]
			var rest := leaving*(raw[b]-raw[a])
			var next := arriving*(original[b]-original[a])
			p[b] = p[a]+rest.slerp(next,w)
		if not flip:
			var belt := p[P.HIP].lerp(p[P.NECK],.20)
			var torso := P.chest_of(p)
			var room := smoothstep(.0,.16,w)*(1.-smoothstep(.76,1.,w))
			for s in 2:
				var origin := p[P.SH+s]
				var close := Geometry3D.get_closest_point_to_segment(belt,p[P.EL+s],p[P.WR+s])
				var shift := maxf(.0,1.09*u-close.distance_to(belt))*room
				if shift > .0:
					var out := (close-belt).slide(torso.y) + torso.z*(.16 if s==0 else -.16)*u
					var axis := (close-origin).cross(out)
					if axis.length_squared() > .00001:
						var angle := minf(.28,shift/maxf(u,close.distance_to(origin)))
						var open := Basis(axis.normalized(),angle)
						p[P.EL+s] = origin+open*(p[P.EL+s]-origin)
						p[P.WR+s] = origin+open*(p[P.WR+s]-origin)
		# Misturar as pernas osso a osso não preserva a sola. Na virada
		# para a tela os pés apontam em sentidos opostos. Interpolar o
		# rumo no plano da lona e dobrar o joelho até o apoio.
		for s in 2:
			var base := p[P.HP+s]
			var an := P.AN+s
			var toe := P.TO+s
			var foot := p[an]
			foot.y = maxf(foot.y,lerpf(raw[an].y,original[an].y,w))
			var pole := p[P.KN+s]-base
			M._chain(p,P.KN+s,an,base,foot,pole,base.distance_to(p[P.KN+s]),p[P.KN+s].distance_to(p[an]))
			var before := leaving*(raw[toe]-raw[an])
			var after := arriving*(original[toe]-original[an])
			var yaw := lerp_angle(atan2(before.z,before.x),atan2(after.z,after.x),w)
			var drop := maxf(-p[an].y,lerpf(before.y,after.y,w))
			var length := lerpf(before.length(),after.length(),w)
			var span := sqrt(maxf(.0,length*length-drop*drop))
			p[toe] = p[an] + Vector3(span*cos(yaw),drop,span*sin(yaw))
	f.root.transform = Transform3D.IDENTITY
	var hands := Vector3(action.open,action.open,1.)
	v._lay(f,r,{"points":p,"palms":hands},u)
	var chest := P.chest_of(p)
	var eyes := chest*Basis(Vector3.BACK,-float(action.face))
	var head := p[P.HEAD]
	var waist := p[P.HIP].lerp(p[P.NECK],.36)
	var size: Vector3 = body._world[Body3D.B_HEAD].basis.get_scale()
	body.pose_block(Body3D.B_HEAD,head,eyes,size)
	f.settled = [waist,head+eyes.x*24.]
	body.settle(waist,f.settled[1])
	body.bound()
	f.frame_head = head
	f.frame_hip = p[P.HIP]
	f.frame_face = eyes.x
	f.spots = [p,p,v._tick]
	f.occluders = v._blockers(Transform3D.IDENTITY,p,u)
	if v._lens != null:
		f.shutter_pose = p
	if f.has("pool"):
		f.pool.project_pose(p,u,Basis.IDENTITY,Vector3.ZERO)
		f.shadow.modulate.a *= .17
	if f.locks != null:
		f.locks.pose(r,head,eyes.x,eyes.y,u,p[P.NECK],waist)
	if f.has("strap") and r.belt > .05:
		v._pose_belt(f,p[P.HIP]+chest.y*.52*u,chest.x,chest.y,u)


## Corte para o perfil na impulsão. A câmera deixa espaço acima antes de
## o atleta saltar e permanece do lado interno da grade na saudação.
static func lens(v, dt: float, cut: bool) -> void:
	var st = v.brain
	var t: float = st._signature_t()
	var f: Dictionary = v._figs[st._winner]
	var p := Steady.points(f)
	var u := float(f.rig.height_k)
	var side := float(st._cele_side)
	var look := Vector3(p[P.HIP].x,4.35*u,p[P.HIP].z)
	var yaw := -side*.41
	var pitch := .046
	var h := 10.65*u
	var aspect := maxf(.38,v._vp.size.x/float(v._vp.size.y))
	if st._signature == M.FLIP:
		var wide := smoothstep(.08,.76,t)*(1.-smoothstep(M.LAND,M.LAND+.69,t))
		look.x = st._cele_origin+side*u*.48
		look.y += wide*1.05
		h += 2.*wide
		yaw = -side*(.43-.17*wide+.22*smoothstep(1.72,3.26,t))
		pitch -= .09*wide
	elif st._signature == M.MESH:
		var q := t-float(st._climb_start)
		var rise := smoothstep(-.14,.92,q)*(1.-smoothstep(2.18,2.99,q))
		look.y = lerpf(4.25*u, v.FENCE_H-.47, rise)
		look.x += side*(.6-1.12*rise)
		var normal := wall(st,1.)
		var margin := atan2(normal.z,absf(normal.x))
		yaw = -side*lerpf(.43, .76+margin,smoothstep(-1.22,.75,q))
		pitch = .06-.201*rise
		h += 1.02*sin(smoothstep(0.,st._climb_start,t)*PI)
	else:
		look.y += u
		h = 9.8*u
		yaw = -side*.18
	v._cam.fov = 30.
	var d := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var right := Vector3(cos(yaw),0,-sin(yaw))
	var up := d.cross(right)
	var tangent := tan(deg_to_rad(15.))
	var dist := h*.5/tangent
	for i in P.COUNT:
		var edge := p[i]-look
		var room := (.48 if i != P.HEAD else .78)*u
		var span := maxf((absf(edge.dot(right))+room)/aspect,absf(edge.dot(up))+room)
		dist = maxf(dist,edge.dot(d)+1.13*span/tangent)
	var follow := 1. if cut else 1.-exp(-16.*dt)
	v._cam_pos = v._cam_pos.lerp(look+d*dist,follow)
	v._cam_look = v._cam_look.lerp(look,follow)
