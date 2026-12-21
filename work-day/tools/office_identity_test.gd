extends Node
## --headless -- --tool=office_identity_test
## Com Vulkan e --out=/tmp/office, registra as três empresas numa única sessão.

const Identity = preload("res://scripts/office/office_identity.gd")
var failures := 0
var out := ""
var rig: CameraRig
var selected := ""


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
		elif arg.begins_with("--empresa="):
			selected = arg.substr(10)
	if out != "" and DisplayServer.get_name() != "headless":
		rig = CameraRig.new()
		add_child(rig)
	for id: String in ["agencia", "advocacia", "atendimento"]:
		if selected != "" and selected != id:
			continue
		var sim := OfficeSim.new()
		sim.setup(id, "m", 42)
		var b := OfficeBuilder.new()
		var owners := {}
		for worker: Employee in sim.staff:
			if not worker.mesa.is_empty():
				owners[worker.mesa] = worker.desk_owner()
		add_child(b)
		b.build(sim.layout, {"empresa_nome": sim.company.nome, "donos": owners})
		var spec: Dictionary = b.ctx.identity
		check(not spec.is_empty(), id + " sem direção de arte")
		_check_panels(id, sim.layout, spec)
		_check_screens(id, b, spec)
		if rig:
			await _capture(id, b)
		b.queue_free()
		await get_tree().process_frame
	Mats._cache.clear()
	Mats._maps.clear()
	if rig:
		await RenderingServer.frame_post_draw
	print("Falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check_panels(id: String, layout: OfficeLayout, spec: Dictionary) -> void:
	var geometry := MeshBatch.new()
	Identity.new().build(layout, geometry, spec)
	var mesh := geometry.commit()
	var triangles := 0
	check(mesh.get_surface_count() <= 5, id + " materiais por lote")
	for i in mesh.get_surface_count():
		triangles += mesh.surface_get_array_index_len(i) / 3
		var mat: ShaderMaterial = mesh.surface_get_material(i)
		check(mat.get_shader_parameter("cut_mode") == 1, id + " recorte de painéis")
	check(triangles > 0 and triangles < 12000, id + " custo dos painéis")
	for p: Array in spec.partitions:
		var key := "%s %s x=%.2f" % [id, p[0], p[1]]
		var single := spec.duplicate()
		single.partitions = [p]
		var panel := MeshBatch.new()
		Identity.new().build(layout, panel, single)
		check(not panel.is_empty(), key + " sem parede")
		if panel.is_empty():
			continue
		var bounds := panel.commit().get_aabb()
		check(bounds.position.z > p[2] - OfficeLayout.CELL and bounds.end.z < p[2] + OfficeLayout.CELL, key + " fora da faixa da parede")
		for door: Dictionary in layout.doors:
			if door.kind != "vidro" or p[2] != door.a.y:
				continue
			var reach := 0.96 if door.b.x - door.a.x > 1.5 else 0.0
			check(bounds.end.x < door.a.x - 0.9 or bounds.position.x > door.b.x + reach, key + " no curso da porta")
	print(id, " | ", spec.partitions.size(), " painéis | ", mesh.get_surface_count(), " materiais | ", triangles, " triângulos")


func _check_screens(id: String, b: OfficeBuilder, spec: Dictionary) -> void:
	var mesh: ArrayMesh = b.get_node("Moveis").mesh
	var screens := 0
	for style: int in [int(spec.display), 3]:
		var mat: ShaderMaterial = Mats.office_display(style)
		var tex: Texture2D = mat.get_shader_parameter("desktop")
		check(tex != null and tex.get_image().has_mipmaps(), id + " mipmaps das telas")
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) == mat:
				screens += 1
				var uv: PackedVector2Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]
				check(uv.has(Vector2.ZERO) and uv.has(Vector2.ONE), id + " mapeamento da tela")
	check(screens == 2, id + " compartilhamento das telas")
	var mounted: ArrayMesh = b.get_node("PecasDeParede").mesh
	for i in mounted.get_surface_count():
		var mat: ShaderMaterial = mounted.surface_get_material(i)
		check(mat.get_shader_parameter("cut_mode") == 1, id + " recorte de móvel fixo")
	for part in b.objects.parts:
		if b.layout.furniture[part.index].forma in Furniture.WALL_FORMS:
			check(part.node.get_instance_shader_parameter("building_id") == b.BUILDING, id + " recorte da parte animada")


func _capture(id: String, b: OfficeBuilder) -> void:
	b.set_daylight(10.5)
	GraphicsQuality.apply(get_viewport(), b)
	rig.target = Vector3(9.0, 0.72, 10.55)
	rig.yaw = deg_to_rad(-20)
	rig.pitch = deg_to_rad(-25)
	rig.distance = 9.4
	rig.snap()
	for i in 9:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_png(out.path_join(id + ".png")) == OK, "foto " + id)
	print("foto ", id)
