extends Node
## Godot --headless -- --tool=graphics_quality_test
## Confere a geometria e o orçamento de renderização. Não mede FPS.

var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1


func triangle_count(mesh: ArrayMesh) -> int:
	var total := 0
	for index in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(index) / 3
	return total


func _ready() -> void:
	for company: String in ["agencia", "advocacia", "atendimento"]:
		var sim := OfficeSim.new()
		sim.setup(company, "m", 42)
		var office := OfficeBuilder.new()
		add_child(office)
		var owners := {}
		for employee: Employee in sim.staff:
			if not employee.mesa.is_empty():
				owners[employee.mesa] = employee.desk_owner()
		office.build(sim.layout, {"donos": owners})
		var exact: MeshInstance3D = office.get_node("Moveis")
		var proxy: MeshInstance3D = office.get_node("SombrasMoveis")
		var ceiling: MeshInstance3D = office.get_node("Forro")
		check(ceiling.mesh.get_surface_count() == 2, company + " | placas e perfis do forro")
		for k in ceiling.mesh.get_surface_count():
			var normals: PackedVector3Array = ceiling.mesh.surface_get_arrays(k)[Mesh.ARRAY_NORMAL]
			check(normals[0].dot(Vector3.DOWN) > 0.99, company + " | teto visto por baixo")
		check(office.get_node("LajeSuperior").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
			company + " | laje bloqueia o sol sem cobrir a câmera de gestão")
		var contact: MultiMeshInstance3D = office.get_node("Contato")
		var stand_in := Node3D.new()
		add_child(stand_in)
		stand_in.add_to_group("work_day_workers")
		contact._process(0.1)
		check(contact.multimesh.visible_instance_count == 1, company + " | uma sombra por pessoa visível")
		stand_in.hide()
		contact._process(0.1)
		check(contact.multimesh.visible_instance_count == 0, company + " | ocultar pessoa retira sua sombra")
		stand_in.free()
		_check_floor(office, company)
		_check_view_above_ceiling(office, company)
		var high := triangle_count(exact.mesh)
		var low := triangle_count(proxy.mesh)
		check(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, company + " | malha exclusiva de sombra")
		check(proxy.mesh.get_surface_count() == 1 and low > 0 and low < high * 0.35, company + " | custo da sombra")
		print(company, " | ", office.lights.size(), " luzes | sombras dos móveis estáticos | ", high, " → ", low, " triângulos")
		for quality: String in GraphicsQuality.ORDER:
			var q: Dictionary = GraphicsQuality.levels()[quality]
			var key := company + " " + quality
			GraphicsQuality.apply(get_viewport(), office, q)
			check(get_viewport().positional_shadow_atlas_size == int(q.atlas_local), key + " | atlas local")
			check(not office._window_lights.is_empty(), key + " | iluminação das fachadas")
			for light in office._window_lights:
				check(light.visible == q.luz_janelas and not light.shadow_enabled, key + " | fachadas no nível selecionado")
			check(proxy.visible != q.sombra_detalhada, key + " | opção de sombra")
			check(bool(exact.cast_shadow) == q.sombra_detalhada, key + " | sem sombra duplicada")
			check(office.reflection.visible == q.reflexo_salao, key + " | captura de reflexos")
			check(office.env.ssr_max_steps == int(q.ssr_passos), key + " | passos de reflexão")
			for point: Vector3 in [Vector3.ZERO, Vector3(sim.layout.W, 0, sim.layout.D)]:
				CameraRig.focus = point
				office._process(0.3)
				var count := 0
				var farthest := 0.0
				var nearest := INF
				for light in office.lights:
					if not light is SpotLight3D:
						continue
					var d := light.position.distance_squared_to(point)
					if light.shadow_enabled:
						count += 1
						farthest = maxf(farthest, d)
					else:
						nearest = minf(nearest, d)
				check(count == int(q.limite_sombras_locais), key + " | limite de sombras")
				check(farthest <= nearest, key + " | fontes mais próximas do foco")
		office.set_daylight(10)
		var window_day := office._window_lights[0].light_energy
		var daytime := float(office._diffuser.get_shader_parameter("emission_strength"))
		office.set_daylight(20)
		check(office._window_lights[0].light_energy < window_day, company + " | céu mais escuro à noite")
		check(float(office._diffuser.get_shader_parameter("emission_strength")) > daytime, company + " | brilho noturno")
		office.set_lights_on(false)
		office.set_daylight(21)
		check(is_zero_approx(office._diffuser.get_shader_parameter("emission_strength")), company + " | painel apagado")
		office.free()
		await get_tree().process_frame
	print("Falhas ", failures)
	get_tree().quit(1 if failures else 0)

func _check_view_above_ceiling(office: OfficeBuilder, company: String) -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var trim: Node3D = office.get_node("DetalhesTeto")
	var panels: Node3D = office.get_node("PaineisDeLuz")
	for mode: bool in [true, false]:
		CameraRig.cutaway_enabled = mode
		camera.position.y = office.layout.height + 1.0
		office._process(0.3)
		for level: String in ["baixa", "alta"]:
			office.apply_quality(GraphicsQuality.levels()[level])
			check(not panels.visible and not trim.visible, company + " | teto sem peças flutuantes")
		camera.position.y = 1.6
		office._process(0.3)
		check(panels.visible and trim.visible, company + " | luminárias internas voltam com a câmera")
	CameraRig.cutaway_enabled = true
	camera.free()


func _check_floor(office: OfficeBuilder, company: String) -> void:
	var mesh: ArrayMesh = office.get_node("Pisos").mesh
	var baked: Texture2D
	for i in mesh.get_surface_count():
		var mat: ShaderMaterial = mesh.surface_get_material(i)
		var mask: Texture2D = mat.get_shader_parameter("floor_contact")
		if mask != null:
			check(baked == null or mask == baked, company + " | oclusão compartilhada por andar")
			baked = mask
	check(baked != null, company + " | oclusão do piso")
	if baked == null:
		return
	var image := baked.get_image()
	check(image.has_mipmaps(), company + " | filtragem em perspectiva")
	for f: Dictionary in office.layout.furniture:
		if f.recipe in ["estacao", "baia", "coluna"]:
			var at: Vector3 = f.xf.origin
			var x := floori(at.x * image.get_width() / office.layout.W)
			var z := floori(at.z * image.get_height() / office.layout.D)
			check(image.get_pixel(x, z).r < 0.76, company + " | contato sob " + f.recipe)
