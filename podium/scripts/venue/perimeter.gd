extends Node3D
## Instalações do evento fora da área de jogo. A câmera de trilho olha
## para o lance real e as arquibancadas de fundo liberam a lente de TV.
var back_wall: Node3D
var clear_z := 0.0
var rail: Node3D
var pan: Node3D
var head: Node3D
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
	# O lastro da cesta ocupa o centro da linha de fundo até 3,10 m.
	# Deixar a câmera na faixa livre entre a proteção e a mesa de imprensa.
	var left := 1.35
	var right := hw - 6.25
	if right - left > 0.85:
		site._track(Vector3((left + right)*0.5,0,hd-1.65), (right - left)*0.5, 0)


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
	# Os batentes e a guia dos cabos permanecem na pista.
	for s: float in [-1.0, 1.0]:
		var end := p + dir * (length_m * s)
		b.color("#292e33", 0.72).mat("borracha")
		b.box(end + Vector3.UP * 0.12, side * 0.52 + dir * 0.07 + Vector3.UP * 0.22)
		b.color("#e9a03f", 0.58)
		b.box(end + Vector3.UP * 0.232, side * 0.52 + dir * 0.07 + Vector3.UP * 0.015)
	b.color("#252934", 0.68).mat("borracha")
	b.cyl(p + side * 0.3 - dir * length_m + Vector3.UP * 0.02, p + side * 0.3 + dir * length_m + Vector3.UP * 0.02, 0.018, 8)
	add_child(b.node())
	# O eixo local X do chassi acompanha os trilhos. Só o garfo gira
	# na horizontal. As rodas ficam apoiadas nos dois tubos de 50 mm.
	b = Build.new()
	b.color("#17212c", 0.35).mat("metal_pintado")
	b.rbox(Vector3.ZERO, Vector3(0.52, 0.104, 0.49), 0.025)
	for s: float in [-1.0, 1.0]:
		b.color("#e2aa46", 0.55)
		b.box(Vector3(0, 0.015, s * 0.246), Vector3(0.35, 0.019, 0.003))
		for k: float in [-1.0, 1.0]:
			var wheel := Vector3(0.165*k, -0.052, 0.20*s)
			b.color("#292b2b", 0.73).mat("borracha")
			b.cyl(wheel - Vector3.BACK*0.031, wheel + Vector3.BACK*0.031, 0.048, 12)
			b.color("#99a1a6", 0.32).mat("metal_escovado")
			b.cyl(wheel + Vector3.BACK*0.031*s, wheel + Vector3.BACK*0.042*s, 0.025, 10)
	b.color("#2d343a", 0.4).mat("metal_pintado")
	b.cyl(Vector3.UP*0.05, Vector3.UP*0.22, 0.087, 12)
	b.color("#a0aab3", 0.32).mat("metal_escovado")
	b.cyl(Vector3.UP*0.22, Vector3.UP*0.32, 0.059, 12)
	rail = b.node()
	add_child(rail)
	rail.position = p + Vector3.UP*0.205
	rail.rotation.y = -PI*0.5 if dim == 2 else 0.0
	b = Build.new()
	b.color("#161d29", 0.38).mat("metal_pintado")
	b.cyl(Vector3.DOWN*0.022, Vector3.UP*0.026, 0.118)
	b.rbox(Vector3.UP*0.04, Vector3(0.37, 0.055, 0.12), 0.012)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s*0.166, 0.164, 0), Vector3(0.038, 0.26, 0.105))
		b.cyl(Vector3(s*0.122, 0.245, 0), Vector3(s*0.202, 0.245, 0), 0.056)
	pan = b.node()
	rail.add_child(pan)
	pan.position.y = 0.32
	b = Build.new()
	b.color("#202832", 0.43).mat("metal_pintado")
	b.rbox(Vector3.ZERO, Vector3(0.25, 0.217, 0.34), 0.026)
	b.box(Vector3(0,0,0.182), Vector3(0.18,0.155,0.054))
	b.color("#151a20", 0.65).mat("borracha")
	b.cyl(Vector3.FORWARD*0.16, Vector3.FORWARD*0.36, 0.088, 16)
	b.color("#3e4651", 0.33).mat("metal_escovado")
	for k in 4:
		b.cyl(Vector3.FORWARD*(0.205+0.025*k), Vector3.FORWARD*(0.213+0.025*k), 0.091)
	b.color("#20323c", 0.09).mat("polido")
	b.cyl(Vector3.FORWARD*0.36, Vector3.FORWARD*0.368, 0.08, 18)
	b.color("#17222c", 0.68)
	b.box(Vector3(0,0.097,-0.365), Vector3(0.218,0.015,0.113))
	b.color("#fc4a38", 0.22).mat("led")
	b.glow = 1.5
	b.box(Vector3(0,0.118,0.03), Vector3(0.055,0.027,0.043))
	head = b.node()
	pan.add_child(head)
	head.position.y = 0.245
	_follow(Vector3(0, 0.7, 0), Vector3.ZERO, 0.0)


func _process(dt: float) -> void:
	if back_wall != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			back_wall.visible = to_local(cam.global_position).z < clear_z
	if rail == null:
		return
	var sp := get_parent()
	if sp is TeamSport and sp.phase == "play":
		_follow(sp.bp, sp.bv, minf(dt, 0.1))


## Freia antes do batente. A cabeça acompanha passes altos e quique com
## atraso mecânico, sem apontar o carrinho inteiro para dentro da quadra.
func _follow(ball: Vector3, velocity: Vector3, dt: float) -> void:
	var lead := ball + velocity.limit_length(20.0) * 0.075
	var half := maxf(0.0, reach - 0.34)
	var offset := rail.position[axis] - centre[axis]
	var gap := clampf(lead[axis] - centre[axis], -half, half) - offset
	var brake := sqrt(2.0 * 7.0 * maxf(0.0, half - signf(_speed)*offset))
	_speed = move_toward(_speed, clampf(gap*1.5, -5.6, 5.6), dt*7.0)
	_speed = clampf(_speed, -brake, brake)
	rail.position[axis] = centre[axis] + clampf(offset + _speed*dt, -half, half)
	var d := rail.basis.transposed() * (lead - rail.position - Vector3.UP * (pan.position.y + head.position.y))
	var yaw := atan2(-d.x, -d.z)
	var tilt := clampf(atan2(d.y, Vector2(d.x,d.z).length()), -0.26, 0.96)
	var alpha := 1.0 - exp(-10.0 * dt) if dt > 0.0 else 1.0
	pan.rotation.y = lerp_angle(pan.rotation.y, yaw, alpha)
	head.rotation.x = lerpf(head.rotation.x, tilt, alpha)
