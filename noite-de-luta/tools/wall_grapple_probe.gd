extends SceneTree
## godot --headless -s res://tools/wall_grapple_probe.gd
## O lutador começa perto do painel. A posição final é a guarda junto
## à mesma grade, com apoio da mão livre e dos joelhos na descida.
const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
const Loose := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
var failures := 0
var frames := 0
var penetration := 0.0
var below := 0.0
var separation := INF
var knee := INF
var palm := INF


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		if failures < 5:
			push_error(why)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(412)
	AppSettings.music = false
	AppSettings.real_music = false
	AppSettings.sound = false
	AppSettings.reduce_motion = false
	_panels()
	var world := GameWorld.new()
	world.rng.seed = 525
	var a := FighterGenerator.make(world,"M77",71.0,28,false,"BRA")
	var b := FighterGenerator.make(world,"M77",73.0,29,false,"USA")
	for owner in 2:
		await _pair(world,a,b,owner)
	_check(penetration < 0.005,"A dupla atravessou o painel")
	_check(below < 0.005,"Uma junta passou pela lona")
	_check(separation > 0.71,"Sobreposição de cabeças")
	print("Grade · %d quadros · invasão %.4f U · piso %.4f U · cabeças %.3f U · joelho %.3f U · mão %.3f U · %d falhas" % [
		frames,penetration,below,separation,knee,palm,failures])
	quit(1 if failures else 0)


func _pair(w: GameWorld, a: Fighter, b: Fighter, owner: int) -> void:
	var st := FightStage2D.new()
	st.setup(w,a,b)
	st.archive_clip = true
	st.intro = false
	st.walkout = false
	st.time_scale = 1.0
	st.size = Vector2(960,540)
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	view.set_process(false)
	st.set_process(false)
	st._cx = (1.0 if owner==0 else -1.0)*(st.bounds-6.0)
	for i in 2:
		var rig: Rig2D = st.rigs[i]
		rig.px = st._cx+(-2.5 if i==0 else 2.5)
		rig.reset_feet()
	var touch := INF
	var post := INF
	var brace := INF
	for tick in 432:
		if tick==35:
			st.add_beat({"type":"clinch","r":1,"t":2.,"pos":"clinch","side":owner,"top":-1,"dist":1,
				"grip":"grade","control":owner,"g":"","cage":true})
		elif tick==280:
			st.add_beat({"type":"queda","r":1,"t":6.,"pos":"chao","side":owner,"top":owner,"dist":1,
				"td":"duas_pernas" if owner==0 else "single","ok":true,"g":"guarda","cage":true})
		st._process(1./60.)
		view._process(1./60.)
		if tick<90:
			continue
		frames += 1
		var gap := st.bounds+0.5
		var head := Vector3.ZERO
		for i in 2:
			var r: Rig2D = st.rigs[i]
			var j := r.joints(0.,0.,1.)
			for key: String in FightStage2D.PANEL_RADII:
				var x := absf((j[key] as Vector2).x)
				if x+float(j.U)*FightStage2D.PANEL_RADII[key]-gap > penetration+0.001:
					print("2D ",tick," ",key," ",x)
				penetration = maxf(penetration,x+float(j.U)*FightStage2D.PANEL_RADII[key]-gap)
			var points: PackedVector3Array = view._figs[i].spots[0]
			if i==0:
				head = points[Mat.HEAD]
			else:
				separation = minf(separation,head.distance_to(points[Mat.HEAD]))
			for index in points.size():
				var v := points[index]
				_check(v.is_finite(),"Junta inválida")
				if absf(v.x)+Loose.RADIUS[index]*float(j.U)-gap > penetration+0.001:
					print("3D ",tick," ",index," ",v)
				penetration = maxf(penetration,absf(v.x)+Loose.RADIUS[index]*float(j.U)-gap)
				below = maxf(below,-v.y)
			if tick<280 and i!=owner:
				var shoulder := points[Mat.NECK].lerp(points[Mat.HIP],0.33)
				touch = minf(touch,gap-absf(shoulder.x)-0.66*float(j.U))
			if tick in range(336,359) and i==owner:
				post = minf(post,minf(points[Mat.WR].y,points[Mat.WR+1].y))
				brace = minf(brace,minf(points[Mat.KN].y,points[Mat.KN+1].y))
	knee = minf(knee,brace)
	palm = minf(palm,post)
	print("Lado %d · distância à tela %.3f U · joelho %.3f U · palma %.3f U" % [owner,touch,brace,post])
	_check(touch < 0.17,"O tronco não chegou à grade")
	_check(brace < 0.32 and post < 0.36,"Faltou apoio na descida")
	view.queue_free()
	await process_frame


## Nas outras geometrias de arena os dois montantes laterais podem
## formar uma quina. Conferir todos os planos, inclusive o posterior.
func _panels() -> void:
	var minimum := INF
	var mat := Mat.new()
	mat._top = 0
	mat._g = "guarda"
	for i in 2:
		mat._build[i].shoulder = [Vector3(0,-0.20,0.68),Vector3(0,-0.20,-0.68)]
	for sides: int in [6,8,10,24]:
		for edge: int in [-1,1]:
			mat._at = Vector3(15.0*edge,0.0,0.0)
			mat._yaw = 0.0 if edge==1 else PI
			for frame in 21:
				var nudge := [[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO],[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO]]
				var work := mat._contest(nudge,"ponte",frame/20.0,{"partial":true})
				var bodies := mat._place(Mat.Positions.V.guarda[1],nudge)
				mat._exchange(bodies,"ponte",work)
				for i in 2:
					mat.shown[i] = mat._bones(i,bodies[i],{})
				var bottom: PackedVector3Array = mat.shown[1]
				var top: PackedVector3Array = mat.shown[0]
				var offset := bottom[Mat.HEAD]-top[Mat.HEAD]
				mat._guard_shell(bodies,1.0)
				mat._fit_panels(15.5,sides)
				_check(offset.distance_to(bottom[Mat.HEAD]-top[Mat.HEAD])<0.001,"A grade soltou a pegada")
				for s in 2:
					var close := Geometry3D.get_closest_points_between_segments(bottom[Mat.KN+s],bottom[Mat.AN+s],top[Mat.HIP],top[Mat.NECK])
					minimum = minf(minimum,close[0].distance_to(close[1]))
					_check(absf(bottom[Mat.AN+s].distance_to(bottom[Mat.KN+s])-mat._build[1].leg[1])<0.001,"A canela esticou")
				for k in sides:
					var normal := Vector3(sin(TAU*k/sides),0,cos(TAU*k/sides))
					for points: PackedVector3Array in mat.shown:
						for j in points.size():
							_check(normal.dot(points[j])+Loose.RADIUS[j]<=15.501,"Apoio fora da arena")
	_check(minimum>=0.74,"Panturrilha dentro da lombar")
	print("Painéis de 6, 8, 10 e 24 lados · mínimo canela/eixo do tronco %.3f U" % minimum)
