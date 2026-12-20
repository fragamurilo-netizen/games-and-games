extends Node3D
## Cupê da garagem, frente em +Z. A malha é vazada nas portas e nas caixas
## de roda. A posição do carro e a animação inteira derivam do mesmo relógio.
const RADIUS := 0.321
const AXLE := 1.307
const OPEN_ANGLE := 1.14
const SEAT := Vector3(0.392,0.04,0.10)
const EYE := Vector3(0.392,1.191,0.05)
const DIRECTION := Vector3.BACK
const HINGE_Z := 0.855
const REAR_Z := -0.324

var _parked := Transform3D.IDENTITY
var _doors := {}
var _wheels: Array[MeshInstance3D] = []
var _beams: Array[SpotLight3D] = []
var _chassis := Node3D.new()
var _running := false
var _paint := _material("ad2531",0.25,0.39)
var _glass := _material("84b4ca",0.14)
var _metal := _material("ccd3d6",0.26,0.68)
var _rubber := _material("191a20",0.83)
var _dark := _material("292a31",0.49)
var _hide := _material("875040",0.60)
var _led := _material("c8e6f7",0.14,0.38)
var _rear := _material("9d1020",0.27)
var _dash := _material("55ccef",0.23)


static func _material(hex: String, rough: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metallic
	return m


func build(parked: Transform3D) -> void:
	name = "Carro"
	_parked = parked
	transform = parked
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.96
	_paint.clearcoat_roughness = 0.16
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.albedo_color.a = 0.25
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for m: StandardMaterial3D in [_led,_rear,_dash]:
		m.emission_enabled = true
		m.emission = m.albedo_color
	_chassis.name = "Carroceria"
	add_child(_chassis)
	var mb := MeshBatch.new()
	_shell(mb)
	_face(mb)
	_interior(mb)
	for side: int in [-1,1]:
		_door(side)
		_wheel_pair(side)
	_mesh(mb,_chassis,"Monobloco")
	set_running(false)


func set_door(side: int, amount: float) -> void:
	var hinge: Node3D = _doors[side]
	hinge.rotation.y = -side*OPEN_ANGLE*clampf(amount,0,1)


func set_running(on: bool) -> void:
	_running = on
	_led.emission_energy_multiplier = 3.4 if on else 0.0
	_rear.emission_energy_multiplier = 1.3 if on else 0.0
	_dash.emission_energy_multiplier = 1.4 if on else 0.0
	for light in _beams:
		light.visible = on


func depart(progress: float) -> Dictionary:
	var p := clampf(progress,0.0,1.0)
	var opening := smoothstep(0.02,0.17,p)*(1.0-smoothstep(0.39,0.50,p))
	var enter := smoothstep(0.16,0.38,p)
	set_door(1,opening)
	set_door(-1,0)
	if _running != (p >= 0.46):
		set_running(p >= 0.46)
	var u := clampf((p-0.57)/0.43,0,1)
	var distance := 10.0*u*u*(1.6-0.6*u)
	transform = _parked.translated_local(DIRECTION*distance)
	for wheel in _wheels:
		wheel.rotation.x = distance/RADIUS
	# Breve balanço ao ligar o motor, transferência do peso ao arrancar.
	var start := smoothstep(0.46,0.48,p)*(1.0-smoothstep(0.48,0.56,p))
	_chassis.position.y = 0.006*sin((p-0.46)*211)*start
	_chassis.rotation.x = -0.015*smoothstep(0,0.17,u)*(1-smoothstep(0.22,0.83,u))
	_rear.emission_energy_multiplier = (2.7 if u == 0 else 0.74) if _running else 0.0
	var world := global_transform if is_inside_tree() else transform
	var shell := world*_chassis.transform
	return {"door":opening,"seat":shell*SEAT,"enter":enter,"eye":shell*EYE,
		"forward":shell.basis*DIRECTION,"distance":distance}


## Prévia estática da mesma geometria para uma montagem sem HomeView.
func bake_into(batch: MeshBatch) -> void:
	_bake(self,Transform3D.IDENTITY,batch)


func _bake(node: Node3D, parent: Transform3D, batch: MeshBatch) -> void:
	var xf := parent*node.transform
	if node is MeshInstance3D:
		batch.append_mesh(xf,node.mesh)
	for child: Node3D in node.get_children():
		_bake(child,xf,batch)


func _mesh(mb: MeshBatch, parent: Node3D, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mb.commit()
	parent.add_child(node)
	return node


func _box(mb: MeshBatch, pos: Vector3, size: Vector3, mat: Material, radius := 0.01, pitch := 0.0) -> void:
	mb.rbox(Transform3D(Basis(Vector3.RIGHT,pitch),pos),size,minf(radius,size[size.min_axis_index()]*0.48),mat)


func _line(mb: MeshBatch, coords: Array, radius: float, mat: Material, steps := 8) -> void:
	var widths := PackedFloat32Array()
	widths.resize(coords.size())
	widths.fill(radius)
	mb.tube(PackedVector3Array(coords),widths,mat,steps)


func _oval(mb: MeshBatch, pos: Vector3, size: Vector3, mat: Material) -> void:
	mb.sphere(Transform3D(Basis.IDENTITY,pos),size,mat,Color.WHITE,6,16)


func _belt(z: float) -> float:
	return 0.941-0.053*z-0.022*z*z


func _width(z: float) -> float:
	return 0.884+0.022*smoothstep(0.74,1.34,absf(z))-0.127*smoothstep(1.62,2.22,absf(z))


func _flank(mb: MeshBatch, side: int, sections: Array) -> void:
	var rings := []
	for section: Vector2 in sections:
		var z := section.x
		var low := section.y
		var top := _belt(z)
		var w := _width(z)
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.040,0),Vector2(-0.012,0.07),Vector2(-0.004,0.28),
				Vector2(-0.010,0.65),Vector2(0.002,0.77),Vector2(0,0.83),Vector2(-0.025,0.942),Vector2(-0.070,1)]:
			ring.append(Vector3((w+p.x)*side,lerpf(low,top,p.y),z))
		rings.append(ring)
	mb.loft(rings,_paint,false,false,Color.WHITE,[],Vector3.RIGHT*side)


func _shell(mb: MeshBatch) -> void:
	_box(mb,Vector3(0,0.217,0),Vector3(1.388,0.146,3.92),_rubber,0.046)
	_box(mb,Vector3(0,0.238,0.038),Vector3(1.71,0.119,1.89),_dark,0.039)
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var sections := [Vector2(REAR_Z if end == -1 else HINGE_Z,0.227),Vector2(0.91*end,0.227)]
			var arch := [Vector3(0.864*side,0.222,end*(AXLE-0.372))]
			for i in 21:
				var angle := PI*float(i)/20
				var z := end*(AXLE-0.369*cos(angle))
				var y := RADIUS+0.369*sin(angle)
				sections.append(Vector2(z,y))
				arch.append(Vector3((_width(z)-0.016)*side,y,z))
			arch.append(Vector3(0.864*side,0.222,end*(AXLE+0.372)))
			_line(mb,arch,0.023,_rubber)
			for k in range(1,arch.size()):
				var p: Vector3 = arch[k-1]
				var q: Vector3 = arch[k]
				var center := Vector3(0.681*side,RADIUS,AXLE*end)
				var inner_p := Vector3(center.x,p.y,p.z)
				var inner_q := Vector3(center.x,q.y,q.z)
				mb.quad(p,q,inner_q,inner_p,inner_p.direction_to(center),_rubber)
				mb.tri(inner_p,inner_q,center,Vector3.RIGHT*side,_rubber)
			sections.append_array([Vector2(1.703*end,0.227),Vector2(1.835*end,0.235),
				Vector2(1.96*end,0.254),Vector2(2.035*end,0.27),Vector2(2.087*end,0.28)])
			_flank(mb,side,sections)
		_line(mb,[Vector3(0.838*side,0.204,-0.92),Vector3(0.876*side,0.192,0),Vector3(0.838*side,0.204,0.92)],0.047,_paint)
		_line(mb,[Vector3(0.879*side,0.182,-0.9),Vector3(0.899*side,0.173,0.84)],0.014,_metal)
		# A coluna B é fixa. A janela triangular e a coluna traseira fecham a cabine.
		var l := Vector3(0.808*side,_belt(REAR_Z),REAR_Z)
		var h := Vector3(0.643*side,1.393,REAR_Z)
		var r := Vector3(0.787*side,0.968,-1.449)
		var t := Vector3(0.635*side,1.338,-0.913)
		mb.quad(l,h,t,r,Vector3.RIGHT*side,_glass)
		_line(mb,[l,h],0.043,_dark)
		_line(mb,[l,r,t,h],0.022,_dark)
		var endcap := Vector3(0.815*side,0.964,-1.735)
		mb.tri(t,r,endcap,Vector3.RIGHT*side,_paint)
		_line(mb,[t,endcap],0.066,_paint)
		_line(mb,[Vector3(0.790*side,0.884,0.872),Vector3(0.637*side,1.366,0.27)],0.037,_paint)
		_line(mb,[Vector3(0.802*side,0.958,-1.47),Vector3(0.802*side,0.955,REAR_Z)],0.012,_metal)
	# Perfis transversais do capô e da tampa traseira.
	for end: int in [-1,1]:
		var deck := []
		var seam := []
		for i in 12:
			var z := end*lerpf(0.855 if end == 1 else 1.67,2.087,float(i)/11)
			var h := _belt(z)
			var w := _width(z)-0.070
			var ring := PackedVector3Array()
			for k in range(-7,8):
				var x := k/7.0
				var y := h+0.065*(1-x*x)+0.023*exp(-pow((absf(x)-0.705)*9,2))
				ring.append(Vector3(w*x,y,z))
			seam.append(ring[12])
			deck.append(ring)
		mb.loft(deck,_paint,false,false,Color.WHITE,[],Vector3.UP)
		# A dobra da chapa cobre o desnível entre o centro do capô e o para-choque.
		var lip: PackedVector3Array = deck.back()
		for j in range(1,lip.size()):
			var a := lip[j-1]
			var b := lip[j]
			mb.quad(a,b,b+Vector3.DOWN*0.098,a+Vector3.DOWN*0.098,Vector3.BACK*end,_paint)
		_line(mb,seam,0.004,_dark)
		for i in seam.size():
			seam[i].x = -seam[i].x
		_line(mb,seam,0.004,_dark)
	# Vidros arqueados, teto com coroa suave e forro opaco por baixo.
	_canopy(mb,[Vector3(0.884,0.881,0.789),Vector3(0.677,1.077,0.738),
		Vector3(0.45,1.258,0.679),Vector3(0.27,1.368,0.64)],_glass)
	_canopy(mb,[Vector3(-0.909,1.339,0.639),Vector3(-1.24,1.213,0.699),
		Vector3(-1.676,0.963,0.799)],_glass)
	var roof := [Vector3(0.285,1.36,0.654),Vector3(0.173,1.39,0.656),Vector3(-0.27,1.404,0.659),
		Vector3(-0.645,1.386,0.654),Vector3(-0.929,1.335,0.644),Vector3(-1.02,1.313,0.645)]
	_canopy(mb,roof,_paint)
	var lining := []
	for profile: Vector3 in roof:
		lining.append(profile-Vector3(0,0.023,0.011))
	_canopy(mb,lining,_dark)
	_box(mb,Vector3(0,0.849,0.853),Vector3(1.53,0.091,0.149),_dark,0.041)
	_oval(mb,Vector3(0,0.851,0.857),Vector3(0.811,0.093,0.128),_dark)
	_line(mb,[Vector3(-0.804,0.894,0.865),Vector3(0,0.951,0.88),Vector3(0.804,0.894,0.865)],0.029,_dark)


func _canopy(mb: MeshBatch, sections: Array, mat: Material) -> void:
	var rings := []
	var rim := []
	for section: Vector3 in sections:
		var ring := PackedVector3Array()
		for i in range(-8,9):
			var f := i/8.0
			ring.append(Vector3(f*section.z,section.y+0.057*(1-f*f),section.x))
		rings.append(ring)
		rim.append(ring[0])
	if mat == _dark:
		mb.loft(rings,mat,false,false,Color.WHITE,[],Vector3.DOWN)
		return
	mb.loft(rings,mat,false,false,Color.WHITE,[],Vector3.UP)
	_line(mb,rim,0.023,_paint)
	for i in rim.size():
		rim[i].x = -rim[i].x
	_line(mb,rim,0.023,_paint)


func _face(mb: MeshBatch) -> void:
	# Para-choque e painel traseiro, com as extremidades unidas às laterais.
	for end: int in [-1,1]:
		var h := _belt(end*2.087)
		_box(mb,Vector3(0,h*0.5+0.13,2.014*end),Vector3(1.639,h-0.185,0.194),_paint,0.09)
		_box(mb,Vector3(0,0.232,2.027*end),Vector3(1.578,0.098,0.201),_rubber,0.044)
		_box(mb,Vector3(0,0.205,2.078*end),Vector3(1.645,0.036,0.117),_dark,0.016)
		_box(mb,Vector3(0,h-0.004,2.049*end),Vector3(1.466,0.08,0.103),_paint,0.038)
		# Placa em relevo com faixa, rebites e marcação geométrica.
		_box(mb,Vector3(0,0.43,2.142*end),Vector3(0.412,0.124,0.027),_metal)
		mb.box_at(Vector3(0,0.478,2.158*end),Vector3(0.402,0.019,0.005),_dark)
		for x: float in [-0.19,0.19]:
			_oval(mb,Vector3(x,0.424,2.155*end),Vector3(0.008,0.008,0.005),_rubber)
		# Monograma WD e série da garagem, sem depender de uma fonte 3D.
		var strokes := [
			[Vector2(0,1),Vector2(0.18,0),Vector2(0.5,0.46),Vector2(0.82,0),Vector2(1,1)],
			[Vector2(0,0),Vector2(0,1),Vector2(0.66,1),Vector2(1,0.74),Vector2(1,0.22),Vector2(0.67,0),Vector2(0,0)],
			[Vector2(0,1),Vector2(1,1),Vector2(1,0.55),Vector2(0,0.38),Vector2(0,0),Vector2(1,0)],
			[Vector2(0,0.743),Vector2(0.6,1),Vector2(0.6,0)],
			[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1)],
			[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1)]]
		for i in strokes.size():
			var points := []
			for q: Vector2 in strokes[i]:
				points.append(Vector3(end*((i-2.5)*0.052+(q.x-0.5)*0.029),0.388+q.y*0.057,2.159*end))
			_line(mb,points,0.0045,_rubber,5)
	# Entrada trapezoidal, régua central e tomadas laterais.
	var grille := PackedVector2Array([Vector2(-0.522,0.294),Vector2(0.522,0.294),
		Vector2(0.414,0.554),Vector2(-0.414,0.554)])
	mb.extrude(Transform3D(Basis.IDENTITY,Vector3(0,0,2.117)),grille,0.016,_rubber,Color.WHITE,0.007)
	for i in 6:
		var y := 0.307+0.043*i
		mb.box_at(Vector3(0,y,2.13),Vector3(0.997-0.034*i,0.013,0.011),_dark)
	_box(mb,Vector3(0,0.627,2.109),Vector3(1.334,0.094,0.042),_rubber)
	_line(mb,[Vector3(-0.468,0.65,2.136),Vector3(0,0.606,2.137),Vector3(0.468,0.65,2.136)],0.010,_metal)
	_line(mb,[Vector3(-0.064,0.661,2.145),Vector3(-0.024,0.591,2.145),Vector3(0,0.635,2.145),
		Vector3(0.024,0.591,2.145),Vector3(0.064,0.661,2.145)],0.011,_metal)
	_box(mb,Vector3(0,0.768,-2.107),Vector3(1.553,0.157,0.036),_dark)
	_box(mb,Vector3(0,0.787,-2.128),Vector3(1.526,0.027,0.012),_rear)
	_box(mb,Vector3(0,0.991,-2.052),Vector3(1.429,0.038,0.148),_paint,0.019)
	for side: int in [-1,1]:
		_box(mb,Vector3(0.621*side,0.4,2.105),Vector3(0.253,0.159,0.047),_rubber,0.023)
		for k in 3:
			mb.box_at(Vector3(0.627*side,0.347+k*0.05,2.132),Vector3(0.202,0.012,0.014),_metal if k == 1 else _dark)
		_box(mb,Vector3(0.588*side,0.63,2.096),Vector3(0.388,0.149,0.085),_dark,0.039)
		for x: float in [0.545,0.685]:
			_oval(mb,Vector3(side*x,0.62,2.135),Vector3(0.055,0.049,0.023),_metal)
			_oval(mb,Vector3(side*x,0.62,2.153),Vector3(0.034,0.03,0.012),_led)
		_line(mb,[Vector3(side*0.42,0.598,2.147),Vector3(side*0.45,0.668,2.147),
			Vector3(side*0.777,0.688,2.136),Vector3(side*0.831,0.68,1.96)],0.012,_led)
		_box(mb,Vector3(side*0.614,0.748,-2.13),Vector3(0.289,0.098,0.026),_rear)
		for k in 3:
			mb.box_at(Vector3((0.543+k*0.077)*side,0.748,-2.141),Vector3(0.017,0.085,0.014),_dark)
		_oval(mb,Vector3(0.61*side,0.226,-2.105),Vector3(0.089,0.062,0.069),_metal)
		_oval(mb,Vector3(0.61*side,0.226,-2.133),Vector3(0.076,0.049,0.056),_rubber)
		var light := SpotLight3D.new()
		_chassis.add_child(light)
		light.position = Vector3(0.612*side,0.636,2.185)
		light.rotation = Vector3(-0.14,PI+side*0.091,0)
		light.light_color = Color("deedff")
		light.light_energy = 2.7
		light.spot_range = 10
		light.spot_angle = 29
		light.spot_angle_attenuation = 0.84
		_beams.append(light)


func _interior(mb: MeshBatch) -> void:
	# Banco traseiro bipartido, túnel central e bancos dianteiros com abas.
	_box(mb,Vector3(0,0.421,-0.773),Vector3(1.304,0.174,0.468),_hide,0.067)
	_box(mb,Vector3(0,0.707,-1.067),Vector3(1.318,0.598,0.181),_hide,0.074,-0.18)
	_box(mb,Vector3(0,0.843,-1.371),Vector3(1.508,0.171,0.574),_dark,0.068)
	for side: int in [-1,1]:
		var x := 0.392*side
		_box(mb,Vector3(x,1.027,-1.142),Vector3(0.246,0.137,0.121),_hide,0.043)
		_box(mb,Vector3(x,0.357,0.116),Vector3(0.444,0.161,0.508),_rubber,0.043)
		_box(mb,Vector3(x,0.455,0.109),Vector3(0.485,0.095,0.501),_hide,0.042)
		_box(mb,Vector3(x,0.741,-0.132),Vector3(0.468,0.588,0.139),_hide,0.066,-0.126)
		for k: int in [-1,1]:
			_oval(mb,Vector3(x+0.203*k,0.728,-0.058),Vector3(0.058,0.269,0.072),_hide)
			_oval(mb,Vector3(x+0.217*k,0.477,0.117),Vector3(0.041,0.059,0.227),_hide)
			_line(mb,[Vector3(x+0.18*k,0.521,0.012),Vector3(x+0.18*k,0.758,-0.017),
				Vector3(x+0.16*k,0.981,-0.076)],0.004,_metal)
			_line(mb,[Vector3(x+0.065*k,0.971,-0.166),Vector3(x+0.065*k,1.146,-0.19)],0.011,_metal)
		_box(mb,Vector3(x,1.117,-0.185),Vector3(0.261,0.205,0.142),_hide,0.056,-0.077)
		for i in 3:
			_line(mb,[Vector3(x-0.132,0.607+i*0.089,-0.034-i*0.011),
				Vector3(x+0.132,0.607+i*0.089,-0.034-i*0.011)],0.003,_dark)
	_box(mb,Vector3(0,0.418,0.307),Vector3(0.239,0.297,1.123),_dark,0.05)
	_box(mb,Vector3(0,0.581,-0.024),Vector3(0.225,0.103,0.43),_hide,0.037)
	_box(mb,Vector3(0,0.586,0.42),Vector3(0.191,0.051,0.341),_metal,0.016)
	_box(mb,Vector3(0,0.613,0.418),Vector3(0.135,0.03,0.22),_rubber)
	_box(mb,Vector3(0,0.682,0.412),Vector3(0.08,0.138,0.093),_dark,0.032,-0.18)
	# Painel, volante de três raios, mostradores, difusores e navegador.
	_box(mb,Vector3(0,0.719,0.832),Vector3(1.586,0.288,0.414),_dark,0.092)
	_box(mb,Vector3(0,0.717,0.637),Vector3(1.492,0.032,0.046),_metal,0.009)
	for x: float in [0.688,-0.241,-0.659]:
		_box(mb,Vector3(x,0.778,0.632),Vector3(0.126,0.064,0.034),_rubber)
		for j in 3:
			mb.box_at(Vector3(x,0.76+0.019*j,0.611),Vector3(0.105,0.004,0.009),_metal)
	_box(mb,Vector3(0.392,0.824,0.682),Vector3(0.446,0.196,0.212),_rubber,0.059)
	for x: float in [0.491,0.296]:
		var dial := []
		for k in 27:
			var a := TAU*(0.85*k/26-0.42)
			var radial := Vector3(sin(a),cos(a),0)
			var center := Vector3(x,0.829,0.57)
			dial.append(center+radial*0.072)
			if k%2 == 0:
				_line(mb,[center+radial*0.056,center+radial*0.065],0.0021,_metal,5)
		_line(mb,dial,0.0037,_dash)
		_line(mb,[Vector3(x,0.829,0.567),Vector3(x-0.049,0.812,0.567)],0.0042,_rear)
	var hub := Vector3(0.392,0.752,0.421)
	var ring := []
	for i in 41:
		var a := TAU*i/40
		ring.append(hub+Vector3(0.173*sin(a),0.161*cos(a),0.056*cos(a)))
	_line(mb,ring,0.018,_rubber,12)
	_box(mb,hub,Vector3(0.141,0.112,0.093),_dark,0.035,0.323)
	_line(mb,[hub+Vector3(-0.155,0,0),hub+Vector3(0,-0.029,0),hub+Vector3(0.155,0,0)],0.021,_dark)
	_line(mb,[hub,hub+Vector3(0,-0.153,-0.05)],0.021,_metal)
	_oval(mb,hub+Vector3(0,0.011,-0.045),Vector3(0.024,0.024,0.005),_metal)
	_box(mb,Vector3(0,0.81,0.608),Vector3(0.323,0.207,0.056),_rubber,0.015)
	mb.box_at(Vector3(0,0.812,0.579),Vector3(0.284,0.17,0.006),_dark)
	for i in 3:
		mb.box_at(Vector3(-0.081+i*0.082,0.808,0.573),Vector3(0.005,0.156,0.005),_rubber)
		mb.box_at(Vector3(0,0.761+i*0.047,0.573),Vector3(0.263,0.004,0.005),_rubber)
	_line(mb,[Vector3(0.084,0.733,0.568),Vector3(0.084,0.808,0.568),Vector3(-0.081,0.808,0.568),
		Vector3(-0.081,0.879,0.568)],0.005,_dash)
	_oval(mb,Vector3(-0.081,0.879,0.561),Vector3.ONE*0.012,_rear)
	_line(mb,[Vector3(0,1.369,0.284),Vector3(0,1.293,0.319)],0.016,_dark)
	_box(mb,Vector3(0,1.279,0.322),Vector3(0.245,0.074,0.048),_dark,0.019)
	_box(mb,Vector3(0,1.279,0.298),Vector3(0.222,0.057,0.012),_metal,0.005)


func _door(side: int) -> void:
	var pivot := Node3D.new()
	pivot.name = "Motorista" if side == 1 else "Passageiro"
	_chassis.add_child(pivot)
	pivot.position = Vector3(0.819*side,0.849,HINGE_Z)
	_doors[side] = pivot
	var mb := MeshBatch.new()
	var top := Vector3(0.639*side,1.366,0.252)
	var rear := Vector3(0.647*side,1.388,REAR_Z+0.021)
	var foot := Vector3(0.811*side,_belt(REAR_Z),REAR_Z+0.021)
	var end := Vector3(0.809*side,_belt(HINGE_Z),HINGE_Z-0.005)
	_flank(mb,side,[Vector2(REAR_Z+0.008,0.227),Vector2(0,0.227),Vector2(0.464,0.227),Vector2(HINGE_Z-0.007,0.227)])
	mb.quad(foot,rear,top,end,Vector3.RIGHT*side,_glass)
	_line(mb,[end,top,rear,foot,end],0.021,_dark)
	_line(mb,[foot,end],0.012,_metal)
	_line(mb,[Vector3(0.878*side,0.772,-0.207),Vector3(0.909*side,0.767,-0.178),
		Vector3(0.907*side,0.761,-0.061),Vector3(0.88*side,0.756,-0.039)],0.014,_metal)
	_box(mb,Vector3(0.795*side,0.564,0.263),Vector3(0.115,0.631,1.15),_dark,0.039)
	for end_z: float in [REAR_Z+0.008,HINGE_Z-0.007]:
		var h := _belt(end_z)
		var facing := Vector3.BACK*signf(end_z)
		var base := Vector3(0.842*side,0.227,end_z)
		var crease := Vector3(0.884*side,lerpf(0.227,h,0.79),end_z)
		var fold := Vector3(0.810*side,h,end_z)
		var bottom := Vector3(0.766*side,0.255,end_z)
		var upper := Vector3(0.766*side,h-0.048,end_z)
		mb.quad(base,crease,upper,bottom,facing,_paint)
		mb.tri(upper,crease,fold,facing,_paint)
		_line(mb,[base,crease,fold],0.005,_rubber)
		_line(mb,[bottom,upper],0.009,_rubber)
	mb.quad(foot,end,end+Vector3(-side*0.055,-0.057,0),foot+Vector3(-side*0.055,-0.057,0),Vector3.UP,_dark)
	_box(mb,Vector3(0.821*side,0.262,0.266),Vector3(0.074,0.066,1.155),_paint,0.02)
	_box(mb,Vector3(0.74*side,0.649,0.233),Vector3(0.052,0.186,0.923),_hide,0.023)
	_box(mb,Vector3(0.707*side,0.591,0.208),Vector3(0.087,0.061,0.532),_dark,0.029)
	_box(mb,Vector3(0.707*side,0.711,0.379),Vector3(0.02,0.028,0.164),_metal)
	_line(mb,[Vector3(0.805*side,0.914,0.688),Vector3(0.981*side,0.989,0.667)],0.032,_dark)
	_oval(mb,Vector3(0.974*side,0.986,0.657),Vector3(0.125,0.061,0.096),_paint)
	_oval(mb,Vector3(0.974*side,0.985,0.593),Vector3(0.095,0.046,0.046),_metal)
	_line(mb,[Vector3(1.051*side,0.995,0.731),Vector3(1.094*side,0.994,0.679)],0.007,_led)
	var panel := _mesh(mb,pivot,"Porta")
	panel.position = -pivot.position


func _wheel_pair(side: int) -> void:
	# Seção do pneu, dois canais de rodagem e aro de liga leve usinado.
	var mb := MeshBatch.new()
	# Cada seção é transversal à rodagem, para que as faces das duas
	# laterais apontem para fora mesmo abaixo da maior largura do pneu.
	var rings := []
	for j in 45:
		var a := j*TAU/44
		var ring := PackedVector3Array()
		for section: Vector2 in [Vector2(-0.104,0.202),Vector2(-0.113,0.248),Vector2(-0.108,0.304),
				Vector2(-0.088,0.318),Vector2(-0.054,RADIUS),Vector2(-0.049,0.312),Vector2(-0.043,RADIUS),
				Vector2(0.042,RADIUS),Vector2(0.047,0.312),Vector2(0.052,RADIUS),Vector2(0.088,0.318),
				Vector2(0.105,0.302),Vector2(0.113,0.267),Vector2(0.109,0.216),Vector2(0.102,0.197)]:
			ring.append(Vector3(side*section.x,section.y*cos(a),section.y*sin(a)))
		rings.append(ring)
	mb.loft(rings,_rubber)
	for band: Array in [[0.055,0.199,0.052,_dark],[0.067,0.157,0.019,_metal],
		[0.079,0.118,0.024,_dark],[0.102,0.054,0.051,_metal],[0.126,0.033,0.014,_dark]]:
		var base := Vector3(side*(band[0]-band[2]*0.5),0,0)
		mb.cyl(Transform3D(Basis(Vector3.BACK,-side*PI/2),base),band[1],band[1],band[2],band[3],Color.WHITE,36)
	var lip := []
	for j in 45:
		var a := j*TAU/44
		lip.append(Vector3(side*0.106,0.202*cos(a),0.202*sin(a)))
	_line(mb,lip,0.011,_metal)
	for j in 5:
		var axis := Basis(Vector3.RIGHT,TAU*j/5)
		for fork: int in [-1,1]:
			var a := axis*Vector3(0.121*side,0.036,0)
			var b := axis*Vector3(0.108*side,0.117,0.015*fork)
			var c := axis*Vector3(0.102*side,0.189,0.055*fork+0.021)
			mb.tube(PackedVector3Array([a,b,c]),PackedFloat32Array([0.022,0.014,0.011]),_metal,6)
		_oval(mb,axis*Vector3(0.131*side,0.04,0.0),Vector3.ONE*0.0062,_rubber)
	var mesh := mb.commit()
	for end: int in [-1,1]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = mesh
		wheel.position = Vector3(0.803*side,RADIUS,AXLE*end)
		add_child(wheel)
		_wheels.append(wheel)
