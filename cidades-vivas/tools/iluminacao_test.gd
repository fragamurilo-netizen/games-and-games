extends Node
## Céu ao longo do dia, circuitos de rua, iluminação das entradas e orçamento de luz.
## godot --headless --path . -- --tool=iluminacao_test

const Lights := preload("res://scripts/world/street_lights.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Node3D.new()
	add_child(host)
	var sky := SkyRig.new()
	host.add_child(sky)
	var weather := Weather.build(host, 2026)
	var camera := CameraRig.new()
	host.add_child(camera)
	camera.cam.current = true
	var at := Atmosphere.build(host, sky)
	_daylight(at, weather)
	_street(host, camera, at, weather)
	host.free()
	print("Iluminação · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _daylight(at: Atmosphere, weather: Weather) -> void:
	weather.force_stable("sol")
	at.update(12.0)
	var env := at.sky.env
	_check(env.ambient_light_sky_contribution > 0.8 and env.ambient_light_sky_contribution < 1.0, "Sem luz rebatida ao meio-dia")
	var prev := 0.0
	var first := -1
	for minute in range(15 * 60, 21 * 60, 5):
		at.update(minute / 60.0)
		var sensor := Lights.photocell(at.night, at.sun_dir.y, 0.0, 0.0)
		_check(sensor >= prev and sensor - prev < 0.16, "Salto do sensor ao pôr do sol")
		if sensor > 0.35 and first < 0:
			first = minute
			_check(at.sun_dir.y > 0.0, "Sensor só dispara depois de o sol sumir")
		prev = sensor
	_check(first > 0 and is_equal_approx(prev, 1.0), "Anoitecer incompleto")
	var night := env.ambient_light_color
	var clear_energy := env.ambient_light_energy
	weather.force_stable("temporal")
	at.update(21.0)
	_check(env.ambient_light_energy >= clear_energy, "Chuva urbana escureceu duas vezes o pavimento")
	_check(env.ambient_light_color.get_luminance() > night.get_luminance(), "Piso molhado longe do poste ficou sem compensação")
	_check(env.ambient_light_color.b > env.ambient_light_color.r, "Perda da tonalidade fria noturna")
	_check(not at.cam_attr.auto_exposure_enabled, "Exposição automática indevida à noite")
	_check(Lights.photocell(0.0, 0.8, 1.0, 0.0) > 0.60, "Temporal sem luz de segurança")
	_check(Lights.photocell(0.0, 0.8, 0.0, 0.95) > 0.5, "Neblina sem luz de segurança")
	var early := Lights.window_lights(19.0)
	var dinner := Lights.window_lights(21.0)
	var late := Lights.window_lights(2.0)
	_check(dinner.x == early.x and dinner.y < early.y, "Escritórios não apagam antes das casas")
	_check(late.x < dinner.x and late.y < dinner.y and late.z < dinner.z, "Madrugada sem redução de luz")
	_check(late.z > 0.0 and Lights.window_lights(6.5).x > late.x, "Sem luz de segurança ou despertar do bairro")
	_check(Lights.window_lights(23.999).distance_to(Lights.window_lights(0.0)) < 0.001, "Salto à meia-noite")
	for over in [0.0, 1.0]:
		var k := Vector4(0, 0, 1, over)
		var last := Vector3.ZERO
		for step in 33:
			var rgb := Atmosphere.grade(Vector3.ONE * step / 32.0, k)
			_check(rgb.x >= last.x and rgb.y >= last.y and rgb.z >= last.z, "Inversão de contraste no filtro")
			last = rgb
	print("Sensor ativo às %02dh%02d. Luz ambiente de noite %.3f e no temporal %.3f" % [first / 60, first % 60, night.get_luminance(), env.ambient_light_color.get_luminance()])


func _street(host: Node3D, camera: CameraRig, at: Atmosphere, weather: Weather) -> void:
	var world := CostaVerde.new()
	host.add_child(world)
	world.set_process(false)
	var cell := CostaVerde.Cell.new()
	world.cells[Vector2i.ZERO] = cell
	var source := WorldCell.new()
	source.glows.append(Vector3(5, 0, 1))
	source.fixtures.append(Vector3(5, 7.8, 1))
	var buffer: PackedFloat32Array = world._multimesh_buffers(source)["__brilho"][0]
	_check(buffer.size() == 24 and buffer[0] > 0.5 and buffer[12] < 0.5, "Brilho e chão perderam a identificação no lote")
	_check(is_equal_approx(buffer[19], 7.8), "Foco não coincide com o braço do poste")
	var facade := preload("res://assets/shaders/facade.gdshader")
	_check(not facade.get_shader_uniform_list().is_empty(), "Material das vitrines não compilou")
	var bulb := CostaVerde._make_glow_mesh().material as ShaderMaterial
	_check(bulb != null and bulb.shader.get_mode() == Shader.MODE_SPATIAL, "Material de iluminação ausente")
	var shop := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1, 0))
	source._body(shop, 8, 10, 4.2, Color.WHITE, WorldCell.S_PLASTER, 0.2, 3, 1, WorldCell.S_SHOP + WorldCell.FRONT)
	source._body(shop, 8, 10, 4.2, Color.WHITE, WorldCell.S_PLASTER, 0.2, 3, 1)
	_check(source.storefronts.size() == 1, "Apenas o comércio deve iluminar a entrada")
	_check(source.storefronts[0].is_equal_approx(Vector4(5.85, 3.48, 0, 0.2)), "Posição da vitrine não acompanha a rotação da porta")
	cell.storefronts = source.storefronts
	for i in 12:
		cell.storefronts.append(Vector4(i * 2, 2.48, 9, 0.95))
	for i in 32:
		cell.lights.append(Vector3(i * 2, 7.5, 3))
	var pool: Array = []
	for i in 22:
		var lamp := OmniLight3D.new()
		host.add_child(lamp)
		pool.append(lamp)
	weather.force_stable("sol")
	at.update(21.0)
	Lights.apply(pool, Vector3.ZERO, [], world, at.night)
	var count := 0
	var shadows := 0
	for light: OmniLight3D in pool:
		_check(light.visible and light.light_energy > 0.0, "Luz alocada sem energia")
		count += int(light.omni_range < 10.0)
		shadows += int(light.shadow_enabled)
	_check(count == 6 and pool.size() == 22, "Quantidade de vitrines ultrapassou o limite")
	_check(shadows == int(at.q("postes_com_sombra", 4)), "Quantidade de sombras incorreta")
	_check(pool[-1].light_color != pool[-2].light_color, "Vitrines vizinhas sem variação")
	camera.indoor = true
	Lights.apply(pool, Vector3.ZERO, [], world, at.night)
	for light: OmniLight3D in pool:
		_check(light.visible and light.omni_range > 16.0, "Vitrine projetando claridade no interior")
	camera.indoor = false
	at.update(12.0)
	Lights.apply(pool, Vector3.ZERO, [], world, at.night)
	for light: OmniLight3D in pool:
		_check(not light.visible, "Luz continuou ativa ao meio-dia")
	world.cells.clear()
	print("Área comercial com %d vitrines, %d postes e %d mapas de sombra" % [count, pool.size() - count, shadows])
