extends Node

const Props := preload("res://scripts/reality/view/avatar_props.gd")
const IDS := ["lata", "caipirinha", "taca", "copo", "frigideira", "prato", "garfo", "espatula",
	"fone", "cartas", "halter", "caixa", "escova", "roupa", "esponja", "vassoura",
	"pf0", "pf1", "pf2", "pf3", "comida", "cigarro", "cigarro_d"]

func _ready() -> void:
	var out := "user://objetos"
	var distant := "--longe" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	for layer: String in MhBody.SKIN_LAYERS:
		var path := "res://assets/humanos/makehuman/relevo_%s.png" % layer
		var texture := load(path) as Texture2D
		if texture == null or texture.get_size() != Vector2(2048, 2048):
			return _fail(path)
	var visual := DisplayServer.get_name() != "headless"
	if visual:
		DirAccess.make_dir_recursive_absolute(out)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_SKY
		e.sky = Sky.new()
		var sky := ProceduralSkyMaterial.new()
		sky.ground_bottom_color = Color("3f4757")
		e.sky.sky_material = sky
		e.ambient_light_energy = 0.6
		env.environment = e
		add_child(env)
		var back := MeshInstance3D.new()
		back.mesh = BoxMesh.new()
		back.position.z = -1.8
		back.scale = Vector3(10, 6, 0.01)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("343d4c")
		back.material_override = mat
		add_child(back)
		for s: float in [-1.0, 1.0]:
			var key := DirectionalLight3D.new()
			key.rotation_degrees = Vector3(-35, 42 * s, 0)
			key.light_energy = 1.9 if s < 0 else 0.53
			key.shadow_enabled = s < 0
			key.directional_shadow_max_distance = 12.0
			key.light_color = Color("fff2df") if s < 0 else Color("c3dcff")
			add_child(key)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 4.5
		camera.position.z = 6.0
		add_child(camera)
	var page := Node3D.new()
	add_child(page)
	var surfaces := 0
	var tris := 0
	for i in IDS.size():
		var id: String = IDS[i]
		var m: Mesh = Props.mesh(id, distant)
		if m == null or m.get_surface_count() < 1 or m != Props.mesh(id, distant):
			return _fail(id)
		var box := m.get_aabb()
		if distant:
			var full := Props.mesh(id).get_aabb()
			var margin := 0.003 + 0.09 * full.size.length()
			if not full.grow(margin).encloses(box) or not box.grow(margin).encloses(full):
				return _fail(id)
		var extent := box.size[box.size.max_axis_index()]
		if id == "vassoura" and not is_equal_approx(snappedf(extent, 0.1), 1.3):
			return _fail(id)
		if not box.is_finite() or not box.has_volume() or extent < 0.01 or extent > 1.5:
			return _fail(id)
		for j in m.get_surface_count():
			var data := m.surface_get_arrays(j)
			if not m.surface_get_material(j) or data[Mesh.ARRAY_NORMAL] == null:
				return _fail(id)
			for normal: Vector3 in data[Mesh.ARRAY_NORMAL]:
				if not normal.is_finite() or normal.length_squared() < 0.1:
					return _fail(id)
			tris += (data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX] != null else data[Mesh.ARRAY_VERTEX].size()) / 3
		surfaces += m.get_surface_count()
		if visual:
			var n := MeshInstance3D.new()
			n.mesh = m
			page.add_child(n)
			var rot := Vector3(0.46, -0.55, 0)
			if id in ["garfo", "espatula", "escova", "vassoura", "frigideira", "halter"]:
				rot = Vector3(1.03, 0.82, 0.15)
			if id.begins_with("pf") or id == "prato":
				rot = Vector3(0.92, 0.2, 0)
			n.basis = Basis.from_euler(rot).scaled(Vector3.ONE * 1.62 / extent)
			n.position = Vector3(2.0 * (i % 4) - 3, 1.11 if i % 8 < 4 else -1.11, 0) - n.basis * box.get_center()
			if i % 8 == 7 or i == IDS.size() - 1:
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				if get_viewport().get_texture().get_image().save_png(out.path_join("objetos_%d.png" % (i / 8))) != OK:
					return _fail(id)
				for child in page.get_children():
					child.queue_free()
	if surfaces > 110 or tris > (68000 if distant else 180000):
		return _fail("orçamento de geometria")
	print("OK 3D: %d objetos, %d superfícies, %d triângulos" % [IDS.size(), surfaces, tris])
	get_tree().quit()

func _fail(id: String) -> void:
	push_error("Falha no objeto " + id)
	get_tree().quit(1)
