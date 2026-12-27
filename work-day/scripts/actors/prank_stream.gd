extends Node3D
## Efeito estilizado de uma cena curta entre personagens vestidos. O tempo zero
## coincide com o contato do roteiro. Cada amostra parte do mesmo relógio, então
## pausar, avançar em passos grandes ou repetir o quadro dá a mesma trajetória.

const FLIGHT := 0.625
const END := 1.42
const GRAVITY := 9.81
const SECTIONS := 24
const BEADS := 31

var jet: MultiMeshInstance3D
var spray: MultiMeshInstance3D
var mark: MeshInstance3D
var _ring: MeshInstance3D
var _origin := Vector3.ZERO
var _landing := Vector3.ZERO
var _side := Vector3.RIGHT
var _forward := Vector3.BACK


func _batch(label: String, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = count
	add_child(batch)
	return batch


func build(from: Vector3, to: Vector3, miss: bool) -> void:
	name = "EfeitoComico"
	top_level = true
	global_transform = Transform3D.IDENTITY
	_origin = from
	_forward = (to - from) * Vector3(1,0,1)
	_forward = _forward.normalized() if _forward.length_squared() > 0.01 else Vector3.BACK
	_side = Vector3.UP.cross(_forward)
	_landing = to - _forward*0.20 + _side*(0.48 if miss else 0.036)
	_landing.y = to.y + 0.024
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = Color("ffce41")
	liquid.emission_enabled = true
	liquid.emission = Color("f9b022")
	liquid.emission_energy_multiplier = 0.34
	liquid.roughness = 0.19
	liquid.clearcoat_enabled = true
	liquid.clearcoat = 0.79
	var part := CylinderMesh.new()
	part.height = 1
	part.top_radius = 1
	part.bottom_radius = 1
	part.radial_segments = 9
	part.rings = 0
	part.material = liquid
	jet = _batch("Arco",part,SECTIONS)
	var drop := SphereMesh.new()
	drop.radius = 1
	drop.height = 2
	drop.radial_segments = 8
	drop.rings = 4
	drop.material = liquid
	spray = _batch("Respingos",drop,BEADS)
	_ground()


func _ground() -> void:
	# Uma única silhueta semitransparente evita somar opacidades ao sobrepor gotas.
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color("efbd37b8")
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.13
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(wet)
	for i in 40:
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3.ZERO)
		for j in [i+1,i]:
			var a: float = TAU*j/40.0
			var r := 0.31+0.043*sin(5*a)+0.028*sin(9*a+0.4)+0.016*sin(13*a)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(cos(a)*r,0,sin(a)*r*0.78))
	mark = MeshInstance3D.new()
	mark.name = "Poça"
	mark.mesh = surface.commit()
	mark.position = _landing
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	var wave := TorusMesh.new()
	wave.outer_radius = 0.198
	wave.inner_radius = 0.182
	wave.rings = 24
	wave.ring_segments = 6
	wave.material = Mats.painted(Color("ffe08d"),0.22)
	_ring = MeshInstance3D.new()
	_ring.name = "Ondulação"
	_ring.mesh = wave
	_ring.position = _landing + Vector3.UP*0.007
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _path(u: float, t: float) -> Vector3:
	# y = y0 + v0*t - g*t²/2, com v0 resolvido para a altura do chão.
	var birth := t - u*FLIGHT
	var p := _origin.lerp(_landing,u)
	p.y += 0.5*GRAVITY*FLIGHT*FLIGHT*u*(1.0-u)
	p += _side * u * (0.05*sin(birth*7)+0.026*sin(birth*15.2))
	p += _forward * u * (0.045*sin(birth*12.2)-0.096*smoothstep(END-0.31,END,birth))
	return p


func _arc(t: float) -> void:
	var low := clampf((t-END)/FLIGHT,0,1)
	var high := clampf(1.0+t/FLIGHT,0,1)
	jet.visible = (high-low) > 0.001
	if not jet.visible:
		return
	var a := _path(low,t)
	for i in SECTIONS:
		var u := lerpf(low,high,(i+1.0)/SECTIONS)
		var b := _path(u,t)
		var delta := b-a
		var birth := t-u*FLIGHT
		var width := (0.0245-0.007*u)*(1+0.07*sin(46*birth))
		width *= 1-0.53*smoothstep(END-0.18,END,birth)
		var axes := Basis(Quaternion(Vector3.UP,delta.normalized()))
		axes *= Basis.from_scale(Vector3(width,delta.length()+0.003,width))
		jet.multimesh.set_instance_transform(i,Transform3D(axes,a.lerp(b,0.5)))
		a = b


func _splatter(t: float) -> void:
	spray.visible = t >= 0.0 and t <= END+FLIGHT+0.5
	if not spray.visible:
		return
	var emitted := 0
	for i in BEADS:
		var angle := i*2.4
		var age := fposmod(t-0.011*i,0.52)
		var birth := t-age
		if birth < 0.0 or birth > END+FLIGHT:
			continue
		var speed := 0.48+0.96*fmod(0.625*i,1)
		var velocity := Vector3(cos(angle)*speed,1.18+1.18*fmod(i*0.376,1),sin(angle)*speed)
		var p := _path(1.0,birth) + velocity*age - Vector3.UP*(0.5*GRAVITY*age*age)
		if p.y < _landing.y:
			continue
		var tangent := (velocity-Vector3.UP*GRAVITY*age).normalized()
		var radius := 0.009+0.009*fmod(0.7*i,1)
		var axes := Basis(Quaternion(Vector3.UP,tangent))*Basis.from_scale(Vector3(radius,2.2*radius,radius))
		spray.multimesh.set_instance_transform(emitted,Transform3D(axes,p))
		emitted += 1
	spray.multimesh.visible_instance_count = emitted


func sample(t: float) -> void:
	_arc(t)
	_splatter(t)
	var pool := smoothstep(-0.02,1.48,t)*(1-smoothstep(3.02,3.73,t))
	mark.visible = t >= 0 and pool > 0.0
	mark.scale = Vector3.ONE * maxf(0.005,sqrt(pool))
	_ring.visible = t >= 0 and t < END+FLIGHT+0.23
	if _ring.visible:
		var u := fposmod(t*3.5,1.0)
		_ring.scale = Vector3(0.16+u,1-u,0.13+u*0.82)*maxf(0.001,sqrt(pool))
