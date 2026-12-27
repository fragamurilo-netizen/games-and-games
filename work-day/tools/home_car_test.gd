extends Node3D
## --tool=home_car_test [--out=/tmp/garagem]

var out := ""
var checks := 0
var failures := 0
var camera := Camera3D.new()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("CAR_FAIL ",what)


func _shot(name_: String, pos: Vector3, target: Vector3, fov := 40.0) -> void:
	if out == "":
		return
	camera.global_position = pos
	camera.look_at(target)
	camera.fov = fov
	for i in 2:
		await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(out.path_join(name_+".png")) == OK,name_)


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("add9e1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe8ee")
	env.ambient_light_energy = 0.62
	camera.environment = env
	camera.near = 0.025
	add_child(camera)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-52,36,0)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 20
	lamp.light_energy = 1.8
	add_child(lamp)
	var mb := MeshBatch.new()
	mb.box_at(Vector3(19.5,-0.071,10),Vector3(30,0.14,34),Mats.surface("cimento_quintal"))
	mb.box_at(Vector3(19.5,1,3.7),Vector3(15,2,0.16),Mats.surface("nogueira_movel"))
	for x: float in [-1.63,1.63]:
		mb.box_at(Vector3(19.5+x,0,7.5),Vector3(0.09,0.012,5.6),Mats.surface("lencol_branco"))
	var floor_ := MeshInstance3D.new()
	floor_.mesh = mb.commit()
	add_child(floor_)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	var home := HomeSim.new()
	home.setup("m",761)
	var ctx := {"home_car_parent":self}
	var mb := MeshBatch.new()
	for f: Dictionary in home.layout.furniture:
		if f.recipe == "carro":
			Furniture.build(mb,f,ctx)
			Furniture.build(mb,f,{})
	_check(not mb.is_empty(),"prévia estática")
	_check(ctx.has("home_car"),"carro na planta")
	if ctx.has("home_car"):
		_stage()
		var car: Node3D = ctx.home_car
		var at: Vector3 = car.global_position
		var state: Dictionary = car.depart(0)
		_check(car._wheels.size() == 4 and car._doors.size() == 2,"rodas e portas")
		_check(at.is_equal_approx(Vector3(19.5,0,7.5)) and state.distance == 0,"vaga da casa")
		await _shot("frente",at+Vector3(3.51,1.82,4.655),at+Vector3.UP*0.691)
		state = car.depart(0.22)
		_check(state.door > 0.99 and state.enter > 0 and state.enter < 1,"entrada")
		_check(car._doors[1].rotation.y < -1 and car._doors[-1].rotation.y == 0,"abrir só motorista")
		await _shot("embarque",at+Vector3(3.8,1.73,-2.89),at+Vector3.UP*0.691)
		state = car.depart(0.52)
		_check(state.door == 0 and state.enter == 1 and car._beams[0].visible,"faróis após embarque")
		_check(state.eye.x > at.x and state.forward == Vector3.BACK,"motorista à esquerda olhando para a saída")
		await _shot("painel",state.eye,state.eye+state.forward-Vector3.UP*0.11,69)
		state = car.depart(0.79)
		_check(state.distance > 0 and state.distance < 10 and car._wheels[0].rotation.x != 0,"rodas em movimento")
		await _shot("partida",car.global_position+Vector3(2.56,1.32,4.71),car.global_position+Vector3.UP*0.695)
		state = car.depart(1)
		_check(is_equal_approx(state.distance,10) and state.seat.z > 17.5,"assento acompanha o percurso")
		car.depart(0)
		_check(car.global_position.is_equal_approx(at) and not car._beams[0].visible,"retorno ao repouso")
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("HOME_CAR_REPORT checks ",checks," failed ",failures)
	get_tree().quit(1 if failures else 0)
