extends Node3D
## Instalações do evento fora da área de jogo. A câmera de trilho olha
## para o lance real e as arquibancadas de fundo liberam a lente de TV.
var back_wall: Node3D
var clear_z := 0.0
var rail: Node3D
var axis := 0
var reach := 1.0
var centre := Vector3.ZERO
var _speed := 0.0


static func field(w: Node3D, sx: float, sz: float, rows: int) -> void:
	if not Sport.draw_anim:
		return
	var site := new()
	w.add_child(site)
	site._back(sx,sz,rows, true)
	var b := Build.new()
	# Área da imprensa em ambos os fundos, sem ninguém dentro da área técnica.
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var p := Vector3(side*sx*0.55,0,end*(sz-3.6))
			var seats := Props.photo_row(b,p-Vector3.RIGHT*2.25,p+Vector3.RIGHT*2.25,5,Vector3(0,0,end*(sz-10.0)))
			Props.people(site,seats,true,31+int(side*2+end))
			site._case(b,p+Vector3.RIGHT*2.95)
			Props.bag(b,Props.xf(p+Vector3.LEFT*2.94,side*18.0))
			site._mic(b,Vector3(side*8.3,0,end*(sz-5.4)))
		Props.camera_crew(site,Props.facing(Vector3(sx-4.9,0,(sz-7.0)*side),Vector3.ZERO),1.15)
		Props.cooler(b,Props.xf(Vector3(-sx+3.2,0,side*17.0),90),Stage.TEAL)
		for j in 4:
			PropsCampo.cone(b,Vector3(-sx+3.7,0,side*(20.5+j*1.65)),Color("#ff7c23"))
	site.add_child(b.node())
	site._track(Vector3(sx-2.6,0,0),sz*0.70,2)


static func back(w: Node3D, sx: float, sz: float, rows: int) -> void:
	if not Sport.draw_anim:
		return
	var site := new()
	w.add_child(site)
	site._back(sx,sz,rows,false)


func _back(sx: float, sz: float, rows: int, corners: bool) -> void:
	back_wall = Node3D.new()
	add_child(back_wall)
	back_wall.rotation.y = PI
	clear_z = sz-1.0
	Stage.stand(back_wall,Vector3(sx,0,-sz),Vector3(-sx,0,-sz),rows,{"seed":19,"apoio":false})
	Stage.boards(back_wall,Vector3(-sx,0,-sz+0.13),Vector3(sx,0,-sz+0.13),0.94,2)
	if corners and rows >= 15:
		ArchOut._field_corners(back_wall,sx,sz,rows)


static func court(w: Node3D, hw: float, hd: float) -> void:
	if not Sport.draw_anim or Stage.quality == 0:
		return
	var site := new()
	w.add_child(site)
	var b := Build.new()
	var desks: Array = []
	# Ilha de imprensa ao lado da linha de fundo, monitores e caixas de cabos.
	for side: float in [-1.0,1.0]:
		var anchor := Vector3(side*(hw-4.2),0,hd-1.28)
		desks.append_array(Props.table(b,Props.xf(anchor,180),3.05,{"mon":2,"col":Color("#182c44")}))
		site._case(b,anchor+Vector3.RIGHT*side*1.98)
		site._mic(b,Vector3(side*(hw-2.1),0,-hd+2.50))
		var z := side*(hd-4.9)
		var start := Vector3(hw-0.56,0,z)
		Props.bag(b,Props.xf(start,22),Color("#a64430"))
		Props.cooler(b,Props.xf(start+Vector3.BACK*0.88,-85))
		for k in 3:
			Props.bottle(b,start+Vector3(-0.4,0,0.48+0.16*k),Stage.CORAL)
	Props.people(site,desks,true,101)
	site.add_child(b.node())
	site._track(Vector3(0,0,hd-1.65),maxf(1.1,hw-6.6),0)


static func park(w: Node3D, half: Vector2, kind: String) -> void:
	if not Sport.draw_anim:
		return
	var site := new()
	w.add_child(site)
	var b := Build.new()
	var staff: Array = []
	for side: float in [-1.0,1.0]:
		var level := w.H(side*half.x,0) as float
		# Grelhas, travessas e grades nas plataformas. Seguir a altura
		# da pista impede que os pés das grades flutuem sobre as curvas.
		var prev := Vector3.ZERO
		for i in 25:
			var p := Vector3(side*(half.x-0.12),0,lerpf(-half.y+0.3,half.y-0.3,i/24.0))
			p.y = w.H(p.x,p.z)
			if i > 0:
				b.color("#202e42",0.44)
				b.cyl(prev+Vector3.UP*1.01,p+Vector3.UP*1.01,0.032,10)
				b.cyl(prev+Vector3.UP*0.1,p+Vector3.UP*0.1,0.018,8)
				for k in 6:
					var bar := p.lerp(prev,float(k)/6.0)
					b.cyl(bar+Vector3.UP*0.1,bar+Vector3.UP,0.011,6)
			b.color("#303643",0.31).cyl(p,p+Vector3.UP,0.028,8)
			b.box(p+Vector3.UP*0.01,Vector3(0.135,0.020,0.135))
			prev = p
		var x := side*(half.x+1.45)
		var y := maxf(0.0,level)
		var middle := Vector3(x,y,0)
		var face := -90.0*side
		if y > 0.01:
			b.color("#2c394f").box(Vector3(x,y*0.5,0),Vector3(2.93,y,8.35))
		PropsPrecisao.tent(b,Props.xf(middle,face),Stage.TEAL if side<0 else Stage.NAVY,2.75)
		staff.append_array(Props.table(b,Props.xf(middle+Vector3.LEFT*0.53*side,face),2.2,{"mon":2}))
		Props.camera_crew(site,Props.facing(middle+Vector3.BACK*2.84,Vector3.ZERO))
		site._case(b,middle-Vector3.BACK*2.66)
		Props.cooler(b,Props.xf(middle-Vector3.BACK*1.87,face),Stage.CORAL)
		# Faixas externas e mastros de som fazem a transição para a rua.
		var edge := half.y+2.25
		Stage.boards(site,Vector3(-half.x*side,0,side*edge),Vector3(half.x*side,0,side*edge),1.18,1,true)
		for k: float in [-1.0,1.0]:
			var corner := Vector3(side*(half.x+2.5),0,k*(half.y+2.65))
			PropsPrecisao.speaker_pole(b,corner,-90*side,6.85)
			PropsPrecisao.tent(b,Props.xf(corner+Vector3.RIGHT*side*3.8,face),Stage.CORAL if k<0 else Color.WHITE,3.6)
			Stage.flags(site,corner+Vector3.BACK*k*3.2,Vector3.RIGHT*side*2.7,["BRA","JPN","FRA","USA"],8.5)
		if kind == "park":
			Stage.boards(site,Vector3(side*(half.x-0.3),2.1,-side*(half.y-1.0)),Vector3(side*(half.x-0.3),2.1,side*(half.y-1.0)),0.82,3,true)
	Props.people(site,staff,true,124)
	site.add_child(b.node())
	var row: Array = []
	for i in 27:
		var a := i*TAU/27
		row.append(Vector3(cos(a)*(half.x+19.0),0,sin(a)*(half.y+21.0)))
	Stage.trees(site,row,"arvore",167)
	site.set_process(false)


func _case(b: Build, p: Vector3) -> void:
	b.color("#192635",0.42).box(p+Vector3.UP*0.31,Vector3(0.74,0.48,0.50))
	b.color("#9099a2",0.28)
	for y: float in [0.084,0.43,0.542]:
		b.box(p+Vector3.UP*y,Vector3(0.76,0.018,0.515))
	for side: float in [-1.0,1.0]:
		for z: float in [-0.24,0.24]:
			b.box(p+Vector3(0.36*side,0.31,z),Vector3(0.038,0.48,0.035))
			var wheel := p+Vector3(side*0.29,0.044,z*0.75)
			b.cyl(wheel-Vector3.RIGHT*0.018,wheel+Vector3.RIGHT*0.018,0.043,10)


func _mic(b: Build,p: Vector3) -> void:
	var d := (-p).normalized()
	b.color("#20252f",0.44)
	var stem := p + Vector3.UP*0.27
	for i in 3:
		b.cyl(stem,p+d.rotated(Vector3.UP,i*TAU/3)*0.18,0.012,6)
	b.color("#90949a",0.95)
	b.cyl(stem-0.09*d,stem+0.20*d+Vector3.UP*0.09,0.059,12)


func _track(p: Vector3, length_m: float, dim: int) -> void:
	axis = dim
	reach = length_m
	centre = p
	var side := Vector3.RIGHT if dim == 2 else Vector3.BACK
	var dir := Vector3.BACK if dim == 2 else Vector3.RIGHT
	var b := Build.new()
	b.color("#242a31",0.54)
	for i in ceili(length_m*2)+1:
		b.box(p+dir*minf(length_m,-length_m+i)+Vector3.UP*0.032,side*0.56+Vector3.UP*0.064+dir*0.07)
	b.color("#a8b1bc",0.33)
	for s: float in [-1.0,1.0]:
		var base := p+side*s*0.2+Vector3.UP*0.08
		b.cyl(base-dir*length_m,base+dir*length_m,0.025,8)
	add_child(b.node())
	b = Build.new()
	b.color("#17212c",0.35).rbox(Vector3.ZERO,Vector3(0.52,0.16,0.5),0.05)
	b.cyl(Vector3.ZERO,Vector3.UP*0.47,0.049,12)
	b.box(Vector3.UP*0.51,Vector3(0.25,0.24,0.37))
	b.cyl(Vector3(0,0.51,-0.18),Vector3(0,0.51,-0.41),0.088,16)
	b.color("#4e7792",0.1).cyl(Vector3(0,0.51,-0.412),Vector3(0,0.51,-0.42),0.080,16)
	b.color("#fd432e",0.3).ball(Vector3(0.09,0.63,-0.09),0.024,8)
	rail = b.node()
	add_child(rail)
	rail.position = p+Vector3.UP*0.186


func _process(dt: float) -> void:
	if back_wall != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			back_wall.visible = to_local(cam.global_position).z < clear_z
	if rail == null:
		return
	var sp := get_parent()
	if not sp is TeamSport or sp.phase != "play":
		return
	var target: Vector3 = sp.bp
	var gap := clampf(target[axis],-reach,reach)-rail.position[axis]
	_speed = move_toward(_speed,clampf(gap*1.5,-5.6,5.6),dt*7.0)
	rail.position[axis] = clampf(rail.position[axis]+_speed*dt,-reach,reach)
	target.y = rail.position.y
	if target.distance_squared_to(rail.position)>0.01:
		rail.look_at(to_global(target),Vector3.UP)
