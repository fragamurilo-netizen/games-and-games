extends RefCounted
## Espuma do tablado e tatames. O piso acompanha a posição final dos ossos,
## depois das correções de mão e pé. A altura oficial permanece inalterada.
const Bn = preload("res://scripts/athlete/bones.gd")
const SITES := [Bn.DEDOS_PE_E,Bn.DEDOS_PE_D,Bn.PE_E,Bn.PE_D,Bn.MAO_E,Bn.MAO_D,Bn.RAIZ,Bn.PEITO]
const CLEARANCE := [0.044,0.044,0.089,0.089,0.045,0.045,0.15,0.16]
const LIMIT := 10
var materials: Array[ShaderMaterial] = []
var height := 0.0
var extent := Vector2.ZERO
var last := {}
var pads := PackedVector4Array()
var active := 0
var _delay := 0.0
var _spring := false
var _owners := {}


func bind(mesh: MeshInstance3D, spring: bool) -> void:
	var plane := mesh.mesh as PlaneMesh
	if plane == null:
		return
	_spring = spring
	var step := 0.075 if Gfx.at(Gfx.ALTA) else 0.13
	plane.subdivide_width = ceili(plane.size.x/step)
	plane.subdivide_depth = ceili(plane.size.y/step)
	height = maxf(height, mesh.position.y)
	extent = extent.max(plane.size*0.5)
	pads.resize(LIMIT)
	materials.append(mesh.material_override as ShaderMaterial)


## O afundamento depende da velocidade normal, não do deslocamento lateral.
func press(idx: int, site: int, p: Vector3, dt: float) -> float:
	var gap := p.y-height-float(CLEARANCE[site])
	var prev: Vector3 = last.get(idx,p)
	last[idx] = p
	if absf(p.x)>extent.x or absf(p.z)>extent.y or gap>0.025 or gap < -0.19:
		return 0.0
	var v := clampf((prev.y-p.y)/dt,0.0,7.5) if prev.distance_to(p)<0.48 else 0.0
	var load_factor := smoothstep(0.025,-0.012,gap)
	var depth := minf(0.008,load_factor*(0.0016+0.00115*v))
	if _spring:
		depth *= 2.25
	var radius := (0.34 if site>=6 else (0.145 if site>=4 else 0.162)) + v * 0.012
	var slot := int(_owners.get(idx,-1))
	if slot < 0 or slot >= active or Vector2(pads[slot].x-p.x,pads[slot].y-p.z).length() > radius:
		if active == LIMIT:
			slot = 0
			for j in range(1,LIMIT):
				if pads[j].w<pads[slot].w:
					slot = j
			if pads[slot].w>=depth:
				return 0.0
			_owners.erase(_owners.find_key(slot))
		else:
			slot = active
			active += 1
		_owners[idx] = slot
		pads[slot] = Vector4(p.x,p.z,radius,depth)
	else:
		pads[slot] = Vector4(p.x,p.z,maxf(radius,pads[slot].z-dt),maxf(depth,pads[slot].w))
	return v if prev.y-height-float(CLEARANCE[site])>0.025 else 0.0


func step(athletes: Array, dt: float) -> void:
	if dt<=0.0:
		return
	_delay -= dt
	for j in active:
		var pad := pads[j]
		pad.w *= exp(-dt*(15.0 if _spring else 21.0))
		pads[j] = pad
	var hit := Vector3.ZERO
	var speed := 0.0
	var tone := 1.0
	for a: Athlete in athletes:
		if not a.visible:
			continue
		for j in SITES.size():
			var p := a.palm(j-4) if j==4 or j==5 else a.bone_pos(SITES[j])
			var v := press(a.get_instance_id()*16+j,j,p,dt)
			if v>speed:
				hit = p
				speed = v
				tone = 1.22 if j in [4,5] else (0.72 if j>=6 else 0.91)
	if speed>1.65 and _delay<=0.0:
		Sfx.em("passo" if tone>1.0 else "queda",hit,clampf(speed*0.065,0.1,0.42),tone)
		_delay = 0.135
	var live := 0
	var upl := PackedVector4Array()
	upl.resize(LIMIT)
	for j in active:
		if pads[j].w>0.0001:
			upl[live] = pads[j]
			live += 1
	for mat in materials:
		mat.set_shader_parameter("num_supports",live)
		if live>0:
			mat.set_shader_parameter("supports",upl)
