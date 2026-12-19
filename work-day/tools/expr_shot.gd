extends Node
## Folha de expressões: o mesmo rosto em cada emoção de data/expressoes.json (NpcExpression), lado a
## lado, para conferir sobrancelha, pálpebra, boca, olhar e postura.
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=expr_shot --empresa=agencia --out=/tmp/x
## --ids=a,b escolhe as pessoas (uma folha por pessoa); --corpo=1 enquadra o corpo inteiro.

const CELL := Vector2i(300, 360)


func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp", "ids": "", "corpo": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DB.use_company(args["empresa"])
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var cast := NpcStore.cast(DB.company, lay)
	var pick: Array = []
	for d: Dictionary in cast:
		if args["ids"] == "" and pick.size() < 2 and (pick.is_empty() or str(d["sexo"]) != str(pick[0]["sexo"])):
			pick.append(d)
		elif args["ids"] != "" and str(d["id"]) in str(args["ids"]).split(","):
			pick.append(d)
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.27, 0.29, 0.32)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.76, 0.8)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 32, 0)
	key.light_energy = 1.6
	key.shadow_enabled = true
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -50, 0)
	fill.light_energy = 0.45
	world.add_child(fill)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var label := Label3D.new()
	label.font_size = 64
	label.pixel_size = 0.0011
	label.outline_size = 12
	world.add_child(label)
	for d: Dictionary in pick:
		var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
		p["idade"] = d["idade"]
		p["sexo"] = d["sexo"]
		p["nome"] = d["nome"]
		var jb := HumanBuilder.start(p)
		while not jb.done():
			await get_tree().process_frame
		var b := HumanBuilder.assemble(jb.take())
		world.add_child(b)
		var an := HumanAnimator.new()
		an.setup(b.get_node("esqueleto"), b.get_meta("j"), 7)
		an.snap_pose("em_pe")
		var H := float((b.get_meta("j") as Dictionary).get("H", 1.7))
		var body: bool = args["corpo"] == "1"
		if body:
			cam.position = Vector3(0.0, H * 0.55, 2.9)
			cam.look_at(Vector3(0, H * 0.52, 0))
			cam.fov = 40
			label.position = Vector3(0, H + 0.12, 0)
		else:
			cam.position = Vector3(0.12, H - 0.06, 0.62)
			cam.look_at(Vector3(0, H - 0.1, 0))
			cam.fov = 30
			label.position = Vector3(0, H + 0.075, 0.1)
		var cols := 4
		var n := NpcExpression.EMOTIONS.size()
		var sheet := Image.create(CELL.x * cols, CELL.y * int(ceil(n / float(cols))), false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.1, 0.1, 0.12))
		for i in n:
			var emo: String = NpcExpression.EMOTIONS[i]
			var ex := NpcExpression.new()
			ex.forced = emo
			ex.update(null, 0.0, 0.01)
			ex.snap()
			an.emo = ex.params
			an.look = 0.0
			label.text = emo
			# o piscar e as sacadas não podem cair na hora da foto
			an._blink_in = 99.0
			an._blink_t = -1.0
			an._gaze_to = Vector2.ZERO
			an._gaze = Vector2.ZERO
			an._gaze_in = 99.0
			for k in 8:
				an.update(0.05)
				await get_tree().process_frame
			if not body:
				var sk: Skeleton3D = b.get_node("esqueleto")
				var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(HumanBuilder.CABECA).origin
				var fwd: Vector3 = (sk.global_transform.basis * sk.get_bone_global_pose(HumanBuilder.CABECA).basis).z.normalized()
				var c := hp + Vector3(0, 0.08, 0)
				cam.position = c + (fwd + Vector3(0.22, 0.05, 0)).normalized() * 0.78
				cam.look_at(c)
				label.global_position = c + Vector3(0, 0.2, 0.05)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var vs := img.get_size()
			var crop := Rect2i(vs.x / 2 - int(vs.y * 0.42), 0, int(vs.y * 0.84), vs.y)
			var part := img.get_region(crop)
			part.convert(Image.FORMAT_RGBA8)
			part.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
		var path := "%s/expressoes_%s%s.png" % [args["out"], d["id"], "_corpo" if body else ""]
		sheet.save_png(path)
		print("salvo ", path)
		b.queue_free()
	get_tree().quit()
