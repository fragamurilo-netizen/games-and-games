extends RefCounted
## Trajetórias das comemorações. O tempo vem do anúncio, inclusive ao saltar
## quadros. Unidades do palco, com um eixo para a frente e outro para cima.
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const JUMP := 0.86
const AIR := 0.748
const LAND := JUMP + AIR
const DURATION := 3.42
const MESH := 1
const FLIP := 8
const CROWD := 9
const THANKS := 10


static func _pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


## Dois segmentos rígidos. O vetor guia define o plano da dobra. Uma meta
## além do alcance estende o membro e preserva o comprimento dos ossos.
static func _chain(p: PackedVector3Array, joint: int, tip: int, base: Vector3, target: Vector3, guide: Vector3, a: float, b: float) -> void:
	var axis := base.direction_to(target)
	var d := clampf(base.distance_to(target), absf(a-b)+0.001, a+b-0.003)
	var h := (a*a-b*b+d*d)/(2.0*d)
	var out := guide.slide(axis).normalized()
	p[joint] = base + axis*h + out*sqrt(maxf(0.0, a*a-h*h))
	p[tip] = base + axis*d


## Aproximação por segmentos. A cabeça e o tronco carregam 58% da massa.
static func center(p: PackedVector3Array) -> Vector3:
	var c := p[P.HIP]*0.29 + p[P.NECK]*0.21 + p[P.HEAD]*0.08
	for s in 2:
		c += p[P.SH+s].lerp(p[P.EL+s],.44)*.028 + p[P.EL+s].lerp(p[P.WR+s],.52)*.022
		c += p[P.HP+s].lerp(p[P.KN+s],.43)*.10 + p[P.KN+s].lerp(p[P.AN+s],.46)*.045
		c += p[P.AN+s].lerp(p[P.TO+s],.45)*.015
	return c


static func _trunk(p: PackedVector3Array, r: Rig2D, hip: Vector3, chest: Basis, chin: float, hw: float, shoulders: Vector3, twist := 0.0) -> void:
	var u := r.height_k
	var pelvis := chest * Basis(Vector3.UP, -twist)
	p[P.HIP] = hip
	p[P.NECK] = hip + chest.y*r.torso_length*u
	p[P.HEAD] = p[P.NECK] + (chest.y*cos(chin)+chest.x*sin(chin))*(r.neck_length+Rig2D.R_HEAD)*u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP+s] = hip + pelvis.z*hw*z
		p[P.SH+s] = p[P.NECK] + chest*Vector3(shoulders.x, shoulders.y, absf(shoulders.z)*z)


## A aceleração angular cresce quando as coxas chegam ao peito. A integral
## vale uma volta, com velocidade residual na saída e na aterrissagem.
static func flip(t: float) -> Dictionary:
	var x := clampf((t-JUMP)/AIR, 0., 1.)
	var group := _pulse(x,.04,.32,.64,.96)
	var turn := TAU*(x-.61*sin(TAU*x)/TAU)
	var load := _pulse(t,.24,.61,.61,JUMP)
	var absorb := _pulse(t,LAND,LAND+.186,LAND+.22,LAND+.64)
	var reach := smoothstep(.54,.93,t)
	var shout := smoothstep(LAND+.29, LAND+.85,t)
	var close := maxf(load,absorb)
	var draw := _pulse(t,.16,.55,.55,.80)
	var arm := lerpf(15.-56.*draw, 161., reach)
	arm = lerpf(arm, 16., smoothstep(.07,.36,x))
	arm += smoothstep(.66,.96,x)*39. + 83.*shout
	var curl := 21.+13.*draw+73.*group+9.*absorb+13.*shout
	var knee := 12.+91.*close+119.*group
	var lean := 6.+34.*close+24.*group-11.*_pulse(t,.61,JUMP,JUMP,1.02)-10.*shout
	return {"air":x,"turn":turn,"tuck":group,"load":close,"cheer":shout,"torso":lean,
		"knee":knee,"leg":knee*.51+group*49.,"arm":arm,"curl":curl,"chin":group*20.-close*12.-9.*shout}


static func _shape(r: Rig2D, k: Dictionary, hw: float, shoulder: Vector3) -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	var u := r.height_k
	var leg := deg_to_rad(k.leg)
	var knee := deg_to_rad(k.knee)
	var launch := Basis(Vector3.BACK,k.turn)
	var chest := launch * Basis(Vector3.BACK, -deg_to_rad(k.torso))
	_trunk(p,r,Vector3.ZERO,chest,deg_to_rad(k.chin),hw,shoulder)
	var upper := deg_to_rad(k.arm)
	var elbow := deg_to_rad(k.curl)
	for s in 2:
		var z := 1. if s == 0 else -1.
		var spread := .115 + .15*float(k.cheer)
		var arm := Vector3(sin(upper),-cos(upper),spread*z).normalized()
		var fore := Vector3(sin(upper+elbow),-cos(upper+elbow),-.08*z).normalized()
		p[P.EL+s] = p[P.SH+s] + (launch*arm)*r.upper_arm*r.reach_k*u
		p[P.WR+s] = p[P.EL+s] + (launch*fore)*r.forearm*r.reach_k*u
		var thigh := Vector3(sin(leg),-cos(leg),z*.09).normalized()
		var shin := Vector3(sin(leg-knee),-cos(leg-knee),z*.04).normalized()
		p[P.KN+s] = p[P.HP+s] + (launch*thigh)*r.thigh_length*u
		p[P.AN+s] = p[P.KN+s] + (launch*shin)*r.shin_length*u
		var pitch := .12+.69*float(k.tuck)
		p[P.TO+s] = p[P.AN+s] + launch*Vector3(cos(pitch),-sin(pitch),.07*z).normalized()*.72*u*r.foot_size
	return p


static func somersault(r: Rig2D, t: float, hw: float, shoulder: Vector3) -> Dictionary:
	var k := flip(t)
	var p := _shape(r,k,hw,shoulder)
	var u := r.height_k
	var offset := Vector3(-.99*float(k.air)*u,0,0)
	if t > JUMP and t < LAND:
		# Ao encolher as pernas o quadril se desloca ao redor do centro
		# de massa. Só este último percorre a parábola balística.
		var goal := Vector3.ZERO
		for edge: float in [JUMP, LAND]:
			var end := _shape(r,flip(edge),hw,shoulder)
			var base := center(end) - Vector3(end[P.AN].x,end[P.AN].y-.13*u,0)
			goal += base * (float(k.air) if edge == LAND else 1.-float(k.air))
		offset += goal - center(p)
		offset.y += .5*P.GRAVITY*(t-JUMP)*(LAND-t)
	else:
		offset -= Vector3(p[P.AN].x,p[P.AN].y-.13*u,0)
	for n in P.COUNT:
		p[n] += offset
	return {"points":p, "angles":k, "face":deg_to_rad(k.chin), "open":0.06, "mix":_pulse(t,.22,.56,2.91,DURATION)}


## A passada é contada em metros percorridos. Enquanto uma sola empurra
## a lona, a outra ultrapassa o quadril antes de buscar o arame.
static func climb(r: Rig2D, t: float, start: float, distance: float, bar: float, hw: float, shoulder: Vector3) -> Dictionary:
	var u := r.height_k
	var q := t-start
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	var a := r.thigh_length*u
	var b := r.shin_length*u
	var travel := maxf(0.,distance-1.48*u)
	var run := smoothstep(.16,start,t)
	var stride := maxf(1.35*u,travel/maxf(1.,roundf(travel/(2.45*u))))
	var phase := travel*run/stride
	var pace := sin(PI*run)
	var hang := _pulse(q,.18,1.04,2.24,2.88)
	var pose := _pulse(q,1.05,1.44,1.93,2.29)
	var coil := _pulse(q,-.19,.10,.10,.39)+_pulse(q,2.68,2.93,2.96,3.24)
	var height := (a+b)*.936 - .71*u*coil - .16*u*pace*absf(sin(phase*PI))
	var high := bar - (r.torso_length + .11)*u
	height = lerpf(height, high, hang)
	var hip := Vector3(travel*run - .19*u*coil+.34*u*hang,height,0)
	var twist := .17*pace*sin(PI*phase) + .39*pose
	var chest := Basis(Vector3.BACK, -.16*pace-.14*coil-.07+.14*hang) * Basis(Vector3.UP,twist)
	_trunk(p,r,hip,chest,-.22*hang+.06*coil,hw,shoulder,twist)
	for s in 2:
		var z := 1. if s == 0 else -1.
		var f := fposmod(phase+float(s),2.)
		var flight := smoothstep(.74,2.,f)
		var step := (2.*flight-f)*stride*.84*pace
		var lift := sin(PI*flight)*pace
		var push := _pulse(q,-.04 if s==0 else .36,.76 if s==0 else 1.02,2.37 if s==0 else 2.11,2.85 if s==0 else 2.71)
		var foot := Vector3(travel*run+step-.08*u, (.13+.82*lift)*u,z*.60*u)
		var level := high-(1.85 if s==0 else 2.83)*u
		var anchor := Vector3(distance-.37*u,level,z*.72*u)
		foot = foot.lerp(anchor,push)
		var guide := Vector3(1,0,z*(.17+push*1.29))
		_chain(p,P.KN+s,P.AN+s,p[P.HP+s],foot,guide,a,b)
		var toes := Vector3(1.-.59*push,-.12+.89*push,z*(.10+.25*push)).normalized()
		p[P.TO+s] = p[P.AN+s] + toes*.72*u*r.foot_size
		var take := _pulse(q,-.42 if s==0 else -.24,.5 if s==0 else .65,2.25 if s==0 else 2.48,2.79 if s==0 else 2.94)
		var pump := Vector3(.62-step*.78,-1.86+.54*lift,z*.38)*u
		var grip := Vector3(distance-.38*u,bar+.07*u,z*.94*u)
		var aim := (p[P.SH+s]+pump).lerp(grip,take)
		if s==0:
			var cheer := Vector3(-.32,2.32,.76+.19*sin(q*11.))*u
			aim = aim.lerp(p[P.SH+s]+cheer,pose)
		var pole := Vector3(-.67, -.86, z*.82)
		_chain(p,P.EL+s,P.WR+s,p[P.SH+s],aim,pole,r.upper_arm*u*r.reach_k,r.forearm*u*r.reach_k)
	return {"points":p, "face":-.21*hang,"open":.06+.59*hang,"mix":smoothstep(.16,.52,t), "hang":hang}
