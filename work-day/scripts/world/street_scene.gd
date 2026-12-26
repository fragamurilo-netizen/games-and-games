extends Node3D
## Quadra da Rua das Oficinas. A navegação usa o mesmo referencial das fachadas,
## das faixas de pedestre e do mobiliário. Só os elementos móveis saem do lote.

const FONT = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const CROSSINGS := [6.0, 21.0, 36.0]
var _site: Node
var _data: Dictionary
var _theme: Dictionary
var _mb := MeshBatch.new()
var _paint := Mats.surface({"p":"liso","a":"#ffffff","r":0.56})
var _steel := Mats.surface("metal_escuro")
var _wood := Mats.surface("madeira_movel")
var _lit := Mats.emissive(Color("ffdfac"), 1.1)
var _sun := DirectionalLight3D.new()
var _traffic: Node3D
var _jets := MeshInstance3D.new()
var _lamps: Array[OmniLight3D] = []
var _signs := {}
var _t := 0.0
var _last_hour := -100.0
var _piano: AudioStreamPlayer
var life := preload("res://scripts/world/street_life.gd").new()


func build(site: Node, data: Dictionary, theme: Dictionary, company_name: String) -> void:
	_site = site
	_data = data
	_theme = theme
	name = "RuaDasOficinas"
	visibility_changed.connect(_silence_when_hidden)
	_paving()
	_office(company_name)
	for i in 4:
		_shop([4.4, 12.6, 29.4, 37.6][i], theme.vitrines[i], i)
	_skyline()
	_square()
	for x: float in [2.0, 14.0, 28.0, 40.0]:
		_lamp(x, 12.15)
		_lamp(x, 19.85)
	for x: float in [9.0, 33.0]:
		_tree(x, 11.7, 0.85)
		_tree(x, 30, 1.3)
	for x: float in [2.4, 13.6, 28.4, 39.6]:
		_tree(x, 27.5, 1.1)
		_tree(x, 31.5, 1.15)
	add_child(life)
	life.setup(site,data,_mb)
	var mi := MeshInstance3D.new()
	mi.mesh = _mb.commit()
	_mb = null
	add_child(mi)
	_traffic = load("res://scripts/world/street_traffic.gd").new()
	add_child(_traffic)
	_traffic.build()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 64
	_sun.shadow_bias = 0.02
	_sun.shadow_normal_bias = 0.35
	_sun.shadow_blur = 1.2
	add_child(_sun)


func _color(code: String) -> Color:
	return Color(code).srgb_to_linear()


func _box(x: float, y: float, z: float, w: float, h: float, d: float, mat: Material, col := Color.WHITE) -> void:
	_mb.box_at(Vector3(x,y,z), Vector3(w,h,d), mat, col)


func _sign(text: String, pos: Vector3, width: float, height: float, col := Color("fff8de")) -> Label3D:
	var sign_ := Label3D.new()
	sign_.font = FONT
	sign_.font_size = 96
	sign_.outline_size = 0
	sign_.double_sided = false
	sign_.modulate = col
	sign_.text = text
	sign_.position = pos
	sign_.pixel_size = minf(width / FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 96).x, height / 72.0)
	add_child(sign_)
	return sign_


func _paving() -> void:
	_box(21,-0.15,-0.5,110,0.3,27, Mats.surface("intertravado_cinza"))
	_box(21,-0.15,32.5,110,0.3,27, Mats.surface("pedra_portuguesa"))
	_box(21,-0.2,16,110,0.28,6, Mats.surface("asfalto"))
	for x: float in [-15,-11,-7,-3,1,10,14,18,24,28,32,40,44,48,52,56]:
		for z: float in [15.93, 16.07]:
			_box(x,-0.052,z,2.15,0.012,0.085,_paint,_color("f5c446"))
	for side: int in [-1,1]:
		_box(21,0.003,16 + side * 4.8,56,0.012,0.32,Mats.surface("piso_tatil_direcional_x"))
		_box(21,-0.04,16 + side * 3.1,80,0.105,0.22,Mats.surface("meio_fio_granito"))
		for x: float in CROSSINGS:
			_box(x,0.008,16 + side * 3.54,3.6,0.022,0.48,Mats.surface("piso_tatil_alerta"))
			_box(x + side * 2.8,-0.048,16 + side * 1.5,0.2,0.02,2.45,Mats.surface("faixa_branca"))
	for x: float in CROSSINGS:
		for i in 8:
			_box(x,-0.044,13.55 + 0.7*i,3.45,0.022,0.36,Mats.surface("faixa_branca"))
	# Nas duas direções só se cruza o asfalto pelas faixas.
	for gap: Vector2 in [Vector2(0,4.4),Vector2(7.6,12.8),Vector2(22.6,12.8),Vector2(37.6,4.4)]:
		_site.block(Rect2(gap.x,13,gap.y,6), 0.06, false)


func _office(title: String) -> void:
	var blue := _color(_theme.cor)
	var gold := _color(_theme.destaque)
	_site.block(Rect2(16.7,0,8.6,4.06), 18)
	_site.block(Rect2(19.88,4,2.24,1.55), 2.65, false)
	_box(21,9,-1,8.6,18,10,_paint,blue)
	_box(21,0.009,6.05,8.5,0.018,4.1,Mats.surface("marmore_branco"))
	for side: int in [-1,1]:
		var x := 21 + side * 3.75
		_box(x,2,6.12,0.56,4,0.56,Mats.surface("marmore_branco"))
		_site.block(Rect2(x - 0.28,5.84,0.56,0.56),4)
		for i in 7:
			_box(21 + side*(1.42+i*0.35),1.85,4.12,0.14,3.7,0.26,_wood)
		_box(21 + side*2.5,3.26,6.7,1.8,0.04,0.18,_lit)
	_box(21,3.75,5.98,8.6,0.9,4.2,_paint,blue)
	_box(21,3.33,8.09,8.6,0.07,0.05,_paint,gold)
	_sign(title.to_upper(),Vector3(21,3.79,8.12),7.8,0.56)
	_sign(_data.rua,Vector3(21,2.99,4.22),3.8,0.22)
	for i in 5:
		_box(21,5.5+i*2.7,4.08,8.45,2.47,0.23,Mats.surface("vidro_escuro"))
		_box(21,4.18+i*2.7,4.24,8.6,0.16,0.6,_paint,gold)
	for i in 9:
		_box(17 + i,11,4.29,0.09,13.2,0.36,_paint,blue)


func _shop(x: float, id: String, index: int) -> void:
	var d: Dictionary = _data.lojas[id]
	var ink := _color(d.cor)
	var plaster := Mats.surface(d.parede)
	var glass := Mats.surface("vidro_escuro")
	var floors: Array[int] = [2,1,2,1]
	var h := 4.5 + floors[index] * 2.8
	_site.block(Rect2(x-4.1,0,8.2,7.02),h)
	_box(x,h/2,0.2,8.19,h,12.3,plaster)
	_box(x,1.48,6.45,7.85,2.96,0.25,glass)
	for side: int in [-1,1]:
		_box(x + side*3.8,1.67,6.65,0.58,3.34,0.9,plaster)
		_box(x + side*0.89,1.42,6.65,0.12,2.84,0.29,_steel)
		if id not in ["coffee","tailor"]:
			_box(x + side*0.12,1.21,6.72,0.045,0.57,0.075,Mats.surface("inox"))
		_box(x + side*2.22,0.38,6.72,2.6,0.76,0.63,_paint,ink)
		_box(x + side*2.22,0.8,6.77,2.6,0.09,0.7,_wood)
		_display(id, x + side*2.24)
	_box(x,3.6,6.64,8.08,1.04,0.81,_paint,ink)
	_box(x,4.15,6.6,8.2,0.14,1.26,plaster)
	_signs[id] = _sign(str(d.nome).to_upper(),Vector3(x,3.79,7.08),7.2,0.52)
	_sign(d.chamada,Vector3(x,3.32,7.08),4.6,0.18,Color("ffcf86"))
	_awning(Vector3(x,2.83,7.52),7.9,1.6,ink)
	for level in floors[index]:
		var y := 5.56 + 2.8*level
		for j in 4:
			var px := x-2.85+j*1.9
			_box(px,y,6.4,1.45,1.98,0.29,_paint,ink)
			_box(px,y,6.56,1.29,1.8,0.085,glass)
			_box(px,y,6.62,0.07,1.88,0.1,_steel)
			_box(px,y+0.38,6.62,1.31,0.06,0.1,_steel)
			_box(px,y-1,6.62,1.6,0.12,0.72,plaster)
			if (j+level+index)%3 == 1:
				_box(px,y-0.79,6.8,1.16,0.32,0.37,Mats.surface("reboco_terracota"))
				_bush(Vector3(px,y-0.55,6.8),Vector3(0.64,0.21,0.24))
	_box(x,h,0.28,8.18,0.22,12.9,plaster)
	_site.point(id,Vector3(x,2.0,7.24),Vector3(7.96,4,1.2),Vector3(x,0,8.16))


func _display(id: String,x: float) -> void:
	match id:
		"tailor":
			for i in 7:
				var dye := _color(["f8deaa","de6739","369987","6c5a88"][i%4])
				_mb.cyl(Transform3D(Basis.IDENTITY,Vector3(x-0.9+i*0.3,0.85,6.84)),0.135,0.135,0.75+i%3*0.14,_paint,dye,9)
		"music":
			_box(x,1.2,6.82,2.16,0.75,0.32,_wood)
			for i in 19:
				_box(x-0.9+i*0.1,1.18,7,0.093,0.45,0.1,_paint)
				if i%7 not in [2,6]:
					_box(x-0.85+i*0.1,1.26,7.075,0.06,0.28,0.065,_steel)
		"coffee":
			for row in 2:
				_box(x,0.85+row*0.45,6.85,2.2,0.08,0.44,_wood)
				for i in 6:
					_mb.sphere(Transform3D(Basis.IDENTITY,Vector3(x-0.9+i*0.36,0.97+row*0.45,6.92)),Vector3(0.156,0.12,0.125),_paint,_color("edac54"),4,8)
		"station":
			_box(x,1.48,6.8,1.95,1.28,0.18,_paint)
			for i in 3:
				_box(x,1.09+0.36*i,6.91,1.62,0.06,0.06,_paint,_color(["2879bc","e5693c","169679"][i]))
				for j in 4:
					_box(x-0.62+j*0.41,1.09+0.36*i,6.94,0.09,0.12,0.05,_steel)


func _awning(pos: Vector3,w: float,d: float,ink: Color) -> void:
	for i in 15:
		var dye := ink if i%2 == 0 else _color("fff0c7")
		var p := pos + Vector3((i-7)*w/15.0,0,0)
		_mb.box(Transform3D(Basis(Vector3.RIGHT,0.32),p),Vector3(w/15.0,0.12,d),_paint,dye)
		_mb.box_at(p+Vector3(0,-d*0.157-0.1,d*0.47),Vector3(w/15.0,0.26,0.08),_paint,dye)


func _skyline() -> void:
	var glass := Mats.surface("vidro_escuro")
	for i in 14:
		var x := -17.0+i*6.0
		var h := 8.0+(i*11)%19
		var z := -12.5 if x > -2 and x < 45 else 0.0
		_box(x,h/2,z,5.94,h,10,Mats.surface("reboco_cinza" if i%2 else "reboco_creme"))
		for j in range(2,int(h),3):
			_box(x,j,z+5.03,5.46,1.18,0.1,glass)
	for side: int in [-1,1]:
		for i in 7:
			_tree(21+side*(25+i*2.9),11.8,1.1)
			_tree(21+side*(25+i*2.9),21.4,1.2)


func _bush(p: Vector3, size: Vector3, leaves := "folhas_amendoeira") -> void:
	# "folhas" é cobertura recortada para o chão. A copa precisa de superfície sólida.
	var green := {"p":"grama","a":"#3c7442","b":"#90ac49","s":2.3,"r":0.86}
	var gold := {"p":"grama","a":"#db8c25","b":"#ffe646","s":2.2,"r":0.86}
	var mat := Mats.surface(gold if leaves == "flores_ipe" else green)
	_mb.sphere(Transform3D(Basis.IDENTITY,p),size,mat,Color.WHITE,5,9)


func _tree(x: float, z: float, k: float) -> void:
	var base := Vector3(x,0,z)
	if x > 0 and x < 42:
		_site.block(Rect2(x-0.77*k,z-0.77*k,1.54*k,1.54*k),3.7*k)
	_mb.cyl(Transform3D(Basis.IDENTITY,base),0.78*k,0.78*k,0.18,Mats.surface("cimento_liso"),Color.WHITE,16)
	_mb.cyl(Transform3D(Basis.IDENTITY,base),0.68*k,0.68*k,0.2,Mats.surface("grama"),Color.WHITE,16)
	var bark := Mats.surface("tronco")
	_mb.cyl(Transform3D(Basis.IDENTITY,base),0.19*k,0.11*k,2.56*k,bark,Color.WHITE,9)
	for i in 5:
		var a := 2.4*i + x
		var p := base + Vector3(sin(a)*0.86,2.62+0.25*i,cos(a)*0.86)*k
		_mb.tube(PackedVector3Array([base+Vector3.UP*k*1.65,p]),PackedFloat32Array([0.098*k,0.044*k]),bark,Color.WHITE,7)
		var foliage: String = _theme.arvores if i >= 2 and x < 42 and x > 0 else "folhas_amendoeira"
		_bush(p, Vector3(1.08,0.91,1.04)*k,foliage)
	_bush(base+Vector3.UP*3.86*k,Vector3(1.3,1.12,1.22)*k, _theme.arvores)


func _lamp(x: float, z: float) -> void:
	_site.block(Rect2(x-0.16,z-0.16,0.32,0.32),4,false)
	var p := Vector3(x,0,z)
	_mb.cyl(Transform3D(Basis.IDENTITY,p),0.17,0.1,0.6,_steel)
	_mb.cyl(Transform3D(Basis.IDENTITY,p),0.075,0.048,3.95,_steel)
	_mb.cyl(Transform3D(Basis.IDENTITY,p+Vector3.UP*3.93),0.07,0.35,0.22,_steel)
	_mb.cyl(Transform3D(Basis.IDENTITY,p+Vector3.UP*4.15),0.3,0.33,0.28,_lit)
	_mb.cyl(Transform3D(Basis.IDENTITY,p+Vector3.UP*4.43),0.41,0.06,0.24,_steel)
	if x >= 10 and x <= 32:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffc481")
		lamp.omni_range = 9
		lamp.position = p + Vector3.UP*4
		_lamps.append(lamp)
		add_child(lamp)


func _square() -> void:
	var p := Vector3(21,0,26)
	var stone := Mats.surface("meio_fio_granito")
	var water := Mats.surface({"p":"liso","a":"#479ca5","r":0.16,"m":0.3})
	for i in 3:
		var r := 2.5-i*0.15
		_mb.cyl(Transform3D(Basis.IDENTITY,p),r,r,0.18*(1+i),stone,Color.WHITE,36)
	_mb.cyl(Transform3D(Basis.IDENTITY,p),2.03,2.03,0.55,water,Color.WHITE,36)
	_mb.cyl(Transform3D(Basis.IDENTITY,p),0.48,0.2,1.52,stone,Color.WHITE,18)
	_mb.cyl(Transform3D(Basis.IDENTITY,p+Vector3.UP*1.39),0.19,0.89,0.37,stone,Color.WHITE,24)
	_mb.cyl(Transform3D(Basis.IDENTITY,p+Vector3.UP*1.76),0.86,0.86,0.03,water,Color.WHITE,24)
	_site.block(Rect2(18.5,23.5,5,5),1.78)
	var jets := MeshBatch.new()
	var foam := Mats.surface({"p":"liso","a":"#b6eff8","r":0.16})
	for i in 12:
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		var dir := Vector3(sin(TAU*i/12),0,cos(TAU*i/12))
		for j in 9:
			var u := j/8.0
			points.append(dir*(0.78+u) + Vector3.UP*(1.28+0.8*u-2.19*u*u))
			radii.append(lerpf(0.048,0.02,u))
		jets.tube(points,radii,foam,Color.WHITE,6)
	jets.cyl(Transform3D(Basis.IDENTITY,Vector3.UP*1.14),0.11,0.045,0.92,foam)
	_jets.mesh = jets.commit()
	_jets.position = p + Vector3.UP*0.52
	add_child(_jets)
	for side: int in [-1,1]:
		var x := 21+side*10.6
		_box(x,0.16,28.93,15.7,0.32,0.96,stone)
		_site.block(Rect2(x-7.85,28.45,15.7,0.96),0.76)
		for i in 12:
			_bush(Vector3(x-7.25+i*1.32,0.43,28.93),Vector3(0.87,0.46,0.57))
	for i in 7:
		_box(26,0.45,25.2+i*0.083,2.7,0.065,0.068,_wood)
		if i < 4:
			_box(26,0.64+i*0.102,25.15,2.7,0.09,0.064,_wood)
	for x: float in [24.96,27.04]:
		_box(x,0.46,25.15,0.09,0.92,0.095,_steel)
		_box(x,0.23,25.56,0.09,0.46,0.09,_steel)
		_box(x,0.39,25.41,0.09,0.08,0.65,_steel)
	_site.block(Rect2(24.66,25.09,2.68,0.38),1)
	_site.point("bench",Vector3(26,0.52,25.4),Vector3(2.7,1.05,0.79),Vector3(26,0,25.72),0.0)
	_box(16,0.53,23.75,0.66,1.06,0.46,_steel)
	_box(16,1.09,23.75,0.77,0.08,0.49,Mats.surface("inox"))
	_box(16,1.32,23.56,0.68,0.52,0.06,_paint,_color("225891"))
	_box(16,1.35,23.67,0.09,0.09,0.22,Mats.surface("inox"))
	_sign(_data.praca.water.nome,Vector3(16,0.8,23.99),0.62,0.12)
	_site.block(Rect2(15.64,23.54,0.72,0.48),1.52)
	_site.point("water",Vector3(16,0.92,23.75),Vector3(1.1,1.84,0.9),Vector3(16,0,24.57))
	_market()
	_terminal()


func _market() -> void:
	_box(8,0.45,24,4.16,0.9,1.85,_wood)
	for x: float in [6.1,9.9]:
		_box(x,1.34,23.8,0.1,2.68,0.1,_steel)
	_awning(Vector3(8,2.5,23.87),4.82,2.65,_color("bd4f28"))
	_box(8,2.09,25.2,3.86,0.49,0.12,_paint,_color("a94326"))
	_signs.fruit = _sign(_data.praca.fruit.nome.to_upper(),Vector3(8,2.09,25.277),3.45,0.34)
	for i in 5:
		var x := 6.4+0.8*i
		_box(x,0.98,24.15,0.756,0.21,1.4,_wood)
		for j in 15:
			var c := _color(["ebb432","df4436","8ebc41","e9802b","b03a58"][i])
			var p := Vector3(x-0.21+j%3*0.21,1.19+0.07*sin(j),23.65+floorf(j/3.0)*0.24)
			_mb.sphere(Transform3D(Basis.IDENTITY,p),Vector3(0.12,0.128,0.12),_paint,c,4,7)
	_site.block(Rect2(5.9,23.06,4.2,1.88),2.8)
	_site.point("fruit",Vector3(8,1.38,24.3),Vector3(4.58,2.76,2.07),Vector3(8,0,25.7))


func _terminal() -> void:
	var yellow := _color("ffc74a")
	for x: float in [30.3,35.7]:
		_box(x,1.43,22.55,0.12,2.86,0.12,_steel)
	_box(33,2.77,21.85,6.22,0.19,2.13,_steel)
	_box(33,2.81,22.95,6.24,0.59,0.08,_paint,_color("125780"))
	_sign(_data.terminal,Vector3(33,2.81,23.01),5.76,0.39)
	_box(33,1.36,22.56,5.36,1.94,0.14,_paint,yellow)
	_sign(_data.aviso,Vector3(33,1.71,22.65),4.2,0.5,Color("302f32"))
	_sign(_data.parada,Vector3(33,1.12,22.65),4.6,0.33,Color("302f32"))
	_site.block(Rect2(30.2,22.42,5.6,0.31),2.82)
	_site.point("bus",Vector3(33,1.57,22.58),Vector3(6.1,3.14,0.88),Vector3(33,0,23.48))
	for x: float in [29.78,30.6,35.47,36.24]:
		var p := Vector3(x,0,23.1)
		_mb.box_at(p,Vector3(0.46,0.08,0.46),_steel)
		_mb.cyl(Transform3D(Basis.IDENTITY,p),0.21,0.054,0.72,_paint,_color("ff680e"),10)
		_mb.cyl(Transform3D(Basis.IDENTITY,p + Vector3.UP*0.35),0.14,0.118,0.11,_paint,Color.WHITE,10)
		_site.block(Rect2(x-0.17,22.93,0.34,0.34),0.7,false)


func react(id: String) -> void:
	life.react(id)
	if _signs.has(id):
		var sign_: Label3D = _signs[id]
		sign_.modulate = Color("ffb741")
		create_tween().tween_property(sign_,"modulate",Color("fff8de"),1.35)
	if id == "music":
		if not _piano:
			_piano = AudioStreamPlayer.new()
			_piano.stream = _melody()
			_piano.volume_db = -13
			add_child(_piano)
		_piano.play()


func _silence_when_hidden() -> void:
	if is_instance_valid(_piano) and not is_visible_in_tree():
		_piano.stop()


func _exit_tree() -> void:
	if is_instance_valid(_piano):
		_piano.stop()
		_piano.stream = null


func _melody() -> AudioStreamWAV:
	var audio := AudioStreamWAV.new()
	audio.mix_rate = 22050
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(audio.mix_rate * 6)
	var notes := [329.63,392.0,493.88,587.33,523.25,392.0]
	for i in notes.size():
		var freq: float = notes[i]
		for j in audio.mix_rate:
			var t := j / float(audio.mix_rate)
			var phase := t * TAU * freq
			var note := (sin(phase)+0.27*sin(2.001*phase)+0.12*sin(3.004*phase))*minf(1,t*130)*exp(-6*t)
			var at := (int(audio.mix_rate*0.32*i)+j)*2
			pcm.encode_s16(at,pcm.decode_s16(at)+int(17200*note))
	audio.data = pcm
	return audio


func advance(dt: float, boss: Vector3, hour: float) -> void:
	_t += dt
	_jets.rotation.y += dt * 0.33
	_jets.scale.y = 1.0 + 0.036*sin(_t*3.7)
	_traffic.advance(dt,boss)
	life.advance(dt,boss)
	if absf(hour-_last_hour) > 0.035:
		_last_hour = hour
		var day := OfficeBuilder.day_key(hour)
		var key := float(day.get("sol",1))
		_sun.rotation_degrees = Vector3(-24-32*key,lerpf(-55,55,smoothstep(7,18,hour)),0)
		_sun.light_energy = key*1.95
		_sun.light_color = day.get("sol_cor", Color("ffe4bf"))
		for lamp in _lamps:
			lamp.light_energy = 3.2 * (1-smoothstep(0,0.65,key))
			lamp.visible = lamp.light_energy > 0.04
