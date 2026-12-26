extends Node3D
## --headless -- --tool=home_shower_test
## Para verificar a cena em Vulkan acrescente --out=/tmp/box.
const Shower = preload("res://scripts/home/home_shower.gd")
var checks := 0
var failures := 0
var out := ""


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	var home := HomeSim.new()
	home.setup("f",49)
	var shower := Shower.new()
	add_child(shower)
	shower.build(home)
	_check(shower._built and not shower.active(), "cabine inicialmente vazia")
	var fixtures := 0
	for piece: Dictionary in home.layout.furniture:
		if piece.recipe not in ["chuveiro","vaso_sanitario"]:
			continue
		fixtures += 1
		var batch := MeshBatch.new()
		Furniture.build(batch, piece, {})
		if piece.recipe == "chuveiro":
			_check(batch.is_empty(), "cabine original removida para evitar sobreposição")
		else:
			_check(not batch.is_empty() and batch.commit().get_surface_count() >= 3, "louça com ferragens")
	_check(fixtures == 2, "receitas do banheiro encontradas")
	var n := shower.get_child_count()
	shower.build(home)
	_check(n == shower.get_child_count(), "sem duplicação")
	var eye := shower.camera_transform()
	_check(not shower.contains(eye.origin,0.3) and home.layout.room_at(eye.origin) == "B","câmera no banheiro fora da cabine")
	var projected := eye.origin - eye.basis.z*2.65
	_check(shower.contains(projected), "câmera aponta para a cabine")
	for corner: Vector3 in [Vector3(-0.57,2.45,0.51),Vector3(-0.57,0,0.51),Vector3(-1.19,0.0,0.405)]:
		var p := eye.affine_inverse() * shower.to_global(corner)
		var half_height := -p.z * tan(deg_to_rad(61.0/2.0))
		_check(absf(p.y) < half_height and absf(p.x) < half_height, "box e banqueta no campo de visão")
	for x in [-0.48,0.0,0.45]:
		for z in [-0.45,0.0,0.45]:
			var feet := shower.to_global(Vector3(x,1.6,z))
			var adjusted := shower.outside(feet)
			_check(shower.contains(feet) and not shower.contains(adjusted) and adjusted.y == feet.y, "afasta câmera livre")
	var bench := shower.to_global(Vector3(-0.956,0.02,0.22))
	_check(shower.contains(bench) and not shower.contains(shower.outside(bench)), "afasta os pés da banqueta")
	_check(not shower.contains(bench + Vector3.UP*1.5), "olhar acima da banqueta")
	if not out.is_empty():
		_scene(home, eye)
		await _photo("vazio")
	for id: String in ["filho","cachorro","inexistente",""]:
		shower.advance(1.0,id)
		_check(not shower.active() and not shower._clothes.visible and not shower._steam.visible, "sem sombra " + id)
	for id: String in ["boss","conjuge"]:
		shower.advance(0.1,id)
		_check(shower.active() and shower._clothes.visible and shower._steam.visible and shower._water.visible,"banho " + id)
		_check(shower._frost.get_shader_parameter("occupied") == 1.0, "sombra ativa")
		_check(not "ALPHA" in shower._frost.shader.code, "vidro permanentemente opaco")
		var water := shower._water.multimesh
		var steam := shower._steam.multimesh
		# O renderer dummy não devolve os buffers de instância. Em Vulkan
		# comparamos as matrizes escritas na placa com a trajetória calculada.
		var start := shower._jet_at(0, 0, shower._elapsed)
		var rising := shower._cloud_at(1, shower._elapsed)
		shower.advance(0.0,id)
		_check(start == shower._jet_at(0, 0, shower._elapsed) and rising == shower._cloud_at(1, shower._elapsed), "pausa dos efeitos")
		shower.advance(1.42,id)
		_check(start != shower._jet_at(0, 0, shower._elapsed) and rising != shower._cloud_at(1, shower._elapsed), "movimento independente")
		for i in water.instance_count:
			var t := shower._jet_at(i / Shower.SECTIONS, i % Shower.SECTIONS, shower._elapsed)
			if out:
				_check(water.get_instance_transform(i).is_equal_approx(t),"matriz de água no render")
			_check(t.is_finite() and t.origin.y > 0.09 and t.origin.y < 2.31, "jato no interior do box")
		if out:
			_check(steam.get_instance_transform(1).is_equal_approx(shower._cloud_at(1, shower._elapsed)), "matriz de vapor no render")
		_check(eye == shower.camera_transform(),"câmera fixa")
		if id == "boss" and not out.is_empty():
			await _photo("banho")
			shower.advance(1.18,id)
			await _photo("vapor")
		shower.advance(0.02,"")
		_check(not shower.active() and not shower._clothes.visible and not shower._steam.visible and not shower._water.visible, "limpeza")
		_check(shower._frost.get_shader_parameter("occupied") == 0.0, "sombra apagada")
	_check(n == shower.get_child_count(), "sem criação de novos nós")
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BOX | verificações ",checks," | falhas ",failures)
	get_tree().quit(1 if failures else 0)


func _scene(home: HomeSim, eye: Transform3D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("17242a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("e3ebff")
	env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var interior := preload("res://scripts/home/home_interior.gd").new()
	add_child(interior)
	interior.build(home)
	interior.advance(0.0,[],true)
	var floor_plan := OfficeBuilder.new()
	add_child(floor_plan)
	floor_plan.layout = home.layout
	floor_plan.ctx = {"identity":{}, "altura":home.layout.height, "empresa_nome":"", "andar":0}
	floor_plan._floors()
	var walls := MeshBatch.new()
	for f: Dictionary in home.layout.furniture:
		if home.layout.room_at(f.xf.origin) == "B":
			Furniture.build(walls,f,{})
	var fixture := MeshInstance3D.new()
	fixture.mesh = walls.commit()
	add_child(fixture)
	var lamp := DirectionalLight3D.new()
	add_child(lamp)
	lamp.rotation_degrees = Vector3(-57,-43,0)
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 55
	lamp.light_energy = 0.52
	lamp.light_color = Color("a7bfee")
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_transform = eye
	cam.fov = 61.0
	cam.current = true


func _photo(label: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(out + "/" + label + ".png") == OK, "salva " + label)
