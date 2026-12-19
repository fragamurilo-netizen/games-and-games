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
		var daytime := float(office._diffuser.get_shader_parameter("emission_strength"))
		office.set_daylight(20)
		check(float(office._diffuser.get_shader_parameter("emission_strength")) > daytime, company + " | brilho noturno")
		office.set_lights_on(false)
		office.set_daylight(21)
		check(is_zero_approx(office._diffuser.get_shader_parameter("emission_strength")), company + " | painel apagado")
		office.free()
		await get_tree().process_frame
	print("Falhas ", failures)
	get_tree().quit(1 if failures else 0)
