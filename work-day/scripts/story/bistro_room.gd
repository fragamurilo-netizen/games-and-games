extends "res://scripts/story/dinner_room.gd"
## Bistrô do Largo. A rua atrás da vitrine tem profundidade para a paralaxe
## da câmera. Madeira, mármore, azulejos, latão e couro usam o acervo PBR.
const UI := preload("res://scripts/ui/office_theme.gd")
var _leather := Mats.surface("couro_caramelo")
var _stone := Mats.surface("marmore_branco")
var _glass := Mats.glass(Color("e1ecff"),0.22)
var _flame := Mats.emissive(Color("ffd180"),3.2)
var _brick := Mats.surface("tijolo_aparente")
var _green := Mats.painted(Color("173735"),0.44)
var _rose := Mats.painted(Color("b92c51"),0.54)
var _stem := Mats.painted(Color("436234"),0.64)


func build(_person: Employee, theme: Dictionary) -> void:
	_rng.seed = hash(theme.logo)
	_linen = Mats.surface(theme.fabric)
	_box(0,-0.074,0,7.0,0.129,7.4,Mats.surface("taco_nogueira"))
	_box(0,3.2,0,7.0,0.10,7.4,Mats.surface("madeira_forro"))
	for side: float in [-1,1]:
		_box(0,1.58,side*3.61,7.0,3.16,0.14,_brick)
		_box(0,0.59,side*3.523,7.0,1.15,0.022,_green)
		_box(0,1.173,side*3.496,7.0,0.022,0.067,_brass)
		_box(-2.84,1.59,side*2.87,0.24,3.18,1.47,_green)
		_box(-2.69,1.53,side*2.19,0.19,3.05,0.22,_wood,0.016)
		_box(-2.58,1.52,side*2.19,0.035,3.02,0.033,_brass)
		_object("planta",-2.31,side*1.94)
	_window()
	_marquee(theme.logo)
	_bar()
	_booths()
	_table()
	var interior := MeshInstance3D.new()
	interior.name = "Bistro"
	interior.mesh = _mesh.commit()
	add_child(interior)
	_mesh = null
	_lighting()


func _sky() -> void:
	var horizon := Color("f88568")
	var blue := Color("41436f")
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.vertex_color_use_as_albedo = true
	sky.vertex_color_is_srgb = true
	sky.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.quad_cols(Vector3(-8,-1,-6),Vector3(-8,-1,6),Vector3(-8,4.2,6),Vector3(-8,4.2,-6),Vector3.RIGHT,sky,
		PackedColorArray([horizon,horizon,blue,blue]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))
	var warm := Mats.emissive(Color("ffb970"),1.4)
	var cold := Mats.emissive(Color("a5c3e8"),0.75)
	var volumes := [Mats.painted(Color("352f49")),Mats.painted(Color("21283d")),Mats.painted(Color("141f32"))]
	for row in 3:
		var x := -7.43+1.23*row
		var z := -5.1
		while z < 5.0:
			var w := _rng.randf_range(0.31,0.68)
			var top := _rng.randf_range(1.08,2.21)-row*0.54
			var surface: Material = volumes[row]
			_box(x,(top-1.5)/2,z,w*0.45,top+1.5,w,surface)
			_box(x,top,z,w*0.49,0.023,w+0.012,surface)
			if _rng.randf() > 0.5:
				_box(x,top+0.047,z,w*0.36,0.09,w*0.53,surface)
				_round(x,top+0.07,z,0.005,0.005,0.24,surface)
			for k in int((top+0.18)*7):
				for col in 3:
					if _rng.randf()<0.48:
						_box(x+0.226*w,top-0.11-k*0.134,z+(col-1)*w*0.29,0.007,0.049,w*0.142,warm if _rng.randf()<0.77 else cold)
			z += w+_rng.randf_range(0.07,0.36)
	# O último sol recorta a silhueta dos edifícios à direita.
	_mesh.cyl(Transform3D(Basis(Vector3.FORWARD,PI/2),Vector3(-7.84,1.99,-2.13)),0.22,0.22,0.006,warm,Color.WHITE,48)


func _window() -> void:
	_sky()
	_box(-2.845,0.178,0,0.2,0.36,4.41,_wood)
	_box(-2.82,0.367,0,0.31,0.053,4.41,_brass)
	for i in 5:
		var z := (i-2)*1.07
		_box(-2.82,1.7,z,0.082,2.72,0.048,_dark)
		_box(-2.775,1.7,z,0.016,2.72,0.009,_brass)
	for y: float in [0.85,2.55]:
		_box(-2.82,y,0,0.082,0.042,4.36,_dark)
	# Arcos de ferro e filetes de latão acima das quatro folhas da janela.
	for i in 4:
		var z := (i-1.5)*1.07
		var points := PackedVector3Array()
		var thickness := PackedFloat32Array()
		for j in 25:
			var angle := PI*j/24
			points.append(Vector3(-2.775,1.97+0.535*sin(angle),z+0.535*cos(angle)))
			thickness.append(0.015)
		_mesh.tube(points,thickness,_brass)
	for lead in 2:
		var cable := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 27:
			var p := Vector3(-3.91-lead*0.61,1.98-0.47*lead-0.28*cos(i*0.212+lead),-3.18+0.242*i)
			cable.append(p)
			radii.append(0.006)
			if i%2==0:
				_round(p.x,p.y-0.048,p.z,0.018,0.014,0.049,_dark)
				_mesh.sphere(Transform3D(Basis.IDENTITY,p-Vector3.UP*0.065),Vector3(0.029,0.038,0.029),_flame)
		_mesh.tube(cable,radii,_dark)


func _marquee(title: String) -> void:
	_box(-2.67,1.855,0,0.053,0.305,1.44,_brass,0.021)
	_box(-2.638,1.855,0,0.026,0.282,1.407,_green,0.014)
	for side: float in [-1,1]:
		_round(-2.66,2.0,side*0.54,0.006,0.006,1.15,_brass)
		_mesh.sphere(_xf(-2.62,1.855,side*0.627),Vector3(0.01,0.018,0.018),_light)
	var label := Label3D.new()
	label.text = title
	label.font = UI.TITLE
	label.modulate = Color("ffcd83")
	label.font_size = 96
	label.pixel_size = 0.00215
	label.outline_size = 0
	label.shaded = false
	label.position = Vector3(-2.61,1.855,0)
	label.rotation.y = PI/2
	add_child(label)


func _bar() -> void:
	var glass_tones := [Mats.painted(Color("264337"),0.16,0.08,0.7),Mats.painted(Color("722f30"),0.18,0.05,0.7),Mats.painted(Color("b2682b"),0.23,0.04,0.52)]
	for y: float in [1.095,1.53,1.96,2.38]:
		_box(-0.27,y,-3.35,4.0,0.045,0.33,_wood)
		_box(-0.27,y-0.029,-3.24,3.96,0.011,0.036,_light)
		for i in 24:
			var x := -2.12+i*0.154
			var z := -3.31+0.021*cos(i)
			if i%8 < 3:
				for j in 3:
					_round(x,y+0.025+j*0.052,z,0.037,0.054,0.049,_ceramic)
			else:
				var h := _rng.randf_range(0.149,0.226)
				var body: Material = glass_tones[_rng.randi_range(0,2)]
				_round(x,y+0.024,z,0.037,0.042,h,body)
				_round(x,y+0.024+h,z,0.042,0.014,0.052,body)
				_round(x,y+0.076+h,z,0.014,0.014,0.069,body)
				_round(x,y+0.141+h,z,0.016,0.016,0.029,_brass)
				_round(x,y+0.073,z,0.04,0.042,0.071,_ceramic)
	_box(-0.31,0.49,-2.49,4.34,0.99,0.62,_wood,0.028)
	_box(-0.31,1.025,-2.49,4.46,0.08,0.74,_stone,0.019)
	_box(-0.31,0.96,-2.178,4.35,0.03,0.028,_brass)
	for i in 36:
		_box(-2.41+i*0.12,0.50,-2.17,0.067,0.78,0.032,_green,0.009)
	for x: float in [-1.79,0.02,1.41]:
		_pendant(x,-2.36)
		_round(x,0.005,-1.915,0.157,0.137,0.044,_dark)
		_round(x,0.049,-1.915,0.029,0.022,0.617,_brass)
		_round(x,0.656,-1.915,0.176,0.181,0.082,_leather)


func _pendant(x: float, z: float) -> void:
	_round(x,2.035,z,0.074,0.074,0.092,_brass)
	_round(x,2.127,z,0.008,0.008,1.029,_dark)
	_mesh.sphere(_xf(x,1.938,z),Vector3(0.137,0.147,0.137),_light)
	_round(x,1.914,z,0.14,0.14,0.019,_brass)


func _booths() -> void:
	_box(0,0.27,3.06,5.23,0.56,0.86,_wood)
	_box(0,0.52,3.02,5.25,0.148,0.91,_linen,0.06)
	for i in 26:
		_box(-2.5+i*0.20,0.907,3.35,0.193,0.724,0.194,_linen,0.072)
	_box(0,1.279,3.349,5.2,0.021,0.13,_brass)
	for i in 3:
		var x := -1.77 + i*1.75
		_pendant(x,2.28)
		_round(x,0.0,2.265,0.332,0.317,0.044,_dark)
		_round(x,0.04,2.265,0.048,0.047,0.673,_brass)
		_round(x,0.689,2.265,0.421,0.421,0.053,_wood)
		_round(x,0.732,2.265,0.429,0.429,0.015,_brass)
		_round(x,0.747,2.265,0.428,0.428,0.033,_stone)
		_candleholder(x,0.78,2.29)
	# Tríptico em relevo de discos, montanhas e um sol poente.
	for i in 5:
		var x := -2.25+i*1.127
		_box(x,1.936,3.438,0.84,0.99,0.064,_brass,0.013)
		_box(x,1.936,3.399,0.811,0.96,0.021,_green)
		var center := Vector3(x,2.002+0.072*cos(i),3.38)
		_mesh.cyl(Transform3D(Basis(Vector3.RIGHT,-PI/2),center),0.242,0.242,0.009,_clay if i%2==0 else _ceramic,Color.WHITE,40)
		for j in 11:
			var h := 0.139+0.184*(0.5+0.5*cos(j*0.5+i*0.88))
			_box(x+(j-5)*0.071,1.459+h/2,3.357,0.058,h,0.019,_brass,0.004)


func _candleholder(x: float, y: float, z: float) -> void:
	_round(x,y,z,0.052,0.052,0.014,_brass)
	_round(x,y+0.014,z,0.046,0.046,0.051,_ceramic)
	_round(x,y+0.015,z,0.052,0.055,0.087,_glass)
	_mesh.sphere(_xf(x,y+0.078,z),Vector3(0.006,0.019,0.006),_flame)


func _flowers() -> void:
	var x := -0.364
	_round(x,0.76,0,0.062,0.082,0.102,_green)
	_round(x,0.862,0,0.082,0.029,0.048,_green)
	_round(x,0.91,0,0.029,0.031,0.035,_green)
	_round(x,0.937,0,0.034,0.034,0.012,_brass)
	for i in 7:
		var a := i*TAU/7
		var top := Vector3(x+0.074*cos(a),1.08+0.021*(i%3),0.074*sin(a))
		var center := Vector3(x,0.93,0).lerp(top,0.54)
		_mesh.tube(PackedVector3Array([Vector3(x,0.918,0),center,top]),PackedFloat32Array([0.003,0.002,0.002]),_stem)
		for side: float in [-1,1]:
			var leaf := center+Vector3(0.033*cos(a)*side,0.021,0.033*sin(a)*side)
			_mesh.sphere(Transform3D(Basis(Vector3.UP,-a)*Basis(Vector3.BACK,0.62*side),leaf),Vector3(0.046,0.006,0.015),_stem)
		for j in 7:
			var angle := TAU*j/7
			var pos := top+Vector3(0.018*cos(angle),0,0.018*sin(angle))
			_mesh.sphere(Transform3D(Basis(Vector3.UP,-angle)*Basis(Vector3.BACK,0.53),pos),Vector3(0.023,0.007,0.012),_rose if i%3 else _ceramic)
		_mesh.sphere(Transform3D(Basis.IDENTITY,top),Vector3(0.016,0.012,0.016),_brass)


func _table() -> void:
	_round(0,0.005,0,0.378,0.355,0.041,_dark)
	_round(0,0.046,0,0.09,0.065,0.665,_brass)
	_round(0,0.631,0,0.11,0.40,0.073,_wood)
	_round(0,0.69,0,0.661,0.661,0.049,_wood)
	_round(0,0.724,0,0.664,0.664,0.013,_brass)
	_mesh.cyl(_xf(0,0.737,0),0.662,0.662,0.023,_stone,Color.WHITE,72)
	var juice := Mats.painted(Color("bd5d35"),0.19)
	for side: float in [-1,1]:
		Furniture._side_chair({"mb":_mesh,"xf":_xf(0,-0.03,0)},0,DIST*side-0.05,0 if side>0 else PI,_leather,_wood,true)
		_box(0,0.761,side*0.381,0.53,0.002,0.403,_linen)
		for i in 2:
			_box(0,0.7625,side*(0.55+0.008*i),0.53,0.0008,0.003,_brass)
		var z := 0.195*side
		_round(0.322,0.761,z,0.043,0.039,0.006,_glass)
		_round(0.322,0.767,z,0.005,0.005,0.066,_glass)
		_round(0.322,0.829,z,0.014,0.043,0.04,_glass)
		_round(0.322,0.869,z,0.043,0.038,0.053,_glass)
		_round(0.322,0.835,z,0.014,0.04,0.036,juice)
		_round(0.322,0.871,z,0.04,0.038,0.019,juice)
		_candleholder(-0.146,0.76,side*0.075)
	_flowers()


func _lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("42375a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eac4ca")
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	get_world_3d().environment = env
	var key := _lamp(Vector3(0.49,2.18,0),"ffe1b8",1.28,4.31)
	key.shadow_enabled = true
	key.shadow_bias = 0.026
	key.shadow_normal_bias = 0.62
	_lamp(Vector3(-1.73,1.61,0.22),"ff9d7c",1.21,4.08)
	_lamp(Vector3(-0.38,1.49,-2.93),"ffb561",0.81,2.28)
	_lamp(Vector3(-1.59,1.96,2.36),"ffca87",1.03,2.85)
	_lamp(Vector3(1.33,1.75,1.29),"a9c2ff",0.52,3.07)
	_candle = _lamp(Vector3(-0.151,0.935,0),"ffa151",0.17,0.77)
