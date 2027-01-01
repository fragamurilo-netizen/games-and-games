extends SceneTree
## godot --headless -s res://tools/arena_optics_probe.gd
## As duas fontes permanecem na arena quando o atleta gira.
const Pool := preload("res://scripts/ui/fight2d/canvas_shadows.gd")
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Shutter := preload("res://scripts/ui/fight2d/fight_shutter.gd")
class Sample extends Pool:
	var starts := PackedVector3Array()
	var ends := PackedVector3Array()
	var tapers := PackedFloat32Array()

	func _capsule(a: Vector3,b: Vector3,r: float,d: Vector2) -> void:
		starts.append(a)
		ends.append(b)
		tapers.append(_taper)
		super(a,b,r,d)


var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _light() -> void:
	var pool := Sample.new()
	pool.setup(true)
	var p := PackedVector3Array()
	p.resize(J.COUNT)
	var origin := Vector3(5.,0.,-2.)
	var axis := Basis.from_euler(Pool.KEY_ANGLES * (PI/180.0)).z
	for angle: float in [-2.1,0.,.74,PI]:
		var rot := Basis(Vector3.UP,angle)
		var space := Transform3D(rot,origin)
		var base := Vector3(4.,1.6,-.64)
		var top := Vector3(2.,3.7,.6)
		p.fill(space.affine_inverse()*base)
		p[J.NECK] = space.affine_inverse()*top
		pool.starts.clear()
		pool.ends.clear()
		pool.tapers.clear()
		pool.project_pose(p,1.,rot,origin)
		var n := Pool.BONES.size()
		_check(pool.starts.size()==n*3,"Faltou projeção de algum segmento")
		if pool.starts.size()!=n*3:
			continue
		for b in 3:
			var i := b*n
			_check(pool.tapers[i]>.5 and pool.tapers[i]<1.,"Penumbra abre no pescoço")
			for k in 2:
				var v := base if k==0 else top
				var hit := space*(pool.starts[i] if k==0 else pool.ends[i])
				var light := [Vector3.UP,axis,Pool.SIDE_LAMP-v][b] as Vector3
				var shadow := v-light*(v.y/light.y)
				hit.y = 0.
				_check(hit.distance_to(shadow)<.0001,"Deslocamento da sombra após girar")
	for b in 3:
		var low := Pool._end(b,1.,.29)
		var high := Pool._end(b,5.,.29)
		_check(low.x<high.x and low.y>high.y, "Penumbra e densidade com a altura")
	pool.free()


func _motion() -> void:
	for hz: float in [24.,30.,60.,120.]:
		var camera := Shutter.new()
		var p := PackedVector3Array()
		p.resize(J.COUNT)
		var rot := Transform3D(Basis(Vector3.UP,.79),Vector3(2.,0.,5.))
		for id: int in Shutter.TIPS:
			camera.clear()
			p.fill(Vector3.ZERO)
			camera.sample(0,.17,.44,p,rot,1.,1./hz)
			_check(camera.displacement.is_zero_approx(),"Primeiro quadro")
			p[id] = Vector3.RIGHT*24./hz
			camera.sample(0,.27,.44,p,rot,1.,1./hz)
			_check(camera.displacement.is_equal_approx(rot.basis.x*24.*Shutter.EXPOSURE),"Exposição por segundo")
			p[id] *= 2.
			camera.sample(0,.44,.44,p,rot,1.,1./hz)
			_check(camera.displacement.is_zero_approx(),"Pausa exata no contato")
			p[id] *= 1.5
			camera.sample(1,.62,.44,p,rot,1.,1./hz)
			_check(camera.displacement.is_zero_approx(),"Mudança de atacante")
			p[id] += Vector3.RIGHT*24./hz
			camera.sample(1,.12,.44,p,rot,1.,1./hz)
			_check(camera.displacement.is_zero_approx(),"Busca na reprise")
			camera.sample(1,.2,.44,p,rot,1.,0.)
			_check(camera.displacement.is_zero_approx(),"Sem tempo decorrido")


func _focus() -> void:
	var center := Vector3(2.0,4.0,-3.0)
	var forward := Vector3.FORWARD
	var a := {"rig":{"height_k":1.0}, "frame_head":center, "frame_hip":center}
	var b := {"rig":{"height_k":1.15}, "frame_head":center+forward*2.0, "na_glove":center+forward*3.0}
	for yaw in [-.75,0.,.8]:
		var axis := forward.rotated(Vector3.UP,yaw)
		var reach := FightView3D.focus_room([a,b],center,axis)
		_check(is_equal_approx(reach,3.0*cos(yaw)+.43*1.15),"Proteger a luva no plano de fundo")
		_check(is_equal_approx(reach,FightView3D.focus_room([b,a],center,axis)),"Inverter os cantos")
		_check(is_equal_approx(FightView3D.focus_room([a,b],center,-axis),.74),"Foco no contracampo")
	_check(is_zero_approx(FightView3D.focus_room([],center,forward)),"Sem atleta no quadro")


func _initialize() -> void:
	_focus()
	_light()
	_motion()
	print("Ótica e sombra de arena · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures>0))
