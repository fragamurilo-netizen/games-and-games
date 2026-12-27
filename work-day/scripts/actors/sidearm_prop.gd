extends MeshInstance3D
## Adereço cenográfico original. Os materiais usam coordenadas locais para que
## o acabamento continue preso às peças durante a animação dos punhos.
const B = preload("res://scripts/actors/body/bones.gd")
const MOUTH := Vector3(0,0.076,0.189)
const LAYER := 1 << (CameraRig.PLAYER_LAYER - 1)
static var _body_mesh: ArrayMesh
static var _slide_mesh: ArrayMesh
static var _flash_mesh: ArrayMesh
static var _fleck_mesh: ArrayMesh
static var _smoke_mesh: ArrayMesh
static var _micro: Texture2D
var slide: MeshInstance3D
var flare: MeshInstance3D
var light: OmniLight3D
var fleck: MeshInstance3D
var smoke: MeshInstance3D
var _ejected := Transform3D.IDENTITY
var _vapor := Vector3.ZERO
var _started := false
var _smoke_material: StandardMaterial3D


func _init() -> void:
	if _body_mesh == null:
		_build()
	name = "Adereco"
	mesh = _body_mesh
	layers = LAYER
	slide = _piece(self,"Carcaca",_slide_mesh)
	slide.layers = LAYER
	fleck = _piece(self,"Fragmento",_fleck_mesh)
	fleck.top_level = true
	smoke = _piece(self,"Fumaca",_smoke_mesh)
	smoke.top_level = true
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke_material = StandardMaterial3D.new()
	_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_material.vertex_color_use_as_albedo = true
	_smoke_material.albedo_color = Color(0.72,0.78,0.83,0.0)
	smoke.material_override = _smoke_material


func add_flare(parent: Node3D) -> MeshInstance3D:
	flare = _piece(parent,"Clarao",_flash_mesh)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light = OmniLight3D.new()
	light.shadow_enabled = false
	light.omni_range = 1.45
	light.light_color = Color("ffb055")
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_volumetric_fog_energy = 0.0
	flare.add_child(light)
	return flare


static func _piece(parent: Node3D,label: String, shape: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = shape
	part.visible = false
	parent.add_child(part)
	return part


static func _xf(x: float,y: float,z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(x,y,z))


static func _profile(batch: MeshBatch, path: Array, width: float, material: Material, bevel: float, x := 0.0, trim: Material = null) -> void:
	# Perfil no plano de simetria. O chanfro tem material próprio para captar a luz lateral.
	var poly := PackedVector2Array()
	for i in range(0,path.size(),2):
		poly.append(Vector2(path[i],path[i+1]))
	batch.extrude(_xf(x,0,0).rotated_local(Vector3.UP,-PI/2),poly,width,material,Color.WHITE,bevel,trim)


static func _finish(color: String,roughness: float,metallic: float,fiber: float,grain: float) -> StandardMaterial3D:
	var mat := Mats.painted(Color(color),roughness,metallic,0.13).duplicate() as StandardMaterial3D
	if _micro == null:
		var detail := Image.create(64,64,false,Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				var u := float(x+y)*TAU/8.0
				var v := float(x-y)*TAU/8.0
				var grain_x := 0.15*sin(float(((x*263)^(y*97))%163))
				var normal := Vector3(0.28*(cos(u)+cos(v))+grain_x,0.28*(cos(u)-cos(v)),1).normalized()
				detail.set_pixel(x,y,Color(0.5+0.5*normal.x,0.5+0.5*normal.y,normal.z))
		detail.generate_mipmaps()
		_micro = ImageTexture.create_from_image(detail)
	mat.normal_enabled = true
	mat.normal_texture = _micro
	mat.normal_scale = grain
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(18,fiber,18)
	return mat


static func _build() -> void:
	var steel := _finish("4f5965",0.32,0.69,88,0.085)
	var grip := _finish("232832",0.73,0.12,18,0.92)
	var black := Mats.painted(Color("141922"),0.46,0.27)
	var trim := Mats.painted(Color("95a2a8"),0.24,0.71,0.19)
	var gold := Mats.painted(Color("d38945"),0.29,0.68,0.22)
	var lamp := Mats.emissive(Color("ffa643"),1.4)
	var frame := MeshBatch.new()
	_profile(frame,[-0.054,0.054,-0.057,0.034,-0.043,0.023,-0.041,-0.013,-0.063,-0.072,-0.058,-0.084,0.003,-0.078,0.022,-0.001,0.029,0.029,0.143,0.029,0.165,0.041,0.165,0.054],0.042,black,0.004)
	_profile(frame,[-0.068,-0.071,-0.065,-0.089,0.007,-0.082,0.011,-0.069],0.047,steel,0.003)
	for s: int in [-1,1]:
		_profile(frame,[-0.031,0.019,-0.034,-0.013,-0.052,-0.066,-0.002,-0.061,0.017,0.007,0.007,0.018],0.009,grip,0.002,0.021*s)
		for i in 4:
			var band := _xf(0.025*s,-0.057+0.014*i,-0.024+0.004*i).rotated_local(Vector3.RIGHT,0.31)
			frame.box(band,Vector3(0.002,0.0024,0.033),black)
		for pt: Vector2 in [Vector2(-0.022,0.009),Vector2(-0.034,-0.055)]:
			var stud := _xf(0.025*s,pt.y,pt.x).rotated_local(Vector3.BACK,-s*PI/2)
			frame.cyl(stud,0.0043,0.0038,0.0017,steel,Color.WHITE,10)
		_profile(frame,[0.073,0.045,0.084,0.034,0.139,0.034,0.154,0.045],0.002,steel,0.0006,0.021*s)
		_profile(frame,[0.012,0.045,0.017,0.032,0.046,0.029,0.051,0.042],0.006,steel,0.0014,0.021*s)
		frame.box_at(Vector3(0.024*s,0.037,0.031),Vector3(0.002,0.003,0.022),gold)
	frame.tube(PackedVector3Array([Vector3(0,-0.015,0.009),Vector3(0,-0.012,0.062),Vector3(0,-0.008,0.075),Vector3(0,0.014,0.082),Vector3(0,0.037,0.077)]),PackedFloat32Array([0.007,0.005,0.005,0.005,0.007]),black)
	_profile(frame,[0.032,0.033,0.032,0.018,0.037,0.009,0.045,0.006,0.039,0.022,0.044,0.033],0.012,steel,0.001)
	# Perfil frontal com anéis concêntricos, fundo e friso de cobre.
	var bore := _xf(0,0.076,0.122).rotated_local(Vector3.RIGHT,PI/2)
	frame.cyl(bore,0.014,0.014,0.064,steel,Color.WHITE,20)
	frame.cyl(bore.translated_local(Vector3(0,0.063,0)),0.0146,0.0135,0.004,trim,Color.WHITE,20)
	frame.cyl(bore.translated_local(Vector3(0,0.067,0)),0.010,0.010,0.0004,black,Color.WHITE,20)
	frame.cyl(_xf(0,0.049,0.113).rotated_local(Vector3.RIGHT,PI/2),0.008,0.008,0.063,black)
	_body_mesh = frame.commit()
	var top := MeshBatch.new()
	_profile(top,[-0.057,0.054,-0.057,0.083,-0.047,0.098,0.164,0.098,0.178,0.089,0.178,0.054],0.046,steel,0.004,0.0,trim)
	top.rbox(_xf(0,0.099,0.063),Vector3(0.031,0.004,0.061),0.0015,black)
	top.rbox(_xf(0,0.101,0.065),Vector3(0.026,0.004,0.047),0.0014,steel)
	for s: int in [-1,1]:
		# Recortes e marcas abstratas. Sem logotipos ou nomes de fabricantes.
		for i in 7:
			var notch := _xf(s*0.023,0.075,-0.045+0.007*i).rotated_local(Vector3.RIGHT,-0.28)
			top.box(notch,Vector3(0.002,0.032,0.0026),black)
		for i in 3:
			var slash := _xf(s*0.023,0.078,0.121+0.011*i).rotated_local(Vector3.RIGHT,0.43)
			top.box(slash,Vector3(0.002,0.021,0.005),black)
		top.box_at(Vector3(0.023*s,0.064,0.073),Vector3(0.0017,0.003,0.107),gold)
		_profile(top,[0.052,0.095,0.057,0.077,0.097,0.077,0.103,0.095],0.002,black,0.0006,0.023*s)
		_profile(top,[0.058,0.094,0.061,0.081,0.093,0.081,0.096,0.094],0.002,trim,0.0005,0.024*s)
		top.box_at(Vector3(0.0235*s,0.076,0.161),Vector3(0.002,0.038,0.006),gold)
		top.rbox(_xf(s*0.011,0.103,-0.035),Vector3(0.011,0.014,0.019),0.002,black)
		top.box_at(Vector3(s*0.01,0.104,-0.045),Vector3(0.004,0.004,0.002),lamp)
	top.rbox(_xf(0,0.105,0.147),Vector3(0.011,0.015,0.02),0.002,black)
	top.box_at(Vector3(0,0.105,0.146),Vector3(0.012,0.006,0.012),lamp)
	_slide_mesh = top.commit()
	var fleck_batch := MeshBatch.new()
	fleck_batch.cyl(_xf(0,-0.011,0),0.0061,0.0061,0.022,gold,Color.WHITE,12)
	fleck_batch.cyl(_xf(0,-0.013,0),0.0066,0.0066,0.002,trim,Color.WHITE,12)
	_fleck_mesh = fleck_batch.commit()
	_build_flash()


static func _build_flash() -> void:
	var flare_batch := MeshBatch.new()
	var core := Mats.emissive(Color("fff7ce"),5.8)
	var flame := Mats.emissive(Color("ff861b"),2.8)
	for i in 10:
		var axis := Basis(Vector3.BACK,i*2.398)*Basis(Vector3.RIGHT,0.56+0.098*i)
		var length := 0.061 + (i%4)*0.026
		flare_batch.cyl(Transform3D(axis,Vector3(0,0,0.031)),0.016,0.0004,length,flame,Color.WHITE,5)
	flare_batch.sphere(_xf(0,0,0.054),Vector3(0.041,0.036,0.071),core,Color.WHITE,5,11)
	flare_batch.cyl(_xf(0,0,0.062).rotated_local(Vector3.RIGHT,PI/2),0.028,0.001,0.163,core)
	_flash_mesh = flare_batch.commit()
	var wisps := MeshBatch.new()
	for i in 6:
		var point := _xf(0.019*sin(1.8*i),0.019*i,0.031*i)
		wisps.sphere(point,Vector3(0.055,0.049,0.065)*(1-0.085*i),Mats.vertex_colored(0.91),Color(1,1,1,0.82-0.1*i),4,8)
	_smoke_mesh = wisps.commit()


func perform(w: Worker,age: float) -> void:
	var a := w.anim
	var act := a.confront
	var right := a.sk.global_transform * a.sk.get_bone_global_pose(B.MAO_D)
	var palm := right * act.grip_offset(a.H)
	var orient := w.global_basis * Basis(Vector3.UP,deg_to_rad(act.gun_yaw)) * Basis(Vector3.RIGHT,deg_to_rad(act.gun_pitch)) * Basis(Vector3.BACK,deg_to_rad(act.gun_roll))
	var scale_in := 0.88+0.12*act.weight
	visible = act.weight > 0.16
	global_transform = Transform3D(orient.scaled(Vector3.ONE * scale_in),palm)
	slide.visible = true
	slide.position.z = -0.033 * _pulse(act.relative,0.0,0.037,0.061,0.142)
	_shape_hand(a,act.relative)
	if act.relative < 0.0:
		flare.hide()
		return
	if not _started:
		_started = true
		_ejected = Transform3D(orient,palm + orient*Vector3(-0.026,0.091,0.075))
		_vapor = palm + orient*MOUTH
	flare.visible = age < 0.11
	if flare.visible:
		var brightness := 1.0 - smoothstep(0.022,0.111,age)
		var length := (0.23 + 0.77*brightness)
		flare.global_transform = Transform3D(orient * Basis(Vector3.BACK,age*17.0) * Basis.from_scale(Vector3(brightness,brightness,length)),palm + orient*MOUTH)
		light.light_energy = 1.55 * brightness
	_fly(age)


func _fly(t: float) -> void:
	# O adereço acompanha a mão. Os elementos soltos preservam o espaço do disparo.
	var basis := _ejected.basis
	var now := maxf(0,t-0.033)
	var age := minf(now,0.77)
	fleck.visible = now > 0.0 and t < 1.45
	if fleck.visible:
		var velocity := basis * Vector3(-1.28,1.36,-0.29)
		var p := _ejected.origin + age*velocity + Vector3.DOWN*(4.905*age*age)
		if p.y < 0.031:
			var hit := (velocity.y + sqrt(velocity.y*velocity.y+19.62*maxf(0,_ejected.origin.y-0.031)))/9.81
			var rebound := maxf(0,now-hit)
			p = _ejected.origin + velocity*(hit+minf(0.27,rebound)*0.38)
			p.y = 0.031 + maxf(0,1.11*rebound - 4.905*rebound*rebound)
		fleck.global_transform = Transform3D(basis*Basis(Vector3.FORWARD,age*38.8)*Basis(Vector3.RIGHT,age*24.2),p)
	smoke.visible = t > 0.055 and t < 0.68
	if smoke.visible:
		var build := smoothstep(0.043,0.21,t)
		var expand := 0.45 + t * 1.9
		smoke.global_transform = Transform3D(basis.scaled(Vector3.ONE*expand),_vapor + basis*Vector3(0.021*sin(t*11),t*t*0.58,0.038+0.092*build))
		_smoke_material.albedo_color.a = 0.19*build*(1.0-smoothstep(0.14,0.68,t))


static func _pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t) * (1.0-smoothstep(c,d,t))


func _shape_hand(a: HumanAnimator,t: float) -> void:
	if not a.face_on or a.lod > 0 or a.sk.get_bone_count() < B.TOTAL:
		return
	var flex := _pulse(t,-0.28,-0.018,0.099,0.44)
	var support := _pulse(t,-0.95,-0.54,0.74,1.68)
	var hand := global_transform.affine_inverse() * a.sk.global_transform
	var right := hand * a.sk.get_bone_global_pose(B.MAO_D)
	var left := hand * a.sk.get_bone_global_pose(B.MAO_E)
	var amount := a.confront.weight
	# O indicador descansa junto à lateral. No evento ele flexiona e volta.
	var base := Vector3(-0.039,0.018,0.056).lerp(Vector3(-0.021,0.013,0.052),flex)
	var tip := Vector3(-0.041,0.019,0.087).lerp(Vector3(-0.001,0.011,0.059),flex)
	var pad := Vector3(-0.040,0.016,0.126).lerp(Vector3(0.003,0.013,0.039),flex)
	_finger(a,right,-1,1,[base,tip,pad],amount)
	_finger(a,left,1,0,[Vector3(0.049,-0.014,-0.052),Vector3(0.048,0.009,-0.024),Vector3(0.039,0.016,0.003)],amount*support)
	for f in range(2,5):
		var y := -0.024 - 0.019*(f-2)
		var z := 0.034 - 0.009*(f-2)
		_finger(a,right,-1,f,[Vector3(-0.006,y,z),Vector3(0.014,y,z-0.002),Vector3(0.027,y,z-0.018)],amount)
	for f in range(1,5):
		var y := -0.029 - 0.018*(f-1)
		var z := 0.063 - 0.006*(f-1)
		_finger(a,left,1,f,[Vector3(0.012,y,z),Vector3(-0.013,y,z-0.002),Vector3(-0.031,y,z-0.009)],amount*support)


static func _finger(a: HumanAnimator, wrist: Transform3D, side: int, finger: int, points: Array, strength: float) -> void:
	# Resolve a cadeia no referencial do objeto. Comprimentos e abertura
	# permanecem específicos de cada esqueleto e de suas proporções.
	if strength < 0.01:
		return
	var frame := wrist.orthonormalized()
	for segment in 3:
		var index := B.finger(side,finger,segment)
		frame = frame * a.sk.get_bone_rest(index)
		var link := index+1 if segment != 2 else index
		var forward := a.sk.get_bone_rest(link).origin.normalized()
		var direction := frame.basis.inverse()*frame.origin.direction_to(points[segment])
		if direction.length_squared() < 0.4:
			break
		var rest := a.sk.get_bone_pose_rotation(index)
		var turn := Quaternion(forward,direction.normalized())
		var ratio := minf(1.0,1.76/maxf(turn.get_angle(),0.01))
		var pose := rest.slerp(Quaternion.IDENTITY.slerp(turn,ratio),strength)
		a.sk.set_bone_pose_rotation(index,pose)
		frame.basis *= Basis(pose)
