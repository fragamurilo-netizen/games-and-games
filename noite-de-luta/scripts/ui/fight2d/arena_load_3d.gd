extends RefCounted
## A espuma e as telas recebem a pose final dos atletas. Cada ponto
## fica no referencial da lona, que gira por baixo da câmera.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Mass := preload("res://scripts/ui/fight2d/biomech_3d.gd")
const COUNT := 8
const PRESS := .026
const RELAX := .092
const LIMIT := .056
const FALL := 12.0
const FREQ := 31.0
var patches := PackedVector4Array() # centro x, z, raio de influência, compressão em U
var grain := PackedVector4Array() # eixo longo x, z, alongamento, umidade
var spring := PackedVector2Array() # deflexão e velocidade de cada painel
var modes := PackedFloat32Array()
var _prev := PackedFloat32Array()
var _wall := PackedFloat32Array()
var _angle := 0.0
var _reach := 0.0
var _cut := -1
var _reel := false
var _clock := -1.0
var _active := false


func setup(count: int, distance: float) -> void:
	_reach = distance
	_angle = TAU / maxi(1,count)
	spring.resize(count)
	_wall.resize(count)
	modes.resize(24)
	patches.resize(COUNT)
	grain.resize(COUNT)
	_prev.resize(COUNT)
	clear()


func clear() -> void:
	_wall.fill(0.)
	_prev.fill(INF)
	patches.fill(Vector4.ZERO)
	grain.fill(Vector4.ZERO)
	spring.fill(Vector2.ZERO)
	modes.fill(0.)
	_active = false


## Solução fechada de uma mola amortecida sob carga constante no passo.
## O primeiro modo do painel pode cruzar o repouso ao soltar a grade.
static func response(state: Vector2, target: float, dt: float) -> Vector2:
	var gap := state.x - target
	var fade := exp(-FALL*dt)
	var c := cos(FREQ*dt)
	var s := sin(FREQ*dt)/FREQ
	return Vector2(target + fade * (gap*c + (state.y+FALL*gap)*s),
		fade * (state.y*c - (FALL*state.y + (FREQ*FREQ+FALL*FALL)*gap)*s))


func _screen(p: Vector3, radius: float, mass: float) -> void:
	if spring.is_empty() or p.x*p.x+p.z*p.z < (_reach-radius-.20)**2:
		return
	var nearest := roundi(atan2(p.x,p.z)/_angle)
	var a := nearest*_angle
	var push := sin(a)*p.x + cos(a)*p.z + radius - _reach
	var span := _reach*tan(.5*_angle)
	var across := absf(cos(a)*p.x - sin(a)*p.z)
	var force := smoothstep(-.16,.22,push) * (1.-smoothstep(.25,1.,across/span))
	var slot := posmod(nearest,spring.size())
	_wall[slot] = maxf(_wall[slot], force * mass)


func _spot(id: int, p: Vector3, axis: Vector3, aspect: float, radius: float, w: float, wet: float, dt: float) -> void:
	var h := maxf(0.,p.y)
	var fall := 0. if is_inf(_prev[id]) else clampf((_prev[id]-h)/maxf(dt,.001),0.,16.)
	_prev[id] = h
	var depth := minf(LIMIT, .025*w*(1.+.094*fall))
	var last := patches[id]
	var here := Vector2(p.x,p.z)
	var retained := last.w
	# Durante a recuperação o vinco fica na lona, sem seguir o pé no ar.
	if depth < .00001:
		last.w *= exp(-dt/RELAX)
		patches[id] = last if last.w > .00012 else Vector4.ZERO
		return
	if here.distance_squared_to(Vector2(last.x,last.y)) > radius*radius:
		retained = 0.
	var value := lerpf(retained,depth,1.-exp(-dt/(PRESS if depth>retained else RELAX)))
	var tangent := Vector2(axis.x,axis.z).normalized()
	patches[id] = Vector4(p.x,p.z,radius,value)
	grain[id] = Vector4(tangent.x,tangent.y,aspect,wet)


func load_body(index: int, p: PackedVector3Array, u: float, kg: float, wet: float, dt: float) -> void:
	var base := index * 4
	var mass := clampf(kg/77.,.53,1.74)
	var core := p[J.HIP]
	var chest := p[J.NECK].lerp(core,.31)
	var axis := chest-core
	_screen(chest,.67*u,mass)
	_screen(core,.52*u,mass)
	_screen(p[J.SH],.31*u,mass*.84)
	_screen(p[J.SH+1],.31*u,mass*.84)
	var low := 1.-smoothstep(.46,1.17,core.y/u)
	var grounded := 1.-smoothstep(.58,1.05,chest.y/u)
	_spot(base+2,core-Vector3.UP*.42*u,p[J.HP]-p[J.HP+1],.43,1.04*u,.84*mass*low,wet,dt)
	_spot(base+3,chest-Vector3.UP*.54*u,axis,.69,1.16*u,.90*mass*grounded,wet,dt)
	var ankles := Vector2.ZERO
	var knees := Vector2.ZERO
	for side in 2:
		var heel := p[J.AN+side].y/u
		var toe := p[J.TO+side].y/u
		ankles[side] = 1.-smoothstep(.06,.25,minf(heel-.086,toe))
		knees[side] = 1.-smoothstep(.26,.49,p[J.KN+side].y/u)
	var across := (p[J.TO+1]-p[J.TO]).slide(Vector3.UP)
	var center := (Mass.mass_center(p)-p[J.TO]).slide(Vector3.UP)
	var to_right := clampf(center.dot(across)/maxf(.01,across.length_squared()),.12,.88)
	var weight := Vector2(1.-to_right,to_right) * ankles
	weight /= maxf(.16,weight.x+weight.y)
	for s in 2:
		var knee := p[J.KN+s]
		var heel := p[J.AN+s]
		var toe := p[J.TO+s]
		if knees[s] > .1 and knees[s] > ankles[s]*.46:
			_spot(base+s,knee-Vector3.UP*.23*u,heel-knee,.21,.68*u,.74*mass*knees[s],wet,dt)
		else:
			var pivot := smoothstep(.15,.52,heel.y/u)
			var at := heel.lerp(toe,.52+.42*pivot)
			var force := mass * weight[s] * (1.-.8*low) * (1.+.33*pivot)
			_spot(base+s,at,toe-heel,.82-.56*pivot,(.68-.14*pivot)*u,force,wet,dt)


func flex(dt: float) -> void:
	for i in spring.size():
		var target := minf(.142,.108*_wall[i])
		var next := response(spring[i],target,dt)
		if target==0. and absf(next.x)+absf(next.y)*.03 < .0001:
			next = Vector2.ZERO
		spring[i] = next
		modes[i] = clampf(next.x,-.065,.19)
	_wall.fill(0.)


func frame(view: FightView3D, canvas: ShaderMaterial, wire: ShaderMaterial, poses: Array[PackedVector3Array]) -> void:
	var replay := view.brain.on_tape()
	var time := float(view.brain.replay.get("t",0.)) if replay else view.brain._time
	if poses.size() != 2 or AppSettings.reduce_motion:
		if _active:
			clear()
			canvas.set_shader_parameter("pressed",false)
			if wire != null:
				wire.set_shader_parameter("bow",modes)
		return
	if _reel!=replay or _cut!=view._mat_cuts or time<_clock or time-_clock>.20:
		clear()
	if _active and is_equal_approx(time,_clock):
		return
	var dt := clampf(time-_clock,.001,.085) if _active else 1./60.
	_clock = time
	_cut = view._mat_cuts
	_reel = replay
	var inv := view._venue.transform.affine_inverse()
	for i in 2:
		var fig: Dictionary = view._figs[i]
		var rig: Rig2D = fig.rig
		load_body(i,inv*poses[i],rig.height_k,float(rig.face.get("weight_kg",77.)),clampf(rig.sheen,0.,1.),dt)
	flex(dt)
	if wire != null:
		wire.set_shader_parameter("bow",modes)
		wire.set_shader_parameter("panel_frame",Vector2(view._mat_was.x, _angle))
	canvas.set_shader_parameter("pressure_map",patches)
	canvas.set_shader_parameter("grain_axis",grain)
	# O círculo que guarda todos os apoios: fora dele a placa nem olha a lista.
	var box := Rect2()
	var wide := 0.
	for spot: Vector4 in patches:
		if spot.w > 0.:
			box = Rect2(spot.x,spot.y,0.,0.) if wide == 0. else box.expand(Vector2(spot.x,spot.y))
			wide = maxf(wide,spot.z)
	var hub := box.get_center()
	canvas.set_shader_parameter("press_near",Vector3(hub.x,hub.y,box.size.length()*.5+2.*wide))
	if not _active:
		canvas.set_shader_parameter("pressed",true)
	_active = true
