extends Node3D
## A casa da visita é um cenário independente. O corte de paredes do escritório
## continua com suas configurações originais enquanto a câmera olha a mesa.
const TABLE := 0.76
const SEAT := 0.46
const DIST := 0.84
var _mesh := MeshBatch.new()
var _rng := RandomNumberGenerator.new()
var _wood := Mats.surface("nogueira_movel")
var _oak := Mats.surface("mesa_carvalho")
var _brass := Mats.surface("latao_escovado")
var _dark := Mats.painted(Color("19272a"), 0.46)
var _ceramic := Mats.painted(Color("eadab6"), 0.22, 0.0, 0.32)
var _clay := Mats.painted(Color("bc5033"), 0.42)
var _light := Mats.emissive(Color("ffba67"), 2.2)
var _linen := Mats.surface("tecido_vinho_escuro")
var _paint: Material
var _candle: OmniLight3D


func _xf(x: float, y: float, z: float, angle := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle), Vector3(x,y,z))


func _box(x: float, y: float, z: float, w: float, h: float, d: float, mat: Material, r := 0.0) -> void:
	if r > 0:
		_mesh.rbox(_xf(x,y,z), Vector3(w,h,d), r, mat)
	else:
		_mesh.box_at(Vector3(x,y,z), Vector3(w,h,d), mat)


func _round(x: float, y: float, z: float, r: float, end: float, h: float, mat: Material) -> void:
	_mesh.cyl(_xf(x,y,z), r, end, h, mat, Color.WHITE, 24)


func _object(kind: String, x: float, z: float, yaw := 0.0, y := 0.0, materials := {}) -> void:
	Furniture.build(_mesh, {"forma": kind, "xf": _xf(x,y,z,yaw), "def": {}, "mat": materials}, {})


func build(person: Employee, theme: Dictionary) -> void:
	_rng.seed = hash(person.nome + "|visita")
	_paint = Mats.painted(Color(theme.cabinets),0.68)
	_linen = Mats.surface(theme.fabric)
	_box(0,-0.06,0,6.5,0.12,6.1,Mats.surface("taco_mel"))
	_box(0,3.03,0,6.6,0.10,6.1,Mats.surface("tinta_off_white"))
	for side: float in [-1,1]:
		_box(0,1.5,side*3.06,6.5,3.0,0.12,Mats.surface(theme.wall))
		_box(0,0.08,side*2.99,6.5,0.16,0.05,_wood)
	_box(-3.05,1.5,0,0.10,3.0,6.0,Mats.surface("tinta_off_white"))
	_window()
	_kitchen()
	_lounge()
	_table()
	var interior := MeshInstance3D.new()
	interior.name = "Casa"
	interior.mesh = _mesh.commit()
	add_child(interior)
	_mesh = null
	_lighting()


func _window() -> void:
	# Vãos e prédios em diferentes profundidades dentro do nicho da janela.
	_box(-2.94,1.58,0.03,0.02,1.78,2.02,Mats.emissive(Color("3b5191"),0.9))
	for i in 19:
		var h := _rng.randf_range(0.35,1.19)
		var z := -0.95 + i*0.107
		var x := -2.89 + 0.025*(i%2)
		_box(x,0.70+h*0.5,z,0.045,h,0.105,_dark)
		for k in int(h*10.5):
			if _rng.randf() < 0.45:
				_box(x+0.024,0.74+k*0.083,z,0.003,0.026,0.044,_light)
	for z: float in [-1.00,0.02,1.04]:
		_box(-2.72,1.58,z,0.055,1.88,0.055,_wood)
	for y: float in [0.69,1.61,2.48]:
		_box(-2.72,y,0.02,0.075,0.055,2.08,_wood)
	_box(-2.71,0.65,0.02,0.41,0.075,2.17,_oak,0.012)
	_box(-2.73,0.31,0.02,0.35,0.60,2.07,_wood,0.01)
	for i in 4:
		var z := 0.02 + (i-1.5)*0.506
		_box(-2.54,0.31,z,0.032,0.548,0.498,_oak,0.007)
		_box(-2.515,0.48,z + (0.18 if i%2==0 else -0.18),0.027,0.10,0.018,_brass,0.006)
	_box(-2.68,2.56,0.02,0.23,0.09,2.45,_wood)
	for side: float in [-1,1]:
		for i in 12:
			var h := 1.89-0.035*cos(i*0.9)
			var z := side*(0.81+i*0.035)+0.02
			_round(-2.62+sin(i*1.1)*0.043,2.54-h,z,0.034,0.032,h,Mats.surface("lencol_branco"))
	for z: float in [-0.45,0.54]:
		Furniture._small_plant({"xf":Transform3D.IDENTITY,"mb":_mesh},-2.64,z,0.694,_rng)


func _kitchen() -> void:
	# Cozinha em L. Azulejos, portas almofadadas, puxadores e luz sob a prateleira.
	_box(-2.96,1.36,-2.09,0.115,2.69,1.88,Mats.surface("azulejo_metro"))
	_box(-1.44,1.36,-2.947,2.99,2.69,0.10,Mats.surface("azulejo_metro"))
	_box(-2.58,0.43,-2.08,0.72,0.84,1.71,_wood)
	_box(-2.56,0.88,-2.08,0.78,0.065,1.75,Mats.surface("marmore_travertino"),0.012)
	_box(-1.38,0.43,-2.62,1.89,0.84,0.59,_wood)
	_box(-1.38,0.88,-2.61,1.92,0.065,0.62,Mats.surface("marmore_travertino"),0.012)
	for i in 4:
		var x := -2.16+0.49*i
		_box(x,0.47,-2.31,0.48,0.76,0.05,_paint,0.007)
		_box(x,2.10,-2.72,0.48,0.77,0.39,_paint,0.008)
		_box(x,2.10,-2.515,0.385,0.67,0.035,_paint,0.01)
		for y: float in [0.75,1.80]:
			_box(x+0.13,y, -2.258 if y<1 else -2.473,0.10,0.018,0.04,_brass,0.006)
	for i in 3:
		var z := -2.64+i*0.56
		_box(-2.21,0.46,z,0.03,0.76,0.55,_paint,0.007)
		_box(-2.179,0.74,z,0.04,0.02,0.137,_brass,0.006)
	_box(-1.4,1.7,-2.65,1.98,0.026,0.22,_wood)
	_box(-1.4,1.686,-2.56,1.95,0.008,0.018,_light)
	for y: float in [1.39,1.84,2.29]:
		_box(-2.72,y,-2.05,0.35,0.044,1.64,_oak,0.006)
		for i in 6:
			var z := -2.69+0.248*i
			if i%3 == 0:
				for k in 5:
					_round(-2.72,y+0.023+k*0.024,z,0.069,0.11,0.021,_ceramic)
			else:
				var h := _rng.randf_range(0.12,0.27)
				_round(-2.7,y+0.023,z,0.077,0.081,h,_ceramic if i%2 else _clay)
				_round(-2.7,y+h+0.024,z,0.084,0.084,0.027,_wood)
				_round(-2.7,y+h+0.05,z,0.023,0.021,0.025,_brass)
	_object("geladeira",0.12,-2.51,0.0,0.0,{"corpo":"plastico_branco_fosco"})
	_object("planta",1.04,-2.42)
	_box(-1.68,0.92,-2.56,0.57,0.02,0.33,_dark,0.01)
	_mesh.tube(PackedVector3Array([Vector3(-1.72,0.92,-2.80),Vector3(-1.72,1.26,-2.80),Vector3(-1.72,1.28,-2.64),Vector3(-1.72,1.21,-2.61)]),PackedFloat32Array([0.019,0.012,0.012,0.014]),_brass)
	_round(-0.75,0.915,-2.57,0.16,0.18,0.10,_clay)
	_fruit(Vector3(-0.75,1.03,-2.57))
	_object("planta_mesa",-2.56,-1.56,0.0,0.915)


func _fruit(center: Vector3) -> void:
	var fruit := [Mats.painted(Color("de5630"),0.56),Mats.painted(Color("efad37"),0.60),Mats.painted(Color("94ad49"),0.51)]
	for i in 9:
		var a := TAU*i/6.0
		var offset := Vector3(sin(a),0,cos(a))*(0.108 if i<6 else 0.061)
		var p := center+offset+Vector3.UP*(0.01 if i<6 else 0.08)
		_mesh.sphere(Transform3D(Basis.IDENTITY,p),Vector3(0.053,0.051,0.053),fruit[i%3])
		_round(p.x,p.y+0.045,p.z,0.004,0.003,0.018,_wood)


func _lounge() -> void:
	_object("estante",-2.66,2.10,PI*0.5)
	_object("sofa",0.0,2.52,PI)
	_object("planta",-1.94,2.53)
	_box(0,1.69,2.94,1.87,0.98,0.055,_wood,0.013)
	_box(0,1.69,2.906,1.81,0.92,0.018,_ceramic)
	_box(0,1.69,2.89,1.70,0.83,0.012,Mats.painted(Color("acc3b5")))
	_mesh.cyl(Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(0.26,1.82,2.876)),0.173,0.173,0.006,_clay,Color.WHITE,42)
	for row in 3:
		var pigment := [_paint,_wood,_dark][row] as Material
		for i in 65:
			var h := 0.12+0.10*row+0.089*cos(i*0.16+row*1.78)
			_box(-0.832+0.026*i,1.27+h/2,2.851+0.008*row,0.027,h,0.005,pigment)
	# Abajur com cúpula de linho e base torneada.
	var x := 1.49
	var z := 2.39
	_round(x,0,z,0.21,0.185,0.052,_dark)
	_round(x,0.04,z,0.022,0.016,1.52,_brass)
	_round(x,1.49,z,0.255,0.17,0.34,Mats.emissive(Color("ffbd84"),0.8))
	_round(x,1.49,z,0.257,0.257,0.012,_brass)


func _table() -> void:
	_box(0,0.011,0,2.45,0.022,2.70,Mats.surface("tapete_vinho"),0.009)
	for side: float in [-1,1]:
		_box(1.08*side,0.024,0,0.022,0.002,2.48,_ceramic)
		_box(0,0.024,1.24*side,2.18,0.002,0.022,_ceramic)
	_box(0,0.728,0,1.30,0.064,1.255,_oak,0.027)
	_box(0,0.663,0,1.14,0.084,1.08,_wood,0.015)
	for side: float in [-1,1]:
		for sx: float in [-1,1]:
			_round(0.535*sx,0.02,0.49*side,0.035,0.054,0.68,_wood)
		Furniture._side_chair({"mb":_mesh, "xf":_xf(0,-0.03,0)},0,DIST*side-0.05,0 if side>0 else PI,_linen,_wood,true)
		_box(0,0.761,side*0.38,0.56,0.002,0.405,_linen)
		for j in 3:
			_box(0,0.7625,side*(0.54+0.008*j),0.56,0.0008,0.003,_ceramic)
		_box(0.32*side,0.766,side*0.41,0.087,0.006,0.18,_ceramic,0.002)
		_box(0.32*side,0.77,side*0.41,0.091,0.005,0.034,_brass)
		var glass := Mats.glass(Color("c6e7e2"),0.33)
		_round(0.36,0.764,0.206*side,0.036,0.043,0.127,glass)
		_round(0.36,0.768,0.206*side,0.033,0.038,0.084,Mats.painted(Color("eca733"),0.23))
		_round(0.36,0.889,0.206*side,0.0435,0.0435,0.002,glass)
	# Jarro de cerâmica esmaltada, tigela de pães e guardanapos.
	_round(-0.43,0.76,-0.20,0.078,0.097,0.15,_paint)
	_round(-0.43,0.91,-0.20,0.097,0.059,0.076,_paint)
	_round(-0.43,0.986,-0.20,0.059,0.064,0.042,_ceramic)
	_mesh.tube(PackedVector3Array([Vector3(-0.43,0.972,-0.253),Vector3(-0.43,0.954,-0.34),Vector3(-0.43,0.87,-0.343),Vector3(-0.43,0.84,-0.258)]),PackedFloat32Array([0.012,0.013,0.013,0.013]),_paint)
	_round(-0.369,0.76,0.15,0.116,0.156,0.066,_ceramic)
	var crust := Mats.painted(Color("ce8844"),0.77)
	for i in 5:
		var a := TAU*i/5
		var xf := _xf(-0.369+0.082*sin(a),0.839,0.15+0.082*cos(a),a)
		_mesh.sphere(xf,Vector3(0.042,0.046,0.062),crust)
		for j in 3:
			_mesh.rbox(xf.translated_local(Vector3(0,0.041,0.016*(j-1))),Vector3(0.043,0.004,0.005),0.001,_ceramic)
	_round(0,0.76,0,0.061,0.061,0.015,_brass)
	_round(0,0.775,0,0.046,0.045,0.082,_ceramic)
	_mesh.sphere(_xf(0,0.872,0),Vector3(0.006,0.015,0.006),_light)
	_round(0,2.27,0,0.008,0.008,0.71,_dark)
	_round(0,1.99,0,0.305,0.085,0.28,_brass)
	_round(0,1.982,0,0.301,0.301,0.012,_light)


func _lamp(pos: Vector3, color: String, power: float, radius: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	add_child(lamp)
	lamp.position = pos
	lamp.light_color = Color(color)
	lamp.light_energy = power
	lamp.omni_range = radius
	lamp.omni_attenuation = 0.93
	return lamp


func _lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("252439")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fae6d8")
	env.ambient_light_energy = 0.41
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.14
	env.tonemap_white = 6.0
	get_world_3d().environment = env
	var key := _lamp(Vector3(0.24,1.90,0),"ffe1b4",1.04,4.7)
	key.shadow_enabled = true
	key.shadow_bias = 0.032
	key.shadow_normal_bias = 0.68
	_lamp(Vector3(-1.95,1.7,0.06),"97c8ff",1.18,4.8)
	_lamp(Vector3(-1.18,1.45,-2.46),"ffbb71",0.58,2.8)
	_lamp(Vector3(1.42,1.45,2.27),"ffac67",0.82,2.68)
	_candle = _lamp(Vector3(0,0.90,0),"ff942b",0.15,0.77)


func animate(t: float) -> void:
	_candle.light_energy = 0.125+0.023*sin(t*7)+0.021*cos(t*9.4)
