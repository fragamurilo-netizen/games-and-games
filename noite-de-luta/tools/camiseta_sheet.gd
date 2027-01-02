extends SceneTree
## A camiseta de pano no corpo de um atleta: anda, para, vira e mexe os braços, com medidas do tecido e quadros do movimento.
## xvfb-run -a -s "-screen 0 1700x1700x24" godot --audio-driver Dummy --path . --resolution 480x640 --script res://tools/camiseta_sheet.gd -- \
##   --out=/tmp/c.png --nomes=alex-pereira [--cena=anda|parado|vira] [--t=0,1,2] [--giro=0.6] [--perto=1] [--qualidade=2] [--sem-imagem]
const Walk := preload("res://scripts/ui/gym3d/walk_body.gd")

var _sheet: Image


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	# Só o quadro fotografado é desenhado: precisa de --fixed-fps 60.
	RenderingServer.render_loop_enabled = false
	var draws := not OS.get_cmdline_user_args().has("--sem-imagem")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	RealWorld.pending = true
	var kept := OS.get_environment("MUNDO")
	var w := GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept))) if kept != "" else WorldGenerator.generate(2027)
	var who := _arg("nomes", "alex-pereira")
	var f: Fighter
	for g: Fighter in w.fighters.values():
		if RealPhotos.slug(g.first, g.last) == who:
			f = g
	# --gerado=M70:5 usa um atleta inventado (divisão e semente).
	if _arg("gerado", "") != "":
		var made := GameWorld.new()
		made.rng.seed = int(_arg("gerado", "").get_slice(":", 1))
		f = FighterGenerator.make(made, _arg("gerado", "").get_slice(":", 0), 62.0, 24, false, "BRA")
	_lights()
	var cam := Camera3D.new()
	cam.fov = 24.0
	root.add_child(cam)
	var walker := Walk.new()
	var floor_node := Node3D.new()
	root.add_child(floor_node)
	var seed_v := int(_arg("semente", "1234"))
	walker.rig = Walk.Studio._studio_rig(null, f, -1)
	walker.rig.outfit = "walk"
	walker.rig.walk_top = int(_arg("roupa", "1"))
	if OS.get_cmdline_user_args().has("--boxe"):
		walker.rig.equip_boxer(f, false)
	walker.rig.gloved = true
	walker.rig.shirt = Color(_arg("cor", "#17181C"))
	walker.rig.trim = Color(_arg("cor2", "#C8A040"))
	walker.rig.tee_still = OS.get_cmdline_user_args().has("--parada")
	walker.rig.tee_look = {"first": f.first, "last": f.last, "call": f.nickname, "land": "BRASIL", "seed": seed_v, "front": int(_arg("frente", "-1")), "design": int(_arg("desenho", "1")), "marks": ["GARRA", "NORTE", "COMETA"], "length": float(_arg("barra", "0.95"))}
	walker._tall = clampf(f.height_cm / 179.0, 0.86, 1.14)
	var t0 := Time.get_ticks_usec()
	walker._mount(floor_node)
	print("corpo com camiseta em ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	await process_frame
	var b := walker.body
	walker.tick(1.0 / 60.0)
	# --cinto=1,1.6 fecha o cinturão por cima da camiseta entre esses dois segundos.
	var tie := _arg("cinto", "").split_floats(",")
	var belt: BeltProp = null
	if tie.size() == 2:
		belt = BeltProp.make(walker.root, {"look": OrgLook.top(null), "info": {"name": f.last, "nation": f.nation, "division": "", "wins": 2}}, BeltProp.MM * walker.rig.height_k, false)
	var shirt: RefCounted = b.shirt
	print("nível ", shirt.level, "; ", shirt.rest.size(), " pontos; simulada ", shirt.live)
	# --esconde=3:5 apaga peças do corpo, para achar quem fura o pano.
	var parts := b.skel.get_children()
	for i in parts.size():
		if parts[i] is MeshInstance3D:
			var m: Material = parts[i].material_override
			print("peça %d %s %s" % [i, parts[i].get_aabb().size.snappedf(0.1), m.shader.resource_path.get_file() if m is ShaderMaterial else str(m)])
			if str(i) in _arg("esconde", "").split(":"):
				parts[i].visible = false
	# --calcao=ARQ guarda o calção, os sólidos e a pose da última foto.
	if OS.get_cmdline_user_args().has("--sem-pano"):
		b.tee.layers = 0
	var shorts: FileAccess = FileAccess.open(_arg("calcao", ""), FileAccess.WRITE) if _arg("calcao", "") != "" else null
	var shots := Array(_arg("t", "0.1,0.5,1,1.5,2,2.5").split_floats(","))
	var scene := _arg("cena", "anda")
	var close := float(_arg("perto", "1"))
	var turn := float(_arg("giro", "0.6"))
	var t := 0.0
	var k := 0
	# Corpo e pano de cada foto, para medir fora daqui o quanto um entra no outro.
	var data: FileAccess = null
	if _arg("dados", "") != "":
		data = FileAccess.open(_arg("dados", ""), FileAccess.WRITE)
		data.store_32(b.shape_pos.size())
		data.store_32(shirt.rest.size())
		data.store_32(b._inv.size())
		data.store_32(shots.size())
		data.store_buffer(b.shape_pos.to_byte_array())
		data.store_buffer(shirt.rest.to_byte_array())
	var n := 0
	# Só as fotos são desenhadas (`force_draw`). Precisa de --fixed-fps 60; tirar se o corpo passar a depender de partículas da GPU.
	RenderingServer.render_loop_enabled = false
	while k < shots.size():
		await physics_frame
		await process_frame
		var d := 1.0 / 60.0
		t += d
		var go := Vector2.ZERO
		if scene == "anda":
			go = Vector2(walker.stride(), 0.0)
		elif scene == "para":
			go = Vector2(walker.stride(), 0.0) if t < 1.5 else Vector2.ZERO
		elif scene == "vira":
			go = Vector2.from_angle(t * 1.6) * walker.stride()
		walker.tick(d, go)
		if belt != null and t >= tie[0]:
			belt.put(belt.wrap(b, clampf((t - tie[0]) / (tie[1] - tie[0]), 0.0, 1.0)))
		n += 1
		var mid: Vector3 = b.skel.global_transform * (b._world[Human3D.B_CHEST] as Transform3D).origin - Vector3.UP * float(_arg("desce", "0.9"))
		cam.look_at_from_position(mid + Vector3(cos(walker.yaw + turn), 0.06, sin(walker.yaw + turn)) * 15.0 / close, mid)
		if t >= shots[k] - 0.001:
			var s: Dictionary = shirt.measure()
			print("%.2f s  estica %.2f (pior %.2f)  barra %.2f m" % [t, s.mean, s.worst, s.hem])
			if data != null:
				for i in b._inv.size():
					var at: Transform3D = b.skel.get_bone_global_pose(i) * b._inv[i]
					data.store_buffer(PackedVector3Array([at.basis.x, at.basis.y, at.basis.z, at.origin]).to_byte_array())
				data.store_buffer(shirt.drawn.to_byte_array())
			if draws:
				RenderingServer.force_draw(false)
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				if _sheet == null:
					_sheet = Image.create(im.get_width() * shots.size(), im.get_height(), false, Image.FORMAT_RGB8)
				_sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(im.get_width() * k, 0))
			k += 1
	if shorts != null:
		var arr: Array = (b.cloth_mesh.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cc: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var bones: Array[Transform3D] = []
		for i in b._inv.size():
			bones.append(b.skel.get_bone_global_pose(i) * b._inv[i])
		var side := bi.size() / v.size()
		shorts.store_32(v.size())
		for i in v.size():
			var at := Vector3.ZERO
			var up := Vector3.ZERO
			for q in side:
				at += bones[bi[i * side + q]] * v[i] * bw[i * side + q]
				up += bones[bi[i * side + q]].basis * nn[i] * bw[i * side + q]
			up = up.normalized()
			for x: float in [at.x, at.y, at.z, up.x, up.y, up.z, cc[i * 4], cc[i * 4 + 1], cc[i * 4 + 2], cc[i * 4 + 3]]:
				shorts.store_float(x)
		shorts.store_32(shirt._solids.size())
		for q: Array in shirt._solids:
			var put: Transform3D = shirt._bone(q[0])
			var hull: PackedVector3Array = PhysicsServer3D.shape_get_data(PhysicsServer3D.body_get_shape(q[1], 0))
			shorts.store_32(hull.size())
			for c in hull:
				var at: Vector3 = (put * c + shirt._origin) * 3.85
				for x: float in [at.x, at.y, at.z]:
					shorts.store_float(x)
		shorts.store_32(shirt.drawn.size())
		shorts.store_buffer(shirt.drawn.to_byte_array())
		shorts.close()
	print("física %.2f ms" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	if _sheet != null:
		_sheet.save_png(_arg("out", "/tmp/c.png"))
	# Sem o corpo, o espaço do pano tem de ir embora junto.
	var script: GDScript = shirt.get_script()
	shirt = null
	b = null
	walker = null
	floor_node.free()
	await process_frame
	print("simuladas depois de soltar: ", script._live)
	quit()


func _lights() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#3A3D44")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#AEB4C0")
	env.environment.ambient_light_energy = 0.45
	root.add_child(env)
	for l: Array in [[Vector3(-50, 35, 0), 1.3, Color("#FFF3E4")], [Vector3(-25, -120, 0), 0.5, Color("#C4D4FF")], [Vector3(-20, 170, 0), 0.5, Color("#FFFFFF")]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		sun.shadow_enabled = l[1] > 1.0
		root.add_child(sun)
