extends Node
## --tool=home_interior_test [--out=/pasta]. Valida o lote com o mapa real.
const Interior := preload("res://scripts/home/home_interior.gd")
var failed := 0
var checks := 0
var out := ""
var home := HomeSim.new()
var shell := Interior.new()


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
	home.setup("f",21)
	var l := home.layout
	add_child(shell)
	shell.build(home)
	_check(shell.doors.size() == l.doors.size(), "Portas da planta")
	var start := l.free_cell_near(l.to_cell(l.entrance_in))
	for room: String in l.rooms:
		var target := l.free_cell_near(l.to_cell(l.room_center(room)))
		_check(not l.nav.get_id_path(start, target).is_empty(), "Acesso a " + room)
	for s: Dictionary in l.slots:
		var target := l.to_cell(s.approach)
		_check(not l.nav.get_id_path(start, target).is_empty(), "Acesso a " + s.tag)
	var garage := 0
	for d: Dictionary in shell.doors:
		var origin: Vector3 = d.rest.origin
		if d.garage:
			garage += 1
			_check(origin == Vector3(19.5,0,13) and d.span == 3.0, "Faixa da garagem")
		_check(not l.nav.is_point_solid(l.to_cell(origin)), "Vão desobstruído " + str(origin))
		for i in 12:
			shell.advance(0.1, [origin], true)
		_check(d.open == 1 and d.leaf.position.distance_to(origin) >= 0.99, "Abertura")
		shell.advance(0.24, [], true)
		_check(d.open == 1, "Espera o último ocupante")
		for i in 18:
			shell.advance(0.1, [], false)
		_check(d.open == 0 and d.leaf.transform.is_equal_approx(d.rest), "Fechamento")
	_check(garage == 1, "Portão único")
	for d: Dictionary in shell.doors:
		if d.bathroom:
			var spouse := home.member("conjuge")
			var place: String = spouse.sala
			spouse.sala = "B"
			home._shower = {"state":"active"}
			shell.advance(1.0, [d.rest.origin], true)
			_check(home.bathroom_locked() and d.open == 0, "Ocupado mantém a porta fechada")
			home._shower.clear()
			spouse.sala = place
		if d.garage:
			var clear := true
			for i in 61:
				var z := 7.5 + 10.0 * i / 60.0
				shell.advance(1.0/30.0, [Vector3(19.5,0,z)], false)
				if absf(z-13.0) < 2.25 and d.leaf.position.y < 1.85:
					clear = false
			_check(clear, "Portão libera o carro antes de cruzar")
			shell.advance(2.0, [], false)
	home.hour = 18.25
	shell.advance(0.1, [], false)
	_check(is_equal_approx(shell._hands[1].rotation.z, -PI/2), "Minutos do relógio de parede")
	_check(not shell._window_lights.visible, "Vizinhança de dia")
	var power: float = shell._fixtures[0].light_energy
	shell.advance(0.2, [], true)
	_check(shell._window_lights.visible and shell._fixtures[0].light_energy > power, "Noite")
	var surfaces := 0
	for child: Node in shell.get_children():
		if child is MeshInstance3D:
			_check(child.mesh != null and child.mesh.get_surface_count() > 0, "Geometria de " + child.name)
			surfaces += child.mesh.get_surface_count()
	_check(surfaces < 135, "Materiais agrupados")
	if not out.is_empty():
		await _display()
	print("HOME_INTERIOR ",checks," falhas ",failed," superfícies ",surfaces)
	get_tree().quit(1 if failed else 0)


func _display() -> void:
	var room := Node3D.new()
	add_child(room)
	var eye := Camera3D.new()
	room.add_child(eye)
	eye.fov = 78
	eye.current = true
	eye.environment = Environment.new()
	var env := eye.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("173052")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3ebff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var lamp := DirectionalLight3D.new()
	room.add_child(lamp)
	lamp.rotation_degrees = Vector3(-57,-43,0)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.light_color = Color("a7bfee")
	lamp.light_energy = 0.52
	var b := OfficeBuilder.new()
	room.add_child(b)
	b.layout = home.layout
	b.ctx = {"identity": {}, "altura": home.layout.height, "empresa_nome": "", "andar": 0}
	b._floors()
	b._furniture()
	for shot: Array in [
		["sala",Vector3(1.12,1.52,12.31),Vector3(5.7,1.23,9.55)],
		["jantar",Vector3(5.82,1.66,12.19),Vector3(10.43,1.1,9.35)],
		["quarto",Vector3(1.29,1.62,7.43),Vector3(3.18,0.97,4.5)],
		["cozinha",Vector3(12.42,1.61,12.35),Vector3(14.71,1.26,8.4)],
		["fachada",Vector3(8.8,1.55,18.68),Vector3(5.8,1.58,13)]]:
		eye.position = shot[1]
		eye.look_at(shot[2])
		for i in 3:
			await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out.path_join(str(shot[0])+".png")) == OK, str(shot[0]))
