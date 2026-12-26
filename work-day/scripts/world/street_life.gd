extends Node3D
## Cenografia com movimento. Os adereços fixos entram no lote da quadra.
## A animação é conduzida pelo mesmo relógio que controla o elevador.
const FONT = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
var people := preload("res://scripts/world/street_people.gd").new()
var _ink := Mats.surface({"p":"liso","a":"#ffffff","r":0.48})
var _trim := Mats.surface("metal_escuro")
var _gold := Mats.painted(Color("e6a549"),0.32,0.6)
var _wood := Mats.surface("nogueira_movel")
var _tile := Mats.surface("marmore_branco")
var _blue := Mats.emissive(Color("80efff"),1.18)
var _clock := 0.0
var _ambient_dt := 0.0
var _effect_time := 0.0
var _pieces := {}
var current := ""
var _waves: MultiMeshInstance3D
var _birds: Array[Dictionary] = []
var _flown := 0.0
var _near_birds := false
var _foam: MultiMeshInstance3D
var _counter_lamps: Array[OmniLight3D] = []


func setup(site: Node, data: Dictionary, mb: MeshBatch) -> void:
	var stands := {}
	for entry: Dictionary in site.points:
		var x: float = entry.spot.x
		match entry.id:
			"coffee","tailor":
				stands[entry.id] = Vector3(x,0,6.99)
				_counter(site,mb,x,entry.id)
			"fruit":
				stands.fruit = Vector3(x,0,23.2)
			"music":
				_notes(x)
			"station":
				_board("station",Vector3(x,2.02,8.38),data.ponto_provisorio)
	_board("bus",Vector3(33,3.52,23.02),data.atalho)
	_flowerbeds(site,mb)
	_doves()
	_fountain(site,mb)
	_bottle()
	_basket()
	add_child(people)
	people.setup(data.pessoas,stands)


func _xf(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY,p)


func _rgb(value: String) -> Color:
	return Color(value).srgb_to_linear()


func _item(id: String, mesh: Mesh, p: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = p
	node.hide()
	add_child(node)
	if not _pieces.has(id):
		_pieces[id] = []
	_pieces[id].append({"node":node,"p":p})
	return node


func _counter(site: Node, mb: MeshBatch, x: float, id: String) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x-0.33,2.04,7.83)
	lamp.omni_range = 2.62
	lamp.light_color = Color("ffdfb7")
	lamp.light_energy = 0.96
	lamp.hide()
	_counter_lamps.append(lamp)
	add_child(lamp)
	site.block(Rect2(x-0.82,6.92,1.64,0.81),1.01,false)
	mb.box_at(Vector3(x,0.47,7.45),Vector3(1.58,0.94,0.45),_wood)
	mb.rbox(_xf(Vector3(x,0.954,7.45)),Vector3(1.71,0.076,0.56),0.024,_tile)
	for i in 13:
		mb.box_at(Vector3(x-0.72+i*0.12,0.49,7.69),Vector3(0.028,0.78,0.032),_gold)
	if id == "coffee":
		var machine := Vector3(x-0.49,1.18,7.42)
		mb.rbox(_xf(machine),Vector3(0.36,0.38,0.32),0.038,_trim)
		mb.box_at(machine+Vector3(0,0.08,0.16),Vector3(0.35,0.082,0.076),_gold)
		for i in 2:
			var p := machine+Vector3(0.082*i-0.041,0.085,0.21)
			mb.sphere(_xf(p),Vector3.ONE*0.022,_ink,_rgb("ffeed1"),4,6)
		var c := Vector3(x+0.15,1.0,7.57)
		mb.cyl(_xf(c),0.11,0.128,0.021,_tile)
		mb.cyl(_xf(c),0.058,0.074,0.125,_tile)
		mb.cyl(_xf(c+Vector3.UP*0.124),0.065,0.065,0.004,_wood)
		var steam := MeshBatch.new()
		for i in 3:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for j in 12:
				var a := i*2.094+j*0.39
				points.append(Vector3(sin(a)*0.047,0.047*j,cos(a)*0.047))
				radii.append(0.01-0.0006*j)
			steam.tube(points,radii,Mats.painted(Color("fff2de")) ,Color.WHITE,5)
		_item(id,steam.commit(),c+Vector3.UP*0.127)
	else:
		var cloth := MeshBatch.new()
		for i in 3:
			var p := Vector3(0.42*i,0,0)
			cloth.box_at(p-Vector3.UP*0.47,Vector3(0.404,0.94,0.032),_ink,_rgb(["dd7043","267f8b","e9ae42"][i]))
			for j in 5:
				cloth.box_at(p+Vector3(0,-0.68-j*0.04,0.02),Vector3(0.4,0.015,0.013),_ink)
		cloth.box_at(Vector3(0.42,-0.97,0),Vector3(1.28,0.06,0.08),_gold)
		_item(id,cloth.commit(),Vector3(x+1.54,2.29,7.69))


func _flowerbeds(site: Node, mb: MeshBatch) -> void:
	var leaves := Mats.surface({"p":"grama","a":"#216b42","b":"#5da849","s":2})
	for x: float in [0.96,8.55,16.25,25.75,33.45,41.04]:
		var p := Vector3(x,0,7.55)
		site.block(Rect2(x-0.47,7.23,0.94,0.64),0.94,false)
		mb.rbox(_xf(p+Vector3.UP*0.26),Vector3(0.94,0.56,0.64),0.058,Mats.surface("reboco_terracota"))
		mb.box_at(p+Vector3.UP*0.48,Vector3(0.98,0.08,0.68),_tile)
		for i in 14:
			var n := p+Vector3(sin(i*2.4)*0.36,0.63+0.075*sin(i*1.3),cos(i*2.4)*0.24)
			mb.sphere(_xf(n),Vector3(0.19,0.22,0.18),leaves,Color.WHITE,4,7)
			mb.sphere(_xf(n+Vector3.UP*0.19),Vector3(0.074,0.062,0.076),_ink,_rgb(["fa674f","ffb143","ffecc2"][i%3]),4,6)
	# Arcos de luminárias quentes na face inferior das marquises.
	for entry: Dictionary in site.points:
		if not entry.id in ["coffee","tailor","music","station"]:
			continue
		var spot: Vector3 = entry.spot
		for i in 12:
			var p := Vector3(spot.x-3.52+i*0.64,2.23+0.08*cos(i*1.15),8.21)
			mb.cyl(_xf(p),0.027,0.027,2.49-p.y,_trim,Color.WHITE,6)
			mb.sphere(_xf(p),Vector3(0.053,0.082,0.053),Mats.emissive(Color("ffda94"),1.7),Color.WHITE,4,7)


func _board(id: String, p: Vector3, caption: String) -> void:
	var sign_mesh := MeshBatch.new()
	sign_mesh.rbox(Transform3D.IDENTITY,Vector3(4.24,0.54,0.12),0.05,_ink,_rgb("123951"))
	sign_mesh.box_at(Vector3(0,0.253,0.074),Vector3(4.16,0.043,0.018),_blue)
	var node := _item(id,sign_mesh.commit(),p)
	var label := Label3D.new()
	label.text = caption
	label.font = FONT
	label.font_size = 82
	label.pixel_size = minf(0.005,3.92/FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_CENTER,-1,82).x)
	label.outline_size = 0
	label.position.z = 0.073
	label.modulate = Color("ffda83")
	node.add_child(label)


func _notes(x: float) -> void:
	var note := MeshBatch.new()
	var brass := Mats.emissive(Color("ffc24a"),1.5)
	for axis: float in [-0.12,0.12]:
		note.sphere(_xf(Vector3(axis-0.073,0,0)),Vector3(0.104,0.079,0.054),brass,Color.WHITE,5,8)
		note.box_at(Vector3(axis,0.195,0),Vector3(0.046,0.4,0.043),brass)
	note.box_at(Vector3(0,0.37,0),Vector3(0.27,0.093,0.04),brass)
	var mesh := note.commit()
	for i in 4:
		_item("music",mesh,Vector3(x-1.84+1.18*i,1.03,8.44))


func _basket() -> void:
	var item := MeshBatch.new()
	item.rbox(Transform3D.IDENTITY,Vector3(0.74,0.39,0.58),0.026,_ink,_rgb("d8a361"))
	item.box_at(Vector3(0,0,0.296),Vector3(0.09,0.39,0.03),_ink,_rgb("993f25"))
	item.box_at(Vector3(0,0.133,0),Vector3(0.78,0.1,0.61),_wood)
	for i in 6:
		item.sphere(_xf(Vector3((i%3-1)*0.208,0.219,0.11 if i<3 else -0.11)),Vector3.ONE*0.11,_ink,_rgb(["dc492d","91c62d","ffbd43"][i%3]),4,7)
	_item("fruit",item.commit(),Vector3(8.46,1.48,24.74))


func _bottle() -> void:
	var bottle := MeshBatch.new()
	bottle.cyl(Transform3D.IDENTITY,0.075,0.075,0.18,_blue)
	bottle.cyl(_xf(Vector3.UP*0.18),0.075,0.032,0.039,_blue)
	bottle.cyl(_xf(Vector3.UP*0.219),0.035,0.035,0.018,_tile)
	_item("water",bottle.commit(),Vector3(16,1.133,23.733))


func _batch(mesh: Mesh, amount: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = amount
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _fountain(site: Node, mb: MeshBatch) -> void:
	var marker := Vector3(21,0,28.65)
	mb.cyl(_xf(marker),0.15,0.088,0.91,_trim)
	mb.cyl(_xf(marker+Vector3.UP*0.91),0.16,0.16,0.075,_gold)
	mb.cyl(_xf(marker+Vector3.UP*0.986),0.113,0.113,0.048,_blue)
	site.block(Rect2(20.82,28.49,0.36,0.32),1.03,false)
	site.point("fountain",Vector3(21,1.1,26.25),Vector3(4.63,2.23,5.24),Vector3(21,0,29.42))
	var stream := MeshBatch.new()
	stream.cyl(Transform3D.IDENTITY,0.057,0.026,1,_blue,Color.WHITE,7)
	_waves = _batch(stream.commit(),16)
	var sphere := SphereMesh.new()
	sphere.height = 0.068
	sphere.radius = 0.034
	sphere.radial_segments = 7
	sphere.rings = 4
	sphere.material = Mats.emissive(Color("d7feff"),1.1)
	_foam = _batch(sphere,64)


func _ripples() -> void:
	var pulse := _pulse(5.0) if current == "fountain" else 0.0
	for i in 16:
		var a := i*TAU/16
		var dir := Vector3(cos(a),0,sin(a))
		var center := Vector3(21,0.55,26)+dir*1.87
		var h := 0.13+0.06*sin(_clock*3.4+a*2)+pulse*(1.93+1.46*sin(_clock*4.6+a*2))
		_waves.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(1,h,1)),center))
		for j in 4:
			var t := fposmod(_clock*1.85+j*0.25+i*0.53,1)
			var p := center-dir*0.44*t+Vector3.UP*(h*(1-t*t)+0.52*t*(1-t))
			_foam.multimesh.set_instance_transform(i*4+j,_xf(p))


func _doves() -> void:
	var bird := MeshBatch.new()
	var feather := _rgb("79878d")
	bird.sphere(_xf(Vector3(0,0.127,0)),Vector3(0.078,0.093,0.158),_ink,feather,5,8)
	bird.sphere(_xf(Vector3(0,0.216,0.096)),Vector3(0.057,0.075,0.065),_ink,_rgb("34565a"),5,8)
	bird.box_at(Vector3(0,0.214,0.168),Vector3(0.029,0.02,0.042),_gold)
	bird.box_at(Vector3(0,0.144,-0.163),Vector3(0.129,0.019,0.18),_ink,feather)
	for side: int in [-1,1]:
		bird.box_at(Vector3(0.025*side,0.033,0),Vector3(0.016,0.067,0.019),_gold)
		bird.sphere(_xf(Vector3(0.049*side,0.244,0.117)),Vector3.ONE*0.011,_gold,Color.WHITE,4,6)
	var body := bird.commit()
	var wing := MeshBatch.new()
	wing.sphere(_xf(Vector3(0,0.078,-0.021)),Vector3(0.024,0.124,0.111),_ink,_rgb("64747e"),4,8)
	wing.sphere(_xf(Vector3(0,0.186,-0.057)),Vector3(0.019,0.114,0.079),_ink,_rgb("36454e"),4,8)
	var mesh := wing.commit()
	for i in 7:
		var m := MeshInstance3D.new()
		m.mesh = body
		add_child(m)
		var wings: Array[MeshInstance3D] = []
		for side: int in [-1,1]:
			var w := MeshInstance3D.new()
			w.mesh = mesh
			w.position = Vector3(side*0.06,0.16,0.02)
			m.add_child(w)
			wings.append(w)
		var p := Vector3(24.3+i*0.46,0.016,26.99+sin(i*2.3)*0.66)
		_birds.append({"node":m,"wings":wings,"p":p})


func _flock(dt: float, player: Vector3) -> void:
	var near := player.distance_squared_to(Vector3(25.9,0,26.8)) < 4.6
	if near and not _near_birds and _flown <= 0.0:
		_flown = 6.0
	_near_birds = near
	_flown = maxf(0,_flown-dt)
	for i in _birds.size():
		var entry: Dictionary = _birds[i]
		var node: Node3D = entry.node
		var a := 1.4*i+_clock*0.65
		var f := clampf((6.0-_flown-i*0.051)/5.6,0,1)
		var airborne := smoothstep(0,0.16,f)*(1-smoothstep(0.79,1.0,f))
		var wave := sin(f*PI)
		var p: Vector3 = entry.p
		p += Vector3(cos(a)*0.22,0,sin(a)*0.19)
		node.position = p + Vector3(-5.86*wave*wave,3.65*wave+0.05*airborne*sin(_clock*30+i),2.37*sin(TAU*f))
		node.rotation.y = lerp_angle(-a,atan2(-2.93*sin(TAU*f),2.37*cos(TAU*f)),airborne)
		node.rotation.x = 0.24*maxf(0,sin(a*4))*(1-airborne)
		for j in 2:
			var wing: MeshInstance3D = entry.wings[j]
			wing.rotation.x = -1.82*(1-airborne)
			wing.rotation.z = (1 if j == 0 else -1)*(1.45+0.98*sin(_clock*30.0+i))*airborne
			wing.scale.y = 0.67+0.34*airborne


func react(id: String) -> void:
	for item: Dictionary in _pieces.get(current,[]):
		item.node.hide()
	current = id
	_effect_time = 0.0
	people.react(id)
	if id == "bench" and _flown < 2:
		_flown = 6.0


func _pulse(duration: float) -> float:
	return smoothstep(0,0.35,_effect_time)*(1.0-smoothstep(duration-0.4,duration,_effect_time))


func advance(dt: float, boss: Vector3) -> void:
	_clock += dt
	_effect_time += dt
	people.advance(dt,boss)
	for lamp in _counter_lamps:
		lamp.visible = lamp.position.distance_squared_to(boss) < 40
	# As partículas da água e a revoada não exigem 120 atualizações por segundo.
	_ambient_dt += dt
	if _ambient_dt >= (0.019 if current == "fountain" or _flown > 0.01 else 0.038):
		_ripples()
		_flock(_ambient_dt,boss)
		_ambient_dt = 0.0
	if current.is_empty():
		return
	var duration := 5.0 if current in ["station","bus","fountain"] else 2.57
	var pulse := _pulse(duration)
	var index := 0
	for entry: Dictionary in _pieces.get(current,[]):
		var node: MeshInstance3D = entry.node
		node.visible = pulse > 0
		match current:
			"music":
				var t := fposmod(_effect_time*0.78+index*0.25,1.0)
				node.position = entry.p + Vector3(sin(_clock*4+index)*0.36,t*1.72,0)
				node.rotation.z = 0.26*sin(index+_clock*5)
				node.scale = Vector3.ONE*maxf(0.002,sin(t*PI)*pulse)
			"coffee":
				node.rotation.y = _clock*4
				node.scale.y = maxf(0.002,(1.0+0.15*sin(_clock*5))*pulse)
			"tailor","station","bus","water":
				node.scale.y = maxf(0.002,pulse)
			"fruit":
				node.position = entry.p+Vector3(0,0.24*sin(pulse*PI),-0.74*(1-pulse))
				node.scale = Vector3.ONE*maxf(0.002,pulse)
		index += 1
	if _effect_time >= duration:
		current = ""
