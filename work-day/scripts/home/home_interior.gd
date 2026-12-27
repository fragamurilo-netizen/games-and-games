extends Node3D
## Acabamento de perto. As paredes e as folhas móveis usam os mesmos vãos
## da navegação. A vista de planta esconde este nó inteiro.
const HALF := 0.069
const LINTEL := 2.17
const OUTDOOR := ["", "V", "J"]
var doors: Array[Dictionary] = []
var _home: HomeSim
var _hands: Array[MeshInstance3D] = []
var _minute := -1
var _layout: OfficeLayout
var _mb: MeshBatch
var _mats := {}
var _fixtures: Array[OmniLight3D] = []
var _height := 2.7
var _night := false
var _window_lights: MeshInstance3D
var _glass: Material
var _bulb: Material


func build(home: HomeSim) -> void:
	_home = home
	_layout = home.layout
	_height = _layout.height
	_glass = Mats.glass(Color("acdbec"), 0.16)
	_bulb = Mats.emissive(Color("ffe5b8"), 1.95)
	_mb = MeshBatch.new()
	for edge: Dictionary in _layout.walls:
		_wall(edge)
	for gap: Dictionary in _layout.doors:
		_door(gap)
	_roof()
	_finish("Casca")
	_details()
	_finish("Ambientes")
	_neighborhood()
	advance(0.0, [], not home.morning)


func _m(key: String) -> Material:
	if not _mats.has(key):
		_mats[key] = Mats.surface(key)
	return _mats[key]


func _finish(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = _mb.commit()
	add_child(mi)
	_mb = MeshBatch.new()
	return mi


func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func _box(t: Transform3D, x: float, y: float, z: float, w: float, h: float, d: float, finish: String) -> void:
	_mb.box(t.translated_local(Vector3(x, y, z)), Vector3(w, h, d), _m(finish))


func _axis(edge: Dictionary) -> Transform3D:
	# X local acompanha a planta. Z positivo aponta para o lado direito da
	# aresta horizontal ou o esquerdo da vertical.
	var a: Vector2 = edge.a
	var b: Vector2 = edge.b
	var center := (a + b) * 0.5
	return Transform3D(Basis(Vector3.UP, 0.0 if a.y == b.y else -PI/2.0), Vector3(center.x, 0, center.y))


func _sides(edge: Dictionary) -> Array:
	return [edge.left, edge.right] if edge.a.y == edge.b.y else [edge.right, edge.left]


func _wall(edge: Dictionary) -> void:
	var t := _axis(edge)
	var span: float = edge.a.distance_to(edge.b)
	var sides := _sides(edge)
	# O contorno do lote é externo. O passeio e o acesso à garagem são livres.
	if sides[0] in OUTDOOR and sides[1] in OUTDOOR:
		return
	var outer: bool = sides[0] in OUTDOOR or sides[1] in OUTDOOR
	var inside: String = sides[1] if sides[0] in OUTDOOR else sides[0]
	var glass: bool = outer and inside not in _layout.data.sem_janela and span > 2.55
	var frame := minf(2.85, span * 0.55)
	var sill := 1.06 if inside in ["F","Q","Z"] else 0.76
	if inside == "Q" and edge.a.y == 3 and edge.b.y == 3:
		sill = 1.41
	var top := 2.26
	var sign_in := 1.0 if sides[0] in OUTDOOR else -1.0
	for i in 2:
		var side := (i * 2.0 - 1.0)
		var room: String = sides[i]
		var yard: bool = room in OUTDOOR
		var paint: String = "reboco_creme" if yard else _layout.rooms[room].parede
		if room == "Q" and edge.a.y == 3 and edge.b.y == 3:
			paint = "tinta_verde_musgo"
		if room == "S" and edge.a.y == 8 and edge.b.y == 8:
			paint = "tinta_menta"
		var depth := side * HALF * 0.5
		if glass:
			for end: float in [-1, 1]:
				_box(t, end * (span + frame) * 0.25, _height * 0.5, depth,
					(span-frame)*0.5, _height, HALF, paint)
			_box(t, 0, sill/2, depth, frame, sill, HALF, paint)
			_box(t, 0, (_height+top)/2, depth, frame, _height-top, HALF, paint)
		else:
			_box(t, 0, _height/2, depth, span, _height, HALF, paint)
		if yard:
			_box(t, 0, 0.17, side*0.075, span, 0.34, 0.035, "soco_pedra")
		else:
			_box(t, 0, 0.06, side*0.077, span, 0.12, 0.026, "rodape_madeira")
			_box(t, 0, 0.123, side*0.078, span, 0.011, 0.016, "madeira_clara")
			_box(t, 0, _height-0.046, side*0.084, span, 0.093, 0.052, "rodape_branco")
			_box(t, 0, _height-0.019, side*0.11, span, 0.038, 0.068, "rodape_branco")
	if glass:
		_window(t, frame, sill, top, sign_in, inside)


func _window(t: Transform3D, w: float, bot: float, top: float, facing: float, room: String) -> void:
	var height := top-bot
	var y := (top+bot)*0.5
	_mb.box(t.translated_local(Vector3(0, y, 0)), Vector3(w-0.08, height-0.06, 0.005), _glass)
	for x: float in [-w/2, 0, w/2]:
		_box(t, x, y, 0, 0.056, height, 0.143, "metal_grafite")
	for level: float in [bot, top-0.27, top]:
		_box(t, 0, level, 0, w, 0.043, 0.143, "metal_grafite")
	_box(t, 0, bot-0.032, 0, w+0.14, 0.058, 0.275, "marmore_travertino")
	_box(t, 0.021, y-0.1, facing*0.092, 0.024, 0.16, 0.044, "latao_escovado")
	# Cortinas drapeadas com pregas em profundidade e faixa de tecido.
	if room in ["S", "Q", "F"]:
		_box(t, 0, top+0.13, facing*0.18, w+0.54, 0.032, 0.032, "metal_grafite")
		for side: float in [-1, 1]:
			for j in 8:
				var x := side * (w*0.5 + 0.16 - 0.068*j)
				var z := facing * (0.18 + 0.055 * (j % 2))
				_box(t, x, y+0.044, z, 0.082, height+0.16, 0.064, "tecido_bege" if j%2 else "lencol_branco")
				_box(t, x, top+0.10, facing*0.18, 0.024, 0.115, 0.049, "latao_escovado")


func _door(gap: Dictionary) -> void:
	var t := _axis(gap)
	var span: float = gap.a.distance_to(gap.b)
	var big := span >= 2.6
	var h := 2.38 if big else LINTEL
	var sides := _sides(gap)
	for i in 2:
		var paint: String = "reboco_creme" if sides[i] in OUTDOOR else _layout.rooms[sides[i]].parede
		_box(t, 0, (_height+h)/2, HALF*(i-0.5), span, _height-h, HALF, paint)
	for side: float in [-1,1]:
		_box(t, side*(span*0.5-0.009), h*0.5, 0, 0.046, h, 0.16, "madeira_batente")
		_box(t, side*(span*0.5+0.02), h*0.5, 0, 0.084, h, 0.194, "madeira_batente")
	_box(t, 0, h+0.023, 0, span+0.13, 0.085, 0.194, "madeira_batente")
	_box(t, 0, 0.009, 0, span, 0.018, 0.197, "granito_cinza")
	var frame := _mb
	_mb = MeshBatch.new()
	var id := Transform3D.IDENTITY
	if big:
		_box(id, 0, h*0.5, 0, span-0.06, h, 0.048, "metal_grafite")
		for j in 15:
			_box(id, 0, (j+0.5)*h/15, 0, span-0.09, h/15-0.014, 0.069, "metal_preto")
	else:
		var wood := "nogueira_movel" if gap.entrada else "madeira_porta"
		_box(id, 0, h/2, 0, span-0.053, h-0.04, 0.044, wood)
		for j in 5:
			_box(id, 0, 0.29+0.39*j, 0, span-0.12, 0.013, 0.049, "madeira_escura")
		_box(id, 0.355, 1.046, 0, 0.082, 0.196, 0.067, "metal_grafite")
		_box(id, 0.355, 1.046, 0, 0.04, 0.14, 0.077, "latao_escovado")
	var leaf := _finish("Porta_%02d" % doors.size())
	_mb = frame
	leaf.transform = t
	var direction := 1.0 if t.origin.x < 2.0 or t.origin.x == 11.5 else -1.0
	doors.append({"leaf":leaf, "rest":t, "open":0.0, "delay":0.0, "span":span,
		"garage":big, "bathroom":"B" in sides, "height":h, "slide":direction})


func advance(dt: float, positions: Array[Vector3], night: bool) -> void:
	var minute := floori(_home.hour*60.0)
	if minute != _minute:
		_minute = minute
		_hands[0].rotation.z = -TAU * (minute % 720) / 720.0
		_hands[1].rotation.z = -TAU * (minute % 60) / 60.0
	for door: Dictionary in doors:
		var rest: Transform3D = door.rest
		var gate: bool = door.garage
		var near := false
		for actor: Vector3 in positions:
			var offset := actor - rest.origin
			if absf(offset.dot(rest.basis.x)) < (2.0 if gate else 0.87) and absf(offset.dot(rest.basis.z)) < (4.75 if gate else 1.45):
				near = true
				break
		door.delay = 0.58 if near else maxf(0.0, door.delay - dt)
		if door.bathroom and _home.bathroom_locked():
			door.delay = 0
		var target := 1.0 if door.delay > 0 else 0.0
		if is_equal_approx(door.open, target):
			continue
		var rate := 2.40 if gate else 3.5
		door.open = move_toward(door.open, target, rate*dt)
		var amount := smoothstep(0.0, 1.0, door.open)
		var leaf: MeshInstance3D = door.leaf
		if gate:
			leaf.position = rest.origin + Vector3.UP * float(door.height) * amount * 0.96
			leaf.scale.y = 1.0 - 0.96*amount
		else:
			leaf.position = rest.origin + rest.basis.x * float(door.slide) * amount
	if night != _night:
		_night = night
		for light: OmniLight3D in _fixtures:
			light.light_energy = light.get_meta("power") * (1.0 if night else 0.74)
		_window_lights.visible = night


func _roof() -> void:
	var t := _at(11, _height, 8)
	_box(t, 0, 0.08, 0, 22.86, 0.16, 10.91, "tinta_off_white")
	_box(t, 0, 0.18, 0, 22.92, 0.05, 10.97, "laje_manta")
	for sign_: float in [-1, 1]:
		_box(t, 0, 0.068, sign_*5.46, 22.94, 0.177, 0.042, "nogueira_movel")
		_box(t, sign_*11.43, 0.068, 0, 0.045, 0.177, 10.92, "nogueira_movel")
	for i in 14:
		_box(t, -10.5 + i*1.56, -0.082, 5.21, 0.095, 0.145, 0.53, "madeira_clara")
	# Beiral sobre a entrada e arandelas da fachada.
	_box(t, -5.5, -0.17, 5.87, 2.81, 0.12, 1.64, "madeira_forro")
	for x: float in [4.63, 6.37, 17.52, 21.52]:
		_box(t, x-11, -0.88, 5.14, 0.19, 0.34, 0.14, "metal_preto")
		_mb.box_at(Vector3(x, _height-0.88, 13.21), Vector3(0.128, 0.227, 0.064), _bulb)


func _light(pos: Vector3, shade: Color, power: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	add_child(lamp)
	lamp.position = pos
	lamp.light_color = shade
	lamp.light_energy = power*0.74
	lamp.omni_range = reach
	lamp.omni_attenuation = 0.85
	lamp.set_meta("power", power)
	_fixtures.append(lamp)


func _fixture(x: float, z: float, pendant := false) -> void:
	var t := _at(x, _height-0.051, z)
	var room := _layout.room_at(t.origin)
	var wide: bool = room in ["G","S","Z"]
	var drop := 0.46 if pendant else 0.06
	_mb.cyl(t, 0.117, 0.117, 0.052, _m("metal_grafite"))
	if pendant:
		_mb.cyl(t.translated_local(Vector3.DOWN*drop), 0.012, 0.012, drop, _m("metal_preto"), Color.WHITE, 6)
		_mb.cyl(t.translated_local(Vector3.DOWN*(drop+0.17)), 0.264, 0.072, 0.205, _m("latao_escovado"), Color.WHITE, 22)
		_mb.sphere(t.translated_local(Vector3.DOWN*(drop+0.142)), Vector3(0.118,0.084,0.118), _bulb)
	else:
		_mb.cyl(t.translated_local(Vector3.DOWN*drop), 0.275, 0.27, 0.089, _m("madeira_escura"), Color.WHITE, 24)
		_mb.cyl(t.translated_local(Vector3.DOWN*(drop+0.027)), 0.245, 0.245, 0.032, _bulb, Color.WHITE, 24)
	var power := 1.03 if pendant else (1.68 if wide else 1.29)
	_light(Vector3(x, _height-drop-0.31, z), Color(_layout.rooms[room].luz), power, 5.5 if wide else 4.0)


func _picture(x: float, z: float, yaw: float, variant: int) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw), Vector3(x,1.55,z))
	_box(t, 0, 0, 0.102, 0.91, 1.12, 0.057, "nogueira_movel")
	_box(t, 0, 0, 0.132, 0.828, 1.031, 0.012, "papelada")
	_box(t, 0, 0, 0.143, 0.72, 0.91, 0.014, "tinta_pessego" if variant%2 else "tinta_menta")
	# Gravura geométrica de sol, serra e lago.
	var sun := t.translated_local(Vector3(-0.15+0.139*variant, 0.19, 0.156))
	_mb.cyl(sun.rotated_local(Vector3.RIGHT, PI/2), 0.124, 0.124, 0.012, _m("tinta_coral"), Color.WHITE, 22)
	for j in 2:
		var z0 := 0.17 + j*0.005
		var y := 0.125 - 0.17*j + (variant%2)*0.07
		_mb.tri(t*Vector3(-0.36, -0.22, z0), t*Vector3(-0.26+0.46*j, y, z0),
			t*Vector3(0.36,-0.22,z0), t.basis.z, _m("tinta_verde_musgo" if j else "tinta_azul_marinho"))
	_box(t, 0, -0.335, 0.164, 0.72, 0.24, 0.009, "tinta_verde_agua")
	for i in 4:
		_box(t, 0.07*sin(i*1.7), -0.265-0.046*i, 0.172, 0.32-i*0.059, 0.011, 0.01, "papelada")


func _details() -> void:
	for p: Vector2 in [Vector2(3,5.54), Vector2(8.7,5.53), Vector2(12.5,5.2), Vector2(15.56,5.2),
		Vector2(3.7,10), Vector2(14.25,10.7), Vector2(19.5,5.7), Vector2(19.5,10.3)]:
		_fixture(p.x, p.y)
	_fixture(8.1,10.4,true)
	_fixture(9.07,10.4,true)
	_light(Vector3(5.5, 2.27, 13.96), Color("ffd39b"), 1.1, 3.4)
	_light(Vector3(19.5, 2.37, 13.97), Color("ffe8b2"), 0.97, 3.5)
	# A parede da televisão é ripada até o teto. A sala se abre para a mesa de jantar.
	var t := _at(4,0,8)
	for i in 33:
		_box(t, -1.52+i*0.095, 1.34, 0.089, 0.061, 2.44, 0.035, "nogueira_movel" if i%4 else "madeira_clara")
	for i in 2:
		_picture(6.22+i*1.10,8,0,i)
	_clock()
	_oven()
	_picture(6,5.3,PI/2,0)
	_picture(6,5.35,-PI/2,1)
	# Marcenaria com portas separadas, puxadores, iluminação e pequenos utensílios.
	t = _at(14.52,0,8)
	_box(t, 0, 1.205, 0.154, 2.82, 0.73, 0.021, "azulejo_metro")
	_box(t, 0, 1.953, 0.259, 2.72, 0.79, 0.355, "nogueira_movel")
	for i in 4:
		var x := -1.02+i*0.68
		_box(t, x, 1.951, 0.448, 0.667, 0.761, 0.033, "tinta_verde_musgo")
		_box(t, x, 1.628, 0.487, 0.208, 0.018, 0.031, "latao_escovado")
	_box(t, 0.08,0.468,0.524,2.34,0.739,0.209,"madeira_clara")
	_box(t, 0.08,0.06,0.38,2.20,0.12,0.35,"nogueira_movel")
	for i in 4:
		var x := -0.79+i*0.58
		_box(t,x,0.46,0.63,0.57,0.71,0.036,"nogueira_movel")
		_box(t,x,0.74,0.659,0.224,0.022,0.035,"latao_escovado")
	_mb.box_at(Vector3(14.52,1.553,8.363),Vector3(2.56,0.022,0.042),_bulb)
	_light(Vector3(14.5,1.42,8.57), Color("ffdea9"), 0.59, 1.86)
	for i in 3:
		var jar := _at(14.47 + i*0.154,0.88,8.4)
		_mb.cyl(jar,0.065,0.067,0.165+0.032*i,_m("loucas"),Color.WHITE,10)
		_mb.cyl(jar.translated_local(Vector3.UP*(0.166+0.032*i)),0.071,0.071,0.03,_m("nogueira_movel"),Color.WHITE,10)
	# Bancada de estudo, livros e quadro de recados.
	t = _at(9.79,0,3)
	_box(t,0,1.64,0.223,1.86,0.054,0.31,"nogueira_movel")
	for i in 10:
		var h := 0.23 + 0.046*(i%3)
		_box(t,-0.82+0.097*i,1.669+h/2,0.214,0.082,h,0.228,
			["tinta_azul_marinho","tinta_menta","tinta_coral","papelada"][i%4])
	_box(t,0.15,1.21,0.105,1.23,0.634,0.068,"madeira_clara")
	for i in 4:
		_box(t,-0.266+0.259*i,1.2+0.08*(i%2),0.144,0.21,0.25,0.01,"papelada")
		_box(t,-0.266+0.259*i,1.297+0.08*(i%2),0.157,0.04,0.039,0.02,"tinta_coral")
	# Armário suspenso de lavanderia e espelheira.
	_box(_at(15,1.79,3),0,0,0.265,1.39,0.76,0.36,"madeira_branca")
	for x: float in [14.94,15.06]:
		_box(_at(x,1.73,3),0,0,0.465,0.025,0.20,0.033,"inox")
	_box(_at(12.5,1.58,7),0,0,-0.122,1,1.07,0.11,"madeira_clara")
	_box(_at(12.5,1.58,7),0,0,-0.189,0.923,0.987,0.031,"inox")
	# Luminárias individuais na cabeceira.
	for x: float in [1.81,4.19]:
		t = _at(x,0,3.83)
		_box(t,0,0.29,0,0.52,0.58,0.49,"nogueira_movel")
		_box(t,0,0.39,0.26,0.46,0.238,0.035,"madeira_clara")
		_box(t,0,0.39,0.286,0.092,0.013,0.021,"latao_escovado")
		_mb.cyl(t.translated_local(Vector3.UP*0.579),0.113,0.064,0.23,_m("latao_escovado"))
		_mb.cyl(t.translated_local(Vector3.UP*0.81),0.168,0.116,0.191,_bulb)
		_light(Vector3(x,0.964,3.81), Color("ffd09d"), 0.48, 1.46)


func _neighborhood() -> void:
	# Um quarteirão simples fecha o horizonte. As janelas acesas são uma única
	# malha sem luzes adicionais e os lotes não projetam sombras dentro da casa.
	var windows := MeshBatch.new()
	var amber := Mats.emissive(Color("ffd798"),1.1)
	var t := _at(11,0,8)
	_box(t,0,-0.094,0,126,0.12,113,"grama_aparada")
	_box(t,0,-0.041,8.1,83,0.053,2.27,"calcada")
	_box(t,0,-0.049,12.44,83,0.044,6.41,"asfalto")
	_box(t,0,-0.041,16.47,83,0.053,1.67,"calcada")
	for j in 25:
		_box(t,-36+j*3, -0.023,12.45,1.26,0.009,0.094,"faixa_amarela")
	# Muro apenas nas laterais e nos fundos.
	_box(t,0,0.73,-8,22.08,1.46,0.13,"reboco_terracota")
	for side: float in [-1,1]:
		_box(t,side*11,0.73,-6.5,0.127,1.46,3,"reboco_terracota")
		_box(t,side*11,0.59,6,0.127,1.18,2,"reboco_terracota")
	for i in 4:
		t = Transform3D(Basis(Vector3.UP,i*PI/2), Vector3(11,0,8))
		for j in 9:
			var x := (j-4)*7.8
			var z := -19.0 - (j%3)*1.4
			var floors := 2 + ((i+j*7)%3)
			var h := floors*2.98
			var finish: String = ["reboco_creme","reboco_terracota","reboco_branco","reboco_verde"][(j+i)%4]
			_box(t,x,h*0.5,z-2.35,7.21,h,4.7,finish)
			_box(t,x,h,z-2.35,7.55,0.22,5.08,"telha_escura")
			for floor_id in floors:
				for col in 3:
					var loc := Vector3(x+2.17*(col-1),1.59+floor_id*2.98,z+0.029)
					_mb.box(t.translated_local(loc),Vector3(1.24,1.29,0.08),_m("vidro_escuro"))
					if (floor_id+j+col*2)%5 < 2:
						windows.box(t.translated_local(loc+Vector3.BACK*0.054),Vector3(1.07,1.14,0.02),amber)
			if j%2 == 1:
				var tree := t.translated_local(Vector3(x-1.6,0,z+0.99))
				_mb.cyl(tree,0.137,0.105,2.31,_m("tronco"),Color.WHITE,7)
				for branch in 3:
					var p := tree.translated_local(Vector3(0.74*cos(branch*2.4),2.41+branch*0.39,0.49*sin(branch*2.4)))
					_mb.sphere(p,Vector3(1.28,1.44,1.39),_m("folha_verde"),Color.WHITE,5,9)
	var block := _finish("Rua")
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mb = windows
	_window_lights = _finish("Vizinhos")
	_window_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_window_lights.visible = false


func _clock() -> void:
	# Mesmo relógio da rotina. Os ponteiros só mudam no minuto seguinte.
	var center := Vector3(9.96,1.84,8.112)
	var face := Transform3D(Basis(Vector3.RIGHT,PI/2),center)
	_mb.cyl(face,0.367,0.367,0.084,_m("nogueira_movel"),Color.WHITE,48)
	_mb.cyl(face.translated_local(Vector3.UP*0.084),0.318,0.318,0.015,_m("papelada"),Color.WHITE,48)
	for i in 12:
		var dial := Transform3D(Basis(Vector3.BACK,i*TAU/12.0),center)
		_box(dial,0,0.271,0.107,0.018,0.052,0.014,"metal_grafite")
	_mb.cyl(face.translated_local(Vector3.UP*0.114),0.028,0.028,0.041,_m("latao_escovado"))
	var frame := _mb
	for i in 2:
		_mb = MeshBatch.new()
		_box(Transform3D.IDENTITY,0,0.078+0.031*i,0.123+0.012*i,0.024-i*0.009,0.174+i*0.067,0.009,"metal_preto")
		var hand := _finish("Ponteiro"+str(i))
		hand.position = center
		_hands.append(hand)
	_mb = frame


func _oven() -> void:
	var t := _at(12.5,0,8.4)
	_box(t,0,0.384,0.312,0.676,0.53,0.038,"metal_preto")
	_box(t,0,0.362,0.335,0.558,0.32,0.015,"vidro_escuro")
	_box(t,0,0.604,0.371,0.62,0.03,0.035,"inox")
	for i in 5:
		var knob := t.translated_local(Vector3(-0.258+0.129*i,0.749,0.302))
		_mb.cyl(knob.rotated_local(Vector3.RIGHT,PI/2),0.041,0.038,0.043,_m("metal_preto"),Color.WHITE,12)
		_box(knob,0,0.019,0.046,0.009,0.024,0.006,"loucas")
	for x: float in [-0.18,0.18]:
		for z: float in [-0.12,0.14]:
			_mb.cyl(t.translated_local(Vector3(x,0.899,z)),0.071,0.07,0.024,_m("inox"))
			_box(t,x,0.921,z,0.227,0.012,0.013,"metal_grafite")
			_box(t,x,0.921,z,0.013,0.012,0.216,"metal_grafite")
	_box(t,0,2.22,-0.139,0.358,0.91,0.322,"inox")
	_box(t,0,1.79,-0.018,0.926,0.118,0.58,"inox")
	_box(t,0,1.782,0.276,0.86,0.046,0.017,"metal_grafite")
	for i in 4:
		_box(t,0.214+i*0.052,1.785,0.294,0.03,0.021,0.014,"loucas")
