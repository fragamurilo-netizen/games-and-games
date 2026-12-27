extends SubViewportContainer
## A planta e as vistas a pé usam uma só cena, com os mesmos moradores e objetos.

signal room_selected(id: String)
signal drive_finished
var walk := preload("res://scripts/home/home_walk.gd").new()
var interior := preload("res://scripts/home/home_interior.gd").new()
var shower := preload("res://scripts/home/home_shower.gd").new()
var props := preload("res://scripts/home/home_props.gd").new()
var _low_walls: MeshInstance3D
var car: Node3D
var moving_view := false
var driving := false
var _ride := 0.0
var _route := PackedVector3Array()
var _board := Vector3.ZERO

var home: HomeSim
var view := SubViewport.new()
var room := Node3D.new()
var eye := Camera3D.new()
var lamp: DirectionalLight3D
var _lights: Array[OmniLight3D] = []
var _actors := {}
var _focus := ""
var _clock := 0.0
var _dog_tail: Node3D
var _dog_legs: Array[Node3D] = []
var _animation: Tween
var _market: MeshInstance3D
var _dirty: MeshInstance3D
var _cover: MeshInstance3D
var _dish: MeshInstance3D
var _render := true


func setup(sim: HomeSim) -> void:
	home = sim
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Clique em um cômodo para chegar mais perto. Use o botão direito para ver a casa inteira."
	view.own_world_3d = true
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	view.add_child(room)
	room.add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.current = true
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	focus("", true)
	_render = DisplayServer.get_name() != "headless"
	room.add_child(interior)
	room.add_child(shower)
	room.add_child(props)
	shower.build(home)
	walk.setup(home, shower)
	if not _render:
		for id: String in ["boss", "conjuge", "filho", "cachorro"]:
			_actor(id, {})
		update_scene(true)
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10282d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3ebff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	eye.environment = env
	lamp = DirectionalLight3D.new()
	room.add_child(lamp)
	lamp.rotation_degrees = Vector3(-57, -43, 0)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 55
	var geometry := OfficeBuilder.new()
	room.add_child(geometry)
	geometry.layout = home.layout
	geometry.ctx = {"identity": {}, "altura": home.layout.height, "empresa_nome": "", "andar": 0}
	geometry._floors()
	geometry.ctx["home_car_parent"] = room
	geometry._furniture()
	props.objects = geometry.objects
	props.build(home)
	car = geometry.ctx.get("home_car")
	_shell()
	interior.build(home)
	interior.hide()
	for id: String in ["Q", "Z", "F", "S", "B", "G"]:
		var light := OmniLight3D.new()
		room.add_child(light)
		light.position = home.layout.room_center(id) + Vector3.UP * 2.9
		light.light_color = Color(home.layout.rooms[id].luz)
		light.omni_range = 6.5
		light.omni_attenuation = 0.62
		_lights.append(light)
	_actor("boss", home.boss_look)
	for m: Dictionary in home.family:
		var looks := {"sexo": m.sexo, "nome": m.nome, "idade": m.idade,
			"altura": 1.78 if m.id == "filho" else (1.73 if m.sexo == "m" else 1.66),
			"cabelo": "ondulado" if m.sexo == "f" else "curto", "blusa": "camiseta", "calca": "calca_jeans",
			"cor_blusa": "#e89425" if m.id == "filho" else "#af4259", "calcado": "tenis"}
		looks.cor_camisa = looks.cor_blusa
		_actor(m.id, looks)
	update_scene(true)


func _mesh(batch: MeshBatch, parent: Node3D = room) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	parent.add_child(mi)
	mi.mesh = batch.commit()
	return mi


func _tone(value: String) -> Material:
	return Mats.surface({"p":"liso", "a":"#" + value})


func _shell() -> void:
	var mb := MeshBatch.new()
	var wood := Mats.surface("nogueira_movel")
	var porcelain := Mats.surface("lencol_branco")
	var teal := _tone("25706f")
	var red := _tone("c85939")
	var cream := _tone("f6da9e")
	var leaf := _tone("3a835d")
	for w: Dictionary in home.layout.walls:
		var a: Vector2 = w.a
		var b: Vector2 = w.b
		var outer: bool = w.left == "" or w.right == ""
		var garden: bool = w.left in ["J", "V"] or w.right in ["J", "V"]
		var height := 0.36 if outer and garden else (1.94 if a.y == 3 and b.y == 3 else 0.62)
		var mid := (a + b) * 0.5
		var base := Vector3(mid.x, 0, mid.y)
		var width := Vector3(maxf(absf(a.x-b.x), 0.14), 0, maxf(absf(a.y-b.y), 0.14))
		mb.box_at(base + Vector3.UP * height * 0.5, width + Vector3.UP * height, cream if not outer else teal)
		mb.box_at(base + Vector3.UP * height, width + Vector3(0.04, 0.08, 0.04), wood)
	_low_walls = _mesh(mb)
	mb = MeshBatch.new()
	# Colchas, tapetes, piso de entrada, pratos, almofadas e cadeiras.
	for point: Vector3 in [Vector3(3,0,4.92), Vector3(7,0,5.12)]:
		var width := 1.6 if point.x == 3 else 0.97
		var material := red if point.x == 3 else teal
		mb.rbox(Transform3D(Basis.IDENTITY, point + Vector3.UP*0.61), Vector3(width,0.095,1.45),0.045,material)
		for i in 3:
			mb.box_at(point + Vector3(0,0.66,0.38+i*0.08), Vector3(width-0.06,0.01,0.03), cream)
	for mat: Array in [[3.8,9.9,4.4,2.3], [3.0,6.57,2.8,0.9],[13.7,9.55,3.0,0.70]]:
		var p := Vector3(mat[0],0.012,mat[1])
		mb.box_at(p, Vector3(mat[2],0.02,mat[3]), teal)
		for side: float in [-1,1]:
			mb.box_at(p+Vector3.RIGHT*(float(mat[2])*0.5-0.10)*side+Vector3.UP*0.012, Vector3(0.04,0.012,mat[3]),cream)
	for i in 3:
		mb.box_at(Vector3(5.5,0.012,13.3+i*0.64), Vector3(1.45,0.02,0.50),cream)
	for x: float in [3.35,4.65]:
		mb.rbox(Transform3D(Basis(Vector3.RIGHT, -0.43), Vector3(x,0.74,11.57)), Vector3(0.47,0.44,0.2),0.09, red)
	for x: float in [8.15, 9.05]:
		for side: float in [-1,1]:
			var pos := Vector3(x,0,10.4+side*0.98)
			mb.rbox(Transform3D(Basis.IDENTITY,pos+Vector3.UP*0.45),Vector3(0.5,0.1,0.45),0.04, teal)
			mb.box_at(pos+Vector3(0,0.68,side*0.21),Vector3(0.5,0.5,0.06),wood)
			for leg: float in [-0.19,0.19]:
				mb.box_at(pos+Vector3(leg,0.22,0),Vector3(0.045,0.44,0.31),wood)
	# Acesso de carro e detalhes do jardim.
	mb.box_at(Vector3(19.5,0.012,14.0),Vector3(3.1,0.02,2.0),Mats.surface("cimento_quintal"))
	for x: float in [2.7, 6.2, 11.8, 17.1]:
		var pos := Vector3(x,0,0.95)
		mb.cyl(Transform3D(Basis.IDENTITY,pos),0.13,0.08,1.58,wood)
		for i in 4:
			var p := pos+Vector3(0.44*cos(i*2.1),1.7+i*0.18,0.36*sin(i*2.1))
			mb.sphere(Transform3D(Basis.IDENTITY,p),Vector3(0.69,0.84,0.68),leaf if i%2==0 else teal)
	for i in 22:
		var x := 0.43+float(i)*0.72
		if absf(x - 5.5) < 1.3:
			continue
		mb.sphere(Transform3D(Basis.IDENTITY,Vector3(x,0.19,14.44)),Vector3(0.47,0.35,0.38), leaf)
		mb.sphere(Transform3D(Basis.IDENTITY,Vector3(x,0.53,14.44)),Vector3.ONE*0.085,red if i%2==0 else cream)
	_mesh(mb)
	mb = MeshBatch.new()
	for i in 4:
		mb.cyl(Transform3D(Basis.IDENTITY,Vector3(14.3,0.95+i*0.045,8.4)),0.13,0.17,0.045,porcelain)
	_dirty = _mesh(mb)
	mb = MeshBatch.new()
	for i in 3:
		mb.sphere(Transform3D(Basis.IDENTITY,Vector3(8.48+i*0.12,0.86,10.4)),Vector3.ONE*0.105,red if i%2 else cream)
	_market = _mesh(mb)
	mb = MeshBatch.new()
	for i in 5:
		mb.rbox(Transform3D(Basis(Vector3.UP,i*0.2),Vector3(15.94,0.08+0.075*i,4.3)),Vector3(0.46,0.11,0.39),0.05,teal if i%2 else cream)
	_cover = _mesh(mb)
	mb = MeshBatch.new()
	mb.sphere(Transform3D(Basis.IDENTITY,Vector3(18.6,0.13,1)),Vector3(0.14,0.065,0.14),wood)
	_dish = _mesh(mb)


func _actor(id: String, looks: Dictionary) -> void:
	var pivot := Node3D.new()
	room.add_child(pivot)
	pivot.name = id
	_actors[id] = {"node": pivot, "anim": null, "job": null, "dest": Vector3.INF, "path": PackedVector3Array(), "pose": "em_pe"}
	if not _render:
		return
	if id == "cachorro":
		_dog(pivot)
	else:
		_actors[id].job = HumanBuilder.start(looks)


func _dog(parent: Node3D) -> void:
	var b := MeshBatch.new()
	var fur := _tone("c57d37")
	var dark := _tone("512f21")
	var cream := _tone("ffedce")
	b.sphere(Transform3D(Basis.IDENTITY,Vector3(0,0.36,0)),Vector3(0.2,0.21,0.39),fur)
	b.sphere(Transform3D(Basis.IDENTITY,Vector3(0,0.58,0.29)),Vector3(0.21,0.22,0.21),fur)
	b.sphere(Transform3D(Basis.IDENTITY,Vector3(0,0.52,0.47)),Vector3(0.13,0.1,0.11),cream)
	b.sphere(Transform3D(Basis.IDENTITY,Vector3(0,0.55,0.57)),Vector3.ONE*0.05,dark)
	for side: float in [-1,1]:
		b.sphere(Transform3D(Basis.IDENTITY,Vector3(side*0.087,0.63,0.474)), Vector3.ONE*0.027,dark)
		b.sphere(Transform3D(Basis.IDENTITY,Vector3(side*0.19,0.56,0.24)), Vector3(0.07,0.18,0.09),dark)
	_mesh(b,parent)
	for i in 4:
		b = MeshBatch.new()
		b.cyl(Transform3D(Basis.IDENTITY,Vector3(0,-0.29,0)),0.05,0.07,0.29,fur)
		b.sphere(Transform3D(Basis.IDENTITY,Vector3(0,-0.28,0.02)),Vector3(0.06,0.055,0.09),cream)
		var leg := _mesh(b,parent)
		leg.position = Vector3(-0.1 if i%2 else 0.1,0.33,-0.2 if i<2 else 0.2)
		_dog_legs.append(leg)
	b = MeshBatch.new()
	b.tube(PackedVector3Array([Vector3.ZERO,Vector3(0,0.12,-0.14),Vector3(0,0.25,-0.17)]),PackedFloat32Array([0.05,0.046,0.025]),fur)
	_dog_tail = _mesh(b,parent)
	_dog_tail.position = Vector3(0,0.4,-0.32)


func update_scene(immediate := false) -> void:
	if _render:
		lamp.light_energy = 0.90 if home.morning else 0.33
		eye.environment.ambient_light_energy = 0.43 if home.morning else 0.29
		lamp.light_color = Color("ffe5bb" if home.morning else "a7bfee")
		eye.environment.background_color = Color("9ac7d8" if home.morning else "14243b") if walk.active else Color("10282d")
		for light: OmniLight3D in _lights:
			light.light_energy = 1.15 if home.morning else 1.75
		_dirty.visible = home.house.louca > 0
		_cover.visible = home.house.roupa_suja > 0
		_dish.visible = home.member("cachorro").fome < 0.2
		_market.visible = home.house.comida > 0
	_update_people(immediate)


func _update_people(immediate := false) -> void:
	for id: String in _actors:
		var entry: Dictionary = _actors[id]
		var node: Node3D = entry.node
		if id == "boss" and walk.active and not immediate:
			continue
		var place := home.player_room if id == "boss" else str(home.member(id).sala)
		node.visible = place != "fora" and id != home.shower_occupant()
		if not node.visible:
			entry.was_away = true
			continue
		var end := home.layout.room_center(place)
		var pose := "em_pe"
		match id:
			"boss":
				if place == "V":
					end = home.layout.entrance_in
				elif home.objects.objects.has(home.target):
					var obj: Dictionary = home.objects.objects[home.target]
					end = obj.approach
					pose = {"cozinhar":"brew","ovo":"brew","lavar_louca":"wash_hands","escovar":"wash_hands",
						"licao":"read_book","jantar":"comer","ver_tv":"remote","futebol":"remote"}.get(home.last_action,"em_pe")
				elif home.last_member != "":
					pose = "conversar"
					end.x -= 0.7
			"conjuge":
				end.x += 0.48
				pose = "conversar" if id == home.last_member else "em_pe"
			"filho":
				end += Vector3(0.2,0,0.74)
				pose = "read_book" if place == "F" else "em_pe"
			"cachorro":
				end += Vector3(-1.1,0,-0.82)
		entry.pose = pose
		end = home.layout.cell_pos(home.layout.free_cell_near(home.layout.to_cell(end)))
		if place == "B":
			end = shower.outside(end, 0.2)
		if immediate or entry.dest == Vector3.INF or entry.get("was_away", false):
			if id == "boss" and place == "V":
				node.rotation.y = PI
			node.position = end
			entry.path = PackedVector3Array()
		elif end != entry.dest:
			entry.path = home.layout.path(node.position,end)
		entry.dest = end
		entry.was_away = false


func set_walk(enabled: bool, first := false) -> void:
	if _animation:
		_animation.kill()
	if not enabled:
		walk.release(_actors.boss.node)
		if _render:
			props.advance(1.0,"",home)
	walk.active = enabled
	if enabled:
		walk.first = first
	walk.paused = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
	interior.visible = enabled
	if _render:
		_low_walls.visible = not enabled
		for light in _lights:
			light.visible = not enabled
	eye.projection = Camera3D.PROJECTION_PERSPECTIVE if enabled else Camera3D.PROJECTION_ORTHOGONAL
	_actors.boss.node.show()
	if enabled:
		_actors.boss.path = PackedVector3Array()
		walk.camera(eye, _actors.boss, 0.0)
	else:
		focus("", true)
	update_scene()


func begin_drive() -> void:
	driving = true
	_ride = 0.0
	var player: Node3D = _actors.boss.node
	_route = home.layout.path(player.position, walk.CAR_ENTRY)
	_board = walk.CAR_ENTRY
	walk.action = ""
	walk.action_time = 0.0


func _driving(dt: float, player: Node3D) -> void:
	if not _route.is_empty():
		var dir := _route[0] - player.position
		if dir.length_squared() > 0.0001:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(dir.x,dir.z), minf(dt*13,1.0))
		player.position = player.position.move_toward(_route[0],dt*2.8)
		if player.position.is_equal_approx(_route[0]):
			_route.remove_at(0)
		walk.speed = 2.8
		walk.yaw = lerp_angle(walk.yaw,player.rotation.y+PI,minf(dt*6,1.0))
		walk.camera(eye,_actors.boss,dt)
		return
	walk.speed = 0.0
	_ride = minf(1.0, _ride+dt/4.2)
	if car != null:
		var state: Dictionary = car.depart(_ride)
		player.position = _board.lerp(state.seat, state.enter)
		player.rotation.y = lerpf(-0.92,0.0,state.enter)
		player.visible = not walk.first
		eye.fov = 69.0
		if walk.first:
			eye.position = (_board+Vector3.UP*1.6).lerp(state.eye, state.enter)
			eye.look_at(eye.position + (Vector3.LEFT*0.85 + Vector3.BACK*0.5).lerp(state.forward, state.enter) + Vector3.DOWN*0.11)
		else:
			var center := car.position + Vector3.UP*0.78
			eye.position = Vector3(21.66,1.74,10.97)
			if _ride < 0.58:
				eye.look_at(center + Vector3.RIGHT*0.48)
			else:
				eye.position = Vector3(20.9,1.82,4.24) + Vector3.BACK * float(state.distance) * 0.78
				eye.look_at(center)
	if _ride >= 1.0:
		driving = false
		drive_finished.emit()


func _play_actor(dt: float) -> void:
	var entry: Dictionary = _actors.boss
	var player: Node3D = entry.node
	if driving:
		_driving(dt, player)
	else:
		if walk.step(player,dt):
			_update_people()
		if walk.action == "banho":
			player.hide()
			eye.fov = 61.0
			eye.transform = shower.camera_transform()
		else:
			walk.camera(eye, entry, dt)
	if entry.anim == null:
		return
	var anim: HumanAnimator = entry.anim
	var pose := "em_pe"
	if driving and _ride > 0.12:
		# Primeiro baixa o corpo junto à porta. O encaixe no banco precisa
		# acontecer antes de a cabeça entrar no teto do cupê.
		if _ride > 0.235:
			anim.sit_in_car({"papel":"motorista", "h":0.43, "ceiling":1.26,
				"foot_z":0.54, "wheel_center":Vector3(0,0.712,0.321)})
			anim.update(dt)
			return
		anim.seat_h = 0.39
		pose = "sentado"
	elif walk.speed > 0.03:
		pose = "correr" if walk.speed > 2.6 else "andar"
	elif walk.action != "" and not walk.approaching():
		anim.seat_h = 0.44 if walk.action in ["sentar","descansar","ler"] else 0.46
		pose = {"cozinhar":"brew","ovo":"brew","lavar_louca":"wash_hands","escovar":"wash_hands",
			"lavar_carro":"wash_hands","licao":"read_book","ler":"sentar_celular","jantar":"comer",
			"ver_tv":"remote","futebol":"remote","agua":"beber","cerveja":"beber",
			"sentar":"relaxar","descansar":"relaxar","conversa":"conversar"}.get(walk.action,"inspect")
	anim.speed = walk.speed
	anim.set_pose(pose)
	anim.update(dt)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or home == null:
		return
	_clock += delta
	for id: String in _actors:
		var entry: Dictionary = _actors[id]
		var pivot: Node3D = entry.node
		if entry.job != null and entry.job.done():
			var body := HumanBuilder.assemble(entry.job.take())
			entry.job = null
			pivot.add_child(body)
			var anim := HumanAnimator.new()
			anim.setup(body.get_node("esqueleto"),body.get_meta("j"),absi(id.hash()))
			anim.face_on = walk.active
			entry.anim = anim
		if entry.anim != null:
			entry.anim.face_on = walk.active
		if walk.active and id == "boss":
			_play_actor(delta)
			continue
		if not pivot.visible:
			continue
		var path: PackedVector3Array = entry.path
		var walking := not path.is_empty()
		if walking:
			var dir := path[0] - pivot.position
			if dir.length() > 0.01:
				pivot.rotation.y = atan2(dir.x,dir.z)
			pivot.position = pivot.position.move_toward(path[0],delta*4.3)
			if pivot.position.is_equal_approx(path[0]):
				path.remove_at(0)
				entry.path = path
		else:
			var poi := pivot.position + Vector3.BACK
			if id == "boss" and home.objects.objects.has(home.target):
				poi = home.objects.objects[home.target].pos
			elif home.last_member != "" and id in ["boss",home.last_member]:
				poi = _actors[home.last_member if id == "boss" else "boss"].node.position
			var offset := poi-pivot.position
			pivot.rotation.y = lerp_angle(pivot.rotation.y,atan2(offset.x,offset.z),minf(1.0,delta*6.0))
		if entry.anim:
			var animator: HumanAnimator = entry.anim
			animator.speed = 1.7 if walking else 0.0
			animator.set_pose("andar" if walking else entry.pose)
			animator.update(delta*2.5 if walking else delta)
		if _render and id == "cachorro":
			_dog_tail.rotation.y = sin(_clock*9)*0.79
			for i in 4:
				_dog_legs[i].rotation.x = sin(_clock*20)*0.65*(1 if i in [1,2] else -1) if walking else 0.0


	if walk.active and _render:
		var positions: Array[Vector3] = [_actors.boss.node.position]
		for id: String in _actors:
			if id != "boss" and _actors[id].node.visible:
				positions.append(_actors[id].node.position)
		if driving and car != null:
			positions.append(car.position)
		interior.advance(delta,positions,not home.morning)
		props.advance(delta if not walk.paused else 0.0, "" if walk.approaching() else walk.action, home)
	shower.advance(delta, "boss" if walk.action == "banho" else home.shower_occupant())


func focus(id: String, immediate := false) -> void:
	if walk.active:
		return
	_focus = id
	var center := Vector3(11,0.15,7.5) if id == "" else home.layout.room_center(id) + Vector3.UP*0.54
	var dest := center + Vector3(3.0,27,19) if id == "" else center + Vector3(4.0,13,17)
	var zoom := 17.0 if id == "" else (8.3 if id in ["S","G","J","V"] else 5.8)
	var orientation := Basis.looking_at(center - dest)
	if _animation:
		_animation.kill()
	if immediate:
		eye.transform = Transform3D(orientation,dest)
		eye.size = zoom
		return
	_animation = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_animation.tween_property(eye,"position",dest,0.43)
	_animation.tween_property(eye,"rotation",orientation.get_euler(),0.43)
	_animation.tween_property(eye,"size",zoom,0.43)


func _gui_input(event: InputEvent) -> void:
	if walk.active or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		room_selected.emit("")
	if event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position * Vector2(view.size) / size
		var start := eye.project_ray_origin(point)
		var ray := eye.project_ray_normal(point)
		room_selected.emit(home.layout.room_at(start - ray * start.y / ray.y))


func _exit_tree() -> void:
	if moving_view:
		return
	for actor: Dictionary in _actors.values():
		if actor.job != null:
			actor.job.drop()
