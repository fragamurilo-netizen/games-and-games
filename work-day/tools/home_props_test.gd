extends Node
## --tool=home_props_test [--out=/pasta]
var failed := 0
var checks := 0
var out := ""
var home := HomeSim.new()
var props := preload("res://scripts/home/home_props.gd").new()


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(why)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	home.setup("m",42)
	var b := OfficeBuilder.new()
	add_child(b)
	b.layout = home.layout
	b.ctx = {"identity": {}, "altura": home.layout.height, "empresa_nome": "", "andar": 0}
	b._furniture()
	props.objects = b.objects
	add_child(props)
	props.build(home)
	_check(props._parts.size() == 2, "Portas da geladeira")
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 58
	eye.current = true
	if out != "":
		b._floors()
		var interior := preload("res://scripts/home/home_interior.gd").new()
		add_child(interior)
		interior.build(home)
		eye.environment = Environment.new()
		eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		eye.environment.ambient_light_color = Color("e3ebff")
		eye.environment.ambient_light_energy = 0.42
		eye.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	for row: Array in [
		["ver_tv", Vector3(4.1,1.29,9.68), Vector3(4,1.05,8.3)],
		["futebol", Vector3(4.1,1.29,9.68), Vector3(4,1.05,8.3)],
		["cozinhar", Vector3(12.53,1.43,9.15), Vector3(12.46,1.13,8.54)],
		["ovo", Vector3(12.68,1.58,9.13), Vector3(12.46,1.02,8.54)],
		["lavar_louca", Vector3(14.29,1.21,8.81), Vector3(14,1,8.4)],
		["roupa", Vector3(15.1,0.88,4.41), Vector3(15,0.52,3.76)],
		["agua", Vector3(15,1.29,9.7), Vector3(16.5,1.01,9)]]:
		var action: String = row[0]
		eye.position = row[1]
		eye.look_at(row[2])
		for i in 30:
			props.advance(1.0/30.0,action,home)
		_check(props._groups[action].visible, action)
		match action:
			"ver_tv","futebol":
				_check(props.tv.is_visible_in_tree() and props._screen.get_shader_parameter("football") == (action == "futebol"), "Programa")
			"ovo","cozinhar":
				_check(props._pan.is_visible_in_tree() == (action == "ovo"), "Panela e frigideira")
			"agua":
				_check(props._fridge == 1, "Porta abre")
			"roupa":
				_check(props._drum.rotation.z != 0, "Giro")
		if out != "":
			for i in 2:
				await RenderingServer.frame_post_draw
			_check(get_viewport().get_texture().get_image().save_png(out.path_join(action+".png")) == OK, action)
		props.advance(0.6,"",home)
		_check(not props._groups[action].visible,"Ação concluída")
	_check(props._fridge == 0, "Fecha geladeira")
	print("HOME_PROPS ",checks," falhas ",failed)
	get_tree().quit(1 if failed else 0)
